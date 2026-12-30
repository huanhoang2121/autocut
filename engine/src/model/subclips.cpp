#include "model/subclips.h"

#include <algorithm>
#include <cstdio>
#include <functional>

#include "model/background.h"
#include "model/editor.h"
#include "model/json_io.h"
#include "model/music.h"
#include "model/mutes.h"
#include "model/region_layout.h"
#include "model/volume_curve.h"
#include "text/text_layer.h"

namespace ac::model {
namespace {

struct Span {
  int64_t a = 0;
  int64_t b = 0;
};

bool same_speed(const Speed& a, const Speed& b) { return a.num * b.den == b.num * a.den; }

// Where timeline span [lo, hi) of clip `was` is now, given its new version.
bool map_span(const Clip& was, const Clip& now, int64_t lo, int64_t hi, Span* out) {
  if (was.has_source_time()) {
    const int64_t s0 = std::max(was.src_in_fl + to_source(was, lo - was.start_fl), now.src_in_fl);
    const int64_t s1 = std::min(hi >= was.end_fl() ? was.src_out_fl : was.src_in_fl + to_source(was, hi - was.start_fl),
                                now.src_out_fl);
    if (s1 <= s0) return false;
    out->a = now.start_fl + to_timeline(now, s0 - now.src_in_fl);
    // A speed change moves the end of the source by less than a frame.
    const bool to_end = s1 >= now.src_out_fl || (hi >= was.end_fl() && !same_speed(was.speed, now.speed));
    out->b = to_end ? now.end_fl() : now.start_fl + to_timeline(now, s1 - now.src_in_fl);
  } else {
    // Stills have no source time: offsets from the start of the clip.
    out->a = now.start_fl + (lo - was.start_fl);
    out->b = hi >= was.end_fl() ? now.end_fl() : std::min(now.end_fl(), now.start_fl + (hi - was.start_fl));
  }
  return out->b > out->a;
}

uint64_t fnv1a(const std::string& s) {
  uint64_t h = 1469598103934665603ull;
  for (const unsigned char c : s) {
    h ^= c;
    h *= 1099511628211ull;
  }
  return h;
}

[[noreturn]] void bad(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_command", detail);
}

}  // namespace

Json to_json(const Subclip& s) {
  Json j = s.extra.is_object() ? s.extra : Json::object();
  j["id"] = s.id;
  j["startFl"] = s.start_fl;
  j["endFl"] = s.end_fl;
  j["title"] = s.title ? Json(*s.title) : Json(nullptr);
  if (s.part) j["part"] = true;
  return j;
}

Subclip subclip_from_json(const Json& j) {
  if (!j.is_object() || !j.contains("id") || !j["id"].is_string()) throw SchemaError("subclip needs an id");
  Subclip s;
  s.id = j["id"].get<std::string>();
  try {
    s.start_fl = j.at("startFl").get<int64_t>();
    s.end_fl = j.at("endFl").get<int64_t>();
    if (j.contains("title") && !j["title"].is_null()) s.title = j["title"].get<std::string>();
    s.part = j.value("part", false);
  } catch (const nlohmann::json::exception&) {
    throw SchemaError("bad subclip " + s.id);
  }
  if (s.start_fl < 0 || s.end_fl <= s.start_fl) throw SchemaError("bad range in subclip " + s.id);
  // Keys computed by subclips_view() are dropped, unknown ones kept.
  static const std::set<std::string> known{"id",         "startFl",    "endFl",       "title",  "titleText",
                                           "number",     "code",       "codeLocked",  "status", "contentHash",
                                           "durationFl", "lastExport", "titleClipId", "error",  "tooShort",
                                           "modified",   "part"};
  for (auto it = j.begin(); it != j.end(); ++it)
    if (!known.count(it.key())) s.extra[it.key()] = it.value();
  return s;
}

bool same_subclip(const Subclip& a, const Subclip& b) {
  return a.id == b.id && a.start_fl == b.start_fl && a.end_fl == b.end_fl && a.title == b.title && a.part == b.part && a.extra == b.extra;
}

std::vector<Id> follow_content(const Document& before, Document& next, const std::set<Id>& moved) {
  std::vector<Id> gone;
  if (next.subclips.empty()) return gone;
  const Track& old_main = before.main_track();
  const Track& new_main = next.main_track();
  const int64_t new_end = next.duration_fl();
  const auto snap = [&next](int64_t t) {
    return core::snap_to_frame(t, next.settings.fps, core::Rounding::Nearest);
  };
  if (&old_main != &new_main) {
    std::vector<Subclip> kept;
    for (Subclip s : next.subclips) {
      std::vector<Span> still;     // content that was not moved: keeps its order
      std::vector<Span> floating;  // content the command moved
      for (const auto& was : old_main.items) {
        const int64_t lo = std::max(s.start_fl, was->start_fl);
        const int64_t hi = std::min(s.end_fl, was->end_fl());
        if (hi <= lo) continue;
        for (const auto& now : new_main.items) {
          Span m;
          if (now->id != was->id || !map_span(*was, *now, lo, hi, &m)) continue;
          (moved.count(was->id) ? floating : still).push_back(m);
        }
      }
      if (still.empty() && floating.empty()) {
        gone.push_back(s.id);
        continue;
      }
      const auto by_time = [](const Span& a, const Span& b) { return a.a < b.a; };
      std::sort(floating.begin(), floating.end(), by_time);
      Span r;
      if (still.empty()) {
        // Only moved content: the longest piece in a row wins.
        Span run = floating.front();
        r = run;
        for (size_t i = 1; i < floating.size(); ++i) {
          if (floating[i].a <= run.b) {
            run.b = floating[i].b;
          } else {
            run = floating[i];
          }
          if (run.b - run.a > r.b - r.a) r = run;
        }
      } else {
        r = {still.front().a, still.back().b};
        for (const Span& f : floating)
          if (f.a == r.b) r.b = f.b;
        for (auto f = floating.rbegin(); f != floating.rend(); ++f)
          if (f->b == r.a) r.a = f->a;
      }
      s.start_fl = snap(r.a);
      s.end_fl = r.b >= new_end ? new_end : snap(r.b);
      if (s.end_fl <= s.start_fl) {
        gone.push_back(s.id);
        continue;
      }
      kept.push_back(std::move(s));
    }
    std::sort(kept.begin(), kept.end(), [](const Subclip& a, const Subclip& b) { return a.start_fl < b.start_fl; });
    // Content moved into the middle of another child clip: that one keeps its
    // longer side, ranges never overlap.
    for (size_t i = 0; i + 1 < kept.size();) {
      Subclip& a = kept[i];
      Subclip& b = kept[i + 1];
      if (b.start_fl >= a.end_fl) {
        ++i;
        continue;
      }
      const int64_t left = b.start_fl - a.start_fl;
      const int64_t right = a.end_fl - b.end_fl;
      if (left <= 0 && right <= 0) {
        gone.push_back(a.id);
        kept.erase(kept.begin() + static_cast<std::ptrdiff_t>(i));
        i = i > 0 ? i - 1 : 0;
      } else if (right > left) {
        a.start_fl = b.end_fl;
        std::sort(kept.begin(), kept.end(), [](const Subclip& x, const Subclip& y) { return x.start_fl < y.start_fl; });
      } else {
        a.end_fl = b.start_fl;
        ++i;
      }
    }
    next.subclips = std::move(kept);
  }
  return gone;
}

bool has_parts(const Document& doc) {
  return std::any_of(doc.subclips.begin(), doc.subclips.end(), [](const Subclip& s) { return s.part; });
}

void refit_parts(Document& doc) {
  if (!has_parts(doc)) return;
  auto& v = doc.subclips;
  const int64_t end = doc.duration_fl();
  std::sort(v.begin(), v.end(), [](const Subclip& a, const Subclip& b) { return a.start_fl < b.start_fl; });
  v.erase(std::remove_if(v.begin(), v.end(), [&](const Subclip& s) { return s.start_fl >= end; }), v.end());
  if (v.size() < 2) {
    v.clear();
    return;
  }
  // What was put between two parts belongs to the one before.
  v.front().start_fl = 0;
  for (size_t i = 0; i + 1 < v.size(); ++i) v[i].end_fl = v[i + 1].start_fl;
  v.back().end_fl = end;
}

const Clip* title_clip(const Document& doc, int64_t start_fl, int64_t end_fl) {
  const Clip* best = nullptr;
  for (const auto& t : doc.tracks) {
    if (t->type != TrackType::Text) continue;
    for (const auto& c : t->items) {
      if (c->start_fl >= end_fl || c->end_fl() <= start_fl || !c->text.is_object()) continue;
      if (c->text.value("preset", std::string(text::kPresetTitle)) != text::kPresetTitle) continue;
      if (best == nullptr || c->start_fl < best->start_fl) best = c.get();
    }
  }
  return best;
}

std::string content_hash(const Document& doc, int64_t start_fl, int64_t end_fl) {
  Json parts = Json::array();
  Json settings = to_json(doc.settings);
  // "color" repeats "rgba" and came later: hashes stored before stay valid.
  if (settings["background"].is_object() && settings["background"].contains("rgba")) settings["background"].erase("color");
  parts.push_back(std::move(settings));
  for (const auto& t : doc.tracks) {
    if (t->hidden && t->muted) continue;
    Json items = Json::array(), mutes = Json::array();
    for (const auto& c : t->items) {
      const int64_t lo = std::max(start_fl, c->start_fl);
      const int64_t hi = std::min(end_fl, c->end_fl());
      if (hi <= lo) continue;
      const MediaRef* m = c->media_id.empty() ? nullptr : doc.find_media(c->media_id);
      Json look{{"type", to_string(c->type)},
                {"media", m == nullptr ? std::string() : m->fingerprint.empty() ? m->id : m->fingerprint},
                {"speed", speed_to_json(c->speed)},
                {"text", c->text}};
      if (c->is_visual()) look["transform"] = transform_to_json(c->transform);
      if (c->type == ClipType::Video || c->type == ClipType::Audio) {
        const bool silent = c->audio.muted || c->audio.detached;
        look["volume"] = silent ? 0.0 : c->audio.volume;
        const Json levels = silent ? Json() : heard_points(*c, start_fl, end_fl);
        if (!levels.is_null()) look["levels"] = levels;
      }
      if (is_looped(*c)) look["loop"] = true;
      if (t->type == TrackType::Main && !clip_background(*c).is_null()) look["background"] = clip_background(*c);
      // Layout and mutes are listed only when there are some: hashes stored
      // before they counted stay valid for clips without them.
      if (has_layout(*c)) {
        Json layers = Json::array();
        for (const RegionLayer& r : regions_of(*c)) {
          Json layer = to_json(r);
          layer.erase("id");
          layer.erase("name");
          layers.push_back(std::move(layer));
        }
        look["layout"] = std::move(layers);
      }
      if (!t->muted && !c->audio.muted && !c->audio.detached) {
        for (const MuteRegion& r : mutes_of(*c)) {
          int64_t a = 0, b = 0;
          if (!mute_on_timeline(*c, r, &a, &b)) continue;
          // Fades of music regions are heard outside them.
          a = std::max(a, lo - r.fade_fl);
          b = std::min(b, hi + r.fade_fl);
          if (b <= a) continue;
          Json what = to_json(r);
          for (const char* key : {"id", "label", "source", "estimated", "musicClipId"}) what.erase(key);
          // A split leaves the same region on both sides of the cut. Regions of
          // both purposes may overlap: not always the last one.
          const auto before = std::find_if(mutes.begin(), mutes.end(), [&](const Json& m) {
            return m["to"] == Json(a - start_fl) && m["what"] == what;
          });
          if (before != mutes.end()) {
            (*before)["to"] = b - start_fl;
          } else {
            mutes.push_back(Json{{"from", a - start_fl}, {"to", b - start_fl}, {"what", std::move(what)}});
          }
        }
      }
      const bool timed = c->has_source_time();
      const bool karaoke = c->text.is_object() && c->text.contains("words") && !c->text["words"].empty();
      const int64_t src = timed     ? c->src_in_fl + to_source(*c, lo - c->start_fl)
                          : karaoke ? lo - c->start_fl
                                    : 0;
      const int64_t src_end = timed ? c->src_in_fl + to_source(*c, hi - c->start_fl) : karaoke ? hi - c->start_fl : 0;
      // A cut that changes nothing (split) is not an edit.
      Json fade_in, fade_out;  // [edge, length] of the fades heard in this range
      if (c->type == ClipType::Video || c->type == ClipType::Audio) {
        int64_t in = 0, fade = 0;
        effective_fades(*c, &in, &fade);
        if (in > 0 && c->start_fl + in > lo) fade_in = Json::array({c->start_fl - start_fl, in});
        if (fade > 0 && c->end_fl() - fade < hi) fade_out = Json::array({c->end_fl() - start_fl, fade});
      }
      const auto put_fade_out = [&](Json& item) {
        if (!fade_out.is_null()) item["fadeOut"] = fade_out;
      };
      if (!items.empty()) {
        Json& prev = items.back();
        if (fade_in.is_null() && !prev.contains("fadeOut") && prev["to"] == Json(lo - start_fl) && prev["srcTo"] == Json(src) && prev["look"] == look) {
          prev["to"] = hi - start_fl;
          prev["srcTo"] = src_end;
          put_fade_out(prev);
          continue;
        }
      }
      items.push_back(Json{{"from", lo - start_fl}, {"to", hi - start_fl}, {"src", src}, {"srcTo", src_end},
                           {"look", std::move(look)}});
      if (!fade_in.is_null()) items.back()["fadeIn"] = fade_in;
      put_fade_out(items.back());
    }
    if (items.empty()) continue;
    parts.push_back(Json{{"type", to_string(t->type)}, {"muted", t->muted}, {"hidden", t->hidden}, {"items", items}});
    if (!mutes.empty()) parts.back()["mutes"] = std::move(mutes);
  }
  parts.push_back(end_fl - start_fl);
  char buf[20];
  std::snprintf(buf, sizeof(buf), "%016llx", static_cast<unsigned long long>(fnv1a(parts.dump(
                                                 -1, ' ', false, Json::error_handler_t::replace))));
  return buf;
}

Json subclips_view(const Document& doc, const Json& exports) {
  int first = kDefaultFirstNumber;
  if (doc.highlight.is_object()) first = doc.highlight.value("startNumber", kDefaultFirstNumber);
  int locked_max = 0;
  if (exports.is_object()) {
    for (const auto& r : exports) locked_max = std::max(locked_max, r.value("number", 0));
  }
  int next_number = locked_max > 0 ? locked_max + 1 : first;
  Json out = Json::array();
  for (const Subclip& s : doc.subclips) {
    Json j = to_json(s);
    const Json* rec = nullptr;
    if (exports.is_object()) {
      const auto it = exports.find(s.id);
      if (it != exports.end()) rec = &*it;
    }
    const int locked = rec != nullptr ? rec->value("number", 0) : 0;
    // Parts are numbered by their place, exported or not.
    const int number = s.part ? first + static_cast<int>(out.size()) : locked > 0 ? locked : next_number++;
    char code[16];
    std::snprintf(code, sizeof(code), s.part ? "%02d" : "HL%02d", number);
    const std::string hash = content_hash(doc, s.start_fl, s.end_fl);
    const Clip* t = s.part ? nullptr : title_clip(doc, s.start_fl, s.end_fl);
    j["durationFl"] = s.end_fl - s.start_fl;
    j["number"] = number;
    j["code"] = code;
    j["codeLocked"] = locked > 0 && !s.part;
    j["contentHash"] = hash;
    j["tooShort"] = s.end_fl - s.start_fl < kMinSubclipFl;
    j["titleClipId"] = t != nullptr ? Json(t->id) : Json(nullptr);
    // Title shown and used in file names: typed, else the title text, else "".
    std::string title = s.title.value_or(std::string());
    if (!s.title && t != nullptr) {
      try {
        title = text::TextSpec::from_json(t->text).content;
      } catch (const std::invalid_argument&) {
        title.clear();
      }
      std::replace(title.begin(), title.end(), '\n', ' ');
    }
    j["titleText"] = title;
    const bool has_file = rec != nullptr && rec->contains("file");
    const bool failed = rec != nullptr && rec->contains("error");
    j["lastExport"] = has_file ? Json{{"file", (*rec)["file"]},
                                      {"version", rec->value("version", 1)},
                                      {"at", rec->value("at", std::string())}}
                               : Json(nullptr);
    j["error"] = failed ? (*rec)["error"] : Json(nullptr);
    // A part with another number now has a file with the old one in its name.
    const bool same = has_file && rec->value("contentHash", std::string()) == hash && (!s.part || locked == number);
    j["modified"] = has_file && !same;
    j["status"] = failed                                                ? "failed"
                  : !has_file                                           ? "never"
                  : same                                                ? "exported"
                                                                        : "modified";
    out.push_back(std::move(j));
  }
  return out;
}

bool is_export_record_command(const std::string& cmd) {
  return cmd == "subclip.set_export" || cmd == "subclip.renumber";
}

Json apply_export_record(const Document& doc, const Json& exports, const Json& command) {
  Json out = exports.is_object() ? exports : Json::object();
  if (command.at("cmd") == "subclip.renumber") {
    for (auto& r : out) r.erase("number");
    return out;
  }
  const Id id = command.value("subclipId", std::string());
  // A child clip deleted while its file was being written still gets a record:
  // undo may bring it back.
  Json rec = out.contains(id) ? out[id] : Json::object();
  if (id.empty()) bad("missing string 'subclipId'");
  const std::string status = command.value("status", std::string());
  if (status == "exported") {
    const std::string file = command.value("file", std::string());
    const int number = command.value("number", 0);
    if (file.empty() || number < 1) bad("'exported' needs 'file' and 'number'");
    rec["file"] = file;
    rec["number"] = number;
    rec["version"] = std::max(1, command.value("version", 1));
    rec["at"] = command.value("at", std::string());
    rec["contentHash"] = command.value("contentHash", std::string());
    rec.erase("error");
  } else if (status == "failed") {
    const bool known = std::any_of(doc.subclips.begin(), doc.subclips.end(), [&](const Subclip& s) { return s.id == id; });
    if (!known && rec.empty()) throw CommandError(AC_ERR_NOT_FOUND, "subclip_not_found", id);
    rec["error"] = command.value("error", std::string("unknown"));
  } else {
    bad("'status' must be exported or failed");
  }
  out[id] = std::move(rec);
  return out;
}

}  // namespace ac::model
