// Windows preview texture for the Autocut engine (FE-8, engine-api.md 5.2).
//
// MethodChannel "autocut/preview":
//   createTexture {preview: int64 (ac_preview*), width, height}
//       -> {textureId: int64, mode: "dxgi" | "cpu"}
//   resize {textureId, width, height}
//   disposeTexture {textureId}   (replies once every frame is released;
//                                 Dart destroys the preview afterwards)
//
// Engine functions are resolved at runtime from the already loaded
// autocut_engine.dll (Dart opens it through dart:ffi), so the plugin does
// not link the engine's import library.
//
// DXGI path: Flutter's adapter LUID -> ac_preview_set_output(WIN_DXGI_SHARED)
// -> GpuSurfaceTexture(DxgiSharedHandle). frame_ready (engine render thread)
// -> MarkTextureFrameAvailable. The descriptor callback (raster thread)
// acquires the latest frame and releases it in release_callback (once
// Flutter has opened the shared handle).
// CPU fallback (no adapter / DXGI output refused): AC_OUTPUT_CPU_RGBA +
// ac_preview_read_pixels into a PixelBufferTexture.

#include "include/autocut_engine_native/autocut_engine_native_plugin_c_api.h"

#include <dxgi.h>
#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>
#include <flutter/texture_registrar.h>
#include <windows.h>

#include <atomic>
#include <map>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <vector>

#include "autocut_engine.h"

namespace {

// --------------------------------------------------------------- engine fns

struct EngineFns {
  decltype(&ac_preview_set_output) set_output = nullptr;
  decltype(&ac_preview_set_frame_ready_callback) set_frame_ready = nullptr;
  decltype(&ac_preview_acquire_frame) acquire_frame = nullptr;
  decltype(&ac_preview_release_frame) release_frame = nullptr;
  decltype(&ac_preview_read_pixels) read_pixels = nullptr;
  decltype(&ac_last_error_message) last_error = nullptr;

  bool Load() {
    if (set_output != nullptr) return true;
    HMODULE m = GetModuleHandleW(L"autocut_engine.dll");
    if (m == nullptr) m = LoadLibraryW(L"autocut_engine.dll");
    if (m == nullptr) return false;
    set_output = reinterpret_cast<decltype(set_output)>(
        GetProcAddress(m, "ac_preview_set_output"));
    set_frame_ready = reinterpret_cast<decltype(set_frame_ready)>(
        GetProcAddress(m, "ac_preview_set_frame_ready_callback"));
    acquire_frame = reinterpret_cast<decltype(acquire_frame)>(
        GetProcAddress(m, "ac_preview_acquire_frame"));
    release_frame = reinterpret_cast<decltype(release_frame)>(
        GetProcAddress(m, "ac_preview_release_frame"));
    read_pixels = reinterpret_cast<decltype(read_pixels)>(
        GetProcAddress(m, "ac_preview_read_pixels"));
    last_error = reinterpret_cast<decltype(last_error)>(
        GetProcAddress(m, "ac_last_error_message"));
    const bool ok = set_output && set_frame_ready && acquire_frame &&
                    release_frame && read_pixels && last_error;
    if (!ok) set_output = nullptr;
    return ok;
  }

  std::string Error() const {
    return last_error != nullptr ? std::string(last_error()) : std::string();
  }
};

EngineFns g_fns;

constexpr UINT kMsgFinishDispose = WM_APP + 0x4143;  // "AC"
constexpr UINT_PTR kTimerBase = 0x41430000;

// --------------------------------------------------------------- texture

// frame_ready target. Since BE-7 the engine may call frame_ready until
// ac_preview_destroy returns (engine-api 5.3), so this outlives the texture:
// the plugin keeps it until Dart reports the preview destroyed
// (releasePreview).
struct FrameSink {
  explicit FrameSink(flutter::TextureRegistrar* r) : registrar(r) {}
  flutter::TextureRegistrar* registrar;
  std::atomic<int64_t> texture_id{-1};
};

// Engine render thread.
void OnFrameReady(void* user_data, int64_t /*frame_time*/) {
  auto* sink = static_cast<FrameSink*>(user_data);
  const int64_t id = sink->texture_id.load();
  if (id >= 0) sink->registrar->MarkTextureFrameAvailable(id);
}

class PreviewTexture : public std::enable_shared_from_this<PreviewTexture> {
 public:
  PreviewTexture(flutter::TextureRegistrar* registrar, ac_preview* preview,
                 std::shared_ptr<FrameSink> sink)
      : registrar_(registrar), preview_(preview), sink_(std::move(sink)) {}

