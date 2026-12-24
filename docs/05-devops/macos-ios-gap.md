# Còn thiếu gì để chạy trên macOS và iOS

> Cập nhật: 2026-12-24 · Phụ trách: DevOps · Cách rà: đọc CMake, nguồn engine, plugin Flutter và cấu hình Xcode trong repo. **Chưa có lần build nào trên Mac**; mục ghi "(kiểm)" là suy luận cần build thật để xác nhận.
> CI liên quan: [`ci-plan.md`](ci-plan.md) · Cài máy Mac: [`setup.md`](setup.md) mục 5

## 1. Tóm tắt

- Phần lõi (dự án, lệnh sửa, undo, lưu file, gói `.acpkg`, phụ đề, chữ, trộn âm thanh) đã có nhánh mã cho macOS. Cấu hình **không FFmpeg** không có lỗi chặn nào nhìn thấy được khi đọc mã, miễn là build một kiến trúc. CI dùng đúng cấu hình này.
- **Chưa xem trước và chưa xuất được video trên Apple**: hai phần này chỉ viết cho Windows (Direct3D 11). Đây là việc lớn nhất.
- **Chưa có FFmpeg cho Apple**, và plugin Flutter chưa kèm engine cho macOS/iOS.
- iOS còn thêm một lỗi biên dịch chắc chắn ở phần âm thanh (mục B2).

Khi thiếu các phần trên, engine trả `AC_ERR_NOT_IMPLEMENTED`, không treo hay sập.

## 2. Việc cần làm

"Người làm" theo phân vai trong `CLAUDE.md`. Mã B = build, G = đồ hoạ/xuất, F = FFmpeg, A = app, S = nhận dạng giọng nói.

### 2.1 Build engine (nhỏ, làm trước)

| Mã | File | Vấn đề | Cần thay bằng | Người làm |
|---|---|---|---|---|
| B1 | `engine/CMakePresets.json` (`macos-base`) | Preset đòi `arm64;x86_64` trong một lần build. zlib-ng 2.2.4 chỉ nhận kiến trúc đầu tiên (`cmake/detect-arch.cmake`) rồi thêm mã ARM vào cả phần x86_64, nên build universal sẽ lỗi | Preset `macos-debug` chỉ `arm64`. Bản phát hành: build riêng từng kiến trúc rồi ghép bằng `lipo`. Đã chốt 2026-12-24: vẫn hỗ trợ Mac Intel | dev-be |
| B2 | `engine/src/audio/miniaudio_impl.c`, `engine/CMakeLists.txt` | Trên iOS miniaudio dùng `AVFoundation` (Objective-C), không biên dịch được dưới dạng `.c` | Với iOS: `enable_language(OBJC)` và đặt `LANGUAGE OBJC` cho file này (hoặc thêm file `.m` riêng); link `AVFoundation`, `AudioToolbox`, `CoreFoundation` | dev-be |
| B3 | `engine/CMakeLists.txt` | Framework Apple chỉ khai cho `autocut_engine_obj`; target `autocut_engine` lấy object qua `$<TARGET_OBJECTS>` nên không được link theo. macOS hiện không vướng vì miniaudio tự nạp framework lúc chạy; sẽ lỗi khi thêm Metal/VideoToolbox | Khai lại framework cho `autocut_engine`, như đang làm với `d3d11` cho Windows | dev-be |
| B4 | `engine/CMakeLists.txt` | `ac_text_dump` luôn được build, kể cả iOS, nơi nó thành một app cần ký | Bọc `if(NOT CMAKE_SYSTEM_NAME MATCHES "iOS\|Android")` | dev-be |
| B5 | `engine/tests/unit/test_text.cpp` (`TextRender.GoldenHashes`) | So đúng từng bit với kết quả ghi trên Windows x64; số thực trên arm64 có thể làm tròn khác (kiểm) | Bộ giá trị riêng cho từng nền tảng, hoặc so ảnh có dung sai. CI đang chạy test này ở bước riêng, không tính vào kết quả | dev-be |
| B6 | `engine/CMakeLists.txt` (`ac_resources`) | Font được chép vào `bin/resources`, còn `.dylib` nằm ở `lib/`. Engine tìm `resources` cạnh thư viện nên không thấy font khi nạp dylib trực tiếp | Chép thêm vào `lib/resources` trên Apple, hoặc luôn truyền `resources_dir` (xem A3) | dev-be |
| B7 | `engine/src/cache/cache_manager.cpp` | Hạn mức cache 4 GB cho iOS dựa vào `AC_PLATFORM_IOS`, macro này không được định nghĩa ở đâu, nên iPhone dùng mức 20 GB của máy tính | Dùng `<TargetConditionals.h>` và `TARGET_OS_IPHONE` | dev-be |
| B8 | `engine/src/export/encoder.cpp` | Dùng `TARGET_OS_IPHONE` nhưng không include `<TargetConditionals.h>`; nếu header khác không kéo theo thì iPhone bị coi là máy tính và x265 được bật | Thêm include | dev-be |
| B9 | `engine/include/autocut_engine.h`, `engine/src/asr/profanity.cpp`, `engine/src/api/api_asr.cpp` | Đọc thử bằng clang trên Windows (toàn bộ `src/` không cần FFmpeg, bản a6424c1): không có lỗi biên dịch, chỉ có cảnh báo `/*` lồng trong chú thích (header, dòng 168), thiếu giá trị khởi tạo `prev` (`profanity.cpp`), biến không dùng `from_fl`/`to_fl` (`api_asr.cpp`). Nhánh mã riêng của Apple và libc++ chưa kiểm được bằng cách này | Dọn cảnh báo trước khi bật `AC_WARNINGS_AS_ERRORS` cho macOS. Không chặn build | dev-be |

