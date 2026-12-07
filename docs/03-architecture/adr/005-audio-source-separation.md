# ADR-005: Tách nguồn âm thanh offline (giọng / nhạc / còn lại)

- Trạng thái: **Đề xuất — chốt mô hình sau spike S4 + vòng tối ưu (theo Q-15a)**
- Ngày: 2026-12-04 · Người viết: Dev BE
- Liên quan: F-056 (Should M3 có điều kiện), F-051 mục 4b (phạm vi "Chỉ giọng", mặc định), F-058, F-061/F-057 (v2), spike S4, ADR-004 (§Đóng gói mô hình)
- Sửa đổi r2 (2026-12-04): S20 FE là bản **Exynos 990 (Mali-G77 MP11)**; mô hình **đóng gói sẵn trong app**.
- Sửa đổi r3 (2026-12-07): theo ưu tiên nền tảng **Đã chốt 2026-12-05** và phạm vi Android **Đã chốt 2026-12-07** → **mô hình mobile chọn theo iPhone 15 Pro Max** (Core ML/ANE, Metal); S20 FE Exynos 990 chỉ đo ghi nhận, không chặn chọn mô hình (mục 6–8 quyết định).

## Bối cảnh
Hai cách dùng có nhu cầu khác nhau:

| Cách dùng | Cần tách thành | Độ dài xử lý | Chỉ tiêu thời gian (đặc tả) |
|---|---|---|---|
| **F-051 "Chỉ giọng"** — bỏ giọng tại vùng từ tục, giữ nhạc + tiếng game | 2 phần: **giọng** vs **không-giọng** | Vùng ≤ 1,5 s + 2 s mỗi bên ≈ 5,5 s | ≤ 3 s desktop, ≤ 10 s mobile; 50 vùng/clip 90 s ≤ 60 s desktop |
| **F-056 "Bỏ nhạc"** — bỏ nhạc bản quyền, giữ giọng + tiếng game | 3 phần: **giọng**, **nhạc**, **còn lại** | Phần đang dùng của clip ± 2 s | 90 s: ≤ 45 s desktop, ≤ 3 phút mobile; 10 phút: ≤ 5 / ≤ 20 phút |

Chất lượng (F-056 mục 7): nhạc còn lại giảm ≥ 20 dB (không lời) / ≥ 15 dB (nhạc đệm có lời); giọng lệch ≤ ±1 dB; Dev chọn thước đo độ sạch.

Nhận xét kỹ thuật: mô hình tách nhạc phổ biến (Demucs, MDX, RoFormer) huấn luyện để tách **vocals / drums / bass / other** từ bài hát — "tiếng game" sẽ rơi vào "other" lẫn với nhạc cụ. Bài toán "thoại / nhạc / hiệu ứng" là **cinematic audio source separation** (tập dữ liệu kiểu Divide-and-Remaster; mô hình kiểu band-split) — khớp đúng 3 thành phần của đặc tả hơn, nhưng ít mô hình sẵn và giấy phép phải kiểm.

## Phương án

| | A. Demucs v4 (htdemucs) | B. Mô hình MDX/RoFormer (cộng đồng UVR) | C. Mô hình cinematic (thoại/nhạc/hiệu ứng, band-split) | D. Spleeter / Open-Unmix |
|---|---|---|---|---|
| Thành phần | 4 stem nhạc (vocals/drums/bass/other) | Thường 2 stem (vocals/instrumental) | **Đúng 3**: dialog/music/effects | 2/4/5 stem |
| Chất lượng giọng (định tính, theo các bảng xếp hạng công khai) | Tốt | Thường tốt nhất cho vocals | Tốt cho thoại; nhạc có lời khó | Thấp hơn |
| Chi phí tính toán | Cao (hybrid transformer) | Trung bình–cao | Trung bình | Thấp |
| Chạy qua | ONNX (xuất có khó khăn với phần STFT — có dự án cộng đồng), hoặc cài đặt C++ (ví dụ demucs.cpp) | ONNX | ONNX/PyTorch → ONNX | TF/ONNX |
| Giấy phép | Mã MIT; trọng số đi kèm repo — **cần kiểm chứng** | Trọng số cộng đồng **thường không ghi giấy phép rõ** → rủi ro | **Cần kiểm chứng** từng mô hình | Spleeter MIT; UMX-L trọng số có hạn chế phi thương mại (**kiểm chứng**) |
| Mobile | Nặng | Trung bình | Trung bình | Nhẹ |

Runtime suy luận:

