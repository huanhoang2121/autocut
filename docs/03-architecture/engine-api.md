# Đặc tả API engine (hợp đồng Dev BE ↔ Dev FE)

> Phiên bản: **0.16 — BẢN NHÁP** · Ngày: 2026-12-30 · Người viết: Dev BE
> Header: `engine/include/autocut_engine.h` (ABI 0.16 — ghép luồng tải về, `ac_media_remux_start`). **Đã biên dịch** (MSVC 19.51, cả C và C++) và có khung cài đặt BE-1 (2026-12-07): phiên bản/ABI, lỗi, bộ nhớ, vòng đời engine, sự kiện wakeup+poll, huỷ/ưu tiên task, capabilities tối thiểu; BE-3: sửa tài liệu, giao dịch, undo/redo; BE-4: tạo/mở/lưu/autosave/đóng, tóm tắt, nhân bản, xoá dự án (§6.6). Các hàm khác đã có symbol, trả `AC_ERR_NOT_IMPLEMENTED`.
> Mọi thay đổi API phải cập nhật tài liệu này (mục 12 "Nhật ký thay đổi") và báo trong báo cáo cho PM/Dev FE.

## 1. Mức ổn định

| Nhãn | Ý nghĩa | Phạm vi hiện tại |
|---|---|---|
| **STABLE-M1** | Dự định đóng băng cho M1 sau spike S2; đổi phải có nhật ký + Dev FE đồng ý | Phiên bản/ABI, mã lỗi, quy tắc bộ nhớ, vòng đời engine, sự kiện wakeup+poll, task, probe, vòng đời dự án |
| **DRAFT** | Hình dạng có thể đổi trong M1 | Lệnh sửa tài liệu (JSON), thumbnail, waveform, preview (đợi S2), export, **gói dự án F-073 (§13; đã cài đặt "Đầy đủ" ở 0.12, "Chỉ đoạn được dùng" ở 0.13)**, điểm âm lượng + cảnh F-071 (§6.5, §14; đã cài đặt ở 0.14), tự dựng talkshow F-063 (§17; đã cài đặt ở 0.15), **hàng đợi job xuất + xuất nền mobile (§16, ADR-011)** |
| **SKETCH** | Phác thảo M2/M3, chắc chắn đổi | Biên từ, nghe thử vùng, âm thay thế, mô hình AI, tách nguồn, ASR, khớp từ cấm, remux/transcode |

Dev FE nên bắt đầu với **engine giả (mock)** phía Dart cài đặt cùng giao diện lớp bọc (§11) để làm UI song song.

## 2. Nguyên tắc chung

1. **C thuần**: `extern "C"`, số nguyên cố định độ rộng, struct có `struct_size` ở đầu (FE gán `sizeof`), không union/bitfield → `ffigen` sinh được.
2. **Handle mờ**: `ac_engine*`, `ac_project*`, `ac_preview*`, `ac_waveform*`. Handle hết hạn khi đóng/huỷ; dùng sau khi huỷ là lỗi lập trình (engine cố gắng trả `AC_ERR_INVALID_ARGUMENT` nhưng không đảm bảo).
3. **Không exception qua FFI**: mọi hàm bắt exception C++ → `AC_ERR_INTERNAL` + log.
4. **Không chặn UI**: hàm trả về nhanh (< 2 ms mục tiêu). Ngoại lệ ghi "BLOCKING" trong header: `ac_engine_create/destroy`, `ac_project_open/close/save_now`, `ac_preview_destroy` — đều có giới hạn thời gian.
5. **Việc dài là task** (`ac_task_id`), báo tiến độ/kết quả qua sự kiện, huỷ bằng `ac_task_cancel`.
6. **Engine không truy cập mạng** (overview A4).
7. **Dữ liệu có cấu trúc qua JSON UTF-8** (lệnh, kết quả, đọc model); dữ liệu khối lớn/nóng qua buffer nhị phân (thumbnail, waveform).

## 3. Quy tắc bộ nhớ khi truyền chuỗi/buffer qua FFI

| Chiều | Loại | Ai cấp phát | Ai giải phóng | Thời hạn |
|---|---|---|---|---|
| Dart → C | `const char*` (UTF-8) | Dart (`toNativeUtf8()` / arena) | Dart, **sau khi hàm trả về** | Chỉ trong lúc gọi; engine tự sao chép nếu cần giữ |
| Dart → C | mảng (`const int64_t* times`) | Dart | Dart sau khi gọi | Chỉ trong lúc gọi |
| C → Dart | `char** out_json` | Engine | **Dart gọi `ac_string_free`** | Tới khi giải phóng |
| C → Dart | `ac_event` (`object_id`, `json`, `buffer`) | Engine | **Dart gọi `ac_event_dispose`** cho mỗi sự kiện đã poll | Tới khi dispose |
| C → Dart | `ac_buffer` ngoài sự kiện | Engine | `ac_buffer_free` | |
| Dart cấp buffer cho C ghi vào | `ac_waveform_read`, `ac_preview_read_pixels` | Dart (`malloc`/`calloc`, hoặc `Uint16List` truyền bằng `.address` cho lệnh leaf nếu phiên bản Dart hỗ trợ) | Dart | Engine chỉ ghi trong lúc gọi |
| Chuỗi tĩnh | `ac_get_version_string`, `ac_last_error_message` | Engine | **Không giải phóng** | `ac_last_error_message`: tới lần gọi API kế tiếp trên cùng luồng |

Khuyến nghị phía Dart: dùng `using((arena) {...})` cho chuỗi vào; bọc mọi `char**` ra bằng hàm `takeString(Pointer<Pointer<Char>>)` đọc rồi `ac_string_free` ngay; không giữ `Pointer` của engine trong state Riverpod.

**Lỗi chi tiết**: `ac_last_error_message()` là thread-local → gọi **ngay sau** hàm lỗi, trong cùng đoạn mã đồng bộ (không `await` ở giữa) để chắc cùng luồng OS.

## 4. Luồng, callback, sự kiện

### 4.1 Thread-safety
- Mọi hàm an toàn khi gọi từ nhiều luồng, **nhưng** khuyến nghị FE gọi từ **một isolate** (UI isolate) để thứ tự lệnh rõ ràng.
- Lệnh sửa một `ac_project` được tuần tự hoá bên trong engine.
- Callback engine → bên ngoài:

| Callback | Gọi từ luồng | Bên nhận | Quy tắc |
|---|---|---|---|
| `ac_wakeup_fn` | Bất kỳ | Dart (`NativeCallable.listener`) | Không mang dữ liệu; nhận xong thì poll |
| `ac_log_fn` | Bất kỳ | Native (plugin) hoặc Dart listener | `message` chỉ hợp lệ trong lúc gọi → nếu chuyển cho Dart phải sao chép; khuyến nghị ghi file native |
| `ac_frame_ready_fn` | Render thread | **Plugin native** (không phải Dart) | Nhanh; chỉ báo Flutter có khung mới |
| `ac_platform_open_fn/close_fn` | Worker/decoder thread | Plugin native | Thread-safe; trả fd |
| `ac_job_observer_fn` (**0.4**) | Luồng điều phối job | **Plugin native** (Swift/Kotlin) | Nhanh; con trỏ trong `ac_job_status` chỉ hợp lệ trong lúc gọi; dùng cập nhật thông báo FGS Android / nội dung thông báo "đã tạm dừng" trên iOS (§16.5) |

### 4.2 Mẫu xử lý sự kiện phía Dart

```dart
// Pseudo-code, minh hoạ
final wake = NativeCallable<AcWakeupFn>.listener((Pointer<Void> _) => _drain());
lib.ac_engine_set_wakeup_callback(engine, wake.nativeFunction, nullptr);

void _drain() {
  final ev = calloc<ac_event>();
  try {
    while (lib.ac_engine_poll_event(engine, ev) == 1) {
      _dispatch(ev.ref);            // đọc object_id/json/buffer, sao chép sang Dart
      lib.ac_event_dispose(ev);     // BẮT BUỘC
    }
  } finally { calloc.free(ev); }
}
```

Engine gộp tiến độ (≤ ~10 sự kiện/giây/task) và chỉ gọi wakeup khi hàng đợi chuyển từ rỗng sang có.

### 4.3 Truy cập file trên mobile
- Đường dẫn trong API là **locator**: đường dẫn tuyệt đối, hoặc `content://…` (Android), hoặc `bookmark:<base64>` (iOS), hoặc `fd:<n>` (fd đã mở do plugin truyền, engine `dup` — dùng cho gói F-073 qua SAF, 0.3) — DRAFT.
- Locator không phải file → engine gọi `platform_open_fn` (plugin native mở bằng ContentResolver / security-scoped URL) lấy fd, FFmpeg đọc qua AVIO tuỳ biến. Chốt trong spike S2.

### 4.4 Capabilities (`ac_engine_get_capabilities`) — DRAFT

```json
{
  "platform": "windows",
  "gpu": { "backend": "d3d11", "adapter": "Intel(R) Iris(R) Xe Graphics" },
  "decode": { "h264": "hw", "hevc": "hw", "vp9": "hw", "av1": "hw" },
  "build": { "ffmpegFlavor": "gpl" },
  "encode": {
    "h264": {
      "encoders": {
        "system": { "available": true, "hw": true, "name": "h264_mf", "maxShortSide": 2160, "maxFpsAt": { "2160": 30, "1080": 60 } },
        "x264":   { "available": true, "hw": false, "speedHint": "slow" }
      }
    },
    "hevc": {
      "encoders": {
        "system": { "available": true, "hw": true, "name": "hevc_mf" },
        "x265":   { "available": true, "hw": false, "speedHint": "very_slow" }
      }
    }
  },
  "ai": { "asr": "available|model_missing|unsupported", "separation": "available|model_missing|unsupported" },
  "export": { "background": { "mode": "continue", "segmentSeconds": 10 } }
}
```
FE dùng để vô hiệu lựa chọn export không hỗ trợ kèm lý do (F-023 mục 1).
- **Đã cài đặt `encode` (BE-8):** engine thử mở encoder HĐH (`h264_mf`/`hevc_mf`, `hw_encoding=1`, 640×360) **một lần cho mỗi tiến trình** ở lần gọi `ac_engine_get_capabilities` đầu tiên (~100–300 ms, gọi từ luồng nền ở lần đầu). `system.available:false` kèm `reason:"init_failed"` nếu không mở được; `hw` = `available` (chưa phân biệt MFT phần cứng thật hay không). `x264`/`x265` vắng trong flavor `lgpl` → `available:false, reason:"encoder_not_in_build"`. Chưa có `maxShortSide`/`maxFpsAt`.
- `build.ffmpegFlavor`: `"lgpl"` hoặc `"gpl"` (ADR-002 §1.4); **`"none"`** khi engine build không kèm FFmpeg (khung BE-1 — khi đó `decode`/`encode` rỗng, `gpu.backend:"none"`, `ai.*:"unsupported"`). FE coi `"none"` như "không xử lý được media". Flavor `lgpl` không có `x264`/`x265` (khoá vắng mặt hoặc `available:false`, `reason:"encoder_not_in_build"`); x265 trên mobile có thể `available:false`, `reason:"desktop_only"` ở MVP.
- `ai.*`: `model_missing` nay nghĩa là gói app thiếu/hỏng mô hình (mô hình đóng gói sẵn — không còn tải về).
- `export.background` (**0.4**, ADR-011, sửa 2026-12-05): `mode` = `"continue"` (Android có FGS, macOS, Windows — rời app vẫn xuất) hoặc `"pause_resume"` (iOS mọi phiên bản — vào nền thì tạm dừng ở checkpoint, quay lại tự chạy tiếp); `segmentSeconds` = độ dài đoạn checkpoint mặc định. (Bỏ `cpuCompositor`/`cpuEncoders` của bản nháp đầu — không còn đường render CPU.)

## 5. Vòng đời & tích hợp preview với Flutter

```mermaid
sequenceDiagram
  participant D as Dart
  participant P as Plugin native
  participant E as Engine
  D->>E: ac_engine_create(config)
  D->>E: ac_project_open(dir) → project
  D->>E: ac_preview_create(project) → preview (địa chỉ con trỏ gửi xuống plugin)
  D->>P: MethodChannel createTexture(preview_ptr, w, h)
  P->>E: ac_preview_set_output(...) + ac_preview_set_frame_ready_callback
  P-->>D: textureId → Texture(textureId)
  D->>E: ac_preview_seek / play / pause; đọc ac_preview_get_position mỗi vsync
  E-->>P: frame_ready → markFrameAvailable
  P->>E: ac_preview_acquire_frame / release_frame (Apple, Windows)
  D->>P: disposeTexture
  P->>E: ac_preview_set_output(NONE)
  D->>E: ac_preview_destroy → ac_project_close → ac_engine_destroy
```

Chi tiết từng nền tảng: ADR-003 §"Hiển thị trong Flutter". Khi cửa sổ preview đổi kích thước: plugin gọi lại `ac_preview_set_output` với kích thước mới. Android: khi `SurfaceProducer` báo huỷ surface (app vào nền) → `ac_preview_set_output(NONE)`; tạo lại → set lại.

Thứ tự huỷ bắt buộc: output (plugin) → preview → project → engine.

### 5.1 Đã cài đặt — spike S2 phía Windows (BE-6, 2026-12-10)

**Phạm vi:** `ac_preview_create/destroy`, `set_output` (`AC_OUTPUT_WIN_DXGI_SHARED`, `AC_OUTPUT_CPU_RGBA`, `AC_OUTPUT_NONE`), `set_frame_ready_callback`, `acquire_frame/release_frame`, `read_pixels`, `seek` (EXACT; SCRUB — xem §5.3), `step`, `get_position`, `get_state`, `play/pause/set_rate` và audio (BE-7, §5.3), `get_stats/reset_stats`. macOS (2026-12-31) dùng Metal và thêm `AC_OUTPUT_APPLE_PIXEL_BUFFER`: `ac_native_frame.handle` là một `CVPixelBufferRef` đã được giữ hộ, host tự `CFRelease`; vẫn phải gọi `release_frame`. Vòng khung có 4 ô (Windows 3). iOS/Android và engine không kèm FFmpeg: mọi hàm preview trả `AC_ERR_NOT_IMPLEMENTED`.

**Hành vi:**
- Mỗi preview có **một luồng render riêng**; `seek`/`step` chỉ ghi vị trí rồi trả ngay, luồng render dựng khung tại vị trí **mới nhất** (yêu cầu cũ bị gộp) rồi gọi `frame_ready(user_data, frame_time)` trên luồng render.
- Khung ra = canvas dự án (`aspect`, 1080p) **vừa khít giữa** output, phần thừa màu đen (letterbox) — FE nên đặt `Texture` đúng tỉ lệ canvas. `ac_preview_config.max_width/max_height` (> 0) thu nhỏ output theo tỉ lệ; 0 = không giới hạn.
- Lớp vẽ: track chính rồi các track overlay theo thứ tự trong tài liệu (track sau nằm trên), bỏ track ẩn; track text/subtitle vẽ sau cùng từ BE-TEXT (§6.7). Media offline/không mở được → bỏ lớp đó (chưa có ảnh "media offline").
- Biến đổi (F-003/F-013): fit/fill tính trên **phần sau crop**; `x,y` = độ lệch tâm theo bề rộng/cao canvas, **y hướng xuống**; `rotationDeg` theo chiều kim đồng hồ; lật; xoay luồng (`video.rotation`) và SAR được áp. Nền canvas: màu, mờ hoặc ảnh, theo dự án hoặc riêng từng clip (§6.11).
- Decode: HW (D3D11VA) **zero-copy trên chính device của compositor** (copy GPU lát mảng NV12/P010 → texture đọc được), không có HW thì phần mềm (YUV420P tải lên 3 mặt phẳng, định dạng khác qua swscale → RGBA). YUV→RGB theo BT.601/709 và dải hẹp/đầy đủ của khung.
- Tài liệu đổi (lệnh sửa, undo/redo, trạng thái media): engine **tự dựng lại khung tại vị trí hiện tại** (BE-7) — FE **không** cần gọi lại `seek`.
- `set_output(DXGI_SHARED)`: vòng 3 texture `B8G8R8A8_UNORM`, `D3D11_RESOURCE_MISC_SHARED` (**handle chia sẻ kiểu cũ** `IDXGIResource::GetSharedHandle` — đúng loại Flutter/ANGLE mở được), tạo trên adapter `adapter_luid` (0 = mặc định; LUID không có → khung không dựng được, `acquire_frame` báo `NOT_FOUND` kèm lý do `adapter_not_found`). Không có GPU dùng được → WARP (phần mềm). Engine **chờ GPU xong** (event query) trước khi công bố khung → không cần keyed mutex.
- `acquire_frame`: khung mới nhất, mỗi lần gọi tăng tham chiếu; khung đang bị giữ **không bao giờ bị ghi đè**; nếu host giữ hết khung thì lần dựng đó bị bỏ (`frames_dropped`) và tự dựng lại khi có `release_frame`. `acquire_frame` khi output không phải DXGI → `AC_ERR_INVALID_STATE`; chưa có khung → `NOT_FOUND`. `release_frame` id lạ/đã nhả → `NOT_FOUND`. Đổi output/kích thước: khung đang giữ vẫn sống tới khi nhả.
- `read_pixels(dst, stride, w, h)`: dùng được với **mọi** output (đọc ngược khung mới nhất, RGBA8); `w,h` phải đúng kích thước khung, `stride ≥ w·4`. BLOCKING ngắn (copy GPU→CPU).
- `step(n)`: làm tròn vị trí xuống lưới khung theo fps dự án rồi ±n khung. Seek quá cuối → hiện khung cuối.
- Đóng project trước preview (sai thứ tự): preview thành vô hiệu (`seek`… → `AC_ERR_INVALID_STATE`), không treo/crash; vẫn phải `ac_preview_destroy`. Huỷ preview khi host còn giữ khung: texture bị giải phóng — plugin phải nhả hết khung trước.
- `get_stats`: `frames_presented`, `frames_dropped`, `render_ms_p95` (từ lúc bắt đầu dựng tới GPU xong), `decode_ms_p95` (giải mã + tải lên), `hw_decode_active`, `fps_actual` (khung/giây từ lần reset), `render_scale_pct` = 100, `av_offset_ms` (BE-7, §5.3).

**Số đo (i5-1135G7 / Iris Xe, Release, canvas 16:9, output 1920×1080 DXGI):**

| Nguồn 1080p30 | Khung liên tiếp | `render_ms_p95` | Seek ngẫu nhiên (TB) |
|---|---|---|---|
| H.264, HW zero-copy | 246 khung/s | 3,6 ms | 48 ms |
| H.264, SW | 271 khung/s | 4,3 ms | 248 ms |
| HEVC, HW zero-copy | 194 khung/s | 16,5 ms | 44 ms |
| HEVC, SW | 94 khung/s | 14,1 ms | 497 ms |

So với ảnh tham chiếu (giải mã SW + swscale): sai khác trung bình 2,75/255; HW và SW cho cùng ảnh (sai khác < 3/255).

### 5.3 Phát (playback) và audio — BE-7 (2026-12-10, Windows + FFmpeg)

**Đồng hồ:**
- `enable_audio = 1`: engine mở thiết bị ra mặc định của hệ điều hành qua **miniaudio** (48 kHz stereo float, chế độ độ trễ thấp). Đồng hồ = số mẫu thiết bị **đã phát** (trừ độ trễ bộ đệm thiết bị) × `rate` → video bám audio. Thiết bị hụt dữ liệu → đồng hồ đứng chờ (không trôi).
- `enable_audio = 0`, hoặc không mở được thiết bị (máy không có loa, CI) → đồng hồ tường (`steady_clock`), phát không tiếng. Không coi là lỗi.

**Trạng thái và sự kiện:**
- `play`: `PAUSED → BUFFERING → PLAYING` (có audio: BUFFERING tới khi đã trộn sẵn ~150 ms, thường < 50 ms; không audio: vào thẳng `PLAYING`). Đang ở cuối (cách cuối < 1 khung) → phát lại từ 0. Đang phát → gọi lại không làm gì.
- Tới cuối timeline: tự dừng, vị trí = thời lượng dự án, trạng thái `PAUSED`.
- `pause`, `step(n)` (luôn dừng phát trước), đổi trạng thái → `AC_EVENT_PLAYBACK_STATE` (`value_i64` = trạng thái, `value2_i64` = vị trí, `object_id` = id dự án). Không bắn sự kiện cho vị trí — FE đọc `get_position` mỗi vsync (vị trí cập nhật mỗi ~4 ms khi phát).
- `seek` khi đang phát: neo lại đồng hồ tại vị trí mới, phát tiếp (có audio thì qua BUFFERING ngắn).
- `get_state`: `PLAYING`/`PAUSED`/`BUFFERING`; project đã đóng → `STOPPED`.

**`ac_preview_play_range(start, end, return_to, mute)`** (ABI 0.10, F-016): phát `[start, end)` một lần ở 1x rồi dừng và hiện lại khung `return_to`. Trả về ngay.
- `get_position` giữ nguyên trong lúc diễn thử, xong thì bằng `return_to`. Trạng thái và sự kiện `PLAYBACK_STATE` như phát thường (`BUFFERING`/`PLAYING` → `PAUSED`).
- `pause`, `step`, `seek`, `play` kết thúc diễn thử và không nhảy về: `pause` dừng tại chỗ đang phát; `play` phát tiếp từ chỗ đó; `seek` dừng ở vị trí mới. Muốn phát từ playhead thì `seek` về playhead rồi `play`. Gọi `play_range` lần nữa thì thay lần trước.
- `set_rate` trong lúc diễn thử có hiệu lực từ lần phát sau. `mute` chỉ tắt tiếng lần diễn thử này.
- `end` vượt cuối dự án thì dừng ở cuối track dài nhất. Đoạn rỗng, số âm, `start` ngoài dự án → `AC_ERR_INVALID_ARGUMENT`; đang thu âm → `AC_ERR_INVALID_STATE`.

**`set_rate(rate)`:** nhận `[0,25; 4,0]` (FE dùng 0,5/1/1,5/2 theo Q-F007-2), ngoài khoảng → `AC_ERR_INVALID_ARGUMENT`. Áp cho cả lần phát sau; đang phát thì neo lại tại vị trí hiện tại. Audio ở rate ≠ 1 được nội suy tuyến tính → **cao độ đổi theo tốc độ** (tốc độ của **clip** thì giữ cao độ được — §6.11).

**Lập lịch khung:** khi phát, engine bật đồng hồ hệ thống 1 ms (`timeBeginPeriod(1)`, tắt khi dừng); luồng render thức mỗi ~4 ms, đọc đồng hồ, dựng khung có chỉ số `floor(vị trí / khung)` theo fps dự án khi chỉ số đổi. Dựng chậm → bỏ qua các khung đã trễ (`frames_dropped` += số khung nhảy qua), không phát chậm dần. `av_offset_ms` = trung bình (thời điểm khung − đồng hồ) lúc khung dựng xong, 240 khung gần nhất; âm = video đi sau audio (tối đa ≈ 1 khung + thời gian dựng).

**Callback `frame_ready`:** từ BE-7 có thể được gọi **bất cứ lúc nào** (tự dựng lại khi tài liệu/trạng thái media đổi, khi phát) cho tới khi `ac_preview_destroy` trả về — `user_data` phải sống tới lúc đó. `get_position` vẫn chạy đều khi luồng render đang bận (khung đầu tạo device/decoder): luồng audio cũng công bố vị trí.

**SCRUB (F-007):** khi vị trí mới cần seek giải mã (lùi, hoặc tiến > 0,5 s), engine hiện ngay **khung keyframe gần nhất** (callback lần 1), rồi giải mã tiếp tới khung chính xác (callback lần 2, cùng `frame_time`). Kéo liên tục: yêu cầu cũ bị gộp, chỉ dựng vị trí mới nhất. `EXACT`: chỉ một callback với khung chính xác.

**Audio graph M1 (F-014), dùng chung cho export BE-8 (`src/audio/mixer`):**
- Nguồn: clip video (trừ khi `audio.detached`) và clip audio có media `hasAudio`; ảnh/text không có tiếng. Giải mã FFmpeg luồng audio tốt nhất → 48 kHz stereo float (swresample), đọc tiến hoặc seek khi nhảy (> 0,5 s / lùi).
- Hệ số mỗi clip = `audio.volume` (tuyến tính 0–4 = 0–400 %, kẹp); `audio.muted` hoặc `track.muted` → 0. Các clip cộng lại theo vị trí timeline; `speed ≠ 1`: giữ cao độ hoặc đổi theo tốc độ (§6.11). Fade của clip nhân sau cùng, sau âm lượng và tiếng "piu".
- Limiter đỉnh sau bus trộn: trần 0,98 (≈ −0,2 dBFS), tấn công tức thì, nhả ~80 ms, liên kết stereo — tổng > 0 dBFS (ví dụ 400 %) không bị vỡ tiếng.
- Đổi âm lượng/tắt tiếng khi đang phát: có hiệu lực sau ≤ ~150 ms (phần đã trộn sẵn). Bao âm lượng (envelope/keyframe) chưa có (M2).

**Số đo (i5-1135G7, Release, 1080p30 GOP 4,27 s, output 1920×1080 DXGI, thiết bị WASAPI, 3 s phát):**