### 2.2 FFmpeg cho Apple

| Mã | File | Vấn đề | Cần thay bằng | Người làm |
|---|---|---|---|---|
| F1 | `scripts/ffmpeg/` | Chỉ có script cho Windows | `build-apple.sh` + `flags/macos.txt`, `flags/ios.txt`: clang, `--enable-videotoolbox`, hwaccel `h264/hevc/vp9_videotoolbox`, encoder `h264_videotoolbox`, `hevc_videotoolbox`. Dùng lại `versions.env` và `flags/common.txt` | devops |
| F2 | như trên | iOS chỉ cho nhúng thư viện động dạng framework có ký | Đóng 5 thư viện thành XCFramework (iPhone arm64 + simulator arm64); macOS dùng `.dylib` với install name `@rpath/...` | devops |
| F3 | `engine/cmake/AutocutFFmpeg.cmake` | Khi build cho iOS, CMake có thể chỉ tìm thư viện trong SDK và bỏ qua `AC_FFMPEG_ROOT` (kiểm) | Thêm `NO_CMAKE_FIND_ROOT_PATH` cho `find_path`/`find_library` | dev-be |

### 2.3 Xem trước và xuất video

Các file dưới đây bị bọc trong `#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)`.

| Mã | File | Vấn đề | Cần thay bằng | Người làm |
|---|---|---|---|---|
| G1 | `engine/src/gfx/d3d11_compositor.{h,cpp}` | Toàn bộ là D3D11, shader HLSL | Tách giao diện chung (context, tải khung hình, ghép lớp, đổi sang NV12, đọc pixel); thêm `metal_compositor.mm` với shader MSL. Khung từ VideoToolbox là `CVPixelBuffer`, đưa vào Metal qua `CVMetalTextureCache`. Phải có cả bo góc và viền vùng (F-064) | dev-be |
| G2 | `engine/src/render/timeline_renderer.{h,cpp}` | Logic chung nhưng gọi thẳng kiểu `D3D11Context` và chỉ mở cho Windows | Đổi sang giao diện ở G1, bỏ điều kiện `_WIN32` | dev-be |
| G3 | `engine/src/api/api_preview.cpp` | Cần `windows.h`, `timeBeginPeriod`; chỉ nhận đầu ra DXGI | Bọc riêng phần đồng hồ Windows; hỗ trợ `AC_OUTPUT_APPLE_PIXEL_BUFFER`, trả `CVPixelBufferRef` từ `ac_preview_acquire_frame` | dev-be |
| G4 | `engine/src/export/exporter.{h,cpp}`, `engine/src/api/api_export.cpp` | Vòng xuất phần lớn dùng chung nhưng tạo D3D11 trực tiếp | Dùng giao diện ở G1 | dev-be |
| G5 | `engine/src/export/encoder.cpp` | Tên encoder VideoToolbox đã có, nhưng chưa có tuỳ chọn riêng, và bản LGPL không có đường lùi phần mềm trên Apple (Windows có) | Thêm tuỳ chọn cho `*_videotoolbox`; thử `h264_videotoolbox` với `allow_sw=1`, hoặc dùng bản GPL có x264. Vẫn báo rõ cho người dùng khi phải chuyển | dev-be |
| G6 | `engine/src/api/api_engine.cpp` (`ac_engine_set_app_state`) | Mới ghi log; chưa tạm dừng và tiếp tục xuất khi rời app trên iPhone | Làm theo ADR-011, sau G4 | dev-be |
| G7 | `engine/tests/unit/test_preview.cpp`, `test_export.cpp` | Test xem trước/xuất chỉ có trên Windows; trên Apple có test khẳng định "chưa hỗ trợ" | Mở test cho Metal, gỡ `NotAvailableOnThisBuild` khi G3 xong | dev-be |

