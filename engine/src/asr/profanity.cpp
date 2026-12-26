#include "asr/profanity.h"

#include <algorithm>
#include <map>
#include <stdexcept>

#include "core/flicks.h"
#include "text/unicode.h"

namespace ac::asr {
namespace {

std::vector<std::string> keys_of(const std::string& text) {
  std::vector<std::string> out;
  std::string cur;
  for (const char c : text + " ") {
    if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
      const std::string k = word_key(cur);
      if (!k.empty()) out.push_back(k);
      cur.clear();
    } else {
      cur += c;
    }
  }
  return out;
}

std::string joined(const std::vector<std::string>& keys) {
  std::string s;
  for (const auto& k : keys) s += (s.empty() ? "" : " ") + k;
  return s;
}

std::string folded(const std::string& key) {
  auto cps = text::utf8_decode(key);
  for (auto& c : cps) c = base_cp(c);
  return text::utf8_encode(cps);
}

// Spaces squeezed, NFC; throws on what F-052 item 2 forbids.
std::string checked(const std::string& raw) {
  std::string s;
  for (const char c : text::nfc(raw) + " ") {
    if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
      if (!s.empty() && s.back() != ' ') s += ' ';
    } else {
      s += c;
    }
  }
  while (!s.empty() && s.back() == ' ') s.pop_back();
  const auto cps = text::utf8_decode(s);
  const auto spaces = std::count(cps.begin(), cps.end(), static_cast<uint32_t>(' '));
  const bool chars_ok = std::all_of(cps.begin(), cps.end(), [](uint32_t c) {
    return c == ' ' || (c >= '0' && c <= '9') || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
           (c >= 0xC0 && c <= 0x1B0 && c != 0xD7 && c != 0xF7) || (c >= 0x1E00 && c <= 0x1EFF);
  });
  if (cps.empty()) throw std::invalid_argument("bad_entry: empty text");
  if (cps.size() > 50 || spaces > 4) throw std::invalid_argument("bad_entry: too long: " + s);
  if (!chars_ok) throw std::invalid_argument("bad_entry: only letters, digits and spaces: " + s);
  return s;
}

std::vector<std::string> table(const Json& j, const char* key, const std::vector<std::string>& def) {
  if (!j.contains(key)) return def;
  std::vector<std::string> out;
  for (const auto& w : j[key]) {
    const auto k = keys_of(w.get<std::string>());
    if (k.size() != 1) throw std::invalid_argument(std::string("bad_entry: one word each in '") + key + "'");
    if (std::find(out.begin(), out.end(), k[0]) == out.end()) out.push_back(k[0]);
  }
  if (out.size() > 50) throw std::invalid_argument(std::string("bad_entry: more than 50 words in '") + key + "'");
  return out;
}

struct Pattern {
  std::vector<std::string> keys;
  const BadEntry* entry;
  bool risky, conditional;
  std::string prev;
};

}  // namespace

const WordList& default_word_list() {
  static const WordList list = [] {
    WordList l;
    const auto add = [&](const char* t, std::vector<BadVariant> v = {}, bool risky = false, bool before = false,
                         bool after = false) {
      l.entries.push_back({t, std::move(v), risky, true, false, before, after, "default"});
    };
    add("địt mẹ mày");
    add("địt mẹ");
    add("đụ má", {{"đù má"}});
    add("mẹ mày", {{"mẹ mình", true}}, false, true);
    add("má mày", {}, false, true);
    add("mẹ tao", {}, false, true);
    add("what the fuck");
    add("địt", {{"đit"}});
    add("đụ");
    add("đéo", {{"đeo", true, true}, {"điếu", true, true}, {"đéu", true, true}, {"déo", true, true}});
    add("đếch");
    add("cứt", {{"cất", true, false, "như"}, {"cắt", true, false, "như"}, {"cứ", true, false, "như"}});
    for (const char* t : {"lồn", "buồi", "cặc", "đm", "đcm", "vcl", "vl"}) add(t);
    add("fuck", {{"fucking"}, {"fucked"}});
    add("shit");
    add("phắc", {{"phắk"}, {"fắc"}, {"phấc"}});
    add("mẹ", {}, false, true, true);
    add("má", {}, false, true, true);
    for (const char* t : {"đái", "ỉa", "chó"}) add(t, {}, true);
    l.next = {"gì", "nào", "biết", "có", "được", "ngủ", "đi", "phải", "hiểu", "care",
              "quan", "ra", "thể", "cần", "thèm", "sao", "làm", "nói", "ai", "đâu"};
    l.before = {"bố", "ba", "ý", "của", "cho", "với", "nhà", "và", "là", "thương", "gọi",
                "hỏi", "bảo", "cha", "con", "cháu", "bà", "ông", "làm", "nhớ", "đưa"};
    l.after = {"nào", "em", "anh", "con", "cháu", "ơi", "tôi", "bạn", "già", "vợ", "chồng",
               "đẻ", "ruột", "của", "ấy", "đấy", "cô", "chú", "bé", "bỉm", "và", "với", "người"};
    return l;
  }();
  return list;
}

