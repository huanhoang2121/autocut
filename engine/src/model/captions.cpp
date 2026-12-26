#include "model/captions.h"

#include <algorithm>
#include <cstdio>
#include <map>
#include <set>

#include "model/mutes.h"
#include "text/unicode.h"

namespace ac::model {
namespace {

using asr::Word;
constexpr int64_t kMs = core::kFlicksPerMillisecond;
constexpr int64_t kBreakGap = 300 * kMs;
constexpr int64_t kCloseGap = 150 * kMs;

[[noreturn]] void bad(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_command", detail);
}

int64_t i64(const Json& j, const char* key) {
  const auto it = j.find(key);
  if (it == j.end() || !it->is_number_integer()) bad(std::string("missing integer '") + key + "'");
  return it->get<int64_t>();
}
std::string str(const Json& j, const char* key) {
  const auto it = j.find(key);
  if (it == j.end() || !it->is_string()) bad(std::string("missing string '") + key + "'");
  return it->get<std::string>();
}
bool flag(const Json& j, const char* key, bool def) {
  const auto it = j.find(key);
  if (it == j.end() || it->is_null()) return def;
  if (!it->is_boolean()) bad(std::string("'") + key + "' must be a boolean");
  return it->get<bool>();
}

std::vector<std::string> split_words(const std::string& content) {
  std::vector<std::string> out;
  std::string cur;
  for (const char c : text::nfc(content) + " ") {
    if (c == ' ' || c == '\n' || c == '\r' || c == '\t') {
      if (!cur.empty()) out.push_back(cur);
      cur.clear();
    } else {
      cur += c;
    }
  }
  return out;
}

std::string join(const std::vector<Word>& words) {
  std::string s;
  for (const auto& w : words) s += (s.empty() ? "" : " ") + w.text;
  return s;
}

Json info_of(const Clip& c) {
  return c.extra.is_object() && c.extra.contains("caption") && c.extra["caption"].is_object() ? c.extra["caption"]
                                                                                               : Json::object();
}
void set_info(Clip& c, const char* key, const Json& value) {
  Json i = info_of(c);
  i[key] = value;
  if (!c.extra.is_object()) c.extra = Json::object();
  c.extra["caption"] = std::move(i);
}

std::vector<Word> words_of(const Clip& c) {
  if (!c.text.is_object()) return {};
  if (c.text.contains("words")) return asr::words_from_json(c.text["words"]);
  return estimate_words(c.text.value("content", std::string()), c.duration_fl());
}

// Makes word times valid for a clip of this length: increasing, inside, >= 1 flick.
std::vector<Word> fitted(std::vector<Word> w, int64_t duration) {
  const int64_t n = static_cast<int64_t>(w.size());
  int64_t prev = 0;
  for (int64_t i = 0; i < n; ++i) {
    Word& x = w[static_cast<size_t>(i)];
    x.start_fl = std::clamp(x.start_fl, prev, std::max(prev, duration - (n - i)));
    x.end_fl = std::clamp(x.end_fl, x.start_fl + 1, std::max(x.start_fl + 1, duration - (n - i - 1)));
    prev = x.end_fl;
  }
  return w;
}

void set_words(Clip& c, const std::vector<Word>& words) {
  c.text["words"] = asr::words_to_json(fitted(words, c.duration_fl()));
  c.text.erase("content");
  // Same checks as text.update.
  try {
    c.text = text::TextSpec::from_json(c.text).to_json();
  } catch (const std::invalid_argument& e) {
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_text", e.what());
  }
}

int subtitle_track(const Document& d) {
  for (size_t i = 0; i < d.tracks.size(); ++i)
    if (d.tracks[i]->type == TrackType::Subtitle) return static_cast<int>(i);
  return -1;
}

// Words (timeline time) -> caption clip; times snapped to frames by the caller.
Clip make_caption(Editor& ed, int64_t start, int64_t end, std::vector<Word> words, const Json& look, Json info) {
  Clip c;
  c.id = ed.new_id("c");
  c.type = ClipType::Text;
  c.start_fl = start;
  set_duration(c, end - start);
  c.text = look.is_object() ? look : Json::object();
  if (!c.text.contains("preset")) c.text["preset"] = text::kPresetKaraoke;
  for (auto& w : words) {
    w.start_fl -= start;
    w.end_fl -= start;
  }
  set_words(c, words);
  c.extra["caption"] = std::move(info);
  return c;
}

// Look (preset, font) shared by the captions already there.
Json current_look(const Document& d) {
  const int ti = subtitle_track(d);
  if (ti >= 0) {
    for (const auto& c : d.tracks[static_cast<size_t>(ti)]->items) {
      if (!c->text.is_object()) continue;
      Json look = c->text;
      look.erase("words");
      look.erase("content");
      return look;
    }
  }
  return Json{{"preset", text::kPresetKaraoke}};
}

const Clip& caption(Editor& ed, const Id& id) {
  const Clip& c = ed.clip(id);
  if (ed.doc().tracks[static_cast<size_t>(ed.track_of(id))]->type != TrackType::Subtitle)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_caption", id + " is not a caption");
  return c;
}

// Adds captions (sorted, disjoint after this) to the one subtitle track.
void add_captions(Editor& ed, std::vector<Clip> add, Json& result) {
  Json created = Json::array();
  if (!add.empty()) {
    int ti = subtitle_track(ed.doc());
    if (ti < 0) ti = ed.add_track(TrackType::Subtitle);
    Track& t = ed.track_mut(ti);
    for (auto& c : add) {
      created.push_back(c.id);
      t.items.push_back(std::make_shared<const Clip>(std::move(c)));
    }
    std::stable_sort(t.items.begin(), t.items.end(),
                     [](const ClipPtr& a, const ClipPtr& b) { return a->start_fl < b->start_fl; });
    result["trackId"] = t.id;
  }
  result["created"] = std::move(created);
}

bool overlaps_any(const Document& d, int64_t a, int64_t b, const Id& except = {}) {
  const int ti = subtitle_track(d);
  if (ti < 0) return false;
  for (const auto& c : d.tracks[static_cast<size_t>(ti)]->items)
    if (c->id != except && c->start_fl < b && c->end_fl() > a) return true;
  return false;
}

// ---------------------------------------------------------------------------
// Commands
// ---------------------------------------------------------------------------
// {"asr": result of ac_asr_start, "keepEdited": bool}: replaces the captions
// inside the recognised ranges. A clip trimmed, sped up or deleted since then
// is skipped and listed in "staleClipIds"; a moved one gets its captions there.
void cmd_apply(Editor& ed, const Json& cmd, Json& result) {
  if (!cmd.contains("asr") || !cmd["asr"].is_object()) bad("missing object 'asr'");
  const Json& in = cmd["asr"];
  const bool keep_edited = flag(cmd, "keepEdited", false);
  const Json look = in.contains("look") && in["look"].is_object() ? in["look"] : current_look(ed.doc());
  struct Piece {
    int64_t a, b, delta;
    Id track;
  };
  std::map<Id, Piece> pieces;
  Json stale = Json::array();
  try {
    for (const auto& p : in.at("clips")) {
      const Id id = p.at("clipId").get<std::string>();
      int ti = 0, ii = 0;
      const Clip* c = ed.doc().find_clip(id, &ti, &ii) ? ed.doc().clip(id) : nullptr;
      if (c == nullptr || c->src_in_fl != p.at("srcInFl").get<int64_t>() ||
          c->src_out_fl != p.at("srcOutFl").get<int64_t>() ||
          c->duration_fl() != p.at("durationFl").get<int64_t>()) {
        stale.push_back(id);
        continue;
      }
      const int64_t delta = c->start_fl - p.at("startFl").get<int64_t>();
      pieces[id] = {p.at("fromFl").get<int64_t>() + delta, p.at("toFl").get<int64_t>() + delta, delta,
                    ed.doc().tracks[static_cast<size_t>(ti)]->id};
    }
    // Out with the old captions of these ranges.
    size_t removed = 0;
    const int ti = subtitle_track(ed.doc());
    if (ti >= 0) {
      std::vector<ClipPtr> keep;
      for (const auto& c : ed.doc().tracks[static_cast<size_t>(ti)]->items) {
        const int64_t mid = c->start_fl + c->duration_fl() / 2;
        const bool hit = std::any_of(pieces.begin(), pieces.end(),
                                     [&](const auto& p) { return mid >= p.second.a && mid < p.second.b; });
        const Json info = info_of(*c);
        const bool own = info.value("edited", false) || info.value("source", std::string()) != "auto";
        if (hit && !(keep_edited && own)) {
          ++removed;
          continue;
        }
        keep.push_back(c);
      }
      if (removed > 0) ed.track_mut(ti).items = std::move(keep);
    }
    // In with the new ones.
    std::vector<CaptionRow> rows;
    for (const auto& c : in.at("captions")) {
      const auto it = pieces.find(c.at("clipId").get<std::string>());
      if (it == pieces.end()) continue;
      std::vector<Word> words = asr::words_from_json(c.at("words"));
      for (auto& w : words) {
        w.start_fl += it->second.delta;
        w.end_fl += it->second.delta;
      }
      if (!words.empty()) rows.push_back({it->second.track, std::move(words)});
    }
    size_t dropped = 0;
    const size_t count = place_captions(ed, std::move(rows), look, &dropped, result);
    result["count"] = count;
    result["removed"] = removed;
    result["dropped"] = dropped;
    result["staleClipIds"] = stale;
  } catch (const nlohmann::json::exception& e) {
    bad(std::string("asr result: ") + e.what());
  }
}

// {"clipId", "text"?, "startFl"?, "endFl"?}
void cmd_update(Editor& ed, const Json& cmd, Json& result) {
  Clip c = caption(ed, str(cmd, "clipId"));
  std::vector<Word> words = words_of(c);
  const int64_t old_dur = c.duration_fl();
  if (cmd.contains("startFl") || cmd.contains("endFl")) {
    const int64_t a = cmd.contains("startFl") ? ed.snap(i64(cmd, "startFl")) : c.start_fl;
    const int64_t b = cmd.contains("endFl") ? ed.snap(i64(cmd, "endFl")) : c.end_fl();
    if (a < 0 || b - a < ed.frame()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", "caption too short");
    if (overlaps_any(ed.doc(), a, b, c.id))
      throw CommandError(AC_ERR_INVALID_ARGUMENT, "caption_overlap", "another caption is there");
    c.start_fl = a;
    set_duration(c, b - a);
    for (auto& w : words) {  // stretch with the edges (item 5)
      w.start_fl = static_cast<int64_t>(static_cast<double>(w.start_fl) * static_cast<double>(b - a) / static_cast<double>(old_dur));
      w.end_fl = static_cast<int64_t>(static_cast<double>(w.end_fl) * static_cast<double>(b - a) / static_cast<double>(old_dur));
    }
  }
  if (cmd.contains("text")) {
    const std::vector<std::string> now = split_words(str(cmd, "text"));
    if (now.empty()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "empty_text", "no text");
    if (now.size() == words.size()) {
      for (size_t i = 0; i < now.size(); ++i) words[i].text = now[i];
    } else {
      words = estimate_words(str(cmd, "text"), c.duration_fl());
      set_info(c, "estimated", true);
    }
  }
  set_words(c, words);
  set_info(c, "edited", true);
  ed.replace_clip(c);
  Track& t = ed.track_mut(ed.track_of(c.id));  // keep the track sorted
  std::stable_sort(t.items.begin(), t.items.end(),
                   [](const ClipPtr& x, const ClipPtr& y) { return x->start_fl < y->start_fl; });
  result["clipId"] = c.id;
}

// Shares the words of `c` out between [start, at) and [at, end).
std::pair<Clip, Clip> split_at(const Clip& c, int64_t at, size_t first_right) {
  const std::vector<Word> words = words_of(c);
  const int64_t offset = at - c.start_fl;
  Clip left = c, right = c;
  set_duration(left, offset);
  right.start_fl = at;
  set_duration(right, c.duration_fl() - offset);
  std::vector<Word> l(words.begin(), words.begin() + static_cast<std::ptrdiff_t>(first_right));
  std::vector<Word> r(words.begin() + static_cast<std::ptrdiff_t>(first_right), words.end());
  for (auto& w : r) {
    w.start_fl -= offset;
    w.end_fl -= offset;
  }
  if (!l.empty()) set_words(left, l);
  if (!r.empty()) set_words(right, r);
  return {left, right};
}

size_t words_before(const Clip& c, int64_t offset) {
  size_t n = 0;
  for (const auto& w : words_of(c))
    if (w.start_fl + (w.end_fl - w.start_fl) / 2 < offset) ++n;
  return n;
}

// {"clipId", "wordIndex"}: the word starts the second caption.
void cmd_split(Editor& ed, const Json& cmd, Json& result) {
  const Clip c = caption(ed, str(cmd, "clipId"));
  const std::vector<Word> words = words_of(c);
  const int64_t k = i64(cmd, "wordIndex");
  if (k < 1 || k >= static_cast<int64_t>(words.size()))
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_split", "wordIndex must leave words on both sides");
  if (c.duration_fl() < 2 * ed.frame()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", "caption too short");
  const int64_t at = std::clamp(ed.snap(c.start_fl + words[static_cast<size_t>(k)].start_fl), c.start_fl + ed.frame(),
                                c.end_fl() - ed.frame());
  auto [left, right] = split_at(c, at, static_cast<size_t>(k));
  right.id = ed.new_id("c");
  set_info(left, "edited", true);
  set_info(right, "edited", true);
  ed.replace_clip(left);
  result["leftId"] = left.id;
  result["rightId"] = right.id;
  result["created"] = Json::array({right.id});
  ed.insert_sorted(ed.track_of(left.id), std::move(right));
}

// {"clipIds": [..]}: neighbours become one caption.
void cmd_merge(Editor& ed, const Json& cmd, Json& result) {
  std::set<Id> ids;
  if (!cmd.contains("clipIds") || !cmd["clipIds"].is_array()) bad("missing array 'clipIds'");
  for (const auto& e : cmd["clipIds"]) {
    if (!e.is_string()) bad("'clipIds' must contain strings");
    caption(ed, e.get<std::string>());
    ids.insert(e.get<std::string>());
  }
  if (ids.size() < 2) bad("merge needs two captions");
  const Track& t = *ed.doc().tracks[static_cast<size_t>(ed.track_of(*ids.begin()))];
  std::vector<Clip> run;
  bool ended = false;
  for (const auto& c : t.items) {
    if (ids.count(c->id)) {
      if (ended) throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_adjacent", "captions are not next to each other");
      run.push_back(*c);
    } else if (!run.empty()) {
      ended = true;
    }
  }
  if (run.size() != ids.size()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_adjacent", "different tracks");
  Clip m = run.front();
  std::vector<Word> words;
  for (const Clip& c : run) {
    for (Word w : words_of(c)) {
      w.start_fl += c.start_fl - m.start_fl;
      w.end_fl += c.start_fl - m.start_fl;
      words.push_back(std::move(w));
    }
    if (info_of(c).value("estimated", false)) set_info(m, "estimated", true);
  }
  set_duration(m, run.back().end_fl() - m.start_fl);
  set_words(m, words);
  set_info(m, "edited", true);
  Json removed = Json::array();
  for (size_t i = 1; i < run.size(); ++i) {
    ed.remove_clip(run[i].id);
    removed.push_back(run[i].id);
  }
  ed.replace_clip(m);
  result["clipId"] = m.id;
  result["removed"] = std::move(removed);
}

// {"text", "startFl", "endFl"?}: shortened to the free room.
void cmd_add(Editor& ed, const Json& cmd, Json& result) {
  const int64_t a = ed.snap(i64(cmd, "startFl"));
  int64_t b = cmd.contains("endFl") ? ed.snap(i64(cmd, "endFl")) : a + ed.snap(core::kFlicksPerSecond);
  const int ti = subtitle_track(ed.doc());
  if (a < 0) bad("startFl must be >= 0");
  if (ti >= 0) {
    for (const auto& c : ed.doc().tracks[static_cast<size_t>(ti)]->items) {
      if (c->start_fl <= a && c->end_fl() > a)
        throw CommandError(AC_ERR_INVALID_ARGUMENT, "caption_overlap", "another caption is there");
      if (c->start_fl > a) b = std::min(b, c->start_fl);
    }
  }
  if (b - a < ed.frame()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", "no room for a caption");
  std::vector<Word> words = estimate_words(str(cmd, "text"), b - a);
  if (words.empty()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "empty_text", "no text");
  for (auto& w : words) {
    w.start_fl += a;
    w.end_fl += a;
  }
  std::vector<Clip> add;
  add.push_back(make_caption(ed, a, b, std::move(words), current_look(ed.doc()),
                             Json{{"source", "manual"}, {"estimated", true}}));
  result["clipId"] = add.front().id;
  add_captions(ed, std::move(add), result);
}

void cmd_clear(Editor& ed, const Json&, Json& result) {
  size_t n = 0;
  auto& tracks = ed.doc_mut().tracks;
  for (auto it = tracks.begin(); it != tracks.end();) {
    if ((*it)->type != TrackType::Subtitle) {
      ++it;
      continue;
    }
    n += (*it)->items.size();
    it = tracks.erase(it);
  }
  ed.reset_tracks();
  result["removed"] = n;
}

// {"find", "replace", "matchCase", "ignoreAccents"}
void cmd_replace(Editor& ed, const Json& cmd, Json& result) {
  const bool match_case = flag(cmd, "matchCase", false);
  const bool no_accents = flag(cmd, "ignoreAccents", false);
  const auto fold = [&](uint32_t c) {
    if (!match_case) c = asr::lower_cp(c);
    return no_accents ? asr::base_cp(c) : c;
  };
  const auto find = text::utf8_decode(text::nfc(str(cmd, "find")));
  const auto with = text::utf8_decode(text::nfc(str(cmd, "replace")));
  if (find.empty()) bad("'find' is empty");
  size_t hits = 0, changed = 0;
  const int ti = subtitle_track(ed.doc());
  if (ti >= 0) {
    std::vector<ClipPtr> items;
    for (const auto& item : ed.doc().tracks[static_cast<size_t>(ti)]->items) {
      const auto text = text::utf8_decode(join(words_of(*item)));
      std::vector<uint32_t> out;
      size_t here = 0;
      for (size_t i = 0; i < text.size();) {
        bool eq = i + find.size() <= text.size();
        for (size_t k = 0; eq && k < find.size(); ++k) eq = fold(text[i + k]) == fold(find[k]);
        if (eq) {
          out.insert(out.end(), with.begin(), with.end());
          i += find.size();
          ++here;
        } else {
          out.push_back(text[i++]);
        }
      }
      if (here == 0) {
        items.push_back(item);
        continue;
      }
      hits += here;
      ++changed;
      const std::string s = text::utf8_encode(out);
      const auto now = split_words(s);
      if (now.empty()) continue;  // nothing left: the caption goes
      Clip c = *item;
      std::vector<Word> words = words_of(c);
      if (now.size() == words.size()) {
        for (size_t i = 0; i < now.size(); ++i) words[i].text = now[i];
      } else {
        words = estimate_words(s, c.duration_fl());
        set_info(c, "estimated", true);
      }
      set_words(c, words);
      set_info(c, "edited", true);
      items.push_back(std::make_shared<const Clip>(std::move(c)));
    }
    if (hits > 0) ed.track_mut(ti).items = std::move(items);
  }
  result["replaced"] = hits;
  result["captions"] = changed;
}

// {"names":[{"right","heard":[..]}]}: the name dictionary on captions already there.
void cmd_apply_names(Editor& ed, const Json& cmd, Json& result) {
  const auto names = cmd.contains("names") ? asr::names_from_json(cmd["names"]) : asr::default_names();
  size_t fixed = 0;
  const int ti = subtitle_track(ed.doc());
  if (ti >= 0) {
    std::vector<ClipPtr> items = ed.doc().tracks[static_cast<size_t>(ti)]->items;
    for (auto& item : items) {
      std::vector<Word> words = words_of(*item);
      const size_t n = asr::apply_names(&words, names);
      if (n == 0) continue;
      fixed += n;
      Clip c = *item;
      set_words(c, words);
      item = std::make_shared<const Clip>(std::move(c));
    }
    if (fixed > 0) ed.track_mut(ti).items = std::move(items);
  }
  result["fixed"] = fixed;
}

// {"look": {"preset"?, "font"?}}: one look for all captions.
void cmd_set_look(Editor& ed, const Json& cmd, Json& result) {
  if (!cmd.contains("look") || !cmd["look"].is_object()) bad("missing object 'look'");
  const int ti = subtitle_track(ed.doc());
  size_t n = 0;
  if (ti >= 0) {
    std::vector<ClipPtr> items = ed.doc().tracks[static_cast<size_t>(ti)]->items;
    for (auto& item : items) {
      Clip c = *item;
      const std::vector<Word> words = words_of(c);
      for (const char* k : {"preset", "font"}) {
        if (!cmd["look"].contains(k)) continue;
        if (cmd["look"][k].is_null()) {
          c.text.erase(k);
        } else {
          c.text[k] = cmd["look"][k];
        }
      }
      if (!c.text.contains("preset")) c.text["preset"] = text::kPresetKaraoke;
      set_words(c, words);
      item = std::make_shared<const Clip>(std::move(c));
      ++n;
    }
    if (n > 0) ed.track_mut(ti).items = std::move(items);
  }
  result["captions"] = n;
}

// --- SRT -------------------------------------------------------------------
bool srt_time(const std::string& s, size_t* pos, int64_t* ms) {
  int h = 0, m = 0, sec = 0, frac = 0, n = 0;
  if (std::sscanf(s.c_str() + *pos, " %d:%d:%d%*[,.]%d%n", &h, &m, &sec, &frac, &n) != 4 || n == 0) return false;
  if (h < 0 || m < 0 || m > 59 || sec < 0 || sec > 59 || frac < 0 || frac > 999) return false;
  *ms = ((h * 60LL + m) * 60 + sec) * 1000 + frac;
  *pos += static_cast<size_t>(n);
  return true;
}

// {"srt": text, "replace": bool}
void cmd_import_srt(Editor& ed, const Json& cmd, Json& result) {
  std::string in = str(cmd, "srt");
  if (in.rfind("\xEF\xBB\xBF", 0) == 0) in.erase(0, 3);
  if (flag(cmd, "replace", true)) cmd_clear(ed, cmd, result);
  std::vector<std::string> lines;
  std::string cur;
  for (const char c : in + "\n") {
    if (c == '\n') {
      if (!cur.empty() && cur.back() == '\r') cur.pop_back();
      lines.push_back(cur);
      cur.clear();
    } else {
      cur += c;
    }
  }
  struct Row {
    int64_t a, b;
    std::string text;
    size_t line;
  };
  std::vector<Row> rows;
  Json errors = Json::array();
  for (size_t i = 0; i < lines.size(); ++i) {
    const size_t arrow = lines[i].find("-->");
    if (arrow == std::string::npos) continue;
    size_t pos = 0, pos2 = arrow + 3;
    int64_t a = 0, b = 0;
    const size_t at = i + 1;
    const bool ok = srt_time(lines[i], &pos, &a) && srt_time(lines[i], &pos2, &b) && b > a;
    std::string text;
    while (i + 1 < lines.size() && !lines[i + 1].empty() && lines[i + 1].find("-->") == std::string::npos) {
      ++i;
      text += (text.empty() ? "" : " ") + lines[i];
    }
    std::string plain;  // <i>, <font ...> and {\an8} tags
    int depth = 0;
    for (const char c : text) {
      if (c == '<' || c == '{') ++depth;
      if (depth == 0) plain += c;
      if ((c == '>' || c == '}') && depth > 0) --depth;
    }
    if (!ok || split_words(plain).empty()) {
      errors.push_back(at);
      continue;
    }
    rows.push_back({ed.snap(a * kMs), ed.snap(b * kMs), plain, at});
  }
  std::stable_sort(rows.begin(), rows.end(), [](const Row& x, const Row& y) { return x.a < y.a; });
  const Json look = current_look(ed.doc());
  std::vector<Clip> add;
  for (const Row& r : rows) {
    const int64_t a = add.empty() ? r.a : std::max(r.a, add.back().end_fl());
    if (r.b - a < ed.frame() || overlaps_any(ed.doc(), a, r.b)) {
      errors.push_back(r.line);
      continue;
    }
    std::vector<Word> words = estimate_words(r.text, r.b - a);
    for (auto& w : words) {
      w.start_fl += a;
      w.end_fl += a;
    }
    add.push_back(make_caption(ed, a, r.b, std::move(words), look, Json{{"source", "srt"}, {"estimated", true}}));
  }
  if (add.empty()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_srt", "no captions in this file");
  result["count"] = add.size();
  result["errorLines"] = std::move(errors);
  add_captions(ed, std::move(add), result);
  result.erase("created");
}

std::string srt_stamp(int64_t fl) {
  const int64_t ms = (fl + kMs / 2) / kMs;
  char buf[32];
  std::snprintf(buf, sizeof(buf), "%02d:%02d:%02d,%03d", static_cast<int>(ms / 3600000), static_cast<int>(ms / 60000 % 60),
                static_cast<int>(ms / 1000 % 60), static_cast<int>(ms % 1000));
  return buf;
}

using Handler = void (*)(Editor&, const Json&, Json&);
const std::map<std::string, Handler>& handlers() {
  static const std::map<std::string, Handler> h{
      {"captions.apply", cmd_apply},       {"captions.update", cmd_update}, {"captions.split", cmd_split},
      {"captions.merge", cmd_merge},       {"captions.add", cmd_add},       {"captions.clear", cmd_clear},
      {"captions.replace", cmd_replace},   {"captions.apply_names", cmd_apply_names},
      {"captions.set_look", cmd_set_look}, {"captions.import_srt", cmd_import_srt}};
  return h;
}

}  // namespace

std::vector<Word> estimate_words(const std::string& content, int64_t duration_fl) {
  const std::vector<std::string> texts = split_words(content);
  std::vector<Word> out;
  int64_t total = 0;
  for (const auto& t : texts) total += static_cast<int64_t>(text::utf8_decode(t).size());
  int64_t at = 0;
  for (const auto& t : texts) {
    const int64_t a = duration_fl * at / total;
    at += static_cast<int64_t>(text::utf8_decode(t).size());
    out.push_back({t, a, std::max(a + 1, duration_fl * at / total)});
  }
  return out;
}

std::vector<std::vector<Word>> split_phrases(const std::vector<Word>& words, int max_words,
                                             const std::function<bool(const std::vector<Word>&)>& fits) {
  const size_t max = static_cast<size_t>(std::clamp(max_words, 1, kMaxPhraseWords));
  std::vector<std::vector<Word>> out;
  const std::function<void(std::vector<Word>)> emit = [&](std::vector<Word> p) {
    if (p.size() > 1 && fits && !fits(p)) {
      // The most even split by letters keeps both halves as narrow as possible.
      size_t best = 1, best_width = static_cast<size_t>(-1);
      for (size_t k = 1; k < p.size(); ++k) {
        const std::vector<Word> l(p.begin(), p.begin() + static_cast<std::ptrdiff_t>(k));
        const std::vector<Word> r(p.begin() + static_cast<std::ptrdiff_t>(k), p.end());
        const size_t w = std::max(text::utf8_decode(join(l)).size(), text::utf8_decode(join(r)).size());
        if (w < best_width) {
          best_width = w;
          best = k;
        }
      }
      emit({p.begin(), p.begin() + static_cast<std::ptrdiff_t>(best)});
      emit({p.begin() + static_cast<std::ptrdiff_t>(best), p.end()});
      return;
    }
    out.push_back(std::move(p));
  };
  for (size_t i = 0; i < words.size();) {
    size_t j = i + 1;
    while (j < words.size() && words[j].start_fl - words[j - 1].end_fl < kBreakGap && !asr::ends_phrase(words[j - 1].text))
      ++j;
    const size_t n = j - i;
    const size_t parts = (n + max - 1) / max;
    for (size_t k = 0; k < parts; ++k) {
      const size_t size = n / parts + (k < n % parts ? 1 : 0);
      emit({words.begin() + static_cast<std::ptrdiff_t>(i), words.begin() + static_cast<std::ptrdiff_t>(i + size)});
      i += size;
    }
  }
  for (size_t i = 0; i + 1 < out.size(); ++i) {
    const int64_t next = out[i + 1].front().start_fl;
    if (next - out[i].back().end_fl < kCloseGap) out[i].back().end_fl = std::max(next, out[i].back().start_fl + 1);
  }
  return out;
}

size_t place_captions(Editor& ed, std::vector<CaptionRow> rows, const Json& look, size_t* dropped, Json& result) {
  const int64_t end = ed.doc().duration_fl();
  std::vector<Clip> add;
  std::stable_sort(rows.begin(), rows.end(), [](const auto& a, const auto& b) {
    return a.words.front().start_fl < b.words.front().start_fl;
  });
  for (size_t i = 0; i < rows.size(); ++i) {
    std::vector<Word>& words = rows[i].words;
    int64_t a = ed.snap(words.front().start_fl);
    int64_t b = std::max(ed.snap(words.back().end_fl), a + ed.frame());
    if (!add.empty()) a = std::max(a, add.back().end_fl());
    if (end > 0) b = std::min(b, end);
    if (i + 1 < rows.size()) b = std::min(b, std::max(ed.snap(rows[i + 1].words.front().start_fl), a + ed.frame()));
    if (b <= a || overlaps_any(ed.doc(), a, b)) {  // two voices at once, or an edited caption that stays
      ++*dropped;
      continue;
    }
    add.push_back(make_caption(ed, a, b, std::move(words), look, Json{{"source", "auto"}, {"trackId", rows[i].track}}));
  }
  const size_t count = add.size();
  Json placed = Json::object();  // the ids may be thousands
  add_captions(ed, std::move(add), placed);
  if (placed.contains("trackId")) result["trackId"] = placed["trackId"];
  return count;
}

bool is_caption_command(const std::string& cmd) { return handlers().count(cmd) > 0; }

void apply_caption_command(Editor& ed, const std::string& cmd, const Json& command, Json& result) {
  handlers().at(cmd)(ed, command, result);
}

void captions_follow(const Document& before, Document& next, const std::string& cmd) {
  const int ti = subtitle_track(before);
  const int ni = subtitle_track(next);
  if (ti < 0 || ni < 0) return;
  std::map<Id, std::pair<const Track*, const Track*>> tracks;  // voice tracks that changed
  for (const auto& t : before.tracks) {
    if (t->type == TrackType::Subtitle || t->type == TrackType::Text) continue;
    const int k = next.find_track_index(t->id);
    const Track* now = k < 0 ? nullptr : next.tracks[static_cast<size_t>(k)].get();
    if (now != t.get()) tracks[t->id] = {t.get(), now};
  }
  if (tracks.empty()) return;
  std::map<Id, const Clip*> now_by_id;
  for (const auto& t : next.tracks)
    if (t->type != TrackType::Subtitle)
      for (const auto& c : t->items) now_by_id[c->id] = c.get();
  // Captions this very command edited or moved stay as it left them.
  std::set<const Clip*> untouched;
  for (const auto& c : before.tracks[static_cast<size_t>(ti)]->items) untouched.insert(c.get());

  const Track& caps = *next.tracks[static_cast<size_t>(ni)];
  const int64_t frame = next.frame_fl();
  std::vector<ClipPtr> out;
  bool changed = false;
  int parts = 0;
  for (const auto& item : caps.items) {
    const Json info = info_of(*item);
    const auto tr = tracks.find(info.value("trackId", std::string()));
    if (info.value("source", std::string()) != "auto" || tr == tracks.end() || !untouched.count(item.get())) {
      out.push_back(item);
      continue;
    }
    // The clip under the middle of the caption (items are sorted).
    const auto& items = tr->second.first->items;
    const int64_t mid = item->start_fl + item->duration_fl() / 2;
    const auto it =
        std::upper_bound(items.begin(), items.end(), mid, [](int64_t t, const ClipPtr& x) { return t < x->start_fl; });
    const Clip* was = it == items.begin() ? nullptr : (it - 1)->get();
    if (was == nullptr || mid >= was->end_fl()) {
      out.push_back(item);
      continue;
    }
    const auto now_it = now_by_id.find(was->id);
    if (now_it == now_by_id.end()) {
      changed = true;  // clip deleted
      continue;
    }
    const Clip& now = *now_it->second;
    if (cmd == "clip.split") {
      // Nothing moves; a caption across the cut is shared out.
      const int64_t at = now.end_fl();
      if (at < was->end_fl() && at > item->start_fl && at < item->end_fl()) {
        const size_t k = words_before(*item, at - item->start_fl);
        if (k > 0 && k < words_of(*item).size()) {
          auto [l, r] = split_at(*item, at, k);
          do {
            r.id = item->id + "_" + std::to_string(++parts);
          } while (next.clip(r.id) != nullptr);
          out.push_back(std::make_shared<const Clip>(std::move(l)));
          out.push_back(std::make_shared<const Clip>(std::move(r)));
          changed = true;
          continue;
        }
      }
      out.push_back(item);
      continue;
    }
    const auto map = [&](int64_t t) {
      if (!was->has_source_time()) return t - was->start_fl + now.start_fl;
      const int64_t d = was->src_in_fl + to_source(*was, t - was->start_fl) - now.src_in_fl;
      return now.start_fl + (d >= 0 ? to_timeline(now, d) : -to_timeline(now, -d));
    };
    const int64_t a = std::max(map(item->start_fl), now.start_fl);
    const int64_t b = std::min(map(item->end_fl()), now.end_fl());
    if (map(mid) < now.start_fl || map(mid) >= now.end_fl() || b <= a) {
      changed = true;  // cut away with that part of the clip
      continue;
    }
    if (a == item->start_fl && b == item->end_fl()) {
      out.push_back(item);
      continue;
    }
    changed = true;
    Clip c = *item;
    c.start_fl = core::snap_to_frame(a, next.settings.fps);
    if (b - a != item->duration_fl()) {
      std::vector<Word> kept;
      for (Word w : words_of(*item)) {
        const int64_t s = map(item->start_fl + w.start_fl), e = map(item->start_fl + w.end_fl);
        if ((s + e) / 2 < a || (s + e) / 2 >= b) continue;
        w.start_fl = std::max(s, a) - a;
        w.end_fl = std::min(e, b) - a;
        kept.push_back(std::move(w));
      }
      if (kept.empty()) continue;
      set_duration(c, std::max(frame, core::snap_to_frame(b, next.settings.fps) - c.start_fl));
      set_words(c, kept);
    }
    out.push_back(std::make_shared<const Clip>(std::move(c)));
  }
  if (!changed) return;
  std::stable_sort(out.begin(), out.end(), [](const ClipPtr& x, const ClipPtr& y) { return x->start_fl < y->start_fl; });
  auto copy = std::make_shared<Track>(caps);
  copy->items.clear();
  int64_t free_from = 0;
  for (ClipPtr& item : out) {  // moved captions may land on fixed ones: later ones give way
    if (item->start_fl < free_from) {
      const int64_t cut = free_from - item->start_fl;
      if (item->duration_fl() - cut < frame) continue;
      Clip c = *item;
      std::vector<Word> words = words_of(c);
      for (auto& w : words) {
        w.start_fl = std::max<int64_t>(0, w.start_fl - cut);
        w.end_fl = std::max<int64_t>(1, w.end_fl - cut);
      }
      c.start_fl = free_from;
      set_duration(c, item->duration_fl() - cut);
      set_words(c, words);
      item = std::make_shared<const Clip>(std::move(c));
    }
    free_from = item->end_fl();
    copy->items.push_back(std::move(item));
  }
  next.tracks[static_cast<size_t>(ni)] = std::move(copy);
}

void refit_words(const Document& before, Document& next, const std::string& cmd, const Json& command,
                 const Json& result) {
  const auto replace = [&](const Clip& c) {
    int ti = 0, ii = 0;
    if (!next.find_clip(c.id, &ti, &ii)) return;
    auto t = std::make_shared<Track>(*next.tracks[static_cast<size_t>(ti)]);
    t->items[static_cast<size_t>(ii)] = std::make_shared<const Clip>(c);
    next.tracks[static_cast<size_t>(ti)] = std::move(t);
  };
  const auto has_words = [](const Clip* c) {
    return c != nullptr && c->type == ClipType::Text && c->text.is_object() && c->text.contains("words") &&
           !c->text["words"].empty();
  };
  if (cmd == "clip.trim") {
    const Id id = command.value("clipId", std::string());
    const Clip* was = before.clip(id);
    const Clip* now = next.clip(id);
    if (!has_words(was) || now == nullptr || was->duration_fl() == now->duration_fl()) return;
    Clip c = *now;
    std::vector<Word> words = words_of(*was);
    const double k = static_cast<double>(now->duration_fl()) / static_cast<double>(was->duration_fl());
    for (auto& w : words) {
      w.start_fl = static_cast<int64_t>(static_cast<double>(w.start_fl) * k);
      w.end_fl = static_cast<int64_t>(static_cast<double>(w.end_fl) * k);
    }
    set_words(c, words);
    if (c.extra.is_object() && c.extra.contains("caption")) set_info(c, "edited", true);
    replace(c);
  } else if (cmd == "clip.split" && result.contains("rightId")) {
    const Clip* was = before.clip(result.value("leftId", std::string()));
    const Clip* right = next.clip(result.value("rightId", std::string()));
    if (!has_words(was) || right == nullptr) return;
    const std::vector<Word> words = words_of(*was);
    const size_t k = words_before(*was, right->start_fl - was->start_fl);
    // A cut inside the only word: both sides keep it.
    auto [l, r] = split_at(*was, right->start_fl, k);
    if (k == 0) set_words(l, {{words.front().text, 0, l.duration_fl()}});
    if (k == words.size()) set_words(r, {{words.back().text, 0, r.duration_fl()}});
    r.id = right->id;
    replace(l);
    replace(r);
  }
}

std::string caption_text(const Json& text) { return join(asr::words_from_json(text.at("words"))); }

Json captions_view(const Document& doc) {
  Json out = Json::array();
  const int ti = subtitle_track(doc);
  if (ti < 0) return out;
  for (const auto& c : doc.tracks[static_cast<size_t>(ti)]->items) {
    const Json info = info_of(*c);
    const std::vector<Word> words = words_of(*c);
    out.push_back(Json{{"id", c->id},
                       {"startFl", c->start_fl},
                       {"endFl", c->end_fl()},
                       {"text", join(words)},
                       {"words", asr::words_to_json(words)},
                       {"source", info.value("source", std::string("manual"))},
                       {"edited", info.value("edited", false)},
                       {"estimated", info.value("estimated", false)}});
    const Json shown = censored_text(doc, *c);
    if (!shown.is_null()) out.back()["shownText"] = caption_text(shown);
  }
  return out;
}

std::string captions_srt(const Document& doc) {
  std::string out;
  int n = 0;
  const int ti = subtitle_track(doc);
  if (ti < 0) return out;
  for (const auto& c : doc.tracks[static_cast<size_t>(ti)]->items) {
    const Json shown = censored_text(doc, *c);
    out += std::to_string(++n) + "\r\n" + srt_stamp(c->start_fl) + " --> " + srt_stamp(c->end_fl()) + "\r\n" +
           (shown.is_null() ? join(words_of(*c)) : caption_text(shown)) + "\r\n\r\n";
  }
  return out;
}

}  // namespace ac::model
