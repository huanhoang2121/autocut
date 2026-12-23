# Kế hoạch spike kỹ thuật

> Cập nhật: 2026-12-05 (r3) · Người viết: Dev BE
> Thiết bị tham chiếu (PRD 6.1): **MacBook Pro M1 16 GB**, **laptop i5-1135G7 Iris Xe 16 GB**, **iPhone 15 Pro Max**, **Galaxy S20 FE bản Exynos 990** (đã xác nhận 2026-12-04; GPU Mali-G77 MP11; cần xác nhận RAM 6 hay 8 GB).
> Sửa đổi r3 (2026-12-05) — **ưu tiên nền tảng mới (quyết định chủ dự án 2026-12-05): iOS, macOS, Windows là nền tảng chính; Android là phụ; iOS trước mắt ký bằng tài khoản Apple miễn phí.** Hệ quả: (1) mọi spike đo và **chốt đạt/không đạt** theo thứ tự **iPhone 15 Pro Max → MacBook M1 → i5-1135G7**; **S20 FE Exynos 990 xuống "phụ"**: vẫn đo, ghi kết quả, nhưng không đạt trên Exynos **không chặn** chọn phương án — thay vào đó đề xuất giới hạn/chỉ tiêu riêng cho Android; (2) S3/S4 ưu tiên tăng tốc **Core ML (ANE) + Metal**; (3) thêm mục "Tài khoản Apple miễn phí" và "Đóng gói mô hình lớn trên iOS"; (4) thêm **S6 — Gói dự án** (F-073, ADR-010).
> Sửa đổi r2 (2026-12-04): thêm ghi chú thiết bị Exynos; S1 thêm flavor `gpl` + x264/x265; S3/S4 thêm so sánh backend trên Exynos và nạp mô hình đóng gói; S5 thêm phát hiện "trình tải lỗi thời".

## Thứ tự thiết bị khi đo (từ r3)

| Ưu tiên | Thiết bị | Vai trò trong quyết định | Backend AI ưu tiên thử |
|---|---|---|---|
| 1 | **iPhone 15 Pro Max** (A17 Pro, 8 GB RAM, ANE 16 nhân) | Máy mobile **chính** — chỉ tiêu mobile chốt trên máy này | Core ML (encoder Whisper trên ANE), Metal (ggml) cho decoder; ORT CoreML EP cho tách nguồn |
| 2 | **MacBook Pro M1 16 GB** | Desktop chính (macOS) | Metal + Core ML/ANE |
| 3 | **i5-1135G7 Iris Xe 16 GB** | Desktop chính (Windows) — máy desktop yếu nhất | CPU AVX2/AVX-512 (Tiger Lake có AVX-512), OpenVINO (encoder), Vulkan ggml đối chứng |
| 4 (phụ) | Galaxy S20 FE Exynos 990 | Android phụ — đo, ghi nhận, không chặn | CPU (XNNPACK/ggml NEON) — xem ghi chú dưới |

## Tài khoản Apple miễn phí (Personal Team) — lưu ý cho iOS (và macOS)

Quyết định 2026-12-05: iOS trước mắt dùng tài khoản Apple **miễn phí**. Ràng buộc đã biết (cần DevOps xác nhận lại với Xcode đang dùng — mục có "(kiểm chứng)"):

