#include "asr/transcriber.h"

#include <algorithm>
#include <system_error>

#include "cache/cache_manager.h"
#include "core/flicks.h"
#include "persist/file_io.h"

namespace fs = std::filesystem;

namespace ac::asr {
namespace {

constexpr int64_t kFl = core::kFlicksPerSecond;
constexpr int64_t kFlPerSample = kFl / kSampleRate;
constexpr int64_t kContextFl = 2 * kFl;           // F-036 item 1: at most 2 s of padding
constexpr int64_t kMaxChunk = 28 * kSampleRate;   // the model fails on much longer input
constexpr int64_t kChunkPad = kSampleRate / 5;
constexpr int64_t kMinTail = 60 * kFl;            // blocks end in a pause within their last minute

int64_t middle(const Word& w) { return w.start_fl + (w.end_fl - w.start_fl) / 2; }

}  // namespace

fs::path TranscriptStore::file(const std::string& version, const std::string& fingerprint, const char* extension) const {
  const std::string name = cache::fingerprint_dir_name(fingerprint);
  if (name.empty()) return {};
  return root_ / persist::u8_path(version) / persist::u8_path(name + extension);
}

std::vector<Covered> TranscriptStore::load(const std::string& version, const std::string& fingerprint) const {
  std::vector<Covered> out;
  const fs::path p = file(version, fingerprint);
  std::string data;
  if (p.empty() || !persist::read_file(p, &data).ok()) return out;
  const Json j = Json::parse(data, nullptr, false);
  try {
    if (!j.is_object() || j.value("format", 0) != 1) return out;
    for (const auto& r : j.at("ranges")) {
      Covered c{r.at("startFl").get<int64_t>(), r.at("endFl").get<int64_t>(), words_from_json(r.at("words"))};
      if (c.b > c.a) add_covered(&out, std::move(c));
    }
  } catch (const nlohmann::json::exception&) {
    return {};
  }
  std::error_code ec;
  fs::last_write_time(p, fs::file_time_type::clock::now(), ec);  // "last used" for the limit
  return out;
}

void TranscriptStore::save(const std::string& version, const std::string& fingerprint,
                           const std::vector<Covered>& ranges) const {
  const fs::path p = file(version, fingerprint);
  if (p.empty()) return;
  Json rows = Json::array();
  for (const auto& r : ranges)
    rows.push_back(Json{{"startFl", r.a}, {"endFl", r.b}, {"words", words_to_json(r.words)}});
  write(p, Json{{"format", 1}, {"ranges", std::move(rows)}}.dump());
}

persist::IoStatus TranscriptStore::write(const fs::path& file, const std::string& data) const {
  std::error_code ec;
  fs::create_directories(file.parent_path(), ec);
  fs::path tmp = file;
  tmp += ".tmp";
  persist::IoStatus status = persist::write_file_durable(tmp, data);
  if (status.ok()) status = persist::rename_over(tmp, file);
  if (status.ok()) {
    enforce_limit(file);
  } else {
    fs::remove(tmp, ec);
  }
  return status;
}

int64_t TranscriptStore::usage_bytes() const {
  int64_t total = 0;
  std::error_code ec;
  for (fs::recursive_directory_iterator it(root_, ec), end; !ec && it != end; it.increment(ec)) {
    std::error_code e2;
    if (it->is_regular_file(e2)) total += static_cast<int64_t>(it->file_size(e2));
  }
  return total;
}

void TranscriptStore::clear() const {
  std::error_code ec;
  fs::remove_all(root_, ec);
}

void TranscriptStore::enforce_limit(const fs::path& keep) const {
  int64_t total = usage_bytes();
  if (total <= limit_) return;
  std::vector<std::pair<fs::file_time_type, fs::path>> files;
  std::error_code ec;
  for (fs::recursive_directory_iterator it(root_, ec), end; !ec && it != end; it.increment(ec)) {
    std::error_code e2;
    if (it->is_regular_file(e2) && it->path() != keep) files.emplace_back(it->last_write_time(e2), it->path());
  }
  std::sort(files.begin(), files.end());
  for (const auto& [time, path] : files) {
    if (total <= limit_) break;
    std::error_code e2;
    const auto size = static_cast<int64_t>(fs::file_size(path, e2));
    if (fs::remove(path, e2)) total -= size;
  }
}

void add_covered(std::vector<Covered>* ranges, Covered piece) {
  std::vector<Covered> out;
  for (auto& r : *ranges) {
    if (r.b < piece.a || r.a > piece.b) {
      out.push_back(std::move(r));
      continue;
    }
    // Touching or overlapping: the older words win where both have some.
    std::vector<Word> words = std::move(r.words);
    for (auto& w : piece.words) {
      const int64_t m = middle(w);
      if (m < r.a || m >= r.b) words.push_back(std::move(w));
    }
    std::sort(words.begin(), words.end(), [](const Word& x, const Word& y) { return x.start_fl < y.start_fl; });
    for (size_t i = 1; i < words.size(); ++i)
      words[i - 1].end_fl = std::max(words[i - 1].start_fl + 1, std::min(words[i - 1].end_fl, words[i].start_fl));
    piece = {std::min(r.a, piece.a), std::max(r.b, piece.b), std::move(words)};
  }
  out.push_back(std::move(piece));
  std::sort(out.begin(), out.end(), [](const Covered& x, const Covered& y) { return x.a < y.a; });
  *ranges = std::move(out);
}

std::vector<Covered> missing_ranges(const std::vector<Covered>& ranges, int64_t a, int64_t b) {
  std::vector<Covered> out;
  int64_t pos = a;
  for (const auto& r : ranges) {
    if (r.b <= pos) continue;
    if (r.a >= b) break;
    if (r.a > pos) out.push_back({pos, r.a, {}});
    pos = r.b;
  }
  if (pos < b) out.push_back({pos, b, {}});
  return out;
}

TranscribeResult transcribe(const TranscribeJob& job, const AudioSource& audio, Recognizer& rec,
                            const TranscriptStore* store, const core::CancelToken& cancel,
                            const std::function<void(int64_t)>& done) {
  TranscribeResult out;
  std::vector<Covered> have;
  if (store != nullptr && !job.fingerprint.empty()) have = store->load(rec.version(), job.fingerprint);
  const std::vector<Covered> todo = missing_ranges(have, job.start_fl, job.end_fl);
  int64_t missing = 0;
  for (const auto& t : todo) missing += t.b - t.a;
  const int64_t from_store = (job.end_fl - job.start_fl) - missing;
  const auto report = [&](int64_t extra) {
    if (done) done(from_store + out.recognized_fl + extra);
  };
  report(0);
  std::vector<float> pcm;
  for (const auto& t : todo) {
    for (int64_t pos = t.a; pos < t.b;) {
      if (cancel.cancelled()) return {AC_ERR_CANCELLED, "cancelled", {}, out.recognized_fl};
      const bool last = t.b - pos <= job.block_fl;
      int64_t cut = last ? t.b : pos + job.block_fl;
      const int64_t lo = std::max<int64_t>(0, pos - kContextFl) / kFlPerSample;
      int64_t hi_fl = cut + kContextFl;
      if (job.media_fl > 0) hi_fl = std::min(hi_fl, std::max(cut, job.media_fl));
      const int64_t n = hi_fl / kFlPerSample - lo;
      pcm.assign(static_cast<size_t>(std::max<int64_t>(n, 1)), 0.0f);
      if (!audio(lo, n, pcm.data())) return {AC_ERR_DECODER, "cannot read the audio", {}, out.recognized_fl};
      const std::vector<Span> speech = rec.detect_speech(pcm.data(), n);
      if (!last) {
        // End the block in the last pause, so no word is cut in two.
        const int64_t min_cut = std::max(pos + job.block_fl / 2, cut - kMinTail);
        for (size_t i = speech.size(); i-- > 0;) {
          const int64_t end = (lo + speech[i].b) * kFlPerSample;
          const int64_t next = i + 1 < speech.size() ? (lo + speech[i + 1].a) * kFlPerSample : cut;
          if (next <= end) continue;
          const int64_t mid = std::min(cut, end + (next - end) / 2);
          if (mid <= min_cut) break;
          if (mid <= cut && end < cut) {
            cut = mid;
            break;
          }
        }
      }
      Covered piece{pos, cut, {}};
      std::vector<Token> tokens;
      for (const Span& c : plan_chunks(speech, pcm.data(), n, kMaxChunk, kChunkPad)) {
        const int64_t c0 = (lo + c.a) * kFlPerSample;
        if (c0 >= cut || (lo + c.b) * kFlPerSample <= pos) continue;
        if (cancel.cancelled()) return {AC_ERR_CANCELLED, "cancelled", {}, out.recognized_fl};
        tokens.clear();
        if (!rec.recognize(pcm.data() + c.a, c.b - c.a, &tokens))
          return {AC_ERR_INTERNAL, "speech recognition failed", {}, out.recognized_fl};
        for (Word& w : words_from_tokens(tokens, pcm.data() + c.a, c.b - c.a)) {
          w.start_fl += c0;
          w.end_fl += c0;
          const int64_t m = middle(w);
          if (m >= pos && m < cut) piece.words.push_back(std::move(w));
        }
        report(std::clamp<int64_t>((lo + c.b) * kFlPerSample - pos, 0, cut - pos));
      }
      out.recognized_fl += cut - pos;
      add_covered(&have, std::move(piece));
      if (store != nullptr && !job.fingerprint.empty()) store->save(rec.version(), job.fingerprint, have);
      report(0);
      pos = cut;
    }
  }
  for (const auto& r : have)
    for (const auto& w : r.words)
      if (middle(w) >= job.start_fl && middle(w) < job.end_fl) out.words.push_back(w);
  return out;
}

}  // namespace ac::asr
