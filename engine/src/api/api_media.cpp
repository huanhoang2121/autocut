// Media API: probe (engine-api.md §7.1, BE-2), thumbnails (§7.3) and waveform
// (§8, ADR-008, BE-5).
#include <cstring>
#include <filesystem>
#include <mutex>
#include <string>
#include <unordered_set>

#include <nlohmann/json.hpp>

#include "api/api_util.h"
#include "api/engine_impl.h"
#include "autocut_engine.h"
#include "media/probe.h"
#include "media/thumbnails.h"
#include "media/waveform.h"

using ac::api::guard;
using ac::api::set_error;

extern "C" {

AC_API ac_result ac_media_probe_start(ac_engine* engine, const char* locator, ac_task_id* out_task) {
  return guard(__func__, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_engine(engine)) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_media_probe_start: invalid engine handle");
    }
    if (locator == nullptr || *locator == '\0' || out_task == nullptr) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_media_probe_start: locator and out_task are required");
    }
    if (!ac::media::ffmpeg_available()) {
      return set_error(AC_ERR_NOT_IMPLEMENTED,
                       "ac_media_probe_start: engine built without FFmpeg (BE-2 media/FFmpeg)");
    }
    std::string path(locator);
    const ac_task_id id = engine->start_task(
        "media.probe", ac::core::TaskPriority::User,
        [path = std::move(path)](ac::core::TaskContext& ctx, ac::api::ProgressReporter&) {
          ac::media::ProbeOutcome o = ac::media::probe_media(path, ctx.token());
          return ac::api::TaskOutcome{o.code, std::move(o.json), std::move(o.message)};
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "ac_media_probe_start: engine is shutting down");
    *out_task = id;
    return AC_OK;
  });
}

}  // extern "C"

// --- Thumbnails (engine-api §7.3) and waveform (§8, ADR-008), BE-5 --------------

struct ac_waveform {
  std::shared_ptr<ac::media::WaveformData> data;
  std::shared_ptr<ac::cache::CacheManager> cache;
};

namespace {

std::mutex& waveform_mutex() {
  static std::mutex m;
  return m;
}
std::unordered_set<const ac_waveform*>& live_waveforms() {
  static std::unordered_set<const ac_waveform*> s;
  return s;
}
bool is_live(const ac_waveform* w) {
  if (w == nullptr) return false;
  std::lock_guard<std::mutex> lock(waveform_mutex());
  return live_waveforms().count(w) != 0;
}

std::string waveform_event_json(const ac::media::WaveformData& d, const std::vector<int64_t>& tiles) {
  nlohmann::json j;
  j["fingerprint"] = d.fingerprint();
  j["locator"] = d.locator();
  j["level"] = 0;
  j["tiles"] = tiles;
  j["readyFraction"] = d.ready_fraction();
  return j.dump();
}

// Starts (or keeps) background generation of missing tiles.
void ensure_generation(ac_engine* engine, const std::shared_ptr<ac::media::WaveformData>& data) {
  if (data->complete() || data->handles.load() <= 0 || data->generating.exchange(true)) return;
  const auto run = [engine, data](ac::core::TaskContext& ctx) {
    std::string msg;
    const ac_result rc = ac::media::generate_waveform(
        *data, ctx.token(), [&] { return data->handles.load() > 0; },
        [&](const std::vector<int64_t>& tiles) {
          ac::api::OwnedEvent ev;
          ev.type = AC_EVENT_WAVEFORM_UPDATED;
          ev.json = waveform_event_json(*data, tiles);
          engine->events.push(std::move(ev));
        },
        &msg);
    if (rc != AC_OK && rc != AC_ERR_CANCELLED) {
      AC_LOGW(engine->logger, "waveform", "generation failed for %s: %s", data->locator().c_str(), msg.c_str());
    }
    data->generating.store(false);
    if (rc == AC_OK && data->complete()) {
      engine->cache->enforce_quota();
    } else if (rc == AC_OK && !ctx.cancelled()) {
      ensure_generation(engine, data);  // a handle re-opened while we were stopping
    }
  };
  if (engine->start_internal(ac::core::TaskPriority::Background, run, [data] { data->generating.store(false); }) == 0) {
    data->generating.store(false);
  }
}

}  // namespace