| Hạng mục | Ảnh hưởng | Cách xử lý / đề xuất |
|---|---|---|
| **Provisioning profile hết hạn sau 7 ngày** | App không mở được sau 7 ngày; phải build + cài lại từ Xcode (dữ liệu app giữ nguyên nếu cài đè cùng bundle id, **không xoá app**) | Lịch cài lại hằng tuần cho máy test; spike dài (đo nhiệt, 90 phút ASR) chạy trong hạn; ghi ngày cài trong kết quả |
| Chỉ cài qua Xcode (cáp/Wi-Fi debug) lên máy **đã đăng ký** với Personal Team; **không** TestFlight, **không** ad-hoc IPA cho người khác | Thành viên team không tự cài được; mỗi máy iPhone cần một Mac có Xcode | Spike iOS chỉ trên iPhone 15 Pro Max của team; phân phối rộng cần tài khoản trả phí (câu hỏi PM) |
| Giới hạn số app/App ID (thường **3 app** cài cùng lúc mỗi máy, **10 App ID / 7 ngày**) (kiểm chứng) | Mỗi app extension (Share Extension, Widget…) là một App ID riêng | **Không** dùng app extension ở MVP: nhận gói F-073 bằng "Mở bằng"/document types, không Share Extension |
| **App Groups** (kiểm chứng: Personal Team không hỗ trợ) | Chỉ cần khi có extension chia sẻ dữ liệu với app | Không cần nếu không có extension (F-073 không cần) |
| **iCloud** (CloudKit, iCloud Documents/ubiquity container) — Personal Team **không** hỗ trợ | Không có container iCloud riêng của app | Không cần: người dùng vẫn chọn iCloud Drive qua document picker/Files (File Provider, không cần entitlement). Đồng bộ F-050 (v3) dùng máy chủ nội bộ, không iCloud |
| Push Notifications, Associated Domains, Sign in with Apple, In-App Purchase, Apple Pay — không hỗ trợ | App không dùng | — |
| **Background Modes** (`UIBackgroundModes`: `audio`, `processing`, `fetch`) và **BGTaskScheduler** (`BGProcessingTask`, `BGContinuedProcessingTask` iOS 26+) | Khoá Info.plist (`UIBackgroundModes`, `BGTaskSchedulerPermittedIdentifiers`), **không phải entitlement** → khả năng cao dùng được với Personal Team (ADR-011 §2.4; kiểm chứng S7). **Background GPU Access** là entitlement nhưng **iPhone không hỗ trợ GPU nền** (chỉ iPad M3+) nên không liên quan | **Chốt 2026-12-05: không dùng** cho xuất video — iPhone không xuất ngầm (ADR-011): chỉ `beginBackgroundTask` (không cần Background Modes/BGTaskScheduler) để chốt checkpoint, tạm dừng, tự tiếp tục khi quay lại. Không cần khai `BGTaskSchedulerPermittedIdentifiers`/`UIBackgroundModes` |
| **Increased Memory Limit** (`com.apple.developer.kernel.increased-memory-limit`) và **Extended Virtual Addressing** (`…extended-virtual-addressing`) | Quan trọng cho AI lớn (whisper large-v3-turbo + tách nguồn) trên iPhone | **(kiểm chứng)** Personal Team có cấp được không — S3 đo RAM đỉnh **không** dùng hai entitlement này làm mặc định; nếu cần mà không có → giảm mô hình/chunk |
| File sharing (`UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`), document types/UTI (`.acpkg`) | Khoá Info.plist — dùng được | F-073 (ADR-010 §9) |
| Flavor FFmpeg trên iOS | Không qua App Store/TestFlight → ràng buộc phân phối của ADR-002 §1.4 không phát sinh | Dùng flavor `gpl` như desktop (x264 trên iOS nếu S1 cho thấy hữu ích) |
| macOS với tài khoản miễn phí | Chỉ "Sign to Run Locally"/chứng chỉ Apple Development; **không** Developer ID → **không notarize** được; máy khác mở app bị Gatekeeper chặn | Máy team: bỏ quarantine thủ công (`xattr -dr com.apple.quarantine`) hoặc build tại chỗ; phát hành nội bộ ổn định cần tài khoản trả phí (câu hỏi PM) |

## Đóng gói mô hình lớn trên iOS (ảnh hưởng S3/S4)

- **Mô hình là tài nguyên trong bundle** (`Autocut.app/models/…`), không nhúng vào binary (giới hạn kích thước segment `__TEXT` của executable). Bundle chỉ đọc, đã ký → chỉ kiểm nhanh khi nạp (ADR-004 §Đóng gói).
- **Kích thước:** không có giới hạn App Store khi cài qua Xcode, nhưng mỗi lần cài lại (7 ngày/lần) chép cả app qua cáp → app ~1 GB mất vài phút; dung lượng trống iPhone phải đủ app + dự án. Nếu sau này lên TestFlight/App Store: giới hạn gói tải lên ~4 GB (kiểm chứng số hiện hành) — đủ.
- **Nạp bằng mmap**: trọng số ggml mmap chỉ đọc → trang "clean, file-backed", HĐH thu hồi được, **không tính như bộ nhớ bẩn** vào giới hạn jetsam như khi `malloc` + đọc. Metal: tạo buffer không sao chép (`newBufferWithBytesNoCopy` trên vùng mmap căn trang) như ggml-metal. Đo: `phys_footprint` (Xcode Memory gauge / `task_info`) khi chạy ASR 90 phút và khi chạy song song preview.
- **Không gian địa chỉ ảo**: iOS giới hạn VA của tiến trình; mmap nhiều file GB (whisper turbo f16 ~1,6 GB + encoder Core ML + mô hình tách nguồn) có thể lỗi nếu không có Extended Virtual Addressing → ưu tiên **lượng tử** (large-v3-turbo Q5 ~550 MB) và đo tổng VA.
- **Core ML**: đóng gói `.mlmodelc` **biên dịch sẵn** lúc build (không biên dịch trên máy). Lần nạp đầu trên ANE HĐH còn **tối ưu riêng cho thiết bị** (có thể hàng chục giây với encoder lớn, cache bởi HĐH; mất cache sau cập nhật iOS/cài lại app) → đo "lần nạp đầu sau cài" và "lần nạp sau", FE cần màn hình "đang chuẩn bị mô hình" lần đầu.
- Kiểm tra trong S3 mục 11.