  ~PreviewTexture() = default;

  int64_t id() const { return id_.load(); }
  bool gpu() const { return gpu_; }
  int outstanding() const { return outstanding_.load(); }

  // Returns an error text, empty on success.
  std::string Start(int64_t adapter_luid, bool have_adapter, int width,
                    int height) {
    width_ = width;
    height_ = height;
    if (have_adapter && SetOutput(AC_OUTPUT_WIN_DXGI_SHARED, adapter_luid)) {
      gpu_ = true;
      variant_ = std::make_unique<flutter::TextureVariant>(
          flutter::GpuSurfaceTexture(
              kFlutterDesktopGpuSurfaceTypeDxgiSharedHandle,
              [weak = weak_from_this()](size_t w, size_t h)
                  -> const FlutterDesktopGpuSurfaceDescriptor* {
                auto self = weak.lock();
                return self ? self->ObtainDescriptor() : nullptr;
              }));
    } else {
      // Fallback: CPU readback (no GPU/ANGLE adapter, or DXGI refused).
      if (!SetOutput(AC_OUTPUT_CPU_RGBA, 0)) {
        return "set_output: " + g_fns.Error();
      }
      gpu_ = false;
      variant_ = std::make_unique<flutter::TextureVariant>(
          flutter::PixelBufferTexture(
              [weak = weak_from_this()](size_t w, size_t h)
                  -> const FlutterDesktopPixelBuffer* {
                auto self = weak.lock();
                return self ? self->CopyPixels() : nullptr;
              }));
    }
    luid_ = adapter_luid;
    id_ = registrar_->RegisterTexture(variant_.get());
    sink_->texture_id = id_.load();
    g_fns.set_frame_ready(preview_, &OnFrameReady, sink_.get());
    return std::string();
  }

  std::string Resize(int width, int height) {
    if (closing_) return "closing";
    width_ = width;
    height_ = height;
    if (!SetOutput(gpu_ ? AC_OUTPUT_WIN_DXGI_SHARED : AC_OUTPUT_CPU_RGBA,
                   luid_)) {
      return "set_output: " + g_fns.Error();
    }
    return std::string();
  }

  // Step 6: output NONE, no more frame_ready, unregister; `done` runs once
  // Flutter finished with the texture.
  void BeginDispose(std::function<void()> done) {
    closing_ = true;
    sink_->texture_id = -1;
    g_fns.set_frame_ready(preview_, nullptr, nullptr);
    SetOutput(AC_OUTPUT_NONE, 0);
    const int64_t id = id_.exchange(-1);
    if (id < 0) {
      done();
      return;
    }
    registrar_->UnregisterTexture(id, std::move(done));
  }

 private:
  bool SetOutput(int32_t kind, int64_t luid) {
    ac_output_target t{};
    t.struct_size = sizeof(t);
    t.kind = kind;
    t.width = kind == AC_OUTPUT_NONE ? 0 : width_;
    t.height = kind == AC_OUTPUT_NONE ? 0 : height_;
    t.native_window = nullptr;
    t.adapter_luid = luid;
    return g_fns.set_output(preview_, &t) == AC_OK;
  }


  struct ReleaseCtx {
    std::shared_ptr<PreviewTexture> owner;
    uint64_t frame_id;
  };

  static void ReleaseFrame(void* context) {
    auto* ctx = static_cast<ReleaseCtx*>(context);
    g_fns.release_frame(ctx->owner->preview_, ctx->frame_id);
    ctx->owner->outstanding_--;
    delete ctx;
  }

  // Raster thread (step 5).
  const FlutterDesktopGpuSurfaceDescriptor* ObtainDescriptor() {
    if (closing_) return nullptr;
    ac_native_frame frame{};
    frame.struct_size = sizeof(frame);
    if (g_fns.acquire_frame(preview_, &frame) != AC_OK) return nullptr;
    outstanding_++;
    auto* ctx = new ReleaseCtx{shared_from_this(), frame.frame_id};
    descriptor_.struct_size = sizeof(descriptor_);
    descriptor_.handle = frame.handle;
    descriptor_.width = static_cast<size_t>(frame.width);
    descriptor_.height = static_cast<size_t>(frame.height);
    descriptor_.visible_width = descriptor_.width;
    descriptor_.visible_height = descriptor_.height;
    descriptor_.format = kFlutterDesktopPixelFormatBGRA8888;
    descriptor_.release_callback = &PreviewTexture::ReleaseFrame;
    descriptor_.release_context = ctx;
    return &descriptor_;
  }

