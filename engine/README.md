# Autocut engine (C++17)

Video engine của Autocut, gọi từ Flutter qua `dart:ffi`. Hợp đồng duy nhất với app là API C trong
[`include/autocut_engine.h`](include/autocut_engine.h) — đặc tả ở
[`docs/03-architecture/engine-api.md`](../docs/03-architecture/engine-api.md).

Trạng thái: **BE-1 (khung engine)** — đã có `api/` (handle engine, mã lỗi + thông điệp lỗi theo luồng,
phiên bản/ABI, sự kiện wakeup + poll, huỷ/đổi ưu tiên task, capabilities tối thiểu) và `core/`
(thời gian flicks, task queue có ưu tiên + huỷ, logger). Mọi hàm còn lại trong header **đã có symbol**
và trả `AC_ERR_NOT_IMPLEMENTED` kèm thông điệp nêu việc M1 sẽ làm (BE-2, BE-3…).
FFmpeg tuỳ chọn (`AC_WITH_FFMPEG=OFF` mặc định): không có FFmpeg thì engine vẫn build và test chạy đủ, `ac_media_probe_start` trả `AC_ERR_NOT_IMPLEMENTED`. Build kèm FFmpeg LGPL (Windows, dùng thư mục build riêng):

```
cmake --preset windows-msvc-debug -B build/windows-msvc-debug-ffmpeg -DAC_WITH_FFMPEG=ON -DAC_FFMPEG_ROOT=C:/dev/ffmpeg/9.1/lgpl -DAC_FFMPEG_FLAVOR=lgpl
cmake --build build/windows-msvc-debug-ffmpeg
ctest --test-dir build/windows-msvc-debug-ffmpeg
```
Các DLL FFmpeg (`<root>/bin/*.dll`) được chép cạnh file test sau khi build. Đo giải mã SW/HW trên file lớn: đặt `AC_BENCH_MEDIA=<file>` rồi chạy `ac_engine_unit_tests --gtest_filter=*Bench*`; đo tạo waveform: `AC_BENCH_AUDIO=<file audio dài>`; đo preview: `AC_BENCH_MEDIA=<file 1080p>` + `--gtest_filter=*BenchRender*`; phát + scrub (cần loa/thiết bị audio): `--gtest_filter=*BenchPlayback*`; xuất 1080p: `--gtest_filter=*BenchExport*`.

**BE-3 (model tài liệu)** — `src/model/`: kiểu bất biến chia sẻ cấu trúc (`types.h`), JSON vào/ra giữ nguyên trường lạ
(`json_io`), bộ sửa copy-on-write (`editor`), toàn bộ lệnh M1 (`commands`), phiên dự án có giao dịch/coalesce,
undo/redo ≥ 100 bước, revision và tập thay đổi (`session`). API C: `ac_project_create/close/execute/…`
(`src/api/api_project.cpp`).

**BE-4 (lưu/mở dự án)** — `src/persist/`: ghi bền (`file_io`: flush xuống đĩa, thay nguyên tử giữ `.prev`, khoá
`.lock` của HĐH), định dạng thư mục dự án (`project_store`: lưu/đọc có khôi phục `.tmp`/`.prev`, chặn bản quá mới,
khung migrate + `.v<N>.bak`, `summary.json`, nhân bản). `src/api/project_runtime`: luồng autosave mỗi dự án
(debounce mặc định 1,5 s, chậm nhất 5 s từ thay đổi đầu tiên) và kiểm media online/offline. File mẫu định dạng
cũ cho test migrate: `tests/fixtures/projects/v<N>/`.

## Cấu trúc

```
engine/
  include/autocut_engine.h   API C công khai (ABI 0.12)
  src/api/                   Lớp vỏ C: guard exception, lỗi thread-local, handle, hàng đợi sự kiện, stub
  src/core/                  flicks, task_queue + cancel, logger, json_util
  src/model/                 Tài liệu dự án, lệnh, giao dịch, undo/redo (BE-3)
  src/persist/               Lưu/mở thư mục dự án, ghi nguyên tử, khoá, summary, migrate (BE-4)
  src/package/               Container gói .acpkg: ZIP64 STORE, XXH3-128 + CRC-32, manifest, .part (BE-11); xuất/nhập dự án, kho media, dọn dẹp (F-073)
  tests/fixtures/            File mẫu (dự án theo từng formatVersion)
  src/version.h.in           -> build/<preset>/generated/ac_version.h ("0.1.0+<git hash>")
  cmake/                     Tuỳ chọn trình biên dịch, tích hợp FFmpeg (BE-2)
  src/media/                 Probe, vân tay media, decode SW/HW, chỉ mục keyframe (BE-2), thumbnail, waveform (BE-5)
  src/cache/                 Cache manager: khoá theo vân tay, LRU, hạn mức (BE-5)
  src/render/                Toán bố cục compositor, chọn lớp theo thời gian (BE-6, mọi nền tảng)
  src/gfx/                   Backend GPU: D3D11 (Windows) — compositor, upload khung, render target chia sẻ (BE-6)
  src/audio/                 Audio graph M1 (trộn, âm lượng, limiter), đọc audio FFmpeg, thiết bị ra miniaudio + đồng hồ phát (BE-7), nghe thử file, micro và thu âm (F-018, F-020; `AUTOCUT_MIC=null` = micro giả, test luôn dùng)
  src/export/                Export (BE-8): cài đặt + ước tính (thuần), encoder/mux FFmpeg, vòng xuất Windows
  tests/unit/                GoogleTest: dùng thẳng object của engine (truy cập API C++ nội bộ)
  tests/abi/                 Test trên DLL thật: mọi hàm AC_API đều được export; header biên dịch được bằng C
  CMakePresets.json          windows-msvc-*, macos-*, ios-release, android-arm64-release
```

