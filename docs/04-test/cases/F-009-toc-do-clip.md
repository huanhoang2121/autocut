# Test case — F-009 Tốc độ clip (0,1x–100x, "vừa với thời lượng")
Đặc tả: `docs/01-requirements/features/F-009-toc-do-clip.md` (Ready) · Mốc: M2 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu: MS-01 (số khung trên hình), MS-03 60fps, giọng nói MR-16.

**Cột "Tự động"** (rà 2026-12-24): **TĐ** = test tự động phủ đủ phần kiểm được bằng máy · **MP** = test phủ một phần, phần còn lại làm tay · **Tay** = phải làm tay · **CCĐ** = chưa cài đặt, chưa chạy được. Các test engine nêu tên đã pass trên bản dựng debug + FFmpeg 2026-12-24 (Windows). Engine đã đọc trường `speed` khi phát, tách clip, trộn tiếng; chưa có lệnh đặt tốc độ.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-009-01 | P1 | AC 1 | Clip video | Nhập 0,1; 0,05; 9,9; 10; 10,5; 11; 100; 101; chọn từng giá trị nhanh | Nhận 0,1–100; chặn 0,05 và 101; bước 0,1 dưới 10x, bước 1 trên 10x (10,5 bị làm tròn/không nhận — ghi lại); có đủ nút nhanh 0,25/0,5/1/1,5/2/4/10/30x. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-02 | P1 | AC 1 | Clip nguồn đã trim 64,0 s | "Vừa với thời lượng" 8,0 s; rồi 0,5 s; rồi 1000 s | 8,0 s → 8,000x, thời lượng 8,0 s. 0,5 s (cần 128x) và 1000 s (cần 0,064x): không áp được, báo khoảng thời lượng đặt được 0,64–640 s (thiết kế mục 4). | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-03 | P1 | AC 1 | Clip 10 phút MS-01 | Đặt 50x; phát; export | Thời lượng 12,0 s (±1 khung); preview không rớt > 5% khung; export 12,0 s, số khung in trên hình tăng đều (bỏ khung chấp nhận). | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-04 | P1 | AC 2 | Track chính A(20 s), B | A = 2x | A dài 10,0 s ±1 khung; B dồn lên. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-05 | P1 | AC 3 | A(10 s), B | A = 0,5x | A dài 20,0 s; B dồn ra sau. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-06 | P1 | AC 4 | Giọng nói MR-16 | 0,5x, 1,5x, 2x với "giữ cao độ" bật (mặc định); đo cao độ cơ bản (F0) bằng công cụ phân tích hoặc sine 440 Hz | F0 giữ ≈ gốc (sine 440 Hz → 440 Hz ±2%); nghe không "chipmunk"/trầm. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-07 | P2 | AC 4 | Như trên | 4x, 0,25x giữ cao độ bật | Được méo nhưng vẫn có tiếng, không crash. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-08 | P1 | AC 5 | Sine 440 Hz | 2x, tắt giữ cao độ | Tần số ≈ 880 Hz. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ; bộ trộn: engine `AudioMixer.SpeedResamplesTheSource` |
| TC-F-009-09 | P1 | AC 6 | — | Đặt 2x | Clip hiện chỉ báo "2.0x"; 1x thì không hiện. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-10 | P1 | AC 7 | Nguồn 60fps MS-03 trong dự án 30fps | 0,5x; export; đọc số khung | Dùng đủ khung nguồn: các khung xuất có số khung nguồn liên tiếp n, n+1, n+2… không lặp. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-11 | P2 | AC 7 | Nguồn 30fps 0,5x | Export | Cho phép mỗi khung lặp 2 lần; không có khung nội suy. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-12 | P1 | AC 8 | Clip ảnh, text | Xem tuỳ chọn tốc độ | Không khả dụng. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-13 | P1 | AC 9 | — | Đổi tốc độ; undo; bấm giờ preview | 1 bước undo; preview cập nhật ≤ 300 ms. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-14 | P1 | AC 10 | MS-01, 4x | Export; ffprobe + đồng bộ (bíp mỗi 4 khung nguồn... dùng MS-01 bíp mỗi giây nguồn → mỗi 0,25 s timeline) | Thời lượng khớp preview ±1 khung; bíp trùng khung trắng ≤ 1 khung. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-15 | P1 | Quy tắc | Clip trim nguồn 10–30 s | Đổi 2x rồi về 1x | Điểm cắt nguồn giữ nguyên (10–30 s). | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-16 | P1 | Quy tắc | Clip 0,3 s | Đặt 4x (→ 0,075 s) | Chặn ở tốc độ lớn nhất còn hợp lệ (clip ≥ 0,1 s, tức 3x) và thông báo. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-17 | P2 | Quy tắc | Clip video có audio | 2x | Audio đổi tốc độ cùng; khớp hình. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-18 | P2 | Biên | Clip có transition 2 đầu (khi có F-024) | Tăng tốc làm clip ngắn hơn tổng transition | Transition rút ngắn tự động. *(Chạy ở M3.)* | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-19 | P2 | Biên | Audio đã tách | Đổi tốc độ clip audio | Không ảnh hưởng clip video gốc. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-20 | P2 | Kết hợp F-008 | Clip 2x | Split tại 5,0 s timeline | Điểm cắt nguồn +10,0 s (F-008 AC 1). | **MP** · engine `Edit.SplitHonoursClipSpeed` (dự án có sẵn speed 2x) |
| TC-F-009-21 | P2 | Kết hợp F-005 | Clip 2x có âm | Xem sóng âm | Sóng âm co theo tốc độ. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-22 | P3 | Biên | Clip 4 giờ | 100x, phát, export | Không crash; thời lượng 144 s. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |

### Thêm 2026-12-24
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-009-23 | P1 | AC 11 | Clip 10 phút MS-01, 50x, 1080p30 | Phát hết; đọc bộ đếm khung đầu ra | ≤ 5 % khung timeline trễ; khung sau khác khung trước; bỏ khung nguồn không tính là rớt. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-24 | P1 | Quy tắc | Clip 2x có vùng che tiếng, phụ đề tự động, bố cục F-064 | Đổi 1x → 2x → 0,5x; xuất | Vùng che, phụ đề co giãn đúng đoạn nguồn; bố cục giữ nguyên; khung nguồn trong màn bố cục trùng khung kết quả. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-25 | P1 | AC 1, thiết kế mục 3 | Track phụ có 2 clip sát nhau | Clip trước 0,5x | Không chồng: chuyển sang track trống và báo; 1 undo. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-26 | P2 | AC 1 | — | Gõ "2,5" và "2.5"; tốc độ 12,346x rồi bấm +/− | Cả hai nhận 2,5x; về 13x / 12x. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-27 | P2 | Bối cảnh | Timelapse 30x, âm lượng clip 70 % | Phát, xuất | Vẫn có tiếng ở mức 70 %, không tự tắt. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
| TC-F-009-28 | P2 | AC 9, 11 | Lưu và mở lại, sao chép dự án qua gói F-073 | Clip 12,346x tắt giữ cao độ | Tốc độ và tuỳ chọn khôi phục đúng. | **CCĐ** · chưa có lệnh/giao diện đổi tốc độ |
