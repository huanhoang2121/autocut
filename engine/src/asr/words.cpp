#include "asr/words.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <iterator>
#include <map>

#include "core/flicks.h"
#include "text/unicode.h"

namespace ac::asr {
namespace {

constexpr int64_t kFl = core::kFlicksPerSecond;
constexpr int64_t kFlPerSample = kFl / kSampleRate;
constexpr double kMaxTailS = 0.6;  // a syllable never lasts longer than this after its last token
constexpr double kMinWordS = 0.08;

bool is_punct(uint32_t c) {
  return c == '.' || c == ',' || c == '?' || c == '!' || c == ':' || c == ';' || c == '"' || c == '\'' || c == '(' ||
         c == ')' || c == '-' || c == 0x2026 || c == 0x201C || c == 0x201D || c == 0x2018 || c == 0x2019 ||
         c == 0x2013 || c == 0x2014;
}

uint32_t last_mark(const std::string& w) {
  const auto cps = text::utf8_decode(w);
  for (auto it = cps.rbegin(); it != cps.rend(); ++it) {
    if (*it == '"' || *it == 0x201D || *it == ')') continue;  // closing marks after the stop
    return *it;
  }
  return 0;
}

double rms(const float* s, int64_t a, int64_t b) {
  if (b <= a) return 0;
  double e = 0;
  for (int64_t i = a; i < b; ++i) e += static_cast<double>(s[i]) * s[i];
  return std::sqrt(e / static_cast<double>(b - a));
}

// End of speech after `from` (samples), looking no further than `limit`.
int64_t speech_end(const float* s, int64_t start, int64_t from, int64_t limit) {
  constexpr int64_t win = kSampleRate / 50;  // 20 ms
  double peak = 0;
  for (int64_t p = start; p + win <= limit; p += win) peak = std::max(peak, rms(s, p, p + win));
  const double quiet = std::max(peak * 0.12, 1e-4);
  int run = 0;
  for (int64_t p = from; p + win <= limit; p += win) {
    run = rms(s, p, p + win) < quiet ? run + 1 : 0;
    if (run == 3) return p - 2 * win;  // 60 ms of quiet
  }
  return limit;
}

// "<0xE1>" byte pieces of characters outside the vocabulary.
bool byte_piece(const std::string& t, char* out) {
  if (t.size() != 6 || t.compare(0, 3, "<0x") != 0 || t.back() != '>') return false;
  *out = static_cast<char>(std::strtol(t.substr(3, 2).c_str(), nullptr, 16));
  return true;
}

std::vector<std::string> split_keys(const std::string& phrase) {
  std::vector<std::string> out;
  std::string cur;
  for (const char c : phrase + " ") {
    if (c == ' ') {
      const std::string k = word_key(cur);
      if (!k.empty()) out.push_back(k);
      cur.clear();
    } else {
      cur += c;
    }
  }
  return out;
}

struct Sentence {
  size_t first = 0, last = 0;  // [first, last)
  std::vector<std::string> keys;
};

std::vector<Sentence> sentences(const std::vector<Word>& w) {
  std::vector<Sentence> out;
  for (size_t i = 0; i < w.size(); ++i) {
    if (i == 0 || ends_sentence(w[i - 1].text) || w[i].start_fl - w[i - 1].end_fl > kFl) out.push_back({i, i, {}});
    out.back().last = i + 1;
    out.back().keys.push_back(word_key(w[i].text));
  }
  return out;
}

}  // namespace

uint32_t lower_cp(uint32_t c) {
  if (c >= 'A' && c <= 'Z') return c + 32;
  if (c >= 0xC0 && c <= 0xDE && c != 0xD7) return c + 32;
  if (c >= 0x100 && c <= 0x137) return c | 1u;
  if (c >= 0x14A && c <= 0x177) return c | 1u;
  if (c == 0x1A0) return 0x1A1;
  if (c == 0x1AF) return 0x1B0;
  if (c >= 0x1E00 && c <= 0x1EFF) return c | 1u;
  return c;
}

uint32_t base_cp(uint32_t cp) {
  static const std::map<uint32_t, uint32_t> table = [] {
    const std::pair<char, const char*> rows[] = {
        {'a', "àáảãạăằắẳẵặâầấẩẫậ"}, {'e', "èéẻẽẹêềếểễệ"}, {'i', "ìíỉĩị"},
        {'o', "òóỏõọôồốổỗộơờớởỡợ"}, {'u', "ùúủũụưừứửữự"}, {'y', "ỳýỷỹỵ"}, {'d', "đ"}};
    std::map<uint32_t, uint32_t> t;
    for (const auto& [base, letters] : rows)
      for (const uint32_t c : text::utf8_decode(letters)) t[c] = static_cast<uint32_t>(base);
    return t;
  }();
  const uint32_t low = lower_cp(cp);
  const auto it = table.find(low);
  if (it == table.end()) return cp;
  return low == cp ? it->second : it->second - 32;
}

std::string word_key(const std::string& word) {
  auto cps = text::utf8_decode(text::nfc(word));
  while (!cps.empty() && is_punct(cps.back())) cps.pop_back();
  size_t skip = 0;
  while (skip < cps.size() && is_punct(cps[skip])) ++skip;
  cps.erase(cps.begin(), cps.begin() + static_cast<std::ptrdiff_t>(skip));
  for (auto& c : cps) c = lower_cp(c);
  return text::utf8_encode(cps);
}

bool ends_sentence(const std::string& w) {
  const uint32_t c = last_mark(w);
  return c == '.' || c == '?' || c == '!' || c == 0x2026;
}

bool ends_phrase(const std::string& w) {
  const uint32_t c = last_mark(w);
  return ends_sentence(w) || c == ',' || c == ':' || c == ';';
}

std::vector<Word> words_from_tokens(const std::vector<Token>& tokens, const float* samples, int64_t count) {
  struct Raw {
    std::string text;
    double first = 0, last = 0;
  };
  std::vector<Raw> raw;
  for (const Token& t : tokens) {
    std::string s = t.text;
    bool fresh = false;
    if (s.rfind("\xE2\x96\x81", 0) == 0) {  // sentencepiece word mark
      s = s.substr(3);
      fresh = true;
    }
    while (!s.empty() && s.front() == ' ') {
      s.erase(s.begin());
      fresh = true;
    }
    char byte = 0;
    if (byte_piece(s, &byte)) s = std::string(1, byte);
    if (s.empty()) {
      if (fresh) raw.push_back({std::string(), t.start_s, t.start_s});
      continue;
    }
    const auto cps = text::utf8_decode(s);
    const bool punct = !cps.empty() && std::all_of(cps.begin(), cps.end(), is_punct);
    if (punct) {  // belongs to the word before; its time says nothing
      if (!raw.empty()) raw.back().text += s;
      continue;
    }
    if (fresh || raw.empty()) {
      raw.push_back({s, t.start_s, t.start_s});
    } else if (raw.back().text.empty()) {
      raw.back() = {s, t.start_s, t.start_s};
    } else {
      raw.back().text += s;
      raw.back().last = t.start_s;
    }
  }
  std::vector<Word> out;
  raw.erase(std::remove_if(raw.begin(), raw.end(), [](const Raw& r) { return word_key(r.text).empty(); }), raw.end());
  // The first token of a chunk is often emitted at once, long before the word
  // is spoken: put that word right before the next one.
  if (raw.size() > 1 && raw[0].last < 0.15 && raw[1].first - raw[0].last > 0.6)
    raw[0].first = raw[0].last = raw[1].first - 0.35;
  for (size_t i = 0; i < raw.size(); ++i) {
    const auto at = [&](double s) {
      return std::clamp<int64_t>(static_cast<int64_t>(std::llround(s * kSampleRate)), 0, count);
    };
    const int64_t a = at(raw[i].first);
    const int64_t next = i + 1 < raw.size() ? at(raw[i + 1].first) : count;
    const int64_t limit = std::min(next, at(raw[i].last + kMaxTailS));
    int64_t b = limit;
    if (samples != nullptr) b = speech_end(samples, a, std::min(limit, at(raw[i].last + kMinWordS)), limit);
    Word w;
    // The text may hold a space only if the model put one inside a token.
    for (const char c : text::nfc(raw[i].text))
      if (c != ' ' && c != '\n') w.text += c;
    w.start_fl = a * kFlPerSample;
    w.end_fl = std::max(b, a + 1) * kFlPerSample;
    if (!out.empty() && w.start_fl < out.back().end_fl) w.start_fl = out.back().end_fl;
    if (w.end_fl <= w.start_fl) w.end_fl = w.start_fl + kFlPerSample;
    out.push_back(std::move(w));
  }
  return out;
}

const std::vector<std::string>& default_false_phrases() {
  static const std::vector<std::string> v{"hãy subscribe cho kênh", "cảm ơn các bạn đã theo dõi",
                                          "đăng ký cho kênh", "ủng hộ kênh", "hẹn gặp lại"};
  return v;
}

size_t drop_false_phrases(std::vector<Word>* words, const std::vector<std::string>& phrases) {
  std::vector<std::vector<std::string>> keys;
  for (const auto& p : phrases) {
    auto k = split_keys(p);
    if (!k.empty()) keys.push_back(std::move(k));
  }
  const std::vector<Sentence> all = sentences(*words);
  std::vector<bool> drop(all.size(), false);
  for (size_t i = 0; i < all.size(); ++i) {
    for (const auto& k : keys) {
      if (std::search(all[i].keys.begin(), all[i].keys.end(), k.begin(), k.end()) != all[i].keys.end()) drop[i] = true;
    }
  }
  for (size_t i = 0; i < all.size();) {
    size_t j = i + 1;
    while (j < all.size() && all[j].keys == all[i].keys) ++j;
    if (j - i >= 3 && (*words)[all[j - 1].last - 1].end_fl - (*words)[all[i].first].start_fl > 20 * kFl) {
      for (size_t k = i + 1; k < j; ++k) drop[k] = true;
    }
    i = j;
  }
  std::vector<Word> kept;
  for (size_t i = 0; i < all.size(); ++i) {
    if (drop[i]) continue;
    for (size_t w = all[i].first; w < all[i].last; ++w) kept.push_back((*words)[w]);
  }
  const size_t removed = words->size() - kept.size();
  *words = std::move(kept);
  return removed;
}

const std::vector<NameEntry>& default_names() {
  static const std::vector<NameEntry> v{{"PewPew", {"Pew Pew"}},
                                        {"Pewnoy", {"Pew Noi", "Piu Noi"}},
                                        {"POPO", {}},
                                        {"Andipew", {"Adipu", "Andepil", "UPU"}}};
  return v;
}

std::vector<NameEntry> names_from_json(const Json& j) {
  std::vector<NameEntry> out;
  if (!j.is_array()) return out;
  for (const auto& e : j) {
    if (!e.is_object() || !e.contains("right") || !e["right"].is_string()) continue;
    NameEntry n;
    n.right = text::nfc(e["right"].get<std::string>());
    if (n.right.empty() || n.right.find_first_of(" \n") != std::string::npos) continue;
    if (e.contains("heard") && e["heard"].is_array())
      for (const auto& h : e["heard"])
        if (h.is_string()) n.heard.push_back(h.get<std::string>());
    out.push_back(std::move(n));
  }
  return out;
}

size_t apply_names(std::vector<Word>* words, const std::vector<NameEntry>& names) {
  struct Rule {
    std::vector<std::string> keys;
    const std::string* right;
  };
  std::vector<Rule> rules;
  for (const auto& n : names) {
    rules.push_back({split_keys(n.right), &n.right});
    for (const auto& h : n.heard) rules.push_back({split_keys(h), &n.right});
  }
  std::stable_sort(rules.begin(), rules.end(),
                   [](const Rule& a, const Rule& b) { return a.keys.size() > b.keys.size(); });
  std::vector<std::string> keys;
  for (const auto& w : *words) keys.push_back(word_key(w.text));
  std::vector<Word> out;
  size_t fixed = 0;
  for (size_t i = 0; i < words->size();) {
    const Rule* hit = nullptr;
    for (const auto& r : rules) {
      if (r.keys.empty() || i + r.keys.size() > keys.size()) continue;
      if (!std::equal(r.keys.begin(), r.keys.end(), keys.begin() + static_cast<std::ptrdiff_t>(i))) continue;
      bool inside = true;  // punctuation inside the match means two phrases
      for (size_t k = i; k + 1 < i + r.keys.size(); ++k) inside = inside && !ends_phrase((*words)[k].text);
      if (inside) {
        hit = &r;
        break;
      }
    }
    if (hit == nullptr) {
      out.push_back((*words)[i++]);
      continue;
    }
    const Word& last = (*words)[i + hit->keys.size() - 1];
    // Punctuation after the name is kept.
    auto cps = text::utf8_decode(last.text);
    size_t tail = cps.size();
    while (tail > 0 && is_punct(cps[tail - 1])) --tail;
    Word w;
    w.text = *hit->right + text::utf8_encode({cps.begin() + static_cast<std::ptrdiff_t>(tail), cps.end()});
    w.start_fl = (*words)[i].start_fl;
    w.end_fl = last.end_fl;
    if (hit->keys.size() > 1 || w.text != (*words)[i].text) ++fixed;
    out.push_back(std::move(w));
    i += hit->keys.size();
  }
  *words = std::move(out);
  return fixed;
}

std::vector<Span> plan_chunks(const std::vector<Span>& speech, const float* samples, int64_t count, int64_t max_len,
                              int64_t pad) {
  std::vector<Span> parts;
  constexpr int64_t win = kSampleRate / 20;  // 50 ms
  for (Span s : speech) {
    s.a = std::clamp<int64_t>(s.a, 0, count);
    s.b = std::clamp<int64_t>(s.b, 0, count);
    while (s.b - s.a > max_len) {  // no pause: cut at the quietest place of the last third
      int64_t best = s.a + max_len - win;
      double low = 1e9;
      for (int64_t p = s.a + max_len * 2 / 3; p + win <= s.a + max_len; p += win) {
        const double e = rms(samples, p, p + win);
        if (e < low) {
          low = e;
          best = p;
        }
      }
      parts.push_back({s.a, best + win / 2});
      s.a = best + win / 2;
    }
    if (s.b > s.a) parts.push_back(s);
  }
  std::vector<Span> out;
  for (const Span& p : parts) {
    const bool near = !out.empty() && p.a - out.back().b < 2 * kSampleRate;
    if (near && p.b - out.back().a <= max_len) {
      out.back().b = p.b;
    } else {
      out.push_back(p);
    }
  }
  for (size_t i = 0; i < out.size(); ++i) {  // originals first: padding never overlaps a neighbour
    const int64_t left = i == 0 ? 0 : out[i - 1].b;
    const int64_t right = i + 1 < out.size() ? (out[i].b + out[i + 1].a) / 2 : count;
    out[i].a = std::max(left, out[i].a - pad);
    out[i].b = std::min(right, out[i].b + pad);
  }
  return out;
}

Json words_to_json(const std::vector<Word>& words) {
  Json j = Json::array();
  for (const auto& w : words) j.push_back(Json{{"text", w.text}, {"startFl", w.start_fl}, {"endFl", w.end_fl}});
  return j;
}

std::vector<Word> words_from_json(const Json& j) {
  std::vector<Word> out;
  if (!j.is_array()) return out;
  for (const auto& e : j) {
    if (!e.is_object() || !e.contains("text") || !e["text"].is_string()) continue;
    Word w{e["text"].get<std::string>(), e.value("startFl", int64_t{0}), e.value("endFl", int64_t{0})};
    if (!w.text.empty() && w.end_fl > w.start_fl) out.push_back(std::move(w));
  }
  return out;
}

}  // namespace ac::asr
