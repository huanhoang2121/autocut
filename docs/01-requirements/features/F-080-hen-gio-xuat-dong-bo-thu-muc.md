# F-080 Hẹn giờ xuất và tự đưa file vào thư mục đồng bộ
Ưu tiên: Could | Giai đoạn: **v2** (giai đoạn sau) — **Đã chốt 2026-12-17** (Q-41e) | Nền tảng: Windows, macOS | Trạng thái: Draft

> **Nguồn (2026-12-17):** **tham khảo tính năng** từ một dự án mã nguồn mở cùng loại (không ghi tên). Chủ dự án đồng ý ghi là **giai đoạn sau**; tài khoản/quyền là câu hỏi mở.
>
> **Lý do Could v2:** F-023/F-074 đã cho chọn thư mục xuất (chọn thẳng thư mục đồng bộ là dùng được ngay); hẹn giờ chủ yếu tiện cho lô dài chạy ban đêm trên máy tính.

## Bối cảnh
- Xuất cả lô highlight (F-074) mất lâu; editor muốn hẹn giờ chạy (ví dụ 23:00) và sáng ra file đã nằm trong thư mục chung để người đăng bài lấy.

## User stories
- Là editor, tôi muốn hẹn giờ cho một lần xuất/lô xuất để máy chạy khi tôi không dùng.
- Là editor, tôi muốn file xuất xong tự nằm trong thư mục đồng bộ của team (ví dụ thư mục của ứng dụng đồng bộ đám mây trên máy) mà không phải chép tay.

## Acceptance criteria (nháp)
1. **Hàng đợi xuất hẹn giờ:** thêm lần xuất (dự án hoặc lô clip con) vào hàng đợi với giờ bắt đầu; app phải đang mở (đề xuất BA — không chạy khi app tắt ở bản đầu); tới giờ thì chạy lần lượt theo F-023/F-074; xem/sửa/huỷ mục trong hàng đợi; nội dung xuất = trạng thái dự án **lúc tới giờ** hay **lúc hẹn** (Q-F080-2).
2. **Thư mục đích sau khi xuất:** chọn "thư mục đồng bộ" (một thư mục trên máy); xuất xong và kiểm thời lượng đạt → chép/chuyển file vào đó; không ghi đè (quy tắc F-074 mục 7). App **không** đăng nhập dịch vụ đám mây, chỉ ghi vào thư mục cục bộ do ứng dụng đồng bộ của hệ điều hành quản lý (đề xuất BA).
3. Máy ngủ/tắt trước giờ hẹn → lần mở sau báo "Lần xuất hẹn lúc … chưa chạy" với Chạy ngay / Huỷ. Có tuỳ chọn giữ máy không ngủ khi có lịch (đề xuất BA).
4. Tổng kết sau khi chạy (như F-074 mục 10) có ghi file đã đưa vào thư mục đồng bộ.

## Phụ thuộc
- F-023, F-074, F-075 (AI có thể hẹn giờ qua kênh — cùng quy tắc không ghi đè).

## Câu hỏi mở
- ~~**Q-F080-1:** Thư mục đồng bộ cục bộ hay app tự tải lên đám mây? Tài khoản nào?~~ **Đã chốt 2026-12-17 (theo đề xuất):** chỉ ghi vào **thư mục đồng bộ cục bộ**; app **không** đăng nhập dịch vụ đám mây, không cần tài khoản trong app.
- **Q-F080-2** *(còn mở — BA chưa có đề xuất)*: Xuất theo nội dung lúc hẹn hay lúc tới giờ?
- ~~**Q-F080-3:** Chạy khi app đã tắt?~~ **Đã chốt 2026-12-17 (theo đề xuất):** **không** — app phải đang mở.
