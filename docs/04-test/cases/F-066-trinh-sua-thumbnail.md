# Test case — F-066 Trình sửa thumbnail
Đặc tả: `docs/01-requirements/features/F-066-trinh-sua-thumbnail.md` (Ready) · Mốc: M3 (Should; mục 13 xoá nền đề xuất v2 — case để P3, chạy nếu Dev kéo vào M3) · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu: MS-01 (số khung trên hình), MR-01 (khung talkshow PewPew), MR-10 (4K), MR-07 (quay dọc), logo PNG trong suốt, font tiếng Việt. Đo ảnh xuất: `ffprobe` (kích thước, pix_fmt), `exiftool`/`identify` (sRGB), so pixel với ảnh chụp trình sửa.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-066-01 | P1 | AC 1 | Dự án đang mở | Chọn "thumbnail" lần đầu và lần 2 | Tạo bộ thumbnail; lần 2 mở bộ cũ. |
| TC-F-066-02 | P1 | AC 1 | Video trong kho/lịch sử tải F-062; dự án đang mở có video này | "Làm thumbnail" | Tạo dự án mới (tỉ lệ theo video) + mở bộ thumbnail; nếu đang mở dự án có video thì hỏi dùng dự án hiện tại hay tạo mới. |
| TC-F-066-03 | P1 | AC 1 | Đã sửa thumbnail | Kill app sau 6 s; mở lại | Khôi phục đầy đủ (tự lưu như dự án). |
| TC-F-066-04 | P1 | AC 2 | MS-01, playhead khung 1234 | Lấy khung (khung gốc) | Lớp ảnh đúng khung 1234 (số in trên hình), độ phân giải nguồn, không có phụ đề/chữ dự án, áp xoay metadata (thử MR-07). |
| TC-F-066-05 | P1 | AC 2 | Dự án có bố cục F-064 + phụ đề | Lấy khung "đã dựng" | Giống preview (bố cục, chữ, phụ đề) ở độ phân giải dự án. |
| TC-F-066-06 | P1 | AC 2 | Lớp ảnh đã crop + đặt vị trí | Tua nguồn riêng ±1 khung, ±1 s, tự do | Đổi khung đúng bước; giữ vị trí/kích thước/crop. |
| TC-F-066-07 | P1 | AC 2 | Nguồn 1080p H.264; 4K | Lấy khung, bấm giờ | ≤ 1 s (1080p), ≤ 2 s (4K) trên 4 thiết bị. |
| TC-F-066-08 | P2 | AC 2 | — | Crop lớp ảnh; thêm ảnh từ file (JPG, PNG, HEIC, WebP) | Như F-013; ảnh từ file thêm được. |
| TC-F-066-09 | P1 | AC 3 | — | Chọn 1280×720 (mặc định), 1080×1920, 1080×1080; đổi kích thước có lớp sát mép | Đúng kích thước; lớp giữ vị trí %; lớp ra ngoài có chỉ báo. |
| TC-F-066-10 | P2 | AC 3 | — | Nền màu, chuyển màu 2 điểm, ảnh, mờ của lớp chính; lưới, snap (tắt được); lớp phủ vùng hay bị che (mặc định tắt) | Đều hoạt động. |
| TC-F-066-11 | P1 | AC 4 | Lớp bất kỳ | Scale 9/10/500/501%; xoay −181/−180/180/181, 88° (hút 90), 86°; lật; mờ 0–100; thứ tự; ẩn; khoá; nhân bản; xoá; nhập số | Giới hạn đúng; hút trong 3°; thao tác đều đúng. |
| TC-F-066-12 | P1 | AC 4 | 20 lớp | Thêm lớp 21 | Chặn + báo. |
| TC-F-066-13 | P1 | AC 4 | — | Mỗi thao tác rồi undo/redo trong trình sửa; kiểm undo của dự án | 1 bước/lần thả tay; lịch sử riêng, không lẫn với timeline. |
| TC-F-066-14 | P1 | AC 4 | Ảnh 4K + 10 lớp | Kéo/phóng/xoay liên tục, đo fps | ≥ 30 fps trên 4 thiết bị. |
| TC-F-066-15 | P1 | AC 5 | Lớp chữ | Đặt font, cỡ, màu, viền 0/30/31 px, bóng, nền chữ, căn, khoảng cách, hoa/thường | Viền 0–30 nhận; thuộc tính áp đúng. |
| TC-F-066-16 | P1 | AC 5 | "MÔN ĐĂNG HỘ ĐỐI" | Tô "HỘ ĐỐI" đỏ cam, phần đầu trắng; sửa chữ "ĐỐI" → "ĐỐ" | Nhiều màu trong một lớp; từ sửa giữ màu của nó. |
| TC-F-066-17 | P1 | AC 5 | — | Gradient 2 điểm, đổi hướng | Áp đúng (đo màu 2 đầu chữ). |
| TC-F-066-18 | P1 | AC 5 | Lớp chữ có viền đen dày + bóng khối | Sửa nội dung chữ | Viền/bóng tự cập nhật theo (không lệch, không còn chữ cũ). |
| TC-F-066-19 | P1 | AC 5 | 2 dòng "TỰ THƠM" / "CÓ BIẾN THÁI KHÔNG?" | "Cùng bề rộng" chọn dòng 2 làm chuẩn; bật "giữ cùng bề rộng" rồi sửa dòng 1 | Bề rộng 2 dòng lệch ≤ 2 px (đo bounding box trên ảnh xuất 1280×720), căn giữa cùng trục; sửa vẫn giữ. |
| TC-F-066-20 | P1 | AC 5 | — | Gõ 120 và 121 ký tự; xuống dòng thủ công/tự động | 120 nhận, 121 chặn. |
| TC-F-066-21 | P1 | AC 5 | "Ỷ Ữ Ặ Ỡ" viền 30 px, khoảng cách dòng nhỏ nhất | Xuất | Dấu trên/dưới không bị cắt; NFC. |
| TC-F-066-22 | P1 | AC 5 | Gõ "ĐÉO HIỂU" | Xem; che; bỏ qua; xuất khi chưa xử lý | Đánh dấu "cần xem"; che → "PIU HIỂU" (mỗi âm tiết 1 chữ thay thế, theo chữ hoa); bỏ qua được; không tự che, không chặn xuất. |
| TC-F-066-23 | P2 | AC 6 | Logo PNG trong suốt | Thêm; lưu mẫu creator; tạo phương án mới từ mẫu | Giữ trong suốt; logo được nhớ trong mẫu. |
| TC-F-066-24 | P1 | AC 7 | — | Áp mẫu A "Tâm sự đêm khuya" với 1 ảnh đã tách nền + chữ 2 dòng | Nền tối, phủ đen từ trái; 2 dòng trắng cùng cỡ, không viền, bóng mềm, căn trái x = 82, Francois One; nhãn Roboto đậm sửa được; vị trí lệch ≤ 2 px so với đặc tả. |
| TC-F-066-25 | P1 | AC 7 | — | Áp mẫu B "Live hằng ngày", câu "CẢM GIÁC MẠNH" | 1 dòng phía dưới, hơi cong; "CẢM GIÁC" đen, "MẠNH" chuyển màu đỏ cam → vàng cam; viền trắng, bóng khối đen; không che mặt. |
| TC-F-066-25b | P1 | AC 7 | — | Áp mẫu C "Đi cùng Pew", một câu ngắn và một câu dài | Khung hình phủ kín; tiêu đề trắng 2 dòng trong vùng y 200–505, câu dài tự về cỡ nhỏ hơn; nhãn "ĐI CÙNG PEW" luôn ở x = 73, chân chữ y ≈ 635. |
| TC-F-066-26 | P1 | AC 7 | — | Kiểm mẫu trống 16:9, 9:16, 1:1; áp mẫu khi chưa có ảnh/chữ; undo | Có đủ mẫu trống; ô trống hiện "chọn khung hình"/"nhập câu chữ"; áp mẫu = 1 undo; chỉnh tay được sau đó. Mẫu A/B gắn hồ sơ creator mẫu, nhân bản cho creator khác được. |
| TC-F-066-27 | P1 | AC 8 | Phương án hoàn chỉnh | Lưu mẫu (tên 50/51 ký tự, trùng tên cùng creator); áp lên dự án khác | Tên 1–50, không trùng; creator dùng chung danh sách F-064; ảnh khung + chữ lưu thành chỗ trống (chữ cố định giữ nếu chọn). |
| TC-F-066-28 | P2 | AC 8 | 100 mẫu | Lọc theo creator, đổi tên, nhân bản, xoá; sửa mẫu rồi xem phương án cũ | Đủ 100; phương án cũ không đổi. |
| TC-F-066-29 | P2 | AC 8 | — | Xuất mẫu có logo → nhập máy khác thiếu font | Nhập kèm logo; font thiếu → cảnh báo, thay font mặc định có dấu. |
| TC-F-066-30 | P1 | AC 9 | — | Tạo 12 phương án, thử thứ 13; nhân bản; đổi tên; xoá | Tối đa 12. |
| TC-F-066-31 | P1 | AC 9 | 6 phương án | So sánh 2–6 cạnh nhau ở 168 px, 360 px, cỡ thật; đánh dấu "đã chọn" | Hiển thị đúng 3 cỡ; đánh dấu được. |
| TC-F-066-32 | P1 | AC 10 | Phương án 1280×720 | Xuất JPG 90, JPG 60/59/100, PNG; ffprobe/exiftool | Đúng kích thước; JPG 60–100 (59 chặn), mặc định 90; sRGB. |
| TC-F-066-33 | P1 | AC 10 | Ảnh nhiều chi tiết (JPG > 2 MB ở 90) | Xuất JPG | Tự giảm chất lượng (≥ 70) cho ≤ 2 MB, báo chất lượng thực tế; vẫn vượt → báo + gợi ý, cho lưu khi đồng ý. Ghi hành vi PNG vượt giới hạn. |
| TC-F-066-34 | P1 | AC 10 | — | So ảnh xuất với ảnh chụp trình sửa | Lệch vị trí lớp ≤ 2 px; màu không khác thấy được; chữ/dấu giống hệt. |
| TC-F-066-35 | P1 | AC 10 | — | Xuất 1 phương án, bấm giờ | ≤ 2 s desktop (i5), ≤ 4 s mobile (S20 FE); ghi M1/iPhone. |
| TC-F-066-36 | P1 | AC 10 | Dự án F-063 ngày 11282026, phần 2; thumbnail cả buổi | Xuất nhiều phương án | Tên `11282026Talkshow_02_Thumb.png`; `11282026_Thumb.png` (đã tồn tại → `11282026_Live_Thumb.png`); khác: `<tên dự án>_thumb_<phương án>`; không ghi đè; desktop nhớ thư mục, mặc định thư mục ngày live; mobile lưu thư viện ảnh. Should: kèm `<tên>_anh.png`. Mẫu A/B mặc định PNG 1280×720; không watermark. |
| TC-F-066-37 | P1 | AC 11 | Chế độ máy bay | Toàn bộ luồng | Hoạt động. |
| TC-F-066-38 | P2 | AC 12 | Khung MR-01 | Áp mẫu A | Đỉnh đầu cách mép trên ≤ 2% chiều cao, ngực tới mép dưới, mặt ≈ 35–40% bề rộng (nếu có nhận biết mặt; nếu chưa: chỉnh tay được, ghi lại). |
| TC-F-066-39 | P2 | AC 12 | Lớp chữ đè lên mặt/miệng | Đặt chữ | Cảnh báo trên canvas và danh sách phương án (khi nhận biết được mặt). Người quay mặt ra xa ô chữ → gợi ý lật ngang; lật = 1 undo, giữ vị trí ô. |
| TC-F-066-40 | P1 | AC 12 | Khoá tỉ lệ bật | Nhập bề rộng mới | Ảnh co giãn đều, không bị crop ngầm. |
| TC-F-066-41 | P3 | AC 13 | ≥ 30 khung talkshow (nếu Dev làm xoá nền ở M3) | Xoá nền, bấm giờ, chấm điểm | ≤ 5 s/ảnh 1080p desktop; ≥ 90% không mất tóc/tai/tay, không còn khung chat; bật/tắt được. |
