#include "audio/audio_input.h"

#include <atomic>
#include <chrono>
#include <cstdlib>
#include <cstring>
#include <mutex>

#include "audio/mixer.h"
#include "audio/wasapi_input.h"
#include "miniaudio.h"

#if defined(_WIN32)
// clang-format off
#include <windows.h>
#include <mmdeviceapi.h>
// clang-format on
#endif

namespace ac::audio {
namespace {

bool null_microphone() {
#if defined(_MSC_VER)
  char value[8] = {0};
  size_t n = 0;
  return getenv_s(&n, value, sizeof(value), "AUTOCUT_MIC") == 0 && std::strcmp(value, "null") == 0;
#else
  const char* value = std::getenv("AUTOCUT_MIC");
  return value != nullptr && std::strcmp(value, "null") == 0;
#endif
}

struct Context {
  ma_context ctx{};
  bool ok = false;
  Context() {
    ma_backend null_backend[] = {ma_backend_null};
    const bool null = null_microphone();
    ok = ma_context_init(null ? null_backend : nullptr, null ? 1 : 0, nullptr, &ctx) == MA_SUCCESS;
  }
  ~Context() {
    if (ok) ma_context_uninit(&ctx);
  }
  Context(const Context&) = delete;
  Context& operator=(const Context&) = delete;
};

// ma_device_id is a union of plain types: hex of its bytes without the zero tail.
std::string id_text(const ma_device_id& id) {
  static constexpr char kHex[] = "0123456789abcdef";
  const auto* p = reinterpret_cast<const unsigned char*>(&id);
  size_t n = sizeof(id);
  while (n > 1 && p[n - 1] == 0) --n;
  std::string s;
  for (size_t i = 0; i < n; ++i) {
    s += kHex[p[i] >> 4];
    s += kHex[p[i] & 15];
  }
  return s;
}

#if defined(_WIN32)
// Back from id_text; false = not one of ours.
bool endpoint_of(const std::string& id, std::wstring* out) {
  ma_device_id d{};
  if (id.size() % 2 != 0 || id.size() / 2 + sizeof(wchar_t) > sizeof(d.wasapi)) return false;
  auto* p = reinterpret_cast<unsigned char*>(&d);
  for (size_t i = 0; i < id.size(); ++i) {
    const char c = id[i];
    const int v = c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : -1;
    if (v < 0) return false;
    p[i / 2] = static_cast<unsigned char>(p[i / 2] << 4 | v);
  }
  *out = reinterpret_cast<const wchar_t*>(d.wasapi);
  return true;
}

bool consent_denied(HKEY root, const wchar_t* key, bool* found) {
  wchar_t value[32] = {0};
  DWORD size = sizeof(value);
  if (RegGetValueW(root, key, L"Value", RRF_RT_REG_SZ, nullptr, value, &size) != ERROR_SUCCESS) return false;
  *found = true;
  return std::wcscmp(value, L"Deny") == 0;
}

// Settings > Privacy > Microphone, as it applies to desktop apps.
std::string microphone_access() {
  constexpr const wchar_t* kKey =
      L"SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\CapabilityAccessManager\\ConsentStore\\microphone";
  const std::wstring desktop = std::wstring(kKey) + L"\\NonPackaged";
  bool found = false;
  if (consent_denied(HKEY_LOCAL_MACHINE, kKey, &found) || consent_denied(HKEY_CURRENT_USER, kKey, &found) ||
      consent_denied(HKEY_CURRENT_USER, desktop.c_str(), &found))
    return "denied";
  return found ? "granted" : "unknown";
}

// The bus the endpoint hangs on; reads its properties only.
bool is_bluetooth(IMMDeviceEnumerator* devices, const ma_device_id& id) {
  IMMDevice* device = nullptr;
  if (devices == nullptr || FAILED(devices->GetDevice(reinterpret_cast<const wchar_t*>(id.wasapi), &device))) return false;
  IPropertyStore* props = nullptr;
  bool yes = false;
  if (SUCCEEDED(device->OpenPropertyStore(STGM_READ, &props))) {
    // PKEY_Device_EnumeratorName
    const PROPERTYKEY key{{0xa45c254e, 0xdf1c, 0x4efd, {0x80, 0x20, 0x67, 0xd1, 0x46, 0xa8, 0x50, 0xe0}}, 24};
    PROPVARIANT v;
    PropVariantInit(&v);
    if (SUCCEEDED(props->GetValue(key, &v)) && v.vt == VT_LPWSTR && v.pwszVal != nullptr)
      yes = std::wcsncmp(v.pwszVal, L"BTH", 3) == 0;  // BTHENUM, BTHHFENUM, BTHLEENUM
    PropVariantClear(&v);
    props->Release();
  }
  device->Release();
  return yes;
}
#endif

class MiniaudioInput final : public AudioInput {
 public:
  MiniaudioInput(InputSink* sink) : sink_(sink) {}
  ~MiniaudioInput() override {
    closing_.store(true);
    if (device_ok_) ma_device_uninit(&device_);
  }

