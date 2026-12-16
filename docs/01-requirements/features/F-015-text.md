# F-015 Text: font, màu, viền, bóng, nền
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ. Yêu cầu "giống nhau trên 4 nền tảng" bắt buộc giữa iOS, macOS, Windows; Android áp dụng khi có bản Android (PRD NFR-01, NFR-08 bản 0.13). Câu chữ gốc giữ nguyên để lưu lịch sử.

## Bối cảnh
Text dùng cho tiêu đề vlog (P1), phụ đề chữ to nổi bật (P2), tên người nói/lower-third làm thủ công (P3) trước khi có template (F-017) và phụ đề tự động (F-036). Hiển thị **tiếng Việt có dấu đúng** là yêu cầu bắt buộc. Animation in/out là F-016.

## User stories
- Là editor, tôi muốn thêm chữ tiếng Việt lên video và chỉnh font, cỡ, màu để làm tiêu đề.
- Là editor highlight, tôi muốn chữ có viền đậm và bóng để đọc rõ trên mọi nền.
- Là editor talkshow, tôi muốn chữ có nền khối màu để làm tên người nói.
- Là editor, tôi muốn sao chép style chữ sang chữ khác để đồng bộ.

## Acceptance criteria (Given/When/Then)
1. **Thêm & sửa nội dung**
   - Given đang dựng, When thêm text, Then một clip text mới tạo trên track text tại playhead, thời lượng mặc định 3,0 giây, nội dung mặc định có thể sửa ngay, đặt ở giữa khung.
   - Given gõ tiếng Việt bằng bộ gõ hệ điều hành (Telex/VNI trên desktop, bàn phím mobile), Then mọi ký tự có dấu (ví dụ "Phượng, Nguyễn, Đắk Lắk, ỷ, ữ") hiển thị đúng trong ô nhập, preview và file export, không tách dấu, không lỗi ô vuông.
   - Nội dung 1–1000 ký tự, cho phép nhiều dòng (xuống dòng thủ công) và tự xuống dòng khi vượt chiều rộng hộp chữ.
   - Căn lề: trái / giữa / phải.
2. **Font**
   - Given chọn text, Then chọn được từ bộ font có sẵn, tối thiểu 15 font hỗ trợ đầy đủ tiếng Việt, gồm ít nhất: có chân, không chân, chữ đậm dày (cho highlight), viết tay.
   - Cỡ chữ: 8 – 400 ~~pt~~ **px** (theo canvas 1080p — cạnh ngắn của canvas = 1080 px; *làm rõ 2026-12-07, đề xuất BA: đơn vị là px trên canvas 1080p, tự quy đổi theo độ phân giải export*), bước 1; kiểu: đậm, nghiêng (nếu font hỗ trợ), gạch chân; khoảng cách chữ và khoảng cách dòng chỉnh được.
3. **Màu chữ**
   - Chọn màu bằng bảng màu có sẵn (≥ 20 màu) hoặc nhập mã HEX; độ trong suốt 0–100%.
4. **Viền (stroke)**
   - Bật/tắt; màu; độ dày 0 – 20 px (theo canvas 1080p). Given viền 8 px đen trên chữ trắng, Then viền bao đều quanh mọi nét chữ kể cả dấu tiếng Việt.
5. **Bóng (shadow)**
   - Bật/tắt; màu; độ trong suốt 0–100%; độ mờ 0–20 px; khoảng lệch X/Y -50 đến 50 px.
6. **Nền chữ**
   - Bật/tắt; màu; độ trong suốt 0–100%; khoảng đệm 0–50 px; bo góc 0–50 px. Nền bao theo khối chữ (Designer quyết dạng theo từng dòng hay cả khối — xem câu hỏi mở).
   - *(Bổ sung 2026-12-16 — cần cho mẫu chữ "Highlight mặc định" F-074 mục 4a, chốt từ clip mẫu chủ dự án)*: nền phải có chế độ **theo từng dòng** (mỗi dòng một dải riêng, ôm theo bề rộng dòng) và **kiểu mép nét cọ / răng cưa** (ngoài hình chữ nhật/bo góc). Given chữ 2 dòng dài khác nhau, nền theo từng dòng, mép nét cọ, màu #F9D308, Then mỗi dòng có một dải vàng riêng dài theo dòng đó, mép răng cưa, hiển thị và export giống nhau trên iOS/macOS/Windows.
7. **Vị trí, kích thước, xoay**
   - Kéo/phóng to/xoay text trên preview như F-013 (không có crop).
8. **Sao chép style**
   - Given text A đã chỉnh style, When sao chép style và dán vào text B, C, Then B, C nhận font, cỡ, màu, viền, bóng, nền của A, giữ nguyên nội dung và thời gian; 1 bước undo.
   - Given text A, When "áp dụng style cho tất cả text trên cùng track", Then mọi text trên track đó nhận style của A.
9. **Hiển thị & export**
   - Preview cập nhật style ngay khi thay đổi (≤ 200 ms).
   - Given text có viền/bóng/nền, When export 1080p và 4K, Then text sắc nét (dựng theo độ phân giải export, không phóng to từ bản nhỏ), vị trí khớp preview (≤ 2 px ở 1080p).

## Quy tắc nghiệp vụ & giới hạn
- Text là clip trên track text: split/trim/xoá/nhân bản theo F-008, kéo thả theo F-005.
- Kích thước/khoảng cách tính theo canvas 1080p và co giãn tỉ lệ theo độ phân giải export.
- Chuỗi lưu dạng Unicode chuẩn hoá NFC để hiển thị dấu ổn định giữa các nền tảng.
- Font tích hợp phải có giấy phép cho phép nhúng vào app và dùng thương mại trong video người dùng xuất ra.
- Kết quả hiển thị phải giống nhau trên 4 nền tảng (cùng font tích hợp — không phụ thuộc font của hệ điều hành).

## Trường hợp biên & lỗi
- Text rỗng khi thoát ô nhập: xoá clip text (hoặc giữ nội dung cũ nếu đang sửa) — Designer quyết, nhưng không được để clip text rỗng vô hình.
- Ký tự font không hỗ trợ (emoji, ký tự đặc biệt): hiển thị bằng font dự phòng, không hiện ô vuông.
- Chữ vượt ngoài khung: cho phép, có chỉ báo.
- Dán đoạn văn > 1000 ký tự: cắt ở 1000 và thông báo.

## Phụ thuộc
- F-005, F-008, F-013, F-016 (animation), F-017 (template), F-036 (phụ đề dùng chung bộ style), F-023.

## Câu hỏi mở
- Q-F015-1: Có cần cho người dùng **nhập font riêng** (TTF/OTF) ở MVP? Editor thường dùng font nhận diện riêng của từng creator — đề xuất BA: Should MVP.
- Q-F015-2: Chủ dự án có danh sách font tiếng Việt mong muốn (và giấy phép) không?
- Q-F015-3: Có cần tô màu riêng từng từ trong một text (nhấn mạnh từ khoá — phổ biến trong phụ đề highlight)?
- Q-F015-4: Có cần lưu "style của tôi" (preset) để dùng lại giữa các dự án ở MVP?
- Q-F015-5: Nền chữ bao theo từng dòng hay một khối chung? *(2026-12-16: clip mẫu của chủ dự án dùng **theo từng dòng** → bắt buộc có chế độ này (mục 6); có cần thêm chế độ "một khối" hay không vẫn để Designer quyết.)*