## Build và chạy test trên Windows

Cần: Visual Studio 2026 (MSVC, Windows SDK 10.0.26100), CMake ≥ 3.25, Ninja, Git, mạng lần đầu
(FetchContent tải GoogleTest 1.17.0, nlohmann/json 3.12.0, xxHash 0.8.3 và zlib-ng 2.2.4, đều ghim SHA-256).
Bản iOS là thư viện tĩnh: app phải link thêm `libz-ng.a` (target `zlib` của zlib-ng) cùng `libautocut_engine.a`.

Mở **x64 Native Tools Command Prompt** (hoặc gọi `vcvars64.bat`), rồi:

```bat
call "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat"
cd engine
cmake --preset windows-msvc-debug
cmake --build --preset windows-msvc-debug
ctest --preset windows-msvc-debug
```

Release: thay `windows-msvc-debug` bằng `windows-msvc-release` (RelWithDebInfo).
Kết quả: `build/<preset>/bin/autocut_engine.dll` (+ `lib/autocut_engine.lib` để link).

Ghi chú:
- MSVC luôn được bật `/utf-8` (máy dev có thể chạy code page 932); thêm `/W4 /permissive- /Zc:preprocessor`.
  Bật `-DAC_WARNINGS_AS_ERRORS=ON` trong CI.
- Đường dẫn trong API là UTF-8; engine mở file qua `std::filesystem::path` (API wide trên Windows) —
  test dùng thư mục tên tiếng Việt để kiểm.
- Không có mạng: `-DAC_USE_SYSTEM_GTEST=ON` (cần GoogleTest cài sẵn) hoặc
  `-DFETCHCONTENT_SOURCE_DIR_GOOGLETEST=<thư mục nguồn googletest>`.

## Tuỳ chọn CMake

| Tuỳ chọn | Mặc định | Ý nghĩa |
|---|---|---|
| `AC_ENGINE_SHARED` | ON (iOS: OFF) | Thư viện chia sẻ (`.dll/.dylib/.so`); iOS dùng thư viện tĩnh |
| `AC_WITH_FFMPEG` | OFF | Link FFmpeg dựng sẵn: `-DAC_FFMPEG_ROOT=<prefix>` `-DAC_FFMPEG_FLAVOR=lgpl\|gpl` |
| `AC_BUILD_TESTS` | ON | Build test (bỏ qua khi cross-compile iOS/Android) |
| `AC_WARNINGS_AS_ERRORS` | OFF | `/WX` hoặc `-Werror` |
| `AC_USE_SYSTEM_GTEST` | OFF | `find_package(GTest)` thay vì FetchContent |

## Tài nguyên (font) và công cụ xem mẫu chữ

- Mô hình nhận dạng tiếng Việt (F-036, ~104 MB, `assets/asr/`) **không nằm trong git**: chạy `powershell -File tools/fetch_asr.ps1` một lần trước khi build; thiếu thì engine vẫn chạy và báo `AC_ERR_MODEL_MISSING`.
- Font chữ trên video (16 họ OFL, `assets/fonts/<họ>/`, kèm `OFL.txt`) được target `ac_resources` chép vào `build/<preset>/bin/resources/fonts`; engine tìm `<thư mục DLL>/resources` nếu `ac_engine_config.resources_dir` để trống. App phải phát hành thư mục `resources/fonts` cạnh DLL (macOS/iOS: trong bundle, truyền `resources_dir`).
- `bin/ac_text_dump.exe --out title.bmp` vẽ mẫu `hl_yellow_v1` với câu thử §13.3 trên canvas đen 1080×1920 (khung nguồn 16:9 tô xám), in JSON bố cục (dòng, bề rộng, cờ). Tuỳ chọn: `--font <tệp.ttf> --weight 800` hoặc `--family "Be Vietnam Pro"` (so font), `--size 72` (cỡ chữ ở canvas 1080, thay cỡ của mẫu; cỡ/font mặc định của tiêu đề nằm ở `title_defaults` trong `src/text/text_layer.h`), `--text "dòng 1 / dòng 2"`, `--preset hl_sub_karaoke_v1 --words "Chúc/mừng/nhé" --active 1`, `--width 720 --height 1280`, `--no-frame`.

## Nền tảng khác (chưa chạy thử — DevOps-1/CI)

```sh
cmake --preset macos-debug && cmake --build --preset macos-debug && ctest --preset macos-debug
cmake --preset ios-release && cmake --build --preset ios-release          # libautocut_engine.a
ANDROID_NDK_HOME=... cmake --preset android-arm64-release && cmake --build --preset android-arm64-release
```

## Quy ước code

- C++17, RAII, không exception qua ranh giới C: mọi hàm `AC_API` đi qua `ac::api::guard*`
  (exception → `AC_ERR_INTERNAL`/`AC_ERR_NO_MEMORY` + `ac_last_error_message`).
- Chuỗi/buffer trả cho host cấp bằng `malloc` (giải phóng bằng `ac_string_free` / `ac_event_dispose` /
  `ac_buffer_free`).
- Việc dài chạy bằng `ac_engine::start_task(kind, priority, body)`: luôn báo đúng một sự kiện kết thúc
  (`TASK_COMPLETED` / `TASK_FAILED` / `TASK_CANCELLED`); tiến độ qua `ProgressReporter` (≤ 10 sự kiện/s,
  gộp sự kiện tiến độ còn chờ trong hàng đợi).
- Thời gian: `int64` flicks (`core/flicks.h`), phép nhân-chia dùng trung gian 128-bit, có chế độ làm tròn.
- Comment/code bằng tiếng Anh; tài liệu bằng tiếng Việt.