  // Raster thread (CPU fallback).
  const FlutterDesktopPixelBuffer* CopyPixels() {
    if (closing_) return nullptr;
    std::lock_guard<std::mutex> lock(pixels_mutex_);
    const int w = width_, h = height_;
    if (w <= 0 || h <= 0) return nullptr;
    pixels_.resize(static_cast<size_t>(w) * h * 4);
    if (g_fns.read_pixels(preview_, pixels_.data(), w * 4, w, h) != AC_OK) {
      return nullptr;
    }
    pixel_buffer_.buffer = pixels_.data();
    pixel_buffer_.width = static_cast<size_t>(w);
    pixel_buffer_.height = static_cast<size_t>(h);
    pixel_buffer_.release_callback = nullptr;
    pixel_buffer_.release_context = nullptr;
    return &pixel_buffer_;
  }

  flutter::TextureRegistrar* registrar_;
  ac_preview* preview_;
  std::unique_ptr<flutter::TextureVariant> variant_;
  std::atomic<int64_t> id_{-1};
  std::shared_ptr<FrameSink> sink_;
  std::atomic<bool> closing_{false};
  std::atomic<int> outstanding_{0};
  bool gpu_ = false;
  int64_t luid_ = 0;
  int width_ = 0;
  int height_ = 0;
  FlutterDesktopGpuSurfaceDescriptor descriptor_{};
  std::mutex pixels_mutex_;
  std::vector<uint8_t> pixels_;
  FlutterDesktopPixelBuffer pixel_buffer_{};
};

// --------------------------------------------------------------- plugin

using flutter::EncodableMap;
using flutter::EncodableValue;
using Result = std::unique_ptr<flutter::MethodResult<EncodableValue>>;

int64_t ArgInt(const EncodableMap& m, const char* key) {
  auto it = m.find(EncodableValue(key));
  if (it == m.end()) return 0;
  if (auto v = std::get_if<int32_t>(&it->second)) return *v;
  if (auto v = std::get_if<int64_t>(&it->second)) return *v;
  return 0;
}

class AutocutEngineNativePlugin : public flutter::Plugin {
 public:
  explicit AutocutEngineNativePlugin(flutter::PluginRegistrarWindows* registrar)
      : registrar_(registrar) {
    channel_ = std::make_unique<flutter::MethodChannel<EncodableValue>>(
        registrar->messenger(), "autocut/preview",
        &flutter::StandardMethodCodec::GetInstance());
    channel_->SetMethodCallHandler([this](const auto& call, auto result) {
      Handle(call, std::move(result));
    });
    window_proc_id_ = registrar->RegisterTopLevelWindowProcDelegate(
        [this](HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
          return OnWindowMessage(hwnd, message, wparam, lparam);
        });
  }

  ~AutocutEngineNativePlugin() override {
    registrar_->UnregisterTopLevelWindowProcDelegate(window_proc_id_);
    for (auto& [id, tex] : textures_) {
      tex->BeginDispose([] {});
    }
  }

 private:
  struct PendingDispose {
    std::shared_ptr<PreviewTexture> texture;
    Result result;
    bool unregistered = false;
    int retries = 0;
  };

  std::shared_ptr<FrameSink> SinkFor(ac_preview* preview) {
    auto& sink = sinks_[reinterpret_cast<intptr_t>(preview)];
    if (!sink) sink = std::make_shared<FrameSink>(registrar_->texture_registrar());
    return sink;
  }

  HWND TopWindow() const {
    auto* view = registrar_->GetView();
    HWND child = view != nullptr ? view->GetNativeWindow() : nullptr;
    return child != nullptr ? GetAncestor(child, GA_ROOT) : nullptr;
  }

  bool AdapterLuid(int64_t* luid) const {
    auto* view = registrar_->GetView();
    IDXGIAdapter* adapter = view != nullptr ? view->GetGraphicsAdapter() : nullptr;
    if (adapter == nullptr) return false;
    DXGI_ADAPTER_DESC desc{};
    if (FAILED(adapter->GetDesc(&desc))) return false;
    *luid = (static_cast<int64_t>(desc.AdapterLuid.HighPart) << 32) |
            static_cast<int64_t>(desc.AdapterLuid.LowPart);
    return true;
  }

