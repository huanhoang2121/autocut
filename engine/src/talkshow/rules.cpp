#include "talkshow/rules.h"

#include <algorithm>
#include <array>
#include <cmath>
#include <initializer_list>
#include <set>
#include <stdexcept>
#include <tuple>
#include <unordered_map>
#include <unordered_set>
#include <utility>

#include "text/unicode.h"

namespace ac::talkshow {
namespace {

constexpr int64_t kFl = core::kFlicksPerSecond;
constexpr int64_t kMs = core::kFlicksPerMillisecond;
constexpr int64_t kSentencePause = 800 * kMs;
constexpr int64_t kThoughtPause = 1500 * kMs;    // somebody finished what they wanted to say
constexpr int64_t kMinSectionFl = 30 * kFl;
constexpr int64_t kMinTalkFl = 60 * kFl;
// Brightness samples as evidence: a bright one is rare in talk (one just over
// the limit less so), a dark one is common elsewhere (scene changes of a game,
// dark pages). Going from one to the other and back must explain more than 30 s
// of bright or 75 s of dark samples.
constexpr double kOverInTalk = 0.8, kBrightInTalk = 2.4, kBrightOver = 12;
constexpr double kDarkElsewhere = 1.0, kSwitch = 7.5;
constexpr int64_t kOpeningFl = kLumaStepFl;      // brightness knows an edge no better than this
constexpr int64_t kBeforeNext = 100 * kMs;       // a clip ends this long before the next word
constexpr int64_t kSnapFl = 150 * kMs;
constexpr int64_t kMinCutFl = 1500 * kMs;
constexpr int64_t kTouchesFl = 250 * kMs;
constexpr int64_t kSongFl = 8 * kFl;
constexpr int64_t kSongAfterFl = 15 * kFl;       // the song starts this soon after the question
constexpr int64_t kSongSaidFl = 30 * kFl;        // .. or after "I will play this one for you"
constexpr int64_t kStraySongFl = 20 * kFl;       // music inside of an answer that ends the answer
constexpr int64_t kSilenceFl = 8 * kFl;
constexpr int64_t kResumeFl = 90 * kFl;          // how long a donation may interrupt an answer
constexpr int64_t kSideFl = 45 * kFl;            // .. and a question of the chat
constexpr int64_t kIntroFl = 15 * kFl;           // thanks for a donation come before its question
constexpr int64_t kAskFl = 30 * kFl;             // a story may come before what is asked
constexpr int64_t kAskPause = 5 * kFl;
constexpr int64_t kOverPause = 5 * kFl;          // silent this long after a full answer: it is over
constexpr int64_t kRereadFl = 45 * kFl;          // the same message is read once more
constexpr int64_t kMinChatFl = 5 * kFl;          // shorter leftovers are not worth a line
constexpr int64_t kGapNote = 4 * kFl;            // no word for this long: music or silence
constexpr double kHeldNote = 0.55;               // seconds per word when singing; speech is 0.2 to 0.35
constexpr double kMusicLoud = 0.85;              // part of the time with sound: speech has pauses

int64_t sec(double s) { return static_cast<int64_t>(std::llround(s * static_cast<double>(kFl))); }

std::vector<std::string> split(const std::string& s) {
  std::vector<std::string> out;
  std::string cur;
  for (const char c : s + " ") {
    if (c == ' ' || c == '\t' || c == '\n') {
      if (!cur.empty()) out.push_back(cur);
      cur.clear();
    } else {
      cur += c;
    }
  }
  return out;
}

// The marks at the end of a word ("rồi?!" -> "?!").
std::string marks(const std::string& word) {
  auto cps = text::utf8_decode(word);
  size_t n = cps.size();
  while (n > 0 && asr::word_key(text::utf8_encode({cps[n - 1]})).empty()) --n;
  return text::utf8_encode({cps.begin() + static_cast<std::ptrdiff_t>(n), cps.end()});
}

std::string upper_first(const std::string& word) {
  auto cps = text::utf8_decode(word);
  if (cps.empty() || asr::lower_cp(cps[0]) != cps[0]) return word;
  if (cps[0] >= 'a' && cps[0] <= 'z') {
    cps[0] -= 32;
  } else {
    for (const uint32_t u : text::vietnamese_letters())
      if (u != cps[0] && asr::lower_cp(u) == cps[0]) {
        cps[0] = u;
        break;
      }
  }
  return text::utf8_encode(cps);
}

bool in(const std::string& key, std::initializer_list<const char*> list) {
  return std::any_of(list.begin(), list.end(), [&](const char* s) { return key == s; });
}

bool is_filler(const std::string& k) {
  return in(k, {"à", "ờ", "ừ", "ừm", "um", "ơ", "ờm", "ừa", "hừm", "ấy", "dạ", "vâng", "ạ", "a", "ư"});
}

constexpr int kStar = -2, kMark = -3, kNever = -1;

struct Phrase {
  std::vector<int> ids;
  bool money = false;  // about a donation: a name in front of it, an amount behind
};

class Rows {  // words of the transcript as numbers, to compare them quickly
 public:
  int id(const std::string& key) const {
    const auto it = ids_.find(key);
    return it == ids_.end() ? kNever : it->second;
  }
  void add(const Word& w) {
    std::string k = asr::word_key(w.text);
    words.push_back(ids_.emplace(k, static_cast<int>(ids_.size())).first->second);
    asks.push_back(w.text.find('?') != std::string::npos);
    keys.push_back(std::move(k));
  }
  Phrase phrase(const std::string& s) const {
    Phrase p;
    for (const std::string& part : split(text::nfc(s))) {
      if (part == "*") {
        p.ids.push_back(kStar);
      } else if (part == "?") {
        p.ids.push_back(kMark);
      } else {
        const std::string k = asr::word_key(part);
        if (!k.empty()) p.ids.push_back(id(k));
        p.money = p.money || k == "donate" || k == "hộ" || k == "đồng";
      }
    }
    return p;
  }
  std::vector<Phrase> phrases(const std::vector<std::string>& list) const {
    std::vector<Phrase> out;
    for (const std::string& s : list) {
      Phrase p = phrase(s);
      if (!p.ids.empty()) out.push_back(std::move(p));
    }
    return out;
  }
  // End of the phrase when it starts at word i, else 0. Only words before `end`.
  size_t starts(const Phrase& p, size_t i, size_t end, size_t k = 0) const {
    if (k == p.ids.size()) return i;
    const int want = p.ids[k];
    if (want == kNever) return 0;
    if (want == kStar) {
      for (size_t skip = 0; skip <= 3 && i + skip <= end; ++skip)
        if (const size_t e = starts(p, i + skip, end, k + 1)) return e;
      return 0;
    }
    if (want == kMark) {  // on the word before, or on this one when it stands alone
      const size_t at = k == 0 ? i : i - 1;
      return at < end && asks[at] ? starts(p, at + 1, end, k + 1) : 0;
    }
    return i < end && words[i] == want ? starts(p, i + 1, end, k + 1) : 0;
  }
  // First place of any phrase in [a, b): {first, end} or {b, b}.
  std::pair<size_t, size_t> find(const std::vector<Phrase>& list, size_t a, size_t b) const {
    for (size_t i = a; i < b; ++i)
      for (const Phrase& p : list)
        if (const size_t e = starts(p, i, b)) return {i, e};
    return {b, b};
  }
  bool has(const std::vector<Phrase>& list, size_t a, size_t b) const { return find(list, a, b).first < b; }

  std::vector<int> words;
  std::vector<bool> asks;
  std::vector<std::string> keys;

 private:
  std::unordered_map<std::string, int> ids_;
};

struct Sentence {
  size_t first = 0, last = 0;  // words [first, last)
};

struct Question {
  size_t open = 0;   // sentence
  size_t head = 0;   // first word of the question itself
  size_t tail = 0;   // word after the question
  size_t end_s = 0;  // sentence the question ends in
  bool clear = false;
};

constexpr char kPaid = 1, kRead = 2, kCall = 3;  // "X donated ..", what follows, "hey ..", "I am 20 .."

struct Gone {  // sentences [a, b) that are cut out of an answer
  size_t a = 0, b = 0;
  const char* reason = "";
};

class Finder {
 public:
  Finder(const Input& in, const Rules& r) : in_(in), r_(r), m_(*in.measures) {}
  Result run();

 private:
  void take_words();
  void find_music();
  void find_sentences();
  void find_sections();
  void find_talk_end();
  void walk(const Range& section);
  size_t strip(size_t word, size_t end) const;
  size_t skip_amount(size_t word, size_t end) const;
  void find_messages();
  // What makes sentence s look like a new question.
  struct Sign {
    bool strong = false;  // a donation, a call, somebody introducing themselves
    bool money = false;
    bool weak = false;    // sounds like a question of a viewer
    bool any() const { return strong || weak; }
  };
  Sign sign(size_t s) const;
  bool by_viewer(size_t a, size_t b) const;
  bool by_host(size_t a, size_t b) const;
  bool reread(size_t s, const Question& q) const;
  Question question_at(size_t s, size_t end_s) const;
  size_t resumed(size_t s, const Question& q, size_t end_s, int64_t within) const;
  size_t replayed(size_t s, const Question& q, size_t end_s) const;
  const Range* song_after(const Question& q, size_t end_s) const;
  // Returns the sentence after the clip.
  size_t finish(const Question& q, size_t last_s, std::vector<Gone> gone, const Range* song);
  void leftover(size_t a, size_t b);
  void drop(const Range& range, const char* reason);
  std::string title(const Question& q, bool* fits) const;
  std::string shorter_title(std::vector<std::string> words) const;
  void choose();
  void long_version();
  int64_t start_edge(size_t word, bool* clear) const;
  int64_t end_edge(size_t last, bool* clear) const;
  int64_t snap(int64_t at, int64_t lo, int64_t hi, bool* clear) const;
  int64_t out_of_words(int64_t at) const;
  double loud_part(int64_t a, int64_t b) const;