| Nguồn | Phát | Bỏ khung | `av_offset_ms` | Scrub: khung đầu (TB) | Scrub: khung chính xác (TB / tối đa) |
|---|---|---|---|---|---|
| H.264 HW | 30,2 khung/s | 0 | −10 | 19 ms | 270 / 920 ms |
| H.264 SW | 30,2 khung/s | 0 | −9 | 59 ms | 308 / 691 ms |
| HEVC HW | 29,9 khung/s | 0 | −10 | 8 ms | 101 / 433 ms |
| HEVC SW | 30,2 khung/s | 0 | −10 | 274 ms | 588 / 1426 ms |

Sau khi bật đồng hồ 1 ms: `av_offset_ms` ≈ −3…−4 ms khi máy rảnh. Máy bận (trình duyệt, build song song, GPU dùng chung) làm `render_ms_p95` dao động 4 → 65–77 ms và bỏ tới 30/90 khung ở cùng cấu hình — cần đo lại trên máy sạch ở BE-9.

F-007 (≤ 200 ms sau khi thả tay): khung keyframe đạt (trừ HEVC SW); khung chính xác phụ thuộc độ dài GOP (file đo là trường hợp xấu, ~128 khung/GOP; video điện thoại thường GOP 1 s). Cải thiện ở BE-9 (giải mã HW mặc định cho HEVC, cache khung quanh playhead / proxy).

### 5.2 Plugin Windows (`autocut_native`, Dev FE làm — engine không đụng `app/`)

1. `createTexture(previewPtr, w, h)` (MethodChannel): lấy adapter của Flutter: `registrar->GetView()->GetGraphicsAdapter()` → `IDXGIAdapter::GetDesc().AdapterLuid` → `adapter_luid = ((int64_t)HighPart << 32) | LowPart`.
2. Tạo `flutter::TextureVariant` loại `flutter::GpuSurfaceTexture(kFlutterDesktopGpuSurfaceTypeDxgiSharedHandle, callback)`, `RegisterTexture` → `textureId` trả về Dart.
3. `ac_preview_set_frame_ready_callback(preview, cb, ctx)`; trong `cb` gọi `texture_registrar->MarkTextureFrameAvailable(textureId)` (được gọi từ luồng render engine — hàm này an toàn đa luồng).
4. `ac_preview_set_output(preview, {kind = AC_OUTPUT_WIN_DXGI_SHARED, width, height, adapter_luid})`; đổi kích thước widget → gọi lại với kích thước mới.
5. Callback lấy descriptor của `GpuSurfaceTexture` (luồng raster): `ac_preview_acquire_frame` → điền `FlutterDesktopGpuSurfaceDescriptor{struct_size, handle = frame.handle, width, height, visible_width = width, visible_height = height, format = kFlutterDesktopPixelFormatBGRA8888, release_callback, release_context}`; `release_callback(ctx)` → `ac_preview_release_frame(frame_id)`. Chưa có khung (`NOT_FOUND`) → trả `nullptr`.
6. `disposeTexture`: `ac_preview_set_output(NONE)` → `UnregisterTexture` (chờ callback xong) → đảm bảo mọi khung đã nhả → Dart gọi `ac_preview_destroy`.
7. Dart: không cần seek lại sau lệnh sửa (từ BE-7 engine tự dựng lại khung). Không có GPU/ANGLE lỗi: dùng `AC_OUTPUT_CPU_RGBA` + `ac_preview_read_pixels` + `PixelBufferTexture` làm dự phòng.

## 6. Tài liệu dự án: đọc và lệnh sửa (DRAFT)

### 6.1 Đọc
- `ac_project_get_json(project, "project")`: toàn bộ tài liệu (cùng schema file `.acproj`, overview §5.2) — dùng khi mở.
- Sau mỗi `AC_EVENT_PROJECT_CHANGED` (`value_i64` = revision, `json` = `{"changed":["c_01","t_main"],"removed":["c_09"],"structure":false}`): FE đọc lại `object:<id>` cho từng ID đổi, hoặc đọc lại cả `project` nếu `structure=true` hoặc đổi nhiều (> ~50 ID). Dự án 3000 đoạn phụ đề: chỉ đọc đối tượng đổi.
- Thời gian trong JSON: flick `int64` (hậu tố `Fl`).
- `ac_project_get_json(project, "music_volume")` (0.14): trạng thái điểm âm lượng của các clip nhạc, §14.4.

### 6.2 Định dạng lệnh

```json
{ "cmd": "clip.trim", "clipId": "c_01", "edge": "start", "deltaFl": 1411200000 }
```
Kết quả (`out_result_json`): `{"ok":true,"revision":57,"changed":true,...}` + trường riêng của lệnh (`created`, `clipId`, `trackId`, `clamped`, `appliedDeltaFl`…). `changed:false` = lệnh hợp lệ nhưng không đổi gì (ví dụ split đúng mép, trim bị kẹp về 0) → **không** tạo bước undo, không tăng revision. Lỗi trả `AC_ERR_INVALID_ARGUMENT` / `AC_ERR_INVALID_STATE` / `AC_ERR_NOT_FOUND` (id không có) / `AC_ERR_NOT_IMPLEMENTED` (`unknown_command`); `ac_last_error_message` **luôn có dạng `"<mã>: <chi tiết>"`** — FE tách phần trước dấu `:` để ánh xạ sang câu tiếng Việt.

**Mã lỗi nghiệp vụ (BE-3, 2026-12-07):** `bad_json`, `bad_command`, `unknown_command`, `clip_not_found`, `track_not_found`, `media_not_found`, `object_not_found`, `clip_too_short`, `track_limit` (10 overlay / 10 audio / 20 text), `track_type_mismatch`, `outside_clip`, `not_visual`, `no_audio`, `already_detached`, `scale_out_of_range`, `rotation_out_of_range`, `position_out_of_range`, `crop_too_small`, `crop_out_of_range`, `volume_out_of_range`, `invalid_name`, `unsupported_aspect`, `unsupported_fps`, `duration_mismatch`, `no_streams`, `bad_duration`, `transaction_active`, `no_transaction`, `nothing_to_undo`, `nothing_to_redo`, `project_dir_exists`. Thêm ở BE-4 (vòng đời dự án, §6.6): `not_a_project`, `version_too_new`, `corrupt_file`, `io_error`, `disk_full`, `project_locked` (thông điệp lỗi file có dạng `"<mã>: <đường dẫn>: <chi tiết HĐH>"`).

**`clamped`** (trim): `null` | `source_start` | `source_end` | `min_duration` | `max_duration` | `neighbor` | `timeline_start` | `partial_media_range` (0.13, cuối mục này).

**Quy ước đã cài đặt (BE-3):** mọi `atFl`/`deltaFl` được làm tròn về lưới khung của fps dự án; clip mới lấy thời lượng nguồn **làm tròn xuống** số khung nguyên; độ dài tối thiểu = `ceil(0,1 × fps)` khung (F-008 m1); track chính luôn liền từ 0 (vị trí suy ra từ thời lượng); track phụ không chồng — rơi vào chỗ chồng thì sang track cùng loại gần nhất còn trống, không có thì tạo track mới; track rỗng **không** tự xoá.

### 6.3 Danh mục lệnh M1

| Lệnh | Tham số chính | Tính năng | Ghi chú nghiệp vụ trong engine |
|---|---|---|---|
| `project.set_name` | `name` | F-001 | Cắt khoảng trắng đầu/cuối (BE-4), rồi 1–100 ký tự; NFC do FE chuẩn hoá |
| `project.set_creator` (**mới BE-4**) | `creatorId` (chuỗi 1–200 byte, hoặc `null` = bỏ) | F-051 mục 4c | Lưu ở cấp tài liệu thành trường `creatorId` (không có khi chưa đặt); có undo. `ac_project_create` nhận `init_json.creatorId`; `get_json("summary")` và `summary.json` trả `creatorId` (`null` khi chưa đặt). Engine không kiểm id có tồn tại trong danh sách creator (FE/dịch vụ quản lý) |
| `project.set_aspect` | `aspect` (`9:16`,`16:9`,`1:1`,`4:5`) | F-003 | Giữ vị trí tương đối, 1 bước undo |
| `project.set_fps` | `fps{num,den}` | F-001 | |
| `project.set_ui_state` | `playheadFl`, `zoom` | F-001 mục 4 | **Không** vào undo |
| `media.add` | `locator`, `probe` (kết quả probe) | F-002 | Trùng vân tay → trả `mediaId` cũ |
| `media.relink` | `mediaId`, `locator`, `probe`, `force?` (**mới BE-4**, mặc định `false`) | F-001 mục 6 | Lệch thời lượng > 0,1 s → `duration_mismatch` trừ khi `force:true`; khi ép với file **ngắn hơn**, clip vượt quá cuối file bị cắt về cuối file (giữ tối thiểu 0,1 s), gắn `needsReview:true` trong clip JSON, track chính dồn lại; kết quả có `truncatedClips:[ids]`. Một bước undo |
| `clip.insert` | `mediaId`, `trackId?`, `trackType?` (`main`/`overlay`/`audio`, **mới BE-3**), `atFl?`, `kind?` (`auto`/`audio`), `srcInFl?`/`srcOutFl?`, `durationFl?` (ảnh) | F-002, F-005 | Track chính: chèn vào ranh giới clip gần `atFl` nhất và dồn (thiếu `atFl` → nối cuối); ảnh mặc định 3,0 s; audio-only → track audio; `kind:"audio"` chèn phần tiếng của video lên track audio |
| `clip.insert_many` | danh sách như trên | F-002 | Giữ thứ tự chọn |
| `clip.move` | `clipId`, `toTrackId?` (mặc định track hiện tại), `atFl` | F-005 | **Đã cài đặt (xác nhận cho FE, BE-4):** đích là track chính → bỏ clip ra, rồi chèn vào **ranh giới clip gần `atFl` nhất** (ranh giới tính sau khi đã bỏ clip; `atFl` là vị trí mép trái mong muốn) và dồn liền. Muốn quy tắc "qua điểm giữa clip bên cạnh" thì FE tự tính rồi gửi `atFl` = ranh giới đó — kết quả như nhau. Đích là track phụ → đặt tại `atFl` (làm tròn khung, ≥ 0); chồng → track **cùng loại** gần nhất còn trống, không có thì tạo track mới (vượt giới hạn → `track_limit`). Loại clip không hợp track → `track_type_mismatch`. Kết quả có `trackId`, `startFl` cuối cùng |
| `clip.move_many` | `clipIds[]`, `deltaFl`, `trackDelta?` | F-005 | Giữ khoảng cách tương đối. Clip track chính: chèn cả nhóm (giữ thứ tự) vào ranh giới gần vị trí mới của clip đầu, **bỏ qua `trackDelta`**. Clip track phụ: **`trackDelta ≠ 0` được hỗ trợ** — dịch theo thứ tự các track **cùng loại** (overlay→overlay, audio→audio, text→text), kẹp trong số track đang có (không tạo track chỉ vì `trackDelta`); chồng ở đích → quy tắc như `clip.move`. `deltaFl` bị kẹp để clip phụ sớm nhất không < 0 (kết quả `appliedDeltaFl`). Chuyển giữa track chính ↔ phụ chỉ qua `clip.move` |
| `clip.trim` | `clipId`, `edge` (`start`/`end`), `deltaFl` | F-008 | Kẹp theo nguồn, ≥ 0,1 s, dồn track chính |
| `clip.split` | `clipId?`, `atFl` | F-008 | Không chọn → clip track chính tại playhead; vùng/phụ đề chia theo |
| `clip.delete` | `clipIds[]` | F-008 | Track chính dồn; track phụ để trống |
| `clip.duplicate` | `clipId` | F-008 | |
| `clip.set_transform` | `clipId(s)`, `x,y,scale,rotationDeg,flipH,flipV` | F-013 | Dùng với giao dịch coalesce khi kéo |
| `clip.set_crop` | `clipId`, `rect` (tỉ lệ nguồn) hoặc `null` | F-013 | ≥ 5% |
| `clip.set_fit` | `clipId(s)`, `fit|fill` | F-003 | |
| `clip.apply_transform_to_track` | `fromClipId` | F-013 mục 8 | Không áp crop |
| `clip.set_volume` | `clipIds[]`, `volume` (0–4, hệ số biên độ tuyến tính; 4 = 400% ≈ +12 dB — **đổi BE-3** theo F-014 bản 2026-12-04) | F-014 | |
| `clip.reset_transform` (**mới BE-3**) | `clipId(s)` | F-013 mục 6 | Về tâm, scale 1, xoay 0, không lật, bỏ crop; giữ fit/fill |
| `clip.set_muted` | `clipIds[]`, `muted` | F-014 | |
| `clip.detach_audio` | `clipId` | F-014 | Tạo clip audio, chuyển vùng tắt tiếng |
| `track.set_muted` / `track.set_hidden` | `trackId`, bool | F-014, Q-F005-3 | |
| `layout.set` (**F-064**) | `clipId` hoặc `clipIds[]`, `regions[]` (≤ 5, lớp dưới cùng trước; `[]` = bỏ bố cục): `{id?, name?, src{x,y,w,h}` tỉ lệ khung nguồn`, box{x,y,w,h}` tỉ lệ canvas, được ra ngoài`, fit? free/fill/fit, radius? 0–200, border? 0–20` px canvas`, borderColor? "#RRGGBB", flipH?, hidden?}` | F-064 | Thay toàn bộ bố cục, đưa transform/crop về mặc định; lưu ở `clip.layout.regions`. Kết quả `count`, `skipped`. Lỗi: `region_out_of_range`, `region_too_small`, `layer_out_of_range`, `too_many_regions`, `not_visual`, `bad_command`. Clip có bố cục: `clip.set_transform`/`set_crop`/`apply_transform_to_track` → `clip_has_layout` |
| `text.add` | `content` **hoặc** `words[]` (`{text,startFl,endFl}`, mốc tính từ đầu clip), `preset?` (`hl_yellow_v1` mặc định / `hl_sub_karaoke_v1`), `font?`, `atFl?` (0), `durationFl?` (3,0 s; karaoke: hết từ cuối), `trackId?` | F-015, F-074 4a, F-036 | **BE-TEXT (0.6).** Tạo clip `text` trên track text (chưa có thì tạo; chồng → track text khác). Kết quả: `clipId`, `trackId`, `startFl`, `created`, **`textLayout`** (§6.7). Lỗi: `empty_text`, `text_too_long` (> 1000 ký tự), `unknown_preset`, `bad_words`, `bad_text` |
| `text.update` | `clipId`, các trường như `text.add` (giá trị `null` = bỏ trường, ví dụ `"font":null` về font của preset) | F-015 | Gộp vào `text` hiện có rồi kiểm lại; kết quả có `textLayout`. Clip không phải text → `not_text` |

Lệnh `talkshow.build` (F-063): §17.5. Lệnh tốc độ, fade, nền canvas: §6.11. Chữ động, độ đục, hình chồng: §6.14. Lệnh M2 (phác thảo): `region.add|update|delete|set_kind|set_scope|set_sound|set_syllables|add_batch` (F-051/F-053/F-054/F-055), `text.*` (F-015). M3: `subtitle.*` (F-036), `stem.set` (F-056). Điểm âm lượng, loại cảnh, âm lượng nhạc tự động (F-071): §6.5, §14.

**Media một phần (0.13, F-073 7b).** Dự án nhập từ gói "Chỉ đoạn được dùng" có media chỉ còn một số khoảng. JSON media có thêm `"partial": {"ranges": [[startFl, endFl], …], "originalBytes": n}` (tăng dần, không chạm nhau, tính bằng flick của file gốc); **không có khoá** = media đủ. `srcInFl`, `srcOutFl`, `durationFl`, `fingerprint` vẫn là của file gốc. `ac_project_get_json(.., "summary")` và `summary.json` có `"partialMedia": true` khi còn media như vậy.
- **Clip luôn nằm trọn trong một khoảng.** Lệnh làm khoảng nguồn rộng ra (`clip.trim`, `clip.set_speed`, `clip.fit_duration`, `music.fit_end`, `music.set_loop`, `music.replace`, nhạc thay trong vùng tắt tiếng…) dừng ở mép khoảng, trả `AC_OK` với `"clamped": "partial_media_range"`. FE hiện *"Gói chỉ chứa một phần media — cần media gốc để làm thao tác này"*. Mép khoảng trùng cuối file gốc thì lý do vẫn là `source_end`/`source_start`.
- **Không dừng được** → `AC_ERR_MEDIA_OFFLINE` `"partial_media_range"`, dự án không đổi. Ví dụ `clip.insert` với `srcInFl`/`srcOutFl` nằm trong phần trống. Khoảng yêu cầu chỉ có một phần: lấy phần có, trả `clamped`. Sau mọi lệnh engine kiểm lại toàn bộ clip, nên lệnh nào lọt qua cũng bị chặn ở đây.
- `clip.insert`, `overlay.add`, `music.add` không nêu khoảng → dùng khoảng có sẵn đầu tiên. Nhạc lặp cần cả đầu và cuối bài: thiếu thì chỉ kéo dài tới hết khoảng đang dùng.
- `media.relink` về file gốc bỏ `partial`, clip không đổi, một bước undo. Relink sang `.acpart` khác: `partial` theo tệp đó; tệp đó thiếu phần clip đang dùng → `partial_media_range`. `media.add` file gốc khi dự án đang có bản một phần cùng vân tay → thay luôn như relink (`existing:true`).
- `ac_media_probe_start` với tệp `.acpart` trả đúng kết quả của file gốc, thêm `partial`. FE truyền nguyên `probe` này vào lệnh.
- **Quét nguồn:** sóng âm im lặng (đỉnh 0, vẫn `ready`) ở phần trống; thumbnail ở phần trống không có mục trả về, tác vụ vẫn thành công; `ac_audio_extract_start` cần khoảng nằm trọn trong phần có sẵn, không thì `AC_ERR_MEDIA_OFFLINE` `"partial_media_range"`.

### 6.8 Clip con — F-074 (2026-12-23, không đổi ABI)
Clip con lưu ở `subclips[]` của tài liệu: `{id, startFl, endFl, title?}`; thiết lập chung ở `highlight` (`startNumber`, `nameTemplate`, `liveDate`, `titleFont`). Tối đa 200, ≥ 1 s, không chồng nhau, mép theo khung dự án. Trạng thái xuất nằm ngoài undo (`ui.subclipExports`).

| Lệnh | Tham số | Kết quả / ghi chú |
|---|---|---|
| `subclip.add` | `startFl`, `endFl`, `title?` | `subclipId` |
| `subclip.update` | `subclipId`, `startFl?`, `endFl?`, `title?` (`null`/trắng = theo chữ tiêu đề trên hình) | |
| `subclip.remove` | `subclipIds[]` | Chỉ bỏ đánh dấu, timeline giữ nguyên |
| `subclip.split_part` | `atFl`, `liveDate?` (chỉ dùng khi dự án chưa có) | Chia bản dài làm hai **phần** tại `atFl` (F-063 mục 14). Kết quả `leftId`, `subclipId` (phần bên phải) |
| `subclip.autocut` | `subclipId` **hoặc** `startFl`,`endFl`; `content?`; `keepText?` (`false`; `true` = giữ chữ tiêu đề đang có dù gửi `content`) | Khung 16:9 giữa nền đen + chữ tiêu đề, một bước undo, không xuất. Kết quả `subclipId`, `createdSubclip`, `titleClipId`, `textLayout`, `flags` (`no_title`). Dự án khác 9:16 → `not_portrait` |
| `subclip.set_title_font` | `font` | `updated` = số chữ tiêu đề đã đổi; Autocut sau đó cũng dùng font này |
| `subclip.set_options` | `startNumber?`, `nameTemplate?`, `liveDate?` (`null` = mặc định) | |
| `subclip.set_export` (**không** undo) | `subclipId`, `status:"exported"` + `file,number,version,at,contentHash`, hoặc `status:"failed"` + `error` | FE ghi sau mỗi lần xuất |
| `subclip.renumber` (**không** undo) | — | Bỏ khoá mọi mã HL, đánh số lại theo timeline |
| `project.import_range` | `document`, `startFl`, `endFl` | Đổ một đoạn của dự án khác vào dự án **trống** (tạo dự án highlight 9:16); giữ `creatorId`, `createdAt`. Bản thu âm trong đoạn được chép vào dự án mới nên xoá dự án gốc không mất tiếng; không chép được bản nào thì kết quả có `recordingsMissing` (số lượng) |

- Lệnh khác làm đổi track chính: clip con đi theo nội dung của nó; mất hết nội dung thì bị xoá và kết quả có `removedSubclips:[ids]`.
- `get_json("project")` trả `subclips` kèm trường **tính ra** (không lưu): `durationFl`, `titleText`, `number`, `code`, `codeLocked`, `contentHash`, `tooShort`, `titleClipId`, `status` (`never`/`exported`/`modified`/`failed`), `modified`, `lastExport{file,version,at}`, `error`. `get_json("subclips")` chỉ trả danh sách này.
- **Phần của bản dài** (`part: true`): là clip con nhưng luôn nối liền nhau, phủ kín từ 0 đến hết track chính. Dự án có phần **hoặc** có clip con thường, không có cả hai (`has_subclips`).
  - `subclip.update` với `startFl`/`endFl` là dời mép chung: phần bên cạnh co giãn theo, mỗi bên còn ≥ 1 s (`part_too_short`); đầu và cuối bản dài không dời. `subclip.remove` là gộp vào phần trước (phần đầu gộp vào phần sau). Còn một phần thì coi như không chia.
  - Sau mọi lệnh sửa timeline, engine nối lại: đoạn chèn giữa hai phần thuộc phần trước.
  - `code` là `01`, `02`… theo vị trí, không bao giờ khoá; số đã đổi so với lần xuất thì trạng thái là `modified`.
- Mã lỗi: `subclip_overlap: <id>`, `subclip_too_short`, `subclip_limit`, `subclip_not_found`, `title_too_long`, `not_portrait`, `project_not_empty`.
- `ac_project_create` ghi `createdAt` (UTC) vào tài liệu — ngày mặc định của `{ngày live}`.

### 6.4 Giao dịch & undo
- `ac_project_begin_transaction(label, coalesce)` … `commit` = 1 bước undo (F-006 mục 5–6). `rollback` trả về trạng thái trước giao dịch (kéo bị ngắt — F-005 "clip quay về vị trí trước khi kéo").
- Undo/redo không áp dụng cho `project.set_ui_state`, lưu file, chạy tác vụ AI.
- Độ sâu ≥ 100 bước; khi thiếu bộ nhớ giảm nhưng ≥ 30 (F-006).
- Export lấy snapshot → undo trong lúc export không ảnh hưởng file xuất.

### 6.6 Lưu/mở dự án (đã cài đặt BE-4, 2026-12-07)

Định dạng thư mục: overview §5. Engine giữ toàn bộ việc ghi file; FE không đọc/ghi `project.acproj` trực tiếp.

