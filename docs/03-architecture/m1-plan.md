# Đề xuất kế hoạch M1 — chia việc Dev BE / Dev FE / DevOps

> Cập nhật: 2026-12-05 (r2) · Người viết: Dev BE · Trạng thái: **Đề xuất cho PM**
> M1 (backlog §4): F-001, F-002 (gồm MKV/FLV), F-003, F-005 (gồm sóng âm), F-006, F-007, F-008, F-013, F-014, F-023 — chạy trên **cả 4 nền tảng**.
> **r2 (2026-12-05) — ưu tiên nền tảng mới:** **iOS, macOS, Windows là chính; Android là phụ**; iOS trước mắt ký bằng **tài khoản Apple miễn phí**. Hệ quả cho kế hoạch:
> - Mốc kiểm tra (§4) **chặn** theo 3 nền tảng chính và 3 máy tham chiếu chính (iPhone 15 Pro Max, MacBook M1, i5-1135G7). Android vẫn build trong CI và chạy test từ CP0, đo trên S20 FE Exynos 990, nhưng lỗi/không đạt chỉ tiêu trên Android **không chặn** mốc — ghi vào danh sách nợ Android. **Đã chốt 2026-12-07 (PM trả lời):** đúng cách hiểu — Android phụ, mốc chỉ chặn theo iOS/macOS/Windows; Android được phát hành sau, bản tối thiểu = M1 + M2 + gói F-073 (chưa có AI nặng), bắt đầu sau khi MVP trên 3 nền tảng chính xong.
> - Thứ tự làm interop native trong S2: **Apple (iOS + macOS, chung Metal/CVPixelBuffer) → Windows (D3D11/DXGI) → Android**.
> - iOS cài qua Xcode, profile hết hạn **7 ngày** → Tester cài lại hằng tuần; không TestFlight (chi tiết `spikes.md` §"Tài khoản Apple miễn phí").
> - Máy dev Windows **có toolchain từ thứ 2 (2026-12-07)** → BE-1 bắt đầu được tại chỗ; trước đó chỉ làm tài liệu/header.
> Thời lượng ghi theo **tuần tương đối** (T0 = ngày bắt đầu M1), là ước lượng thô, giả định 1 người mỗi vai trò; điều chỉnh sau S1/S2.

## 1. Nguyên tắc
- **Mở khoá song song sớm**: API nháp đã có (`engine-api.md`) → Dev FE làm UI trên **engine giả** (fake) từ T0, không chờ engine thật.
- **Rủi ro trước**: S1 (FFmpeg) và S2 (preview trong Flutter) làm đầu tiên vì chặn toàn bộ M1.
- **Mỗi mốc chạy trên 4 nền tảng** (CI build cả 4), không dồn việc "port" về cuối; **đạt/không đạt chốt trên 3 nền tảng chính** (iOS, macOS, Windows), Android ghi nhận (r2).
- Spike S3 (ASR) bắt đầu ngay khi có dữ liệu Q-14, song song M1 (rủi ro cao nhất của M3).

## 2. Phân việc

### Dev BE (`engine/`, `docs/03-architecture/`)
| # | Việc | Tính năng | Phụ thuộc |
|---|---|---|---|
| BE-1 | Khung engine: CMake, `api/` (handle, lỗi, sự kiện wakeup+poll), `core/` (flicks, task queue, cancel, log), GoogleTest | — | DevOps-1 |
| BE-2 | Spike S1 cùng DevOps: tích hợp FFmpeg, probe, decode SW/HW, chỉ mục keyframe | F-002, F-007 | DevOps-2 |
| BE-3 | Model tài liệu: kiểu bất biến, lệnh M1 (§6.3 engine-api), giao dịch, undo/redo, unit test quy tắc nghiệp vụ | F-005, F-006, F-008, F-013, F-014, F-003 | BE-1 |
| BE-4 | Lưu/mở dự án: JSON v1, ghi nguyên tử + `.prev`, autosave, lock, summary, duplicate, relink, migrate khung | F-001 | BE-3 |
| BE-5 | Thumbnail + waveform đa mức (ADR-008) + cache manager | F-002, F-005 | BE-2 |
| BE-6 | Spike S2 cùng Dev FE: `gfx` + interop theo thứ tự **Apple (Metal) → Windows (D3D11) → Android (GLES/Vulkan)**, compositor (transform/crop/fit-fill/nền đen), text cơ bản | F-007, F-013, F-003 | BE-2, FE-3 |
| BE-7 | Playback: đồng hồ audio (miniaudio), lập lịch khung, scrub, step, audio graph M1 (âm lượng, tắt tiếng, trộn, limiter), thống kê | F-007, F-014 | BE-6 |
| BE-8 | Export: render offscreen, encoder HW/HĐH (mặc định) + tuỳ chọn x264/x265 (readback NV12), preset, AAC, mux MP4, ước tính, huỷ, capabilities | F-023 | BE-6, BE-7 |
| BE-9 | Đo hiệu năng trên 3 máy chính (iPhone 15 Pro Max, M1, i5-1135G7) + S20 FE (phụ), tối ưu, sửa lỗi Tester báo | Tất cả | BE-7, BE-8 |
| BE-10 | Song song (nếu có dữ liệu Q-14): spike S3 — **iPhone 15 Pro Max (Core ML/Metal) → M1 → i5**, Exynos phụ | F-036 (M3) | Q-14, app iOS ký được |
| BE-11 | Song song, thấp: viết bộ đọc/ghi ZIP64 + manifest của gói `.acpkg` (hàm thuần + fuzz) để S6 chạy sớm ở M2 | F-073 (M3) | BE-1, ADR-010 |

