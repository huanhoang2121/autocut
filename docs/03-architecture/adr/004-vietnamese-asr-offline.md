# ADR-004: Nhận dạng giọng nói tiếng Việt offline có mốc thời gian từng từ

- Trạng thái: **Đã chọn cho Windows (2026-12-23): VietASR int8 qua sherpa-onnx** — xem "Kết quả đo và lựa chọn". macOS/iOS chưa đo.
- Ngày: 2026-12-04 · Người viết: Dev BE
- Liên quan: F-036 (Must M3), F-053 (Must M3), F-065 (Should M3), F-037, F-063/F-068 (v2), ADR-008, spike S3
- Sửa đổi r2 (2026-12-04): S20 FE là bản **Exynos 990 (Mali-G77 MP11)** → cập nhật bảng tăng tốc + rủi ro; mô hình **đóng gói sẵn trong app** → thay mục 5 của quyết định, thêm §Đóng gói mô hình và §Chiến lược mô hình mobile.
- Sửa đổi r3 (2026-12-07): theo ưu tiên nền tảng **Đã chốt 2026-12-05** (iOS/macOS/Windows chính, Android phụ) và phạm vi Android **Đã chốt 2026-12-07** (Android tối thiểu = M1 + M2 + gói F-073; **chưa có** phụ đề tự động, tự quét từ tục, tự học, tải link, thumbnail) → **mô hình mobile chọn theo iPhone 15 Pro Max**; S20 FE Exynos 990 chỉ đo ghi nhận; bản Android đầu **không đóng gói mô hình ASR**.

## Bối cảnh — yêu cầu cần thoả cùng lúc
| Yêu cầu | Nguồn | Ghi chú |
|---|---|---|
| Offline trên thiết bị, không gửi âm thanh | NFR-05/06 | |
| WER ≤ 15% (talkshow sạch), ≤ 25% (highlight nền game/nhạc), đúng dấu, NFC | F-036 mục 3 | Đo trên bộ mẫu Q-14 (chưa có) |
| Mốc **từng từ**; mép đoạn lệch ≤ 200 ms (90%); mép vùng từ cấm đủ chính xác để tắt đúng từ | F-036, F-053 mục 7 | F-053 thêm đệm 40 ms và cho phép tinh chỉnh bằng năng lượng (ADR-008) |
| Tốc độ: 10 phút ≤ 3 phút trên i5-1135G7 (≥ ~3,3× thời gian thực), ≤ 6 phút trên mobile (≥ ~1,7×); 90 s ≤ 20 s / ≤ 45 s | F-036 mục 2 | Gồm cả VAD, căn mốc. Chỉ tiêu mobile **chốt trên iPhone 15 Pro Max** (r3); S20 FE ghi nhận, không chặn |
| Một lần chạy ≥ 90 phút âm thanh | F-036, F-053 | Bộ nhớ ổn định theo thời lượng (xử lý từng đoạn) |
| Từ tục phải được **giữ nguyên** (không tự che/làm sạch) | F-053 | Một số mô hình/tập dữ liệu có xu hướng bỏ/viết sai từ tục |
| Giọng Bắc/Trung/Nam | F-036 | |

## Phương án

