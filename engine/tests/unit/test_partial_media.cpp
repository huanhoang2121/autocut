// Partial media files (F-073 "only the parts used", ADR-010 sec. 14): the file
// format, the choice of bytes, and that every reader gets exactly what it gets
// from the original.
#include <gtest/gtest.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <functional>
#include <iterator>
#include <map>
#include <memory>
#include <random>
#include <string>
#include <vector>

#include <nlohmann/json.hpp>

#include "core/flicks.h"
#include "media/fingerprint.h"
#include "media/partial_file.h"
#include "media/partial_plan.h"
#include "media/probe.h"
#include "package/hash.h"
#include "persist/file_io.h"
#include "partial_test_util.h"
#if defined(AC_HAVE_FFMPEG)
#include "audio/audio_reader.h"
#include "media/audio_extract.h"
#include "media/decoder.h"
#include "media/thumbnails.h"
#include "media/waveform.h"
#endif

namespace fs = std::filesystem;
using Json = nlohmann::json;
using namespace ac::media;
using ac::core::CancelToken;
using ac::core::kFlicksPerSecond;
using ac::persist::to_u8;
#if defined(AC_HAVE_FFMPEG)
using ac::testing::Recipe;
using ac::testing::synthesize;
#endif

namespace {

constexpr int64_t S = kFlicksPerSecond;

struct TempDir {
  TempDir() {
    std::random_device rd;
    path = fs::temp_directory_path() / fs::u8path(u8"autocut_partial_\u0111o\u1EA1n_" + std::to_string(rd()));
    fs::create_directories(path);
  }
  ~TempDir() {
    std::error_code ec;
    fs::remove_all(path, ec);
  }
  fs::path path;
};

std::vector<uint8_t> read_all(const fs::path& p) {
  std::ifstream in(p, std::ios::binary);
  return std::vector<uint8_t>((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
}
void write_all(const fs::path& p, const std::vector<uint8_t>& d) {
  std::ofstream(p, std::ios::binary).write(reinterpret_cast<const char*>(d.data()), static_cast<std::streamsize>(d.size()));
}

// Writes the partial file the way a package does, in uneven pieces.
void write_partial(const fs::path& from, const PartialInfo& info, const fs::path& to) {
  std::unique_ptr<MediaBytes> bytes;
  ASSERT_TRUE(MediaBytes::open(from, &bytes).ok());
  PartialWriterSource src(*bytes, info);
  std::ofstream out(to, std::ios::binary);
  std::vector<char> buf(300007);
  for (uint64_t at = 0; at < src.size();) {
    const size_t n = static_cast<size_t>(std::min<uint64_t>(buf.size(), src.size() - at));
    const auto st = src.read_at(at, buf.data(), n);
    ASSERT_TRUE(st.ok()) << st.message;
    out.write(buf.data(), static_cast<std::streamsize>(n));
    at += n;
  }
}

#if defined(AC_HAVE_FFMPEG)

struct Frame {
  int64_t time = 0;
  std::string hash;
  bool operator==(const Frame& o) const { return time == o.time && hash == o.hash; }
};

std::string hash_of(const AVFrame* f) {
  std::vector<uint8_t> all;
  for (int p = 0; p < 3 && f->data[p] != nullptr; ++p) {
    const int h = p == 0 ? f->height : (f->height + 1) / 2;
    const int w = (p == 0 ? f->width : (f->width + 1) / 2) * (f->format == AV_PIX_FMT_YUV420P10LE ? 2 : 1);
    for (int y = 0; y < h; ++y) all.insert(all.end(), f->data[p] + y * f->linesize[p], f->data[p] + y * f->linesize[p] + w);
  }
  return ac::package::xxh3_128_hex(all.data(), all.size());
}

// Frames from a jump to `from` on, up to the one that covers `to`.
std::vector<Frame> frames(const fs::path& file, int64_t from, int64_t to) {
  std::vector<Frame> out;
  std::unique_ptr<VideoDecoder> dec;
  std::string msg;
  DecoderOptions o;
  o.prefer_hw = false;
  o.threads = 4;
  EXPECT_EQ(VideoDecoder::open(to_u8(file), o, &dec, &msg), AC_OK) << msg;
  if (!dec) return out;
  EXPECT_EQ(dec->seek(from, &msg), AC_OK) << msg;
  for (;;) {
    const auto s = dec->next(&msg);
    EXPECT_NE(s, VideoDecoder::Status::Error) << msg;
    if (s != VideoDecoder::Status::Frame || dec->frame_time_fl() > to) break;
    if (dec->frame_time_fl() >= from) out.push_back({dec->frame_time_fl(), hash_of(dec->frame())});
  }
  return out;
}

std::string sound(const fs::path& file, int64_t from, int64_t to, double* peak) {
  std::unique_ptr<ac::audio::FfmpegAudioReader> r;
  std::string msg;
  EXPECT_EQ(ac::audio::FfmpegAudioReader::open(to_u8(file), &r, &msg), AC_OK) << msg;
  if (!r) return msg;
  const int64_t b = to / (S / 48000);
  std::vector<float> all, buf(2 * 1000);
  for (int64_t at = from / (S / 48000); at < b; at += 1000) {
    const int n = static_cast<int>(std::min<int64_t>(1000, b - at));
    EXPECT_TRUE(r->read(at, n, buf.data()));
    all.insert(all.end(), buf.begin(), buf.begin() + 2 * n);
  }
  for (const float v : all) *peak = std::max<double>(*peak, std::abs(v));
  return ac::package::xxh3_128_hex(all.data(), all.size() * sizeof(float));
}

Json probe(const fs::path& p) {
  const ProbeOutcome o = probe_media(to_u8(p), CancelToken());
  EXPECT_EQ(o.code, AC_OK) << o.message;
  Json j = o.code == AC_OK ? Json::parse(o.json) : Json();
  if (j.is_object()) j.erase("locator");
  return j;
}

// Everything in the available ranges of `partial` is what the original gives.
void expect_same(const fs::path& original, const fs::path& partial, const PartialInfo& info, bool video, bool audio) {
  Json a = probe(original), b = probe(partial);
  b.erase("partial");
  EXPECT_EQ(a, b);
  double loudest = 0;
  for (const TimeRange& t : info.ranges) {
    SCOPED_TRACE("range " + std::to_string(static_cast<double>(t.start_fl) / S) + " .. " +
                 std::to_string(static_cast<double>(t.end_fl) / S));
    const int64_t len = t.end_fl - t.start_fl;
    for (const int64_t from : {t.start_fl, t.start_fl + S, t.start_fl + len / 2, t.end_fl - S, t.end_fl - S / 20}) {
      if (from < t.start_fl) continue;
      if (video) {
        const auto x = frames(original, from, t.end_fl), y = frames(partial, from, t.end_fl);
        EXPECT_EQ(x.size(), y.size());
        size_t bad = 0;
        for (size_t i = 0; i < std::min(x.size(), y.size()); ++i) bad += x[i] == y[i] ? 0 : 1;
        EXPECT_EQ(bad, 0u) << "of " << x.size() << " frames from " << static_cast<double>(from) / S;
        if (from == t.start_fl) { EXPECT_GT(x.size(), 10u); }
      }
      if (audio) {
        double p = 0, q = 0;
        EXPECT_EQ(sound(original, from, t.end_fl, &p), sound(partial, from, t.end_fl, &q)) << "from " << static_cast<double>(from) / S;
        loudest = std::max(loudest, p);
        EXPECT_EQ(p, q);
      }
    }
  }
  if (audio) { EXPECT_GT(loudest, 0.0); }
}


struct Cut {
  fs::path original, partial;
  PartialInfo info;
};

// Start, middle and end of the file.
std::vector<TimeRange> three_parts(int64_t d) {
  return {{0, S / 2}, {d / 2, d / 2 + S}, {d - S / 2, d}};
}

// Cuts the file, compares everything, and cuts the result a second time.
void check_file(const fs::path& file, const fs::path& dir, bool video, bool audio, Cut* cut = nullptr) {
  const Json p = probe(file);
  ASSERT_TRUE(p.is_object());
  const int64_t d = p["durationFl"].get<int64_t>();
  const PartialPlan plan = plan_partial(file, three_parts(d), CancelToken());
  ASSERT_EQ(plan.code, AC_OK) << plan.message;
  ASSERT_EQ(plan.whole, "");
  EXPECT_EQ(plan.info.ranges, padded_ranges(three_parts(d), d));
  EXPECT_LT(plan.info.file_bytes(), plan.info.original_bytes * 6 / 10);
  const fs::path part = dir / (to_u8(file.filename()) + ".acpart");
  write_partial(file, plan.info, part);
  EXPECT_EQ(fs::file_size(part), plan.info.file_bytes());
  expect_same(file, part, plan.info, video, audio);
  const PartialPlan again = plan_partial(part, {{d / 2, d / 2 + S / 4}}, CancelToken());
  ASSERT_EQ(again.code, AC_OK) << again.message;
  ASSERT_EQ(again.whole, "");
  EXPECT_LT(again.info.file_bytes(), plan.info.file_bytes());
  write_partial(part, again.info, dir / "again.acpart");
  expect_same(file, dir / "again.acpart", again.info, video, audio);
  if (cut != nullptr) *cut = {file, part, plan.info};
}

#endif  // AC_HAVE_FFMPEG

PartialInfo small_info() {
  PartialInfo i;
  i.original_bytes = 1000;
  i.duration_fl = 60 * S;
  i.extension = "mp4";
  i.fingerprint = "xxh3:0123456789abcdef0123456789abcdef";
  i.segments = {{0, 100}, {300, 50}, {900, 100}};
  i.ranges = {{0, 5 * S}, {20 * S, 30 * S}};
  return i;
}
std::vector<uint8_t> file_of(const PartialInfo& i, size_t data) {
  std::vector<uint8_t> f = encode_partial_header(i);
  for (size_t k = 0; k < data; ++k) f.push_back(static_cast<uint8_t>(k));
  return f;
}

}  // namespace

// --- the file ------------------------------------------------------------------------

TEST(PartialMedia, RangesArePaddedAndJoined) {
  EXPECT_EQ(padded_ranges({{10 * S, 12 * S}, {1 * S, 2 * S}, {15 * S, 16 * S}, {58 * S, 60 * S}}, 60 * S),
            (std::vector<TimeRange>{{0, 4 * S}, {8 * S, 18 * S}, {56 * S, 60 * S}}));
  EXPECT_EQ(padded_ranges({{0, INT64_MAX}}, 60 * S), (std::vector<TimeRange>{{0, 60 * S}}));
  std::vector<ByteRange> b{{100, 10}, {0, 50}, {60, 5}, {105, 20}, {40, 0}};
  join_ranges(&b, 10);
  EXPECT_EQ(b, (std::vector<ByteRange>{{0, 65}, {100, 25}}));
}

TEST(PartialMedia, ReadsAtOriginalOffsets) {
  TempDir tmp;
  const fs::path f = tmp.path / "a.acpart";
  write_all(f, file_of(small_info(), 250));
  EXPECT_TRUE(is_partial_file(f));
  std::unique_ptr<MediaBytes> m;
  ASSERT_TRUE(MediaBytes::open(f, &m).ok());
  EXPECT_EQ(m->size(), 1000u);
  EXPECT_EQ(m->info().ranges, small_info().ranges);
  EXPECT_EQ(m->info().fingerprint, small_info().fingerprint);
  uint8_t buf[200];
  size_t got = 0;
  ASSERT_TRUE(m->read(310, buf, 200, &got).ok());
  EXPECT_EQ(got, 40u);
  EXPECT_EQ(buf[0], 110);
  ASSERT_TRUE(m->read(100, buf, 200, &got).ok());
  EXPECT_EQ(got, 0u);  // a gap
  ASSERT_TRUE(m->read(950, buf, 200, &got).ok());
  EXPECT_EQ(got, 50u);
  EXPECT_EQ(buf[0], 200);
  ASSERT_TRUE(m->read(UINT64_MAX, buf, 200, &got).ok());
  EXPECT_EQ(got, 0u);
  // The fingerprint is that of the original, the key for kept results is not.
  EXPECT_EQ(media_fingerprint(f, 60 * S).value, small_info().fingerprint);
  EXPECT_NE(cache_key(f, small_info().fingerprint), small_info().fingerprint);
}

TEST(PartialMedia, NothingInTheTableIsTrusted) {
  TempDir tmp;
  const fs::path f = tmp.path / "a.acpart";
  const auto refused = [&](const std::vector<uint8_t>& data, ac_result code = AC_ERR_CORRUPT_FILE) {
    write_all(f, data);
    std::unique_ptr<MediaBytes> m;
    EXPECT_EQ(MediaBytes::open(f, &m).code, code);
    if (code == AC_ERR_CORRUPT_FILE) EXPECT_NE(probe_media(to_u8(f), CancelToken()).code, AC_OK);
  };
  const std::vector<uint8_t> good = file_of(small_info(), 250);
  // Every single byte of the header (the first 8 make it another kind of file).
  for (size_t i = 12; i < encode_partial_header(small_info()).size(); ++i) {
    std::vector<uint8_t> bad = good;
    bad[i] ^= 0x41;
    refused(bad);
  }
  std::vector<uint8_t> newer = good;
  newer[8] = 2;
  refused(newer, AC_ERR_VERSION_TOO_NEW);
  for (const size_t n : {9, 40, 100, 200}) refused(std::vector<uint8_t>(good.begin(), good.begin() + static_cast<ptrdiff_t>(n)));
  refused(std::vector<uint8_t>(good.begin(), good.end() - 1));
  std::vector<uint8_t> longer = good;
  longer.push_back(0);
  refused(longer);
  // Tables with a correct check that say nonsense.
  const auto table = [&](const std::function<void(PartialInfo&)>& edit) {
    PartialInfo i = small_info();
    edit(i);
    refused(file_of(i, 250));
  };
  table([](PartialInfo& i) { i.segments[1] = {50, 50}; });
  table([](PartialInfo& i) { std::swap(i.segments[0], i.segments[2]); });
  table([](PartialInfo& i) { i.segments[2] = {951, 100}; });
  table([](PartialInfo& i) { i.segments[2] = {UINT64_MAX - 49, 100}; });
  table([](PartialInfo& i) { i.segments[1].length = UINT64_MAX; });
  table([](PartialInfo& i) { i.segments[1].length = 0; });
  table([](PartialInfo& i) { i.segments.clear(); });
  table([](PartialInfo& i) { i.original_bytes = UINT64_MAX; });
  table([](PartialInfo& i) { i.duration_fl = -1; });
  table([](PartialInfo& i) { i.ranges.clear(); });
  table([](PartialInfo& i) { i.ranges[1].end_fl = 61 * S; });
  table([](PartialInfo& i) { i.ranges[1].start_fl = 4 * S; });
  table([](PartialInfo& i) { i.ranges[0].start_fl = -1; });
  table([](PartialInfo& i) { i.ranges[0] = {5 * S, 5 * S}; });
  table([](PartialInfo& i) { i.extension = "a/b"; });
  table([](PartialInfo& i) { i.fingerprint = "../../x"; });
}

#if !defined(AC_HAVE_FFMPEG)
TEST(PartialMedia, WithoutFFmpeg) {
  const PartialPlan p = plan_partial("x.mp4", {{0, S}}, CancelToken());
  EXPECT_EQ(p.code, AC_ERR_NOT_IMPLEMENTED);
  EXPECT_NE(p.message, "");
}
#endif

#if defined(AC_HAVE_FFMPEG)

// --- the same pictures and sound --------------------------------------------------------

struct Case {
  const char* name;
  const char* fixture;
  const char* file;
  void (*edit)(Recipe&);
};
const char* const kAvc = "h264_bframes_2s.mp4";
const char* const kHevc = "hevc_opengop_2s.mp4";
const Case kCases[] = {
    {"MdatFirst", kAvc, "a.mov", [](Recipe&) {}},
    {"MoovFirst", kAvc, "b.mov", [](Recipe& r) { r.options = "movflags=faststart"; }},
    {"HevcOpenGop", kHevc, "c.mov", [](Recipe&) {}},
    {"VariableFrameRate", kAvc, "d.mov", [](Recipe& r) { r.vfr = true; }},
    {"EditList", kAvc, "e.mov", [](Recipe& r) { r.delay_ms = 700; }},
    {"SoundInLumps", kAvc, "f.mov", [](Recipe& r) { r.sound_every = 8; }},
    {"SoundWithHoles", kAvc, "g.mov", [](Recipe& r) { r.vfr = r.sound_gaps = true; }},
    {"PictureOnly", kAvc, "h.mov", [](Recipe& r) { r.audio = false; }},
    {"Matroska", kAvc, "i.mkv", [](Recipe& r) { r.format = "matroska"; }},
    {"MatroskaHevc", kHevc, "j.mkv", [](Recipe& r) { r.format = "matroska"; }},
};

class PartialMediaFrames : public ::testing::TestWithParam<Case> {};

TEST_P(PartialMediaFrames, Same) {
  const Case& c = GetParam();
  TempDir tmp;
  Recipe r;
  c.edit(r);
  synthesize(c.fixture, r, tmp.path / c.file);
  if (HasFatalFailure()) return;
  check_file(tmp.path / c.file, tmp.path, true, true);
}
INSTANTIATE_TEST_SUITE_P(Files, PartialMediaFrames, ::testing::ValuesIn(kCases),
                         [](const ::testing::TestParamInfo<Case>& i) { return std::string(i.param.name); });

TEST(PartialMedia, SameSoundOfWav) {
  TempDir tmp;
  Recipe r;
  r.format = "wav";
  r.video = r.audio = false;
  synthesize("h264_bframes_2s.mp4", r, tmp.path / "a.wav");
  check_file(tmp.path / "a.wav", tmp.path, false, true);
}

TEST(PartialMedia, SomeFilesStayWhole) {
  TempDir tmp;
  const auto reason = [&](const fs::path& f, std::vector<TimeRange> used = {{10 * S, 11 * S}}) {
    const PartialPlan p = plan_partial(f, used, CancelToken());
    EXPECT_EQ(p.code, AC_OK) << p.message;
    return p.whole;
  };
  Recipe r;
  r.seconds = 30;
  synthesize("h264_bframes_2s.mp4", r, tmp.path / "a.mov");
  EXPECT_EQ(reason(tmp.path / "a.mov"), "");
  EXPECT_EQ(reason(tmp.path / "a.mov", {{0, 30 * S}}), "mostly_used");
  r.options = "movflags=frag_keyframe+empty_moov";
  synthesize("h264_bframes_2s.mp4", r, tmp.path / "b.mov");
  EXPECT_EQ(reason(tmp.path / "b.mov"), "no_index");
  // The cues are gone: "Cues" becomes a "Void" of the same size.
  r.options = "";
  r.seconds = 60;
  r.format = "matroska";
  synthesize("h264_bframes_2s.mp4", r, tmp.path / "c.mkv");
  EXPECT_EQ(reason(tmp.path / "c.mkv"), "");
  std::vector<uint8_t> d = read_all(tmp.path / "c.mkv");
  const uint8_t cues[] = {0x1C, 0x53, 0xBB, 0x6B};
  const auto at = std::find_end(d.begin(), d.end(), std::begin(cues), std::end(cues));
  ASSERT_NE(at, d.end());
  d.erase(at, d.end());
  write_all(tmp.path / "d.mkv", d);
  EXPECT_EQ(reason(tmp.path / "d.mkv"), "no_index");
  const fs::path fixtures = fs::u8path(AC_TEST_FIXTURES_DIR) / "media";
  EXPECT_EQ(reason(fixtures / "still_64x48.png", {{0, S}}), "unsupported");
  write_all(tmp.path / "x.mp4", std::vector<uint8_t>(5000, 7));
  EXPECT_EQ(reason(tmp.path / "x.mp4"), "unsupported");
  EXPECT_EQ(plan_partial(tmp.path / "none.mp4", {{0, S}}, CancelToken()).code, AC_ERR_NOT_FOUND);
  ac::core::CancelSource stop;
  stop.cancel();
  EXPECT_EQ(plan_partial(tmp.path / "a.mov", {{10 * S, 11 * S}}, stop.token()).code, AC_ERR_CANCELLED);
}

// --- scans -------------------------------------------------------------------------------

TEST(PartialMedia, ScansOnlyWhatIsThere) {
  TempDir tmp;
  synthesize("h264_bframes_2s.mp4", Recipe{}, tmp.path / "a.mov");
  const std::vector<TimeRange> used{{20 * S, 24 * S}, {40 * S, 41 * S}};
  const PartialPlan plan = plan_partial(tmp.path / "a.mov", used, CancelToken());
  ASSERT_EQ(plan.whole, "");
  const fs::path part = tmp.path / "a.acpart";
  write_partial(tmp.path / "a.mov", plan.info, part);

  const auto peaks = [&](const fs::path& f) {
    const WaveformSource src = identify_waveform_source(to_u8(f));
    EXPECT_EQ(src.code, AC_OK) << src.message;
    WaveformData data(src.fingerprint, to_u8(f), src.duration_fl, src.key, src.parts);
    std::string msg;
    EXPECT_EQ(generate_waveform(data, CancelToken(), [] { return true; }, [](const std::vector<int64_t>&) {}, &msg), AC_OK);
    EXPECT_TRUE(data.complete());
    std::vector<uint16_t> out(static_cast<size_t>(data.bucket_count0()));
    std::vector<uint8_t> ready(out.size());
    EXPECT_EQ(data.read(0, 0, static_cast<int32_t>(out.size()), out.data(), ready.data()), AC_OK);
    return out;
  };
  const auto was = peaks(tmp.path / "a.mov"), is = peaks(part);
  ASSERT_EQ(was.size(), is.size());
  size_t loud = 0;
  for (size_t i = 0; i < was.size(); ++i) {
    const int64_t a = static_cast<int64_t>(i) * 64 * (S / 48000), b = a + 64 * (S / 48000);
    bool inside = false, outside = true;
    for (const TimeRange& t : plan.info.ranges) {
      inside = inside || (a >= t.start_fl && b <= t.end_fl);
      outside = outside && (b <= t.start_fl || a >= t.end_fl);
    }
    if (inside) { ASSERT_NEAR(was[i], is[i], 60) << "bucket " << i; }  // AAC noise is random
    if (outside) { ASSERT_EQ(is[i], 0) << "bucket " << i; }
    loud += inside && is[i] > 0 ? 1 : 0;
  }
  EXPECT_GT(loud, 5000u);

  ThumbnailRequest req;
  req.locator = to_u8(part);
  req.times = {0, 21 * S, 30 * S, 41 * S, 59 * S};
  req.max_width = req.max_height = 64;
  std::map<int32_t, std::vector<uint8_t>> pictures, all;
  auto o = generate_thumbnails(req, nullptr, CancelToken(), [&](Thumbnail&& t) { pictures[t.index] = t.pixels; }, [](double) {});
  EXPECT_EQ(o.code, AC_OK) << o.message;
  req.locator = to_u8(tmp.path / "a.mov");
  o = generate_thumbnails(req, nullptr, CancelToken(), [&](Thumbnail&& t) { all[t.index] = t.pixels; }, [](double) {});
  EXPECT_EQ(o.code, AC_OK) << o.message;
  ASSERT_EQ(pictures.size(), 2u);
  for (const int32_t i : {1, 3}) EXPECT_TRUE(pictures[i] == all[i]) << i;

  ExtractRequest x;
  x.locator = to_u8(part);
  x.start_fl = 21 * S;
  x.end_fl = 23 * S;
  x.out_path = to_u8(tmp.path / "x");
  EXPECT_EQ(extract_audio(x, CancelToken(), [](double) {}).code, AC_OK);
  x.end_fl = 30 * S;
  x.out_path = to_u8(tmp.path / "y");
  const ExtractOutcome out = extract_audio(x, CancelToken(), [](double) {});
  EXPECT_EQ(out.code, AC_ERR_MEDIA_OFFLINE);
  EXPECT_EQ(out.message.rfind("partial_media_range", 0), 0u) << out.message;
}

// Reads that start in a gap or cross one: silence there, the sound elsewhere.
TEST(PartialMedia, SoundAroundGaps) {
  TempDir tmp;
  synthesize("h264_bframes_2s.mp4", Recipe{}, tmp.path / "a.mov");
  const PartialPlan plan = plan_partial(tmp.path / "a.mov", {{20 * S, 21 * S}, {26 * S, 27 * S}}, CancelToken());
  ASSERT_EQ(plan.whole, "");
  write_partial(tmp.path / "a.mov", plan.info, tmp.path / "a.acpart");
  std::unique_ptr<ac::audio::FfmpegAudioReader> a, b;
  std::string msg;
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(to_u8(tmp.path / "a.mov"), &a, &msg), AC_OK);
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(to_u8(tmp.path / "a.acpart"), &b, &msg), AC_OK);
  const int n = 48000 * 20;
  const int64_t from = 48000 * 12;
  std::vector<float> x(2 * n), y(2 * n);
  // The decoder adds its own noise to AAC: only after the same jumps is it the same.
  for (const int s : {18, 24}) ASSERT_TRUE(a->read(s * 48000, 5 * 48000, x.data() + 2 * (s - 12) * 48000));
  ASSERT_TRUE(b->read(from, n, y.data()));
  size_t bad = 0;
  for (int i = 0; i < n; ++i) {
    const int64_t s = from + i;
    const bool there = (s >= 18 * 48000 && s < 23 * 48000) || (s >= 24 * 48000 && s < 29 * 48000);
    bad += y[2 * i] == (there ? x[2 * i] : 0.0f) ? 0 : 1;
  }
  EXPECT_EQ(bad, 0u);
  // And back again.
  std::vector<float> z(2 * 4800), w(2 * 4800);
  ASSERT_TRUE(a->read(19 * 48000, 4800, w.data()));
  ASSERT_TRUE(b->read(19 * 48000, 4800, z.data()));
  EXPECT_TRUE(z == w);
  EXPECT_GT(*std::max_element(z.begin(), z.end()), 0.01f);
}