| Hàm | Hành vi đã cài đặt |
|---|---|
| `ac_project_create` | Tạo thư mục (không được tồn tại → `project_dir_exists`), lấy khoá `.lock`, **ghi ngay** `project.acproj` + `summary.json`. Lỗi ghi → xoá thư mục vừa tạo, trả `AC_ERR_IO`/`AC_ERR_DISK_FULL` |
| `ac_project_open` | Lấy khoá (đang mở ở cửa sổ/tiến trình khác, kể cả cùng tiến trình → `AC_ERR_PROJECT_LOCKED`), đọc theo thứ tự `project.acproj` → `project.acproj.tmp` (bản ghi xong nhưng chưa kịp đổi tên) → `project.acproj.prev`. Thư mục không có → `AC_ERR_NOT_FOUND` (`not_a_project`); `minReaderVersion` > 1 → `AC_ERR_VERSION_TOO_NEW`; không bản nào đọc được → `AC_ERR_CORRUPT_FILE`. Lỗi thì khoá được nhả. `out_warnings_json` = mảng, rỗng khi bình thường: `{"code":"recovered_from_backup"\|"recovered_from_temp","detail":"…"}`, `{"code":"migrated","from":N,"to":1}`. Khi khôi phục: file chính hỏng được đổi tên thành `project.acproj.corrupt` (giữ để chẩn đoán) và bản khôi phục được autosave ghi lại. Revision bắt đầu từ 0, lịch sử undo rỗng (không lưu lịch sử — Q-F001-1). Kiểm media chạy nền ngay sau khi mở |
| Autosave | Mỗi dự án một luồng nền. Sau mỗi thay đổi (lệnh, undo/redo, commit/rollback, `project.set_ui_state`) lưu sau `delay` ms kể từ thay đổi **cuối** (mặc định 1500), nhưng bắt đầu ghi **không muộn hơn 4500 ms kể từ thay đổi chưa lưu đầu tiên** (chừa 0,5 s cho ghi + flush) — sửa liên tục vẫn được lưu, tắt app/mất điện mất tối đa 5 s (F-001). Lưu xong → `AC_EVENT_PROJECT_SAVED` (`object_id` = id dự án, `value_i64` = revision đã lưu, `value2_i64` = số byte). Lỗi → `AC_EVENT_PROJECT_SAVE_FAILED` (`error` = `AC_ERR_DISK_FULL`/`AC_ERR_IO`, `json` = `{"error":"<mã>: …"}`); file cũ giữ nguyên, thử lại ở thay đổi sau hoặc khi `save_now`/`close` |
| Giao dịch đang mở (BE-4 bổ sung 2026-12-09) | Autosave, `save_now` và `close` **không bao giờ ghi trạng thái giữa chừng của giao dịch** (kéo coalesce, batch nhiều lệnh F-075): trong giao dịch, thứ được ghi là tài liệu **tại lúc `begin_transaction`** (+ UI state hiện tại); `PROJECT_SAVED.value_i64` = revision lúc bắt đầu. Sau `commit`/`rollback` autosave ghi trạng thái mới theo luật thường (trần 4,5 s vẫn giữ — nếu giao dịch kéo dài, bản trước giao dịch được lưu). `close` khi giao dịch còn mở = các lệnh trong giao dịch bị bỏ (FE nên commit trước). Giao dịch rỗng, hoặc kết thúc đúng ở trạng thái ban đầu, **không** tạo bước undo và không tăng revision khi commit |
| `ac_project_save_now` | Lưu ngay nếu có thay đổi (không có → trả `AC_OK`, không phát sự kiện). Gọi khi app vào nền. Dự án 200 clip (~115 KB): ~40–70 ms trên laptop dev, phần lớn là flush xuống đĩa (2 file) |
| `ac_project_set_autosave_delay` | 0..5000 ms (lớn hơn bị kẹp về 5000; âm → `AC_ERR_INVALID_ARGUMENT`) |
| `ac_project_close` | Lưu nếu có thay đổi rồi nhả khoá. **Nếu lưu lỗi: trả lỗi và handle vẫn hợp lệ** (FE báo người dùng, thử lại hoặc đóng sau) — không mất sửa đổi âm thầm |
| `ac_project_read_summary` | Đọc `summary.json`: `{"format":"autocut.summary","formatVersion":1,"id","name","aspect","fps","durationFl","clipCount","mediaCount","modifiedAt":"2026-12-07T08:00:00Z","thumbnail":null}`; dự án nhập từ gói có thêm `lineageId`, `importedFrom` (§13.4). Thiếu/hỏng → suy ra từ file dự án (`"derived":true`, `modifiedAt:null`). `thumbnail` luôn `null` tới khi có render (BE-5/6 sẽ ghi `thumbnail.jpg`) |
| `ac_project_duplicate` | Sao chép **trạng thái đã lưu cuối** (dự án đang mở cũng được — muốn có thay đổi mới nhất thì `save_now` trước), id mới, `new_name` bắt buộc (cùng luật `project.set_name`), `new_dir` không được tồn tại. Bỏ `lineageId` (là dự án khác, F-073). Media dùng chung (không chép file), locator tương đối được tính lại theo thư mục mới. Chép kèm `thumbnail.jpg` nếu có |
| Danh sách dự án | **Không thêm hàm mới** (giữ ABI 0.5). FE tự liệt kê thư mục con của `<app_data_dir>/projects/` (quy ước overview §5.1) và gọi `ac_project_read_summary` cho từng thư mục (chỉ đọc `summary.json` ~ 1 KB, không mở tài liệu, không lấy khoá — gọi được khi dự án đang mở). Thư mục trả `AC_ERR_NOT_FOUND`/`AC_ERR_CORRUPT_FILE` → bỏ qua hoặc hiện "hỏng". Nên gọi trong isolate nền; 200 dự án dự kiến ≪ 2 s. Nếu đo thực tế chậm trên Android, BE sẽ thêm `ac_project_list_start` (task, ABI chỉ thêm) |
| `ac_project_delete` | Chỉ xoá thư mục có `project.acproj`/`.prev` (thư mục lạ → `AC_ERR_NOT_FOUND`, không đụng tới). Đang mở (khoá bị giữ) → `AC_ERR_PROJECT_LOCKED`. `delete_owned_media = 1` xoá thêm media trong kho chỉ dự án này dùng (§13.5) |

**Ghi nguyên tử:** ghi `project.acproj.tmp` → flush xuống đĩa (`FlushFileBuffers` / `fsync`, macOS/iOS `F_FULLFSYNC`) → thay `project.acproj` bằng một thao tác nguyên tử, bản cũ thành `project.acproj.prev` (Windows `ReplaceFileW`; POSIX `link` + `rename`) → `summary.json` (ghi tạm + đổi tên). Đường dẫn `project.acproj` không lúc nào biến mất.

**Khoá:** `.lock` giữ bằng khoá của HĐH (Windows mở file không chia sẻ; POSIX `flock`) — tiến trình chết thì HĐH tự nhả, không có khoá "mồ côi". Nội dung `{"pid":…,"since":…}` chỉ để chẩn đoán.

**Trạng thái media (F-001 mục 6):** khi mở và sau mỗi thay đổi có media mới/locator đổi, engine phân giải `platformRef` (qua `platform_open_fn`) → `relative` (so với thư mục dự án) → `absolute`, phát `AC_EVENT_MEDIA_STATUS` khi trạng thái đổi: `object_id` = mediaId, `json` = `{"projectId","mediaId","status":"online"|"offline","resolvedPath":…|null}`. `get_json("media")` và `object:m_…` có thêm `status` (`online`/`offline`/`probing` khi chưa kiểm xong) và `resolvedPath`. `locator.relative` được tính một lần lúc lưu đầu tiên sau `media.add`/`media.relink` (khác ổ đĩa → `null`) rồi giữ nguyên, nên chuyển cả thư mục dự án + media vẫn tìm được.

**Migrate:** chuỗi bước thuần `vN → vN+1` (JSON → JSON); bản gốc giữ ở `project.acproj.v<N>.bak` (lần đầu). Hiện chỉ có v1 nên bảng migrate rỗng; khung đã có test với bước giả lập và file mẫu `engine/tests/fixtures/projects/v1/basic/`.

### 6.9 Phụ đề và nhận dạng — F-036 (ABI 0.7, 2026-12-23)
**`ac_asr_start(project, scope_json, out_task)`** không sửa dự án. Scope: `{"clipIds":[..] | "rangeFl":{"startFl","endFl"}, "maxWords":1..5, "names":[{"right","heard":[..]}], "falsePhrases":[..], "look":{"preset","font"}}`, mọi trường đều tuỳ chọn; không có `clipIds` → mọi clip có tiếng trên track chính và track âm thanh, trừ clip vai trò `music` (§6.12).
- Tiến độ: `{"stage":"loading"|"recognizing"}`. Kết quả: `{captions:[{clipId,words}], clips:[..], skipped, wordCount, falseWordsRemoved, recognizedFl, audioFl, question, modelVersion}`, đưa nguyên vào `captions.apply`.
- Lỗi: `MODEL_MISSING` (message = `bundle_missing` / `file_missing: x` / `file_damaged: x` / `unsupported_platform`), `BUSY`, `INVALID_STATE` `no_audio`, `NOT_FOUND` `clip_not_found`.

**`ac_asr_info(engine, clear_cache, out_json)`** → `{available, reason, version, cacheBytes}`.

Lệnh (mỗi lệnh một bước undo): `captions.apply {asr, keepEdited}` → `count, removed, dropped, staleClipIds`; `captions.update {clipId, text?, startFl?, endFl?}`; `captions.split {clipId, wordIndex}`; `captions.merge {clipIds}`; `captions.add {text, startFl, endFl?}`; `captions.clear`; `captions.replace {find, replace, matchCase?, ignoreAccents?}`; `captions.apply_names {names?}`; `captions.set_look {look}`; `captions.import_srt {srt, replace?}` → `count, errorLines`. Lỗi: `caption_overlap`, `not_caption`, `empty_text`, `bad_split`, `not_adjacent`, `bad_srt`, `clip_too_short`.

Truy vấn `captions` (danh sách có mốc từ) và `captions.srt` (`{"srt": ..}`). Clip phụ đề có thêm `caption:{source:"auto"|"manual"|"srt", trackId, edited, estimated}`; phụ đề `auto` đi theo clip gốc khi clip dời/cắt, còn `manual`/`srt` đứng yên trên timeline.

### 6.10 Che từ tục — F-051…F-054 (ABI 0.8, 2026-12-24)

Vùng che lưu trong clip: `muteRegions:[{id, srcStartFl, srcEndFl, mode:"sound"|"mute"|"reduce", sound, levelDb, percent, count, syllables?, scope, source:"auto"|"manual", label?, estimated?}]`, thời gian nguồn, đã sắp xếp, không chồng nhau. `scope:"voice"` là ý muốn; chưa tách giọng nên engine xử lý toàn bộ âm của clip.

Lệnh (mỗi lệnh một bước undo): `regions.add {regions:[{clipId, srcStartFl/srcEndFl hoặc startFl/endFl, ..kiểu}], ..kiểu}` → `count, regions:[{clipId, regionId}]` (vùng chạm nhau gộp lại, kiểu của vùng mới thắng); `regions.update {all | regions | clipId+regionId, ..kiểu, thời gian (một vùng)}`; `regions.remove {all | regions | clipId+regionId}`. Lỗi: `no_audio`, `region_too_short` (< 20 ms), `region_not_found`, `unknown_sound`.

- Quét: `ac_asr_start` với `"profanity": true` hoặc danh sách từ → `matches:[{clipId, srcStartFl, srcEndFl, startFl, endFl, syllables, text, entry, reason:""|"risky"|"literal", selected, before, after, estimated, hinted?}]` và `heavy` thay cho `captions`. Mặc định nghe hai lượt: lượt hai nhận dạng lại với từ cấm làm gợi ý (chậm hơn khoảng 3 lần, lưu bản nhận dạng riêng, không ảnh hưởng phụ đề), chỗ chỉ lượt hai nghe thấy có `hinted:true`; `"thorough": false` để bỏ lượt hai. Kết quả có `thorough` cho biết lượt hai đã chạy xong. Biến thể trong danh sách từ có thể kèm `prev`: chỉ khớp ngay sau từ đó ("như cất").
- `ac_profanity_match(engine, words|NULL, wordlist|NULL, out)`: khớp từ, kiểm danh sách, hoặc trả danh sách mặc định.
- `ac_audio_find_word_bounds_start(project, clipId, t, params|NULL, out)`: âm tiết tại `t`, hoặc nới vùng `{"extend":"left"|"right", srcStartFl, srcEndFl}`.
- Truy vấn `regions`: vùng đang dùng, thêm `clipId, trackId, startFl, endFl`. Phụ đề có chữ bị che có thêm `shownText` (tính lúc đọc, không lưu).

**Vùng nhạc — F-055 (ABI 0.11, 2026-12-25).** Vùng có thêm hai trường, chỉ ghi ra ở vùng nhạc (dự án cũ lưu ra y hệt):
- `purpose`: `"word"` | `"music"`, thiếu = `word`.
- `fadeFl`: 0–2,0 s, bội 50 ms, mặc định 0,3 s; thời gian timeline, nằm ngoài hai mép, dừng ở mép clip. Vùng `word` luôn fade 10 ms.
- `musicClipId`: clip nhạc thay thế, có thể không còn tồn tại.

| Lệnh | Tham số thêm | Kết quả thêm |
|---|---|---|
| `regions.add` | `purpose?`, `fadeFl?` | `widened` (số vùng đã nới), `merged` (số vùng **cũ** bị gộp) |
| `regions.update` | `purpose?`, `fadeFl?` | `widened`, `merged`, `muted` (số vùng kiểu `sound` thành `mute` do đổi sang nhạc mà lệnh không nêu `mode`) |
| `regions.remove` | `purpose?` (chỉ có nghĩa khi đi với `all`) | |
| `regions.set_music` | `clipId`, `regionId`, `mediaId`, `loop?` | `musicClipId`, `trackId`, `startFl`, `durationFl`; `created` nếu là clip mới |
| `regions.realign_music` | `clipId`, `regionId` | như trên |
| `regions.clear_music` | `clipId`, `regionId` | `removed`: `[id clip nhạc]` |

- `mode` chỉ `mute` (mặc định) hoặc `reduce` (`percent` 0–50, bội 5, mặc định 10); `scope` luôn `all`. `scope`, `count`, `syllables`, `sound`, `levelDb` gửi kèm thì bị bỏ qua.
- Tối thiểu 0,5 s trên timeline: ngắn hơn thì nới đều hai bên, sát mép clip thì nới vào trong, clip ngắn hơn thì phủ cả clip.
- Chỉ gộp với vùng cùng mục đích. Vùng mới giữ kiểu và fade của nó. Danh sách vẫn sắp theo thời điểm đầu, nhưng vùng `word` và `music` có thể chồng nhau. Chỗ chồng (kể cả phần fade) lấy mức nhỏ hơn; tiếng thay thế của vùng `word` vẫn phát.
- **`all: true` chỉ tính vùng `word`** (cả `update` lẫn `remove`), để nút "tất cả" ở panel từ tục không đụng vùng nhạc. Xoá mọi vùng nhạc: `regions.remove {all: true, purpose: "music"}`.
- Đổi `word` → `music`: `sound` thành `mute`, `scope` `all`, fade 0,3 s, nới 0,5 s. Đổi `music` → `word`: giữ kiểu, `scope` `voice`, bỏ `fadeFl` và `musicClipId` (clip nhạc vẫn còn).
- Phụ đề: `shownText` chỉ tính vùng `word`.

**Nhạc thay thế.** Là clip `audio` bình thường, vai trò `music`; sửa, dời, xoá tự do và không tự đi theo vùng. Clip không còn, hoặc đã đổi vai trò, thì coi như chưa có.
- `set_music`: từ đầu bài, 1x, 100%, đúng khoảng vùng (tròn khung gần nhất), fade vào và ra bằng `fadeFl` của vùng. Bài ngắn hơn thì hết bài là dừng, trừ khi lặp (§6.12). Vùng đã có nhạc: thay bài trên chính clip đó, giữ âm lượng, đặt lại khoảng; thiếu `loop` thì giữ như cũ (bài mới dưới 1 s thì tắt lặp).
- **Gộp vùng đang có nhạc thay thế:** không clip nhạc nào bị xoá, dời hay đổi độ dài. Vùng còn lại (vùng vừa tạo hoặc vừa kéo) giữ nhạc của chính nó; nếu chưa có thì **nhận liên kết** của vùng bị gộp sớm nhất trên clip mà nhạc còn tồn tại. Nhạc của các vùng bị gộp khác thành clip nhạc thường, không còn liên kết. Vùng dài ra thì `music.drift` = true cho tới khi gọi `realign_music`.
- `realign_music`: đưa clip về khoảng vùng, giữ bài, điểm bắt đầu trong bài, tốc độ, âm lượng, lặp; đặt lại fade theo vùng. Vướng clip khác thì sang track trống.
- Split clip nguồn: các mảnh cùng trỏ một clip nhạc, khoảng để so là hợp các mảnh. Nhân bản clip nguồn: bản sao bỏ liên kết. `project.import_range`: giữ liên kết nếu clip nhạc cũng nằm trong đoạn.
- Truy vấn `regions` thêm `music: {clipId, mediaId, startFl, endFl, loop, short, drift}` khi vùng có nhạc. `short`: hết bài trước cuối vùng mà không lặp. `drift`: một mép lệch quá 1 khung mà không phải do `short`.
- Mã lỗi: `bad_mode`, `track_limit`, `no_audio`, `media_not_found`, `too_short_to_loop`, `not_music_region` và `no_region_music` (`AC_ERR_INVALID_STATE`).

### 6.11 Tốc độ, fade âm thanh, nền canvas — F-009, F-021, F-004 (2026-12-24, không đổi ABI)
Mỗi lệnh là một bước undo.

| Lệnh | Tham số | Kết quả / ghi chú |
|---|---|---|
| `clip.set_speed` | `clipIds[]`, `num`, `den` (số nguyên), `keepPitch?` (thiếu = giữ như cũ) | `count`, `skipped` (ảnh/chữ), `limited?` = số clip phải dùng tốc độ thấp hơn yêu cầu để còn ≥ 0,1 s |
| `clip.fit_duration` | `clipId`, `durationFl` | `num`, `den`, `durationFl` (thực tế, tròn khung), `limited?: true` |
| `clip.set_fade` | `clipIds[]`, `inFl?`, `outFl?` (ít nhất một) | `count`, `skipped` (clip không có tiếng), `limited?` = số clip bị kẹp |
| `background.set` | `background`: `null` \| `{type:"color",color:"#RRGGBB"}` \| `{type:"blur",blur:0–100}` (thiếu = 40) \| `{type:"image",mediaId}`; `clipIds?` | Không có `clipIds` = nền dự án; có = nền riêng, kết quả `count`, `skipped` (clip ngoài track chính). `null` = về mặc định / bỏ nền riêng |

Mã lỗi: `no_speed`, `speed_out_of_range` (ngoài 0,1–100), `no_audio`, `bad_background`, `media_not_found` (`AC_ERR_NOT_FOUND`), `not_main_track` (mọi `clipIds` đều ngoài track chính).

**Tốc độ.** Tài liệu: `clip.speed = {num, den, keepPitch}`.
- Tỉ lệ không tròn phần nghìn được làm tròn tới 0,001x. Thời lượng clip luôn tròn khung: điểm out của nguồn xê dịch tối đa nửa khung timeline; điểm out gốc nhớ ở `clip.speedSrc` (engine tự quản, FE bỏ qua) nên đổi về 1x không mất khung nào.
- Track chính dồn lại. Clip ở track khác dài ra mà chạm clip sau thì chuyển sang track cùng loại còn trống (`changes` báo như mọi lệnh).
- Tiếng: `keepPitch` có tác dụng từ 0,5x đến 2x (WSOLA tự viết, cửa sổ 30 ms, tìm ±10 ms); ngoài khoảng đó cao độ đổi theo tốc độ. Hai nửa của clip đã tách nghe liền như chưa tách. Vùng tắt tiếng áp trên tiếng nguồn trước khi đổi tốc độ, tiếng "piu" giữ nguyên tốc độ.
- Hình: từ 8x trở lên bộ giải mã bỏ các khung không khung nào khác tham chiếu tới, nên khung hiện ra có thể sớm hơn vài khung nguồn.

**Fade.** Tài liệu: `clip.audio.fadeInFl`, `fadeOutFl` (thiếu = 0, tối đa 10 s), tính theo thời gian timeline. Biên độ tuyến tính, mẫu đầu và mẫu cuối bằng 0. Đặt một đầu: đầu kia giữ nguyên, đầu mới kẹp vào phần còn lại; đặt cả hai: fade vào được ưu tiên. Clip bị cắt ngắn hơn tổng fade: giá trị lưu không đổi, lúc phát co cả hai theo tỉ lệ. Tách clip: fade vào ở nửa trái, fade ra ở nửa phải. Tách tiếng: fade đi theo clip âm thanh.

**Nền.** Tài liệu: `settings.background` và `clip.background` (thiếu = theo dự án).
- Nền màu lưu cả `color` (`#RRGGBB`) và `rgba` (`#RRGGBBFF`, để bản cũ đọc được). Tài liệu cũ chỉ có `rgba` được bổ sung `color` khi mở. Nền luôn đục.
- Nền mờ: đúng khung hình đang hiện của clip track chính, lấy **toàn khung nguồn** phủ kín canvas, không theo crop, vị trí, cỡ hay layout; có theo lật và góc xoay làm tròn 90° (clip có layout thì không). `blur` là độ lệch chuẩn Gauss tính bằng px ở canvas cạnh ngắn 1080, nên preview và file xuất giống nhau ở mọi độ phân giải.
- Nền ảnh: phủ kín, căn giữa; phần trong suốt và ảnh mất file hiện màu đen.
- Chỗ trống của track chính dùng nền dự án; nền mờ ở đó là màu đen.
- "Áp cho mọi clip" = `background.set` cho dự án và `background.set` với `null` cho các clip, trong một giao dịch.
- `project.import_range` mang theo nền riêng của clip (kèm ảnh), không mang nền dự án.

### 6.12 Vai trò clip âm thanh, nhạc nền, đặt bản thu — F-018, F-020 (2026-12-24)
Mỗi lệnh là một bước undo; có lỗi thì không đổi gì.

**Vai trò.** `clip.role`: `"music"` | `"voice"`, chỉ có ở clip `audio`; thiếu = `other`. Split, nhân bản, `project.import_range`, lưu/mở giữ nguyên. Tách tiếng tạo `other`. `ac_asr_start` không có `clipIds` (kể cả `profanity`) bỏ clip `music`; có `clipIds` thì chạy đúng các clip đó.

| Lệnh | Tham số | Kết quả / ghi chú |
|---|---|---|
| `clip.set_role` | `clipIds[]`, `role` (`music` \| `voice` \| `other`) | `count`, `skipped` (không phải clip audio) |
| `music.add` | `mediaIds[]`, `atFl` | `clipIds[]`, `trackId`, `skipped` (số bài bị bỏ), `trimmed` (số bài bị cắt). Nối liền trên một track audio trống; fade vào 0,6 s; fade ra 3,5 s nếu hết ở cuối video, còn lại 1,0 s |
| `music.fit_end` | `clipId?` (thiếu = clip nhạc kết thúc muộn nhất) | `clipId`, `durationFl`, `missingFl` (> 0: bài không đủ dài, hoặc vướng clip sau) |
| `music.replace` | `clipId`, `mediaId` | `clipId`, `durationFl`. Giữ điểm đầu, âm lượng, fade vào; về 1x, phát từ đầu bài, bỏ vùng tắt tiếng của bài cũ |
| `music.set_loop` | `clipId`, `loop` | `clipId`, `durationFl`, `loop` (ABI 0.11, xem "Lặp bài") |
| `voice.add` | `recordingId`, `atFl`, `name?` | `clipId`, `mediaId`, `trackId`. Bản thu đã có media thì dùng lại media đó |

- `atFl` ≥ cuối track chính, track chính rỗng, hoặc còn dưới 0,1 s tới cuối: `music.add` giữ nguyên độ dài mọi bài.
- `fit_end`: fade ra 3,5 s khi tới được cuối video, không tới thì 1,0 s.
- Mã lỗi: `bad_role`, `not_audio`, `media_not_found` và `recording_not_found` (`AC_ERR_NOT_FOUND`), `no_audio`, `no_music`, `no_main_clip`, `clip_too_short` (nhạc bắt đầu từ cuối video trở đi, hoặc file dưới 0,1 s), `track_limit`.

**Lặp bài (ABI 0.11, 2026-12-25).** `clip.loop: true` (thiếu = không), chỉ clip vai trò `music`.
- **Trục nguồn trải dài.** Bài dài `D` mẫu (48 kHz), trộn `X` = 100 ms = 4800 mẫu, chu kỳ `P = D − X`. `srcInFl`/`srcOutFl` của clip lặp là vị trí `v` trên trục này và **được vượt thời lượng media**. Tại `v`: `k = floor(v / P)`, `u = v − kP`; khi `k ≥ 1` và `u < X` thì phát `bài[P + u]·cos(πu/2X) + bài[u]·sin(πu/2X)`, còn lại phát `bài[u]`. Preview và file xuất dùng chung lớp đọc này, ở mọi tốc độ.
- Split, dời, tốc độ, fade, vùng che chạy như clip thường. Trim cuối không bị chặn ở cuối bài.
- `music.set_loop` bật: kéo tới cuối track chính (nhạc thay thế: tới cuối vùng), dừng ở clip kế tiếp trên track, không bao giờ làm ngắn đi. Tắt: `srcInFl` về vị trí tương ứng trong lượt đầu, dài tối đa tới hết bài. Fade ra tính lại; nhạc thay thế giữ fade của vùng. Đặt đúng giá trị đang có thì không đổi gì.
- `music.fit_end` trên clip lặp: `missingFl` = 0, trừ khi vướng clip sau. `music.replace`: giữ lặp và độ dài; bài mới dưới 1,0 s thì tắt lặp.
- Relink sang bài dài khác: clip lặp giữ độ dài và đúng lượt; bài dưới 1,0 s thì tắt lặp.
- Nhận dạng giọng khi gọi đích danh clip lặp: chỉ phần thuộc lượt đầu; clip nằm hẳn ở lượt sau thì bỏ qua.
- Mã lỗi: `too_short_to_loop` (bài dưới 1,0 s), `loop_needs_music` (`AC_ERR_INVALID_STATE`: `clip.set_role` sang vai trò khác khi đang lặp), `no_music`.

### 6.13 Nghe thử file, thu âm — F-018, F-020 (ABI 0.9, 2026-12-24)
**Nghe thử.** `ac_audition_play(engine, locator, start)` trả về ngay, thay file đang nghe; app tự tạm dừng preview trước. `ac_audition_get` → `{"playing","positionFl","durationFl"}`; file không phát được thì có thêm `"error"`: `no_audio` | `no_output`. `durationFl` = 0 tới khi mở xong file. Cần FFmpeg.

**Micro.** `ac_audio_inputs` chỉ liệt kê, không mở micro. `ac_recorder_open` **mở micro thật**: chỉ gọi khi người dùng đang ở màn thu âm, và `ac_recorder_close` ngay khi rời màn. Cả app chỉ mở được một recorder.
- `access`: Windows đọc cài đặt quyền riêng tư; hệ khác hiện trả `unknown`. `bluetooth`: chỉ Windows nhận ra, hệ khác luôn `false`.
- Lỗi mở: `mic_denied` (`AC_ERR_INVALID_STATE`), `mic_busy` (`AC_ERR_BUSY`), `no_mic` (`AC_ERR_NOT_FOUND`, cả khi `deviceId` không còn). Engine không tự chuyển sang micro khác.