| | A. whisper.cpp + Whisper đa ngôn ngữ (small / medium / large-v3-turbo, lượng tử hoá) | B. whisper.cpp + mô hình Whisper tinh chỉnh tiếng Việt (ví dụ PhoWhisper của VinAI, các kích thước tiny→large) | C. sherpa-onnx + mô hình transducer (Zipformer) tiếng Việt | D. Mô hình CTC (wav2vec2 tiếng Việt) qua ONNX Runtime |
|---|---|---|---|---|
| Chất lượng tiếng Việt (định tính) | Khá với large/turbo; small kém rõ với giọng địa phương, nền ồn | Thường tốt hơn A cùng kích thước theo công bố của tác giả — **cần đo trên dữ liệu team** | Phụ thuộc mô hình có sẵn (dữ liệu huấn luyện); thường thua Whisper lớn ở nền ồn — **cần đo** | Tốt trên giọng sạch; có mô hình giấy phép phi thương mại (NC) — **loại nếu NC** |
| Mốc từng từ | Có: timestamp token (thử nghiệm) hoặc DTW theo alignment heads (có preset cho mô hình gốc); độ lệch thường vài chục–vài trăm ms, cần tinh chỉnh | DTW cần alignment heads cho mô hình tinh chỉnh — phải tự xác định; dùng timestamp token | **Có sẵn** theo token, khá chính xác | Có sẵn theo khung CTC, chính xác |
| Dấu câu, viết hoa | Có | Có/tuỳ mô hình | Thường không → cần mô hình dấu câu riêng | Không |
| Tốc độ CPU | Chậm với medium/turbo (encoder lớn); small/base nhanh hơn | Như A cùng kích thước | Rất nhanh, nhẹ (chạy tốt trên mobile) | Nhanh |
| Tăng tốc | Metal (M1, A17 Pro), CoreML/ANE cho encoder, Vulkan (Iris Xe; Android Mali-G77 — rủi ro cao, xem bảng Exynos), OpenVINO encoder (Intel) | Như A | CPU (XNNPACK); CoreML qua ORT; NNAPI không dựa vào (xem bảng Exynos) | ORT EP |
| Ảo giác (hallucination) trên đoạn im lặng/nhạc | Có, đã biết → bắt buộc VAD | Có | Ít | Ít |
| Kích thước mô hình (ggml, xấp xỉ theo README whisper.cpp) | base ~142 MB, small ~466 MB, medium ~1,5 GB (f16); lượng tử Q5/Q8 nhỏ hơn đáng kể; large-v3-turbo f16 ~1,6 GB | Tương tự | Thường < 100–300 MB | 100–400 MB |
| Giấy phép | whisper.cpp MIT; trọng số Whisper MIT | PhoWhisper: **cần kiểm chứng giấy phép trọng số** | sherpa-onnx Apache-2.0; trọng số: **kiểm từng mô hình** | Nhiều mô hình CC-BY-NC → không dùng |

Chưa có số đo trên i5-1135G7/S20 FE — **không ước lượng hệ số thời gian thực ở đây**; nhận định định tính: medium/turbo chạy CPU thuần trên i5-1135G7 nhiều khả năng **không** đạt 3,3×; small hoặc turbo có GPU/OpenVINO có khả năng đạt; trên S20 FE chỉ base/small lượng tử hoặc transducer có khả năng đạt 1,7×.

## Quyết định đề xuất (tạm thời)
1. **Khung kiến trúc** (chốt ngay, độc lập mô hình):
   `decode audio → 16 kHz mono → VAD (Silero VAD, MIT, ONNX) → gom đoạn 10–30 s có đệm → ASR → mốc từ → tinh chỉnh biên bằng năng lượng (ADR-008) → chuẩn hoá NFC → lưu cache`.
   Giao diện C++ `asr::Recognizer` với 2 cài đặt có thể thay thế (whisper.cpp, sherpa-onnx) → đổi mô hình không đổi API engine.
2. **Hướng chính để spike**: **B → A** — whisper.cpp với mô hình tinh chỉnh tiếng Việt (nếu giấy phép cho phép) và large-v3-turbo / small lượng tử làm đối chứng; mốc từ bằng timestamp token + tinh chỉnh năng lượng.
3. **Hướng song song**: **C** (sherpa-onnx transducer tiếng Việt) — ứng viên cho mobile nếu Whisper không đạt tốc độ trên **iPhone 15 Pro Max**, ứng viên cho Android sau này, hoặc làm bộ căn mốc (forced alignment) cho kết quả Whisper.
4. Cho phép **mô hình khác nhau desktop / mobile** (cùng API), miễn đạt chỉ tiêu riêng từng nhóm.
5. Mô hình **đóng gói sẵn trong app** (quyết định của chủ dự án 2026-12-04): không có máy chủ tải mô hình, không tải lần đầu; **cập nhật mô hình = phát hành bản app mới**. Chi tiết đóng gói và dung lượng: §Đóng gói mô hình trong app.
6. Chỉ một phiên ASR tại một thời điểm; nạp mô hình lười, giải phóng khi không dùng ~vài phút (mobile).

Tăng tốc theo nền tảng (thứ tự thử trong S3):

| Thiết bị | Thử 1 | Thử 2 | Dự phòng |
|---|---|---|---|
| MacBook Pro M1 | whisper.cpp Metal | CoreML encoder (ANE) | CPU |
| i5-1135G7 | OpenVINO encoder (Iris Xe / CPU) | Vulkan backend ggml | CPU AVX2/AVX-512 |
| iPhone 15 Pro Max | Metal | CoreML encoder | CPU |
| Galaxy S20 FE (Exynos 990) | CPU NEON lượng tử Q5/Q8 (ARMv8.2 + dotprod), **4 luồng trên cụm nhân lớn** (2× Mongoose M5 + 2× Cortex-A76) | Transducer sherpa-onnx (C) trên CPU | ggml Vulkan trên Mali-G77 — chỉ đo đối chứng, kỳ vọng thấp |