## Ghi chú thiết bị: Galaxy S20 FE Exynos 990 (Mali-G77 MP11) — **thiết bị phụ từ r3**
| Hạng mục | Khả dụng | Rủi ro / cách đo |
|---|---|---|
| CPU | 2× Mongoose M5 + 2× Cortex-A76 + 4× Cortex-A55, ARMv8.2 + dotprod | Ba loại nhân → AI dùng 4 luồng nhân lớn; **giảm xung nhiệt** khi tải dài → mọi phép đo AI/export trên máy này chạy **2 lần liên tiếp**, ghi cả lần 2 + trạng thái nhiệt (`PowerManager.getCurrentThermalStatus`) |
| GPU render (ADR-003) | GLES 3.2, Vulkan 1.1 | TBDR: tránh load/store render target; preview đo thêm 10 phút liên tục |
| GPU cho AI qua Vulkan (ggml) / OpenCL | Có driver nhưng hỗ trợ trong ggml/ORT yếu | **Rủi ro cao** — chỉ đo đối chứng; dự phòng LiteRT GPU delegate / ncnn Vulkan cho tách nguồn |
| NNAPI (NPU Exynos) | Có (Android 10–14) | Driver kém ổn định, op hạn chế, khai tử từ Android 15 → **không dựa vào**, chỉ đo đối chứng |
| QNN | Không (chỉ Snapdragon) | — |
| Giải mã/mã hoá phần cứng | MediaCodec, bộ Samsung MFC | Kiểm VBR/CBR/CQ, số phiên đồng thời, chất lượng ở bitrate thấp |
| HĐH | Xuất xưởng Android 10; bản cập nhật cuối cần kiểm trên máy team | Ghi phiên bản One UI/Android trong mọi kết quả |
> Ước lượng thời gian tính bằng **ngày công** của Dev BE (và người khác nếu ghi), là ước lượng thô. Mọi tiêu chí lấy từ đặc tả; kết quả ghi vào mục "Kết quả" của từng spike, **mỗi thiết bị một dòng**.
> Ràng buộc hiện tại: máy dev Windows chưa có toolchain C++ và ổ đĩa gần đầy → spike cần CI (DevOps) + máy tham chiếu thật.

## Thứ tự ưu tiên

```mermaid
gantt
  dateFormat  X
  axisFormat  %s
  title Thứ tự spike (đơn vị: tuần tương đối)
  section M1 (chặn M1)
  S1 FFmpeg build + HW decode/encode :s1, 0, 3
  S2 Preview GPU trong Flutter        :s2, 1, 4
  section Chuẩn bị M3 (rủi ro cao)
  S3 Whisper tiếng Việt               :s3, 2, 5
  S4 Tách nguồn                       :s4, 4, 7
  section Song song
  S5 Downloader                       :s5, 6, 8
  S6 Gói dự án (F-073)                :s6, 8, 10
  S7 Tạm dừng/tiếp tục xuất mobile   :s7, 4, 5
```

| # | Spike | Chặn | Ước lượng | Người tham gia | Đầu vào cần có |
|---|---|---|---|---|---|
| S1 | FFmpeg LGPL build 4 nền tảng + decode/encode phần cứng | M1 (import, preview, export) | 8–10 ngày | Dev BE + DevOps (build CI) | Máy 4 nền tảng, file mẫu (§S1) |
| S2 | Preview GPU hiển thị trong Flutter | M1 (preview, F-013/F-064 hiệu năng) | 10–12 ngày | Dev BE + Dev FE (plugin) | S1 bản build đầu tiên |
| S3 | Nhận dạng tiếng Việt offline có mốc từ — **ưu tiên iPhone 15 Pro Max (Core ML/Metal), M1, i5-1135G7**; Exynos phụ | M3 (F-036, F-053 — Must) | 8–10 ngày | Dev BE | **Bộ dữ liệu Q-14**; iPhone đã cài app ký tài khoản miễn phí |
| S4 | Tách nguồn offline — cùng thứ tự thiết bị như S3 | M2/M3 (F-051 "Chỉ giọng", F-056) | 8–10 ngày + vòng tối ưu 5–10 ngày | Dev BE | **Bộ dữ liệu Q-16** |
| S5 | Downloader (yt-dlp / youtube_explode_dart) | M3 (F-062) | 4–5 ngày | Dev BE (+ DevOps đóng gói) | 20 link công khai của kênh team |
| S6 | Gói dự án `.acpkg` (ADR-010 §12) | M3 (F-073 — Must) | 5–6 ngày | Dev BE (+ Dev FE phần plugin iOS/Android) | File mẫu S1, USB FAT32/exFAT |
| S7 | Tạm dừng/tiếp tục xuất trên mobile (ADR-011, thu gọn 2026-12-05) | Hàng đợi job/checkpoint (iOS tạm dừng–tiếp tục, Android FGS) | 2–3 ngày (trước: 5–7) | Dev BE (+ Dev FE plugin iOS/Android) | S1 bản build iOS; iPhone 15 Pro Max (iOS bất kỳ ≥ 15); app ký Personal Team; S20 FE |