### Dev FE (`app/`)
| # | Việc | Tính năng | Phụ thuộc |
|---|---|---|---|
| FE-1 | Khung app Flutter 4 nền tảng, theme/design tokens, điều hướng (Home, Editor, Export) | — | DevOps-1 |
| FE-2 | `EngineApi` + **FakeEngine** (Dart, mô phỏng sự kiện/tiến độ/JSON dự án theo `engine-api.md`) | — | engine-api.md 0.1 |
| FE-3 | Plugin `autocut_native` (texture, URI resolver, vòng đời) — làm cùng BE trong S2 | F-007 | — |
| FE-4 | Màn danh sách dự án, tạo/đổi tên/nhân bản/xoá, chọn tỉ lệ | F-001, F-003 | FE-2 |
| FE-5 | Import (picker từng nền tảng, kéo thả desktop, quyền thư viện mobile), kho media, lỗi file | F-002 | FE-2 |
| FE-6 | Timeline CustomPainter: track, clip, dải thumbnail, waveform, zoom/cuộn/snap, kéo thả, chọn nhiều — ≥ 30 fps với 200 clip | F-005 | FE-2 |
| FE-7 | Thao tác: split/trim/xoá/nhân bản, undo/redo + phím tắt, transform/crop trên preview, âm lượng/tắt tiếng/tách audio | F-006, F-008, F-013, F-014 | FE-6 |
| FE-8 | Preview: Texture widget, thanh phát, scrub, step, toàn màn hình | F-007 | FE-3, BE-7 |
| FE-9 | Export UI: tuỳ chọn, ước tính, tiến độ, huỷ, lưu vào thư viện (mobile)/thư mục (desktop), wakelock | F-023 | BE-8 |
| FE-10 | Chuyển FakeEngine → FFI thật theo từng phần khi BE xong | — | BE-* |

### DevOps (`.github/`, `docs/05-devops/`)
| # | Việc | Phụ thuộc |
|---|---|---|
| DevOps-1 | Môi trường dev chuẩn (Flutter ghim phiên bản, CMake, NDK, Xcode, MSVC); CI build app + engine 4 nền tảng (máy dev Windows hiện chưa có toolchain → CI là nguồn build chính) | — |
| DevOps-2 | Script build FFmpeg hai flavor `lgpl`/`gpl` (x264/x265) (ADR-002 §1.4, §3), artifact có checksum, kiểm cờ giấy phép theo flavor | — |
| DevOps-3 | Tích hợp engine (`.dll/.framework/.so`) + FFmpeg vào app Flutter 4 nền tảng (plugin), ký app: **iOS bằng Personal Team (tài khoản miễn phí, profile 7 ngày)**; macOS "Sign to Run Locally"/Apple Development (chưa notarize được); Android keystore | DevOps-1/2, FE-3 |
| DevOps-4 | Phân phối nội bộ: iOS **cài qua Xcode** (hướng dẫn cài lại hằng tuần, không TestFlight/ad-hoc khi chưa có tài khoản trả phí); macOS bản build + hướng dẫn bỏ quarantine; bộ cài Windows; APK nội bộ (phụ) | DevOps-3 |
| DevOps-5 | CI chạy unit test engine (+ ASan/UBSan trên Linux/macOS), lưu artifact log/symbol crash | BE-1 |

## 3. Thứ tự và phụ thuộc

```mermaid
flowchart LR
  D1["DevOps-1<br/>toolchain + CI"] --> BE1["BE-1 khung engine"]
  D1 --> FE1["FE-1 khung app"]
  D2["DevOps-2<br/>build FFmpeg"] --> BE2["BE-2 S1 media"]
  BE1 --> BE2
  BE1 --> BE3["BE-3 model + undo"]
  BE3 --> BE4["BE-4 lưu/mở"]
  BE2 --> BE5["BE-5 thumb + waveform"]
  BE2 --> BE6["BE-6 S2 GPU + interop"]
  FE3["FE-3 plugin native"] --> BE6
  BE6 --> BE7["BE-7 playback + audio"]
  BE7 --> BE8["BE-8 export"]
  FE2["FE-2 FakeEngine"] --> FE4["FE-4 dự án"] & FE5["FE-5 import"] & FE6["FE-6 timeline"]
  FE6 --> FE7["FE-7 thao tác"]
  BE7 --> FE8["FE-8 preview"]
  BE8 --> FE9["FE-9 export UI"]
  D2 --> D3["DevOps-3 tích hợp + ký"] --> D4["DevOps-4 phân phối"]
  BE8 --> BE9["BE-9 đo & tối ưu"]
  FE9 --> CP5
  BE9 --> CP5["CP5 M1 xong"]
```