// Damaged bytes behind a good table: errors or wrong pictures, but no crash and
// no endless reading.
TEST(PartialMedia, DamagedMediaDoesNotCrash) {
  TempDir tmp;
  Recipe r;
  r.seconds = 20;
  for (const char* format : {"mov", "matroska"}) {
    r.format = format;
    synthesize("h264_bframes_2s.mp4", r, tmp.path / "a.bin");
    PartialPlan plan = plan_partial(tmp.path / "a.bin", {{8 * S, 9 * S}}, CancelToken());
    ASSERT_EQ(plan.whole, "");
    write_partial(tmp.path / "a.bin", plan.info, tmp.path / "a.acpart");
    const std::vector<uint8_t> good = read_all(tmp.path / "a.acpart");
    const size_t head = static_cast<size_t>(plan.info.header_bytes());
    std::mt19937 random(11);
    for (int round = 0; round < 25; ++round) {
      std::vector<uint8_t> bad = good;
      // Near the start and the end, where the tables of the container are, too.
      for (int k = 0; k < 40; ++k) {
        const size_t span = bad.size() - head, area = k % 3 == 0 ? span : std::min<size_t>(span, 4000);
        const size_t i = random() % area;
        bad[k % 3 == 1 ? bad.size() - 1 - i : head + i] = static_cast<uint8_t>(random());
      }
      const fs::path f = tmp.path / "bad.acpart";
      write_all(f, bad);
      probe_media(to_u8(f), CancelToken());
      plan_partial(f, {{8 * S, 8 * S + S / 2}}, CancelToken());
      std::string msg;
      std::unique_ptr<VideoDecoder> dec;
      DecoderOptions o;
      o.prefer_hw = false;
      if (VideoDecoder::open(to_u8(f), o, &dec, &msg) == AC_OK) {
        dec->seek(7 * S, &msg);
        for (int i = 0; i < 200 && dec->next(&msg) == VideoDecoder::Status::Frame; ++i) {
        }
      }
      std::unique_ptr<ac::audio::FfmpegAudioReader> a;
      if (ac::audio::FfmpegAudioReader::open(to_u8(f), &a, &msg) == AC_OK) {
        std::vector<float> buf(2 * 48000);
        a->read(7 * 48000, 48000, buf.data());
      }
    }
  }
}