extern "C" {

AC_API ac_result ac_thumbnails_start(ac_engine* engine, const ac_thumbnail_request* request, ac_task_id* out_task) {
  return guard(__func__, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_engine(engine)) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_thumbnails_start: invalid engine handle");
    }
    if (request == nullptr || out_task == nullptr || request->struct_size < sizeof(ac_thumbnail_request)) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_thumbnails_start: request (struct_size) and out_task required");
    }
    const ac_thumbnail_request& r = *request;
    if (r.locator == nullptr || *r.locator == '\0' || r.time_count < 0 || r.time_count > 100000 ||
        (r.time_count > 0 && r.times == nullptr) || r.max_width < 1 || r.max_width > 4096 || r.max_height < 1 ||
        r.max_height > 4096 || (r.pixel_format != AC_PIXEL_RGBA8 && r.pixel_format != AC_PIXEL_BGRA8)) {
      return set_error(AC_ERR_INVALID_ARGUMENT,
                       "ac_thumbnails_start: need locator, 0..100000 times, max_width/max_height 1..4096, "
                       "pixel_format RGBA8|BGRA8");
    }
    if (!ac::media::ffmpeg_available()) {
      return set_error(AC_ERR_NOT_IMPLEMENTED, "ac_thumbnails_start: engine built without FFmpeg (BE-5)");
    }
    ac::media::ThumbnailRequest req;
    req.locator = r.locator;
    req.times.assign(r.times, r.times + r.time_count);
    req.max_width = r.max_width;
    req.max_height = r.max_height;
    req.pixel_format = r.pixel_format;
    req.accurate = r.accurate != 0;
    std::shared_ptr<ac::cache::CacheManager> cache = engine->cache;
    const ac_task_id id = engine->start_task(
        "thumbnails", ac::core::TaskPriority::Interactive,
        [engine, cache, req = std::move(req)](ac::core::TaskContext& ctx, ac::api::ProgressReporter& progress) {
          const ac::media::ThumbnailOutcome o = ac::media::generate_thumbnails(
              req, cache.get(), ctx.token(),
              [&](ac::media::Thumbnail&& t) {
                nlohmann::json j{{"width", t.width}, {"height", t.height}, {"stride", t.stride},
                                 {"time", t.time_fl},  {"fromCache", t.from_cache}};
                ac::api::OwnedEvent ev;
                ev.type = AC_EVENT_THUMBNAIL_READY;
                ev.task_id = ctx.id();
                ev.value_i64 = t.index;
                ev.json = j.dump();
                ev.buffer = std::move(t.pixels);
                engine->events.push(std::move(ev));
              },
              [&](double p) { progress.report(p, -1, {}); });
          nlohmann::json done{{"produced", o.produced}, {"cacheHits", o.cache_hits}};
          return ac::api::TaskOutcome{o.code, o.code == AC_OK ? done.dump() : std::string(), o.message};
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "ac_thumbnails_start: engine is shutting down");
    *out_task = id;
    return AC_OK;
  });
}