#### Backend tăng tốc khả dụng trên S20 FE Exynos 990 (Mali-G77 MP11) — thiết bị phụ, chỉ đo ghi nhận (r3)
| Backend | Khả dụng | Đánh giá / rủi ro |
|---|---|---|
| CPU NEON (ggml, XNNPACK) | Có | **Đường chính.** Exynos 990 có 3 loại nhân (2× Mongoose M5, 2× A76, 4× A55): chạy ggml 8 luồng sẽ bị nhân A55 kìm (đồng bộ barrier) → ghim 4 luồng; nhân M5 nóng nhanh → đo giảm xung khi chạy 10 phút liên tiếp |
| GPU Mali qua **Vulkan** (ggml-vulkan) | Có driver Vulkan 1.1 | Backend Vulkan của ggml chủ yếu được tối ưu cho GPU desktop; trên Mali hiệu năng thường kém CPU và từng có lỗi đúng/sai — **rủi ro cao, chỉ đo đối chứng** |
| GPU Mali qua **OpenCL** | Driver Mali có `libOpenCL.so` nhưng việc app NDK được nạp thư viện vendor tuỳ ROM — **cần kiểm chứng** | Backend OpenCL của ggml hiện nhắm Adreno; trên Mali không kỳ vọng. Với tách nguồn (ADR-005) có thể dùng qua runtime khác (LiteRT GPU delegate, ncnn Vulkan) nếu cần |
| **NNAPI** (NPU/DSP Exynos) | Có trên Android 10–14 | **Không dựa vào**: driver NNAPI của Exynos 990 hỗ trợ op hạn chế, nhiều op rơi về CPU, kết quả số học có thể sai lệch giữa bản ROM; NNAPI bị khai tử từ Android 15. SDK NPU riêng của Samsung không công khai |
| QNN (Qualcomm) | **Không** (chỉ Snapdragon) | — |

Hệ quả: trên S20 FE, ASR gần như **chỉ dựa vào CPU** → khả năng đạt ≥ 1,7× thời gian thực với Whisper thấp hơn so với bản Snapdragon; nếu sau này Android có ASR thì **transducer (C) là ứng viên Android ưu tiên ngang Whisper small**. Điều này **không còn quyết định mô hình iOS** (r3).

## Đóng gói mô hình trong app
Kích thước (xấp xỉ theo README whisper.cpp, chưa đo): base Q5 ~57 MB, small Q5 ~180 MB, large-v3-turbo Q5 ~550 MB; Silero VAD ~2 MB; transducer INT8 ~70–150 MB; encoder CoreML/OpenVINO (nếu S3 chọn) cộng thêm cỡ encoder FP16 (vài trăm MB với large/turbo). Ước tính dung lượng cài đặt toàn app theo nền tảng: overview §3.8.

| Nền tảng | Vị trí trong gói | Cách engine nạp |
|---|---|---|
| Windows | `<thư mục cài>/models/` | Đường dẫn file, mmap |
| macOS | `Autocut.app/Contents/Resources/models/` (ký cùng app; mô hình CoreML biên dịch sẵn `.mlmodelc` lúc build) | Đường dẫn file, mmap |
| iOS | App bundle `models/` (`.mlmodelc` biên dịch sẵn) | Đường dẫn file, mmap |
| Android | `assets/models/` **không nén** (`androidResources.noCompress`) trong APK, hoặc install-time asset pack (AAB) — xem overview §3.8 | Dart/plugin mở asset → `AAsset_openFileDescriptor64` → truyền locator `fd:<fd>?offset=<o>&length=<n>` cho `ac_model_verify`; engine mmap đoạn đó (ggml đọc qua loader tuỳ biến, ORT qua `CreateSessionFromArray`) → **không sao chép** ra bộ nhớ trong (tránh tốn gấp đôi dung lượng) |

- Manifest mô hình (`models/manifest.json`, sinh lúc build): id, phiên bản, kích thước, SHA-256, RAM yêu cầu, nền tảng áp dụng. Kiểm tra: mỗi lần nạp kiểm nhanh kích thước + header; SHA-256 đầy đủ chỉ chạy **lần đầu sau khi cài/cập nhật** (task nền ưu tiên thấp) trên Windows (thư mục cài không được HĐH bảo vệ chữ ký); macOS/iOS/Android đã có chữ ký gói nên chỉ kiểm SHA-256 ở bản build QA.
- `AC_ERR_MODEL_MISSING` nay nghĩa là "gói app thiếu/hỏng mô hình" → FE báo "cài lại hoặc cập nhật app".
- **Cập nhật mô hình = phát hành bản app mới**. Khoá cache AI gồm id + phiên bản mô hình (overview §3.8) → bản app có mô hình mới tự bỏ qua cache cũ; cache cũ bị dọn theo LRU.
- Hệ quả phân phối: mỗi lần cập nhật app, người dùng tải lại cả mô hình (trừ khi kênh phân phối hỗ trợ cập nhật vi sai) → hạn chế đổi mô hình giữa các bản; DevOps cân nhắc trình cài đặt desktop giữ nguyên file mô hình nếu checksum không đổi.

