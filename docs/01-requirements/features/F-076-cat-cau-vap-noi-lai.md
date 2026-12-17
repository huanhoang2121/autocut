# F-076 Tự cắt câu nói vấp / nói lại (dựa trên transcript)
Ưu tiên: Should | Giai đoạn: **v2 (đầu v2)** — **Đã chốt 2026-12-17** (Q-F076-1, Q-41a) | Nền tảng: Windows, macOS, iOS (Android khi có F-036) | Trạng thái: Ready

> **Nguồn (2026-12-17):** chủ dự án đồng ý đưa vào backlog các chức năng **tham khảo tính năng** từ một dự án mã nguồn mở cùng loại (không ghi tên sản phẩm theo CLAUDE.md). Phạm vi dùng: video team tự quay và livestream của các creator trong team.
>
> **Lý do đề xuất v2 (không M3):** cần F-036 (nhận dạng có mốc từng từ, M3) và mở rộng F-037 cắt khoảng lặng (M3, còn Draft); M3 đã có 15 tính năng; chất lượng nhận biết câu vấp cần bộ dữ liệu mẫu (Q-14) để đặt ngưỡng. Nếu chủ dự án cần sớm, phần "cắt câu lặp lại nguyên văn" (mục 2a) là phần dễ nhất có thể làm cùng F-037 ở M3.

## Bối cảnh
- Video tự quay (vlog, talkshow thu sẵn, đoạn giới thiệu) thường có câu nói vấp rồi nói lại: "hôm nay mình sẽ… à hôm nay mình sẽ giới thiệu…", hoặc quay lại nguyên một câu (retake). Editor đang tự nghe và cắt tay từng chỗ.
- F-037 cắt khoảng lặng; F-076 mở rộng sang cắt **lời nói thừa** dựa trên văn bản nhận dạng (F-036), cùng cách làm: app đề xuất → người dùng **duyệt** → áp dụng.

## Thuật ngữ
- **Câu vấp (false start):** đoạn lời bắt đầu một ý rồi bỏ dở, ngay sau đó người nói bắt đầu lại với cùng phần mở đầu.
- **Nói lại (retake):** người nói nói lại gần như nguyên câu trước (thường sau một khoảng dừng hoặc câu như "làm lại", "nói lại nhé").
- **Đề xuất cắt:** một khoảng thời gian app đề nghị xoá, kèm loại và lý do.

## User stories
- Là editor vlog, tôi muốn app tìm các chỗ tôi nói vấp/nói lại và đề xuất cắt bản hỏng, để không phải nghe lại cả video.
- Là editor, tôi muốn nghe thử từng chỗ trước khi cắt và giữ lại chỗ app đoán sai.

## Acceptance criteria (Given/When/Then)
1. **Chạy phân tích**
   - Given dự án có clip có lời nói, When chọn "Tìm câu vấp / nói lại" cho clip đang chọn hoặc cả dự án, Then app dùng kết quả nhận dạng có mốc từng từ đã có (F-036; chưa có thì chạy nhận dạng trước, có tiến độ, huỷ được); không có mạng vẫn chạy.
   - Thời gian (desktop tham chiếu, đề xuất BA): khi đã có nhận dạng, phân tích 30 phút lời nói ≤ **10 giây**.
2. **Loại đề xuất** (bật/tắt từng loại)
   - **(a) Lặp nguyên văn:** hai chuỗi ≥ **3 từ** liền nhau giống nhau (bỏ qua dấu câu, hoa thường; cho phép khác ≤ 1 từ), chuỗi sau bắt đầu trong vòng **10 giây** sau chuỗi trước → đề xuất cắt **bản trước** (từ đầu chuỗi trước tới ngay trước đầu chuỗi sau).
   - **(b) Câu vấp:** đoạn lời bị bỏ dở (dừng giữa câu, có từ đệm "à, ờ, ừm" hoặc khoảng lặng ≥ 300 ms) rồi người nói bắt đầu lại bằng ≥ **2 từ** đầu giống đoạn trước → đề xuất cắt đoạn bỏ dở cùng từ đệm và khoảng lặng giữa.
   - **(c) Câu báo hiệu nói lại:** cụm cấu hình được (mặc định: "làm lại", "nói lại", "quay lại nhé", "lại nhé", "cắt đoạn này") → đề xuất cắt từ đầu câu hỏng trước đó tới hết cụm báo hiệu (đề xuất BA).
   - **(d) Từ đệm riêng lẻ** ("à", "ờ", "ừm", "ơ") dài ≥ 0,3 s đứng riêng: **tắt mặc định** (nhiều creator giữ cho tự nhiên); bật được.
