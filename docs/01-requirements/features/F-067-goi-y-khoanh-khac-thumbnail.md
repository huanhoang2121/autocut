# F-067 Gợi ý khoảnh khắc vui cho thumbnail
Ưu tiên: Should | Giai đoạn: v2 | Trạng thái: Ready

> **Cập nhật 2026-12-04 (từ skill talkshow của chủ dự án):** cách chủ dự án chọn ảnh: một khoảnh khắc **vui, rõ nét** của người nói **nằm trong đúng phần** talkshow cần thumbnail, **thường là một trong các highlight của phần đó**; dựng bảng ảnh thu nhỏ, chọn khung tốt nhất, rồi dò **từng bước 0,1 giây** quanh đó và giữ khung **ít nhòe nhất** ở độ phân giải gốc. Mục 6 thay [CHỜ SKILL] bằng quy tắc này; chuyển **Ready**.

> Ghi chú: một phần yêu cầu "tự tạo thumbnail" của chủ dự án (2026-12-04) — *chọn 1 khoảnh khắc vui*. App đề xuất vài khung hình ứng viên; người dùng chọn một ứng viên hoặc tự chọn khung bất kỳ (F-066 mục 2).
> - Xếp **v2**: cần AI hình ảnh mới (khuôn mặt, mắt, biểu cảm, độ nét) và AI âm thanh (tiếng cười) chạy offline; dùng chung phân tích với F-063 (nay ở M3 — chốt 2026-12-05). Trình sửa thủ công F-066 làm trước.
> - Phần **lọc chất lượng** (mặt rõ, không nhòe, không nhắm mắt) đặc tả được và kiểm thử được; phần **xếp hạng "vui"** (trọng số tín hiệu) đánh dấu **[CHỜ SKILL]**.
> - Mọi số liệu là **đề xuất của BA**, hiệu chỉnh khi có dữ liệu mẫu (Q-14).

## Bối cảnh
- Thumbnail talkshow của team dùng khoảnh khắc người nói cười/ngạc nhiên/biểu cảm mạnh. Tìm khung đẹp trong video 30–90 phút mất nhiều thời gian; khung lấy vội thường bị nhòe hoặc nhắm mắt.

## Thuật ngữ
- **Ứng viên:** một khung hình (thời điểm chính xác tới khung) được đề xuất, kèm điểm, lý do, ảnh xem trước.
- **Tín hiệu:** (âm) tiếng cười, mức phấn khích âm thanh (âm lượng/cao độ tăng đột ngột, la hét, nhiều người cùng cười); (hình) có khuôn mặt, kích thước mặt, mắt mở, biểu cảm (cười, há miệng, ngạc nhiên), độ nét/không nhòe chuyển động, không phải khung chuyển cảnh; (lời) câu nói gần đó (F-036).
- **Bộ lọc chất lượng:** điều kiện bắt buộc để một khung được làm ứng viên.

## User stories
- Là editor talkshow, tôi muốn app đưa ra khoảng 8 khung hình người nói đang cười, mặt rõ, để chọn nhanh một khung làm thumbnail.
- Là editor, tôi muốn biết vì sao khung được chọn (ví dụ "cả phòng cười", "mặt ngạc nhiên") và nghe lại vài giây quanh khung đó.
- Là editor, tôi muốn chỉnh lùi/tiến vài khung quanh ứng viên để có biểu cảm đẹp nhất.

## Acceptance criteria (Given/When/Then)
1. **Đầu vào & phạm vi**
   - Given trình sửa thumbnail (F-066) của một dự án, When chọn "gợi ý khoảnh khắc", Then chọn phạm vi: **phần đang dùng trên timeline** (mặc định) hoặc **toàn bộ video nguồn** (ví dụ video tải từ link F-062).
   - Nguồn dài tới **4 giờ**.
2. **Phân tích**
   - Chạy nền, có tiến độ %, thời gian còn lại, huỷ được (huỷ không thay đổi gì); offline trên thiết bị (NFR-05, NFR-06).
   - Dùng lại kết quả phân tích đã có cho cùng nguồn (F-063, F-036, F-037) — không phân tích lại phần đã có. Kết quả phân tích được lưu đệm gắn với nguồn; chạy gợi ý lại với thiết lập khác ≤ **10 giây** cho nguồn 60 phút.
   - Thời gian (desktop tham chiếu, đo trên i5-1135G7; MacBook Pro M1 cũng phải đạt): nguồn **60 phút** ≤ **10 phút**. Mobile: chờ Q-25 (nếu hỗ trợ, ~~đo trên Galaxy S20 FE~~ đo bắt buộc trên iPhone 15 Pro Max; Galaxy S20 FE là mục tiêu mềm — Đã chốt 2026-12-05, Android là nền tảng phụ, PRD mục 6.1).
3. **Bộ lọc chất lượng** (bắt buộc với mọi ứng viên)
   - Có ít nhất một khuôn mặt với chiều cao mặt ≥ **15%** chiều cao khung (đề xuất).
   - Mặt chính **mắt mở**, **không nhòe** chuyển động/mất nét, không bị che quá nửa (tay, micro…).
   - Không phải khung đen, khung chuyển cảnh/transition, khung có chữ/phụ đề dự án đè lên mặt (khi lấy "khung đã dựng").
   - **Chỉ tiêu:** trên bộ mẫu ≥ **10 video talkshow** (Q-14) có người chấm, ≥ **90%** ứng viên được người chấm đánh giá "mặt rõ, mắt mở, không nhòe".