  void Handle(const flutter::MethodCall<EncodableValue>& call, Result result) {
    const auto* args = std::get_if<EncodableMap>(call.arguments());
    if (args == nullptr) {
      result->Error("bad_args", "expected a map");
      return;
    }
    const std::string& method = call.method_name();
    if (!g_fns.Load()) {
      result->Error("engine_not_loaded", "autocut_engine.dll not loaded");
      return;
    }
    if (method == "createTexture") {
      auto* preview =
          reinterpret_cast<ac_preview*>(static_cast<intptr_t>(ArgInt(*args, "preview")));
      const int w = static_cast<int>(ArgInt(*args, "width"));
      const int h = static_cast<int>(ArgInt(*args, "height"));
      if (preview == nullptr || w <= 0 || h <= 0) {
        result->Error("bad_args", "preview, width, height required");
        return;
      }
      int64_t luid = 0;
      const bool have = AdapterLuid(&luid);
      auto tex =
          std::make_shared<PreviewTexture>(registrar_->texture_registrar(), preview, SinkFor(preview));
      const std::string err = tex->Start(luid, have, w, h);
      if (!err.empty()) {
        result->Error("set_output_failed", err);
        return;
      }
      textures_[tex->id()] = tex;
      result->Success(EncodableValue(EncodableMap{
          {EncodableValue("textureId"), EncodableValue(tex->id())},
          {EncodableValue("mode"), EncodableValue(tex->gpu() ? "dxgi" : "cpu")},
      }));
    } else if (method == "resize") {
      auto it = textures_.find(ArgInt(*args, "textureId"));
      if (it == textures_.end()) {
        result->Error("unknown_texture", "");
        return;
      }
      const std::string err =
          it->second->Resize(static_cast<int>(ArgInt(*args, "width")),
                             static_cast<int>(ArgInt(*args, "height")));
      if (err.empty()) {
        result->Success();
      } else {
        result->Error("set_output_failed", err);
      }
    } else if (method == "releasePreview") {
      // ac_preview_destroy has returned: no more frame_ready calls.
      sinks_.erase(static_cast<intptr_t>(ArgInt(*args, "preview")));
      result->Success();
    } else if (method == "disposeTexture") {
      const int64_t id = ArgInt(*args, "textureId");
      auto it = textures_.find(id);
      if (it == textures_.end()) {
        result->Success();
        return;
      }
      auto tex = it->second;
      textures_.erase(it);
      const int64_t key = next_dispose_++;
      pending_[key] = PendingDispose{tex, std::move(result)};
      HWND top = TopWindow();
      tex->BeginDispose([top, key] {
        // Any thread: hop to the platform thread to reply.
        PostMessage(top, kMsgFinishDispose, static_cast<WPARAM>(key), 1);
      });
    } else {
      result->NotImplemented();
    }
  }

  std::optional<LRESULT> OnWindowMessage(HWND, UINT message, WPARAM wparam,
                                         LPARAM lparam) {
    if (message == WM_TIMER && wparam >= kTimerBase) {
      KillTimer(TopWindow(), wparam);
      PostMessage(TopWindow(), kMsgFinishDispose, wparam - kTimerBase, 0);
      return 0;
    }
    if (message != kMsgFinishDispose) return std::nullopt;
    auto it = pending_.find(static_cast<int64_t>(wparam));
    if (it == pending_.end()) return 0;
    if (lparam == 1) it->second.unregistered = true;
    // Wait until Flutter released every acquired frame before the preview
    // may be destroyed (engine-api 5.1).
    // Bounded (~2 s): Flutter calls release_callback right after opening
    // the shared handle, so this normally passes at once.
    if (it->second.texture->outstanding() > 0 && it->second.retries++ < 200) {
      SetTimer(TopWindow(), kTimerBase + static_cast<UINT_PTR>(wparam), 10,
               nullptr);
      return 0;
    }
    it->second.result->Success();
    pending_.erase(it);
    return 0;
  }

  flutter::PluginRegistrarWindows* registrar_;
  std::unique_ptr<flutter::MethodChannel<EncodableValue>> channel_;
  int window_proc_id_ = -1;
  std::map<int64_t, std::shared_ptr<PreviewTexture>> textures_;
  std::map<int64_t, PendingDispose> pending_;
  std::map<intptr_t, std::shared_ptr<FrameSink>> sinks_;
  int64_t next_dispose_ = 1;
};

}  // namespace

void AutocutEngineNativePluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  auto* windows_registrar =
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar);
  windows_registrar->AddPlugin(
      std::make_unique<AutocutEngineNativePlugin>(windows_registrar));
}