3. **Duyệt** — app **không bao giờ tự cắt** khi chưa duyệt.
   - Danh sách đề xuất theo thời gian: thời điểm, loại, văn bản bị cắt (gạch ngang) và văn bản giữ lại ngay sau, lý do. Không hiện điểm số (giữ nguyên tắc DQ-28).
   - Mỗi đề xuất: **nghe thử trước/sau khi cắt** (phát từ 2 giây trước tới 2 giây sau chỗ cắt), chỉnh mép, chọn/bỏ. Mặc định: (a), (b), (c) chọn sẵn; (d) không chọn sẵn.
   - Đề xuất hiện trên timeline thành vùng đánh dấu (Designer quyết cách hiển thị).
4. **Áp dụng**
   - Given đã chọn n đề xuất, When "Cắt các chỗ đã chọn", Then app xoá các khoảng đó trên **mọi track gắn với clip** (hình + tiếng của clip; chữ/phụ đề gắn theo clip đi theo F-036 mục 10), dồn khoảng trống (ripple) trên track chính; **1 bước undo** cho cả lần.
   - Mép cắt bám mốc từ và **điểm trũng năng lượng ± 0,15 s** (như F-053 mục 7, F-063 mục 5); không nghe thấy một phần âm tiết ở chỗ nối.
   - Chỗ nối có thể bật chuyển cảnh nhẹ (zoom bậc F-077 hoặc hoà tiếng ngắn 20–50 ms để tránh tiếng "tách") — tiếng hoà mặc định bật (đề xuất BA), hình mặc định cắt thẳng.
   - Không cắt vào phần đã có vùng tắt tiếng, chữ tiêu đề hoặc clip con đã khoá mã HL mà không hỏi: đề xuất chạm các đối tượng này mang cờ "Ảnh hưởng <đối tượng>".
5. **Chất lượng** (đề xuất BA, đo trên bộ mẫu Q-14 có đánh dấu tay)
   - Loại (a): ≥ **90%** chỗ lặp nguyên văn được tìm ra; ≥ **85%** đề xuất đúng.
   - Loại (b), (c): ≥ **70%** tìm ra; ≥ **75%** đề xuất đúng.
   - **0** chỗ nối nghe thấy một phần âm tiết trên bộ mẫu.

## Quy tắc nghiệp vụ & giới hạn
- Dùng chung nhận dạng offline của F-036; không gửi dữ liệu ra ngoài.
- Chỉ xét lời nói của clip có âm thanh nói chuyện; bỏ qua clip nhạc nền/nhạc thay thế.
- Livestream talkshow: F-063 đã có cơ chế đoạn bỏ riêng; F-076 dùng được trên dự án F-063 sau khi tạo, như dự án thường.

## Trường hợp biên & lỗi
- Lặp có chủ ý (điệp ngữ, hát, "nhanh nhanh nhanh"): có thể bị đề xuất nhầm → người dùng bỏ chọn; cụm < 3 từ không tính loại (a).
- Hai người nói lặp lời nhau (talkshow nhiều người): chỉ tính lặp **cùng người nói** nếu nhận biết được người nói; không biết → vẫn đề xuất, gắn cờ "Có thể là người khác nói".
- Nhận dạng sai làm hai câu khác nhau trông giống nhau → người dùng nghe thử và bỏ chọn.

## Phụ thuộc
- F-036 (mốc từng từ), F-037 (khung đề xuất → duyệt → cắt dùng chung), F-005/F-008 (ripple delete), F-006, F-053 mục 7 (đường năng lượng), F-077 (chỗ nối), F-075 (lệnh chạy phân tích/áp dụng qua kênh AI, áp dụng cần cùng quy tắc xác nhận xoá ≥ 10 clip hoặc > 30% thời lượng).

## Câu hỏi mở
- ~~**Q-F076-1:** Giai đoạn: v2 hay kéo phần (a) vào M3?~~ **Đã chốt 2026-12-17 (theo đề xuất):** cả F-076 ở **v2 đầu**; **không** kéo phần "lặp nguyên văn" vào M3.
- **Q-F076-2** *(còn mở — cần thông tin từ team; trong lúc chờ dùng mặc định ở mục 2: cụm "làm lại, nói lại, quay lại nhé, lại nhé, cắt đoạn này", từ đệm không cắt mặc định)*: Cụm báo hiệu nói lại team hay dùng khi quay (ngoài "làm lại", "nói lại")? Từ đệm có nên cắt mặc định cho creator nào không?
