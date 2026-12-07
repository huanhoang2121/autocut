# Test case — F-015 Text: font, màu, viền, bóng, nền
Đặc tả: `docs/01-requirements/features/F-015-text.md` (Ready) · Mốc: M2 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-015-01 | P1 | AC 1 | Playhead 00:05 | Thêm text | Clip text mới trên track text tại 00:05, dài 3,0 s, nội dung mặc định sửa được ngay, ở giữa khung. |
| TC-F-015-02 | P1 | AC 1 | Windows (Unikey/EVKey Telex và VNI), macOS (bộ gõ Telex hệ thống), iOS/Android (bàn phím Việt) | Gõ "Phượng, Nguyễn, Đắk Lắk, ỷ, ữ, Tâm sự đêm khuya" | Ô nhập, preview, export đều đúng dấu; không tách dấu, không ô vuông; chuỗi lưu NFC (kiểm JSON). |
| TC-F-015-03 | P1 | AC 1 | — | Nội dung 1 ký tự; 1000 ký tự; dán 1500 ký tự; nhiều dòng thủ công; câu dài vượt bề rộng hộp | 1–1000 nhận; dán 1500 cắt ở 1000 và thông báo; xuống dòng thủ công và tự xuống dòng đúng. |
| TC-F-015-04 | P1 | AC 1 | — | Căn trái/giữa/phải | Đúng căn lề trong preview và export. |
| TC-F-015-05 | P1 | AC 2 | — | Duyệt bộ font, gõ chuỗi tiếng Việt đầy đủ dấu với từng font | ≥ 15 font, đủ có chân, không chân, đậm dày, viết tay; mọi font hiển thị đủ dấu tiếng Việt. |
| TC-F-015-06 | P1 | AC 2 | — | Cỡ 7, 8, 400, 401; đậm, nghiêng, gạch chân; khoảng cách chữ/dòng | 8–400 nhận, ngoài chặn; kiểu chữ áp dụng (nghiêng chỉ khi font hỗ trợ). |
| TC-F-015-07 | P1 | AC 3 | — | Chọn từ bảng màu; nhập HEX `#FF6600`, `FF6600`, `#GGGGGG`; độ trong suốt 0/50/100% | Bảng ≥ 20 màu; HEX hợp lệ áp dụng đúng màu (đo pixel export ±2/255); HEX sai bị từ chối. |
| TC-F-015-08 | P1 | AC 4 | Chữ trắng "Đắk Lắk ỷ ữ" | Viền đen 8 px; thử 0, 20, 21 px; export, phóng to | Viền bao đều mọi nét kể cả dấu; 0–20 nhận, 21 chặn. |
| TC-F-015-09 | P1 | AC 5 | — | Bóng: màu, trong suốt, mờ 0/20/21, lệch X/Y −50/50/51 | Giá trị trong khoảng áp dụng đúng; ngoài chặn. |
| TC-F-015-10 | P1 | AC 6 | Text 2 dòng | Nền: màu, trong suốt, đệm 0/50, bo 0/50 | Nền bao khối chữ đúng tham số (theo thiết kế: từng dòng hoặc cả khối). |
| TC-F-015-11 | P1 | AC 7 | — | Kéo, phóng to, xoay text trên preview | Như F-013 (hút tâm/mép, nhập số); không có crop. |
| TC-F-015-12 | P1 | AC 8 | Text A đã style; B, C | Sao chép style A, dán vào B và C; undo | B, C nhận font/cỡ/màu/viền/bóng/nền; giữ nội dung + thời gian; 1 undo hoàn tác cả hai. |
| TC-F-015-13 | P1 | AC 8 | 10 text trên track text 1, 3 text track 2 | "Áp dụng style cho tất cả text trên cùng track" từ A ở track 1 | 10 text track 1 đổi style; track 2 không đổi. |
| TC-F-015-14 | P1 | AC 9 | — | Đổi style, bấm giờ | Preview cập nhật ≤ 200 ms. |
| TC-F-015-15 | P1 | AC 9 | Text có viền/bóng/nền, cỡ 24 | Export 1080p và 4K; phóng to 400% so sánh | 4K sắc nét (không nhoè như phóng từ 1080p: độ sắc mép gấp đôi tần số); vị trí khớp preview ≤ 2 px ở 1080p. |
| TC-F-015-16 | P1 | Quy tắc | Cùng dự án text trên 3 nền tảng chính + Android | Export, so khung | Hiển thị giống nhau (cùng font tích hợp, không lấy font hệ điều hành); lệch ≤ 2 px. |
| TC-F-015-17 | P2 | Quy tắc | Text | Split/trim/xoá/nhân bản/kéo thả | Theo F-008/F-005. |
| TC-F-015-18 | P2 | Biên | Text mới | Xoá hết nội dung, thoát ô nhập | Không còn clip text rỗng vô hình (bị xoá hoặc khôi phục nội dung cũ). |
| TC-F-015-19 | P2 | Biên | — | Gõ emoji "😂🔥", ký tự đặc biệt "₫ © ™ ½" | Hiển thị bằng font dự phòng, không ô vuông; export giống preview. |
| TC-F-015-20 | P2 | Biên | — | Kéo chữ ra ngoài khung | Cho phép, có chỉ báo. |
| TC-F-015-21 | P2 | Quy tắc | — | Text cỡ 100 trên 9:16, export 720p/1080p/4K | Kích thước co giãn tỉ lệ theo độ phân giải (chiều cao chữ ở 4K = 2× ở 1080p ±2 px). |
| TC-F-015-22 | P3 | Giấy phép | — | Kiểm danh sách font trong third-party | Mỗi font có giấy phép cho nhúng + dùng thương mại trong video (đối chiếu `docs/03-architecture/third-party.md`). |
