# F-069 Tự tạo nhiều phương án thumbnail
Ưu tiên: Should | Giai đoạn: v2 | Trạng thái: Ready

> **Cập nhật 2026-12-04 (từ skill talkshow của chủ dự án):** bộ thumbnail chuẩn của một buổi live = **mỗi phần talkshow một thumbnail** (mẫu A "Tâm sự đêm khuya") + **một thumbnail cả buổi live** (mẫu B) — F-066 mục 7. Quy tắc ghép và phong cách lấy từ F-066 mục 7, 12, 13; F-067 mục 6; F-068 mục 3, 6. Chuyển **Ready**.

> Ghi chú: phần "tự tạo" trong yêu cầu thumbnail của chủ dự án (2026-12-04): từ một dự án talkshow hoặc video tải từ link YouTube (F-062), app **ghép khoảnh khắc gợi ý (F-067) + câu chữ gợi ý (F-068) + mẫu thumbnail của creator (F-066)** thành vài phương án sẵn để người dùng so sánh, sửa, xuất.
> - Xếp **v2** vì phụ thuộc F-067, F-068 (v2) và quy tắc phong cách/cách ghép chờ skill.
> - Phần phụ thuộc skill đánh dấu **[CHỜ SKILL]**. Mọi số liệu là **đề xuất của BA**.

> **Cập nhật 2026-12-05 (chủ dự án chốt Q-29):** chữ trên phương án là câu **trích** (bản rút gọn F-068); người dùng tự viết lại chủ đề. Tự viết lại bằng mô hình ngôn ngữ là ngoài phạm vi.

## User stories
- Là editor talkshow, tôi muốn bấm một lần để có 4 phương án thumbnail theo mẫu của creator, rồi chỉ việc chọn và chỉnh.
- Là editor, tôi muốn dán link YouTube của tập đã đăng và nhận phương án thumbnail mà không cần dựng dự án.

## Luồng chính
1. Chọn nguồn: dự án đang dựng, hoặc video từ F-062 (tạo dự án theo F-066 mục 1).
2. Chọn creator và mẫu thumbnail (một hoặc nhiều mẫu); chọn số phương án.
3. App chạy/dùng lại phân tích F-067 và F-068 (tiến độ, huỷ được, offline).
4. App ghép → tạo phương án trong bộ thumbnail (F-066) → mở chế độ so sánh.
5. Người dùng chọn, sửa (F-066), xuất (F-066 mục 10).

## Acceptance criteria (Given/When/Then)
1. **Thiết lập**
   - Số phương án mặc định **4** (chỉnh **1–8**; tổng không vượt 12 phương án/bộ của F-066 — vượt thì báo).
   - Chọn 1–3 mẫu; nhiều mẫu thì phương án chia đều theo mẫu.
   - Chưa có mẫu của creator → dùng mẫu có sẵn của app (F-066 mục 7) và gợi ý lưu mẫu.
   - **Chế độ "bộ thumbnail buổi live"** (Should): Given bản talkshow dài đã chia N phần (F-063 mục 14), When chọn chế độ này, Then app tạo cho **mỗi phần** các phương án theo mẫu A (mặc định 2 phương án/phần) và cho **cả buổi** các phương án theo mẫu B (mặc định 2), đặt tên theo F-066 mục 10 (`<MMDDYYYY>Talkshow_0N_Thumb`, `<MMDDYYYY>_Thumb`), sắp thứ tự phần 01, 02…, rồi thumbnail cả buổi. Tổng phương án vượt 12 → tạo theo nhiều bộ hoặc báo (Designer quyết).