| Runtime | Ưu | Nhược |
|---|---|---|
| **ONNX Runtime** (MIT) | Một runtime cho tách nguồn, VAD, speaker (ADR-006); EP: CoreML (Apple), DirectML/Windows ML (Windows — tình trạng hỗ trợ DirectML **cần kiểm chứng**), XNNPACK (CPU ARM/x86), NNAPI (đã bị Android khai tử từ 15, chỉ dùng thử), QNN (chỉ Snapdragon — **không áp dụng cho S20 FE Exynos**) | Thêm ~10–20 MB mỗi nền tảng (giảm được bằng minimal build theo ops). **Trên Android Exynos không có EP GPU dùng được** → chỉ CPU (XNNPACK) |
| LiteRT (TFLite) GPU delegate (Apache-2.0) / ncnn Vulkan (BSD-3) — **chỉ dự phòng cho Android Mali** | Có đường GPU chạy tốt trên Mali (OpenCL/GLES cho LiteRT, Vulkan cho ncnn) | Thêm runtime thứ hai, phải chuyển đổi mô hình (ONNX → TFLite/ncnn), op STFT/attention có thể không được hỗ trợ trên GPU → chỉ xét nếu ORT CPU không đạt ≤ 10 s/vùng trên S20 FE |
| ggml/cài đặt C++ riêng | Không thêm runtime | Phải tự cài đặt từng kiến trúc |

## Quyết định đề xuất
1. **Hai giai đoạn**:
   - **Giai đoạn 1 (phục vụ F-051 "Chỉ giọng", ưu tiên cao vì là mặc định)**: tách **2 thành phần** giọng vs không-giọng bằng mô hình vocals chất lượng cao có giấy phép rõ (ứng viên: htdemucs gộp drums+bass+other = không-giọng; hoặc mô hình 2 stem nhẹ hơn). Xử lý **theo vùng ngắn** (5,5 s) → khả thi cả trên mobile.
   - **Giai đoạn 2 (F-056 "Bỏ nhạc")**: 3 thành phần. Thử (i) mô hình cinematic 3 stem; (ii) ghép: giọng từ mô hình vocals + tách "không-giọng" thành nhạc / còn lại bằng mô hình thứ hai. Chọn theo chất lượng trên bộ Q-16.
2. **Runtime: ONNX Runtime** (dùng chung với ADR-006), EP theo nền tảng như bảng trên; cài đặt C++ riêng chỉ khi ONNX không xuất được mô hình chọn.
3. **Xử lý theo khối có chồng lấp** (chunk + overlap-add, ví dụ 6–10 s với chồng 0,5–1 s) — RAM ổn định theo thời lượng, huỷ được giữa chừng, ưu tiên vùng đang xem/đang phát.
4. **Lưu cache** K−1 thành phần FLAC 16-bit, thành phần cuối = gốc − tổng (overview §7) → tái tạo khớp tuyệt đối khi không áp hiệu ứng nào.
5. **Thước đo chất lượng** (trả lời F-056 mục 7): **SI-SDR cải thiện (SI-SDRi)** cho giọng và nhạc trên bộ tổng hợp (giọng sạch + nhạc + tiếng game trộn −6/−12/−18 dB), cộng **mức suy giảm năng lượng nhạc (dB)** và **lệch mức giọng (dB)** như đặc tả; thêm nghe A-B có chấm điểm (kiểu MUSHRA rút gọn) với 3–5 người trong team. Ngưỡng SI-SDRi đề xuất sau spike, không đặt trước.
6. **Phân cấp thiết bị** (sửa r3): "đạt trên mobile" nghĩa là đạt trên **iPhone 15 Pro Max**. Nếu sau vòng tối ưu iPhone không đạt, F-056 cả clip chỉ desktop (Q-15b), nhưng **F-051 "Chỉ giọng" theo vùng** vẫn giữ trên iOS nếu đạt ≤ 10 s/vùng. Android: F-056 **không có** ở bản đầu (AI nặng — Đã chốt 2026-12-07); "Chỉ giọng" trên Android chỉ bật nếu PM xếp vào phạm vi Android tối thiểu **và** đạt trên S20 FE — nếu không, Android báo "chưa hỗ trợ" cho phạm vi "Chỉ giọng" (câu hỏi PM, xem báo cáo Dev BE 2026-12-07).
7. **Backend tăng tốc trên iPhone 15 Pro Max** (quyết định mô hình iOS, r3): ORT **CoreML EP** (ANE/GPU) so với chuyển mô hình sang **Core ML thuần** (coremltools, `.mlmodelc` biên dịch sẵn) so với CPU — chọn theo S4 mục 9; op STFT/iSTFT để ngoài mô hình (tính trên CPU bằng vDSP) nếu Core ML không hỗ trợ.
   **Backend tăng tốc trên S20 FE Exynos 990** (phụ, chỉ đo ghi nhận): đường chính là **ORT + XNNPACK trên CPU** (4 luồng nhân lớn, như ADR-004). NNAPI (NPU Exynos) chỉ đo đối chứng, **không dựa vào** (driver hỗ trợ op hạn chế, op STFT/attention rơi về CPU, sai lệch số học giữa ROM, bị khai tử từ Android 15). GPU Mali-G77 chỉ dùng được qua runtime khác (LiteRT GPU delegate, ncnn Vulkan) → dự phòng, chỉ thử khi ORT CPU không đạt.