Âm thanh **không cần viết lại**: engine dùng miniaudio, trên Windows là WASAPI, trên Apple là Core Audio. iOS cần B2 và cấu hình phiên âm thanh (kiểm trên máy thật).

### 2.4 App Flutter

| Mã | File | Vấn đề | Cần thay bằng | Người làm |
|---|---|---|---|---|
| A1 | `app/packages/autocut_engine_native/pubspec.yaml` | Chỉ khai `windows` | Thêm `macos`, `ios`; mã Swift/ObjC++ cài `FlutterTexture` với kênh `autocut/preview`. Dùng Swift Package vì dự án Xcode đang theo Swift Package, không có Podfile | dev-fe + devops |
| A2 | như trên + `app/lib/core/engine/ffi_engine.dart` | App mở `autocut_engine.framework/autocut_engine`, còn CMake tạo `libautocut_engine.dylib` (iOS: `.a`) | Đóng engine thành XCFramework: macOS và iOS đều là framework động. iOS cần đặt `AC_ENGINE_SHARED=ON`; nếu giữ thư viện tĩnh thì phải đổi sang `DynamicLibrary.process()` và giữ symbol khỏi bị lược | devops + dev-fe |
| A3 | nơi app tạo cấu hình engine | Chưa nơi nào truyền `resourcesDir`; trong framework, engine sẽ tìm sai chỗ | Đưa `engine/assets/fonts` vào bundle và truyền đường dẫn | dev-fe |
| A4 | `app/macos/Runner/*.entitlements` | Đang bật sandbox với quyền **chỉ đọc** file người dùng chọn: không ghi được video xuất ra, mở lại dự án mất quyền đọc media, công cụ `autocut` ở ngoài không thấy dữ liệu app | App nội bộ, không lên App Store: đề xuất **tắt sandbox** cho macOS. Cần chủ dự án đồng ý. Nếu giữ thì phải thêm quyền ghi và security-scoped bookmark | dev-fe |
| A5 | `app/packages/autocut_control/lib/src/discovery.dart` | macOS giới hạn đường dẫn unix socket 103 byte. Đường dẫn hiện tại dài 98 ký tự cộng tên tài khoản (pid 5 chữ số), nên **tên tài khoản từ 6 ký tự là lỗi**; có sandbox thì luôn lỗi | Đặt socket ở thư mục ngắn, riêng của người dùng (ví dụ thư mục con quyền 0700 trong `$TMPDIR`), vẫn ghi đường dẫn vào file instance | dev-fe |
| A6 | `app/macos/Runner.xcodeproj` | Công cụ dòng lệnh `autocut` mới được build trong CMake của Windows | Thêm bước build `dart compile exe` và chép vào bundle | devops |
| A7 | `app/ios/Runner/Info.plist`, `app/macos/Runner/Info.plist` | Chưa khai loại file `.acpkg` | Khai UTI và document type; iOS thêm `LSSupportsOpeningDocumentsInPlace` (F-073) | dev-fe |
| A8 | `engine/src/text/font.cpp` (`scan_system_dirs`) | macOS quét thư mục (tạm); iOS không có font hệ thống đáng tin cậy, sandbox làm `HOME` trỏ sai | Liệt kê bằng CoreText | dev-be |
| A9 | plugin iOS | Engine đã có `platform_open_fn` để mở file qua bookmark nhưng app chưa cài | Cài trong plugin iOS | dev-fe |

