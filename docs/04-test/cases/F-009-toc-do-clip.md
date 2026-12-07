# Test case — F-009 Tốc độ clip (0,1x–100x, "vừa với thời lượng")
Đặc tả: `docs/01-requirements/features/F-009-toc-do-clip.md` (Ready) · Mốc: M2 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu: MS-01 (số khung trên hình), MS-03 60fps, giọng nói MR-16.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-009-01 | P1 | AC 1 | Clip video | Nhập 0,1; 0,05; 9,9; 10; 10,5; 11; 100; 101; chọn từng giá trị nhanh | Nhận 0,1–100; chặn 0,05 và 101; bước 0,1 dưới 10x, bước 1 trên 10x (10,5 bị làm tròn/không nhận — ghi lại); có đủ nút nhanh 0,25/0,5/1/1,5/2/4/10/30x. |
| TC-F-009-02 | P1 | AC 1 | Clip nguồn đã trim 64,0 s | "Vừa với thời lượng" 8,0 s; rồi 0,5 s; rồi 1000 s | 8,0 s → 8,000x, thời lượng 8,0 s. 0,5 s → 128x vượt 100x: kẹp 100x (thời lượng 0,64 s) có thông báo. 1000 s → 0,064x: kẹp 0,1x. |
| TC-F-009-03 | P1 | AC 1 | Clip 10 phút MS-01 | Đặt 50x; phát; export | Thời lượng 12,0 s (±1 khung); preview không rớt > 5% khung; export 12,0 s, số khung in trên hình tăng đều (bỏ khung chấp nhận). |
| TC-F-009-04 | P1 | AC 2 | Track chính A(20 s), B | A = 2x | A dài 10,0 s ±1 khung; B dồn lên. |
| TC-F-009-05 | P1 | AC 3 | A(10 s), B | A = 0,5x | A dài 20,0 s; B dồn ra sau. |
| TC-F-009-06 | P1 | AC 4 | Giọng nói MR-16 | 0,5x, 1,5x, 2x với "giữ cao độ" bật (mặc định); đo cao độ cơ bản (F0) bằng công cụ phân tích hoặc sine 440 Hz | F0 giữ ≈ gốc (sine 440 Hz → 440 Hz ±2%); nghe không "chipmunk"/trầm. |
| TC-F-009-07 | P2 | AC 4 | Như trên | 4x, 0,25x giữ cao độ bật | Được méo nhưng vẫn có tiếng, không crash. |
| TC-F-009-08 | P1 | AC 5 | Sine 440 Hz | 2x, tắt giữ cao độ | Tần số ≈ 880 Hz. |
| TC-F-009-09 | P1 | AC 6 | — | Đặt 2x | Clip hiện chỉ báo "2.0x"; 1x thì không hiện. |
| TC-F-009-10 | P1 | AC 7 | Nguồn 60fps MS-03 trong dự án 30fps | 0,5x; export; đọc số khung | Dùng đủ khung nguồn: các khung xuất có số khung nguồn liên tiếp n, n+1, n+2… không lặp. |
| TC-F-009-11 | P2 | AC 7 | Nguồn 30fps 0,5x | Export | Cho phép mỗi khung lặp 2 lần; không có khung nội suy. |
| TC-F-009-12 | P1 | AC 8 | Clip ảnh, text | Xem tuỳ chọn tốc độ | Không khả dụng. |
| TC-F-009-13 | P1 | AC 9 | — | Đổi tốc độ; undo; bấm giờ preview | 1 bước undo; preview cập nhật ≤ 300 ms. |
| TC-F-009-14 | P1 | AC 10 | MS-01, 4x | Export; ffprobe + đồng bộ (bíp mỗi 4 khung nguồn... dùng MS-01 bíp mỗi giây nguồn → mỗi 0,25 s timeline) | Thời lượng khớp preview ±1 khung; bíp trùng khung trắng ≤ 1 khung. |
| TC-F-009-15 | P1 | Quy tắc | Clip trim nguồn 10–30 s | Đổi 2x rồi về 1x | Điểm cắt nguồn giữ nguyên (10–30 s). |
| TC-F-009-16 | P1 | Quy tắc | Clip 0,3 s | Đặt 4x (→ 0,075 s) | Chặn ở tốc độ lớn nhất còn hợp lệ (clip ≥ 0,1 s, tức 3x) và thông báo. |
| TC-F-009-17 | P2 | Quy tắc | Clip video có audio | 2x | Audio đổi tốc độ cùng; khớp hình. |
| TC-F-009-18 | P2 | Biên | Clip có transition 2 đầu (khi có F-024) | Tăng tốc làm clip ngắn hơn tổng transition | Transition rút ngắn tự động. *(Chạy ở M3.)* |
| TC-F-009-19 | P2 | Biên | Audio đã tách | Đổi tốc độ clip audio | Không ảnh hưởng clip video gốc. |
| TC-F-009-20 | P2 | Kết hợp F-008 | Clip 2x | Split tại 5,0 s timeline | Điểm cắt nguồn +10,0 s (F-008 AC 1). |
| TC-F-009-21 | P2 | Kết hợp F-005 | Clip 2x có âm | Xem sóng âm | Sóng âm co theo tốc độ. |
| TC-F-009-22 | P3 | Biên | Clip 4 giờ | 100x, phát, export | Không crash; thời lượng 144 s. |
