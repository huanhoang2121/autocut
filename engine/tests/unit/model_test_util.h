// Helpers shared by the document-model tests.
#pragma once

#include <gtest/gtest.h>

#include <string>

#include "model/json_io.h"
#include "model/session.h"

namespace ac::model::testing {

inline constexpr int64_t S = core::kFlicksPerSecond;       // 1 s
inline constexpr int64_t F30 = core::kFlicksPerSecond / 30;  // one frame at 30 fps

inline Json video_probe(const std::string& fp, int64_t duration_fl, bool audio = true) {
  Json p{{"fingerprint", fp},
         {"durationFl", duration_fl},
         {"video", {{"codec", "h264"}, {"width", 1920}, {"height", 1080}}}};
  if (audio) p["audio"] = {{"codec", "aac"}, {"channels", 2}, {"sampleRate", 48000}};
  return p;
}
inline Json audio_probe(const std::string& fp, int64_t duration_fl) {
  return Json{{"fingerprint", fp}, {"durationFl", duration_fl}, {"audio", {{"codec", "aac"}}}};
}
inline Json image_probe(const std::string& fp) {
  return Json{{"fingerprint", fp}, {"image", {{"width", 800}, {"height", 600}}}};
}

class ModelTest : public ::testing::Test {
 protected:
  ModelTest() : session_(make_empty_document("p_test", "Test"), 42) {}

  // Executes and expects success; returns the result JSON.
  Json ok(const Json& cmd) {
    const ExecResult r = session_.execute(cmd);
    EXPECT_EQ(r.code, AC_OK) << cmd.dump() << " -> " << r.error;
    return r.result;
  }
  // Executes and expects failure with `code` and message prefix `reason`.
  void fails(const Json& cmd, ac_result code, const std::string& reason) {
    const ExecResult r = session_.execute(cmd);
    EXPECT_EQ(r.code, code) << cmd.dump() << " -> " << r.error;
    EXPECT_EQ(r.error.rfind(reason + ":", 0), 0u) << "error was: " << r.error;
  }

  std::string add_video(const std::string& fp, int64_t dur, bool audio = true) {
    return ok({{"cmd", "media.add"}, {"locator", "D:/v/" + fp + ".mp4"}, {"probe", video_probe(fp, dur, audio)}})
        ["mediaId"];
  }
  std::string add_audio(const std::string& fp, int64_t dur) {
    return ok({{"cmd", "media.add"}, {"locator", "D:/a/" + fp + ".m4a"}, {"probe", audio_probe(fp, dur)}})
        ["mediaId"];
  }
  std::string add_image(const std::string& fp) {
    return ok({{"cmd", "media.add"}, {"locator", "D:/i/" + fp + ".png"}, {"probe", image_probe(fp)}})["mediaId"];
  }
  // Appends a clip of the media to the main track.
  std::string append(const std::string& media) {
    return ok({{"cmd", "clip.insert"}, {"mediaId", media}})["clipId"];
  }
  std::string insert(const std::string& media, int64_t at, const std::string& track_type) {
    return ok({{"cmd", "clip.insert"}, {"mediaId", media}, {"atFl", at}, {"trackType", track_type}})["clipId"];
  }

  DocumentPtr doc() const { return session_.snapshot(); }
  const Clip& clip(const std::string& id) const {
    snap_ = session_.snapshot();
    const Clip* c = snap_->clip(id);
    EXPECT_NE(c, nullptr) << id;
    return *c;
  }
  std::string track_of(const std::string& clip_id) const {
    snap_ = session_.snapshot();
    int t = -1;
    snap_->find_clip(clip_id, &t, nullptr);
    return t >= 0 ? snap_->tracks[static_cast<size_t>(t)]->id : std::string();
  }
  std::vector<std::string> main_order() const {
    std::vector<std::string> ids;
    const auto d = session_.snapshot();
    for (const auto& c : d->main_track().items) ids.push_back(c->id);
    return ids;
  }
  // Main track must always start at 0 and be gap-free.
  void expect_main_packed() const {
    const auto d = session_.snapshot();
    int64_t t = 0;
    for (const auto& c : d->main_track().items) {
      EXPECT_EQ(c->start_fl, t) << c->id;
      t = c->end_fl();
    }
  }

  Session session_;
  mutable DocumentPtr snap_;
};

}  // namespace ac::model::testing