## Chiến lược mô hình cho mobile (sửa r3 — 2026-12-07)
1. **Bộ mô hình theo nền tảng**, chọn lúc build (manifest theo target): **desktop** (chất lượng ưu tiên, ví dụ turbo/PhoWhisper cỡ lớn lượng tử), **iOS** (chọn theo iPhone 15 Pro Max) và — sau này — **Android**. Cùng giao diện `asr::Recognizer`, cùng API engine.
2. Tiêu chí chọn mô hình **iOS**: mô hình có **WER tốt nhất** đạt đồng thời chỉ tiêu tốc độ F-036/F-053 mobile và ngân sách RAM (không jetsam khi chạy cùng preview, **không** dựa vào entitlement Increased Memory Limit — tài khoản Apple miễn phí) trên **iPhone 15 Pro Max** (A17 Pro, Core ML/ANE + Metal). Ứng viên đầu: large-v3-turbo Q5 (encoder Core ML) → small/PhoWhisper-small Q5 → transducer. Máy iPhone cũ hơn (iOS 15+, không phải thiết bị tham chiếu) chạy cùng mô hình, chậm hơn — chấp nhận (nội bộ).
   **Android** (phụ): bản đầu **không đóng gói mô hình ASR** (phụ đề tự động, tự quét từ tục, tự học chưa có trên Android — Đã chốt 2026-12-07); khi mở ASR cho Android, chọn **mô hình nhỏ nhất** đạt chỉ tiêu trên S20 FE chạy CPU (transducer INT8 / small Q5), có thể khác iOS.
3. Kỹ thuật thu nhỏ: lượng tử (ggml Q5_1/Q8_0; ORT INT8 động), chỉ giữ ngôn ngữ cần (không cắt được với Whisper đa ngôn ngữ, nhưng transducer chỉ tiếng Việt vốn nhỏ), VAD cắt bỏ phần không lời trước khi nhận dạng.
4. Không đạt cả WER và tốc độ trên **iPhone 15 Pro Max** → đề xuất BA/chủ dự án: chỉ tiêu riêng iOS, hoặc ASR dài (≥ 10 phút) chỉ trên desktop. Không đạt trên S20 FE → chỉ ghi nợ Android, không chặn.
5. RAM: ngân sách RAM AI trên iPhone 15 Pro Max (8 GB) đề xuất ≤ ~1,5 GB `phys_footprint` khi chạy cùng preview (đo trong S3 mục 8). S20 FE (6/8 GB — còn chờ xác nhận) ≤ ~1 GB khi Android có ASR.

## Hệ quả
- F-036/F-053/F-065 dùng chung một transcript cache (không nhận dạng lại — F-036 mục 1).
- Cần bộ dữ liệu mẫu Q-14 (≥ 30 phút highlight + talkshow có phụ đề chuẩn, mốc từ đánh tay cho một phần) **trước** khi chốt; thiếu dữ liệu thì không chốt được ADR này.
- Mô hình đóng gói làm **tăng dung lượng cài đặt** (chỉ riêng ASR + VAD: desktop ~0,2–0,6 GB, cộng vài trăm MB nếu kèm encoder CoreML/OpenVINO; iOS ~0,2–0,8 GB nếu chọn turbo + encoder Core ML, ~0,1–0,3 GB nếu small; Android bản đầu 0); RAM đỉnh khi chạy phải đo (máy tối thiểu 8 GB desktop; iPhone 15 Pro Max 8 GB).
- Đổi mô hình cần chu kỳ phát hành app → chọn mô hình kỹ trong S3 trước M3.

