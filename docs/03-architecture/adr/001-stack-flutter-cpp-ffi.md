# ADR-001: Ngôn ngữ và stack — Flutter + C++17 + dart:ffi

- Trạng thái: **Đề xuất (xác nhận lại quyết định đã chốt trong CLAUDE.md)**
- Ngày: 2026-12-04 · Người viết: Dev BE
- Liên quan: overview.md §1–§2, ADR-003, engine-api.md

## Bối cảnh
CLAUDE.md đã chốt: UI Flutter (Dart, Riverpod), engine C++17 + FFmpeg, gọi qua `dart:ffi`, chạy Windows/macOS/iOS/Android cùng lúc. ADR này kiểm tra lại quyết định trên các yêu cầu cụ thể: preview GPU 1080p30 3 lớp (NFR-02), AI offline (F-036, F-056), export nhất quán đa nền tảng (G4/NFR-08), app nội bộ phát hành cùng lúc 4 nền tảng.

## Phương án

| | A. Flutter + C++ qua FFI (đã chốt) | B. Flutter + engine native riêng từng nền tảng (AVFoundation / MediaCodec / Media Foundation) | C. Toàn bộ C++/Qt (UI QML) | D. Flutter + Rust qua FFI |
|---|---|---|---|---|
| Dùng chung mã engine | ~90% (trừ interop GPU/HW) | Thấp: 3 engine khác nhau | Cao | ~90% |
| Preview = export trên mọi nền tảng | Có (cùng render graph) | Khó (3 cách tổng hợp khác nhau) | Có | Có |
| Hệ sinh thái AI (whisper.cpp, ONNX Runtime, ggml) | Gốc C/C++ — gọi trực tiếp | Phải bọc nhiều lần | Gốc C++ | Qua binding, thêm lớp |
| FFmpeg | Gọi trực tiếp | Không cần / phải bọc | Trực tiếp | Qua `ffmpeg-sys` |
| UI đa nền tảng, mobile mượt | Tốt | Tốt (Flutter) | Mobile kém hơn, giấy phép Qt (LGPL/thương mại) cần xem | Tốt |
| Nhân lực/agent hiện có | Khớp (dev-fe Flutter, dev-be C++) | | Phải đổi đội FE | Phải học Rust |

## Quyết định đề xuất
**Giữ phương án A.** Bổ sung các quy ước sau để giảm rủi ro FFI:

1. **API C thuần**, không lộ kiểu C++ (`extern "C"`, handle mờ, số nguyên cố định độ rộng, struct có `struct_size` để mở rộng). Bắt mọi exception tại ranh giới API → mã lỗi.
2. **Bindings sinh tự động** bằng `ffigen` từ `engine/include/autocut_engine.h`; header phải "thân thiện ffigen" (không macro phức tạp, không bitfield, không union).
3. **Callback từ luồng engine** chỉ dùng một cơ chế: *wakeup* đăng ký bằng `NativeCallable.listener` (Dart ≥ 3.1), dữ liệu kéo bằng `ac_engine_poll_event`. Không truyền con trỏ tạm vào callback (callback listener chạy bất đồng bộ — con trỏ tạm sẽ treo).
4. **Hàm nóng** (vị trí playhead, đọc waveform) khai báo `isLeaf: true` phía Dart; buffer do Dart cấp phát và truyền vào (không cấp phát qua ranh giới mỗi khung).
5. **Khung hình preview không qua Dart**: plugin native của app gắn texture Flutter với output của engine (ADR-003).
6. Engine C++17 (không C++20) để tương thích NDK/Xcode/MSVC hiện hành mà không rủi ro; build bằng CMake; một thư viện động duy nhất `autocut_engine` (`.dll` / `.dylib` hoặc framework / `.so`) + FFmpeg dạng thư viện động.

## Hệ quả
- Tích cực: một engine, một bộ test, preview = export; tận dụng thư viện AI C/C++.
- Tiêu cực: lớp interop GPU/HW riêng từng nền tảng vẫn cần (khoảng 10–15% mã engine); debug xuyên FFI khó hơn (crash native làm sập app) → cần log native + crash reporter (DevOps chọn, ví dụ Crashpad/Sentry Native — cần xem giấy phép và chính sách nội bộ, không gửi dữ liệu media).
- Plugin nền tảng (texture, URI resolver) nằm trong `app/` → Dev FE sở hữu, Dev BE cung cấp mã mẫu.

## Rủi ro
| Rủi ro | Giảm thiểu |
|---|---|
| Crash native giết cả app (mất công) | Autosave ≤ 5 s (F-001); engine không ném exception qua FFI; ASan/UBSan trong CI cho unit test |
| Thay đổi API texture của Flutter (Impeller, SurfaceProducer trên Android) | Ghim phiên bản Flutter; spike S2 trên đúng phiên bản dùng |
| iOS không cho nạp mã động ngoài app bundle | Engine + FFmpeg đóng gói dạng framework trong app (được phép); không tải mã thực thi lúc chạy |

## Việc cần spike
- S2 (preview GPU trong Flutter) kiểm chứng điểm 3–5 trên 4 nền tảng.
- Thử `ffigen` trên bản nháp header (Dev FE), báo lại chỗ không sinh được.