**Vòng đời.** `open` → đo mức (0) → `start` → đang thu (1) → đã dừng (2) → `stop` lấy kết quả → `start` lại được.
- `ac_recorder_get` không chờ đĩa, gọi 20–30 lần/s được. `peak_db` là đỉnh kể từ lần gọi trước (ít nhất 100 ms gần nhất), −120…0. `elapsed` = 0 cho tới khi vị trí bắt đầu thực sự phát.
- Tự dừng vì `reason` 1–4: preview đã dừng; vẫn phải gọi `stop`. Mất micro khi chỉ đo mức cũng thành trạng thái 2, `reason` 2: khi đó `stop` trả `not_recording`, đóng rồi mở lại recorder. Không có dữ liệu từ micro trong khoảng 0,9 s cũng tính là mất.
- Sau khi mất micro, `start` trả `no_mic`. `atFl` được làm tròn về lưới khung; lấy giá trị trong kết quả `stop` để gọi `voice.add`.
- Trong lúc thu, preview chạy 1x và trả lại tốc độ cũ khi xong. Không gọi seek/pause/play trên preview đó khi đang thu. `preview` = NULL: chỉ thu.
- Hết chỗ: còn dưới 32 MB thì không cho thu (`AC_ERR_DISK_FULL`) hoặc tự dừng (`reason` 3).
- Đóng dự án khi recorder còn mở: micro đóng, bản đang thu được giữ; vẫn phải gọi `ac_recorder_close`.

**Khớp hình.** Mẫu đầu của file là âm thanh thu được đúng lúc `atFl` phát ra loa (hoặc hiện lên, nếu không có loa), theo cùng một đồng hồ. Đo với micro giả: lệch dưới 20 ms. Windows: micro mở thẳng qua WASAPI ở chế độ thô (không có thì chế độ thường, có thể trễ thêm ~90 ms), dùng mốc thời gian của từng gói; vị trí loa lấy theo đồng hồ của thiết bị, preview cũng dùng số này. Đo trên một laptop: lệch 14,5 ms. macOS/iOS: vẫn ước theo cỡ bộ đệm, chưa đo.

**File.** `<dự án>/recordings/<recordingId>.wav`, 48 kHz mono 16-bit. Header cập nhật và ghi xuống đĩa khoảng 1,5 s một lần; app tắt đột ngột thì lần đọc sau tự sửa header theo cỡ file. Truy vấn `"recordings"` trả bản thu ≥ 0,5 s chưa có trong tài liệu và không đang thu. `ac_recording_discard` xoá hẳn file, trả `recording_in_use` nếu tài liệu còn dùng; đồng thời bỏ các bước redo cần file đó. Nhân bản dự án chép các bản thu đang dùng. `project.import_range` chưa chép: dự án mới trỏ về file ở dự án gốc.

**Kiểm thử.** Đặt biến môi trường `AUTOCUT_MIC=null` thì engine dùng thiết bị thu giả của miniaudio (im lặng) và không chạm tới micro nào của máy. Test của FE và CI phải đặt biến này.

### 6.14 Chữ động, độ đục, khung và hình chồng — F-016, F-031 (ABI 0.10, 2026-12-24)
Mỗi lệnh là một bước undo; có lỗi thì không đổi gì. Trường không dùng tới thì không có trong tài liệu, nên dự án cũ lưu ra như trước.

**Lưu trong clip**

| Trường | Giá trị |
|---|---|
| `motion` | `{"in": M, "out": M}`, `M = {"kind", "dir"?, "durationFl"}`; thiếu bên nào = bên đó không động. `kind`: `fade`, `slide`, `zoom`, `type`. `dir` chỉ có ở `slide`: `up`, `down`, `left`, `right`, là hướng chữ đi |
| `opacity` | 0–1, bước 0,01; thiếu = 1. Mọi clip hình |
| `frame` | `{"radius", "border", "borderColor"}`; thiếu = 0, 0, `#FFFFFF`. Chỉ vẽ khi clip ở track overlay và không có bố cục F-064 |

`get_json` (`project`, `track:<id>`, `object:<id>`) thêm `activeFl` trong mỗi `M`: thời lượng đang chạy sau khi co vì clip ngắn. Trường này không lưu; gửi lại qua `project.import_range` thì engine bỏ đi.

| Lệnh | Kết quả | Ghi chú |
|---|---|---|
| `text.set_motion {clipIds, in?, out?}` | `count`, `skipped`, `limited[]` | Thiếu bên nào = giữ nguyên bên đó, `null` = bỏ. `durationFl` 0,1–2,0 s, làm tròn 0,05 s; thiếu = giữ số cũ nếu cùng `kind`, không thì 0,3 s (`type` 1,0 s). `slide` thiếu `dir` = `up`. Bên vừa đặt được phần còn lại của clip sau khi trừ số **đã đặt** của bên kia; bị giới hạn thì ghi `{clipId, side, durationFl}` vào `limited`. Đặt cả hai mà không đủ chỗ: vào trước, chừa cho ra ít nhất 0,1 s |
| `text.apply_motion_to_track {fromClipId}` | `count`, `limited[]` | Chép cả hai bên, kể cả "không". `count` = số clip khác trên track |
| `clip.set_opacity {clipIds, opacity}` | `count`, `skipped` | Bỏ qua clip chữ và âm thanh |
| `clip.set_frame {clipIds, radius?, border?, borderColor?}` | `count`, `skipped` | 0–200 px, 0–20 px, `#RRGGBB`; px canvas 1080p. Thiếu = giữ nguyên |
| `overlay.add {mediaId, atFl, trackId?, durationFl?}` | `clipId`, `trackId`, `startFl` | `scale` 0,35, góc phải trên, cách mép 40 px. `durationFl` với video chỉ rút ngắn được |
| `overlay.place {clipIds, anchor}` | `count`, `skipped` | `tl t tr l c r bl b br`, theo khung bao sau crop và xoay. Bỏ qua clip ngoài track overlay hoặc có bố cục F-064 |
| `overlay.reorder {clipId, to}` | `clipId`, `trackId`, `layer`, `layers` | `up`, `down`, `top`, `bottom`. Đã ở cuối đường: `changed:false` |
| `overlay.cover {clipId}` | `clipId`, `trackId`, `durationFl` | Chỉ ảnh |

Mã lỗi: `not_text`, `clip_too_short`, `bad_value` (giá trị sai kiểu hoặc ngoài khoảng), `bad_command` (thiếu trường), `not_visual`, `not_overlay`, `not_image`, `no_main_clip` và `track_limit` (`AC_ERR_INVALID_STATE`), `media_no_video`, `track_type_mismatch` (`trackId` không phải track overlay); `clip_not_found`, `media_not_found`, `track_not_found` (`AC_ERR_NOT_FOUND`).

**Chữ động.**
- Áp cho clip trên track `text`. Clip ngắn hơn tổng hai bên: cả hai co cùng tỉ lệ, số lưu không đổi.
- `kind` lạ: giữ nguyên dữ liệu, chữ đứng yên, `activeFl` = 0.
- Split: phần đầu giữ `in`, phần sau giữ `out`. Trim, nhân bản, `project.import_range` giữ nguyên. `subclip.autocut` làm lại tiêu đề thì bỏ `motion`.
- Chữ, viền, bóng, dải nền là một ảnh; `fade`, `slide`, `zoom` chỉ đặt lại ảnh đó. `type` chỉ vẽ lại vùng quanh ký tự vừa đổi (gõ xong có thể lệch 1/255 so với chữ đứng yên do làm tròn); ký tự đếm theo cụm người đọc thấy (chữ có dấu, emoji ghép là một), dấu cách cũng tính, chỗ xuống dòng thì không.

- Tốc độ (bản release, máy Windows dùng để viết code, chưa phải máy tham chiếu, 1080×1920, 5 chữ 2 dòng cùng động trên video; trung vị mỗi khung): đứng yên khoảng 2 ms, `fade`/`slide`/`zoom` 2–3 ms, `type` 4–6 ms. Đo lại: `MotionPicture.BenchFiveMovingTexts` với `AC_BENCH_MOTION=1`.

**Lớp.** Lớp của một clip là các clip overlay chồng thời gian với nó, tính cả nó, đánh số từ 1 ở dưới cùng. Hai clip nằm cùng một track thì được vượt cùng lúc (số lớp vì thế có thể tăng hơn 1). Engine dùng track trống sẵn có giữa hai lớp nếu track đó cùng trạng thái ẩn/tắt tiếng; không có thì chuyển cả track (khi clip đứng một mình) hoặc chèn track mới.

**Vẽ.**
- Độ đục 0: không thấy, tiếng vẫn phát; tiêu đề và phụ đề vẫn neo theo chỗ của clip chính. Clip có bố cục F-064 mờ như một hình. Nền canvas không mờ theo.
- Viền của `frame` luôn đặc, kể cả trên phần trong suốt của ảnh. Bo góc và viền giữ số px khi đổi cỡ, crop, xoay.
- Ảnh có điểm trong suốt: màu được tính theo độ đục nên không còn viền đen/trắng quanh hình. Việc này áp cả cho ảnh trong suốt đã có trong dự án cũ (chỉ đổi điểm ảnh ở mép và khi thu nhỏ).

**Diễn thử:** `ac_preview_play_range`, xem §5.3.

### 6.7 Lớp chữ (text layer) và font — BE-TEXT (ABI 0.6, 2026-12-17)

**Lưu trong tài liệu (formatVersion 2):** clip `type:"text"` có trường `text`:
```json
{ "preset": "hl_yellow_v1",
  "content": "Anh chúc mừng sinh nhật em\nđược không ạ?",
  "font": { "family": "Be Vietnam Pro", "weight": 800, "italic": false, "source": "bundled" } }
```
- `content`: chuẩn hoá NFC khi lưu; `\n` = xuống dòng do người dùng đặt. Karaoke dùng `words` thay `content`: `[{"text":"Chúc","startFl":0,"endFl":5880000}, ...]` (mốc **tính từ đầu clip**, tăng dần, không chồng; từ không chứa dấu cách) — engine tự ghép `content`.
- `font` (tuỳ chọn; thiếu = font của preset): `source:"bundled"` chỉ cần `family` + `weight`; `source:"system"` lưu thêm `path`, `faceIndex`, `postscriptName` (lấy từ `ac_font_list_start`). Font biến thiên: `weight` đặt trục `wght`, `opsz` (tuỳ chọn) đặt trục cỡ quang học (cả shaping lẫn đường viền). Font tĩnh một độ đậm: **không** giả đậm (chủ dự án chốt 2026-12-17). Font hệ thống **không** được đóng vào gói `.acpkg` — chỉ lưu tên/tham chiếu; máy nhận thiếu font → dự phòng như trên.
- **Font không có trên máy** (mở dự án ở máy khác, hoặc bản cài thiếu font kèm app): **không lỗi**, clip vẽ bằng font đầu tiên có được trong chuỗi `[font đã chọn, font của preset, dự phòng của preset]` (cả hai preset: Texturina 700 opsz 72 → Baloo 2 700), tham chiếu font gốc **được giữ nguyên** trong tài liệu. Cảnh báo cả khi clip **không** chọn font mà font của preset bị thiếu (Texturina kèm app mà thiếu = bản cài hỏng; quy tắc "thiếu font → thay và báo", F-015 2a.7, F-074 4a). `ac_project_open` trả cảnh báo `{"code":"font_missing","clipIds":[..],"font":{font muốn dùng},"fallback":{font thực sự được dùng},"reason":"font_not_found"}`, mỗi cặp (font muốn dùng, font thay) một cảnh báo, và phát `AC_EVENT_FONT_MISSING` (object_id = project id, json như cảnh báo, bỏ `code`). `textLayout.fontFallback:true` trên từng clip.
- Migrate v1 → v2: chỉ đổi số phiên bản (v1 không thể có `text`); `minReaderVersion` vẫn 1 (engine cũ giữ `text` như trường lạ).

**Preset (design-system §13; tham số cố định trong engine, MVP chưa cho sửa):**

| Preset | Dùng cho | Thông số chính (px ở cạnh ngắn canvas = 1080, nhân `k` theo độ phân giải xuất) |
|---|---|---|
| `hl_yellow_v1` | Tiêu đề highlight | Font **Texturina** wght 700, opsz 12, cỡ **68 px** (chủ dự án chốt 2026-12-23), chuỗi dự phòng `["Texturina","Baloo 2"]` (Baloo 2 700; dùng dự phòng có báo `font_missing`); dòng 1,30 em, tối đa 2 dòng (tự tách 1 dòng dài ở ranh giới từ, ưu tiên dòng 1 ≥ dòng 2, thưởng tách sau dấu câu, cấm dòng 2 chỉ 1 từ hoặc tách sau số), chữ trắng, viền đen ngoài 0,075 em (≥ 4 px, góc tròn), bóng cứng (+4,+5), dải cọ #F9D308 mỗi dòng (đệm 0,14 em, cao 1,10 em, mép kiểu nét cọ vẽ thủ tục, gieo hạt FNV-1a 64 của `dòng NFC|chỉ số dòng|preset`: mép trên/dưới là các đoạn phẳng hơi gợn dài 60–160 px, bậc 3–8 px giữa các đoạn kèm sợi lông ngang 1–3 × 5–25 px; hai đầu là sợi lông ngang cao 1–4 px, dài 0–20 px, không vượt 0,16 em; hai dải chồng nhau 4 px quanh điểm giữa hai dòng; số liệu px theo canvas 1080, nhân k), đáy khối = mép trên khung nguồn − 42 px (kẹp đỉnh ≥ 10 % chiều cao), căn giữa theo khung nguồn. Cờ `title_too_long` khi dòng dài nhất > 972 − 2 × (0,14 + 0,16) em = **931,2 px** ở 68 px (bề rộng đo = mực chữ + 2 × viền + bóng) hoặc phải có dòng thứ 3. Không co chữ, không cắt chữ |
| `hl_sub_karaoke_v1` | Phụ đề karaoke (design-system §13.11) | Font **Texturina** wght 700, opsz 72, chuỗi dự phòng `["Texturina","Baloo 2"]` (Baloo 2 700; dùng dự phòng có báo `font_missing`); 54 px, 1 dòng, không tự xuống dòng, không co chữ, chữ trắng, từ đang nói #FAFF0B: từ i sáng từ khung đầu tiên có `startFl(i) ≤ t − clipStart` đến khi từ i+1 bắt đầu (khoảng nghỉ giữa hai từ vẫn giữ từ i), từ cuối sáng tới hết clip; không viền; bóng mờ đen 40 %, nhoè 14 px (σ ≈ 7), lệch (0, +2) px; đường cơ sở = mép dưới khung nguồn + 248 px (khung 656–1264 → đường cơ sở 1512, mực chữ ≈ 1469–1521). Cờ `caption_too_wide` khi rộng hơn 972 px (vẫn vẽ 1 dòng). Chia câu thành cụm ≤ 3 từ (§13.11.6) và mốc ẩn/giữ cụm (§13.11.7) là việc của bên tạo clip phụ đề (M3), engine vẽ mỗi clip text là một cụm |

**`textLayout`** (trong kết quả `text.add`/`text.update`, trong `ac_project_get_json("object:<id>")` của clip text, và là kết quả của `ac_text_measure`):
```json
{ "lines": ["Anh chúc mừng sinh nhật em", "được không ạ?"], "lineWidthsPx": [919.8, 452.6],
  "maxWidthPx": 931.2, "flags": [],
  "font": {"family":"Texturina","weight":700,"opsz":12,"italic":false,"source":"bundled"}, "fontFallback": false }
```
Số đo ở canvas tham chiếu 1080 (không phụ thuộc độ phân giải preview/xuất — xuống dòng giống hệt nhau ở mọi kích thước).

**Hàm C mới:**
- `ac_text_measure(engine, text_json, &out_json)` — đồng bộ, nhanh (đo bằng shaping, không raster): dùng khi người dùng đang gõ để hiện cảnh báo "Chữ tiêu đề dài — nên rút gọn" trước khi gửi lệnh. Lỗi đầu vào → `AC_ERR_INVALID_ARGUMENT` với mã như `text.add`.
- `ac_font_list_start(engine, flags, &task)` — task; `flags = AC_FONT_LIST_SYSTEM` (1) để kèm font của máy; thêm `AC_FONT_LIST_RESCAN` (2) để quét lại thư mục font (file không đổi thì không đọc lại; đo bản release: lần đầu ~0,2 s, quét lại ~0,1 s với 209 họ). Kết quả: `{"families":[{"family","source":"bundled|system","supportsVietnamese","weights":[..],"faces":[{"path","faceIndex","style","postscriptName","weight","italic","supportsVietnamese","axes":[{"tag","min","default","max"}],"weightRange":[lo,hi]}]}]}`. `supportsVietnamese` = cmap có đủ 186 chữ cái tiếng Việt (a–z, A–Z, đ/Đ, mọi nguyên âm có dấu). Bundled: 16 họ (Anton, Baloo 2, Be Vietnam Pro, Dancing Script, Lexend, Lobster, Lora, Merriweather, Montserrat, Nunito, Oswald, Patrick Hand, Paytone One, Playfair Display, Roboto, Texturina). System: Windows quét `%WINDIR%\Fonts` + `%LOCALAPPDATA%\Microsoft\Windows\Fonts` (quét ở lần gọi đầu, các lần sau dùng danh sách đệm trừ khi có `RESCAN`); kiểu chữ hẹp/rộng tách thành họ riêng (`Arial Narrow`, `Bodoni MT Condensed`); macOS quét thư mục font (TODO CoreText); iOS/Android: chưa (TODO). FE nên hiện font `supportsVietnamese:false` ở nhóm riêng hoặc ẩn.
- `ac_engine_config.resources_dir` (trường mới cuối struct): thư mục chứa `fonts/<họ>/*.ttf`. NULL/rỗng = `<thư mục DLL engine>/resources`. **Việc của app/plugin:** chép `engine/assets/fonts/` thành `resources/fonts/` cạnh `autocut_engine.dll` (build engine đã tự chép vào `build/<preset>/bin/resources/fonts`; `cmake --install` cài vào `bin/resources/fonts`); macOS/iOS: đưa vào bundle và truyền đường dẫn qua `resources_dir`. Giữ nguyên các tệp `OFL.txt`.

**Vẽ:** engine shaping bằng HarfBuzz, raster trên CPU (tất định: cùng chữ + font + kích thước → cùng điểm ảnh), tải ảnh RGBA lên GPU và vẽ 1:1 lên lưới điểm ảnh đầu ra, **sau** mọi lớp hình (thứ tự track text). Preview (mọi output, kể cả `CPU_RGBA`) và export dùng cùng đường này → điểm ảnh đặc của chữ trùng khít (test `TextLayerMatchesCpuRenderAndKaraokeSwitchesOnFrames`). Ảnh chữ được cache theo clip; chỉ dựng lại khi chữ/font/kích thước/khung nguồn/từ karaoke đổi. Khung nguồn để neo = clip track chính ở thời điểm đó (sau crop/transform); không có → khung 16:9 vừa ngang giữa canvas.

**Chưa làm:** sửa thông số style theo từng clip (màu, viền, bóng, nền của F-015 mục 3–6 ngoài 2 preset), vị trí/xoay tự do (F-015 mục 7), font dự phòng theo từng ký tự (emoji), phụ đề nhiều dòng, chia lại `words` khi `clip.split`/`clip.trim` clip karaoke (hiện giữ mốc theo đầu clip), CoreText/Android liệt kê font.

### 6.5 Điểm âm lượng và loại cảnh (F-071, ABI 0.14)

**Dữ liệu** `clip.audio.volumeKeyframes`; thiếu = không có (dự án không dùng thì JSON y hệt trước 0.14):
```json
{ "enabled": true,
  "points": [ { "id": "k1", "srcFl": 0, "gain": 0.7, "curve": "smooth", "origin": "auto" },
              { "id": "k2", "srcFl": 7056000000, "gain": 0.3, "curve": "smooth", "origin": "user", "autoFl": 7056000000 } ],
  "auto": { "mode": "voice", "levels": { "speech": 0.2, "broll": 1.0 }, "signature": "…",
            "span": { "fromFl": 0, "toFl": 28224000000, "srcFl": 0, "num": 10, "den": 10 } } }
```
- `srcFl` là thời gian nguồn (clip lặp: vị trí trên trục trải dài). JSON trả cho app (`project`, `track:`, `object:`) có thêm `timelineFl` và `inside` cho từng điểm. `id` chỉ duy nhất trong một clip.
- `gain` 0–2, nhân sau âm lượng clip. `curve` là đoạn từ điểm này tới điểm sau: `smooth` (`3u²−2u³`) hoặc `linear`. Trước điểm đầu và sau điểm cuối giữ giá trị gần nhất. Tính từng mẫu, preview và export chung một đường.
- Điểm ngoài clip vẫn được giữ và vẫn tạo hình đường. Split: hai nửa cùng giữ đủ danh sách. Tách tiếng: điểm theo clip âm thanh. `music.replace`: điểm giữ vị trí trên timeline.
- `auto.span` do engine dùng để biết điểm đã cũ hay chưa; app không cần đọc.

| Lệnh | Tham số → kết quả | Quy tắc |
|---|---|---|
| `clip.volume_kf.add` | `clipId, timelineFl, gain?, curve?` → `pointId, timelineFl, gain` | Thiếu `gain` = giá trị đường tại đó. Đã có điểm cách ≤ 1 khung: sửa điểm đó. Thời gian kẹp vào clip |
| `clip.volume_kf.update` | `clipId, pointId, gain?, timelineFl?, curve?` → như trên | Không vượt điểm kề (chừa 1 khung). Kéo: dùng giao dịch gộp |
| `clip.volume_kf.delete` | `clipId, pointIds[]` → `count` | Xoá điểm cuối cùng = bỏ hẳn `volumeKeyframes` |
| `clip.volume_kf.clear` | `clipIds[]` → `count, skipped` | |
| `clip.volume_kf.set_enabled` | `clipIds[], enabled` → `count, skipped` | |
| `scene.set_kind` | `startFl, endFl, kind` → `count` (số clip đổi) | `speech, broll, timelapse, teaser, montage, magic, film`; đè phần chồng |
| `scene.clear_kind` | `startFl, endFl` → `count` | |
| `music.auto_volume.apply` | §14.3 | |

Sửa điểm `auto` → thành `user`, `autoFl` = `srcFl` ban đầu. Lỗi: `no_audio`, `point_not_found` (`AC_ERR_NOT_FOUND`), `bad_gain`, `no_keyframes` (`AC_ERR_INVALID_STATE`, khi không clip nào có điểm), `bad_kind`, `bad_range`, `no_main_clip`.

Loại cảnh đặt tay nằm ở clip track chính, theo thời gian nguồn (ảnh: tính từ đầu clip): `clip.sceneKinds: [{srcInFl, srcOutFl, kind}]`.

### 6.15 Trích tiếng thành tệp — F-058 (ABI 0.11, 2026-12-25)
`ac_audio_extract_start(engine, params_json, out_task)`; `params`: `{"locator","startFl","endFl","fadeInFl":0,"fadeOutFl":0,"outPath"}`, thời gian nguồn, `outPath` **không có đuôi**.
Kết quả: `{"path","durationFl","sampleRate","channels","bytes","fingerprint","codec"}`. `durationFl` và `fingerprint` bằng đúng số `ac_media_probe_start` trả cho tệp đó.
- Luồng tiếng mặc định của tệp (cùng luồng preview phát), 1x, không áp gì của dự án; giữ sample rate và số kênh.
- **Định dạng: FLAC trong MP4, đuôi `.m4a`.** Bản FFmpeg của app có bộ mã hoá FLAC nhưng không có bộ ghi lẫn bộ đọc tệp `.flac` trần, nên tệp `.flac` sẽ không mở lại được trong chính app. Không có bộ mã hoá thì ghi `.wav`.
- Nguồn 8/16-bit → 16-bit, nguồn 24-bit → 24-bit: từng mẫu y hệt. Bộ giải mã trả số thực hoặc 32-bit (AAC, MP3, Opus…) → làm tròn về 24-bit; mẫu vượt 0 dBFS bị cắt ở 0 dBFS.
- Đoạn 1,0 s–60 phút, fade 0–5,0 s (tổng fade dài hơn đoạn thì co theo tỉ lệ). Quá cuối nguồn thì lấy tới hết; phần có tiếng dưới khoảng 1 s → `bad_range`.
- Nhảy thẳng tới đoạn cần, mép đúng tới mẫu với nguồn có mốc thời gian chính xác. Có tiến độ, huỷ được. Ghi ra `<path>.part` rồi mới đổi tên; huỷ hoặc lỗi thì xoá.
- Lỗi trả ngay: `bad_params`, `bad_range` (`AC_ERR_INVALID_ARGUMENT`); không kèm FFmpeg → `AC_ERR_NOT_IMPLEMENTED`. Lỗi của task (`json.message`): `no_audio` (`AC_ERR_INVALID_STATE`), `bad_range`, `target_exists` (`AC_ERR_INVALID_ARGUMENT`; không bao giờ ghi đè), `media_not_found` (`AC_ERR_NOT_FOUND`), `disk_full` (`AC_ERR_DISK_FULL`), `io_error`, `bad_media`, `cancelled`.
- Số đo (bản release; nguồn 4 giờ AAC 48 kHz stereo kèm video, MP4 và MKV như nhau): 5 phút đầu 2,2–2,4 s; 5 phút cuối 2,2–2,3 s; 30 giây cuối 0,25–0,4 s. Khi CPU đang bận 100% vì việc khác: 5 phút mất 9–11 s. Tệp ra khoảng 6,5 MB mỗi phút.