AC_API ac_result ac_waveform_open(ac_engine* engine, const char* locator, ac_waveform** out_waveform) {
  return guard(__func__, [&]() -> ac_result {
    if (out_waveform != nullptr) *out_waveform = nullptr;
    if (!ac::api::is_live_engine(engine)) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_waveform_open: invalid engine handle");
    }
    if (locator == nullptr || *locator == '\0' || out_waveform == nullptr) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_waveform_open: locator and out_waveform are required");
    }
    if (!ac::media::ffmpeg_available()) {
      return set_error(AC_ERR_NOT_IMPLEMENTED, "ac_waveform_open: engine built without FFmpeg (BE-5)");
    }
    const ac::media::WaveformSource src = ac::media::identify_waveform_source(locator);
    if (src.code != AC_OK) return set_error(src.code, "ac_waveform_open: %s", src.message.c_str());
    std::shared_ptr<ac::cache::CacheManager> cache = engine->cache;
    const std::string path(locator);
    std::shared_ptr<ac::media::WaveformData> data = engine->waveforms->find_or_create(src.fingerprint, [&] {
      auto d = std::make_shared<ac::media::WaveformData>(src.fingerprint, path, src.duration_fl);
      const std::filesystem::path dir = cache->media_dir(src.fingerprint);
      if (!dir.empty()) d->attach_file(dir / "waveform.acwf");
      return d;
    });
    auto handle = std::make_unique<ac_waveform>();
    handle->data = data;
    handle->cache = cache;
    cache->pin(src.fingerprint);
    data->handles.fetch_add(1);
    {
      std::lock_guard<std::mutex> lock(waveform_mutex());
      live_waveforms().insert(handle.get());
    }
    ensure_generation(engine, data);
    *out_waveform = handle.release();
    return AC_OK;
  });
}

AC_API void ac_waveform_close(ac_waveform* waveform) {
  ac::api::guard_void(__func__, [&] {
    if (waveform == nullptr) return;
    {
      std::lock_guard<std::mutex> lock(waveform_mutex());
      if (live_waveforms().erase(waveform) == 0) {
        set_error(AC_ERR_INVALID_ARGUMENT, "ac_waveform_close: invalid waveform handle");
        return;
      }
    }
    waveform->data->handles.fetch_sub(1);  // generation stops at its next tile when 0
    waveform->cache->unpin(waveform->data->fingerprint());
    delete waveform;
  });
}

AC_API ac_result ac_waveform_get_info(ac_waveform* waveform, ac_waveform_info* out_info) {
  return guard(__func__, [&]() -> ac_result {
    if (!is_live(waveform) || out_info == nullptr || out_info->struct_size < sizeof(ac_waveform_info)) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_waveform_get_info: invalid handle or out_info (struct_size)");
    }
    const ac::media::WaveformData& d = *waveform->data;
    const uint32_t size = out_info->struct_size;
    std::memset(out_info, 0, sizeof(ac_waveform_info));
    out_info->struct_size = size;
    out_info->sample_rate = ac::media::kWaveSampleRate;
    out_info->level_count = ac::media::kWaveLevels;
    out_info->base_samples_per_bucket = ac::media::kWaveBaseSamples;
    out_info->bucket_count_level0 = d.bucket_count0();
    out_info->duration = d.duration_fl();
    out_info->ready_fraction = d.ready_fraction();
    return AC_OK;
  });
}

AC_API ac_result ac_waveform_prioritize(ac_waveform* waveform, int64_t start, int64_t end) {
  return guard(__func__, [&]() -> ac_result {
    if (!is_live(waveform)) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_waveform_prioritize: invalid handle");
    waveform->data->prioritize(start, end);
    return AC_OK;
  });
}

AC_API ac_result ac_waveform_read(ac_waveform* waveform, int32_t level, int64_t first_bucket, int32_t count,
                                  uint16_t* peaks_out, uint8_t* ready_out) {
  return guard(__func__, [&]() -> ac_result {
    if (!is_live(waveform)) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_waveform_read: invalid handle");
    const ac_result rc = waveform->data->read(level, first_bucket, count, peaks_out, ready_out);
    if (rc != AC_OK) {
      return set_error(rc, "ac_waveform_read: level 0..%d, first >= 0, count >= 0, first+count <= bucket count",
                       ac::media::kWaveLevels - 1);
    }
    return AC_OK;
  });
}

}  // extern "C"