---

## S1 — FFmpeg build LGPL + decode/encode phần cứng (ADR-002)

**Mục tiêu**: có artifact FFmpeg LGPL cho Windows x64, macOS arm64/x86_64, iOS arm64 (+ simulator), Android arm64-v8a (+ x86_64); chứng minh decode HW, tua nguồn dài, encode HW đạt chỉ tiêu.

**File mẫu** (DevOps/Tester chuẩn bị, không commit file lớn): MP4 H.264 1080p30 10 phút; MP4 HEVC 4K30 (điện thoại); MOV quay dọc (rotation 90); MP4 VFR từ điện thoại; MKV H.264 1080p60 4 giờ (OBS); FLV H.264 1080p60 2 giờ (không có chỉ mục keyframe); MKV 1440p60; MP3/WAV/M4A; JPG/PNG/HEIC/WebP.

**Đo & tiêu chí đạt** (trên mỗi thiết bị):

| # | Hạng mục | Đạt | Không đạt → |
|---|---|---|---|
| 1 | Build 4 nền tảng từ script, **hai flavor** `lgpl`/`gpl`, cờ đúng ADR-002 §1.2/§1.4; test giấy phép theo flavor (`lgpl`: không GPL/nonfree; `gpl`: chỉ x264/x265, không nonfree) | Có | Sửa script; dùng vcpkg thử |
| 2 | Probe 50 file mẫu: đúng codec/size/rotation/fps/VFR; file lỗi trả đúng mã | 100% | Sửa |
| 3 | Decode HW 1080p30 H.264 & HEVC: tốc độ decode (fps) ≥ 3× thời gian thực (đủ cho 3 lớp — F-064 dùng 1 decoder/clip nguồn) | Đạt trên 4 máy | Giảm độ phân giải decode/proxy |
| 4 | Decode 1440p60 (F-064 mục 9) ≥ 1× thời gian thực + dư cho render | Desktop đạt; mobile ghi nhận | Proxy cho mobile |
| 5 | Tua chính xác trong MKV 4 giờ: nhảy 00:05:00 → 03:30:00 ≤ 1 s (F-007) — có và không có chỉ mục riêng; thời gian dựng chỉ mục cho FLV 2 giờ | ≤ 1 s với chỉ mục | Thiết kế lại chỉ mục / GOP proxy |
| 6 | Probe + khung đầu của file 4 giờ ≤ 10 s; file 10 phút ≤ 3 s (F-002) | Đạt | |
| 7 | Tạo waveform 10 phút ≤ 10 s desktop / ≤ 20 s mobile (F-005) | Đạt | Tối ưu đọc chỉ audio |
| 8 | Encode H.264 1080p30, 60 s, bằng encoder HW/HĐH: thời gian ≤ 60 s (F-023), file phát được trên trình phát mặc định 4 nền tảng, A/V lệch ≤ 1 khung | Đạt trên 4 máy | OpenH264, tham số khác |
| 9 | Kích thước binary FFmpeg mỗi nền tảng, mỗi flavor (phần tăng thêm của x264/x265) | Ghi nhận (mục tiêu `lgpl` < 15 MB nén/nền tảng — tham khảo) | Bớt thành phần |
| 10 | So sánh 3 mức bitrate đề xuất: VMAF/PSNR so với nguồn (để đề xuất bảng "Thấp/Khuyến nghị/Cao") | Ghi nhận | |
| 11 | x264 (`veryfast`/`medium`/`slow`) và x265 (desktop): thời gian export 60 s 1080p30, VMAF so với encoder hệ điều hành cùng bitrate; bảng CRF + trần VBV cho 3 mức chất lượng; sai số ước tính dung lượng | Ghi nhận → đề xuất preset mặc định, chỉ tiêu thời gian cho BA | x265 chỉ desktop; ẩn preset quá chậm |
| 12 | S20 FE: x264 1080p30 60 s, lần chạy thứ 2 liên tiếp, trạng thái nhiệt; x265 có khả thi trên mobile không | Ghi nhận | Ẩn x265 trên mobile |
| 13 | Dự phòng: encoder hệ điều hành lỗi giả lập → tự chuyển x264 (`gpl`) / OpenH264 (`lgpl`), kết quả ghi encoder thực dùng | Đạt | |