Json to_json(const WordList& l) {
  Json entries = Json::array();
  for (const auto& e : l.entries) {
    Json v = Json::array();
    for (const auto& x : e.variants) {
      v.push_back(Json{{"text", x.text}, {"risky", x.risky}, {"conditional", x.conditional}});
      if (!x.prev.empty()) v.back()["prev"] = x.prev;
    }
    entries.push_back(Json{{"text", e.text}, {"variants", std::move(v)}, {"risky", e.risky}, {"enabled", e.enabled},
                           {"fold", e.fold}, {"before", e.before}, {"after", e.after}, {"source", e.source}});
  }
  return Json{{"format", "autocut.wordlist"}, {"version", 1}, {"entries", std::move(entries)},
              {"next", l.next}, {"before", l.before}, {"after", l.after}};
}

WordList word_list_from_json(const Json& j) {
  const WordList& def = default_word_list();
  if (!j.is_object() || !j.contains("entries") || !j["entries"].is_array())
    throw std::invalid_argument("bad_entry: word list needs 'entries'");
  WordList l;
  try {
    std::set<std::string> seen;
    const auto once = [&](const std::string& t, bool conditional) {
      if (!seen.insert(joined(keys_of(t)) + (conditional ? "|next" : "")).second)
        throw std::invalid_argument("duplicate_entry: " + t);
    };
    for (const auto& e : j["entries"]) {
      BadEntry b;
      b.text = checked(e.at("text").get<std::string>());
      once(b.text, false);
      if (e.contains("variants")) {
        for (const auto& v : e["variants"]) {
          BadVariant x;
          x.text = checked(v.at("text").get<std::string>());
          x.risky = v.value("risky", false);
          x.conditional = v.value("conditional", false);
          if (v.contains("prev")) x.prev = joined(keys_of(checked(v["prev"].get<std::string>())));
          once((x.prev.empty() ? "" : x.prev + " ") + x.text, x.conditional);
          b.variants.push_back(std::move(x));
        }
      }
      if (b.variants.size() > 10) throw std::invalid_argument("bad_entry: more than 10 variants: " + b.text);
      b.risky = e.value("risky", false);
      b.enabled = e.value("enabled", true);
      b.fold = e.value("fold", false);
      b.before = e.value("before", false);
      b.after = e.value("after", false);
      b.source = e.value("source", std::string("user"));
      l.entries.push_back(std::move(b));
      if (l.entries.size() > kMaxEntries) throw std::invalid_argument("bad_entry: too many entries");
    }
    l.next = table(j, "next", def.next);
    l.before = table(j, "before", def.before);
    l.after = table(j, "after", def.after);
  } catch (const nlohmann::json::exception& e) {
    throw std::invalid_argument(std::string("bad_entry: ") + e.what());
  }
  return l;
}

std::vector<BadMatch> find_bad_words(const std::vector<Word>& words, const WordList& list, std::vector<Word>* heavy) {
  std::map<std::string, std::vector<Pattern>> plain, fold;  // by first syllable
  const auto put = [&](const BadEntry& e, const std::string& t, bool risky, bool conditional,
                       const std::string& prev) {
    Pattern p{keys_of(t), &e, risky, conditional, prev};
    if (p.keys.empty()) return;
    if (e.fold)
      for (auto& k : p.keys) k = folded(k);
    auto& m = e.fold ? fold : plain;
    m[p.keys[0]].push_back(std::move(p));
  };
  for (const auto& e : list.entries) {
    if (!e.enabled) continue;
    put(e, e.text, e.risky, false, "");
    for (const auto& v : e.variants) put(e, v.text, e.risky || v.risky, v.conditional, v.prev);
  }
  const std::set<std::string> next(list.next.begin(), list.next.end()), before(list.before.begin(), list.before.end()),
      after(list.after.begin(), list.after.end());
  std::vector<std::string> keys, bare;
  for (const auto& w : words) {
    keys.push_back(word_key(w.text));
    bare.push_back(folded(keys.back()));
  }
  std::vector<BadMatch> out;
  for (size_t i = 0; i < words.size();) {
    const Pattern* best = nullptr;
    const auto look = [&](const std::map<std::string, std::vector<Pattern>>& m, const std::vector<std::string>& k) {
      const auto it = m.find(k[i]);
      if (it == m.end()) return;
      for (const Pattern& p : it->second) {
        const size_t n = p.keys.size();
        if (i + n > k.size() || (best != nullptr && best->keys.size() >= n)) continue;
        if (!std::equal(p.keys.begin(), p.keys.end(), k.begin() + static_cast<std::ptrdiff_t>(i))) continue;
        if (!p.prev.empty() && (i == 0 || keys[i - 1] != p.prev)) continue;
        if (p.conditional && (i + n >= keys.size() || !next.count(keys[i + n]))) continue;
        best = &p;
      }
    };
    look(plain, keys);
    look(fold, bare);
    if (best == nullptr) {
      ++i;
      continue;
    }
    BadMatch m;
    m.first = i;
    m.count = best->keys.size();
    m.entry = best->entry->text;
    const size_t end = i + m.count;
    if (best->entry->before && i > 0 && before.count(keys[i - 1])) m.reason = "literal";
    if (best->entry->after && end < keys.size() && after.count(keys[end])) m.reason = "literal";
    if (m.reason.empty() && best->risky) m.reason = "risky";
    m.selected = m.reason.empty();
    out.push_back(std::move(m));
    i = end;
  }

  // Ranges full of swearing: recognisers miss a third to a half there.
  std::vector<Word> spans;
  for (const auto& m : out) spans.push_back({"", words[m.first].start_fl, words[m.first + m.count - 1].end_fl});
  std::vector<Word> joined_ranges = heavy_ranges(spans);
  // There, "mẹ mình" is nearly always a misheard "mẹ mày".
  const std::string misheard = joined(keys_of("mẹ mình"));
  for (auto& m : out) {
    if (m.count != 2 || m.reason != "risky" || keys[m.first] + " " + keys[m.first + 1] != misheard) continue;
    const int64_t at = words[m.first].start_fl;
    for (const auto& r : joined_ranges)
      if (at >= r.start_fl && at < r.end_fl) {
        m.reason.clear();
        m.selected = true;
      }
  }
  if (heavy != nullptr) *heavy = std::move(joined_ranges);
  return out;
}

