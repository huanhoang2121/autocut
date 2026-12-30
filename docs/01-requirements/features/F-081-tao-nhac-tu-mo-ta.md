# F-081 Tạo nhạc nền từ mô tả
Ưu tiên: Should | Giai đoạn: MVP (mốc M3) | Nền tảng: Windows, macOS | Trạng thái: Ready

> **Chủ dự án yêu cầu 2026-12-30:** "thêm chức năng cho người dùng mô tả và tự tạo nhạc". Đã chốt cùng ngày: **chỉ nhạc không lời, đúng vibe vlog**; độ dài **chọn mức có sẵn**; tạo **trên máy**, máy nào chạy được thì mở; dùng **cả ACE-Step và YuE2**. Mục gắn **[ĐX]** là đề xuất, chưa chốt.

## Bối cảnh
Editor vlog tìm nhạc trên thư viện miễn phí mất thời gian, và bài "không bản quyền" vẫn có thể bị khiếu nại. Tạo nhạc riêng ngay trong app cho ra bài đúng ý mà không phải đi tìm.

## User stories
- Là editor vlog, tôi muốn gõ vài chữ mô tả và nhận một bài nhạc nền không lời.
- Là editor, tôi muốn làm việc tiếp trong lúc nhạc đang được tạo.

## Quy tắc
1. **Mô tả:** tối đa 300 ký tự, tiếng Việt hoặc tiếng Anh. Mô hình không hiểu tiếng Việt (đã đo với ACE-Step), nên app đổi các từ thường dùng về nhạc và cảnh sang tiếng Anh; phần chữ gốc vẫn gửi kèm.
2. **Kiểu nhạc vlog**, chọn một hoặc không chọn: Du lịch vui tươi · Lo-fi thư giãn · Ăn uống dí dỏm · Điện ảnh cảm xúc · Review funky · Nhẹ nhàng gia đình. Phải có mô tả hoặc kiểu.
3. **Độ dài:** 30 giây · 1 phút (mặc định) · 2 phút · 3 phút. Dài hơn video thì tự cắt khi thêm (F-018 quy tắc 3); ngắn hơn thì dùng lặp bài (F-018 quy tắc 10). YuE2 tự quyết độ dài nên chỉ gần đúng, app nói rõ điều này.
4. **Luôn không lời.** Không có ô nhập lời hát, không có giọng.
5. **Chạy trên máy**, mô tả và nhạc không gửi đi đâu.
6. **Máy không chạy được** (thiếu bộ tạo nhạc, RAM dưới 8 GB, điện thoại): vẫn mở được cửa sổ, app nói rõ lý do và không cho bấm tạo.
7. Mỗi lúc chỉ tạo một bài. Có tiến độ, thời gian còn lại ước tính, nút Dừng. Đóng cửa sổ thì tạo tiếp ở nền, tiến độ hiện trong panel Nhạc. Đóng app thì dừng.
8. Xong thì bài vào **Nhạc của tôi** (F-058), lọc riêng bằng "Tự tạo"; nhật ký nguồn ghi tên mô hình và địa chỉ; ghi chú giấy phép giữ mô tả đã gửi cho mô hình. Nghe thử rồi mới thêm vào video.
9. App **không khẳng định** nhạc tạo ra an toàn bản quyền; bài bị khiếu nại thì cấm như mọi bài khác (F-058).
10. Kênh trợ lý AI (F-075): chưa có lệnh tạo nhạc ở bản đầu **[ĐX]**.

## Acceptance criteria
1. Given máy chạy được, When gõ "đi biển có guitar", chọn Lo-fi, 30 giây và bấm Tạo nhạc, Then có một bài dài 30 ± 1 giây (ACE-Step) trong Nhạc của tôi, nguồn ghi tên mô hình.
2. Given đang tạo, When đóng cửa sổ, Then việc tạo vẫn chạy và panel Nhạc hiện tiến độ.
3. Given đang tạo, When bấm Dừng, Then chương trình tạo nhạc thoát, không thêm bài, không để lại file tạm.
4. Given RAM dưới 8 GB hoặc thiếu bộ tạo nhạc, Then nêu lý do, không có nút Tạo nhạc.
5. Given hết bộ nhớ hoặc đầy ổ khi đang tạo, Then báo đúng lý do, app không bị đóng.
6. Mô tả gửi mô hình luôn có yêu cầu không lời.

## Phụ thuộc
F-018 (thêm nhạc), F-058 (Nhạc của tôi, nhật ký nguồn). Kỹ thuật: `docs/03-architecture/m3-music-generation.md`.

## Câu hỏi mở
- **Q-F081-1:** Giấy phép trọng số YuE2 cho người làm nội dung dùng và kiếm tiền từ nhạc tạo ra, nhưng công ty dùng thương mại thì phải xin phép, và không được đóng gói sẵn mô hình trong app. Cần xác định team thuộc trường hợp nào trước khi mở YuE2 cho cả team.
