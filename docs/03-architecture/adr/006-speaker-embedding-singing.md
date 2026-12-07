# ADR-006: Nhận diện người nói / hồ sơ giọng và phân loại nói–hát (v2 — phác thảo)

- Trạng thái: **Phác thảo** (tính năng ở v2; không làm trong MVP)
- Ngày: 2026-12-04 · Người viết: Dev BE
- Liên quan: F-060 (hồ sơ giọng, tự học giọng), F-061 (giữ người nói, bỏ ca sĩ), F-057 (phát hiện đoạn nhạc/hát), F-065 Phần B (khớp theo phát âm), ADR-005, ADR-004 (§Đóng gói mô hình)
- Sửa đổi r2 (2026-12-04): mô hình **đóng gói sẵn trong app**; S20 FE là bản Exynos 990.

## Bối cảnh
- F-060: lưu hồ sơ giọng người nói (mẫu tay + tự học từ clip), cục bộ, xoá được, có đồng ý — dữ liệu sinh trắc học (Q-22).
- F-061: trong stem "giọng" (ADR-005) phân biệt **người nói đã biết** với **ca sĩ** → giữ người nói, bỏ ca sĩ.
- F-057: phát hiện đoạn có nhạc/giọng hát để duyệt.
- F-065 Phần B (M3, có điều kiện): tìm lại cách phát âm giống mẫu — gần với "keyword spotting theo mẫu" (query-by-example), không phải nhận diện người nói.

## Phương án (phác thảo)

| Năng lực | Ứng viên | Runtime | Giấy phép (cần kiểm chứng trọng số) |
|---|---|---|---|
| Speaker embedding | ECAPA-TDNN (SpeechBrain), ResNet34 (WeSpeaker), CAM++ (3D-Speaker) — có bản ONNX dùng với sherpa-onnx | ONNX Runtime (chung ADR-005) | Mã Apache-2.0; trọng số thường Apache/CC-BY — kiểm từng cái |
| Phân đoạn người nói (diarization) | Segmentation kiểu pyannote + gom cụm embedding | ONNX Runtime | pyannote MIT (trọng số có điều kiện truy cập) |
| Nói / hát / nhạc | Bộ phân loại sự kiện âm thanh huấn luyện trên AudioSet (YAMNet — Apache-2.0; PANNs CNN14 — MIT) có lớp "Speech", "Singing", "Music" | ONNX Runtime | Như cột trái |
| Khớp theo phát âm (F-065 B) | Đặc trưng từ encoder ASR hoặc mô hình tự giám sát (wav2vec2/HuBERT đa ngôn ngữ) + DTW giữa mẫu và đoạn ứng viên | ggml/ONNX | Kiểm từng mô hình |

## Quyết định đề xuất (hướng, chưa chốt)
1. Dùng **ONNX Runtime** đã có từ ADR-005; không thêm runtime mới.
2. Hồ sơ giọng = tập embedding (mỗi mẫu một vector, ví dụ 192–256 chiều) + trung bình; so khớp bằng cosine, ngưỡng hiệu chỉnh trên dữ liệu team.
3. F-061 = ADR-005 (stem giọng) → phân đoạn → embedding từng đoạn → đoạn khớp hồ sơ người nói giữ, đoạn bị phân loại "hát" và không khớp → bỏ; luôn có bước duyệt.
4. **Lưu trữ**: `<AppData>/Autocut/userdata/voice/` — không vào file dự án, không cache, không đồng bộ; xoá hẳn được (F-060). Đề xuất mã hoá khi lưu bằng khoá giữ trong kho khoá hệ điều hành (Keychain / DPAPI / Android Keystore) — tầng Dart/plugin quản lý khoá, engine nhận khoá qua API; chờ trả lời Q-22.
5. Chỉ lưu embedding và (nếu người dùng cho phép) mẫu âm ngắn; không lưu bản ghi dài.
6. **Đóng gói sẵn** (cơ chế ADR-004): mô hình v2 nhỏ — speaker embedding ~7–30 MB (ECAPA/ResNet34/CAM++, FP32; INT8 nhỏ hơn), bộ phân loại nói/hát/nhạc ~4–80 MB (YAMNet nhỏ, PANNs CNN14 lớn) — ước tính, kiểm khi chọn. Mobile ưu tiên bản nhẹ (YAMNet, embedding INT8). Thêm vào gói khi v2 phát hành → **cập nhật mô hình = bản app mới**; đổi mô hình embedding làm **hồ sơ giọng cũ không còn so khớp được** → hồ sơ lưu kèm id + phiên bản mô hình, bản app mới tính lại embedding từ mẫu âm đã lưu (nếu người dùng cho phép lưu mẫu) hoặc yêu cầu ghi mẫu lại.
7. Trên S20 FE Exynos: chạy CPU (ORT XNNPACK) như ADR-005; các mô hình này nhỏ nên không cần GPU/NPU.

## Hệ quả / rủi ro
- Độ chính xác phân biệt ca sĩ vs người nói khi cùng giới, cùng tông, nói–hát chồng nhau: rủi ro **rất cao** (đúng như backlog ghi) → luôn duyệt tay.
- Dữ liệu sinh trắc học: cần đồng ý và xoá được — đã có trong đặc tả.
- API engine dự kiến (v2, chưa đưa vào header): `ac_voice_embed`, `ac_voice_profile_*`, `ac_audio_classify`.

## Việc cần spike (đầu v2)
Đo tỉ lệ lỗi cân bằng (EER) của 2 mô hình embedding trên giọng streamer thật (mẫu sạch vs mẫu tách từ stem); đo độ chính xác phân loại hát/nói trên bộ Q-16.