  int64_t from(size_t s) const { return w_[s_[s].first].start_fl; }
  int64_t to(size_t s) const { return w_[s_[s].last - 1].end_fl; }
  int64_t pause_after(size_t s) const { return s + 1 < s_.size() ? from(s + 1) - to(s) : INT64_MAX; }
  int64_t pause_before(size_t s) const { return s > 0 ? from(s) - to(s - 1) : INT64_MAX; }
  bool only_trailing(size_t s) const;
  bool answer_over(size_t s) const;
  bool in_music(int64_t t) const {
    return std::any_of(music_.begin(), music_.end(), [&](const Range& m) { return t >= m.a && t < m.b; });
  }

  const Input& in_;
  const Rules& r_;
  const Measures& m_;
  Result out_;
  std::vector<Word> w_;
  Rows rows_;
  std::vector<Range> invented_;       // where the recogniser made something up
  std::vector<uint32_t> loud_sum_;    // loud frames before frame i
  double speech_db_ = -30;
  std::vector<Range> music_;
  std::vector<Sentence> s_;
  std::vector<char> message_;         // per word: kPaid, kRead, kCall or 0 starts here
  size_t end_s_ = 0;                  // sentence with which the talk is over
  std::vector<Phrase> paid_, strong_, weak_, asks_, only_said_, viewer_, lead_, trailing_, answer_end_, song_, suggest_, phone_, talk_end_, long_drop_;
  std::vector<Range> not_long_;       // left out of the long version
  std::vector<Range> answered_songs_;
  int64_t last_end_ = 0;              // end of the last answer, however long
};

// ---------------------------------------------------------------------------
// Words, music, sentences, sections
// ---------------------------------------------------------------------------
void Finder::take_words() {
  std::vector<Word> raw = *in_.words;
  std::stable_sort(raw.begin(), raw.end(), [](const Word& a, const Word& b) { return a.start_fl < b.start_fl; });
  raw.erase(std::remove_if(raw.begin(), raw.end(),
                           [&](const Word& w) { return w.start_fl >= m_.duration_fl || asr::word_key(w.text).empty(); }),
            raw.end());
  for (size_t i = 0; i < raw.size(); ++i) {  // words never overlap
    raw[i].end_fl = std::max(raw[i].end_fl, raw[i].start_fl + 1);
    raw[i].end_fl = std::min(raw[i].end_fl, i + 1 < raw.size() ? raw[i + 1].start_fl : m_.duration_fl);
  }
  w_ = raw;
  asr::drop_false_phrases(&w_, asr::default_false_phrases());
  size_t k = 0;
  for (const Word& w : raw) {
    if (k < w_.size() && w_[k].start_fl == w.start_fl && w_[k].text == w.text) {
      ++k;
    } else if (!invented_.empty() && w.start_fl - invented_.back().b < 2 * kFl) {
      invented_.back().b = w.end_fl;
    } else {
      invented_.push_back({w.start_fl, w.end_fl});
    }
  }
  asr::apply_names(&w_, in_.names);
  for (const Word& w : w_) rows_.add(w);

  // Loudness of speech: the median of what is under words.
  std::array<int64_t, 256> count{};
  int64_t total = 0;
  const auto frames = static_cast<int64_t>(m_.loud.size());
  for (const Word& w : w_)
    for (int64_t f = w.start_fl / kLoudStepFl; f < std::min(frames, w.end_fl / kLoudStepFl + 1); ++f, ++total)
      ++count[m_.loud[static_cast<size_t>(f)]];
  int64_t seen = 0;
  for (size_t v = 0; v < count.size() && total > 0; ++v) {
    seen += count[v];
    if (seen * 2 >= total) {
      speech_db_ = -0.5 * static_cast<double>(v);
      break;
    }
  }
  const double above = std::max(speech_db_ - 18, -55.0);
  loud_sum_.assign(m_.loud.size() + 1, 0);
  for (size_t f = 0; f < m_.loud.size(); ++f)
    loud_sum_[f + 1] = loud_sum_[f] + (-0.5 * m_.loud[f] > above ? 1u : 0u);
}

double Finder::loud_part(int64_t a, int64_t b) const {
  for (const Range& r : invented_)  // recognisers invent text on music
    if (std::min(b, r.b) - std::max(a, r.a) > (b - a) / 2) return 1;
  const auto n = static_cast<int64_t>(m_.loud.size());
  const int64_t x = std::clamp<int64_t>(a / kLoudStepFl, 0, n), y = std::clamp<int64_t>(b / kLoudStepFl, 0, n);
  if (y <= x) return 0;
  return static_cast<double>(loud_sum_[static_cast<size_t>(y)] - loud_sum_[static_cast<size_t>(x)]) / static_cast<double>(y - x);
}

// Music is sound without words (or with invented ones), and lyrics: few words,
// held long, without the short silences of speech.
void Finder::find_music() {
  if (!m_.has_sound()) return;
  const size_t n = w_.size();
  // Slot i: from word i to the next one. Slot n: before the first word.
  const auto slot = [&](size_t i) -> Range {
    if (i == n) return {0, n > 0 ? w_[0].start_fl : m_.duration_fl};
    return {w_[i].start_fl, i + 1 < n ? w_[i + 1].start_fl : std::max(m_.duration_fl, w_[i].end_fl)};
  };
  const auto gap = [&](size_t i) -> Range { return i == n ? slot(i) : Range{w_[i].end_fl, slot(i).b}; };
  std::vector<Range> found;
  const auto add = [&](const Range& r) {
    if (r.b <= r.a) return;
    if (!found.empty() && r.a - found.back().b < 2 * kFl) {
      found.back().b = std::max(found.back().b, r.b);
    } else {
      found.push_back(r);
    }
  };
  if (gap(n).b - gap(n).a >= kGapNote && loud_part(gap(n).a, gap(n).b) >= 0.7) add(gap(n));
  for (size_t i = 0; i < n; ++i) {
    const Range g = gap(i);
    if (g.b - g.a >= kGapNote) {
      // The music may stop long before somebody speaks: whole seconds with sound.
      Range part{0, 0};
      for (int64_t t = g.a; t < g.b; t += kFl) {
        const int64_t e = std::min(g.b, t + kFl);
        if (loud_part(t, e) < 0.5) continue;
        if (part.b == 0) {
          part = {t, e};
        } else if (t - part.b <= 2 * kFl) {
          part.b = e;
        } else {
          if (part.b - part.a >= kGapNote) add(part);
          part = {t, e};
        }
      }
      if (part.b - part.a >= kGapNote) add(part);
      continue;
    }
    size_t a = i, b = i + 1;
    while (a > 0 && i - a < 2 && slot(a - 1).b - w_[a - 1].end_fl < kGapNote) --a;
    while (b < n && b - i < 3 && slot(b).b - w_[b].end_fl < kGapNote) ++b;
    const int64_t x = w_[a].start_fl, y = slot(b - 1).b;
    const auto held = [&](int64_t from_fl, int64_t to_fl, size_t count) {
      return static_cast<double>(to_fl - from_fl) >= kHeldNote * static_cast<double>(count) * static_cast<double>(kFl) &&
             loud_part(from_fl, to_fl) >= kMusicLoud;
    };
    if (held(x, y, b - a)) {
      add(slot(i));
    } else if (held(w_[i].start_fl, w_[i].end_fl, 1)) {  // the first and the last notes have others on one side only
      size_t first = i, last = i;
      while (first > 0 && i - first < 4 && slot(first - 1).b - w_[first - 1].end_fl < kGapNote) --first;
      while (last + 1 < n && last - i < 4 && slot(last).b - w_[last].end_fl < kGapNote) ++last;
      if (i - first == 4 && held(w_[first].start_fl, w_[i].end_fl, 5)) add({w_[i].start_fl, w_[i].end_fl});
      else if (last - i == 4 && held(w_[i].start_fl, w_[last].end_fl, 5)) add(slot(i));
    }
  }
  for (const Range& r : found)
    if (r.b - r.a >= kSongFl) music_.push_back(r);
}

// Messages of viewers often begin in the middle of what the recogniser writes
// as one sentence: "... đủ tiền nhà, Minh Vũ đã donate 50.000 đồng cho bạn anh ơi ...".
void Finder::find_messages() {
  const size_t n = w_.size();
  message_.assign(n + 1, 0);
  const auto ends = [&](size_t i) { return i == 0 || asr::ends_sentence(w_[i - 1].text) || w_[i].start_fl - w_[i - 1].end_fl >= kSentencePause; };
  const auto amount = [&](size_t i) {
    return rows_.keys[i].find_first_of("0123456789") != std::string::npos ||
           in(rows_.keys[i], {"nghìn", "ngàn", "triệu", "trăm", "mươi", "mười", "một", "hai", "ba", "bốn", "năm", "sáu", "bảy", "tám", "chín", "cả"});
  };
  const auto capital = [&](size_t i) {
    const auto cps = text::utf8_decode(w_[i].text);
    return !cps.empty() && asr::lower_cp(cps[0]) != cps[0];
  };
  for (size_t i = 0; i < n; ++i) {
    for (const Phrase& p : strong_) {
      const size_t e = rows_.starts(p, i, n);
      if (e == 0) continue;
      if (p.money && rows_.keys[i] == "đồng") {  // the voice says who, how much, "đồng cho bạn"
        size_t a = i;
        while (a > 0 && i - a < 6 && !ends(a) && amount(a - 1)) --a;
        if (a == i) continue;  // "mấy đồng cho bạn"
        size_t verb = a;       // "đã donate", or whatever was heard instead
        for (size_t k = 0; k < 4 && verb > 0 && !ends(verb); ++k)
          if (--verb, rows_.keys[verb] == "đã") break;
        if (rows_.keys[verb] == "đã") {
          a = verb;
          while (a > 0 && verb - a < 4 && !ends(a) && capital(a - 1)) --a;
        }
        message_[a] = kPaid;
        message_[e] = kRead;
      } else if (!p.money) {
        const std::string& last = rows_.keys[e - 1];
        if (last == "ơi") {
          if (i > 0 && in(rows_.keys[i - 1], {"cô", "ơi"})) continue;  // "cô chú ơi": not said to the host
          bool asks = ends(i) || message_[i] == kRead;
          for (size_t k = i; k-- > 0 && !asks && is_filler(rows_.keys[k]);) asks = ends(k);
          for (size_t k = e; k < std::min(n, e + 3); ++k) asks = asks || in(rows_.keys[k], {"em", "cháu", "con"});
          if (!asks) continue;
        } else if (last == "tuổi" && !(ends(i) || message_[i] == kRead)) {
          const auto comma = [&](size_t k) { return marks(w_[k].text).find(',') != std::string::npos; };
          if (!comma(i - 1) || !comma(e - 1)) continue;  // "nếu em 26 tuổi": the host about the viewer
        }
        if (message_[i] == 0) message_[i] = kCall;
      }
    }
  }
}

void Finder::find_sentences() {
  size_t next = 0;  // music
  for (size_t i = 0; i < w_.size(); ++i) {
    bool fresh = i == 0 || message_[i] != 0 || asr::ends_sentence(w_[i - 1].text) || w_[i].start_fl - w_[i - 1].end_fl >= kSentencePause;
    while (!fresh && next < music_.size() && music_[next].b <= w_[i - 1].start_fl) ++next;
    if (!fresh && next < music_.size())  // a song begins or ends here
      fresh = (w_[i - 1].start_fl < music_[next].a) != (w_[i].start_fl < music_[next].a) ||
              (w_[i - 1].start_fl < music_[next].b) != (w_[i].start_fl < music_[next].b);
    if (fresh) s_.push_back({i, i});
    s_.back().last = i + 1;
  }
}

void Finder::find_sections() {
  const int64_t end = m_.duration_fl;
  std::vector<Section> runs;
  const auto count = std::min(static_cast<int64_t>(m_.luma.size()), (end + kLumaStepFl - 1) / kLumaStepFl);
  if (r_.use_brightness && count > 0) {
    // The cheapest way to call every sample talk or something else.
    std::vector<std::array<bool, 2>> switched(static_cast<size_t>(count));  // came from the other state
    std::array<double, 2> cost{0, 0};                                       // [0] something else, [1] talk
    for (size_t i = 0; i < switched.size(); ++i) {
      const double over = m_.luma[i] - r_.dark_below;
      const bool dark = over < 0;
      const double in_talk = dark ? 0 : kOverInTalk + (kBrightInTalk - kOverInTalk) * std::min(1.0, over / kBrightOver);
      const std::array<double, 2> before = cost;
      for (size_t k = 0; k < 2; ++k) {
        switched[i][k] = i > 0 && before[1 - k] + kSwitch < before[k];
        cost[k] = (switched[i][k] ? before[1 - k] + kSwitch : before[k]) + (k == 1 ? in_talk : dark ? kDarkElsewhere : 0);
      }
    }
    size_t state = cost[1] <= cost[0] ? 1 : 0;
    int64_t until = end;
    for (int64_t i = count - 1; i >= 0; --i) {
      const bool first = i == 0 || switched[static_cast<size_t>(i)][state];
      if (!first) continue;
      runs.push_back({{i * kLumaStepFl, until}, state == 1});
      until = i * kLumaStepFl;
      state = 1 - state;
    }
    std::reverse(runs.begin(), runs.end());
  }
  // Short runs go to what is around them, short talk first.
  const auto absorb = [&](bool talk, int64_t shortest) {
    if (runs.size() < 2) return;
    std::vector<Section> joined;
    for (Section s : runs) {
      if (s.talk == talk && s.range.b - s.range.a < shortest) s.talk = !talk;
      if (!joined.empty() && joined.back().talk == s.talk) {
        joined.back().range.b = s.range.b;
      } else {
        joined.push_back(s);
      }
    }
    runs = std::move(joined);
  };
  absorb(true, kMinTalkFl);
  absorb(false, kMinSectionFl);
  // Nobody is cut off in the middle of a sentence.
  const auto paid = [&](size_t s) {
    return std::any_of(lead_.begin(), lead_.end(), [&](const Phrase& p) { return p.money && rows_.has({p}, s_[s].first, s_[s].last); });
  };
  for (size_t i = 1; i < runs.size(); ++i) {
    int64_t t = runs[i].range.a;
    if (runs[i].talk)  // the donation that opens the talk belongs to it
      for (size_t s = 0; s < s_.size() && from(s) < t; ++s)
        if (from(s) > t - kOpeningFl && paid(s)) {
          t = from(s);
          break;
        }
    for (size_t s = 0; s < s_.size() && from(s) < t; ++s)
      if (to(s) > t) {
        t = t - from(s) < to(s) - t ? from(s) : to(s);
        break;
      }
    runs[i - 1].range.b = runs[i].range.a = t;
  }
  runs.erase(std::remove_if(runs.begin(), runs.end(), [](const Section& s) { return s.range.b <= s.range.a; }), runs.end());
  int64_t talk = 0;
  for (const Section& s : runs) talk += s.talk ? s.range.b - s.range.a : 0;
  if (runs.empty() || (talk * 10 < end && !w_.empty())) {
    if (!runs.empty()) out_.warnings.push_back("no_talk_layout");
    runs = {{{0, end}, true}};
  }
  out_.sections = std::move(runs);
}

// ---------------------------------------------------------------------------
// Questions
// ---------------------------------------------------------------------------
size_t Finder::skip_amount(size_t word, size_t end) const {
  const auto digit = [&](size_t i) {
    const std::string& k = rows_.keys[i];
    return k.find_first_of("0123456789") != std::string::npos;
  };
  const auto unit = [&](size_t i) {
    return in(rows_.keys[i], {"k", "nghìn", "ngàn", "đồng", "triệu", "trăm", "vnd", "vnđ", "đ", "ca", "cành", "lít"});
  };
  const auto number = [&](size_t i) {
    return in(rows_.keys[i], {"một", "hai", "ba", "bốn", "năm", "sáu", "bảy", "tám", "chín", "mười", "mươi", "lăm", "tư", "chục"});
  };
  size_t e = word, sure = word;
  while (e < end && (digit(e) || unit(e) || number(e))) {
    ++e;
    if (digit(e - 1) || unit(e - 1)) sure = e;
  }
  if (sure == word && e - word >= 2) sure = e;
  while (sure < end && in(rows_.keys[sure], {"với", "nội", "dung", "lời", "nhắn", "là"}) &&
         !(rows_.keys[sure] == "nội" && sure + 2 < end && rows_.keys[sure + 2] == "chứa"))
    ++sure;
  return sure;
}

// Leaves out who donated what, "hey Pew" and fillers in front of a question.
size_t Finder::strip(size_t word, size_t end) const {
  for (bool again = true; again && word < end;) {
    again = false;
    for (size_t i = word; i < std::min(end, word + 14) && !again; ++i) {
      for (const Phrase& p : lead_) {
        const size_t e = rows_.starts(p, i, end);
        if (e == 0) continue;
        bool greeting = true;  // "dạ em chào anh ơi"
        for (size_t k = word; k < i; ++k)
          greeting = greeting && (is_filler(rows_.keys[k]) ||
                                  in(rows_.keys[k], {"em", "cháu", "con", "mình", "chào", "xin", "kính", "alo", "hello", "hi", "này"}));
        if (!p.money && !(greeting && i - word <= 4)) continue;
        word = p.money ? skip_amount(e, end) : e;
        again = true;
        break;
      }
    }
    while (word < end && is_filler(rows_.keys[word])) {
      ++word;
      again = true;
    }
  }
  return word;
}

bool Finder::by_viewer(size_t a, size_t b) const {
  return rows_.has(viewer_, a, b);
}

// The one who answers says "mày, tao" and "anh em"; nobody writes that to them.
bool Finder::by_host(size_t a, size_t b) const {
  for (size_t i = a; i < b; ++i)
    if (in(rows_.keys[i], {"tao", "mày"}) || (rows_.keys[i] == "anh" && i + 1 < b && rows_.keys[i + 1] == "em")) return true;
  return false;
}

Finder::Sign Finder::sign(size_t s) const {
  Sign g;
  const size_t a = s_[s].first, b = s_[s].last;
  g.money = message_[a] == kPaid || rows_.has(paid_, a, b);
  g.strong = g.money || message_[a] == kCall;
  g.weak = rows_.has(weak_, a, b) && !by_host(a, b);
  return g;
}

// The same message is read once more, from the start.
bool Finder::reread(size_t s, const Question& q) const {
  if (from(s) - w_[q.head].start_fl > kRereadFl) return false;
  size_t same = 0, seen = 0;
  for (size_t i = s_[s].first; i < s_[s].last && seen < 6; ++i, ++seen)
    for (size_t j = q.head; j < std::min(q.tail, q.head + 8); ++j)
      if (rows_.words[i] == rows_.words[j]) {
        ++same;
        break;
      }
  return seen >= 5 && same * 3 >= seen * 2;
}

Question Finder::question_at(size_t s, size_t end_s) const {
  Question q;
  q.open = q.end_s = s;
  q.head = s_[s].first;
  bool found = false;
  for (size_t k = s; k < end_s && k < s + 4 && !found; ++k) {
    if (k > s && from(k) - to(k - 1) > 10 * kFl) break;
    const size_t at = strip(s_[k].first, s_[k].last);
    if (at < s_[k].last) {
      q.head = at;
      q.end_s = k;
      found = true;
    }
  }
  q.tail = s_[q.end_s].last;
  if (!found) return q;
  // Thanks for the donation, or a question nobody waits for, come before the
  // message itself.
  if (sign(s).money || rows_.has(asks_, q.head, s_[q.end_s].last))
    for (size_t k = q.end_s + 1; k < end_s && from(k) - from(s) < kIntroFl; ++k) {
      if (message_[s_[k].first] == kPaid) break;
      if (message_[s_[k].first] != kCall || !(asr::ends_sentence(w_[s_[k].first - 1].text) || sign(s).money)) continue;
      const size_t at = strip(s_[k].first, s_[k].last);
      q.end_s = at < s_[k].last || k + 1 >= end_s ? k : k + 1;
      q.head = at < s_[k].last ? at : s_[q.end_s].first;
      q.tail = s_[q.end_s].last;
      break;
    }
  const bool viewer = sign(s).strong;
  size_t skipped = end_s;  // sentence of the host that asks something
  bool told = false;
  Question first;
  for (size_t k = q.end_s; k < end_s; ++k) {
    const size_t a = std::max(q.head, s_[k].first), b = s_[k].last;
    if (k > q.end_s) {
      if (message_[s_[k].first] == kPaid || (message_[s_[k].first] == kCall && reread(k, q))) break;
      const bool near = from(k) - w_[q.head].start_fl < sec(r_.merge_sec) && pause_before(k) < kThoughtPause;
      const bool story = from(k) - w_[q.head].start_fl < kAskFl && pause_before(k) < kAskPause && by_viewer(a, b) && !by_host(a, b);
      if (!near && !(viewer && story)) {
        if (pause_before(k) >= kAskPause || from(k) - w_[q.head].start_fl >= kAskFl) break;
        continue;
      }
    }
    if (!rows_.has(asks_, a, b)) {
      // Nothing was asked by the viewer so far: what they tell is the question.
      if (skipped < end_s && !told && b - a >= 8 && by_viewer(a, b) && !by_host(a, b)) {
        told = true;
        first.end_s = k;
        first.tail = b;
      }
      continue;
    }
    // "Cái gì nhở?": the host, before the message was read.
    if (viewer && (by_host(a, b) || in(rows_.keys[b - 1], {"nhỉ", "nhở"}) || !(by_viewer(a, b) || rows_.has(only_said_, a, b)))) {
      if (skipped == end_s) {
        skipped = k;
        first = q;
        first.end_s = k;
        first.tail = b;
        first.clear = b - q.head >= 3 && !(by_host(a, b) && !by_viewer(a, b));
      }
      continue;
    }
    if (skipped < end_s && !rows_.has(viewer_, q.head, s_[skipped].last) && from(k) - from(s) < kIntroFl) q.head = a;
    skipped = end_s;
    q.end_s = k;
    q.tail = b;
    q.clear = q.tail - q.head >= 3 && (viewer || by_viewer(q.head, q.tail)) && !(by_host(a, b) && !by_viewer(a, b));
    break;
  }
  return skipped < end_s ? first : q;
}

bool plain_word(const std::string& k) {
  static const std::unordered_set<std::string> v{
      "anh", "em", "chú", "cháu", "con", "mình", "bạn", "tôi", "ơi", "ạ", "là", "thì", "mà", "và", "có", "không", "cho", "của",
      "với", "đã", "đang", "sẽ", "được", "này", "đó", "kia", "ấy", "nó", "các", "những", "một", "hai", "ở", "đi", "ra", "vào",
      "lên", "cũng", "rồi", "nha", "nhé", "hỏi", "câu", "trả", "lời", "donate", "quay", "lại", "tiếp", "tục", "trở", "nãy", "gì",
      "sao", "nào", "thế", "nên", "rất", "như", "khi", "để", "từ", "đến", "thôi", "ok", "đấy", "pew", "nói", "nghìn", "đồng"};
  return k.empty() || is_filler(k) || v.count(k) > 0;
}

// Sentence with which an interrupted answer goes on, or 0. `s` interrupts.
size_t Finder::resumed(size_t s, const Question& q, size_t end_s, int64_t within) const {
  std::unordered_set<int> topic;
  for (size_t i = q.head; i < s_[s].first; ++i)
    if (!plain_word(rows_.keys[i])) topic.insert(rows_.words[i]);
  const Question other = question_at(s, end_s);
  for (size_t i = other.head; i < other.tail; ++i) topic.erase(rows_.words[i]);
  for (size_t k = s + 1; k < end_s && from(k) - from(s) <= within; ++k) {
    const size_t a = s_[k].first, b = s_[k].last;
    for (size_t i = a; i < std::min(b, a + 6); ++i) {
      const auto at = [&](size_t j) -> const std::string& {
        static const std::string none;
        return j < b ? rows_.keys[j] : none;
      };
      if (at(i) == "nãy" && at(i + 1) == "đang") return k;
      // "Rồi, tiếp tục": not "trái đất lại tiếp tục quay".
      bool leads = true;
      for (size_t j = a; j < i; ++j) leads = leads && (is_filler(at(j)) || in(at(j), {"rồi", "ok", "thôi", "đấy", "tiếp", "tục"}));
      const size_t e = at(i) == "quay" && at(i + 1) == "lại"                          ? i + 2
                       : at(i) == "quay" && at(i + 1) == "trở" && at(i + 2) == "lại" ? i + 3
                       : at(i) == "tiếp" && at(i + 1) == "tục" && leads               ? i + 2
                                                                                      : 0;
      if (e == 0) continue;
      if (at(i) == "quay" && in(at(e), {"câu", "chuyện", "chủ", "vấn", "cái", "với", "nãy", "lúc", "đề"})) return k;
      const size_t until = k + 1 < end_s ? s_[k + 1].last : b;
      for (size_t j = e; j < until; ++j)
        if (topic.count(rows_.words[j]) > 0) return k;
    }
  }
  return 0;
}

// "Đọc lại donate": the sentence after what is read again, or 0.
size_t Finder::replayed(size_t s, const Question& q, size_t end_s) const {
  const size_t a = s_[s].first, b = s_[s].last;
  bool again = false;
  for (size_t i = a; i + 2 < b; ++i)
    if (rows_.keys[i] == "đọc" && rows_.keys[i + 1] == "lại")
      for (size_t j = i + 2; j < std::min(b, i + 6); ++j) again = again || in(rows_.keys[j], {"donate", "câu", "tin"});
  if (!again) return 0;
  std::unordered_set<int> asked(rows_.words.begin() + static_cast<std::ptrdiff_t>(q.head),
                                rows_.words.begin() + static_cast<std::ptrdiff_t>(q.tail));
  size_t k = s + 1;
  for (; k < end_s; ++k) {
    size_t same = 0;
    for (size_t i = s_[k].first; i < s_[k].last; ++i) same += asked.count(rows_.words[i]);
    if (same * 10 < (s_[k].last - s_[k].first) * 6) break;
  }
  return k;
}

const Range* Finder::song_after(const Question& q, size_t end_s) const {
  const int64_t asked = w_[q.tail - 1].end_fl;
  for (const Range& m : music_) {
    if (m.b <= asked) continue;
    const int64_t a = std::max(m.a, asked);
    if (m.b - a < kSongFl) continue;
    if (a - asked <= kSongAfterFl) return &m;
    for (size_t k = q.end_s; k < end_s && from(k) < a; ++k) {
      const auto hit = rows_.find(song_, k == q.end_s ? q.head : s_[k].first, s_[k].last);
      if (hit.first < s_[k].last && a - w_[hit.second - 1].end_fl <= kSongSaidFl) return &m;
    }
    return nullptr;
  }
  return nullptr;
}

bool Finder::only_trailing(size_t s) const {
  for (size_t i = s_[s].first; i < s_[s].last;) {
    size_t e = is_filler(rows_.keys[i]) ? i + 1 : 0;
    for (const Phrase& p : trailing_) e = std::max(e, rows_.starts(p, i, s_[s].last));
    if (e == 0) return false;
    i = e;
  }
  return true;
}

// "Rồi, tiếp tục này": on to the next one. Only in the first words.
bool Finder::answer_over(size_t s) const {
  const size_t a = s_[s].first, b = s_[s].last;
  return rows_.find(answer_end_, a, b).first < std::min(b, a + 3);
}

// The talk is over when the vlog starts: said after the last question.
void Finder::find_talk_end() {
  end_s_ = s_.size();
  size_t after = 0;
  const auto talks = [&](size_t s) {
    return std::any_of(out_.sections.begin(), out_.sections.end(),
                       [&](const Section& x) { return x.talk && from(s) >= x.range.a && from(s) < x.range.b; });
  };
  for (size_t s = s_.size(); s-- > 0;)
    if (talks(s) && sign(s).strong) {
      after = question_at(s, s_.size()).end_s + 1;
      break;
    }
  if (after == 0) return;
  for (size_t s = after; s < s_.size(); ++s)
    if (talks(s) && rows_.has(talk_end_, s_[s].first, s_[s].last)) {
      end_s_ = s;
      return;
    }
}

void Finder::walk(const Range& section) {
  size_t a = 0;
  while (a < s_.size() && from(a) < section.a) ++a;
  size_t stop = a;
  while (stop < s_.size() && from(stop) < section.b) ++stop;
  const size_t end = std::min(stop, std::max(a, end_s_));
  const auto opens = [&](size_t s, Sign* g) {
    *g = sign(s);
    return g->any() && !in_music((from(s) + to(s)) / 2);
  };
  size_t chat = a;
  for (size_t s = a; s < end;) {
    Sign g;
    if (!opens(s, &g)) {
      ++s;
      continue;
    }
    leftover(chat, s);
    const Question q = question_at(s, end);
    const Range* song = song_after(q, end);
    size_t next = q.end_s + 1;
    std::vector<Gone> gone;
    if (song != nullptr) {
      while (next < end && from(next) < song->b) ++next;
      answered_songs_.push_back(*song);
      finish(q, next - 1, {}, song);
      s = chat = next;
      continue;
    }
    size_t last = 0;
    bool again = false;
    for (; next < end; ++next) {
      const auto stray = std::find_if(music_.begin(), music_.end(), [&](const Range& m) {
        return m.b - m.a >= kStraySongFl && m.a >= to(next - 1) - kFl && m.a < to(next);
      });
      if (stray != music_.end()) {
        last = next;
        while (next < end && from(next) < stray->b) ++next;
        break;
      }
      if (const size_t back = replayed(next, q, end)) {
        gone.push_back({next, back, "replay"});
        next = back - 1;
        continue;
      }
      const int64_t answered = from(next) - w_[q.tail - 1].end_fl;
      const bool resumes = !gone.empty() && gone.back().b == next;
      if (!resumes && answered >= sec(r_.min_sec) &&
          (answer_over(next) || (answered >= sec(r_.short_sec) && pause_before(next) >= kOverPause))) {
        // The talk itself goes on: the long version keeps it.
        size_t e = next;
        for (Sign other; e < end && !(opens(e, &other) && other.strong);) ++e;
        bool ok = false;
        last_end_ = std::max(last_end_, end_edge(s_[e - 1].last - 1, &ok));
        break;
      }
      const bool open = opens(next, &g);
      if (open && message_[s_[next].first] == kCall && reread(next, q)) {
        again = true;
        break;
      }
      if (!open || (from(next) - from(q.open) < sec(r_.merge_sec) && message_[s_[next].first] != kPaid)) continue;
      if (!g.strong) {  // or asked by the one who answers
        if (pause_before(next) < kThoughtPause || !rows_.has(asks_, s_[next].first, s_[next].last)) continue;
        if (!by_viewer(s_[next].first, s_[next].last) || !rows_.has(only_said_, s_[next].first, s_[next].last)) continue;
      }
      const size_t back = answered >= sec(r_.min_answer_sec) ? resumed(next, q, end, g.money ? kResumeFl : kSideFl) : 0;
      if (back > 0) {
        gone.push_back({next, back, g.money ? "donate" : "side_question"});
        next = back - 1;
        continue;
      }
      break;
    }
    if (again) {
      leftover(q.open, next);
      s = chat = next;
      continue;
    }
    s = chat = std::max(q.end_s + 1, std::min(next, finish(q, (last > 0 ? last : next) - 1, std::move(gone), nullptr)));
  }
  leftover(chat, end);
  if (end < stop) {
    bool ok = false;
    const int64_t x = start_edge(s_[end].first, &ok);
    drop({x, end_edge(s_[stop - 1].last - 1, &ok)}, "after_end");
  }
}

// ---------------------------------------------------------------------------
// Edges
// ---------------------------------------------------------------------------
int64_t Finder::snap(int64_t at, int64_t lo, int64_t hi, bool* clear) const {
  at = std::clamp(at, lo, hi);
  const auto n = static_cast<int64_t>(m_.loud.size());
  const auto level = [&](int64_t f) {  // 30 ms
    double sum = 0;
    int k = 0;
    for (int64_t i = std::max<int64_t>(0, f - 1); i <= std::min(n - 1, f + 1); ++i, ++k) sum += -0.5 * m_.loud[static_cast<size_t>(i)];
    return k > 0 ? sum / k : -127.5;
  };
  const int64_t a = std::max(lo, at - kSnapFl) / kLoudStepFl, b = std::min(n - 1, std::min(hi, at + kSnapFl) / kLoudStepFl);
  if (n == 0 || a > b) {
    *clear = false;
    return at;
  }
  double low = 1e9;
  for (int64_t f = a; f <= b; ++f) low = std::min(low, level(f));
  int64_t best = -1;
  for (int64_t f = a; f <= b; ++f)
    if (level(f) <= low + 1 && (best < 0 || std::llabs(f - at / kLoudStepFl) < std::llabs(best - at / kLoudStepFl))) best = f;
  if (low > speech_db_ - 12) {  // not quiet: is it at least a dip?
    double left = -200, right = -200;
    for (int64_t f = std::max<int64_t>(0, best - 15); f < best; ++f) left = std::max(left, level(f));
    for (int64_t f = best + 1; f <= std::min(n - 1, best + 15); ++f) right = std::max(right, level(f));
    if (left < low + 3 || right < low + 3) {
      *clear = false;
      return at;
    }
  }
  if (best == at / kLoudStepFl) return at;
  return std::clamp(best * kLoudStepFl + kLoudStepFl / 2, lo, hi);
}

int64_t Finder::start_edge(size_t word, bool* clear) const {
  const int64_t hi = w_[word].start_fl, lo = word > 0 ? std::min(hi, w_[word - 1].end_fl) : 0;
  return snap(hi - sec(r_.head_pad_sec), lo, hi, clear);
}

int64_t Finder::end_edge(size_t last, bool* clear) const {
  const int64_t lo = w_[last].end_fl;
  const int64_t hi = last + 1 < w_.size() ? std::max(lo, w_[last + 1].start_fl - kBeforeNext) : std::max(lo, m_.duration_fl);
  return snap(lo + sec(r_.tail_pad_sec), lo, hi, clear);
}

int64_t Finder::out_of_words(int64_t at) const {
  const auto it = std::upper_bound(w_.begin(), w_.end(), at, [](int64_t t, const Word& w) { return t < w.start_fl; });
  return it == w_.begin() ? at : std::max(at, std::prev(it)->end_fl);
}

// ---------------------------------------------------------------------------
// Clips
// ---------------------------------------------------------------------------
size_t Finder::finish(const Question& q, size_t last_s, std::vector<Gone> gone, const Range* song) {
  Proposal p;
  bool clear_edges = true;
  p.id = "q_" + std::to_string(from(q.open) / kMs);
  p.range.a = start_edge(q.head, &clear_edges);
  p.question = {w_[q.head].start_fl, w_[q.tail - 1].end_fl};
  for (size_t i = q.head; i < q.tail; ++i) p.question_text += (i > q.head ? " " : "") + w_[i].text;

  const auto gone_at = [&](size_t s) {
    return std::find_if(gone.begin(), gone.end(), [&](const Gone& g) { return s >= g.a && s < g.b; });
  };
  const auto tidy_end = [&] {  // nothing but "ok, rồi" at the end, no cut there either
    while (last_s > q.end_s) {
      const auto g = gone_at(last_s);
      if (g != gone.end()) {
        last_s = g->a - 1;
      } else if (only_trailing(last_s)) {
        --last_s;
      } else {
        break;
      }
    }
    gone.erase(std::remove_if(gone.begin(), gone.end(), [&](const Gone& g) { return g.a > last_s; }), gone.end());
  };
  const auto cuts = [&] {
    std::vector<Cut> out;
    for (const Gone& g : gone) {
      if (g.a <= q.end_s) continue;
      const Range r{end_edge(s_[g.a].first - 1, &clear_edges), start_edge(s_[g.b].first, &clear_edges)};
      if (!out.empty() && r.a <= out.back().range.b) {  // one right after the other
        out.back().range.b = std::max(out.back().range.b, r.b);
      } else if (r.b - r.a >= kMinCutFl) {
        out.push_back({r, g.reason});
      }
    }
    return out;
  };
  const auto length = [&](int64_t b, const std::vector<Cut>& list) {
    int64_t d = b - p.range.a;
    for (const Cut& c : list) d -= std::max<int64_t>(0, std::min(b, c.range.b) - c.range.a);
    return d;
  };
  const int64_t longest = sec(r_.max_sec);
  bool touches = false;
  if (song != nullptr) {
    // To the end of the music, and out of the words around it.
    const auto next = std::lower_bound(w_.begin(), w_.end(), song->b, [](const Word& w, int64_t t) { return w.start_fl < t; });
    const int64_t lo = next == w_.begin() ? song->b : std::max(song->b, std::prev(next)->end_fl);
    const int64_t hi = next == w_.end() ? std::max(lo, m_.duration_fl) : std::max(lo, next->start_fl - kBeforeNext);
    p.range.b = snap(lo + sec(r_.tail_pad_sec), lo, hi, &clear_edges);
    last_end_ = std::max(last_end_, p.range.b);
    const int64_t over = length(p.range.b, {}) - longest;
    if (over > 0) {  // the first part of the song goes
      const int64_t from_fl = out_of_words(std::max(song->a, p.question.b));
      const int64_t to_fl = out_of_words(from_fl + std::max(over + 50 * kMs, kMinCutFl));
      if (to_fl < p.range.b) p.cuts.push_back({{from_fl, to_fl}, "song"});
    }
  } else {
    tidy_end();
    bool ignored = true;
    p.range.b = end_edge(s_[last_s].last - 1, &ignored);
    last_end_ = std::max(last_end_, p.range.b);
    p.cuts = cuts();
    if (length(p.range.b, p.cuts) > longest) {  // an earlier end where a thought is over
      for (size_t s = last_s; s-- > q.end_s + 1;) {
        if (pause_after(s) < kThoughtPause || gone_at(s) != gone.end()) continue;
        const int64_t d = length(end_edge(s_[s].last - 1, &ignored), p.cuts);
        if (d > longest) continue;
        if (d >= sec(r_.short_sec)) {
          last_s = s;
          tidy_end();
          p.cuts = cuts();
        }
        break;
      }
    }
    const size_t w = s_[last_s].last - 1;
    p.range.b = end_edge(w, &clear_edges);
    touches = w + 1 < w_.size() && w_[w + 1].start_fl - w_[w].end_fl < kTouchesFl;
  }
  p.duration_fl = length(p.range.b, p.cuts);

  bool fits = true;
  p.title = title(q, &fits);
  const auto said = [&](const std::vector<Phrase>& list, size_t* where = nullptr) {
    for (size_t s = q.open; s <= last_s; ++s) {
      if (gone_at(s) != gone.end() || !rows_.has(list, std::max(q.head, s_[s].first), s_[s].last)) continue;
      if (where != nullptr) *where = s;
      return true;
    }
    return false;
  };
  size_t call = 0;
  const auto flag = [&](const char* f, bool on) {
    if (on) p.flags.push_back(f);
  };
  flag("over_3_min", p.duration_fl > longest);
  flag("end_touches_next", touches);
  flag("song", song != nullptr);
  flag("unclear_question", !q.clear && (song == nullptr || q.tail - q.head < 3));
  flag("anti", said(suggest_));
  flag("one_liner", song == nullptr && p.duration_fl - (p.question.b - p.range.a) < sec(r_.min_answer_sec));
  flag("phone_call", said(phone_, &call));
  flag("estimated_edge", !clear_edges);
  flag("title_long", !fits);

  const bool recruiting = std::any_of(r_.drop_auto.begin(), r_.drop_auto.end(), [&](const std::vector<std::string>& all) {
    return !all.empty() && std::all_of(all.begin(), all.end(), [&](const std::string& s) {
      return rows_.has(rows_.phrases({s}), s_[q.open].first, q.tail);
    });
  });
  if (recruiting || p.duration_fl < sec(r_.min_sec)) {
    p.list = "dropped";
    p.reason = recruiting ? "recruiting" : "short_chat";
  } else if (p.duration_fl < sec(r_.short_sec)) {
    p.list = "short";
    p.not_selected = "short";
  } else {
    p.list = "main";
    const bool doubt = p.has_flag("unclear_question") || p.has_flag("anti") || p.has_flag("one_liner") || p.has_flag("phone_call");
    p.selected = !doubt;
    if (doubt) p.not_selected = "flag";
  }
  if (recruiting) not_long_.push_back({p.range.a, std::max(p.range.b, last_end_)});
  if (p.has_flag("phone_call")) {
    bool ok = false;
    not_long_.push_back({start_edge(std::max(q.head, s_[call].first), &ok), std::max(p.range.b, last_end_)});
  }
  out_.proposals.push_back(std::move(p));
  return last_s + 1;
}

void Finder::drop(const Range& range, const char* reason) {
  if (range.b <= range.a) return;
  Proposal p;
  p.id = "x_" + std::to_string(range.a / kMs);
  p.list = "dropped";
  p.reason = reason;
  p.range = range;
  p.duration_fl = range.b - range.a;
  out_.proposals.push_back(std::move(p));
}

// Talk that belongs to no question: sentences [a, b).
void Finder::leftover(size_t a, size_t b) {
  while (a < b && in_music((from(a) + to(a)) / 2)) ++a;
  while (b > a && in_music((from(b - 1) + to(b - 1)) / 2)) --b;
  if (a >= b) return;
  bool ok = false;
  const Range r{start_edge(s_[a].first, &ok), end_edge(s_[b - 1].last - 1, &ok)};
  if (r.b - r.a < kMinChatFl) return;
  for (size_t s = a; s < b; ++s)
    if (rows_.has(phone_, s_[s].first, s_[s].last)) {
      not_long_.push_back({start_edge(s_[s].first, &ok), r.b});
      break;
    }
  const bool first = std::none_of(out_.proposals.begin(), out_.proposals.end(), [](const Proposal& p) { return p.list != "dropped"; });
  drop(r, first ? "before_first" : r.b - r.a < sec(r_.min_sec) ? "short_chat" : "no_question");
}

// A long story in two lines: the part that says most, cut only where a clause
// begins or ends, and what is asked. "" when nothing fits.
std::string Finder::shorter_title(std::vector<std::string> words) const {
  // "Đi nước ngoài, đi nước ngoài để ..": said twice.
  for (size_t n = 5; n >= 2; --n)
    for (size_t i = 0; i + 2 * n <= words.size();) {
      bool same = true;
      for (size_t k = 0; k < n && same; ++k) same = asr::word_key(words[i + k]) == asr::word_key(words[i + n + k]);
      if (same) {
        words.erase(words.begin() + static_cast<std::ptrdiff_t>(i), words.begin() + static_cast<std::ptrdiff_t>(i + n));
      } else {
        ++i;
      }
    }
  const size_t n = std::min<size_t>(words.size(), 160);
  std::vector<std::string> key;
  for (size_t i = 0; i < n; ++i) key.push_back(asr::word_key(words[i]));
  const auto at = [&](size_t i, const char* phrase) {
    for (const std::string& w : split(phrase))
      if (i >= n || key[i++] != w) return false;
    return true;
  };
  const auto any = [&](size_t a, size_t b, std::initializer_list<const char*> list) {
    for (size_t i = a; i < b; ++i)
      for (const char* p : list)
        if (at(i, p) && i + split(p).size() <= b) return true;
    return false;
  };
  const auto comma = [&](size_t i) { return i == 0 || !marks(words[i - 1]).empty(); };
  // "có nên ..", "có .. không"
  const auto asks_here = [&](size_t i) {
    if (at(i, "nên làm") || at(i, "phải làm") || at(i, "có nên")) return true;
    if (key[i] != "có" || (i > 0 && in(key[i - 1], {"không", "đã", "cũng", "mới"}))) return false;
    for (size_t k = i + 2; k < std::min(n, i + 9) && (k == i + 2 || !comma(k)); ++k)
      if (key[k] == "không" && (!marks(words[k]).empty() || k + 1 == n || in(key[k + 1], {"anh", "chú"}))) return true;
    return false;
  };
  constexpr double kNo = 1e9;
  std::vector<double> start(n + 1, kNo), end(n + 1, kNo);
  for (size_t i = 0; i < n; ++i) {
    const bool joins = !at(i, "như thế nào") && in(key[i], {"nhưng", "mà", "vì", "để", "và", "thì", "như", "do", "tại", "bởi", "dành", "hoặc", "còn"}) || at(i, "cho nên");
    const bool subject = in(key[i], {"em", "cháu", "mình"});
    if (comma(i)) start[i] = at(i, "không biết") ? 2 : joins ? 4 : 0;
    if (key[i] == "nhưng") start[i] = kNo;
    // Nothing better where somebody speaks without a pause.
    if (i > 0 && subject && !comma(i) && key[i - 1] != "biết") start[i] = std::min(start[i], 3.0);
    if (i > 0 && in(key[i - 1], {"nhưng", "mà", "thì", "là"})) start[i] = std::min(start[i], 1.0);
    if (i > 0 && in(key[i], {"em", "cháu", "anh", "mình", "chú"}) && in(key[i - 1], {"nhưng", "mà", "thì", "là", "nên", "rồi"})) start[i] = std::min(start[i], 0.5);
    if ((joins && !comma(i)) || (i > 1 && at(i - 2, "hay là"))) start[i] = kNo;
    if (i > 0 && in(key[i - 1], {"nhưng", "mà", "là", "và", "thì", "vì", "để"})) continue;
    if (i > 0) end[i] = comma(i) ? 0 : joins || asks_here(i) || at(i, "hay là") ? 1 : at(i, "thế nào") ? 2 : subject ? 3 : kNo;
  }
  end[n] = 0;
  const auto letters = [&](size_t a, size_t b) {
    double c = 0;
    for (size_t i = a; i < b; ++i) c += static_cast<double>(text::utf8_decode(words[i]).size() + 1);
    return c;
  };
  constexpr double kLine2 = 64;
  // Asking for advice says nothing about what it is about.
  const auto polite = [&](size_t a, size_t b) {
    return any(a, b, {"lời khuyên", "vài câu", "phải làm sao", "làm sao hả", "chia sẻ", "tư vấn", "xin anh", "xin chú", "có cảm thấy", "giúp em"});
  };
  const auto asks = [&](size_t a, size_t b) {
    if (at(a, "không biết")) return false;  // told, not asked
    for (size_t i = a; i < b; ++i)
      if (asks_here(i) || any(i, b, {"làm gì", "thế nào", "tại sao", "vì sao", "bao giờ", "làm sao", "hay là", "hay về"})) return true;
    return marks(words[b - 1]).find('?') != std::string::npos;
  };
  const auto intro = [&](size_t a, size_t b) {
    if (any(a, b, {"năm nay", "chào", "cảm ơn", "hello", "theo dõi anh"})) return true;
    for (size_t i = a + 1; i < b; ++i)
      if (key[i] == "tuổi" && i > a) return true;
    return false;
  };
  struct Pick {
    double score;
    size_t a, b, c, d;  // [a, b) and [c, d)
  };
  std::vector<Pick> picks;
  const auto worth = [&](size_t a, size_t b) {
    double v = -start[a] - end[b] + static_cast<double>(a) / static_cast<double>(n);
    if (b - a < 6) v -= 1.5 * (6 - static_cast<double>(b - a));
    if (any(a, b, {"em muốn", "cháu muốn"})) v += 2;
    if (intro(a, b)) v -= 4;
    // A new sentence in the middle.
    for (size_t i = a; i + 1 < b; ++i) v -= asr::ends_sentence(words[i]) ? 3 : 0;
    return v;
  };
  for (size_t a = 0; a < n; ++a) {
    if (start[a] >= kNo) continue;
    for (size_t b = a + 3; b <= n; ++b) {
      if (end[b] >= kNo) continue;
      const double size = letters(a, b);
      if (size > kLine2) break;
      const bool vague = polite(a, b);
      double v = worth(a, b) + size / kLine2 * 5;
      if (vague) v -= 3;
      if (!vague && asks(a, b)) v += 5;
      picks.push_back({v, a, b, b, b});
      if (vague) continue;
      for (size_t c = b + 1; c + 2 <= n; ++c) {
        const bool advice = in(key[c], {"anh", "chú"}) && at(c + 1, "có");
        if (!asks_here(c) && !advice && start[c] > 0) continue;
        for (size_t d = c + 2; d <= n; ++d) {
          if (end[d] > 0) continue;
          const double both = size + letters(c, d);
          if (both > kLine2) break;
          if (!asks(c, d) || asks(a, b)) continue;
          picks.push_back({worth(a, b) + both / kLine2 * 5 + (polite(c, d) ? 0.5 : 4) - 1.5 - (asks_here(c) || advice ? 0 : start[c]), a, b, c, d});
          break;
        }
      }
    }
  }
  std::stable_sort(picks.begin(), picks.end(), [](const Pick& x, const Pick& y) { return x.score > y.score; });
  if (picks.size() > 80) picks.resize(80);
  for (const Pick& p : picks) {
    std::string s;
    const auto add = [&](size_t a, size_t b) {
      for (size_t i = a; i < b; ++i) s += (s.empty() ? upper_first(words[i]) : " " + words[i]);
    };
    const auto trim = [&] {
      while (!s.empty() && std::string(".,;:- ").find(s.back()) != std::string::npos) s.pop_back();
    };
    add(p.a, p.b);
    trim();
    if (p.c < p.d) {
      if (in(key[p.c], {"em", "anh", "chú", "cháu", "mình"}) && s.back() != '?') s += ',';
      add(p.c, p.d);
      trim();
    }
    if (s.empty()) continue;
    if (s.back() != '?' && s.back() != '!' && (p.c < p.d ? asks(p.c, p.d) : asks(p.a, p.b))) s += '?';
    s = text::nfc(s);
    if (in_.title_fits(s)) return s;
  }
  return {};
}

// The question as the title of the clip. Words are only left out, never moved.
std::string Finder::title(const Question& q, bool* fits) const {
  std::vector<std::string> words;
  // What the host said in between is not a part of it.
  for (const bool all : {false, true}) {
    for (size_t s = q.open; s <= q.end_s; ++s) {
      const size_t a = std::max(q.head, s_[s].first), b = std::min(q.tail, s_[s].last);
      if (a < b && (all || !by_host(a, b)))
        for (size_t i = a; i < b; ++i) words.push_back(w_[i].text);
    }
    if (!words.empty()) break;
  }
  const auto erase = [&](size_t at, size_t count) {
    const std::string end = marks(words[at + count - 1]);
    if (at > 0 && end.find_first_of("?!.") != std::string::npos && marks(words[at - 1]).find_first_of("?!.") == std::string::npos) {
      std::string& w = words[at - 1];
      w = w.substr(0, w.size() - marks(w).size()) + end;
    }
    words.erase(words.begin() + static_cast<std::ptrdiff_t>(at), words.begin() + static_cast<std::ptrdiff_t>(at + count));
  };
  const auto leave_out = [&](const std::string& phrase) {
    const std::vector<std::string> want = split(phrase);
    for (size_t i = 0; !want.empty() && i + want.size() <= words.size() && words.size() > want.size();) {
      bool same = true;
      for (size_t k = 0; k < want.size() && same; ++k) same = asr::word_key(words[i + k]) == asr::word_key(want[k]);
      if (same) {
        erase(i, want.size());
      } else {
        ++i;
      }
    }
  };
  for (const std::string& s : r_.lead_in)
    if (s.size() > 4 && s.compare(s.size() - std::string("ơi").size(), std::string::npos, "ơi") == 0) leave_out(s);
  for (size_t i = 0; i < words.size() && words.size() > 1;) {
    const std::string k = asr::word_key(words[i]);
    // "Thật à?" asks something, "à thì" does not.
    const bool asks = k == "à" && !marks(words[i]).empty();
    if (k == "ạ" || (is_filler(k) && k != "ấy" && k != "a" && !asks)) {
      erase(i, 1);
    } else {
      ++i;
    }
  }
  std::vector<Word> said;
  for (size_t i = 0; i < words.size(); ++i)  // find_bad_words wants times
    said.push_back({words[i], static_cast<int64_t>(i) * kFl, static_cast<int64_t>(i) * kFl + kFl / 2});
  for (const asr::BadMatch& m : asr::find_bad_words(said, asr::default_word_list(), nullptr))
    for (size_t i = m.first; m.selected && i < m.first + m.count; ++i) words[i] = "piu" + marks(words[i]);
  const auto text = [&] {
    std::string s;
    for (const std::string& w : words) s += (s.empty() ? upper_first(w) : " " + w);
    while (!s.empty() && std::string(".,;:- ").find(s.back()) != std::string::npos) s.pop_back();
    return text::nfc(s);
  };
  const auto ok = [&] { return !in_.title_fits || in_.title_fits(text()); };
  *fits = ok();
  if (*fits) return text();
  // Too long: first what is only polite, then all but the last sentence.
  std::vector<std::string> all_words;
  for (const std::string s : {"cho em hỏi là", "cho em hỏi", "cho cháu hỏi là", "cho cháu hỏi", "cho con hỏi", "cho mình hỏi", "cho hỏi",
                              "em muốn hỏi là", "em muốn hỏi", "em xin hỏi", "thì", "ấy", "nhé", "vậy"}) {
    if (s == "thì") all_words = words;
    const size_t before = words.size();
    leave_out(s);
    if (words.size() < before && (*fits = ok())) return text();
  }
  if (std::string s = shorter_title(all_words); !s.empty()) {
    *fits = true;
    return s;
  }
  size_t cut = 0;
  for (size_t i = 0; i + 1 < words.size(); ++i)
    if (asr::ends_sentence(words[i])) cut = i + 1;
  if (cut > 0 && words.size() - cut >= 3) words.erase(words.begin(), words.begin() + static_cast<std::ptrdiff_t>(cut));
  *fits = ok();
  return text();
}

// "At most N": the order is a visible rule, not a score (F-063 item 9b).
void Finder::choose() {
  if (!r_.max_selected) return;
  std::vector<Proposal*> all;
  for (Proposal& p : out_.proposals)
    if (p.selected) all.push_back(&p);
  std::stable_sort(all.begin(), all.end(), [&](const Proposal* x, const Proposal* y) {
    const auto rank = [&](const Proposal& p) {
      const bool song = p.has_flag("song");
      const bool flagged = p.flags.size() > (song ? 1u : 0u);  // "song" is no complaint
      const bool good = p.duration_fl >= sec(r_.short_sec) && p.duration_fl <= sec(r_.max_sec);
      return std::make_tuple(flagged, p.has_flag("unclear_question"), !good, !song, p.range.a);
    };
    return rank(*x) < rank(*y);
  });
  for (size_t i = static_cast<size_t>(*r_.max_selected); i < all.size(); ++i) {
    all[i]->selected = false;
    all[i]->not_selected = "limit";
  }
}

void Finder::long_version() {
  const auto minus = [](std::vector<Range> list, const Range& r) {
    std::vector<Range> out;
    for (const Range& x : list) {
      if (r.b <= x.a || r.a >= x.b || r.b <= r.a) {
        out.push_back(x);
        continue;
      }
      if (r.a > x.a) out.push_back({x.a, r.a});
      if (r.b < x.b) out.push_back({r.b, x.b});
    }
    return out;
  };
  bool ok = false;
  for (size_t s = 0; s < s_.size(); ++s) {  // what follows "mật khẩu" up to the next pause
    if (!rows_.has(long_drop_, s_[s].first, s_[s].last)) continue;
    size_t e = s;
    while (e + 1 < s_.size() && pause_after(e) < kThoughtPause && to(e + 1) - from(s) < kMinSectionFl) ++e;
    not_long_.push_back({start_edge(s_[s].first, &ok), end_edge(s_[e].last - 1, &ok)});
  }
  for (size_t i = 0; i + 1 < w_.size(); ++i) {
    const Range g{w_[i].end_fl, w_[i + 1].start_fl};
    if (g.b - g.a < kSilenceFl) continue;
    const bool song = std::any_of(answered_songs_.begin(), answered_songs_.end(), [&](const Range& m) { return m.a < g.b && m.b > g.a; });
    if (!song && loud_part(g.a, g.b) < 0.5) not_long_.push_back({end_edge(i, &ok), start_edge(i + 1, &ok)});
  }
  std::vector<Range> list;
  for (const Section& s : out_.sections)
    if (s.talk) list.push_back({std::max(s.range.a, out_.talk.a), std::min(s.range.b, out_.talk.b)});
  list = minus(std::move(list), {0, 0});
  for (const Range& r : not_long_) list = minus(std::move(list), r);
  for (const Range& r : list)
    if (r.b - r.a >= kFl) out_.long_ranges.push_back(r);
}

Result Finder::run() {
  out_.duration_fl = m_.duration_fl;
  take_words();
  out_.has_speech = !w_.empty();
  strong_ = rows_.phrases(r_.question_strong);
  weak_ = rows_.phrases(r_.question_weak);
  lead_ = rows_.phrases(r_.lead_in);
  trailing_ = rows_.phrases(r_.trailing);
  song_ = rows_.phrases(r_.song_answer);
  suggest_ = rows_.phrases(r_.suggest_drop);
  phone_ = rows_.phrases(r_.phone_call);
  talk_end_ = rows_.phrases(r_.talk_end);
  long_drop_ = rows_.phrases(r_.long_drop);
  // "donate", "anh pew" are part of a strong sign: they call, they do not ask.
  for (const std::string& weak : r_.question_weak) {
    const std::string k = " " + asr::word_key(weak) + " ";
    if (k != "  " && std::any_of(r_.question_strong.begin(), r_.question_strong.end(), [&](const std::string& s) {
          return (" " + asr::word_key(s) + " ").find(k) != std::string::npos;
        }))
      continue;
    Phrase p = rows_.phrase(weak);
    if (p.ids.empty()) continue;
    if (p.ids.size() > 1 || p.ids[0] != kMark) only_said_.push_back(p);
    asks_.push_back(std::move(p));
  }
  for (const Phrase& p : strong_)
    if (p.money) paid_.push_back(p);
  viewer_ = rows_.phrases({"em", "cháu", "ạ", "không anh", "không chú", "anh pew", "chú pew", "lời khuyên"});
  answer_end_ = rows_.phrases(r_.answer_end);
  find_messages();
  find_music();
  find_sentences();
  find_sections();
  find_talk_end();
  for (const Section& s : out_.sections) {
    if (s.talk) {
      walk(s.range);
    } else {
      drop(s.range, "game");
    }
  }
  // Longer music that answers nothing.
  for (const Range& m : music_) {
    if (m.b - m.a < kStraySongFl) continue;
    if (std::any_of(answered_songs_.begin(), answered_songs_.end(), [&](const Range& a) { return a == m; })) continue;
    const bool talk = std::any_of(out_.sections.begin(), out_.sections.end(),
                                  [&](const Section& s) { return s.talk && m.a >= s.range.a && m.b <= s.range.b; });
    if (talk) drop({out_of_words(m.a), std::max(out_of_words(m.a), out_of_words(m.b))}, "song_no_question");
  }
  std::stable_sort(out_.proposals.begin(), out_.proposals.end(),
                   [](const Proposal& a, const Proposal& b) { return a.range.a < b.range.a; });
  std::set<std::string> ids;
  for (Proposal& p : out_.proposals)
    while (!ids.insert(p.id).second) p.id += "b";
  choose();

  out_.talk = {-1, last_end_};
  for (const Proposal& p : out_.proposals)
    if (p.list != "dropped" && out_.talk.a < 0) out_.talk.a = p.range.a;
  if (out_.talk.a < 0) {  // no question at all: everything that is talk
    out_.talk = {0, 0};
    for (const Section& s : out_.sections) {
      if (!s.talk) continue;
      if (out_.talk.b == 0) out_.talk.a = s.range.a;
      out_.talk.b = s.range.b;
    }
  }
  long_version();
  return std::move(out_);
}

Json range_json(const Range& r) { return Json{{"startFl", r.a}, {"endFl", r.b}}; }

}  // namespace

// ---------------------------------------------------------------------------
// Public
// ---------------------------------------------------------------------------
double Measures::db(int64_t fl) const {
  const int64_t f = fl / kLoudStepFl;
  return fl < 0 || f >= static_cast<int64_t>(loud.size()) ? -127.5 : -0.5 * loud[static_cast<size_t>(f)];
}

bool Proposal::has_flag(const char* f) const { return std::find(flags.begin(), flags.end(), f) != flags.end(); }

const Rules& default_rules() {
  static const Rules rules = [] {
    Rules r;
    // Recognisers write "donate" as "đô thị", "đô hết", ..: what the voice says
    // after the amount is always understood.
    r.question_strong = {"đã donate", "đã ủng hộ", "đồng cho bạn", "đồng cho bản", "đồng cho bằng", "anh ơi", "chú ơi", "anh pew ơi", "chú pew ơi",
                         "nội dung chứa từ khóa không hợp lệ", "nội dung chứ từ khóa không hợp lệ", "cho em hỏi", "cho cháu hỏi", "cho con hỏi", "em * tuổi", "em hiện tại * tuổi", "em năm nay * tuổi", "cháu * tuổi",
                         "em đang là", "em chào anh", "cháu chào chú"};
    r.question_weak = {"donate", "anh pew", "không ạ", "không anh", "được không", "thế nào", "gì ạ", "sao ạ",
                       "nào ạ",  "chưa ạ",  "làm sao", "có nên",    "lời khuyên", "?"};
    r.lead_in = {"đã donate", "đã ủng hộ", "đồng cho bạn", "đồng cho bản", "đồng cho bằng", "nội dung chứa từ khóa không hợp lệ", "nội dung chứ từ khóa không hợp lệ", "anh ơi", "chú ơi", "anh pew ơi", "chú pew ơi"};
    r.trailing = {"đấy", "ok", "thôi", "rồi", "ờ", "ừ"};
    r.answer_end = {"tiếp tục này", "câu tiếp theo", "thôi được rồi", "quay trở lại xem"};
    r.song_answer = {"tặng * bài", "mở bài", "tìm bài", "bài hát", "bài này"};
    r.drop_auto = {{"công ty", "tuyển"}};
    r.suggest_drop = {"nói dóc", "anti"};
    r.phone_call = {"alo"};
    r.talk_end = {"muốn xem vlog", "xem vlog"};
    r.long_drop = {"mật khẩu", "password", "đi lấy nước"};
    return r;
  }();
  return rules;
}

Json to_json(const Rules& r) {
  return Json{{"darkBelow", r.dark_below},
              {"useBrightness", r.use_brightness},
              {"questionStrong", r.question_strong},
              {"questionWeak", r.question_weak},
              {"leadIn", r.lead_in},
              {"trailing", r.trailing},
              {"answerEnd", r.answer_end},
              {"songAnswer", r.song_answer},
              {"dropAuto", r.drop_auto},
              {"suggestDrop", r.suggest_drop},
              {"phoneCall", r.phone_call},
              {"talkEnd", r.talk_end},
              {"longDrop", r.long_drop},
              {"minSec", r.min_sec},
              {"shortSec", r.short_sec},
              {"maxSec", r.max_sec},
              {"mergeSec", r.merge_sec},
              {"minAnswerSec", r.min_answer_sec},
              {"headPadSec", r.head_pad_sec},
              {"tailPadSec", r.tail_pad_sec},
              {"maxSelected", r.max_selected ? Json(*r.max_selected) : Json(nullptr)}};
}

Rules rules_from_json(const Json& j) {
  Rules r = default_rules();
  if (j.is_null()) return r;
  if (!j.is_object()) throw std::invalid_argument("bad_rules: not an object");
  const auto number = [&](const char* key, double* v, double lo, double hi) {
    if (!j.contains(key)) return;
    if (!j[key].is_number() || !(j[key].get<double>() >= lo && j[key].get<double>() <= hi))
      throw std::invalid_argument(std::string("bad_rules: ") + key);
    *v = j[key].get<double>();
  };
  const auto phrases = [&](const Json& list, const char* key) {
    if (!list.is_array() || list.size() > 500) throw std::invalid_argument(std::string("bad_rules: ") + key);
    std::vector<std::string> out;
    for (const Json& s : list) {
      if (!s.is_string() || s.get<std::string>().size() > 200) throw std::invalid_argument(std::string("bad_rules: ") + key);
      out.push_back(s.get<std::string>());
    }
    return out;
  };
  const auto words = [&](const char* key, std::vector<std::string>* v) {
    if (j.contains(key)) *v = phrases(j[key], key);
  };
  number("darkBelow", &r.dark_below, 0, 256);
  number("minSec", &r.min_sec, 0, 3600);
  number("shortSec", &r.short_sec, 0, 3600);
  number("maxSec", &r.max_sec, 1, 4 * 3600);
  number("mergeSec", &r.merge_sec, 0, 600);
  number("minAnswerSec", &r.min_answer_sec, 0, 600);
  number("headPadSec", &r.head_pad_sec, 0, 5);
  number("tailPadSec", &r.tail_pad_sec, 0, 5);
  if (r.min_sec > r.short_sec || r.short_sec > r.max_sec) throw std::invalid_argument("bad_rules: minSec <= shortSec <= maxSec");
  if (j.contains("useBrightness")) {
    if (!j["useBrightness"].is_boolean()) throw std::invalid_argument("bad_rules: useBrightness");
    r.use_brightness = j["useBrightness"].get<bool>();
  }
  words("questionStrong", &r.question_strong);
  words("questionWeak", &r.question_weak);
  words("leadIn", &r.lead_in);
  words("trailing", &r.trailing);
  words("answerEnd", &r.answer_end);
  words("songAnswer", &r.song_answer);
  words("suggestDrop", &r.suggest_drop);
  words("phoneCall", &r.phone_call);
  words("talkEnd", &r.talk_end);
  words("longDrop", &r.long_drop);
  if (j.contains("dropAuto")) {
    if (!j["dropAuto"].is_array()) throw std::invalid_argument("bad_rules: dropAuto");
    r.drop_auto.clear();
    for (const Json& e : j["dropAuto"]) r.drop_auto.push_back(phrases(e.is_string() ? Json::array({e}) : e, "dropAuto"));
  }
  if (j.contains("maxSelected")) {
    const Json& n = j["maxSelected"];
    if (n.is_null()) {
      r.max_selected.reset();
    } else if (n.is_number_integer() && n.get<int64_t>() >= 1 && n.get<int64_t>() <= 100) {
      r.max_selected = n.get<int>();
    } else {
      throw std::invalid_argument("bad_rules: maxSelected must be 1..100 or null");
    }
  }
  return r;
}

Json to_json(const Result& r) {
  Json sections = Json::array(), proposals = Json::array(), ranges = Json::array();
  for (const Section& s : r.sections) {
    sections.push_back(range_json(s.range));
    sections.back()["kind"] = s.talk ? "talk" : "game";
  }
  for (const Proposal& p : r.proposals) {
    Json cuts = Json::array();
    for (const Cut& c : p.cuts) {
      cuts.push_back(range_json(c.range));
      cuts.back()["reason"] = c.reason;
    }
    Json question = nullptr;
    if (p.question.b > p.question.a) {
      question = range_json(p.question);
      question["text"] = p.question_text;
    }
    proposals.push_back(Json{{"id", p.id},
                             {"list", p.list},
                             {"selected", p.selected},
                             {"startFl", p.range.a},
                             {"endFl", p.range.b},
                             {"cuts", std::move(cuts)},
                             {"durationFl", p.duration_fl},
                             {"title", p.title},
                             {"question", std::move(question)},
                             {"flags", p.flags},
                             {"reason", p.reason.empty() ? Json(nullptr) : Json(p.reason)},
                             {"notSelected", p.not_selected.empty() ? Json(nullptr) : Json(p.not_selected)}});
  }
  for (const Range& x : r.long_ranges) ranges.push_back(range_json(x));
  return Json{{"durationFl", r.duration_fl}, {"hasSpeech", r.has_speech},   {"warnings", r.warnings},
              {"sections", std::move(sections)}, {"talk", range_json(r.talk)}, {"proposals", std::move(proposals)},
              {"longRanges", std::move(ranges)}};
}

Result propose(const Input& in, const Rules& rules) { return Finder(in, rules).run(); }

std::vector<int64_t> dips(const Measures& m, int64_t a, int64_t b) {
  std::vector<int64_t> out;
  const auto n = static_cast<int64_t>(m.loud.size());
  const int64_t lo = std::max<int64_t>(0, a / kLoudStepFl), hi = std::min(n, b / kLoudStepFl);
  const auto quiet = [&](int64_t f) { return static_cast<int>(m.loud[static_cast<size_t>(f)]); };  // higher = quieter
  for (int64_t f = lo; f < hi;) {
    int64_t e = f + 1;  // a flat bottom counts once, in its middle
    while (e < hi && quiet(e) == quiet(f)) ++e;
    int left = 255, right = 255;
    for (int64_t k = std::max<int64_t>(0, f - 15); k < f; ++k) left = std::min(left, quiet(k));
    for (int64_t k = e; k < std::min(n, e + 15); ++k) right = std::min(right, quiet(k));
    bool lowest = true;
    for (int64_t k = std::max<int64_t>(0, f - 5); k < std::min(n, e + 5); ++k) lowest = lowest && quiet(k) <= quiet(f);
    const bool first = out.empty() || f * kLoudStepFl - out.back() > 5 * kLoudStepFl;
    if (lowest && first && left + 6 <= quiet(f) && right + 6 <= quiet(f)) out.push_back((f + e) * kLoudStepFl / 2);
    f = e;
  }
  return out;
}

}  // namespace ac::talkshow
