# Test case — F-071 Tự điều chỉnh âm lượng nhạc theo cảnh
Đặc tả: `docs/01-requirements/features/F-071-tu-dieu-chinh-am-luong-nhac-theo-canh.md` (Ready) · Mốc: M3 (phạm vi M3 theo mục 8: không có F-070, F-072, F-030) · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu: dự án vlog thử nghiệm VL-1: track chính 6 clip (2 clip nói chuyện có phụ đề F-036, 1 clip tốc độ 4x, 3 clip b-roll không lời) + track nhạc là **sine 440 Hz −12 dBFS liên tục** (để đo hệ số âm lượng chính xác) và bản thật với nhạc MA-05. Đo mức theo thời gian: `ffmpeg -af "astats=metadata=1:reset=1,ametadata=print:key=lavfi.astats.Overall.RMS_level"` khung 10 ms trên track nhạc xuất riêng (solo).

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-071-01 | P1 | AC 1, 8 | VL-1 | Áp dụng F-071 cho track nhạc; export solo nhạc; đo hệ số trên từng cảnh | Dưới lời nói 0,2 (−14 dB ±0,5); b-roll 0,7 (−3,1 dB); timelapse (4x > 1,5x) 1,0. |
| TC-F-071-02 | P1 | AC 1 | — | Sửa bảng mức trong cài đặt (dưới lời nói 0,15); áp lại | Theo bảng mới. Sửa theo hồ sơ creator (khi có F-063): dự án gắn creator dùng bảng creator. |
| TC-F-071-03 | P2 | AC 1 | — | Kiểm cột "âm của chính clip" (teaser 15%, timelapse 70%, b-roll 35%, phim 100%) | Ghi lại app có tự đặt âm lượng clip theo cột này ở M3 không (AC chưa rõ — xem báo cáo BA). |
| TC-F-071-04 | P1 | AC 2, 8 | Đoạn có phụ đề toàn câu ảo giác / chỉ "à, ừ" | Áp dụng | Không bị coi là "dưới lời nói" (giữ b-roll 0,7). |
| TC-F-071-05 | P1 | AC 2, 8 | Clip tốc độ 1,5x và 1,6x | Áp dụng | 1,5x: b-roll; 1,6x: timelapse 1,0. |
| TC-F-071-06 | P1 | AC 8 | Đặt tay clip 3 là "teaser", clip 5 là "phim" | Áp dụng | Teaser 1,0; phim 0,15. |
| TC-F-071-07 | P1 | AC 3 | b-roll (0,7) → nói (0,2) tại t = 10,0 s | Đo đường mức | Bắt đầu giảm tại 9,0 s, đạt 0,2 đúng tại 10,0 s (±20 ms). |
| TC-F-071-08 | P1 | AC 3 | nói (0,2) → b-roll (0,7) tại điểm cắt 20,0 s | Đo | Bắt đầu tại 20,0 s (hoặc 19,7 s); đạt 0,7 sau 1,0 s mặc định (trong 0,7–1,5 s nếu đổi). |
| TC-F-071-09 | P1 | AC 3 | VL-1 | Tính chênh lệch mức giữa 2 mẫu liền kề trên toàn track nhạc | Không có bước nhảy > 1 dB do điều chỉnh. |
| TC-F-071-10 | P1 | AC 3 | 2 bài nhạc nối nhau trên track | Đo quanh điểm nối | Bài cũ giảm về 0 trong 1,0 s cuối; bài mới tăng từ 0 trong 0,6 s đầu. |
| TC-F-071-11 | P1 | AC 3 | Dự án 60 s | Đo đầu/cuối | 0 → mức trong 0,6 s đầu; giữ mức tới 3–4 s cuối rồi về 0 tại cuối. |
| TC-F-071-12 | P1 | AC 4, 8 | Đã áp dụng | Xem keyframe trên clip nhạc; kéo 1 điểm, sửa giá trị, xoá 1 điểm, thêm điểm; undo lần áp dụng | Có keyframe, sửa/xoá/thêm được, nội suy mượt (không bước nhảy > 1 dB); 1 undo xoá toàn bộ lần áp dụng. |
| TC-F-071-13 | P1 | AC 5 | Đã áp dụng, sửa tay 2 keyframe | Đổi timeline (xoá 1 clip nói, thêm 1 b-roll); "áp lại": chọn giữ, lần khác chọn ghi đè | Keyframe dựng lại theo cảnh mới; hỏi giữ/ghi đè keyframe sửa tay; mỗi lựa chọn đúng. Hoạt động không cần F-070. |
| TC-F-071-14 | P1 | AC 6 | Bảng mức dưới lời nói = 0,05 | Áp dụng tự động | Không thấp hơn 0,1; cảnh báo khi người dùng đặt dưới 0,1. |
| TC-F-071-15 | P1 | AC 7 | VL-1 | Ghi preview (loopback) và export; so mức theo thời gian | Lệch ≤ 0,5 dB. |
| TC-F-071-16 | P1 | AC 8 | Clip nhạc âm lượng 50% (F-014), không có F-072 | Áp dụng | Mức = bảng × 50% (dưới lời nói: 0,1 so gốc ≈ −20 dB). |
| TC-F-071-17 | P2 | Kết hợp | Clip nhạc có vùng nhạc F-055 | Áp dụng, export | Hai xử lý cùng có hiệu lực (ghi thứ tự áp thực tế). |
| TC-F-071-18 | P1 | Kết hợp F-073 | Dự án có keyframe | Xuất gói → nhập máy khác | Keyframe giữ nguyên, export giống. |
| TC-F-071-19 | P1 | Kết hợp F-006/F-001 | — | Đóng/mở dự án | Keyframe khôi phục. |