## 4. Mốc kiểm tra (checkpoint)

| Mốc | Tuần (ước lượng) | Tiêu chí kiểm tra | Ai xác nhận |
|---|---|---|---|
| **CP0 — Khung chạy** | T0+2 | CI build app + engine rỗng trên 4 nền tảng; Dart gọi `ac_get_version_string` qua FFI trên cả 4 (iPhone cài bằng tài khoản miễn phí); FakeEngine chạy | DevOps, PM |
| **CP1 — Media cơ bản (S1 xong)** | T0+4 | Probe/import file mẫu (gồm MKV/FLV 4 giờ, HEIC, quay dọc) trên 4 nền tảng; thumbnail + waveform hiện trên timeline (dữ liệu thật); số liệu S1 ghi vào `spikes.md` | Dev BE, Tester |
| **CP2 — Preview (S2 xong)** | T0+6 | Texture trong Flutter 4 nền tảng; phát 1 lớp 1080p30 có tiếng; scrub; quyết định sokol/tự viết | Dev BE, Dev FE |
| **CP3 — Dựng được** | T0+8 | Tạo dự án → import → sắp xếp, split/trim/xoá/nhân bản, transform/crop/fit-fill, âm lượng/tách audio, undo/redo 100 bước, autosave (kill app mất ≤ 5 s), relink thiếu file | Tester (test case M1) |
| **CP4 — Xuất được** | T0+10 | Export MP4 H.264/AAC 720p–4K (theo khả năng máy), tiến độ/ETA/huỷ ≤ 2 s; file phát được trên trình phát mặc định 4 nền tảng; preview khớp export (so khung) | Tester |
| **CP5 — M1 đạt chỉ tiêu** | T0+12 | Đo trên 3 thiết bị chính (iPhone 15 Pro Max, M1, i5-1135G7) — **bắt buộc đạt**; S20 FE ghi nhận, lệch chỉ tiêu vào nợ Android: NFR-02 (3 lớp, rớt ≤ 5%), F-002 (import 10 phút ≤ 3 s, 4 giờ ≤ 10 s), F-005 (waveform ≤ 10/20 s), F-007 (tua ≤ 1 s, phát ≤ 500 ms), F-008 (≤ 300 ms với 200 clip), F-023 (60 s ≤ 60 s); không còn bug mức cao | Tester, PM |

Nếu S1/S2 không đạt ở CP1/CP2 **trên nền tảng chính** → PM họp quyết: proxy bắt buộc trên mobile, giảm chỉ tiêu tạm thời, hoặc đổi phương án ADR-003. Không đạt chỉ trên Android → ghi nợ, không dừng mốc.

## 5. Việc song song cho M2/M3 trong thời gian M1
- **S3 (ASR)** ngay khi có Q-14 — rủi ro cao nhất của MVP (F-036 Must); đo trước trên **iPhone 15 Pro Max** (whisper large-v3-turbo + Core ML/ANE), rồi M1, i5; Exynos 990 phụ.
- **S4 (tách nguồn)** từ khoảng T0+6 (backlog: "spike nên bắt đầu từ M1/M2" vì F-051 "Chỉ giọng" là mặc định ở M2).
- ADR-008 phần biên từ: viết hàm thuần + unit test sớm (không phụ thuộc GPU).
- **S6 (gói dự án F-073, ADR-010)** ở M2: bộ ZIP64 + stream copy "Chỉ đoạn được dùng" — không phụ thuộc AI.
- **F-071 (M3)**: hàm thuần dựng keyframe âm lượng theo cảnh (`engine-api.md` §14) + unit test viết sớm được; phần nhận lời nói phụ thuộc S3.

## 6. Cần PM/chủ dự án quyết trước T0
1. ~~Biến thể Galaxy S20 FE~~ — **đã chốt 2026-12-04: Exynos 990 (Mali-G77 MP11)**. Còn cần: RAM thực của máy team (6 hay 8 GB).
5. ~~Kênh phân phối nội bộ iOS~~ — **trước mắt tài khoản Apple miễn phí (2026-12-05)**, cài qua Xcode → FFmpeg `gpl` dùng được trên iOS. Còn mở: khi nào chuyển tài khoản trả phí (TestFlight/ad-hoc 1 năm, notarize macOS, entitlement bộ nhớ lớn nếu S3 cần); Android: gửi APK (Đã chốt 2026-12-05); bản Android đầu không đóng gói mô hình ASR (overview §3.8, chốt 2026-12-07).
2. Phiên bản Flutter ghim (Dev FE + DevOps).
3. Vị trí/chủ sở hữu package downloader Dart (ADR-007) và plugin `autocut_native` (đề xuất: Dev FE sở hữu, Dev BE viết phần interop).
4. Lịch có bộ dữ liệu Q-14/Q-16.