## 7. Task: kết quả theo loại (DRAFT)

### 7.1 `ac_media_probe_start` → `TASK_COMPLETED.json`
```json
{
  "locator": "D:/Videos/a.mkv",
  "fingerprint": "xxh3:9f2c…",
  "container": "matroska",
  "durationFl": 10160640000000,
  "video": { "codec": "h264", "width": 1920, "height": 1080, "rotation": 0, "fps": { "num": 60, "den": 1 }, "vfr": false, "hdr": false, "hwDecodable": true },
  "audio": { "codec": "aac", "channels": 2, "sampleRate": 48000, "streamCount": 2 },
  "image": null,
  "warnings": ["multiple_audio_streams_using_first"]
}
```
Lỗi: `TASK_FAILED.error` ∈ {`UNSUPPORTED_FORMAT`, `CORRUPT_FILE`, `DRM_PROTECTED`, `NOT_FOUND`, `IO`}.

**Đã cài đặt (BE-2, 2026-12-09)** — hành vi chi tiết:
- `locator` là đường dẫn file UTF-8 (chấp nhận tiền tố `file:///`). Locator nền tảng (`content://`, `ph://`…) **chưa hỗ trợ** → `TASK_FAILED` `NOT_FOUND`. Thư mục / file không tồn tại → `NOT_FOUND`.
- Gọi `ac_media_probe_start` với `locator` NULL/rỗng hoặc `out_task` NULL → `AC_ERR_INVALID_ARGUMENT` ngay (không tạo task). Engine build **không kèm FFmpeg** (`ffmpegFlavor:"none"`) → trả ngay `AC_ERR_NOT_IMPLEMENTED`. Mọi lỗi khác về file đi qua `TASK_FAILED` (`json.message` là lý do, tiếng Anh).
- Phân loại lỗi: header trông giống container đã biết nhưng không mở được (ví dụ MP4 bị cắt mất `moov`) hoặc file rỗng → `CORRUPT_FILE`; không nhận ra định dạng / không có luồng video-audio / codec không có decoder → `UNSUPPORTED_FORMAT`; luồng mã hoá (`encv`/`enca`, CENC) → `DRM_PROTECTED`; không đọc được (quyền) → `IO`. Media không phải ảnh mà không có thời lượng → `CORRUPT_FILE`.
- `container` = tên demuxer FFmpeg (`"mov,mp4,m4a,3gp,3g2,mj2"`, `"matroska,webm"`, `"wav"`…). Chọn luồng "tốt nhất" của FFmpeg; bỏ qua ảnh bìa (attached picture).
- `video.fps` = `avg_frame_rate` (thiếu thì `r_frame_rate`; thiếu cả hai → 30/1 + cảnh báo `fps_unknown_assumed_30`). `vfr` = hai tỉ lệ đó lệch > 1 % (heuristic, chưa quét timestamp). `hdr` = transfer PQ/HLG. `rotation` ∈ {0, 90, 180, 270} từ display matrix — số độ **theo chiều kim đồng hồ** cần xoay khung để hiển thị đúng (ffmpeg `-display_rotation 90` ngược chiều → `270`). `hwDecodable` = decoder có cấu hình phần cứng của nền tảng (D3D11VA / VideoToolbox / MediaCodec), 4:2:0, ≤ 10 bit (H.264 chỉ 8 bit) và tạo được thiết bị.
- Ảnh (demuxer `image2`/`*_pipe`: PNG/JPEG/WebP): `video:null`, `audio:null`, `durationFl:0`, `image:{codec,width,height,rotation}` — đúng dạng `media.add` nhận.
- `warnings` có thể có: `multiple_audio_streams_using_first`, `video_codec_unsupported_ignored`, `audio_codec_unsupported_ignored` (file vẫn nhập được bằng luồng còn lại), `fps_unknown_assumed_30`.
- `fingerprint` = `"xxh3:"` + XXH3-128 của (kích thước file, `durationFl`, 1 MiB đầu, 1 MiB cuối) — không băm cả file (overview "Vân tay media"). Cùng file → cùng vân tay → `media.add` trả media có sẵn.
- **Luồng nhập (F-002):** FE gửi nguyên `TASK_COMPLETED.json` làm `probe` của `media.add` (cùng `locator`). Trạng thái online/offline của media trong dự án mở vẫn do `MEDIA_STATUS` (kiểm tra file tồn tại, §6.6); chưa probe lại / so vân tay lúc mở dự án.
- Số đo (i5-1135G7, Debug): probe file mẫu 0.6–4.5 ms; xem báo cáo BE-2 cho decode SW/HW.

### 7.2 Export
Cài đặt (`settings_json` của `ac_export_estimate` / `ac_export_start`) — DRAFT, **đổi ở 0.2**:
```json
{
  "shortSide": 1080,
  "fps": { "num": 30, "den": 1 },
  "videoCodec": "h264",
  "encoder": "system",
  "encoderPreset": "balanced",
  "quality": "recommended",
  "allowFallback": true,
  "audio": { "codec": "aac", "sampleRate": 48000, "channels": 2 }
}
```
| Trường | Giá trị | Mặc định | Ý nghĩa |
|---|---|---|---|
| `videoCodec` | `h264` \| `hevc` | `h264` | Codec đầu ra |
| `encoder` (**mới**) | `system` \| `x264` \| `x265` | `system` | `system` = bộ mã hoá phần cứng/hệ điều hành (VideoToolbox / MediaCodec / Media Foundation…). `x264` chỉ với `h264`, `x265` chỉ với `hevc`; chỉ có trong flavor `gpl` (ADR-002) |
| `encoderPreset` (**mới**) | `fast` \| `balanced` \| `best` | `balanced` | Đánh đổi tốc độ ↔ chất lượng. x264: `veryfast`/`medium`/`slow`; x265: `fast`/`medium`/`slow`; system: thuộc tính "chất lượng vs tốc độ" của encoder HĐH nếu có (MF `CODECAPI_AVEncCommonQualityVsSpeed`, VideoToolbox `PrioritizeEncodingSpeedOverQuality`), MediaCodec có thể bỏ qua |
| `quality` | `low` \| `recommended` \| `high` | `recommended` | system: bitrate mục tiêu (VBR); x264/x265: CRF + trần VBV. Bảng số chốt sau S1 |
| `allowFallback` (**mới**) | bool | `true` | Encoder `system` lỗi khởi tạo/giữa chừng → tự chuyển x264 (`gpl`) hoặc OpenH264 (`lgpl`). `false` → task thất bại `AC_ERR_ENCODER`. **Đã chốt 2026-12-07:** mặc định `true` nhưng **không bao giờ chuyển im lặng** — xem "Báo chuyển encoder" dưới đây |
| `rangeFl` (**mới 2026-12-23**) | `[đầu, cuối]` | cả timeline | Chỉ xuất đoạn này, đúng khung (cả ước tính) |
| `document` (**mới 2026-12-23**) | JSON của `get_json("project")` | trạng thái hiện tại | Chỉ `ac_export_start`: xuất tài liệu này thay cho trạng thái đang sửa — cả lô clip con dùng một ảnh chụp dự án (F-074 mục 10) |

Lỗi kiểm tra cài đặt (trả ngay từ `ac_export_estimate`/`ac_export_start`): `AC_ERR_INVALID_ARGUMENT` + `ac_last_error_message` = `"encoder_codec_mismatch"` (ví dụ `x265` với `h264`); `AC_ERR_UNSUPPORTED_ON_DEVICE` + `"encoder_not_in_build"` (flavor `lgpl`) hoặc `"desktop_only"` (x265 trên mobile).

Kết quả `ac_export_estimate`:
```json
{ "supported": true, "reason": null, "estimatedBytes": 123456789, "width": 1920, "height": 1080,
  "encoder": "x264", "rateControl": "crf_capped", "estimateConfidence": "medium", "relativeSpeed": "slow" }
```
`estimateConfidence`: `high` (bitrate cố định) / `medium` (CRF có trần VBV). `relativeSpeed`: gợi ý cho UI hiện cảnh báo "chậm hơn" — thời gian thực tế xem `eta_ms` lúc chạy.

Kết quả `TASK_COMPLETED` của export:
```json
{ "path": "...", "bytes": 123, "durationFl": 0, "elapsedMs": 0,
  "encoder": { "requested": "system", "used": "h264_mediacodec", "fallback": false } }
```
**Báo chuyển encoder (0.5 — Đã chốt 2026-12-07, khớp F-023):** encoder phần cứng lỗi → tự chuyển encoder phần mềm nhưng **phải báo rõ cho người dùng**. Engine cung cấp hai nguồn, FE dùng cả hai:
1. **Sự kiện tức thời** `AC_EVENT_EXPORT_ENCODER_FALLBACK = 53` — phát **một lần cho mỗi file đầu ra**, ngay lúc chuyển. Với `ac_export_start`: `task_id` = task; với job (§16): `task_id = 0`, `object_id` = jobId. `error` = lỗi gốc (thường `AC_ERR_ENCODER`). `json`:
   ```json
   { "itemId": null, "requested": "system", "failed": "h264_mediacodec", "used": "x264",
     "stage": "runtime", "reasonCode": "encode_error", "restartedFromFl": 0 }
   ```
   `stage`: `init` (lỗi khi mở encoder — chưa mất gì) / `runtime` (lỗi giữa chừng → **làm lại file từ đầu** vì SPS/PPS đổi; với job: làm lại item đó từ đầu, `restarts`+1). `reasonCode`: `init_failed` \| `session_invalid` \| `encode_error` \| `unsupported_params` \| `resource_limit`. FE hiện ngay thông báo kiểu "Bộ mã hoá phần cứng lỗi — đã chuyển sang bộ mã hoá phần mềm (chậm hơn)"; `progress` có thể tụt về 0 khi `stage:"runtime"` (ETA tính lại).
2. **Trường kết quả** (để báo lại ở màn tổng kết, kể cả khi FE lỡ sự kiện — ví dụ app khởi động lại giữa job): `encoder` trong `TASK_COMPLETED` / `items[].result`:
   ```json
   "encoder": { "requested": "system", "used": "x264", "fallback": true,
                "failed": "h264_mediacodec", "fallbackStage": "runtime", "fallbackReason": "encode_error" }
   ```
   Khi `fallback:false` không có `failed/fallbackStage/fallbackReason`. Job còn có tổng `encoderFallbackItems` (§16.4) và `ac_job_status.items_fallback` cho thông báo của plugin native.
- Trong một job, sau lần chuyển đầu engine **dùng luôn encoder phần mềm cho các item còn lại** của job (tránh lỗi lặp lại và làm lại nhiều lần); mỗi item vẫn được đánh dấu `fallback:true` và có sự kiện riêng.
- `allowFallback:false` → không chuyển, task/item thất bại `AC_ERR_ENCODER` (dành cho Tester/đo hiệu năng).

- Tiến độ: `progress` 0–1, `eta_ms` (sau 5% — F-023), `json` `{"frame":1234,"frames":1800}`.
- Huỷ: `ac_task_cancel` → dừng ≤ 2 s, xoá file tạm → `TASK_CANCELLED` (x264/x265 kiểm tra huỷ giữa các khung, như encoder HĐH).
- Chỉ tiêu F-023 (60 s ≤ 60 s) áp cho `encoder:"system"`; x264/x265 chậm hơn — BA chốt chỉ tiêu riêng.
- (**0.4**) `ac_export_start` giữ nguyên (một file, không bền vững qua kill, dừng khi app vào nền không có grant). **Trên mobile và cho xuất hàng loạt, FE dùng hàng đợi job §16** (khôi phục được, chạy nền).

**Đã cài đặt (BE-8, 2026-12-10, Windows + FFmpeg LGPL)** — hành vi chi tiết:
- **Đường xử lý:** tài liệu chụp tại lúc gọi `ac_export_start` (sửa tiếp không ảnh hưởng file đang xuất) → mỗi khung dựng offscreen bằng **cùng renderer với preview** (D3D11, `TimelineRenderer`) → **GPU chuyển sang NV12** BT.709 dải hẹp (shader: mặt Y R8 + mặt UV R8G8 trung bình 2×2) → đọc ngược hai mặt → encoder video; audio do **mixer BE-7** (âm lượng, tắt tiếng, limiter) → AAC LC 48 kHz stereo 192 kbps → mux MP4 (`movflags +faststart`; đuôi `.mov` → MOV). Ghi vào `<output>.part`, xong thì đổi tên (ghi đè file trùng tên — FE tự chọn tên `_v2`); huỷ/lỗi → xoá `.part`. Media được phân giải đường dẫn ngay lúc gọi: đóng project khi đang xuất không làm hỏng task.
- **Kích thước:** cạnh ngắn = `shortSide` (144–2160), cạnh dài theo tỉ lệ canvas, cả hai làm tròn số chẵn. `fps` 1–120 (mặc định 30); số khung = `ceil(thời lượng × fps)`. GOP 2 s, không B-frame (encoder HĐH), H.264 High.
- **Encoder `system` trên Windows** = Media Foundation `h264_mf`/`hevc_mf` với `hw_encoding=1` (Quick Sync/NVENC/AMF qua MFT phần cứng), VBR không ràng buộc (`u_vbr`), kịch bản `archive`; `encoderPreset` → `CODECAPI_AVEncCommonQualityVsSpeed` 33/66/100. Bitrate (`quality` → H.264 1080p30): `low` 6, `recommended` 10, `high` 16 Mbps; HEVC × 0,65; tỉ lệ theo (số điểm ảnh)^0,85 × (fps/30)^0,6, tối thiểu 0,3 Mbps. x264/x265 (chỉ build GPL): CRF 26/21/18 (x265 +2), trần VBV 1,5 × bitrate bảng, preset như bảng trên.
- **Chuyển encoder (fallback):** thứ tự thử = encoder yêu cầu → `libx264`/`libx265` (nếu build GPL có) → với H.264 trên Windows: **MFT phần mềm của Windows** (`h264_mf` không `hw_encoding`, nhãn `"h264_mf_software"`) — đây là encoder phần mềm của flavor LGPL thay cho OpenH264 (chưa có trong bản FFmpeg). HEVC trên LGPL không có encoder phần mềm → `system` HEVC lỗi = task thất bại `AC_ERR_ENCODER`. Lỗi lúc mở → `stage:"init"`, `reasonCode:"init_failed"`; lỗi khi đang mã hoá (gửi khung/nhận gói/flush) → `stage:"runtime"`, `reasonCode:"encode_error"`, **làm lại file từ đầu** (`progress` về 0, `restartedFromFl:0`). Sự kiện `EXPORT_ENCODER_FALLBACK` phát **một lần** cho mỗi file (`error = AC_ERR_ENCODER`, `json` có thêm `message` = lỗi gốc, tiếng Anh). Kết quả `TASK_COMPLETED` có `encoder.{requested,used,fallback,failed,fallbackStage,fallbackReason}` như trên.
- **Kết quả `TASK_COMPLETED`** thêm `frames`, `width`, `height`. `used` = tên encoder FFmpeg (`h264_mf`, `hevc_mf`, `h264_mf_software`, `x264`, `x265`).
- **Lỗi:** `ac_export_start` trả ngay: `INVALID_ARGUMENT` (cài đặt sai — `ac_last_error_message` chứa lý do máy đọc được: `encoder_codec_mismatch`, `bad_settings: <trường>`), `UNSUPPORTED_ON_DEVICE` (`encoder_not_in_build`, `desktop_only`, `codec_unavailable`), `INVALID_STATE` (timeline rỗng), `BUSY` (đang có export khác). Trong task: `TASK_FAILED` với `GPU` (không tạo được D3D11), `ENCODER` (hết encoder để thử / `allowFallback:false`), `IO`/`DISK_FULL` (ghi file). Media offline: khung đó vẽ đen/thiếu lớp và không có tiếng (chưa báo lỗi riêng — FE nên chặn xuất khi còn media offline, F-001).
- **Tiến độ/huỷ:** `TASK_PROGRESS` ~10 lần/s, `json {"frame","frames"}`, `eta_ms` từ 5 %. Huỷ kiểm tra mỗi khung và giữa các bước khởi tạo (tạo device, mở encoder) — đo < 2 s trong test. Kết quả có thêm `stagesMs` (`render`, `nv12Readback`, `encode`, `audio`) để chẩn đoán hiệu năng (không phải hợp đồng ổn định).
- **`ac_export_estimate`:** như trên, thêm `frames`, `durationFl`, `videoBitrate`. `estimatedBytes` = (bitrate video [× 0,7 với CRF] + 192 kbps) × thời lượng × 1,01. Có trên mọi build có FFmpeg; `ac_export_start` ngoài Windows → `NOT_IMPLEMENTED`.
- **Số đo** (i5-1135G7 / Iris Xe, Release, nguồn H.264 1080p30 5 s, xuất 1080p, thời gian gồm ~0,5–1 s khởi tạo device + encoder): H.264 `h264_mf` HW `fast` 1,67× thời gian thực (50 khung/s), `balanced` 1,99× (60 khung/s), 6,5 MB; HEVC `hevc_mf` HW `balanced` 0,86× (26 khung/s, máy đang bận), 4,3 MB. Mỗi khung H.264: dựng ~4,6 ms, GPU→NV12 + đọc ngược ~3,7 ms, mã hoá ~3,8 ms. Trước khi chuyển NV12 sang GPU (swscale CPU) chỉ đạt 0,25–0,5×. F-023 (60 s ≤ 60 s) đạt với H.264; HEVC cần đo lại trên máy sạch (BE-9). Khung xuất so với nguồn: sai khác trung bình < 6/255 (test).
- **Chưa có:** `ac_export_job_*` (hàng đợi job §16), đưa texture D3D11 thẳng vào MFT (zero-copy, không đọc ngược) và chạy song song dựng/mã hoá (BE-9), giới hạn `maxShortSide`/`maxFpsAt` trong capabilities, VideoToolbox/MediaCodec.

### 7.3 Thumbnail
Mỗi ảnh một `AC_EVENT_THUMBNAIL_READY` (buffer RGBA/BGRA, `json` có `width,height,stride,time`), cuối cùng `TASK_COMPLETED`. FE dựng `ui.Image` bằng `decodeImageFromPixels`.

**Đã cài đặt (BE-5, 2026-12-10):**
- Kiểm tra đồng bộ (`AC_ERR_INVALID_ARGUMENT`, không tạo task): `struct_size` ≥ bản hiện tại, `locator` khác rỗng, `time_count` 0…100000 (`times` khác NULL khi > 0), `max_width`/`max_height` 1…4096, `pixel_format` RGBA8/BGRA8. Engine không kèm FFmpeg → `AC_ERR_NOT_IMPLEMENTED` ngay. `times` được chép trong lúc gọi.
- Ảnh trả về theo **thứ tự thời gian tăng dần**; `value_i64` = vị trí trong `times` của request. `json`: `width,height,stride` (= width × 4), `time` (flicks — thời điểm của **khung thật sự được hiển thị**), `fromCache`. `TASK_COMPLETED.json` = `{"produced":n,"cacheHits":k}`; có `TASK_PROGRESS`.
- `accurate:0`: khung keyframe ≤ thời điểm (chỉ mục keyframe từ container, MKV/FLV quét gói rồi lưu cache `index.bin`); nhiều thời điểm chung một keyframe chỉ giải mã một lần. `accurate:1`: khung có thời điểm ≤ t gần nhất (khung "phủ" t); các thời điểm tăng dần trong cùng GOP được giải mã tiếp, không seek lại; quá cuối file → khung cuối. Ảnh tĩnh luôn trả khung duy nhất.
- Ảnh vừa khung `max_width × max_height`, giữ tỉ lệ (tính cả SAR), **không phóng to**, đã xoay theo `rotation` (khi xoay 90/270 thì khung áp dụng sau xoay). Decode **phần mềm** (khổ nhỏ, seek nhiều — nhanh hơn HW theo số đo BE-2).
- Lỗi qua `TASK_FAILED`: không có video (file chỉ audio) → `UNSUPPORTED_FORMAT`, không tồn tại → `NOT_FOUND`, giải mã hỏng → `DECODER`.
- Cache đĩa: `<cache_dir>/media/<vân tay>/thumbs/<maxW>x<maxH>_<rgba|bgra>/{k|a}<flicks>.thz` (header 24 byte + deflate mức 1 — bản LGPL không có encoder JPEG). Cùng request lần sau đọc từ cache.

## 8. Waveform (DRAFT — ADR-008)
- `ac_waveform_open(locator)` → handle; nếu chưa có cache, engine tạo ở nền; `AC_EVENT_WAVEFORM_UPDATED` báo ô (tile) mới.
- `ac_waveform_get_info` → số mức, mẫu/bucket (64 × 4^k @48 kHz).
- `ac_waveform_prioritize(start,end)` khi timeline cuộn tới vùng mới.
- `ac_waveform_read(level, first, count, peaks, ready)` — leaf call, FE cấp buffer.

**Đã cài đặt (BE-5, 2026-12-10):**
- `ac_waveform_open` **chặn ngắn** (mở header media + tính vân tay, vài ms với file cục bộ) rồi trả handle; tạo dữ liệu ở nền (task nội bộ, không phát sự kiện `TASK_*`). Không có luồng audio giải mã được → `AC_ERR_UNSUPPORTED_FORMAT` (`no_audio_stream`); không tồn tại → `NOT_FOUND`; không kèm FFmpeg → `NOT_IMPLEMENTED`.
- Mọi handle mở trên **cùng vân tay** dùng chung một dữ liệu; đóng handle cuối → việc tạo dừng ở ô kế tiếp (phần đã xong vẫn trong cache, lần mở sau tạo tiếp). Handle vẫn đọc được sau `ac_engine_destroy` (chỉ không tạo thêm); vẫn phải `ac_waveform_close`.
- Tín hiệu: luồng audio "tốt nhất", resample 48 kHz, mono = trung bình các kênh. Mức 0 = 64 mẫu/bucket (`peak` + `rms`, `rms` chưa có hàm đọc — dành cho F-037), 8 mức (0…7), mức k = 64 × 4^k mẫu, `peak` mức k = max 4 con. `bucket_count_level0 = ceil(ceil(duration × 48000) / 64)`; số bucket mức k = `ceil(count0 / 4^k)`.
- `ac_waveform_get_info`: `struct_size` ≥ bản hiện tại; `ready_fraction` = tỉ lệ ô (8192 bucket mức 0 ≈ 10,9 s) đã xong.
- `ac_waveform_read`: `level` 0…7, `first ≥ 0`, `count ≥ 0`, **`first + count` ≤ số bucket của mức** — ngoài phạm vi → `AC_ERR_INVALID_ARGUMENT` (không ghi gì). Bucket mức k "ready" khi mọi ô mức 0 nó phủ đã xong; chưa xong → `peak` 0, `ready` 0.
- `ac_waveform_prioritize(start, end)`: các ô trong [start, end) (flicks nguồn) được tạo trước, sau đó quét tuần tự tiếp; `end ≤ start` xoá ưu tiên.
- `AC_EVENT_WAVEFORM_UPDATED.json` = `{"fingerprint","locator","level":0,"tiles":[chỉ số ô mức 0],"readyFraction"}`, gộp ≤ 10 sự kiện/s. `fingerprint` trùng với vân tay của probe (§7.1).
- Cache `<cache_dir>/media/<vân tay>/waveform.acwf`: header 64 byte + bảng ô + `peak`/`rms` mức 0 (u16 LE); ghi dữ liệu ô rồi mới đánh dấu ô hợp lệ → huỷ/tắt giữa chừng vẫn dùng được phần đã có; khác bố cục/thời lượng → tạo lại.
- **Cache manager:** khoá theo vân tay, LRU theo dấu "dùng lần cuối" của từng mục media, hạn mức `cache_quota_bytes` (0 = mặc định 20 GB máy tính / 4 GB mobile), không xoá mục đang dùng (waveform đang mở, task thumbnail đang chạy); khởi động engine dọn `tmp/` và áp hạn mức ở nền; áp lại khi một waveform tạo xong. Chưa có hàm C xem dung lượng/dọn cache (F-056 mục 8 — đề xuất thêm khi FE cần).
- FE tự áp âm lượng/tắt tiếng/trim/tốc độ/vùng khi vẽ (design-system §12).

## 9. Phác thảo M2/M3 (SKETCH)