### 2.5 Nhận dạng giọng nói

| Mã | File | Vấn đề | Cần thay bằng | Người làm |
|---|---|---|---|---|
| S1 | `engine/assets/asr/bundle.json` | Chỉ khai thư viện Windows; trên macOS engine báo `unsupported_platform` | Thêm `libsherpa-onnx-c-api.dylib` và `libonnxruntime*.dylib` với `"os": "macos"`. Bản phát hành sherpa-onnx v2.0.4 có gói macOS arm64 và universal2 | dev-be |
| S2 | `engine/tools/fetch_asr.ps1` | Chỉ chạy trên Windows, không lọc theo `os` | Thêm `fetch_asr.sh`; cả hai script chỉ tải file đúng hệ điều hành | dev-be |
| S3 | `engine/src/asr/sherpa_recognizer.cpp` | iOS bị coi là `macos`; iOS không cho nạp thư viện rời ngoài bundle. Danh sách file của v2.0.4 không có gói iOS | Tự build sherpa-onnx + ONNX Runtime thành XCFramework; thêm nhánh `ios` | dev-be + devops |

## 3. Thứ tự làm

1. **Đẩy code để CI chạy**, sửa lỗi biên dịch lộ ra; làm B1, B5, B6. Kết quả: job `engine-macos` xanh.
2. B2, B4, B7, B8. Thêm bước build preset `ios-release` vào CI.
3. F1–F3 và B3. Kết quả: engine macOS có FFmpeg; đọc file, thumbnail, sóng âm chạy bằng test.
4. A1–A3 với xem trước còn báo "chưa hỗ trợ", cùng A4 và A5. Kết quả: app macOS mở được với engine thật.
5. G1–G3 (Metal), rồi G4, G5, G7. Kết quả: xem trước và xuất trên macOS.
6. Đưa sang iPhone: engine + FFmpeg dạng XCFramework, A7, A9, G6.
7. S1, S2 cho macOS; S3 cho iOS. A6, A8.

Bước 5 lớn nhất và quyết định lịch. S1–S2 có thể làm bất cứ lúc nào sau bước 3.

## 4. Kiểm được ở đâu

| Nội dung | CI macOS (máy ảo) | Cần máy thật |
|---|---|---|
| Biên dịch engine macOS, iOS, simulator | Được | |
| Test lõi, gói dự án, chữ, trộn âm, API C | Được (đang chạy, macOS arm64) | |
| Build FFmpeg, XCFramework | Được | |
| `flutter analyze`, `flutter test` | Được (mới bật analyze) | |
| `flutter build macos`, `flutter build ios --no-codesign` | Được, sau A1–A2 | |
| Đọc file bằng FFmpeg phần mềm | Được, sau F1 | |
| Metal: đúng hình | Một phần, tuỳ GPU ảo của runner (kiểm) | MacBook M1 |
| Giải mã/mã hoá VideoToolbox, tốc độ, độ mượt | Không đủ tin cậy | MacBook M1, iPhone 15 Pro Max |
| Âm thanh ra loa, lệch tiếng/hình | Không | MacBook M1, iPhone |
| Cài app bằng Apple ID miễn phí, hết hạn 7 ngày | Không | Mac có Xcode + iPhone |
| Tạm dừng/tiếp tục xuất khi rời app, nhiệt, RAM | Không | iPhone |
| Gatekeeper, quyền thư mục, công cụ `autocut` + trợ lý AI | Không | MacBook M1 |

Không đăng ký máy Mac của team làm self-hosted runner: repo công khai, người ngoài có thể gửi pull request chạy mã trên máy đó.

## 5. Cần chủ dự án quyết

1. Tắt sandbox cho bản macOS (A4)? Đề xuất: tắt.
2. ~~Có cần chạy trên Mac chip Intel không (B1)?~~ **Đã chốt 2026-12-24: có.** Mọi phần native (engine, FFmpeg, sherpa-onnx, onnxruntime) phải có đủ `arm64` và `x86_64`; build riêng từng kiến trúc rồi ghép bằng `lipo`. Cần một máy Mac Intel thật để kiểm xem trước, xuất và tốc độ nhận dạng giọng nói.