**Kết quả**: _(chưa chạy)_

## S2 — Preview GPU trong Flutter (ADR-003)

**Mục tiêu**: chứng minh đường **HW decode → GPU compositor → texture Flutter** zero-copy trên 4 nền tảng đạt NFR-02, và chốt sokol_gfx hay tự viết `gfx`.

**Cách làm**: app Flutter tối thiểu (Dev FE) + plugin `autocut_native` + engine nguyên mẫu (Dev BE): 1 nguồn 1080p30 → 3 lớp (2 lớp vùng F-064 bo góc/viền + 1 overlay) + nền mờ + 5 text tiếng Việt có dấu.

| # | Hạng mục | Đạt | Không đạt → |
|---|---|---|---|
| 1 | Hiển thị đúng trên 4 nền tảng, không xé hình/nháy, đúng màu (BT.709, limited range) | Có | Sửa đồng bộ (fence/keyed mutex) |
| 2 | Phát 60 s: khung rớt ≤ 5% (F-007/NFR-02), lệch A/V ≤ 40 ms | 4 máy | Giảm độ phân giải render, tối ưu pass |
| 3 | Nguồn 1440p60, 3 lớp: rớt ≤ 5% desktop, ≤ 10% S20 FE/iPhone (F-064 mục 9) | Đạt | Proxy |
| 4 | Kéo transform liên tục ≥ 30 fps cập nhật (F-013, F-064) | Đạt | |
| 5 | Bắt đầu phát ≤ 500 ms; dừng ≤ 100 ms (F-007) | Đạt | |
| 6 | Scrub: khung gần nhất trong lúc kéo; khung chính xác ≤ 200 ms sau khi dừng (F-007) | Đạt | Cache khung, decode thread riêng |
| 7 | Vòng đời: app vào nền/ra lại (Android surface tạo lại, iOS), đổi kích thước cửa sổ, laptop 2 GPU | Không crash, hồi phục | |
| 8 | Text tiếng Việt (dấu chồng: "Ỗ", "ẫ") không bị cắt, khớp giữa 4 nền tảng (so ảnh) | Đạt | |
| 9 | sokol_gfx dùng được với NV12/OES/IOSurface | Quyết định | Tự viết `gfx` |
| 10 | S20 FE Exynos: phát 10 phút liên tục 1080p30 3 lớp — khung rớt theo từng phút, trạng thái nhiệt | Rớt ≤ 5% cả phút cuối | Hạ độ phân giải render sớm theo trạng thái nhiệt |

**Kết quả**: _(chưa chạy)_

## S3 — Nhận dạng tiếng Việt offline có mốc từ (ADR-004)

> **Đã làm phần Windows (2026-12-23):** chọn VietASR int8 + sherpa-onnx, số đo ở cuối ADR-004. Thiếu bộ dữ liệu Q-14 nên mới đo WER trên một clip mẫu. iPhone, M1: chưa.

**Phụ thuộc**: bộ dữ liệu **Q-14** (≥ 20 clip highlight, ≥ 30 phút, có từ tục, nền game/nhạc; vài tập talkshow có phụ đề chuẩn); đánh dấu tay mốc từ cho ≥ 200 từ (gồm từ tục). Thiếu dữ liệu → chỉ đo tốc độ, **không** chốt mô hình.

**Ứng viên**: **whisper large-v3-turbo** (Q5 và Q8; encoder Core ML trên Apple) — ứng viên chính cho iPhone/M1 từ r3; whisper small Q5; 1 mô hình Whisper tinh chỉnh tiếng Việt (nếu giấy phép cho phép); 1 transducer tiếng Việt (sherpa-onnx) — chủ yếu cho i5/Android. Tăng tốc theo ADR-004 bảng.

**Thứ tự đo (r3):** iPhone 15 Pro Max (whisper.cpp + encoder Core ML/ANE + decoder Metal; so với Metal thuần và CPU) → M1 (như iPhone) → i5-1135G7 (CPU AVX2/AVX-512, OpenVINO encoder, Vulkan đối chứng) → S20 FE (CPU, phụ). Chỉ tiêu "mobile" (mục 6–8) **chốt trên iPhone 15 Pro Max**; S20 FE ghi nhận, nếu không đạt → đề xuất mô hình nhỏ hơn/chỉ tiêu riêng cho Android.