std::vector<Word> heavy_ranges(const std::vector<Word>& spans) {
  std::vector<Word> ranges;
  for (const auto& [n, seconds] : {std::pair<size_t, int64_t>{3, 30}, {5, 60}}) {
    for (size_t k = 0; k + n <= spans.size(); ++k)
      if (spans[k + n - 1].start_fl - spans[k].start_fl <= seconds * core::kFlicksPerSecond)
        ranges.push_back({"", spans[k].start_fl, spans[k + n - 1].end_fl});
  }
  std::sort(ranges.begin(), ranges.end(), [](const Word& a, const Word& b) { return a.start_fl < b.start_fl; });
  std::vector<Word> out;
  for (const auto& r : ranges) {
    if (!out.empty() && r.start_fl <= out.back().end_fl)
      out.back().end_fl = std::max(out.back().end_fl, r.end_fl);
    else
      out.push_back(r);
  }
  return out;
}

std::vector<std::string> hint_phrases(const WordList& list) {
  static const std::map<std::string, std::vector<std::string>> said = {
      {"đéo", {"cái đéo", "đéo gì"}}, {"cặc", {"như cặc", "con cặc"}}, {"cứt", {"như cứt"}},
      {"lồn", {"vãi lồn", "cái lồn"}}, {"mẹ", {"mẹ nó", "bỏ mẹ", "kệ mẹ"}}, {"buồi", {"cái buồi"}},
  };
  std::vector<std::string> out;
  for (const auto& e : list.entries) {
    if (!e.enabled || e.risky) continue;
    const std::string key = joined(keys_of(e.text));
    if (!(e.before && e.after)) out.push_back(key);  // plain "mẹ", "má" are everyday words
    const auto it = said.find(key);
    if (it != said.end()) out.insert(out.end(), it->second.begin(), it->second.end());
  }
  return out;
}

void merge_hinted(Json* rows, const Json& hinted) {
  constexpr int64_t kNear = 200 * core::kFlicksPerMillisecond;
  for (const Json& h : hinted) {
    const int64_t a = h["srcStartFl"].get<int64_t>(), b = h["srcEndFl"].get<int64_t>();
    bool known = false, better = false;
    Json kept = Json::array();
    for (const Json& r : *rows) {
      const int64_t near = r["entry"] == h["entry"] ? kNear : 0;
      const bool same = r["srcStartFl"].get<int64_t>() < b + near && r["srcEndFl"].get<int64_t>() > a - near;
      if (same && h["selected"].get<bool>() && !r["selected"].get<bool>()) {
        better = true;  // replaced below
        continue;
      }
      known = known || same;
      kept.push_back(r);
    }
    if (known && !better) continue;
    *rows = std::move(kept);
    if (known) continue;
    rows->push_back(h);
    rows->back()["hinted"] = true;
  }
  std::vector<Json> sorted(rows->begin(), rows->end());
  std::stable_sort(sorted.begin(), sorted.end(), [](const Json& x, const Json& y) {
    return x["srcStartFl"].get<int64_t>() < y["srcStartFl"].get<int64_t>();
  });
  *rows = Json(sorted);
}

}  // namespace ac::asr
