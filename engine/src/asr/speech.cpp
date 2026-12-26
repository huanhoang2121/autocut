#include "asr/speech.h"

#include <algorithm>
#include <future>
#include <set>

#include "core/flicks.h"

namespace ac::asr {
namespace {

constexpr int64_t kFl = core::kFlicksPerSecond;
constexpr int64_t kFlPerSample = kFl / kSampleRate;
constexpr int64_t kWordGap = kFl / 2;
constexpr int64_t kContext = 2 * kFl;    // heard around a block, so that its edges are right
constexpr int64_t kBlock = 120 * kFl;    // saved, reported and cancelled at least this often
constexpr int64_t kNear = 5 * kFl;       // ranges closer than this are read in one go
constexpr int64_t kSliver = kFl / 50;    // less than one window of the detector: nothing to find

bool is_filler(const std::string& word) {
  static const std::set<std::string> fillers{
      "à", "ạ", "ư", "ừ", "ờ", "ơ", "ừm", "ưm", "ờm", "ùm", "um", "ừmm", "hừm", "hưm", "hm", "hmm", "ha", "há", "haha", "hì", "hihi",
      "hehe", "a", "ah", "uh", "uhm"};
  return fillers.count(word_key(word)) > 0;
}

std::vector<TimeRange> ranges_of(const std::vector<Covered>& covered) {
  std::vector<TimeRange> out;
  for (const Covered& c : covered) out.push_back({c.a, c.b});
  return joined(std::move(out));
}

std::vector<TimeRange> without(const std::vector<TimeRange>& from, const std::vector<Covered>& covered) {
  std::vector<TimeRange> out;
  for (const TimeRange& r : from)
    for (const Covered& m : missing_ranges(covered, r.a, r.b))
      if (m.b - m.a >= std::min(kSliver, r.b - r.a)) out.push_back({m.a, m.b});
  return out;
}

struct Block {  // read in one go; only `parts` are kept
  int64_t a = 0, b = 0;
  std::vector<TimeRange> parts;
};

std::vector<Block> blocks_of(const std::vector<TimeRange>& ranges) {
  std::vector<Block> out;
  for (const TimeRange& r : ranges) {
    for (int64_t pos = r.a; pos < r.b;) {
      const bool near = !out.empty() && pos - out.back().b < kNear && pos + kFl - out.back().a <= kBlock;
      if (!near) out.push_back({pos, pos, {}});
      Block& block = out.back();
      const int64_t end = std::min(r.b, block.a + kBlock);
      block.parts.push_back({pos, end});
      block.b = pos = end;
    }
  }
  return out;
}

// The detector goes through the sound step by step: long sound is split between
// threads, each one starts a little early and ends a little late.
bool detect_in_parts(SpeechDetector& detector, const float* samples, int64_t count, int threads, std::vector<Span>* out) {
  constexpr int64_t kPart = 30 * kSampleRate, kAround = kContext / kFlPerSample;
  const int64_t parts = std::clamp<int64_t>(count / kPart, 1, std::max(1, threads));
  if (parts == 1) return detector.detect(samples, count, out);
  struct Part {
    bool ok = false;
    std::vector<Span> spans;
  };
  std::vector<std::future<Part>> work;
  for (int64_t i = 0; i < parts; ++i) {
    work.push_back(std::async(std::launch::async, [&detector, samples, count, parts, i] {
      const int64_t a = count * i / parts, b = count * (i + 1) / parts;
      const int64_t from = std::max<int64_t>(0, a - kAround), to = std::min(count, b + kAround);
      Part p;
      std::vector<Span> found;
      p.ok = detector.detect(samples + from, to - from, &found);
      for (const Span& s : found) {
        const Span here{std::max(a, from + s.a), std::min(b, from + s.b)};
        if (here.b > here.a) p.spans.push_back(here);
      }
      return p;
    }));
  }
  bool ok = true;
  for (auto& w : work) {
    const Part p = w.get();
    ok = ok && p.ok;
    out->insert(out->end(), p.spans.begin(), p.spans.end());
  }
  return ok;
}

}  // namespace

std::vector<TimeRange> joined(std::vector<TimeRange> ranges, int64_t gap) {
  std::sort(ranges.begin(), ranges.end(), [](const auto& x, const auto& y) { return x.a < y.a; });
  std::vector<TimeRange> out;
  for (const TimeRange& r : ranges) {
    if (r.b <= r.a) continue;
    if (!out.empty() && r.a - out.back().b <= gap) out.back().b = std::max(out.back().b, r.b);
    else out.push_back(r);
  }
  return out;
}

std::vector<TimeRange> intersection(const std::vector<TimeRange>& a, const std::vector<TimeRange>& b) {
  std::vector<TimeRange> out;
  for (size_t i = 0, k = 0; i < a.size() && k < b.size();) {
    const int64_t lo = std::max(a[i].a, b[k].a), hi = std::min(a[i].b, b[k].b);
    if (hi > lo) out.push_back({lo, hi});
    if (a[i].b < b[k].b) ++i;
    else ++k;
  }
  return out;
}

std::vector<TimeRange> speech_of_words(std::vector<Word> words) {
  drop_false_phrases(&words, default_false_phrases());
  std::vector<TimeRange> out;
  bool real = false;  // the last range has a word that is no filler
  for (const Word& w : words) {
    if (out.empty() || w.start_fl - out.back().b > kWordGap) {
      if (!out.empty() && !real) out.pop_back();
      out.push_back({w.start_fl, w.end_fl});
      real = false;
    }
    out.back().b = std::max(out.back().b, w.end_fl);
    real = real || !is_filler(w.text);
  }
  if (!out.empty() && !real) out.pop_back();
  return out;
}

std::string activity_version(const std::string& bundle_version) {
  return bundle_version.empty() ? "vad1" : bundle_version + "-vad1";
}

KnownSpeech known_speech(const TranscriptStore& store, const std::string& bundle_version, const std::string& fingerprint,
                         const std::vector<TimeRange>& wanted) {
  KnownSpeech out;
  out.missing = joined(wanted);
  if (fingerprint.empty()) return out;
  const auto use = [&](const std::string& version, bool transcript) {
    if (out.missing.empty() || version.empty()) return false;
    const std::vector<Covered> have = store.load(version, fingerprint);
    const std::vector<TimeRange> here = intersection(out.missing, ranges_of(have));
    if (here.empty()) return false;
    for (const Covered& c : have) {
      std::vector<TimeRange> found;
      if (transcript) found = speech_of_words(c.words);
      else
        for (const Word& w : c.words) found.push_back({w.start_fl, w.end_fl});
      for (const TimeRange& r : intersection(joined(std::move(found)), here)) out.speech.push_back(r);
    }
    out.missing = without(out.missing, have);
    return true;
  };
  out.transcript = use(bundle_version, true);
  out.activity = use(activity_version(bundle_version), false);
  out.speech = joined(std::move(out.speech));
  return out;
}

SpeechScan scan_speech(const std::vector<TimeRange>& missing, int64_t media_fl, const AudioSource& audio, SpeechDetector& detector,
                       const TranscriptStore* store, const std::string& bundle_version, const std::string& fingerprint,
                       const core::CancelToken& cancel, const std::function<void(int64_t)>& done, int threads) {
  SpeechScan out;
  const std::string version = activity_version(bundle_version);
  const bool keep = store != nullptr && !fingerprint.empty();
  std::vector<Covered> have;
  if (keep) have = store->load(version, fingerprint);
  std::vector<float> pcm;
  int64_t finished = 0;
  for (const Block& block : blocks_of(joined(missing))) {
    if (cancel.cancelled()) return {AC_ERR_CANCELLED, "cancelled", {}};
    const int64_t lo = std::max<int64_t>(0, block.a - kContext) / kFlPerSample;
    int64_t end = block.b + kContext;
    if (media_fl > 0) end = std::min(end, std::max(block.b, media_fl));
    const int64_t n = std::max<int64_t>(1, end / kFlPerSample - lo);
    pcm.assign(static_cast<size_t>(n), 0.0f);
    if (!audio(lo, n, pcm.data())) return {AC_ERR_DECODER, "cannot read the audio", {}};
    if (cancel.cancelled()) return {AC_ERR_CANCELLED, "cancelled", {}};
    std::vector<Span> spans;
    if (!detect_in_parts(detector, pcm.data(), n, threads, &spans)) return {AC_ERR_INTERNAL, "voice activity detection failed", {}};
    std::vector<TimeRange> heard;
    for (const Span& s : spans) heard.push_back({(lo + s.a) * kFlPerSample, (lo + s.b) * kFlPerSample});
    heard = joined(std::move(heard));
    for (const TimeRange& part : block.parts) {
      Covered piece{part.a, part.b, {}};
      for (const TimeRange& r : intersection(heard, {part})) {
        out.speech.push_back(r);
        Word w;
        w.text = "-";  // no words: only where they are
        w.start_fl = r.a;
        w.end_fl = r.b;
        piece.words.push_back(std::move(w));
      }
      add_covered(&have, std::move(piece));
      finished += part.b - part.a;
    }
    if (keep) store->save(version, fingerprint, have);
    if (done) done(finished);
  }
  out.speech = joined(std::move(out.speech));
  return out;
}

}  // namespace ac::asr
