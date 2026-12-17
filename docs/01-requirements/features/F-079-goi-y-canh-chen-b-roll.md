# F-079 Gợi ý cảnh chèn (B-roll) từ kho footage của team
Ưu tiên: Should | Giai đoạn: **v2** — **Đã chốt 2026-12-17** (Q-41d) | Nền tảng: Windows, macOS (bắt buộc); iOS khi kho có trên máy | Trạng thái: Ready *(phần gợi ý theo thẻ)*; phần gợi ý bằng AI theo nghĩa — Draft

> **Nguồn (2026-12-17):** **tham khảo tính năng** từ một dự án mã nguồn mở cùng loại (không ghi tên). Chủ dự án đồng ý: gợi ý từ **kho footage của team có gắn thẻ**; nguồn ngoài (kho ảnh/video miễn phí trên mạng, YouTube) **không làm ở v2** (Đã chốt 2026-12-17 — Q-F079-3, quyền sử dụng).
>
> **Lý do v2:** cần F-036 (M3); kho footage dùng chung team gần với F-048 (kho nội bộ, v2); M3 đã đầy.

## Bối cảnh
- Vlog/talkshow thu sẵn cần chèn cảnh minh hoạ khi người nói nhắc tới một thứ (món ăn, địa điểm, sản phẩm, game). Team có sẵn nhiều footage cũ nhưng tìm lại mất thời gian.

## Thuật ngữ
- **Kho footage:** tập video/ảnh team chọn làm cảnh chèn, mỗi mục có **thẻ** (từ khoá tiếng Việt, ví dụ "phở", "Đà Lạt", "bàn phím").
- **Track cảnh chèn:** track hình riêng trên timeline, nằm trên track chính, chứa các đoạn cảnh chèn (tiếng của cảnh chèn mặc định tắt).

## User stories
- Là editor vlog, tôi muốn khi người nói nhắc tới thứ có trong kho footage, app gợi ý đoạn cảnh chèn 2–6 giây đúng chỗ đó, để tôi chỉ cần duyệt.
- Là thành viên team, tôi muốn gắn thẻ footage một lần để cả team dùng lại.

## Acceptance criteria (Given/When/Then)
1. **Kho footage và thẻ**
   - Thêm thư mục/tệp vào kho (máy tính: chọn thư mục, kể cả ổ mạng/thư mục đồng bộ); mỗi mục gắn **nhiều thẻ**; sửa/xoá thẻ; lọc theo thẻ; xem trước.
   - Thẻ có thể gắn cho **một khoảng** trong video dài (ví dụ 00:12–00:20 là "phở"), không chỉ cả file.
   - Dùng chung team: xuất/nhập danh sách thẻ bằng file (như F-058 mục 7) trước khi có dịch vụ nội bộ; kho trên ổ chung dùng đường dẫn tương đối (đề xuất BA).
   - Kho 5000 mục: tìm theo thẻ ≤ **1 giây** (đề xuất BA).
2. **Gợi ý theo thẻ** (Ready)
   - Given dự án có phụ đề/transcript (F-036), When chọn "Gợi ý cảnh chèn", Then app tìm trong transcript các từ/cụm **khớp thẻ** (không phân biệt hoa thường; có tuỳ chọn không phân biệt dấu; khớp cả từ, không khớp giữa từ) và tạo đề xuất: vị trí = từ mốc đầu của cụm khớp, thời lượng **2–6 giây** (mặc định 3 s, kéo dài tới hết câu nếu câu ≤ 6 s), nguồn = đoạn kho có thẻ đó.
   - Một thẻ có nhiều mục kho → gợi ý mục chưa dùng trong dự án trước, xem các lựa chọn khác (≤ 5) cho mỗi đề xuất.
   - Hai đề xuất cách nhau < **4 giây** → giữ cái đầu (đề xuất BA); tối đa 1 cảnh chèn / 10 giây mặc định.
   - Không gợi ý trong khoảng clip con có chữ tiêu đề được che hay khung F-064 nhiều vùng (đề xuất BA: vẫn gợi ý nhưng gắn cờ "Đè bố cục").
3. **Gợi ý theo nghĩa bằng AI** (Draft)
   - Ngoài khớp thẻ, AI offline so nghĩa câu nói với mô tả/nội dung footage để gợi ý khi lời nói không trùng chữ với thẻ (ví dụ nói "tô bún bò" → footage thẻ "món ăn Huế"). Chi tiết, mô hình, chỉ tiêu: chờ spike Dev và Q-F079-2.
4. **Duyệt và chèn**
   - Danh sách đề xuất (thời điểm, câu nói, thẻ khớp, ảnh thu nhỏ); xem thử; chọn/bỏ; đổi mục kho; chỉnh thời lượng 1–10 s. Không có điểm số.
   - "Chèn các mục đã chọn" → đặt đoạn lên **track cảnh chèn**, tiếng cảnh chèn tắt, tiếng track chính giữ nguyên; cảnh chèn phủ kín khung theo tỉ lệ dự án (crop giữa); 1 bước undo.
   - Đoạn cảnh chèn là clip thường: trim, di chuyển, xoá, đổi bằng mục kho khác.
5. **Thiếu file:** mục kho bị chuyển/xoá → cảnh chèn trong dự án báo "thiếu file" như F-001 mục 6; gói F-073 đóng gói footage đã chèn như media thường.

## Quy tắc nghiệp vụ & giới hạn
- Chỉ dùng footage team có quyền sử dụng; app không tự tải nội dung từ mạng ở bản này.
- Mọi xử lý trên thiết bị.

## Trường hợp biên & lỗi
- Thẻ quá chung ("ăn", "đi") khớp quá nhiều → cho đánh dấu thẻ "không tự gợi ý".
- Kho trên ổ mạng mất kết nối → báo, đề xuất chỉ từ phần có sẵn.

## Phụ thuộc
- F-036, F-005 (track), F-013, F-031 (lớp hình trên track phụ), F-048 (kho nội bộ — đồng bộ sau), F-001, F-073, F-075 (AI qua kênh gợi ý/chèn cảnh).

## Câu hỏi mở
- **Q-F079-1** *(giai đoạn v2 Đã chốt 2026-12-17; **còn mở**: ai quản lý kho footage/thẻ, kho đặt ở đâu)*: ai quản lý kho footage/thẻ (mỗi người hay một người cho cả team)? Kho đặt ở đâu (ổ chung, thư mục đồng bộ)?
- **Q-F079-2** *(còn mở — BA chưa có đề xuất; phần AI theo nghĩa giữ Draft)*: Có cần gợi ý theo nghĩa bằng AI (mục 3), hay khớp thẻ là đủ?
- **Q-F079-3 — Đã chốt 2026-12-17 (theo đề xuất): không dùng nguồn ngoài ở v2.** Câu gốc: Có cần nguồn ngoài (kho ảnh/video miễn phí trên mạng, trích từ YouTube) không? Lưu ý: phải đúng giấy phép từng nguồn, nội dung YouTube của người khác thường **không** được phép dùng lại; nếu làm, chỉ dùng nguồn có giấy phép rõ và ghi công (như F-059). Đề xuất BA: không làm ở v2.