| # | Hạng mục | Đạt (đặc tả) |
|---|---|---|
| 1 | WER (tính cả dấu) talkshow sạch | ≤ 15% (F-036) |
| 2 | WER highlight nền game/nhạc | ≤ 25% |
| 3 | Mép đoạn lệch ≤ 200 ms | ≥ 90% đoạn |
| 4 | Mốc từ (sau tinh chỉnh năng lượng ADR-008): độ lệch trung vị / p90 so với mốc tay | Ghi nhận; đề xuất ngưỡng cho F-053 mục 7 |
| 5 | Recall từ cấm (chỉ tính từ có trong danh sách) | ≥ 85% (F-053) |
| 6 | 10 phút âm thanh | ≤ 3 phút i5-1135G7 và M1; ≤ 6 phút **iPhone 15 Pro Max**; S20 FE ghi nhận (mục tiêu cũ ≤ 6 phút) |
| 7 | 90 giây | ≤ 20 s desktop, ≤ 45 s mobile |
| 8 | RAM đỉnh (`phys_footprint` trên iOS); 90 phút chạy liền không tăng RAM | Không bị jetsam trên iPhone 15 Pro Max khi chạy cùng preview, **không** dựa vào entitlement Increased Memory Limit; S20 FE ghi nhận |
| 9 | Kích thước mô hình | Ghi nhận (ảnh hưởng **dung lượng cài đặt** — mô hình đóng gói sẵn) |
| 10 | iPhone: Core ML encoder (ANE) vs Metal vs CPU; lần chạy 2 liên tiếp + trạng thái nhiệt (`ProcessInfo.thermalState`). S20 FE (phụ): CPU 4 vs 8 luồng; ggml Vulkan (Mali)/NNAPI chỉ đối chứng | Ghi nhận → chọn backend từng máy |
| 11 | Nạp mô hình từ gói app: iOS/macOS bundle (mmap, `.mlmodelc` biên dịch sẵn — **lần nạp đầu sau cài** vs các lần sau, tổng VA), Windows thư mục cài, Android asset không nén qua fd + offset (không sao chép) | Không sao chép; nạp ≤ vài giây trừ lần tối ưu ANE đầu tiên (ghi nhận) |

**Quyết định đầu ra**: bộ mô hình desktop, bộ mô hình **iOS** (có thể là large-v3-turbo lượng tử nếu iPhone đạt), bộ mô hình **Android** (nhỏ hơn, phụ), backend tăng tốc từng máy; nếu không có phương án đạt 6/7 và 1/2 trên **iPhone 15 Pro Max** → đề xuất cho PM/BA. Không đạt trên S20 FE → đề xuất chỉ tiêu/giới hạn riêng cho Android (không chặn).

**Kết quả**: _(chưa chạy)_

## S4 — Tách nguồn offline (ADR-005)

**Phụ thuộc**: bộ **Q-16**; bộ tổng hợp (giọng tiếng Việt sạch + nhạc không lời/có lời + tiếng game, trộn −6/−12/−18 dB).

| # | Hạng mục | Đạt (đặc tả) |
|---|---|---|
| 1 | Vùng 1,5 s (xử lý 5,5 s) | ≤ 3 s desktop, ≤ 10 s mobile (F-051 4b) |
| 2 | 50 vùng trong clip 90 s | ≤ 60 s desktop |
| 3 | Clip 90 s (3 thành phần) | ≤ 45 s desktop, ≤ 3 phút mobile (F-056) |
| 4 | Clip 10 phút | ≤ 5 phút desktop, ≤ 20 phút mobile (hoặc chỉ desktop — Q-15b) |
| 5 | "Chỉ giọng + tắt hẳn": giọng còn lại giảm ≥ 20 dB (90% mẫu); nhạc/game lệch ≤ ±2 dB so với ngoài vùng | F-051 4b |
| 6 | "Bỏ nhạc": nhạc giảm ≥ 20 dB (không lời) / ≥ 15 dB (có lời); giọng lệch ≤ ±1 dB | F-056 mục 7 |
| 7 | SI-SDRi giọng/nhạc; nghe A-B 3–5 người | Ghi nhận → đề xuất ngưỡng |
| 8 | RAM đỉnh; giấy phép trọng số rõ ràng, **cho phép phân phối lại** (đóng gói sẵn) | Bắt buộc |
| 9 | **iPhone 15 Pro Max**: ORT CoreML EP (ANE/GPU) vs chuyển mô hình sang Core ML thuần (coremltools) vs CPU; chuỗi 50 vùng liên tiếp (nhiệt). M1 như iPhone; i5: CPU/DirectML đối chứng. S20 FE (phụ): ORT XNNPACK 4 vs 8 luồng; chỉ khi cần mới thử LiteRT GPU / ncnn Vulkan trên Mali | Ghi nhận → chọn backend + mô hình mobile (chốt theo iPhone) |
| 10 | Kích thước bộ mô hình iOS / Android / desktop; RAM đỉnh khi chạy cùng ASR (không đồng thời — overview §3.8) | Ghi nhận (dung lượng cài đặt, jetsam) |