| Nhóm | Hàm | Tính năng | Ghi chú |
|---|---|---|---|
| Biên từ | `ac_audio_find_word_bounds_start(project, clipId, t, params)` | F-054 | Ưu tiên INTERACTIVE, mục tiêu ≤ 300 ms; kết quả ở thời gian nguồn; FE tạo vùng bằng `region.add` |
| Nghe thử | `ac_preview_play_range(start, end, return_to, mute)` | F-016, F-051 mục 6 | **Đã cài đặt (0.10)** — §5.3. Nghe bản gốc (`bypass`) chưa có |
| Âm thay thế | `ac_sound_import`, (sau) `ac_sound_list/delete` | F-051 4a | Sao chép vào app data, 0,05–2,0 s |
| Mô hình AI | `ac_model_verify(locator, manifest)` | F-036, F-056 | **Mô hình đóng gói sẵn trong app** (không tải). Dart/plugin định vị file trong gói và gọi lúc khởi động/khi cần: locator là đường dẫn tuyệt đối (Windows/macOS/iOS) hoặc `fd:<fd>?offset=<o>&length=<n>` (Android asset không nén; engine `dup` fd và mmap đoạn đó). `manifest_json` = mục tương ứng trong `models/manifest.json` + `"verify":"quick"\|"full"` (`quick`: kích thước + header; `full`: SHA-256, **BLOCKING** — FE gọi từ isolate nền; dùng lần đầu sau cài/cập nhật trên Windows và ở bản QA) |
| Tách nguồn | `ac_separation_start(scope)` | F-056, F-051 4b | Engine cũng tự tách vùng "Chỉ giọng" ở nền, báo `AC_EVENT_STEM_READY` |
| ASR | `ac_asr_start`, `ac_asr_info` | F-036, F-053, F-065 | **Đã cài đặt (0.7)** — §6.9; `profanity` (0.8) — §6.10 |
| Khớp từ cấm | `ac_profanity_match(transcript, wordlist)` | F-052, F-053 | Thuần, nhanh (≤ 3 s cho 10 phút — F-053) |
| Downloader hậu kỳ | `ac_media_remux_start`, `ac_media_transcode_start` | F-062 | Downloader ở Dart (ADR-007) |
| Phụ đề | lệnh `subtitle.*`, `ac_subtitle_export_srt` (dự kiến) | F-036 | |
| Gói dự án | `ac_package_export_estimate_start`, `ac_package_export_start`, `ac_package_inspect_start`, `ac_package_import_start`, `ac_package_import_finish`, `ac_project_query_owned_media`, `ac_project_delete` | F-073 | **Đã cài đặt**: "Đầy đủ" (0.12), "Chỉ đoạn được dùng" (0.13) — §13, ADR-010 |
| Âm lượng nhạc theo cảnh | `ac_music_scene_analyze_start`, `ac_clip_sample_volume_keyframes`, lệnh §6.5 | F-071 | **Đã cài đặt** (0.14), §14 |
| Tự dựng talkshow | `ac_talkshow_analyze_start`, `ac_talkshow_default_rules`, `ac_talkshow_propose`, `ac_talkshow_window`, `ac_talkshow_overview`, lệnh `talkshow.build` | F-063 | **Đã cài đặt** (0.15), §17 |

## 10. Mã lỗi → hành vi FE (gợi ý)

| Mã | Gợi ý hiển thị (Designer quyết câu chữ) |
|---|---|
| `AC_ERR_UNSUPPORTED_FORMAT` | "định dạng không hỗ trợ" (F-002) |
| `AC_ERR_CORRUPT_FILE` | "file hỏng" |
| `AC_ERR_DRM_PROTECTED` | "file được bảo vệ" |
| `AC_ERR_MEDIA_OFFLINE` | khung "thiếu file", mở relink |
| `AC_ERR_VERSION_TOO_NEW` | "cần cập nhật app" (F-001) |
| `AC_ERR_PROJECT_LOCKED` | đưa cửa sổ đang mở lên trước (desktop) |
| `AC_ERR_DISK_FULL` | "không đủ bộ nhớ để lưu/xuất" |
| `AC_ERR_UNSUPPORTED_ON_DEVICE` | vô hiệu lựa chọn kèm lý do |
| `AC_ERR_MODEL_MISSING` | "gói app thiếu/hỏng mô hình AI — cài lại hoặc cập nhật app" (mô hình đóng gói sẵn, không tải về) |
| `AC_ERR_BUSY` | "đang xuất một video khác" |
| `AC_ERR_FILE_TOO_LARGE` (**mới 0.3**) | "nơi lưu không chứa được file lớn hơn 4 GB (ví dụ USB định dạng FAT32) — chọn nơi khác hoặc dùng 'Chỉ đoạn được dùng'" (F-073 mục 4) |
| `AC_ERR_INTERNAL` | lỗi chung + gửi log nội bộ |

## 11. Lớp bọc Dart đề xuất (Dev FE sở hữu)

```
app/lib/core/engine/
  bindings.g.dart        sinh bằng ffigen từ autocut_engine.h
  engine_api.dart        abstract class EngineApi { Future<ProbeResult> probe(...); Stream<EngineEvent> events; ... }
  ffi_engine.dart        cài đặt thật (FFI)
  fake_engine.dart       engine giả cho UI/test khi chưa có engine thật
```
- `Future` cho task (hoàn thành khi có `TASK_COMPLETED/FAILED/CANCELLED`), `Stream` cho tiến độ.
- Kiểm `ac_get_abi_version()` lúc khởi động; lệch major → báo lỗi, không chạy.

## 12. Nhật ký thay đổi

| Phiên bản | Ngày | Thay đổi |
|---|---|---|
| 0.1 | 2026-12-04 | Bản nháp đầu: nền tảng chung, M1 (dự án, probe, thumbnail, waveform, lệnh timeline, preview, export), phác thảo M2/M3 |
| 0.2 | 2026-12-04 | ABI 0.2 (chỉ thêm, không phá vỡ): export thêm `encoder` (`system`/`x264`/`x265`), `encoderPreset`, `allowFallback`; kết quả estimate thêm `encoder`, `rateControl`, `estimateConfidence`, `relativeSpeed`; kết quả export thêm `encoder{requested,used,fallback}`; capabilities thêm `build.ffmpegFlavor` và `encode.<codec>.encoders` (thay cờ `hw` phẳng — FE cập nhật cách đọc); `ac_model_verify` nhận locator (gồm `fd:` cho asset Android) + `verify` quick/full, `AC_ERR_MODEL_MISSING` đổi nghĩa thành "gói app thiếu/hỏng mô hình". Không thêm mã lỗi mới. Lỗi "trình tải lỗi thời" của downloader nằm ở tầng Dart (ADR-007), không qua engine |
| 0.5 (cài đặt BE-6, spike S2 Windows) | 2026-12-10 | Không đổi ABI/chữ ký. **Đã cài đặt** preview trên Windows (D3D11) theo §5.1: seek/step dựng khung, output DXGI shared (vòng 3 texture, handle kiểu cũ) và CPU RGBA, acquire/release, read_pixels (mọi output), stats. Hướng dẫn plugin Windows §5.2. **Hành vi cần FE biết:** `play`/`set_rate` vẫn `NOT_IMPLEMENTED` (BE-7); `get_state` = `PAUSED`; `pause` = OK; chưa tự dựng lại khi tài liệu đổi (FE gọi lại `seek`); đóng project trước preview → preview vô hiệu (`INVALID_STATE`) thay vì lỗi bộ nhớ; nền tảng khác → `NOT_IMPLEMENTED` |
| 0.5 (cài đặt BE-7) | 2026-12-10 | Không đổi ABI/chữ ký. **Đã cài đặt** `play`, `pause`, `set_rate` (`[0,25; 4,0]`), `get_state` thật, `AC_EVENT_PLAYBACK_STATE`, đồng hồ audio miniaudio (không có thiết bị → đồng hồ tường), SCRUB hiện keyframe trước rồi khung chính xác, audio graph M1 (âm lượng 0–400 %, tắt tiếng clip/track, trộn, limiter), `av_offset_ms` (§5.3). **Hành vi cần FE biết:** engine **tự dựng lại khung khi tài liệu đổi** — bỏ lời gọi `seek` sau mỗi lệnh sửa; `step` dừng phát; phát ở cuối → từ 0; audio ở rate ≠ 1 đổi cao độ . `autocut_engine.h` chuyển sang **chỉ ASCII** (comment tiếng Việt/ký tự đặc biệt → ASCII; `§` → `sec.`) để plugin native biên dịch được trên code page không phải UTF-8 (MSVC C4819, cp932) mà không cần `/utf-8`; CMake configure và test `AbiHeader.IsPureAscii` chặn byte > 0x7F. Chỉ đổi comment, không đổi khai báo |
| 0.5 (cài đặt BE-8) | 2026-12-10 | Không đổi ABI/chữ ký. **Đã cài đặt** `ac_export_estimate`, `ac_export_start` (Windows), `capabilities.encode`, sự kiện `EXPORT_ENCODER_FALLBACK` (§7.2 "Đã cài đặt"). **Hành vi cần FE biết:** encoder phần mềm của bản LGPL trên Windows là MFT phần mềm của Windows (`used:"h264_mf_software"`), HEVC không có phần mềm dự phòng; kết quả có thêm `frames/width/height`; estimate có thêm `frames/durationFl/videoBitrate`; lý do lỗi cài đặt nằm trong `ac_last_error_message` (dạng `"<mã>: <lý do>"`); lần đầu gọi `ac_engine_get_capabilities` chậm ~100–300 ms (thử mở encoder) — gọi ngoài luồng UI; xuất ghi đè file trùng tên |
| 0.5 (sửa BUG-001) | 2026-12-16 | Không đổi ABI/chữ ký, chỉ đổi hành vi. Nguồn audio **mono** (kể cả layout không khai báo) được đưa ra **cả hai kênh L/R ở đúng mức gốc (0 dB)** thay cho mặc định −3 dB của swresample; áp chung cho phát preview và export (cùng bộ đọc audio). Nguồn ≥ 2 kênh không đổi |
| 0.7 (F-036) | 2026-12-23 | ABI 0.7 (chỉ thêm). `ac_asr_start` có cài đặt thật (Windows, cần FFmpeg và bộ mô hình), thêm `ac_asr_info`; lệnh `captions.*`, truy vấn `captions`, `captions.srt` (§6.9). |
| 0.16 (F-062) | 2026-12-30 | ABI 0.16, không thêm hàm. **Đã cài đặt** `ac_media_remux_start`: ghép 1–2 tệp (hình, tiếng) thành MP4/M4A, không mã hoá lại; ghi `.part` rồi đổi tên, không ghi đè; kết quả `{path,bytes,durationFl,videoFl,audioFl}`; lỗi (đầu chuỗi `message`): `target_exists`, `media_not_found`, `bad_media`, `disk_full`. `ac_media_transcode_start` vẫn chưa có. |
| 0.15 (F-063) | 2026-12-26 | ABI 0.15 (chỉ thêm). **Thêm** 5 hàm `ac_talkshow_*` và lệnh `talkshow.build` (§17). Khác giao kèo `m3-talkshow-auto.md`: `cuts[].reason` có thêm `"song"`; `question`, `reason`, `notSelected` có thể là `null`; kết quả `talkshow.build` có thêm `mediaId`, `warnings`. Số đo buổi live nằm cạnh transcript, tính vào `cacheBytes` và bị xoá cùng nó. |
| 0.14 (F-071) | 2026-12-26 | ABI 0.14, không thêm hàm. **Đã cài đặt** `ac_music_scene_analyze_start` (tham số chỉ còn `mode`), `ac_clip_sample_volume_keyframes`, lệnh `clip.volume_kf.*`, `scene.*`, `music.auto_volume.apply`, truy vấn `music_volume` (§6.5, §14). Thay bản phác 0.3: bỏ `set`, `move`, `hold`, `sceneOverrides`, `timing`, `analysisRevision`. **Mới:** `ac_project_execute` có thể trả JSON kèm mã lỗi (hiện chỉ `user_points_exist` → `{"userPoints": n}`). Kho giọng nói nằm cạnh kho transcript, tính vào `cacheBytes` và bị xoá cùng nó. |
| 0.13 (F-073 đợt 2) | 2026-12-26 | ABI 0.13, không thêm hàm. **Gói "Chỉ đoạn được dùng"** (§13): ước tính `kinds.used_ranges` (`wholeMedia`), `destination.fits`/`fileTooLarge` theo loại, `partialMedia` đúng thật; xuất nhận `kind:"used_ranges"`; `inspect`, `import` trả `kind`, `partialMedia`. **Dự án:** media có `partial`, lệnh trả `clamped:"partial_media_range"` hoặc lỗi `AC_ERR_MEDIA_OFFLINE` `"partial_media_range"` (§6); thay bản nháp `storage.availableFl`. **Đổi hành vi nhỏ:** `media.add` file gốc thay cho bản một phần cùng vân tay. |
| 0.12 (F-073 đợt 1) | 2026-12-26 | ABI 0.12, không thêm hàm. **Đã cài đặt** 5 hàm `ac_package_*`, `ac_project_query_owned_media` và xoá media kho trong `ac_project_delete` cho gói loại "Đầy đủ" (§13). **Thêm trường:** ước tính `project.systemFonts`, `project.mediaBytes`; kết quả nhập `name`, `missingMedia`, `missingFonts`; `ac_project_query_owned_media.complete`; `summary.json` của dự án nhập có `lineageId`, `importedFrom`; tuỳ chọn xuất `appVersion`. **Đổi so với bản nháp:** `projectsDir` bắt buộc ở `inspect` và `import`; "Kiểm kỹ" sai lệch thì đổi tên gói thành `_HONG`, huỷ lúc đang kiểm thì giữ gói (`verified:"skipped"`); ước tính chưa có `kinds.used_ranges`. |
| 0.11 (F-018, F-055, F-058) | 2026-12-25 | ABI 0.11 (chỉ thêm). **Thêm** `ac_audio_extract_start` (§6.15); vùng nhạc `purpose`, `fadeFl`, `musicClipId` và lệnh `regions.set_music`, `regions.realign_music`, `regions.clear_music`; kết quả `widened`, `merged`, `muted`; trường `music` trong truy vấn `regions` (§6.10); lệnh `music.set_loop`, trường `clip.loop` (§6.12). **Hành vi cần FE biết:** `all: true` của `regions.*` chỉ tính vùng `word`; `srcOutFl` của clip lặp được lớn hơn thời lượng media. |
| 0.10 (F-016, F-031) | 2026-12-24 | ABI 0.10. **Đã cài đặt** `ac_preview_play_range`, **đổi chữ ký** so với bản phác thảo: `(start, end, return_to, mute)` thay `(start, end, bypass)`; DLL cũ có symbol này nhưng chỉ trả `NOT_IMPLEMENTED`, nên kiểm `ac_get_abi_version` ≥ 0.10 trước khi gọi (§5.3). **Thêm** lệnh `text.set_motion`, `text.apply_motion_to_track`, `clip.set_opacity`, `clip.set_frame`, `overlay.*`; trường `clip.motion`, `clip.opacity`, `clip.frame` (§6.14). **Đổi hành vi:** ảnh có phần trong suốt không còn viền tối/sáng ở mép. |
| 0.9 (F-018, F-020) | 2026-12-24 | ABI 0.9 (chỉ thêm). **Thêm** `ac_audition_*`, `ac_audio_inputs`, `ac_recorder_*`, `ac_recording_discard`, struct `ac_recorder_status` (§6.13); lệnh `clip.set_role`, `music.*`, `voice.add`, trường `clip.role` (§6.12); truy vấn `recordings`. **Đổi hành vi:** `ac_asr_start` không có `clipIds` nay nhận mọi clip âm thanh trừ `music` (trước đây chỉ clip tiếng đã tách). |
| 0.8 (F-051…F-054) | 2026-12-24 | ABI 0.8 (chỉ thêm). `ac_profanity_match`, `ac_audio_find_word_bounds_start` có cài đặt thật; `ac_asr_start` nhận `profanity`; lệnh `regions.*`, truy vấn `regions`; `shownText` cho phụ đề bị che (§6.10). |
| 0.8 (F-004, F-009, F-021) | 2026-12-24 | Không đổi ABI/chữ ký. **Thêm** lệnh `clip.set_speed`, `clip.fit_duration`, `clip.set_fade`, `background.set`; trường `clip.audio.fadeInFl/fadeOutFl`, `clip.background`, `clip.speedSrc`, `settings.background.color` (§6.11). **Đổi hành vi:** clip khác 1x có `keepPitch` (mặc định bật) nay giữ cao độ trong 0,5x–2x. |
| 0.6 (F-074) | 2026-12-23 | Không đổi ABI/chữ ký. **Thêm** lệnh `subclip.*`, `project.import_range`, truy vấn `subclips` (§6.8); `rangeFl`, `document` trong thiết lập xuất (§7.2); `createdAt` trong dự án mới. |
| 0.6 (BE-TEXT) | 2026-12-17 | ABI 0.6 (chỉ thêm, không phá vỡ; FE chỉ kiểm major). **Thêm:** `ac_engine_config.resources_dir` (cuối struct, `struct_size` cũ vẫn hợp lệ → mặc định `<thư mục DLL>/resources`), `ac_font_list_start` + `AC_FONT_LIST_SYSTEM`, `ac_text_measure`, sự kiện `AC_EVENT_FONT_MISSING = 14`. **Lệnh mới** `text.add`, `text.update`; clip text có trường `text`; `ac_project_get_json("object:<id>")` của clip text thêm `textLayout`; `ac_project_open` có thể trả cảnh báo `font_missing`. **Tài liệu dự án formatVersion 2** (migrate v1→v2 không đổi nội dung, `minReaderVersion` 1). Preview/export vẽ track text (trước đây bỏ qua). Mã lỗi nghiệp vụ mới: `empty_text`, `text_too_long`, `unknown_preset`, `bad_words`, `bad_text`, `not_text`. Chi tiết §6.7 Kiểu `hl_sub_karaoke_v1` theo số chốt §13.11 (đường cơ sở +248 px, bóng đen 40 %/14 px/(0,+2), từ sáng tới khi từ sau bắt đầu). Tiêu đề `hl_yellow_v1` đổi mặc định sang Texturina 700 opsz 12, 68 px, dự phòng Baloo 2 700 (2026-12-23); `font_missing` báo cả khi font của preset thiếu, `fallback` = font thực sự được dùng. |
| 0.5 (cài đặt BE-5) | 2026-12-10 | Không đổi ABI/chữ ký. **Đã cài đặt** `ac_thumbnails_start` (§7.3) và `ac_waveform_open/close/get_info/prioritize/read` (§8) + cache manager — chi tiết hành vi ở hai mục đó. Bổ sung: `THUMBNAIL_READY.json.fromCache`, kết quả task `{"produced","cacheHits"}`; `WAVEFORM_UPDATED.json` thêm `locator`, `readyFraction`; `ac_waveform_read` ngoài phạm vi → `INVALID_ARGUMENT`; `ac_waveform_open` chặn ngắn (mở header). Không kèm FFmpeg → các hàm mở/tạo trả `NOT_IMPLEMENTED`. Ghi rõ `video.rotation` (§7.1) = số độ **theo chiều kim đồng hồ** cần xoay để hiển thị đúng |
| 0.5 (cài đặt BE-2) | 2026-12-09 | Không đổi ABI/chữ ký. **Đã cài đặt** `ac_media_probe_start` (§7.1, chi tiết hành vi ngay dưới schema) khi engine build kèm FFmpeg; không kèm FFmpeg → `AC_ERR_NOT_IMPLEMENTED` ngay. Capabilities `decode` nay có giá trị thật (`{"h264":"hw","hevc":"hw","vp9":"hw","av1":"hw"}`, `"sw"` khi không có phần cứng; `{}` khi không có FFmpeg). Bổ sung vào JSON probe: `image.codec`, `image.rotation`; cảnh báo `video_codec_unsupported_ignored`, `audio_codec_unsupported_ignored`, `fps_unknown_assumed_30`. Decode SW/HW (D3D11VA) + chỉ mục keyframe là C++ nội bộ (dùng cho BE-5/BE-6), chưa có hàm C mới |
| 0.5 (cài đặt BE-11 + BE-4 bổ sung) | 2026-12-09 | Không đổi ABI/chữ ký/JSON. BE-11: lớp container `.acpkg` trong engine (C++ nội bộ, §13 ghi chú trạng thái) — **chưa nối API C**, `ac_package_*` vẫn `NOT_IMPLEMENTED`. BE-4 bổ sung: autosave/`save_now`/`close` trong giao dịch đang mở ghi tài liệu tại lúc bắt đầu giao dịch (§6.6) |
| 0.5 (cài đặt BE-4) | 2026-12-07 | Không đổi ABI/chữ ký. **Đã cài đặt** lưu/mở dự án (§6.6): `ac_project_open`, `save_now`, `set_autosave_delay`, `read_summary`, `duplicate`, `delete`; `ac_project_create` nay ghi file ngay; `ac_project_close` lưu trước khi đóng. Sự kiện `PROJECT_SAVED` (`value2_i64` = byte), `PROJECT_SAVE_FAILED`, `MEDIA_STATUS` (`json` thêm `projectId`, `resolvedPath`). **Thay đổi hợp đồng nhỏ:** (1) `ac_project_close` **lưu lỗi thì trả lỗi và giữ handle** (trước đây luôn giải phóng); (2) `media.relink` thêm `force` + kết quả `truncatedClips`, clip bị cắt có `needsReview:true`; (3) `project.set_name` cắt khoảng trắng đầu/cuối; (4) media JSON trong `get_json` có thêm `status`, `resolvedPath`; (5) `ac_project_delete` từ chối thư mục không phải dự án (`AC_ERR_NOT_FOUND`); (6) thông điệp lỗi file có mã `io_error`/`disk_full`/`project_locked`/`not_a_project`/`version_too_new`/`corrupt_file` và luôn là UTF-8; (7) **theo đề xuất Dev FE:** lệnh mới `project.set_creator`, `init_json.creatorId`, `creatorId` trong summary (F-051 4c); ghi rõ hành vi `clip.move`/`clip.move_many` (`trackDelta` được hỗ trợ cho clip track phụ); **không** thêm hàm liệt kê dự án — FE quét `projects/` + `ac_project_read_summary` (§6.6). Chưa làm: `thumbnail.jpg` (cần render), xoá media riêng (F-073) |
| 0.5 (cài đặt BE-3) | 2026-12-07 | Không đổi ABI/chữ ký. **Đã cài đặt:** `ac_project_create` (tài liệu trong bộ nhớ; tạo thư mục dự án, **chưa ghi file** — BE-4), `ac_project_close`, `ac_project_execute` (toàn bộ lệnh M1 §6.3), `begin/commit/rollback_transaction` (coalesce theo `cmd` + id đích: lệnh cùng khoá **thay** lệnh trước, nên khi kéo FE gửi vị trí tuyệt đối / `deltaFl` tính từ lúc bắt đầu kéo), `undo/redo` (mặc định 200 bước, tối thiểu 30), `get_history` (thêm `redoDepth`, `inTransaction`), `get_revision`, `get_json` (`project`, `summary`, `media`, `object:<id>` — clip có thêm `trackId`, `track:<id>`). Sự kiện `PROJECT_CHANGED` mỗi lần tài liệu đổi (kể cả trong giao dịch, undo/redo, rollback). `init_json` của `ac_project_create` bắt buộc `name`. **Thay đổi hợp đồng nhỏ:** `clip.set_volume` 0–4 (thay 0–2); thêm tham số `trackType`, `srcInFl/srcOutFl`, `durationFl` cho `clip.insert`; thêm lệnh `clip.reset_transform`; định dạng `ac_last_error_message` = `"<mã>: <chi tiết>"`. Clip JSON có thêm `durationFl` (suy ra, bỏ qua khi đọc) và `detachedFrom` (clip audio đã tách). Chưa làm: chuẩn hoá NFC tên dự án (không có thư viện Unicode trong engine — FE nên chuẩn hoá trước khi gửi) |
| 0.5 (cài đặt BE-1) | 2026-12-07 | Không đổi ABI/chữ ký. Ghi rõ hành vi đã cài đặt: (1) `ac_engine_create` bắt buộc `app_data_dir`/`cache_dir`/`temp_dir` khác rỗng (tạo thư mục nếu chưa có, lỗi → `AC_ERR_IO`), `struct_size` nhỏ hơn bản hiện tại được chấp nhận (đọc phần khai báo), quá nhỏ → `AC_ERR_INVALID_ARGUMENT`; `log_level` ngoài 0..4 → `AC_ERR_INVALID_ARGUMENT`; chưa dọn `temp_dir` lúc khởi động (làm cùng task tạm, BE-2+). (2) **Không chặn** tạo engine thứ hai trong cùng tiến trình — **PM chốt 2026-12-07** để Flutter hot-restart không bị kẹt (engine cũ vẫn sống tới khi tiến trình thoát hoặc được destroy). Khuyến nghị vẫn là một engine/tiến trình. (3) `ac_engine_poll_event` trả `-AC_ERR_INVALID_ARGUMENT` khi handle sai/`out_event` NULL, `-AC_ERR_NO_MEMORY` khi thiếu bộ nhớ (sự kiện giữ lại). (4) Đặt callback wakeup khi hàng đợi đang có sự kiện → gọi wakeup ngay một lần; callback được phép poll đồng bộ bên trong; sau `set_wakeup_callback(NULL)` hoặc `ac_engine_destroy` callback cũ không bao giờ bị gọi nữa. (5) Task bị huỷ khi còn trong hàng đợi báo `TASK_CANCELLED` ngay; mỗi task có đúng một sự kiện kết thúc; `TASK_CANCELLED.error = AC_ERR_CANCELLED`. (6) Hàm không trả `ac_result` chưa cài đặt: `ac_project_get_revision` → -1, `ac_preview_get_position` → 0, `ac_preview_get_state` → `AC_PLAYBACK_STOPPED`, kèm `ac_last_error_message`. (7) Capabilities thêm `engineVersion` và giá trị `ffmpegFlavor:"none"` (§4.4) |
| 0.5 | 2026-12-07 | ABI 0.5 (chỉ thêm, không phá vỡ) — theo quyết định chủ dự án 2026-12-07. **F-023 báo chuyển encoder:** sự kiện mới `AC_EVENT_EXPORT_ENCODER_FALLBACK = 53` (cho `ac_export_start` và job); `encoder` trong kết quả thêm `failed`, `fallbackStage`, `fallbackReason` khi `fallback:true`; job thêm `encoderFallbackItems`; `ac_job_status` thêm `items_fallback` (§7.2). `allowFallback` giữ mặc định `true`. **ADR-011 — job chờ quyết định:** JSON job thêm `awaitingDecision`; job bị gián đoạn (kể cả iPhone bị HĐH tắt khi đang tạm dừng `app_background`) nạp lại là `paused/interrupted` + `awaitingDecision:true`, **không tự chạy tiếp**; FE hỏi Tiếp tục/Huỷ bằng `resume`/`cancel` sẵn có; `ac_job_status` thêm `awaiting_decision` (§16.3–16.4). **ADR-010 — gói:** `verify` mặc định `structure` (chốt, không đọc lại toàn bộ), `full` = "Kiểm kỹ" + `phase:"verify"` + lỗi `"verify_mismatch"`; kết quả xuất thêm `verified`; kết quả nhập thêm `packageBytes`, `packageReleased` (engine đã nhả file gói → host xoá được; không thêm hàm xoá). Sửa chú thích `AC_EVENT_EXPORT_JOB_PROGRESS` (bỏ `"path":"gpu|cpu"` còn sót). Không thêm mã lỗi. Chưa biên dịch thử header (máy chưa có trình biên dịch) |
| 0.4 (sửa) | 2026-12-05 | Theo quyết định chủ dự án 2026-12-05 (**bỏ xuất chạy ngầm trên iPhone**, ADR-011): **xoá** `ac_engine_set_allowed_resources` và `AC_RESOURCE_GPU/HW_DECODE/HW_ENCODE`, `AC_RESOURCES_ALL` (bản nháp, chưa ai dùng — không còn đường render CPU nên engine chỉ cần tự phát hiện mất tài nguyên); capabilities `export.background` đổi thành `{ "mode": "continue"|"pause_resume", "segmentSeconds" }` (bỏ `cpuCompositor`, `cpuEncoders`); bỏ `foregroundOnly` và `renderPaths` trong JSON trạng thái item (thêm `pauses`). **Giữ** `AC_APP_STATE_BACKGROUND_GRANTED` — nay chỉ Android FGS dùng (cần phân biệt "ở nền nhưng được chạy" với `BACKGROUND` tạm dừng; giữ cũng để không đổi giá trị enum nếu sau này iOS mở lại). Hàng đợi job/checkpoint giữ nguyên. Vẫn ABI 0.4 (chưa có cài đặt) |
| 0.4 | 2026-12-05 | ABI 0.4 (chỉ thêm, không phá vỡ) — **xuất nền mobile + hàng đợi job (ADR-011, §16)**: `AC_APP_STATE_BACKGROUND_GRANTED = 2` (app ở nền có grant của HĐH); `AC_APP_STATE_BACKGROUND` nay **tạm dừng job xuất ở checkpoint** (tự tiếp tục khi FOREGROUND); `ac_engine_set_allowed_resources` + `AC_RESOURCE_GPU/HW_DECODE/HW_ENCODE`; `ac_export_job_submit/list/get/pause/resume/cancel/cancel_item/remove`; `ac_export_job_set_observer` + `ac_job_status` (callback cho plugin native); `AC_JOB_*`, `AC_JOB_REASON_*`; sự kiện `AC_EVENT_EXPORT_JOB_STATE = 50`, `AC_EVENT_EXPORT_JOB_PROGRESS = 51`, `AC_EVENT_EXPORT_ITEM_DONE = 52`; capabilities thêm `export.background`. Không thêm mã lỗi. `ac_export_start` giữ nguyên. Chưa biên dịch thử header |
| 0.3 | 2026-12-05 | ABI 0.3 (chỉ thêm, không phá vỡ): **gói dự án F-073** — `ac_package_export_estimate_start`, `ac_package_export_start`, `ac_package_inspect_start`, `ac_package_import_start`, `ac_package_import_finish`, `ac_project_query_owned_media`, `ac_project_delete` (§13, ADR-010); mã lỗi mới **`AC_ERR_FILE_TOO_LARGE` = 22**; lệnh trim với media một phần trả `clamped:"partial_media_range"`; JSON `media` thêm `storage`. **F-071** — dữ liệu `clip.audio.volumeKeyframes`, lệnh `clip.volume_kf.*`, `scene.set_kind/clear_kind`, `music.auto_volume.apply` (§6.5), `ac_music_scene_analyze_start`, `ac_clip_sample_volume_keyframes` (§14). Chưa biên dịch thử header |

