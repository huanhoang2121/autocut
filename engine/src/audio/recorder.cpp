#include "audio/recorder.h"

#include <algorithm>
#include <chrono>
#include <cmath>
#include <system_error>

#include "audio/mixer.h"

namespace ac::audio {
namespace fs = std::filesystem;
using persist::IoStatus;

namespace {

constexpr int64_t kMs = 1'000'000;
constexpr int64_t kRing = int64_t{1} << 20;           // about 21 s
constexpr int64_t kSlotFrames = kRate / 5;            // 200 ms
constexpr int kMeterFrames = kRate / 20;              // 50 ms
constexpr int64_t kSyncEvery = 1500 * kMs;            // contract: at least every 2 s
constexpr int64_t kClockTimeout = 10'000 * kMs;       // preview that never starts
constexpr int64_t kSilentDevice = 850 * kMs;          // no data: the microphone is gone (F-020: <= 1 s)
constexpr int64_t kSlowStart = 5000 * kMs;            // Bluetooth takes a while to begin
constexpr int64_t kStopGrace = 300 * kMs;             // waiting for the last captured samples
constexpr int64_t kMinFreeBytes = int64_t{32} << 20;  // leaves room to save the project

double to_db(float peak) { return peak > 1e-6f ? 20.0 * std::log10(static_cast<double>(peak)) : kSilenceDb; }

int64_t to_frames(int64_t ns) {
  return static_cast<int64_t>(std::llround(static_cast<double>(ns) * kRate / 1e9));
}

}  // namespace

Recorder::Recorder(fs::path project_dir) : dir_(std::move(project_dir)), ring_(static_cast<size_t>(kRing)) {
  origin_slot_.fill(-1);
}

std::unique_ptr<Recorder> Recorder::open(const fs::path& project_dir, const std::string& device_id, std::string* reason,
                                         std::string* detail) {
  std::unique_ptr<Recorder> r(new Recorder(project_dir));
  r->opened_ns_.store(steady_now_ns());
  r->input_ = open_input(device_id, r.get(), reason, detail);
  if (!r->input_) return nullptr;
  r->thread_ = std::thread([raw = r.get()] { raw->run(); });
  return r;
}

Recorder::~Recorder() {
  input_.reset();  // the microphone first; what it gave so far is still written
  {
    std::lock_guard<std::mutex> lock(m_);
    quit_ = true;
  }
  cv_.notify_all();
  if (thread_.joinable()) thread_.join();
  // A result nobody took: too short to be offered again.
  if (has_result_ && result_.frames < kMinRecordingFrames) {
    std::error_code ec;
    fs::remove(recording_path(dir_, result_.id), ec);
  }
}

void Recorder::set_limits(Limits limits) {
  std::lock_guard<std::mutex> lock(m_);
  limits_ = std::move(limits);
}

// --- device thread --------------------------------------------------------------

void Recorder::on_input(const float* mono, uint32_t frames, int64_t now_ns) {
  const int64_t w = written_.load(std::memory_order_relaxed);
  last_input_ns_.store(now_ns);
  if (w + frames - read_.load(std::memory_order_acquire) > kRing) {
    overflow_.store(true);  // the disk stood still for 20 s
    return;
  }
  float peak = 0;
  for (uint32_t i = 0; i < frames; ++i) {
    const float v = std::isfinite(mono[i]) ? mono[i] : 0.0f;
    ring_[static_cast<size_t>((w + i) % kRing)] = v;
    peak = std::max(peak, std::fabs(v));
  }
  const int64_t total = w + frames;
  {
    std::lock_guard<std::mutex> lock(meter_m_);
    // A block can only arrive late, never early: the smallest value of the last
    // 2 s is the closest. The window follows a device clock that drifts.
    const int64_t estimate = now_ns - total * 1'000'000'000 / kRate;
    const int64_t slot = total / kSlotFrames;
    const size_t k = static_cast<size_t>(slot % static_cast<int64_t>(origin_min_.size()));
    if (origin_slot_[k] != slot) {
      origin_slot_[k] = slot;
      origin_min_[k] = estimate;
    } else {
      origin_min_[k] = std::min(origin_min_[k], estimate);
    }
    since_get_ = std::max(since_get_, peak);
    recent_[0] = std::max(recent_[0], peak);
    recent_fill_ += static_cast<int>(frames);
    if (recent_fill_ >= kMeterFrames) {
      recent_ = {0.0f, recent_[0], recent_[1]};
      recent_fill_ = 0;
    }
  }
  written_.store(total, std::memory_order_release);
}

void Recorder::on_input_lost() {
  lost_.store(true);
  cv_.notify_all();
}

bool Recorder::stream_origin(int64_t* ns) {
  std::lock_guard<std::mutex> lock(meter_m_);
  const int64_t newest = *std::max_element(origin_slot_.begin(), origin_slot_.end());
  if (newest < 0) return false;
  int64_t best = INT64_MAX;
  for (size_t i = 0; i < origin_min_.size(); ++i)
    if (origin_slot_[i] >= 0 && origin_slot_[i] > newest - static_cast<int64_t>(origin_min_.size()))
      best = std::min(best, origin_min_[i]);
  *ns = best;
  return true;
}

// --- API ------------------------------------------------------------------------

Recorder::Status Recorder::status() {
  Status s;
  s.state = static_cast<RecorderState>(state_.load());
  s.reason = static_cast<RecordEnd>(reason_.load());
  s.elapsed_fl = elapsed_fl_.load();
  std::lock_guard<std::mutex> lock(meter_m_);
  // Everything since the last call, and at least the last 100 ms.
  s.peak_db = to_db(std::max({since_get_, recent_[0], recent_[1], recent_[2]}));
  since_get_ = 0;
  return s;
}

std::string Recorder::active_id() {
  std::lock_guard<std::mutex> lock(m_);
  return active_ ? active_id_ : std::string();
}

IoStatus Recorder::start(Params params) {
  std::lock_guard<std::mutex> api(api_m_);
  std::function<int64_t()> free_bytes;
  {
    std::lock_guard<std::mutex> lock(m_);
    if (active_ || has_result_)
      return {AC_ERR_INVALID_STATE, "bad_state: a recording is running or waits for ac_recorder_stop"};
    free_bytes = limits_.free_bytes;
  }
  if (mic_lost(steady_now_ns())) return {AC_ERR_INVALID_STATE, "no_mic: the microphone was disconnected"};
  std::error_code ec;
  const auto space = fs::space(dir_, ec);
  const int64_t free = free_bytes ? free_bytes() : ec ? INT64_MAX : static_cast<int64_t>(space.available);
  if (free < kMinFreeBytes) return {AC_ERR_DISK_FULL, "disk_full: not enough space for a recording"};

  Job job;
  const IoStatus st = WavWriter::create(dir_, params.at_fl, &job.file);
  if (!st.ok()) return st;
  job.from = written_.load(std::memory_order_acquire);
  job.asked_ns = job.synced_ns = steady_now_ns();
  job.params = std::move(params);
  if (job.params.begin) job.params.begin();
  {
    std::lock_guard<std::mutex> lock(m_);
    active_id_ = job.file->id();
    job_ = std::move(job);
    stop_ns_ = 0;
    active_ = true;
    elapsed_fl_.store(0);
    reason_.store(0);
    state_.store(static_cast<int32_t>(RecorderState::Recording));
  }
  cv_.notify_all();
  return {};
}

IoStatus Recorder::stop(Result* out) {
  std::lock_guard<std::mutex> api(api_m_);
  std::unique_lock<std::mutex> lock(m_);
  if (!active_ && !has_result_) return {AC_ERR_INVALID_STATE, "not_recording: nothing to stop"};
  if (active_) {
    stop_ns_ = steady_now_ns();
    cv_.notify_all();
    cv_.wait(lock, [&] { return !active_; });
  }
  has_result_ = false;
  *out = result_;
  lock.unlock();
  if (out->frames < kMinRecordingFrames) {
    std::error_code ec;
    fs::remove(recording_path(dir_, out->id), ec);
    return {AC_ERR_INVALID_STATE, "too_short: a recording needs at least 0.5 s"};
  }
  return {};
}

// --- writer thread --------------------------------------------------------------

bool Recorder::mic_lost(int64_t now) const {
  if (lost_.load()) return true;
  const int64_t last = last_input_ns_.load();
  return last == 0 ? now - opened_ns_.load() > kSlowStart : now - last > kSilentDevice;
}

void Recorder::run() {
  std::unique_lock<std::mutex> lock(m_);
  while (!quit_) {
    cv_.wait_for(lock, std::chrono::milliseconds(10));
    if (active_) {
      lock.unlock();
      step();
      lock.lock();
      continue;
    }
    read_.store(written_.load(std::memory_order_acquire), std::memory_order_release);  // metering only
    if (state_.load() == static_cast<int32_t>(RecorderState::Metering) && mic_lost(steady_now_ns())) {
      reason_.store(static_cast<int32_t>(RecordEnd::MicLost));
      state_.store(static_cast<int32_t>(RecorderState::Stopped));
    }
  }
  if (active_) {  // closed while recording: keep what is there
    if (stop_ns_ == 0) stop_ns_ = steady_now_ns();
    lock.unlock();
    step();
    lock.lock();
    if (active_) {
      lock.unlock();
      finish(RecordEnd::User);
      lock.lock();
    }
  }
}

// Finds the sample at the start position. False = wait.
bool Recorder::line_up(int64_t now) {
  int64_t origin = job_.asked_ns, stream = 0;
  if (!stream_origin(&stream)) return false;
  if (job_.params.origin && !job_.params.origin(&origin)) {
    if (now - job_.asked_ns < kClockTimeout) return false;
    origin = now;
  }
  job_.first = std::max(job_.from, to_frames(origin - stream));
  return true;
}

void Recorder::step() {
  int64_t stop_ns = 0;
  Limits limits;
  {
    std::lock_guard<std::mutex> lock(m_);
    stop_ns = stop_ns_;
    limits = limits_;
  }
  const int64_t now = steady_now_ns();
  const bool lost = mic_lost(now);
  const int64_t total = written_.load(std::memory_order_acquire);
  if (job_.first < 0 && !line_up(now)) {
    read_.store(job_.from, std::memory_order_release);
    if (stop_ns != 0) return finish(RecordEnd::User);
    if (lost) return finish(RecordEnd::MicLost);
    if (overflow_.load()) return finish(RecordEnd::WriteError);
    return;
  }

  // Samples wanted: up to the longest length, or to the moment stop was asked.
  int64_t last = job_.first + job_.params.max_frames;
  int64_t stream = 0;
  if (stop_ns != 0 && stream_origin(&stream)) last = std::min(last, std::max(job_.first, to_frames(stop_ns - stream)));
  int64_t at = std::max(read_.load(std::memory_order_relaxed), job_.first);
  const int64_t end = std::min(total, last);
  std::array<int16_t, 4800> block;
  while (at < end) {
    const int64_t n = std::min<int64_t>(end - at, static_cast<int64_t>(block.size()));
    for (int64_t i = 0; i < n; ++i) {
      const float v = ring_[static_cast<size_t>((at + i) % kRing)];
      job_.peak = std::max(job_.peak, std::fabs(v));
      block[static_cast<size_t>(i)] = static_cast<int16_t>(std::lround(std::clamp(v, -1.0f, 1.0f) * 32767.0f));
    }
    IoStatus st = limits.before_write ? limits.before_write(job_.file->frames()) : IoStatus{};
    if (st.ok()) st = job_.file->append(block.data(), static_cast<size_t>(n));
    if (!st.ok()) return finish(st.code == AC_ERR_DISK_FULL ? RecordEnd::DiskFull : RecordEnd::WriteError);
    at += n;
    read_.store(at, std::memory_order_release);
  }
  elapsed_fl_.store(sample_to_fl(job_.file->frames()));
  // Not reached yet: what came before the start position is not needed.
  if (total < job_.first) read_.store(total, std::memory_order_release);

  if (at >= job_.first + job_.params.max_frames) return finish(RecordEnd::Length);
  if (stop_ns != 0 && (at >= last || lost || now - stop_ns > kStopGrace)) return finish(RecordEnd::User);
  if (lost) return finish(RecordEnd::MicLost);
  if (overflow_.load()) return finish(RecordEnd::WriteError);
  if (now - job_.synced_ns >= kSyncEvery) {
    job_.synced_ns = now;
    const IoStatus st = job_.file->sync();
    if (!st.ok()) return finish(st.code == AC_ERR_DISK_FULL ? RecordEnd::DiskFull : RecordEnd::WriteError);
    std::error_code ec;
    const auto space = fs::space(dir_, ec);
    const int64_t free = limits.free_bytes ? limits.free_bytes() : ec ? INT64_MAX : static_cast<int64_t>(space.available);
    if (free < kMinFreeBytes) return finish(RecordEnd::DiskFull);
  }
}

void Recorder::finish(RecordEnd reason) {
  const IoStatus st = job_.file->finish();
  if (!st.ok() && reason != RecordEnd::DiskFull) reason = RecordEnd::WriteError;
  Result r;
  r.id = job_.file->id();
  r.at_fl = job_.params.at_fl;
  r.frames = job_.file->frames();
  r.peak_db = to_db(job_.peak);
  r.reason = reason;
  if (job_.params.ended) job_.params.ended();
  overflow_.store(false);
  elapsed_fl_.store(sample_to_fl(r.frames));
  {
    std::lock_guard<std::mutex> lock(m_);
    job_ = Job{};
    result_ = std::move(r);
    has_result_ = true;
    active_ = false;
    reason_.store(static_cast<int32_t>(reason));
    state_.store(static_cast<int32_t>(RecorderState::Stopped));
  }
  cv_.notify_all();
}

}  // namespace ac::audio