**Sau spike**: một **vòng tối ưu** (lượng tử, chunk, EP, mô hình khác) rồi đo lại — theo Q-15a.

**Kết quả**: _(chưa chạy)_

## S5 — Downloader (ADR-007)

| # | Hạng mục | Đạt (đặc tả) |
|---|---|---|
| 1 | Phân tích link → tiêu đề, kênh, thời lượng, danh sách chất lượng | ≤ 5 s (mạng ≥ 10 Mbps) |
| 2 | 20 link mẫu (video, short, VOD livestream) tải 1080p thành công | Desktop 100%; mobile ghi nhận tỉ lệ |
| 3 | Video riêng tư / hội viên / cần đăng nhập / giới hạn tuổi / livestream đang phát → đúng loại lỗi, không tạo file | 100% các loại có mẫu |
| 4 | Tạm dừng / tiếp tục / mất mạng / kill app → tiếp tục từ phần đã tải | Đạt |
| 5 | Remux bằng engine → import F-002 OK; VP9/AV1 → chuyển mã hoặc chọn luồng H.264 | Đạt |
| 6 | Tổng thời gian tải 60 phút 1080p ≤ 1,5× công cụ tải phổ biến cùng mạng | F-062 |
| 7 | Wi-Fi-only (S20 FE, iPhone): tạm dừng ≤ 5 s khi mất Wi-Fi, tiếp tục ≤ 30 s | F-062 mục 9 |
| 8 | Cập nhật yt-dlp + Deno trên desktop bằng ≤ 2 thao tác, quay lui được | F-062 mục 7 |
| 9 | Kích thước yt-dlp + Deno đóng gói | Ghi nhận |
| 10 | Phát hiện "trình tải lỗi thời" (ADR-007): phản hồi giả lập nền tảng đổi cấu trúc + một phiên bản `youtube_explode_dart` cũ đã hỏng → báo `DL-OUTDATED`, không nhầm với lỗi mạng/video riêng tư; canary hoạt động; gói chẩn đoán không chứa token URL | 100% kịch bản |

**Kết quả**: _(chưa chạy)_

## S6 — Gói dự án `.acpkg` (ADR-010, F-073)

**Mục tiêu**: xác nhận định dạng ZIP64 STORE + chép luồng đạt chỉ tiêu F-073 và "Chỉ đoạn được dùng" bằng stream copy lệch 0 khung hình. Thứ tự thiết bị: M1, i5-1135G7, iPhone 15 Pro Max; S20 FE phụ.

| # | Hạng mục | Đạt (đặc tả / đề xuất BA) |
|---|---|---|
| 1 | Xuất gói "Đầy đủ" 10 GB (desktop) / 5 GB (iPhone) so với thời gian HĐH chép cùng file trên cùng ổ | ≤ 1,5× (F-073 mục 3) |
| 2 | Chi phí XXH3-128 + CRC-32 zlib-ng; `NO_BUFFERING`/`F_NOCACHE` bật/tắt | Ghi nhận → chọn cấu hình |
| 3 | Kiểm tra gói 50 GB (đọc manifest) | ≤ 5 s (F-073 mục 6) |
| 4 | Nhập gói 10 GB / 5 GB | ≤ 1,5× thời gian chép |
| 5 | "Chỉ đoạn được dùng": 15 khoảng ~2 phút từ MKV OBS 4 giờ, FLV 2 giờ, MP4 F-062, MOV HEVC iPhone quay dọc, VFR → so băm khung giải mã tại 200 thời điểm với nguồn | **0** khác biệt; sai số ước tính ≤ 10%; kích thước ≤ 20% bản Đầy đủ (đề xuất BA) |
| 6 | FAT32 (USB thật trên Windows, macOS, iPhone USB-C, Android OTG): cảnh báo trước khi ghi / lỗi `AC_ERR_FILE_TOO_LARGE` lúc chạy, không để file dở | Đạt |
| 7 | Huỷ giữa chừng xuất/nhập; kill app; rút USB khi nhập | Dừng ≤ 2 s, không để file/dự án dở (F-073) |
| 8 | iOS: share sheet/AirDrop gói 5 GB; document picker "di chuyển"; ra nền giữa chừng (`beginBackgroundTask`; không dùng `BGContinuedProcessingTask` — chốt 2026-12-05); app ký tài khoản miễn phí | Ghi nhận cách nào chạy được |
| 9 | Mở gói bằng 7-Zip (đổi đuôi `.zip`); fuzz bộ đọc 1 giờ không crash | Đạt |