8. **Đóng gói sẵn trong app** (chung cơ chế ADR-004 §Đóng gói mô hình): mỗi nhóm nền tảng một bộ mô hình tách nguồn.
   - Desktop: mô hình 2 stem chất lượng cao cho F-051 (ví dụ htdemucs FP32 ~80 MB, FP16 ~40 MB — xấp xỉ, kiểm khi xuất ONNX) + mô hình 3 stem cho F-056 (ước tính 50–150 MB).
   - **iOS** (chọn theo iPhone 15 Pro Max, r3): bộ 2 stem cho F-051 theo vùng — mô hình **chất lượng tốt nhất** đạt ≤ 10 s/vùng trên iPhone (FP16 trên ANE; ước tính 20–80 MB); mô hình 3 stem F-056 chỉ đóng gói vào iOS nếu S4 + vòng tối ưu đạt chỉ tiêu mobile **trên iPhone 15 Pro Max** (Q-15b) — không đạt thì không đóng gói.
   - **Android** (phụ): bản đầu không đóng gói mô hình 3 stem; mô hình 2 stem chỉ đóng gói nếu "Chỉ giọng" thuộc phạm vi Android (mục 6) — khi đó chọn mô hình nhỏ nhất đạt trên S20 FE CPU (INT8), có thể khác iOS.
   - Giấy phép trọng số phải cho phép **phân phối lại** trong gói app (ADR-009).
   - Cập nhật mô hình = bản app mới; khoá cache stem chứa id + phiên bản mô hình.

## Hệ quả
- F-051 4b có thể đạt sớm hơn F-056 (chỉ cần 2 stem, đoạn ngắn).
- Thêm ONNX Runtime vào engine và mô hình đóng gói sẵn (kích thước app tăng — ước tính toàn app ở overview §3.8).
- Dung lượng cache stem đáng kể với clip dài → hạn mức + LRU.

## Rủi ro
| Rủi ro | Giảm thiểu |
|---|---|
| Giấy phép trọng số không rõ (đặc biệt mô hình cộng đồng UVR/RoFormer) | Chỉ dùng trọng số có giấy phép rõ; ghi vào `third-party.md` |
| "Tiếng game" bị coi là nhạc hoặc ngược lại | Đo trên mẫu có tiếng game thật (Q-16); giai đoạn 2 thử mô hình cinematic |
| Streamer hát theo nhạc / nhạc có lời: giọng ca sĩ vào stem giọng | Đã chấp nhận ở MVP (F-051 biên); F-061 (v2) |
| Lỗi tạp âm (artifact) nghe thấy ở mép vùng | Crossfade stem ở mép (F-056 mục 5); fade 10 ms (F-051 mục 5) |
| Mobile hết RAM | Chunk nhỏ, mô hình nhẹ, một tác vụ AI một lúc |
| iPhone 15 Pro Max không đạt ≤ 10 s/vùng với mô hình chất lượng cao, hoặc bị jetsam khi chạy cùng preview | Mô hình nhỏ hơn một bậc cho iOS; Core ML thuần thay ORT; chunk ngắn hơn; tách nền ngay khi vùng được tạo |
| (phụ, không chặn) S20 FE Exynos chỉ chạy được CPU → tách vùng 5,5 s vượt 10 s | Mô hình 2 stem nhỏ lượng tử; chunk ngắn hơn; dự phòng LiteRT GPU / ncnn Vulkan trên Mali; cuối cùng: tách vùng chạy nền ngay khi vùng được tạo (người dùng ít phải chờ) |
| Giảm xung nhiệt Exynos khi tách nhiều vùng liên tiếp (50 vùng/clip) | Đo chuỗi 50 vùng liên tiếp trên S20 FE; giãn lịch tác vụ nền theo trạng thái nhiệt |

## Việc cần spike (S4)
1. Chọn 2–3 mô hình có giấy phép rõ (cho phép phân phối lại); xuất ONNX (và Core ML cho iOS); chạy theo thứ tự **iPhone 15 Pro Max → M1 → i5-1135G7**, S20 FE phụ. Chốt mô hình mobile theo iPhone. Trên S20 FE Exynos: ORT XNNPACK 4 vs 8 luồng, NNAPI (đối chứng); chỉ khi không đạt mới thử LiteRT GPU delegate / ncnn Vulkan.
2. Đo: thời gian vùng 5,5 s; clip 90 s; 10 phút; RAM đỉnh; SI-SDRi + chỉ tiêu dB của F-056 trên bộ tổng hợp; nghe A-B trên bộ Q-16.
3. Kết quả → vòng tối ưu (lượng tử INT8/FP16, giảm số shift/overlap, EP khác) → quyết định theo Q-15a.
