# Test case — F-013 Crop/xoay/lật/scale/vị trí
Đặc tả: `docs/01-requirements/features/F-013-bien-doi-khung-hinh.md` (Ready) · Mốc: M1 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu chính: MS-05 (lưới định vị, 4 góc màu khác nhau) để đo vị trí ±2 px.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-013-01 | P1 | AC 1 | Khung 9:16, clip MS-05 | Kéo clip trên preview bằng ngón tay/chuột | Clip dịch theo con trỏ. |
| TC-F-013-02 | P1 | AC 1 | Như trên | Chụm/mở 2 ngón (mobile, trackpad); kéo góc khung chọn (desktop) | Phóng to/thu nhỏ đều quanh tâm clip (lưới vẫn vuông, tâm không trôi). |
| TC-F-013-03 | P1 | AC 1 | — | Scale xuống dưới 10% và lên trên 500% (cử chỉ và nhập số) | Chặn tại 10% và 500%; 100% = kích thước fit/fill hiện tại. |
| TC-F-013-04 | P1 | AC 1 | — | Kéo gần tâm khung, gần mép khung; rồi giữ phím bổ trợ / tắt snap | Hút vào tâm/mép, có đường dẫn; khi giữ phím/tắt snap kéo tự do. |
| TC-F-013-05 | P1 | AC 2 | — | Bấm "xoay 90°" 1, 2, 3, 4 lần, export mỗi lần | Xoay theo chiều kim đồng hồ quanh tâm (góc đỏ đi đúng chiều); 4 lần về 0°. |
| TC-F-013-06 | P1 | AC 2 | — | Nhập 45, −360, 360, 361, −361, 12.5; xoay 2 ngón tới 88°, 92°, 93,5° | 45/−360/360 nhận; 361/−361 bị chặn; bước 1° (12.5 làm tròn/không nhận — ghi lại); 88° và 92° hút về 90°; 93,5° không hút. |
| TC-F-013-07 | P1 | AC 3 | — | Lật ngang; lật dọc; lật ngang 2 lần | Gương trái–phải (góc màu đổi bên); trên–dưới; 2 lần về gốc. |
| TC-F-013-08 | P1 | AC 4 | Clip video và ảnh | Vào crop: tự do, gốc, 9:16, 16:9, 1:1, 4:5, 3:4; thu nhỏ vùng crop hết mức | Có đủ 7 lựa chọn; vùng tối thiểu 5% chiều rộng và 5% chiều cao nguồn. |
| TC-F-013-09 | P1 | AC 4 | Nguồn 1920×1080 MS-05 | Crop chính xác vùng 480×270 tại góc trên phải (vùng facecam); xác nhận; đặt fill trong khung 9:16; export | Chỉ thấy vùng đã crop (đúng toạ độ lưới); fit/fill/scale tính theo vùng crop. |
| TC-F-013-10 | P1 | AC 4 | Tiếp TC-09 | Vào lại crop; bấm đặt lại crop | Thấy toàn bộ nguồn + vùng crop cũ; đặt lại về toàn bộ nguồn. |
| TC-F-013-11 | P1 | AC 5 | — | Nhập X/Y theo pixel canvas 1080p và theo %; scale %; góc ° | Clip đến đúng vị trí; export đo toạ độ tâm lệch ≤ 2 px. |
| TC-F-013-12 | P1 | AC 6 | Clip đã dịch, scale, xoay, lật, crop | Đặt lại | Về tâm, 100%, 0°, không lật, không crop. |
| TC-F-013-13 | P1 | AC 7 | — | Mỗi thao tác kéo/chụm/xoay kết thúc bằng thả tay; undo | Mỗi lần thả = 1 bước undo. |
| TC-F-013-14 | P1 | AC 7 | Clip 4K (MR-10) | Kéo liên tục trên preview, đo fps preview | ≥ 30 fps trên cả 4 thiết bị. |
| TC-F-013-15 | P1 | AC 7 | 10 tổ hợp biến đổi (dịch, scale 37%, xoay 33°, lật, crop) trên MS-05 | Export 1080p; so với preview/khung tính toán | Vị trí/kích thước/góc trong export khớp preview, lệch ≤ 2 px (đo góc màu/giao điểm lưới). |
| TC-F-013-16 | P1 | AC 8 | 5 clip track chính, 1 clip đã crop + biến đổi | "Áp dụng cho tất cả"; undo | 4 clip còn lại nhận cùng vị trí/scale/xoay/lật, **không** nhận crop; 1 undo hoàn tác hết. |
| TC-F-013-17 | P2 | Quy tắc | — | Dịch clip ra một phần ngoài canvas, export | Phần ngoài khung bị cắt. |
| TC-F-013-18 | P2 | Quy tắc | Clip đã dịch lệch phải 200 px trong 9:16 | Đổi sang 16:9 | Vị trí tương đối được giữ (F-003). |
| TC-F-013-19 | P2 | Biên | — | Kéo clip ra hẳn ngoài khung | Cho phép, có chỉ báo clip ngoài khung. |
| TC-F-013-20 | P3 | Biên | Ảnh nhỏ | Scale 500% | Không chặn, ảnh vỡ. |
| TC-F-013-21 | P1 | Biên | MR-07 quay dọc rotation 90° | Xoay thêm 90°, export | Kết quả = xoay metadata trước + 90° của người dùng (tổng 180° so với dữ liệu thô); preview = export. |
| TC-F-013-22 | P2 | Text | Clip text | Thử dịch/scale/xoay/crop | Dịch/scale/xoay có; crop không có cho text. |
| TC-F-013-23 | P2 | Nhất quán đa nền tảng | Cùng dự án (TC-15) trên 3 nền tảng chính | Export, so khung | Toạ độ giống nhau giữa các nền tảng (lệch ≤ 2 px). |
