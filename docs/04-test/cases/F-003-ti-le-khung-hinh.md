# Test case — F-003 Tỉ lệ khung hình
Đặc tả: `docs/01-requirements/features/F-003-ti-le-khung-hinh.md` (Ready) · Mốc: M1 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-003-01 | P1 | AC 1 | Dự án có 1 clip MS-05 | Đổi lần lượt 9:16 → 16:9 → 1:1 → 4:5, bấm giờ | Có đúng 4 lựa chọn; preview đổi tỉ lệ ≤ 500 ms mỗi lần. |
| TC-F-003-02 | P1 | AC 1 | Như trên | Export 1080p ở mỗi tỉ lệ, ffprobe | 1080×1920, 1920×1080, 1080×1080, 1080×1350. |
| TC-F-003-03 | P1 | AC 2 | Khung 9:16, thêm MS-05 1920×1080 | Thêm clip, export 1080p, trích khung | Mặc định fit: vùng hình 1080×608 (±1 px) căn giữa dọc, trên/dưới là nền canvas (đen). |
| TC-F-003-04 | P1 | AC 2 | Tiếp TC-03 | Chọn "lấp đầy (fill)", export, trích khung | Hình phủ kín 1080×1920; tỉ lệ đều (lưới vuông vẫn vuông); thấy phần giữa rộng 1080 px của ảnh 3413×1920 (kiểm bằng toạ độ lưới MS-05). |
| TC-F-003-05 | P1 | AC 2 | Tiếp TC-04 | Kéo clip sang ngang | Dịch được ngang để chọn phần hình; không lộ nền khi còn trong giới hạn (ghi nhận nếu cho kéo lộ nền — AC không nói). |
| TC-F-003-06 | P1 | AC 3 | Dự án 16:9 có 30 clip đã chỉnh vị trí/scale, có text và overlay gần mép | Đổi sang 9:16 | Mọi clip giữ chế độ fit/fill và tỉ lệ vị trí tương đối với tâm; text/overlay không rơi ra ngoài khung; thời lượng, điểm cắt không đổi (so danh sách điểm cắt trước/sau). |
| TC-F-003-07 | P1 | AC 3 | Tiếp TC-06 | Undo 1 lần | Quay về 16:9 và bố cục cũ chính xác (so trích khung trước/sau, SSIM ≥ 0,99). |
| TC-F-003-08 | P2 | AC 4 | Khung 9:16 | Bật vùng an toàn, export | Preview có viền vùng an toàn; file export không có viền. (Kích thước vùng là câu hỏi mở — chỉ kiểm có/không.) |
| TC-F-003-09 | P2 | Quy tắc | Track chính 5 clip | "Áp dụng fit/fill cho tất cả" | Mọi clip track chính đổi chế độ trong 1 thao tác (1 bước undo). |
| TC-F-003-10 | P1 | Biên | MR-07 quay dọc rotation 90° trong khung 9:16 | Thêm clip | Clip được coi là dọc: fit lấp kín khung 9:16 (không có viền đen hai bên do hiểu nhầm ngang). |
| TC-F-003-11 | P3 | Biên | Ảnh 50×50 | Fill trong khung 9:16 | Cho phép phóng to, ảnh vỡ nhưng không chặn. |
| TC-F-003-12 | P2 | Quy tắc | Dự án mới | Kiểm tỉ lệ mặc định | 9:16 (đến khi Q-F003-1 chốt khác). |
| TC-F-003-13 | P2 | Biên | Dự án 9:16 với clip đã crop (F-013) | Đổi 16:9 rồi 1:1 rồi về 9:16 | Bố cục quay về như ban đầu (không tích luỹ sai số sau nhiều lần đổi, lệch ≤ 2 px). |