  ma_result open(const std::string& id) {
    if (!context_.ok) return MA_NO_BACKEND;
    ma_device_info* inputs = nullptr;
    ma_uint32 count = 0;
    const ma_result listed = ma_context_get_devices(&context_.ctx, nullptr, nullptr, &inputs, &count);
    if (listed != MA_SUCCESS) return listed;
    if (count == 0) return MA_NO_DEVICE;
    const ma_device_id* wanted = nullptr;
    for (ma_uint32 i = 0; i < count && !id.empty(); ++i)
      if (id_text(inputs[i].id) == id) wanted = &inputs[i].id;
    if (!id.empty() && wanted == nullptr) return MA_NO_DEVICE;

    ma_device_config cfg = ma_device_config_init(ma_device_type_capture);
    cfg.capture.pDeviceID = wanted;
    cfg.capture.format = ma_format_f32;
    cfg.capture.channels = 1;
    cfg.sampleRate = kRate;
    cfg.performanceProfile = ma_performance_profile_low_latency;
    cfg.noFixedSizedCallback = MA_TRUE;        // samples come as soon as the device has them
    cfg.wasapi.noAutoStreamRouting = MA_TRUE;  // never move to another microphone (F-020)
    cfg.pUserData = this;
    cfg.dataCallback = [](ma_device* d, void*, const void* in, ma_uint32 frames) {
      auto* self = static_cast<MiniaudioInput*>(d->pUserData);
      if (in != nullptr) self->sink_->on_input(static_cast<const float*>(in), frames, steady_now_ns());
    };
    cfg.notificationCallback = [](const ma_device_notification* n) {
      auto* self = static_cast<MiniaudioInput*>(n->pDevice->pUserData);
      const bool gone = n->type == ma_device_notification_type_stopped ||
                        n->type == ma_device_notification_type_interruption_began;
      if (gone && !self->closing_.load()) self->sink_->on_input_lost();
    };
    ma_result r = ma_device_init(&context_.ctx, &cfg, &device_);
    if (r != MA_SUCCESS) return r;
    device_ok_ = true;
    r = ma_device_start(&device_);
    return r;
  }

 private:
  InputSink* sink_;
  Context context_;
  ma_device device_{};
  bool device_ok_ = false;
  std::atomic<bool> closing_{false};
};

std::unique_ptr<AudioInput> open_device(const std::string& id, InputSink* sink, std::string* reason, std::string* detail) {
#if defined(_WIN32)
  if (!null_microphone() && microphone_access() == "denied") {
    *reason = "mic_denied";
    *detail = "microphone access is off in the system settings";
    return nullptr;
  }
  if (!null_microphone()) {
    std::wstring device;
    if (!endpoint_of(id, &device)) {
      *reason = "no_mic";
      *detail = "unknown microphone id";
      return nullptr;
    }
    return open_wasapi_input(device, sink, reason, detail);
  }
#endif
  auto input = std::make_unique<MiniaudioInput>(sink);
  const ma_result r = input->open(id);
  if (r == MA_SUCCESS) return input;
  *reason = r == MA_ACCESS_DENIED ? "mic_denied" : r == MA_BUSY ? "mic_busy" : "no_mic";
  *detail = ma_result_description(r);
  return nullptr;
}

std::mutex& factory_mutex() {
  static std::mutex m;
  return m;
}
InputFactory& factory() {
  static InputFactory f;
  return f;
}

}  // namespace

int64_t steady_now_ns() {
  return std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();
}

InputList list_inputs() {
  InputList out;
  const bool null = null_microphone();
#if defined(_WIN32)
  if (!null) out.access = microphone_access();
#endif
  if (null) out.access = "granted";
  Context context;
  ma_device_info* inputs = nullptr;
  ma_uint32 count = 0;
  if (!context.ok || ma_context_get_devices(&context.ctx, nullptr, nullptr, &inputs, &count) != MA_SUCCESS) return out;
#if defined(_WIN32)
  const HRESULT com = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  IMMDeviceEnumerator* devices = nullptr;
  if (!null && context.ctx.backend == ma_backend_wasapi)
    CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, IID_PPV_ARGS(&devices));
#endif
  for (ma_uint32 i = 0; i < count; ++i) {
    InputInfo info;
    info.id = id_text(inputs[i].id);
    info.name = inputs[i].name;
    info.is_default = inputs[i].isDefault != MA_FALSE;
#if defined(_WIN32)
    info.bluetooth = is_bluetooth(devices, inputs[i].id);
#endif
    out.inputs.push_back(std::move(info));
  }
#if defined(_WIN32)
  if (devices != nullptr) devices->Release();
  if (SUCCEEDED(com)) CoUninitialize();
#endif
  return out;
}

void set_input_factory(InputFactory f) {
  std::lock_guard<std::mutex> lock(factory_mutex());
  factory() = std::move(f);
}

std::unique_ptr<AudioInput> open_input(const std::string& device_id, InputSink* sink, std::string* reason,
                                       std::string* detail) {
  InputFactory f;
  {
    std::lock_guard<std::mutex> lock(factory_mutex());
    f = factory();
  }
  return f ? f(device_id, sink, reason, detail) : open_device(device_id, sink, reason, detail);
}

}  // namespace ac::audio