## Rủi ro
| Rủi ro | Mức | Giảm thiểu |
|---|---|---|
| Không mô hình nào đạt cùng lúc WER + tốc độ trên **iPhone 15 Pro Max** | Trung bình (A17 Pro có ANE/Metal) | Mô hình nhỏ hơn một bậc cho iOS, chấp nhận WER cao hơn trên mobile (cần BA/chủ dự án đồng ý), hoặc chỉ tiêu riêng; transducer |
| Không đạt trên S20 FE (Exynos chỉ CPU) | Cao nhưng **không chặn** (Android phụ, bản đầu không có ASR) | Ghi nợ Android; mô hình Android riêng (transducer/small) khi mở tính năng |
| iOS bị jetsam khi chạy mô hình lớn cùng preview (tài khoản miễn phí không có entitlement bộ nhớ lớn) | Trung bình | Nạp lười, giải phóng preview cache khi chạy ASR, mô hình nhỏ hơn một bậc nếu vượt |
| Giảm xung nhiệt trên Exynos 990 khi chạy ASR dài (10–90 phút) làm chậm dần | Trung bình | Đo lần chạy thứ hai liên tiếp; 4 luồng nhân lớn; xử lý theo đoạn, cho phép tạm nghỉ khi trạng thái nhiệt cao |
| Dung lượng app lớn do mô hình đóng gói | Trung bình | Bộ mô hình mobile nhỏ; Android chỉ `arm64-v8a`; không đóng gói cùng lúc nhiều định dạng tăng tốc cho cùng một mô hình |
| Mốc từ Whisper lệch → vùng tắt tiếng sai | Cao | Tinh chỉnh năng lượng (ADR-008), forced alignment bằng mô hình CTC/transducer, đệm 40 ms |
| Mô hình làm sạch/bỏ từ tục | Trung bình | Đo recall từ cấm riêng (F-053 ≥ 85%); prompt ban đầu chứa từ lóng; F-065 phát âm |
| Giấy phép trọng số mô hình tinh chỉnh không rõ | Trung bình | Chỉ dùng trọng số có giấy phép rõ cho phép dùng nội bộ có mục đích kinh doanh |
| Ảo giác lặp câu trên nhạc/im lặng | Trung bình | VAD, ngưỡng log-prob/nén, không điều kiện hoá văn bản trước giữa các đoạn xa |

## Việc cần spike (S3)
Đo theo thứ tự **iPhone 15 Pro Max → M1 → i5-1135G7** (chốt đạt/không đạt), S20 FE phụ (ghi nhận) — bộ mẫu Q-14: WER (có dấu), độ lệch mốc từ so với mốc tay (trung vị, p90), recall từ cấm, hệ số thời gian thực, RAM đỉnh, kích thước mô hình — cho ít nhất: whisper small Q5, large-v3-turbo Q5, 1 mô hình tinh chỉnh tiếng Việt, 1 transducer tiếng Việt. Riêng S20 FE Exynos: so sánh 4 vs 8 luồng CPU, ggml Vulkan (đối chứng), NNAPI qua ORT (chỉ đối chứng), và đo lần chạy thứ hai liên tiếp (giảm xung nhiệt). Kiểm nạp mô hình từ asset Android không nén (fd + offset) không sao chép.

## Kết quả đo và lựa chọn (2026-12-23, i5-1135G7, 4 luồng)
Clip mẫu highlight 34,5 giây, 111 từ (chuẩn lấy từ phụ đề in sẵn trong clip). Máy đang chạy thêm app khác nên thời gian chỉ để so tương đối.

| Mô hình | WER | Thời gian cho 34,5 s | Ghi chú |
|---|---|---|---|
| Whisper small | 14,4 % | 87 s | chậm hơn thời gian thực, không đạt 90 s ≤ 20 s |
| Whisper large-v3-turbo | — | 215 s | tự bịa một câu mời đăng ký kênh |
| VietASR int8, cả clip | 20,7 % | vài giây | lỗi khi đưa một đoạn 64 s |
| **VietASR int8 trong engine** (cắt ≤ 28 s) | **23,4 %** | 11,2 s kể cả nạp mô hình; 0,03 s khi đã lưu | mốc từ: 43/45 từ lệch ≤ 150 ms |

- 10 phút âm thanh: khoảng 76 s cộng hai lượt (huỷ ở 62 % rồi chạy tiếp), chỉ tiêu 180 s. Tạo lại từ kết quả đã lưu: 0,11 s.
- **Chọn VietASR** vì là phương án duy nhất đạt tốc độ trên máy tham chiếu; đổi lại sai nhiều hơn Whisper small khoảng 9 điểm % trên clip này. Tên "PewPew" hay bị nhận sai → danh sách tên riêng và sửa tay.
- Cắt câu bằng Silero VAD. Thư viện nạp lúc chạy từ `<resources>/asr` (~104 MB, kèm app); thiếu hoặc hỏng → `AC_ERR_MODEL_MISSING`, app vẫn chạy.
- Tệp mô hình không nằm trong git: `engine/tools/fetch_asr.ps1` tải và kiểm SHA-256 theo `engine/assets/asr/bundle.json`.
- Còn phải đo: tiếng sạch, từ tục, nhạc không lời, iPhone và M1.