// Any recordings of this machine: AUTOCUT_PARTIAL_DIR=<folder>.
TEST(PartialMedia, FilesOfAFolder) {
  const char* dir = std::getenv("AUTOCUT_PARTIAL_DIR");
  if (dir == nullptr) GTEST_SKIP() << "AUTOCUT_PARTIAL_DIR is not set";
  TempDir tmp;
  for (const auto& e : fs::directory_iterator(ac::persist::u8_path(dir))) {
    if (!e.is_regular_file()) continue;
    SCOPED_TRACE(to_u8(e.path().filename()));
    if (probe_media(to_u8(e.path()), CancelToken()).code != AC_OK) continue;
    const Json p = probe(e.path());

    const int64_t d = p["durationFl"].get<int64_t>();
    const std::vector<TimeRange> used{{0, S / 2}, {d * 4 / 10, d * 4 / 10 + S}, {d * 7 / 10, d * 7 / 10 + 3 * S / 2}, {d - S / 2, d}};
    const auto t0 = std::chrono::steady_clock::now();
    const PartialPlan plan = plan_partial(e.path(), used, CancelToken());
    const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
    ASSERT_EQ(plan.code, AC_OK) << plan.message;
    std::printf("%-28s %6.1f ms  ", to_u8(e.path().filename()).c_str(), ms);
    if (!plan.whole.empty()) {
      std::printf("whole: %s\n", plan.whole.c_str());
      continue;
    }
    std::printf("%5.1f %% of %.1f MB in %zu pieces\n",
                100.0 * static_cast<double>(plan.info.file_bytes()) / static_cast<double>(plan.info.original_bytes),
                static_cast<double>(plan.info.original_bytes) / 1e6, plan.info.segments.size());
    const fs::path part = tmp.path / "x.acpart";
    write_partial(e.path(), plan.info, part);
    expect_same(e.path(), part, plan.info, p["video"].is_object(), p["audio"].is_object());
    // Cut again out of the partial file.
    const std::vector<TimeRange> less{{d * 7 / 10 + S / 4, d * 7 / 10 + S / 2}};
    const PartialPlan again = plan_partial(part, less, CancelToken());
    ASSERT_EQ(again.code, AC_OK) << again.message;
    ASSERT_EQ(again.whole, "");
    EXPECT_LT(again.info.file_bytes(), plan.info.file_bytes());
    write_partial(part, again.info, tmp.path / "y.acpart");
    expect_same(e.path(), tmp.path / "y.acpart", again.info, p["video"].is_object(), p["audio"].is_object());
  }
}

#endif