## 13. Gói dự án `.acpkg` (F-073) — "Đầy đủ" (0.12) và "Chỉ đoạn được dùng" (0.13)

> **Trạng thái (2026-12-26):** xuất, ước tính, "Kiểm kỹ", kiểm tra gói, nhập, nhập phần còn lại và xoá media đã nhập đều chạy thật cho cả hai loại. Gói "Đầy đủ" không cần FFmpeg; **xuất** loại "Chỉ đoạn được dùng" cần FFmpeg (build không có: ước tính không có `kinds.used_ranges`, xuất trả `AC_ERR_NOT_IMPLEMENTED` `"used_ranges: engine built without FFmpeg"`). **Chưa có:** `includeStems:true`, locator `fd:`/`content://`, `mediaStoreDir` khác mặc định → trả ngay `AC_ERR_NOT_IMPLEMENTED`; hồ sơ creator và âm thay thế trong gói (`creatorConflicts` luôn rỗng). Mã: `engine/src/package/`, `engine/src/api/api_package.cpp`.

Định dạng và lý do: **ADR-010**. Mọi hàm làm việc với **thư mục dự án** ở **trạng thái đã lưu gần nhất**; dự án đang mở có thay đổi chưa lưu → FE gọi `ac_project_save_now` trước. Các hàm `*_start` tạo task; tham số sai trả lỗi ngay, lỗi khác đi qua `TASK_FAILED` với `json.message` = `"<mã>: <chi tiết>"`. Tác vụ gói không bị tạm dừng bởi `ac_engine_set_app_state(BACKGROUND)`. Engine không xếp hàng các tác vụ gói; app chỉ chạy một tác vụ một lúc.

**Thư mục.** Dự án mới: `<projectsDir>/<id mới>/`. Kho media: `<app_data>/media-store/<xxh3>/<tên gốc đã làm sạch>`. Vùng tạm: `<app_data>/staging/st_<hex>/`. Nhật ký `.part`: `<app_data>/jobs/package-jobs.json`. `projectsDir` phải cùng ổ với `app_data` (bước cuối là đổi tên), khác ổ → `AC_ERR_INVALID_ARGUMENT` `"other_volume"`. Lúc tạo engine, một tác vụ nền dọn vùng tạm và `.part` của tiến trình đã chết; cái nào còn tiến trình giữ khoá thì không đụng.

### 13.1 Luồng xuất

```mermaid
sequenceDiagram
  participant FE as Flutter
  participant E as Engine
  FE->>E: ac_project_save_now (nếu dự án đang mở)
  FE->>E: ac_package_export_estimate_start(dir, {"destination":..})
  E-->>FE: TASK_COMPLETED {kinds.full.bytes, missingMedia, destination}
  Note over FE: Dung lượng; cảnh báo thiếu file / thiếu chỗ / FAT32
  FE->>E: ac_package_export_start(dir, {"missingMedia":"mark_missing"}, output)
  loop
    E-->>FE: TASK_PROGRESS {progress, eta_ms, json{phase,bytesDone,bytesTotal,entry}}
  end
  E-->>FE: TASK_COMPLETED {path, bytes, verified}
```

### 13.2 `ac_package_export_estimate_start`
`options_json`: `{"destination": "<thư mục>" | null}`.

```json
{
  "project": { "name": "Talkshow 01-12", "mediaCount": 3, "clipCount": 42, "mediaBytes": 10737000000,
               "missingMedia": [ { "mediaId": "m_03", "name": "cam2.mov", "clipCount": 2 } ],
               "systemFonts": ["Segoe UI"] },
  "partialMedia": false,
  "kinds": { "full": { "bytes": 10737418240, "confidence": "high" },
             "used_ranges": { "bytes": 1825361100, "confidence": "high",
                              "wholeMedia": [ { "mediaId": "m_02", "name": "nhạc nền.mp3", "reason": "no_index" } ] } },
  "destination": { "freeBytes": 53687091200, "fsType": "fat32", "maxFileBytes": 4294967295, "seekable": true,
                   "fits": { "full": true, "used_ranges": true },
                   "fileTooLarge": { "full": true, "used_ranges": false } },
  "defaultFileName": "Talkshow 01-12_20261205-1030.acpkg"
}
```
- `kinds.used_ranges`: cùng phép tính với lúc xuất, đọc chỉ mục của từng file. `wholeMedia` = media vẫn giữ cả file: `no_index` (không có chỉ mục đáng tin: FLV, TS, MP4 phân mảnh, MKV không Cues, mp3, aac, ogg…), `mostly_used` (phần cần giữ ≥ 90%), `unsupported` (không đọc được, hoặc là bản thu âm/được nhắc ở chỗ engine không hiểu). Ảnh không liệt kê.
- Dự án đang có media một phần: `partialMedia: true` và **không có** `kinds.full`.
- Thiếu khoá nào trong `kinds` thì app để thẻ đó vô hiệu.
- `mediaBytes`: media trùng đường dẫn tính (và đóng gói) một lần; media không clip nào dùng vẫn được đóng gói. `missingMedia`: chỉ media còn được dùng (trong clip hoặc chỗ khác như nền; `clipCount` có thể bằng 0).
- `systemFonts`: font của máy mà lớp chữ đang dùng, không trùng. Gói không kèm file font và bỏ đường dẫn file font.
- `fits.<loại>` = `freeBytes ≥ bytes × 1,05`. `freeBytes: null` = không đọc được (khi đó `fits` là `true`). `fsType`: `ntfs|refs|exfat|fat32|fat|apfs|hfs|smb|unknown`; `maxFileBytes: null` = không giới hạn hoặc không biết.
- `destination` không phải thư mục → `AC_ERR_NOT_FOUND`.

### 13.3 `ac_package_export_start`
| Trường `options_json` | Giá trị | Mặc định | Ý nghĩa |
|---|---|---|---|
| `kind` | `full` \| `used_ranges` | `full` | `used_ranges` = "Chỉ đoạn được dùng": chỉ media được dùng, mỗi file chỉ các byte cần cho khoảng dùng ± 2 s. `full` với dự án có media một phần → `AC_ERR_INVALID_STATE` `"partial_media"` |
| `missingMedia` | `fail` \| `mark_missing` | `fail` | `fail` → `AC_ERR_MEDIA_OFFLINE`, `json.missingMedia` như ở 13.2; FE hỏi rồi gọi lại với `mark_missing` |
| `uniqueName` | bool | `true` | Trùng tên → tự thêm ` (2)`, ` (3)`…; kết quả trả đường dẫn cuối. `false` → `AC_ERR_INVALID_ARGUMENT` `"target_exists"`, hoặc `AC_ERR_BUSY` khi có `.part` cùng tên |
| `verify` | `structure` \| `full` | `structure` | `full` = "Kiểm kỹ": đọc lại toàn bộ gói từ đĩa và so băm |
| `appVersion` | chuỗi | phiên bản engine | Ghi vào `writer.app` để máy khác hiện "cần cập nhật app" |

Ghi vào `<output>.part`, đẩy xuống đĩa, kiểm cấu trúc rồi mới đổi sang tên cuối; không bao giờ ghi đè file có sẵn.

- Tiến độ: `{"phase":"copy|finalize|verify","bytesDone":..,"bytesTotal":..,"entry":".."}`; có "Kiểm kỹ" thì `bytesTotal` gồm cả lượt đọc lại.
- Huỷ trước khi kiểm: xoá `.part`, `TASK_CANCELLED`. **Huỷ trong lúc "Kiểm kỹ":** giữ gói, đổi sang tên cuối, `TASK_COMPLETED` với `verified:"skipped"`.
- **Kiểm kỹ thấy sai:** đổi tên thành `<tên>_HONG.acpkg` (trùng thì ` (2)`…), `TASK_FAILED` `AC_ERR_CORRUPT_FILE` `"verify_mismatch"`, json `{"path","entries":[tên mục]}`. `path` là `null` nếu không đổi tên được; khi đó file bị xoá.
- Kết quả: `{"path","bytes","kind":"full"|"used_ranges","partialMedia":false,"entries","elapsedMs","reencodedMedia":[],"missingMedia":["m_03"],"verified":"structure"|"full"|"skipped"}`. `partialMedia` là `true` khi ít nhất một media trong gói chỉ có một phần; loại `used_ranges` mà mọi media đều giữ cả file thì vẫn `false`.
- Lỗi: `AC_ERR_DISK_FULL`, `AC_ERR_FILE_TOO_LARGE` (biết trước thì báo trước khi ghi; `json.bytesWritten`, hoặc `requiredBytes`/`freeBytes`), `AC_ERR_MEDIA_OFFLINE`, `AC_ERR_IO` (`"source_changed"` kèm `mediaId`, `name` khi file media bị đổi, ngắn đi hoặc mất trong lúc chép), `AC_ERR_INVALID_ARGUMENT` `"output_is_media"` (đích là một file media của dự án).

### 13.4 Nhập: `ac_package_inspect_start` → `ac_package_import_start` (→ `ac_package_import_finish`)

`ac_package_inspect_start(locator, {"projectsDir":"…","reserveBytes":1073741824})` — chỉ đọc bảng mục và phần dự án. **`projectsDir` bắt buộc** (thư mục app đang liệt kê dự án).
```json
{
  "valid": true, "formatVersion": 1, "minReaderVersion": 1, "kind": "full", "partialMedia": false,
  "writer": { "app": "0.3.0", "engine": "0.3.0", "platform": "windows" }, "createdAt": "2026-12-05T03:30:00Z",
  "project": { "name": "Talkshow 01-12", "lineageId": "p_91ab…", "formatVersion": 1 },
  "mediaCount": 3, "packageBytes": 1825361100, "requiredBytes": 1825000000, "dedupBytes": 0,
  "freeBytes": 64424509440, "reserveBytes": 1073741824, "fits": true,
  "existingProjects": [ { "dir": "…/projects/p_…", "name": "Talkshow 01-12" } ],
  "unsupportedFeatures": [], "missingMedia": 1, "integrity": "structure_ok"
}
```
- `requiredBytes` đã trừ media trùng băm và kích thước có sẵn trong kho (`dedupBytes`). `fits = freeBytes ≥ requiredBytes + reserveBytes`.
- `lineageId`: dự án chưa có trường này thì lineage là id của chính nó. `existingProjects` = dự án trong `projectsDir` cùng lineage; FE tự đặt tên `<tên> (nhập <dd-MM-yyyy HH:mm>)`.
- `missingMedia` (số): media đang được dùng mà gói không có file, cộng media đã biết là mất do gói cắt cụt.
- `integrity:"truncated"`: gói chép thiếu nhưng phần dự án còn đọc được, nhập phần còn lại được. Media hỏng bên trong chỉ phát hiện khi nhập.
- Lỗi: `AC_ERR_UNSUPPORTED_FORMAT` `"not_a_package"`; `AC_ERR_VERSION_TOO_NEW` (`json.writer.app`; app 0.12 gặp gói `used_ranges` cũng báo lỗi này); `AC_ERR_CORRUPT_FILE` `"truncated"` (mất cả phần dự án), `"bad_manifest"`, `"project_damaged"`.

`ac_package_import_start(locator, options)`:

| Trường | Mặc định | Ý nghĩa |
|---|---|---|
| `projectsDir` | **bắt buộc** | Nơi tạo thư mục dự án mới |
| `name` | tên trong gói | Tên dự án mới, ≤ 100 ký tự |
| `reserveBytes` | 1 GB | Thiếu chỗ → `AC_ERR_DISK_FULL` (`requiredBytes`, `freeBytes`), không ghi gì |
| `onDamagedMedia` | `ask` | `ask` \| `import_rest` \| `fail` (`AC_ERR_CORRUPT_FILE` `"media_damaged"`, `json.damaged`) |

- Luôn tạo **dự án mới**. Tài liệu giữ nguyên, kể cả trường engine không biết, trừ `id`, `name`, `lineageId`, `importedFrom`, locator của media (cả `probe.locator`) và đường dẫn file font. `importedFrom` = `{packageCreatedAt, writerPlatform, kind, importedAt}`.
- Media có sẵn trong kho cùng băm và kích thước được dùng lại: không chép, không kiểm mục đó trong gói (`reusedMedia` = danh sách id).
- Thư mục dự án xuất hiện bằng **một lần đổi tên cuối cùng**; huỷ, lỗi hoặc bị tắt trước đó → không để lại gì. Huỷ khi chỉ còn các lần đổi tên cuối: việc nhập vẫn hoàn tất, trả `TASK_COMPLETED`.
- Tiến độ như xuất (`phase`: `copy|finalize`).
- Kết quả `done`: `{"state":"done","projectDir","projectId","name","kind","partialMedia","importedBytes","reusedMedia":[..],"missingMedia":[{"mediaId","name","clipCount"}],"missingFonts":["…"],"warnings":[],"creatorConflicts":[],"unsupportedFeatures":[..],"packageBytes","packageReleased":true}`. `missingMedia` gồm cả media hỏng khi nhập phần còn lại.
- Media một phần nằm trong kho dưới tên `<tên gốc>.acpart`, theo băm của chính nó, không đụng file đầy đủ. Khoảng ghi trong dự án phải khớp bảng của tệp, lệch thì media đó coi là hỏng. Clip trỏ vào phần trống → `"project_damaged"`.
- Media hỏng hoặc mất do gói cắt cụt + `ask` → `TASK_COMPLETED` với `{"state":"awaiting_confirmation","stagingId":"st_…","damaged":[{"mediaId","name","clipCount"}],"packageBytes","packageReleased":true}` → FE hỏi **Huỷ** / **Nhập phần còn lại** → `ac_package_import_finish(engine, stagingId, accept, &json)`: `1` trả kết quả `done`, `0` trả `{"state":"discarded"}`. `finish` lỗi (ví dụ `AC_ERR_IO`) thì gọi lại được với cùng `stagingId`; id lạ hoặc đã xong → `AC_ERR_NOT_FOUND`. Đóng engine khi còn chờ = Huỷ.
- **Gợi ý xoá gói trên điện thoại:** trước `TASK_COMPLETED` (cả hai `state`) engine đã đóng file gói và không đọc lại; việc xoá do host làm.
- **Dữ liệu trong gói không được tin:** tên mục không bao giờ làm đường dẫn; tên file gốc được làm sạch; locator không phải `pkg:media/…` coi là thiếu file, engine không mở đường dẫn đó; tài liệu có thời gian âm hoặc quá lớn, id media trùng, lồng quá sâu → `"project_damaged"`.

### 13.5 Xoá dự án đã nhập (F-073 mục 12)
- `ac_project_query_owned_media(dir)` → `{"complete":true,"exclusiveBytes":..,"items":[{"mediaId","name","bytes"}]}` — media trong kho **chỉ** dự án này dùng. Tính bằng cách đọc mọi dự án trong thư mục cha của `dir` và `<app_data>/projects` (cả `.tmp`, `.prev`), dự án đang mở kể cả lịch sử undo, và các lần nhập đang chạy. Có cái không đọc được → `complete:false`, `items` rỗng, lý do ghi log. Hàm đọc nhiều file: gọi ngoài luồng UI.
- `ac_project_delete(dir, delete_owned_media)` — xoá thư mục dự án đã đóng, rồi (với `1`) xoá đúng danh sách trên. Media không xoá được vẫn trả `AC_OK` và ghi log. Chỉ xoá trong `media-store`, không đi theo symlink/junction. BLOCKING, có thể chờ tác vụ gói khác tối đa 30 s; hết hạn thì dự án vẫn bị xoá và media được giữ lại. Dự án đang mở → `AC_ERR_PROJECT_LOCKED`.

## 14. Âm lượng nhạc theo cảnh (F-071, ABI 0.14)

### 14.1 Luồng
1. `ac_music_scene_analyze_start(project, {"mode":"voice"|"scenes"})` → task. Không sửa dự án, không khoá việc sửa, huỷ được.
2. Lấy nguyên kết quả, thêm `cmd`, `mode`, `levels` rồi gọi `music.auto_volume.apply`: 1 bước undo.
3. `scenes_outdated` → phân tích lại. `user_points_exist` → hỏi giữ hay ghi đè rồi gọi lại.

### 14.2 Phân tích
```json
{ "signature": "9f…", "speechSource": "transcript|vad|mixed|none",
  "scenes": [ { "startFl": 0, "endFl": 7056000000, "kind": "broll", "source": "auto" } ],
  "cutsFl": [ 7056000000 ], "skipped": [ { "clipId": "c_1", "reason": "offline|unreadable" } ] }
```
- Cảnh phủ kín 0 → cuối track chính. `voice` chỉ trả `speech`, `broll` và bỏ qua loại đặt tay. `cutsFl` = ranh giới clip track chính. Tiến độ `{"stage":"scanning"}`.
- Nghe mọi clip **nghe được** không phải nhạc, trên mọi track; bỏ phần nằm trong vùng nhạc F-055. Clip nhanh hơn 1,5x không tính giọng; chế độ `scenes` là `timelapse`. Có giọng (ví dụ thu âm) đè lên timelapse thì là `speech`.
- Có transcript trong kho thì dùng từ trong đó (bỏ câu ảo giác, đoạn chỉ có từ đệm; từ cách nhau ≤ 0,5 s là một đoạn). Còn lại chạy phát hiện giọng nói (Silero, không nạp bộ nhận dạng lời) và lưu theo dấu vân tay, mỗi 2 phút tiếng một lần nên huỷ giữa chừng vẫn giữ phần đã quét. Phần nguồn không có trong media một phần không bao giờ bị ghi là im lặng.
- Hai đoạn giọng cách nhau < 3,0 s gộp làm một; đoạn đứng riêng < 0,25 s thì bỏ.
- Clip không đọc được coi như im lặng và nằm trong `skipped`. Lỗi task `AC_ERR_MODEL_MISSING` `"model_missing: <lý do>"` khi có phần phải nghe mà không có mô hình. Lỗi gọi hàm: `bad_params`, `no_main_clip`.
- `signature` băm: clip nghe được không phải nhạc (tệp, đoạn nguồn, vị trí, tốc độ, vùng nhạc), ranh giới clip track chính, chế độ; với `scenes` có thêm loại đặt tay và clip chính nào là timelapse.
- Hạn chế: mô hình có thể coi tiếng hát là giọng nói.

### 14.3 `music.auto_volume.apply`
`{clipIds?, mode, signature, scenes, cutsFl, levels?, resetVolume?, userPoints?: "keep"|"overwrite"}` → `{count, points, keptUserPoints, clamped, skipped}`
- Thiếu `clipIds` = mọi clip nhạc trừ nhạc thay thế của vùng F-055 (`skipped`). Mức thiếu trong `levels` lấy mặc định theo chế độ. `speech` < 0,1 → 0,1 và `clamped: true`.
- Giảm: bắt đầu 1,0 s trước cảnh nhỏ hơn, tới mức đúng lúc vào cảnh. Tăng: bắt đầu ở điểm cắt đầu tiên trong 1,0 s sau cảnh nhỏ (nếu còn đủ chỗ), không thì ngay lúc hết cảnh; mất 1,0 s. Khoảng to ngắn hơn 2,0 s giữa hai cảnh nhỏ: chỉ lên một phần, cảnh nhỏ giữ đúng mức. Clip hết khi đang tăng: dừng ở mức đang có.
- Các mảnh do split của cùng một bài được dựng như một clip. Đầu/cuối clip chưa có fade thì đặt fade F-018 mục 4, trừ chỗ nối do split.
- `keep`: giữ điểm `user`, bỏ điểm tự dựng cách ≤ 100 ms so với `srcFl` hoặc `autoFl` của nó.
- `points`, `keptUserPoints` và số trong `user_points_exist` chỉ đếm điểm nằm trong clip.
- Lỗi: `scenes_outdated`, `user_points_exist` (kết quả JSON `{"userPoints": n}` đi kèm mã lỗi), `no_music`, `bad_gain`, `bad_kind`, `bad_range`.

### 14.4 Truy vấn `music_volume`
`{"clips":[{"clipId","enabled","points","userPoints","mode","levels","stale"}]}`, chỉ clip nhạc có điểm; `mode`, `levels` là `null` khi chỉ có điểm đặt tay. `stale` = chữ ký khác lúc áp, hoặc clip đã dời, đổi tốc độ, kéo dài ra ngoài phần đã áp. Cắt ngắn, split, đổi bài và tạo dự án highlight không làm cũ.

### 14.5 Vẽ đường
`ac_clip_sample_volume_keyframes(project, clipId, t0, t1, count, float* gains)`: `count` điểm đều từ `t0` tới `t1` (kể cả hai đầu) trên timeline, chưa nhân âm lượng clip và fade; 1,0 khi không có điểm hoặc đang tắt.