**Kết quả**: _(chưa chạy)_

## S7 — Tạm dừng/tiếp tục xuất trên mobile (ADR-011) — thu gọn 2026-12-05

> Chủ dự án chốt 2026-12-05: **bỏ xuất chạy ngầm trên iPhone** (không `BGContinuedProcessingTask`, không đường render CPU). S7 chỉ còn kiểm cơ chế tạm dừng–tiếp tục + checkpoint trên iPhone và FGS trên Android. Bản S7 cũ (11 mục: `BGContinuedProcessingTask` Personal Team, GPU nền, VT tạo trong nền, đường CPU, PSNR CPU↔GPU, Live Activity, Photos trong nền) **huỷ**.

**Mục tiêu**: chứng minh job xuất dừng an toàn khi vào nền và chạy tiếp đúng khi quay lại (iPhone), chạy ngầm liên tục bằng FGS (Android). App thử tối thiểu (Swift/Kotlin + engine S1), ký **Personal Team**, iPhone 15 Pro Max (iOS hiện có trên máy), S20 FE.

| # | Hạng mục | Đạt / ghi nhận |
|---|---|---|
| 1 | iPhone: đang xuất → vuốt về màn hình chính / khoá máy bằng nút nguồn / nhận cuộc gọi → `beginBackgroundTask` → `set_app_state(BACKGROUND)` → engine chốt checkpoint (đóng đoạn hoặc bỏ đoạn dở) và báo `paused(app_background)`; đo thời gian chốt và `backgroundTimeRemaining` lúc vào nền | Checkpoint ≤ 2 s, luôn xong trước khi hết thời gian; không bị kill vì quá hạn |
| 2 | iPhone: thông báo cục bộ "Đã tạm dừng xuất (3/12 xong) — mở app để tiếp tục" hiện; quay lại foreground → thông báo bị huỷ, job tự chạy tiếp | Đạt 20/20 lần |
| 3 | **VideoToolbox khi quay lại foreground**: phiên `VTCompressionSession`/`VTDecompressionSession` tạo trước khi vào nền có bị `kVTInvalidSessionErr` (−12903)? Tạo lại phiên → **SPS/PPS có giống hệt** phiên cũ không (ghép đoạn không mã hoá lại); nếu khác → làm lại item hiện tại; vẫn là encoder phần cứng | Ghi nhận; ghép đoạn trước/sau tạm dừng phát được, không giật/khác tham số |
| 4 | Metal khi vào nền: command buffer đang chạy kết thúc hoặc lỗi `notPermitted` được engine bắt, không crash, không để texture/khung hỏng trong đoạn | 0 crash, 0 khung hỏng |
| 5 | Kill giữa đoạn (Xcode stop / vuốt tắt app trong app switcher / hết pin giả lập) → mở lại: job `paused(interrupted)`, bấm "Tiếp tục" → file cuối phát được, thời lượng ±1 khung, mất ≤ 1 đoạn; dọn `.part`/đoạn mồ côi | 0 file hỏng |
| 6 | Hàng đợi 12 clip × 60 s, rời app 5 lần ở thời điểm ngẫu nhiên: tổng thời gian so với không rời app (chỉ phần thời gian ở foreground), số đoạn phải làm lại | Phần làm lại ≤ 1 đoạn/lần rời app |
| 7 | `isIdleTimerDisabled` trong lúc xuất: máy không tự khoá sau 30 phút; trả lại khi hàng đợi rỗng/tạm dừng | Đạt |
| 8 | Android S20 FE: FGS `mediaProcessing`/`dataSync` + wake lock, màn hình tắt 30 phút; EGL offscreen + MediaCodec ở nền (Mali); `onTimeout` giả lập → `paused(system_expired)` | Chạy liên tục; tốc độ như foreground ±20%; nếu EGL/MediaCodec lỗi ở nền → ghi nhận, engine `paused(resources_lost)` |

Ước lượng: **2–3 ngày** Dev BE (+ ~1 ngày Dev FE cho plugin thử).

**Kết quả**: _(chưa chạy)_