4. **Danh sách ứng viên**
   - Số ứng viên mặc định **8** (chỉnh **3–20**). Các ứng viên cách nhau ≥ **10 giây** trong nguồn (chỉnh 0–60 giây) để đa dạng.
   - Mỗi ứng viên hiển thị: ảnh xem trước, thời điểm, điểm, **lý do** (các tín hiệu chính), câu nói gần đó (nếu có F-036).
   - Sắp xếp theo điểm hoặc theo thời gian; lọc theo người (khi có F-060, v2) — Could.
   - Không đủ ứng viên qua bộ lọc → hiển thị số tìm được và báo rõ; người dùng vẫn chọn khung tay (F-066 mục 2).
5. **Duyệt & dùng**
   - Chọn ứng viên → xem lớn, **nghe ±3 giây** quanh khung; tinh chỉnh **±1 khung / ±10 khung**; trong cửa sổ ±1 giây, app có thể gợi ý khung "đẹp nhất" (Should).
   - "Dùng khung này" → thêm lớp ảnh vào phương án đang chọn (hoặc thay ảnh ô ảnh của mẫu) theo F-066 mục 2 (độ phân giải nguồn).
   - Chọn nhiều ứng viên → tạo mỗi ứng viên một phương án (dùng F-069 nếu có mẫu).
6. **Xếp hạng & chọn khung** (theo skill của chủ dự án)
   - **Phạm vi theo phần:** Given bản talkshow dài đã chia phần (F-063 mục 14), When gợi ý cho thumbnail phần N, Then **mọi** ứng viên nằm trong thời gian của phần N.
   - **Ưu tiên highlight:** ứng viên nằm trong một clip highlight đã duyệt (F-063) của phần đó được cộng điểm và hiển thị lý do "thuộc highlight: <câu hỏi>"; trong 8 ứng viên đầu có ít nhất **4** ứng viên thuộc highlight (nếu phần đó có ≥ 4 highlight).
   - **Người chính:** ưu tiên mặt của người nói chính (streamer/người dẫn) — mặt lớn nhất xuất hiện nhiều nhất trong phần.
   - **Biểu cảm:** ưu tiên khung có biểu cảm mạnh (cười, há miệng, ngạc nhiên, cử chỉ tay) gần tiếng cười/phấn khích âm thanh.
   - **Tinh chỉnh độ nét:** với mỗi ứng viên, app dò các khung trong **±0,5 giây** theo bước **0,1 giây** và chọn khung **ít nhòe nhất** (độ nét cao nhất) làm khung đại diện; khung trả ra ở **độ phân giải gốc**.
   - Trọng số còn lại cấu hình được.
   - Chỉ tiêu (đề xuất BA): trên ≥ 10 phần talkshow thật, khung chủ dự án chọn cuối cùng nằm trong **±5 giây** của một trong 8 ứng viên đầu ở ≥ **60%** phần.

## Quy tắc nghiệp vụ & giới hạn
- App **không** tự chọn khung cuối cùng; người dùng luôn chọn.
- Ngưỡng và trọng số cấu hình được (không cố định trong code) để cập nhật theo skill — hình thức do Dev quyết.
- Không nhận dạng danh tính người (chỉ phát hiện có khuôn mặt và trạng thái); gắn tên người chỉ qua F-060 (v2) nếu người dùng đã tạo hồ sơ giọng.
- Mọi xử lý trên thiết bị, không gửi hình/âm lên máy chủ.
- Tính năng này chỉ gợi ý **khung hình**; chữ thumbnail thuộc F-068 (chỉ trích câu) và người dùng tự viết lại — không dùng mô hình ngôn ngữ (Q-29 đã chốt 2026-12-05).

## Trường hợp biên & lỗi
- Video không có người (chỉ màn hình game): báo "không tìm thấy khuôn mặt"; vẫn có thể gợi ý theo tín hiệu âm (Could).
- Nhiều người trong khung: bộ lọc áp cho mặt lớn nhất; ghi trong lý do số người.
- Nguồn độ phân giải thấp (≤ 480p): vẫn chạy, cảnh báo thumbnail có thể bị vỡ.
- File nguồn mất giữa chừng: dừng, báo lỗi, không dùng kết quả dở dang.
- Thiết bị không đủ bộ nhớ cho mô hình: báo rõ, không crash.

## Phụ thuộc
- F-066 (trình sửa), F-002/F-062 (nguồn), F-036 (lời nói), F-037/F-063 (phân tích dùng chung), F-060 (lọc theo người, v2).
- Quyết định kiến trúc: mô hình khuôn mặt/biểu cảm/tiếng cười offline — ADR của Dev BE.
- F-063 (danh sách highlight và chia phần — dùng cho mục 6).

## Câu hỏi mở
- *(Đã trả lời qua skill 2026-12-04)* Q-04 phần "khoảnh khắc vui": mục 6.
- Q-25 (chung): phần gợi ý AI (F-067–F-069) cần trên mobile hay chỉ desktop?