## 15. Câu hỏi mở cho Dev FE
1. Có chấp nhận mô hình "engine giữ tài liệu, FE đọc JSON theo ID đổi" thay vì FE giữ model trong Riverpod không? (overview A1)
2. Phiên bản Flutter/Dart ghim cho M1 (ảnh hưởng `SurfaceProducer`, `NativeCallable.listener`, `.address` typed data).
3. Plugin `autocut_native` — Dev FE dựng khung, Dev BE viết phần interop native trong S2?
4. (0.3, F-073) Plugin native lo phần nền tảng của gói: chọn nơi lưu/mở, share sheet/AirDrop, SAF `fd:` + đổi tên/xoá tài liệu `.part`, foreground service Android, background task iOS, `volumeAvailableCapacityForImportantUsage` — Dev FE đồng ý nhận phần này (ADR-010 §9)?
5. (đã chốt ở 0.14, F-071) FE vẽ đường âm lượng bằng `ac_clip_sample_volume_keyframes`, không tự tính.
6. (0.4, ADR-011, sửa 2026-12-05) Plugin native nhận phần xuất nền: iOS `beginBackgroundTask` (chốt checkpoint) + thông báo cục bộ + `isIdleTimerDisabled` (không còn `BGContinuedProcessingTask`); Android `ExportService` FGS (`mediaProcessing`/`dataSync`) + wake lock; công bố file từ staging (Photos/MediaStore/SAF) — §16.5. Dev FE đồng ý? Có cần Dev BE viết mẫu Swift/Kotlin trong S7 không?

## 16. Hàng đợi job xuất & xuất nền trên mobile — DRAFT, thêm ở 0.4 (ADR-011)

### 16.1 Mô hình
- **Job** = một lần bấm "Xuất"/"Xuất hàng loạt": snapshot tài liệu tại revision hiện tại + `settings` (§7.2) + **items** (mỗi item = một file đầu ra; với F-063 mục 15 một item = một clip highlight = một khoảng timeline).
- Job **bền vững**: lưu ở `<app_data_dir>/jobs/export/<jobId>/`, sống qua kill/crash; checkpoint theo **đoạn** (~10 s video, GOP đóng). Bị kill → mất tối đa một đoạn.
- Chạy **tuần tự** một item một lúc; nhiều job FIFO. Mỗi item: audio một lượt → các đoạn video → ghép MP4 faststart (một lượt I/O).
- Chỉ có **một đường render** (GPU + giải mã/mã hoá theo cài đặt, như `ac_export_start`); không có đường CPU. Encoder **cố định trong một item** (SPS/PPS giống hệt giữa các đoạn; phiên encoder bị vô hiệu sau khi về foreground → tạo lại, nếu SPS/PPS khác thì làm lại item). Chi tiết: ADR-011 §5.2.
- iOS (mọi bản): vào nền → job **tạm dừng ở checkpoint** (`app_background`), quay lại foreground **tự chạy tiếp**. Android: FGS → chạy tiếp ở nền.
- Desktop: engine tự giữ máy không ngủ / không bị App Nap / EcoQoS khi có job chạy (ADR-011 §4) — FE không làm gì.

### 16.2 `ac_export_job_submit(project, job_json, &jobId)`
```json
{
  "label": "Highlight 28/11",
  "settings": { "shortSide": 1080, "fps": {"num":30,"den":1}, "videoCodec": "h264", "encoder": "system", "quality": "recommended",
                "audio": {"codec":"aac","sampleRate":44100,"channels":2} },
  "items": [
    { "itemId": "hl05", "rangeFl": [1234560000, 98765400000], "name": "11282026_HL05.mp4" },
    { "itemId": "hl06", "rangeFl": [ ... ], "name": "11282026_HL06.mp4" }
  ],
  "destination": { "kind": "path", "dir": "D:/Videos/11282026" },
  "ifExists": "skip",
  "segmentSeconds": 10
}
```
| Trường | Ý nghĩa |
|---|---|
| `items[].rangeFl` | Khoảng timeline `[start, end)` (flicks, làm tròn tới khung theo `fps`); `null` = cả timeline |
| `items[].name` | Tên file; ký tự cấm trên bất kỳ HĐH nào → `AC_ERR_INVALID_ARGUMENT` (FE tự làm sạch trước, cùng quy tắc ADR-010 §2) |
| `destination.kind` | `path` (desktop: ghi thẳng `dir/name` qua `.part` → đổi tên) hoặc `staging` (**mobile**: ghi vào `jobs/export/<jobId>/out/`, plugin công bố sau `ITEM_DONE`) |
| `ifExists` | `skip` (mặc định — item kết thúc `skipped_exists`, F-063 mục 15) hoặc `fail`. **Không bao giờ ghi đè** |
| `segmentSeconds` | 0 = mặc định engine (`capabilities.export.background.segmentSeconds`) |

Kiểm tra cài đặt như `ac_export_start` (§7.2). (Bỏ cờ `foregroundOnly` của bản nháp đầu — không còn đường CPU, 2026-12-05.)

### 16.3 Điều khiển
| Hàm | Hành vi |
|---|---|
| `ac_export_job_pause(e, id, reason_system)` | Dừng ở ranh giới khung, đóng đoạn nếu kịp, ghi checkpoint, `STATE paused` (reason `user` / `system_expired`) ≤ 2 s |
| `ac_export_job_resume(e, id)` | `paused → queued`. Gọi khi app ở `BACKGROUND` (không grant) → `AC_ERR_INVALID_STATE` |
| `ac_export_job_cancel(e, id)` | Dừng ≤ 2 s, xoá đoạn tạm + `.part` của item đang chạy; **item đã xong giữ nguyên**; `STATE cancelled` |
| `ac_export_job_cancel_item(e, id, itemId)` | Bỏ một item (`ITEM_DONE` status `cancelled`), job chạy tiếp |
| `ac_export_job_remove(e, id)` | Xoá job đã kết thúc + thư mục tạm (gồm staging — plugin phải công bố file trước) |
| `ac_export_job_list` / `ac_export_job_get` | Đọc trạng thái (§16.4). Gọi lúc khởi động để khôi phục UI |
| `ac_engine_set_app_state(FOREGROUND / BACKGROUND / BACKGROUND_GRANTED)` | `BACKGROUND` (iOS luôn dùng khi rời app): job tạm dừng (`app_background`), tự chạy lại khi `FOREGROUND`. `BACKGROUND_GRANTED` (chỉ Android có FGS): job chạy tiếp; đường GPU/MediaCodec lỗi ở nền → `paused` reason `resources_lost` |

Tự tiếp tục: chỉ lý do `app_background` **khi process vẫn sống**. Lý do `user`, `system_expired`, `interrupted`, `resources_lost` cần người dùng bấm "Tiếp tục" (Android chỉ được khởi động FGS khi app ở foreground).

**Job chờ quyết định sau khi app bị tắt (0.5 — Đã chốt 2026-12-07, ADR-011 §5.2 bước 12a):** iPhone bị hệ điều hành tắt app khi job đang tạm dừng (`app_background`) — hoặc process chết khi job `running`/`paused` ở bất kỳ nền tảng nào — thì ở lần `ac_engine_create` sau, engine nạp job ở trạng thái `paused` + `reason:"interrupted"` + **`awaitingDecision:true`** và **không bao giờ tự chạy tiếp** (kể cả khi `set_app_state(FOREGROUND)`). Luồng FE:
1. Khởi động → `ac_export_job_list` → lọc `awaitingDecision:true` → hỏi **"Tiếp tục / Huỷ"** (kèm "3/12 clip đã xong", `label`).
2. **Tiếp tục** → `ac_export_job_resume` (chạy từ checkpoint, mất ≤ 1 đoạn). **Huỷ** → `ac_export_job_cancel` (item đã xong giữ nguyên, đoạn tạm + `.part` bị xoá) → sau khi plugin công bố xong các item `completed` thì `ac_export_job_remove`.
3. Chưa trả lời → job nằm yên, không chặn job khác; hỏi lại ở lần mở sau. `awaitingDecision` về `false` ngay khi gọi resume/cancel.
- Item `completed` của job bị gián đoạn vẫn có `result.path` (staging trên mobile): plugin **công bố lại theo khoá `jobId/itemId` một cách idempotent** (có thể app bị tắt giữa `ITEM_DONE` và lúc công bố xong) — engine không biết file đã vào Photos/SAF hay chưa.

### 16.4 Trạng thái job (JSON của `list`/`get`/`AC_EVENT_EXPORT_JOB_STATE`) và kết quả item
```json
{
  "jobId": "j_7f3a…", "label": "Highlight 28/11", "state": "paused", "reason": "interrupted", "awaitingDecision": true,
  "encoderFallbackItems": 0,
  "createdAt": "2026-12-05T21:40:00+07:00", "projectId": "p_…", "revision": 182,
  "progress": 0.41, "etaMs": -1,
  "items": [
    { "itemId": "hl05", "name": "11282026_HL05.mp4", "status": "completed",
      "result": { "path": ".../out/11282026_HL05.mp4", "bytes": 81234567, "durationFl": 0, "elapsedMs": 41000,
                  "encoder": {"requested":"system","used":"h264_videotoolbox","fallback":false},
                  "pauses": 2, "restarts": 0 } },
    { "itemId": "hl06", "name": "11282026_HL06.mp4", "status": "running", "segmentsDone": 4, "segmentsTotal": 12 },
    { "itemId": "hl07", "name": "11282026_HL07.mp4", "status": "pending" }
  ]
}
```
- `state`: `queued|running|paused|completed|failed|cancelled`; `reason` (khi `paused`): `user|app_background|system_expired|interrupted|resources_lost`.
- (0.5) `awaitingDecision`: `true` chỉ khi `reason:"interrupted"` và người dùng chưa chọn Tiếp tục/Huỷ (§16.3). `encoderFallbackItems`: số item đã phải dùng encoder phần mềm (§7.2 "Báo chuyển encoder"); mỗi item có chi tiết trong `result.encoder`.
- Item `status`: `pending|running|completed|skipped_exists|failed|cancelled`. `failed` kèm `error` (tên mã lỗi, ví dụ `DISK_FULL`, `MEDIA_OFFLINE`, `ENCODER`) — lỗi một item **không** dừng cả job (trừ `DISK_FULL` → job `paused` reason `resources_lost`).
- `AC_EVENT_EXPORT_ITEM_DONE`: `object_id` = jobId, `json` = phần tử item ở trên (có `result` khi `completed`). Mobile: plugin công bố `result.path` (Photos/MediaStore/SAF) rồi FE hiện.
- Job `completed` khi mọi item ở trạng thái kết thúc; tổng kết = đếm theo `status`.

### 16.5 Việc của plugin native (Dev FE sở hữu, Dev BE cung cấp mẫu trong S7)
| Nền tảng | Khi bấm xuất | Khi vào nền | Tiến độ | Kết thúc |
|---|---|---|---|---|
| iOS (mọi bản 15+; **không** `BGContinuedProcessingTask` — chốt 2026-12-05) | FE báo "giữ app mở; rời app sẽ tạm dừng"; `isIdleTimerDisabled = true` khi có job chạy | `beginBackgroundTask` (chỉ để chốt checkpoint) → `set_app_state(BACKGROUND)` → chờ observer `paused(app_background)` (≤ 2 s) → hẹn thông báo cục bộ "Đã tạm dừng xuất (3/12 xong) — mở app để tiếp tục" → `endBackgroundTask` | sự kiện Dart (chỉ foreground) | Quay lại → `set_app_state(FOREGROUND)` (engine tự chạy tiếp), huỷ thông báo đã hẹn |
| Android | `ExportService` FGS (`mediaProcessing` API 35+ / `dataSync` 29–34) + `PARTIAL_WAKE_LOCK` | `set_app_state(BACKGROUND_GRANTED)` | observer → notification (≤ 1/s), nút Tạm dừng/Huỷ | `stopForeground` + `stopSelf`; `onTimeout` → `ac_export_job_pause(…,1)` → `stopSelf` |
| Desktop | — | (không gọi) | sự kiện Dart | — |

## 17. Tự dựng talkshow (F-063 phần 1, ABI 0.15)

Chỉ Windows + macOS về mặt sản phẩm; engine không tự chặn theo nền tảng. Bản không có FFmpeg trả `AC_ERR_NOT_IMPLEMENTED` ở `ac_talkshow_analyze_start`; các hàm còn lại vẫn chạy trên dữ liệu đã có trong kho.

### 17.1 Luồng
1. `ac_talkshow_analyze_start` một lần cho mỗi buổi live → task.
2. `ac_talkshow_propose` mỗi khi quy tắc đổi (hàm đồng bộ, gọi ngoài luồng UI). Chạy lại không đọc media.
3. Người dùng duyệt. `ac_talkshow_window` cho kính lúp mép và chữ chạy, `ac_talkshow_overview` cho tầng Cả buổi.
4. Lệnh `talkshow.build` qua `ac_project_execute`.

Mọi thời gian trong 17.2–17.4 là **thời gian nguồn** (flicks).

### 17.2 Phân tích
`{"locator","fingerprint","durationFl","names"?}` → `{"fingerprint","reused":{"transcript","measures"},"wordCount","hasSpeech"}`. Tiến độ gộp 0–1, `{"stage":"transcribing"|"measuring"|"saving"}`, có `etaMs` của sự kiện task.
- Nhận dạng và đo chạy song song. Kho transcript F-036 dùng lại, thiếu khối nào nhận dạng khối đó.
- Độ to: RMS mỗi 10 ms, dBFS, bước 0,5 dB. Độ sáng: mỗi 5 s một khung khoá, thu về 32×18, luma 0–255 dải đầy đủ.
- Số đo nằm cạnh transcript, khoá theo vân tay và phiên bản mô hình, tính vào `cacheBytes`, bị xoá cùng nút xoá kho. Chỉ ghi khi đã đo trọn; huỷ thì giữ khối transcript đã xong và không có gì khác.
- `names` ở đây chỉ được kiểm cú pháp: transcript lưu đúng chữ đã nghe, tên riêng áp ở `propose` và `build`. Ở hai hàm đó `names` **cộng thêm** vào từ điển mặc định; trùng `right` thì thay mục mặc định.
- Hàm mở tệp để kiểm có tiếng: đừng gọi từ luồng UI.
- Tệp chỉ có tiếng vẫn phân tích được (không có độ sáng, cả buổi là nói chuyện).

### 17.3 Đề xuất
`{"fingerprint","rules"?,"names"?}`. `rules` thiếu trường nào dùng mặc định; bản đầy đủ lấy từ `ac_talkshow_default_rules`. Danh sách gửi lên thay hẳn danh sách mặc định. Số: `minSec ≤ shortSec ≤ maxSec`, `headPadSec`/`tailPadSec` 0–5, `maxSelected` 1–100 hoặc `null`; sai → `bad_rules: <trường>`.
```json
{ "durationFl": 0, "hasSpeech": true, "warnings": ["no_talk_layout"],
  "sections": [ {"startFl": 0, "endFl": 0, "kind": "talk|game"} ],
  "talk": {"startFl": 0, "endFl": 0},
  "proposals": [ { "id": "q_61250", "list": "main|short|dropped", "selected": true,
      "startFl": 0, "endFl": 0, "durationFl": 0,
      "cuts": [ {"startFl": 0, "endFl": 0, "reason": "donate|side_question|replay|song"} ],
      "title": "…", "question": {"startFl": 0, "endFl": 0, "text": "…"},
      "flags": ["over_3_min","end_touches_next","song","unclear_question","anti","one_liner","phone_call","estimated_edge","title_long"],
      "reason": null, "notSelected": "flag|limit|short|null" } ],
  "longRanges": [ {"startFl": 0, "endFl": 0} ] }
```
- `durationFl` của mục đã trừ `cuts`. `question` là `null` ở mục không có câu hỏi. `reason` khác `null` chỉ ở `dropped`: `game`, `before_first`, `after_end`, `short_chat`, `recruiting`, `song_no_question`, `no_question`.
- `id`: `q_<ms>` theo chữ đầu của **câu mở câu hỏi** (kể cả lời đọc donate), nên đổi `leadIn`, khoảng lùi hay giới hạn không đổi `id`. Mục không có câu hỏi: `x_<ms>`.
- **Mở câu hỏi** (chỉnh 2026-12-26 theo một buổi live thật):
  - Lời đọc donate nhận bằng "`<số tiền>` đồng cho bạn", vì chữ "donate" hay bị nghe sai; được tách ra khỏi câu nói đứng trước nó và luôn mở câu hỏi mới.
  - "anh ơi / chú ơi" chỉ tính khi ở đầu câu hoặc có em/cháu/con trong 3 chữ sau. Câu tự giới thiệu ("em 26 tuổi", "em đang là", "cho em hỏi") cũng là dấu hiệu mạnh.
  - Khi đang có câu trả lời, dấu hiệu yếu chỉ mở câu mới nếu nghe như người xem hỏi (có em/cháu/ạ, không có "mày", "tao", "anh em"). Riêng dấu "?" không đủ.
  - Câu không giống người xem hỏi → `unclear_question`. Một tin được đọc lại từ đầu → lấy lần đọc sau.
  - **Tiêu đề** (chủ dự án 2026-12-26: "rút ngắn vừa đủ, không cần cả câu hỏi"): câu vừa 2 dòng thì giữ nguyên; dài hơn thì engine chọn phần nói rõ nhất (chuyện gì + hỏi gì), chỉ cắt ở ranh giới vế câu, bỏ tuổi/lời chào/lời xin tư vấn, có thể bỏ đoạn giữa và thêm "?" cuối. Lời của người dẫn chen vào không tính. Không cắt được mới còn cờ `title_long`. Chữ đầy đủ vẫn ở `question.text`.
  - Câu trả lời kết thúc khi gặp chữ trong `answerEnd` ("tiếp tục này", "thôi được rồi"…) hoặc im ≥ 5 s sau khi đã trả lời ≥ `shortSec`. Phần còn lại vẫn được tìm tiếp và luôn hiện trong danh sách.
- Không có điểm số. `notSelected: "flag"` chỉ do `unclear_question`, `anti`, `one_liner`, `phone_call`; clip `over_3_min` vẫn được chọn sẵn.
- **Phần nói chuyện:** không xét từng mẫu riêng lẻ. Engine chọn cách chia ít mâu thuẫn nhất với cả dãy: mẫu sáng trong phần nói chuyện bị phạt nặng (chỉ hơi quá `darkBelow` thì phạt nhẹ hơn), mẫu tối ở phần khác bị phạt nhẹ, mỗi lần chuyển bị phạt một mức cố định. Kết quả: khoảng sáng rõ ≤ 30 s không cắt phần nói chuyện, khoảng tối < 75 s không tạo phần nói chuyện giả, trang nền tối dao động quanh ngưỡng thành một khoảng. Sau cùng nói chuyện < 60 s và khoảng khác < 30 s bị gộp. Mép dời ra ranh giới câu; lời đọc donate nằm < 5 s trước mép được tính vào phần nói chuyện.
- `sections.kind` `"game"` nghĩa là "không phải nói chuyện", gồm cả xem clip và màn hình kết thúc. `talk` bao từ câu hỏi đầu tới câu trả lời cuối nên có thể chứa khoảng `game` ở giữa; `proposals` và `longRanges` không lấy từ khoảng đó.
- **Bài hát** (kết luận từ chữ và độ to, không có bộ phân loại nhạc): (a) khoảng ≥ 4 s không chữ, hoặc chỉ có câu ảo giác, mà vẫn to; "to" = trên mức tiếng nói của chính buổi đó trừ 18 dB và trên −55 dB; hoặc (b) nốt kéo dài: trung bình ≥ 0,55 s mỗi chữ trên 5 chữ liền và ≥ 85 % thời gian to. Cộng lại ≥ 8 s là một bài. Là câu trả lời khi bắt đầu ≤ 15 s sau câu hỏi, hoặc ≤ 30 s sau chữ trong `songAnswer`. Vượt `maxSec` thì đoạn bỏ `reason:"song"` cắt phần đầu bài. Nhạc ≥ 20 s không trả lời câu nào kết thúc câu trả lời trước nó và thành mục `song_no_question`. Hạn chế: bài hát nhanh, nhiều chữ được coi là lời nói; nhạc nền nhỏ dưới giọng nói không bị nhận.
- **Cuộc gọi:** dấu hiệu duy nhất là chữ trong `phoneCall` (mặc định "alo") nằm trong câu trả lời → cờ `phone_call`, không chọn sẵn. `longRanges` bỏ từ câu có chữ đó tới hết câu trả lời. Không dùng dải tần điện thoại; cuộc gọi không ai nói "alo" sẽ không bị bắt.
- `longDrop`: bỏ từ câu có chữ đó tới khoảng nghỉ ≥ 1,5 s kế tiếp, tối đa 30 s.

### 17.4 Truy vấn
- `ac_talkshow_window({"fingerprint","startFl","endFl"})` ≤ 10 phút, dài hơn hoặc ngược → `bad_range`. `loudness.startFl` đã làm tròn xuống bước 10 ms. `words` là chữ thô (chưa áp `names`).
- `ac_talkshow_overview(engine, fingerprint, count)` → `{"durationFl","loudnessDb":[đỉnh mỗi phần],"brightness":[trung bình mỗi phần]}`, mỗi mảng `count` số (1–20000); `brightness` rỗng khi nguồn không có hình.

### 17.5 Lệnh `talkshow.build`
```json
{ "cmd": "talkshow.build", "mode": "highlight|long|source", "replace": false,
  "media": { "locator": "…", "probe": {} }, "liveDate": "2026-11-28",
  "crop": {"x": 0.0899, "y": 0, "w": 0.8202, "h": 1},
  "clips": [ {"startFl": 0, "endFl": 0, "cuts": [ {"startFl": 0, "endFl": 0} ], "title": "…"} ],
  "captions": true, "names": [] }
```
→ `{"mediaId","subclipIds":[…],"clips":[{"startFl","endFl","titleClipId","flags"}],"captions":n,"warnings":[…]}` (thời gian **timeline**).
- `media` như `media.add`. `clips` 1–200 mục, theo đúng thứ tự gửi; `cuts` chồng nhau được gộp. `mode:"source"` không cần `clips`.
- `highlight`: 1080×1920, 30 fps, nền đen; mỗi mục là các mảnh nối liền + một chữ tiêu đề phủ cả mục + một clip con. `long`, `source`: 1920×1080, giữ fps của dự án, không chữ, không phụ đề, không clip con.
- Mép làm tròn khung **ra ngoài**; đoạn bỏ ngắn hơn một khung không tạo mảnh mới. Trong `long`, hai đoạn sát nhau không lặp khung.
- `flags` mỗi mục: `no_title` (title rỗng; `titleClipId: null`), `title_too_long`. `warnings`: `no_transcript` khi `captions:true` mà kho không có transcript của nguồn (vẫn dựng, `captions: 0`).
- Phụ đề: kiểu `hl_sub_karaoke_v1`, 3 từ mỗi câu, tách ở chỗ nối mảnh; engine tự lấy chữ từ kho.
- Clip con có `talkshow: {"sourceStartFl","sourceEndFl"}`. `liveDate` lưu trong `highlight.liveDate` dạng `MMDDYYYY`.
- `replace:true` xoá mọi track, clip con, vùng; media cùng vân tay giữ nguyên `mediaId`; tuỳ chọn highlight giữ nguyên.
- Nguyên tử, 1 bước undo.
- Lỗi: `project_not_empty` (`INVALID_STATE`), `subclip_limit` (`INVALID_STATE`), `bad_command`, `no_video`, `subclip_too_short`, `clip_too_short`, `crop_*` (`INVALID_ARGUMENT`).

### 17.6 Lỗi

| Hàm | Mã | Lý do trong `ac_last_error_message` / JSON của task |
|---|---|---|
| `analyze_start` (ngay) | `INVALID_ARGUMENT` | `too_long` (> 4:00:00), `bad_params` |
| | `INVALID_STATE` | `no_audio` |
| `analyze_start` (task) | `MODEL_MISSING`, `NOT_FOUND`, `DISK_FULL`, `BUSY` | `model_missing`, `media_not_found`, `disk_full`, `busy` (chỉ khi còn khối phải nhận dạng) |
| `propose`, `window`, `overview` | `INVALID_STATE` | `not_analyzed` |
| `propose` | `INVALID_ARGUMENT` | `bad_params`, `bad_rules` |
| `window` | `INVALID_ARGUMENT` | `bad_params`, `bad_range` |

### 17.7 Số đo
Laptop phát triển Windows, bản Release.

| Việc | Đo được | Mục tiêu |
|---|---|---|
| `analyze` lần đầu, buổi live 1080p60 dài 2:40:55 | 703 s (13,7× thời gian thực) | 2 giờ ≤ 30 phút |
| `analyze` lần sau, cùng buổi | 0,35–0,76 s | ≤ 2 s |
| `propose` cùng buổi (22 405 chữ), gồm đo chữ tiêu đề | 0,36–0,67 s | ≤ 1 s |
| `propose` 4 giờ tổng hợp (47 435 chữ) | 0,50–0,87 s | ≤ 1 s |
| `window` 30 s / 10 phút | 2 ms / 21 ms | ≤ 20 ms |
| `overview` 2000 phần | 3 ms | |
| `talkshow.build` 40 mục, 3900 phụ đề | 0,27 s | ≤ 2 s |
| `talkshow.build` 1 mục, `replace` | 22 ms | |