2. **Ghép**
   - Mỗi phương án = 1 khoảnh khắc (F-067) + 1 câu (F-068) + mẫu; mặc định các phương án dùng **khoảnh khắc khác nhau**.
   - **Ghép câu với khoảnh khắc:** nếu khoảnh khắc thuộc một highlight (F-063), dùng chữ câu hỏi của highlight đó (bản rút gọn 2 dòng của F-068); nếu không, ưu tiên câu hỏi trong cửa sổ **±30 giây** quanh khoảnh khắc; không có thì lấy câu điểm cao nhất chưa dùng.
   - Chữ dùng **bản rút gọn** của F-068 (2 dòng, in hoa — chỉ bỏ bớt từ của câu gốc), đã che từ cấm theo F-068 mục 4; mẫu A áp thao tác **"cùng bề rộng"** cho 2 dòng (F-066 mục 5). App **không** tự viết lại câu (Q-29 đã chốt 2026-12-05); mỗi phương án được đánh dấu "chữ trích từ lời nói — cần viết lại" để người dùng tự viết lại chủ đề trong F-066 trước khi xuất (nhắc, không chặn xuất; dấu này mất khi người dùng sửa chữ — *đề xuất BA*).
   - **Ảnh người rất to** theo F-066 mục 12: đầu chạm mép trên (≤ 2% chiều cao), ngực tới mép dưới, bề rộng mặt **35–40%** bề rộng trang; mặt không dồn sát mép trái.
   - **Không che mặt/miệng:** ô chữ/logo đè lên vùng khuôn mặt chính (gồm miệng) ≤ **5%** diện tích mặt; được đè lên tay. Nếu mẫu làm chữ đè mặt nhiều hơn, app dịch/phóng lớp ảnh để đưa mặt ra khỏi vùng chữ; không được thì vẫn tạo và gắn cảnh báo.
   - **Lật ảnh tự động:** Given hướng mặt/cử chỉ quay ra xa ô chữ, Then phương án dùng ảnh đã **lật ngang** (ghi chú "đã lật" trên phương án, bỏ lật được bằng 1 thao tác).
   - **Xoá nền người** (F-066 mục 13) được áp mặc định cho mẫu A/B khi tính năng có sẵn; chưa có thì giữ nguyên ảnh và không vẽ hộp che lên người.
3. **Thời gian**
   - Khi kết quả phân tích F-067/F-068 đã có: tạo 4 phương án ≤ **10 giây** desktop tham chiếu (i5-1135G7). Chưa có: cộng thời gian phân tích theo F-067/F-068.
   - Huỷ giữa chừng: không tạo phương án nào.
4. **Kết quả**
   - Phương án tạo ra là phương án bình thường của F-066 (sửa, nhân bản, xuất được); tên mặc định "Tự động 1", "Tự động 2"…; ghi nguồn gốc (thời điểm khoảnh khắc, câu gốc) để người dùng đổi khung/câu khác nhanh.
   - Mỗi phương án có thao tác **đổi khoảnh khắc** (chọn ứng viên khác F-067) và **đổi câu** (câu khác F-068) mà giữ nguyên bố cục/style.
   - App không tự xuất; người dùng chọn và xuất.
5. **Phong cách**: theo mẫu A/B của F-066 mục 7 (màu đỏ cam chuyển màu + trắng viền đen, chữ in hoa, nền tối/đen, ảnh tách nền). Font cụ thể theo file mẫu gốc khi chủ dự án cung cấp (Q-04 phần còn lại).
6. **Chỉ tiêu** (đề xuất BA, bộ mẫu ≥ 10 phần talkshow): ≥ **90%** phương án tự tạo đạt cả 3 điều kiện kiểm được bằng đo: đầu chạm mép trên (≤ 2%), mặt 35–40% bề rộng, chữ đè mặt ≤ 5%.

## Quy tắc nghiệp vụ & giới hạn
- Mọi xử lý offline trên thiết bị.
- Quy tắc ghép và phong cách cấu hình được (không cố định trong code) để cập nhật theo skill.
- Không dùng mô hình ngôn ngữ (sinh văn bản) để viết lại chữ thumbnail (Q-29 đã chốt 2026-12-05).

## Ngoài phạm vi
- Tự viết lại/tóm tắt chủ đề thành câu chữ mới cho thumbnail — người dùng tự viết (Q-29, 2026-12-05).

## Trường hợp biên & lỗi
- F-067 trả ít khoảnh khắc hơn số phương án: tạo số phương án tối đa có thể, báo rõ; có thể dùng lại khoảnh khắc với câu khác (tuỳ chọn).
- Không có câu (video không lời): phương án để trống ô chữ, đánh dấu "chưa có chữ".
- Mẫu cần 2 khoảnh khắc: dùng 2 ứng viên khác nhau cách nhau ≥ 10 giây.

## Phụ thuộc
- F-066 (gồm mục 13 xoá nền ảnh tĩnh), F-067, F-068, F-062, F-063 (highlight, chia phần), F-036, F-052; F-046 (logo).

## Câu hỏi mở
- *(Đã trả lời qua skill 2026-12-04)* Q-04 phần quy tắc ghép và phong cách.
- *(Đã chốt 2026-12-05)* Q-29: chỉ trích câu, người dùng tự viết lại; không tự viết lại bằng mô hình ngôn ngữ.
- Q-24 (chung, cập nhật): xoá nền ảnh tĩnh — chốt giai đoạn (BA đề xuất v2 cùng F-069).
- Q-25 (chung): có cần trên mobile không.
