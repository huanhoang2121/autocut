# F-061 Giữ giọng người nói, bỏ giọng ca sĩ (lọc giọng khi thay nhạc)
Ưu tiên: Should | Giai đoạn: v2 | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ (được phép thiếu tính năng AI nặng). Chỉ tiêu ghi "đo trên Galaxy S20 FE" đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên iPhone 15 Pro Max (và desktop tham chiếu), **mục tiêu mềm** trên Galaxy S20 FE. Câu chữ gốc giữ nguyên để lưu lịch sử.

> Ghi chú: tính năng bổ sung theo yêu cầu chủ dự án (2026-12-04): *"Thay nhạc anh vẫn muốn lọc tiếng người đang nói, có thể nhận diện đâu là ca sĩ đâu là người đang nói không?"*
> Vấn đề: tách nhạc thông thường (F-056) chia "giọng" và "nhạc đệm" — **giọng ca sĩ rơi vào cùng phần giọng với người đang nói**. Khi thay nhạc, giọng ca sĩ còn lại chồng lên nhạc mới và vẫn mang nguy cơ bản quyền. F-061 mở rộng F-056: tách thêm phần giọng thành **giọng người nói** (khớp hồ sơ F-060) và **giọng hát/giọng khác**, rồi chỉ giữ giọng người nói.
> **Rủi ro kỹ thuật rất cao** (đặc biệt khi người nói chồng lên đoạn hát) → **v2**, cần spike sau khi F-056 ổn định. Mọi số liệu là **đề xuất của BA**, thấp hơn F-056 có chủ đích và phải hiệu chỉnh trên dữ liệu mẫu (Q-16).

## Bối cảnh
- Clip highlight hay có streamer nói trong khi bài hát có lời đang phát. Người dùng muốn: bỏ nhạc **và** giọng ca sĩ, giữ lời streamer, rồi thay nhạc khác (F-055 "thay nhạc").
- Có hai cách phân biệt:
  1. **Có hồ sơ giọng (F-060):** giữ giọng khớp người nói đã đăng ký, bỏ giọng không khớp → chính xác hơn.
  2. **Không có hồ sơ:** chỉ phân biệt **nói** và **hát** theo đặc điểm âm thanh → kém chính xác hơn, không xử lý được người nói hát theo.

## Thuật ngữ
- **Thành phần mở rộng (so với F-056):** **Người nói** (giọng khớp hồ sơ đã chọn, hoặc giọng đang nói khi không có hồ sơ) · **Giọng hát / giọng khác** · **Nhạc** · **Còn lại**.
- **Nhãn đoạn giọng:** *chỉ nói* · *chỉ hát* · *nói chồng lên hát* · *im lặng* (từ F-057; ánh xạ ở F-057 mục Thuật ngữ) + cờ *người nói đang hát* (giọng hát khớp hồ sơ).
- **Ước lượng:** đoạn mà app không chắc chắn kết quả (đặc biệt nói chồng lên hát) — được đánh dấu để người dùng nghe lại.

## User stories
- Là editor highlight, tôi muốn khi thay nhạc thì bỏ cả giọng ca sĩ, chỉ giữ giọng streamer.
- Là editor, tôi muốn chọn hồ sơ giọng của streamer để app biết giữ giọng nào.
- Là editor, tôi muốn thấy đoạn nào là nói, hát, nói chồng lên hát trên timeline để kiểm tra.
- Là editor, khi streamer hát theo bài hát, tôi muốn tự quyết giữ hay bỏ đoạn đó.
- Là editor, tôi muốn nghe A-B và nghe riêng từng phần để biết kết quả có dùng được không.

## Luồng chính
1. Chọn clip/vùng (hoặc đoạn F-057 có cờ "có lời hát") → chọn "Giữ người nói" (hoặc thiết lập sẵn "Thay nhạc – giữ người nói").
2. Chọn **0..4 hồ sơ giọng** (F-060); 0 hồ sơ = chế độ "chỉ phân biệt nói/hát" (hiển thị cảnh báo độ chính xác thấp hơn).
3. Xử lý (như F-056 mục 3) → hiển thị phân loại đoạn trên timeline để duyệt.
4. Duyệt các đoạn "ước lượng" và "người nói đang hát"; nghe A-B; giữ/bỏ từng đoạn.
5. Áp dụng; tuỳ chọn "thay nhạc" (F-055 mục 5).

## Acceptance criteria (Given/When/Then)
1. **Phạm vi & thiết lập** (kế thừa F-056 mục 1–3)
   - Áp dụng cho cả clip hoặc vùng (tối thiểu 1,0 giây); nhiều clip cùng lúc là 1 bước undo; chỉ xử lý phần đang dùng + đệm 2 giây.
   - Mức thành phần 0–100%, bước 5%: Người nói / Giọng hát & giọng khác / Nhạc / Còn lại.
   - Thiết lập sẵn **"Thay nhạc – giữ người nói"** = 100 / 0 / 0 / 100 (mặc định của F-061); **"Chỉ giữ người nói"** = 100 / 0 / 0 / 0.
   - Đổi mức sau khi xử lý xong: nghe thay đổi ≤ 300 ms, không xử lý lại.
   - Đổi hồ sơ giọng đã chọn: **phải xử lý lại** (báo trước thời gian ước tính).
2. **Phân loại & hiển thị để duyệt** (dùng chung luồng duyệt F-057 mục 5–6)
   - Sau xử lý, timeline hiển thị các đoạn giọng theo nhãn *chỉ nói / chỉ hát / nói chồng lên hát / im lặng* và cờ *người nói đang hát*, *ước lượng*.
   - Danh sách duyệt: thời điểm, độ dài, nhãn, hành động hiện tại (**giữ người nói** / **bỏ toàn bộ giọng** / **giữ toàn bộ giọng**), trạng thái "cần xem".
   - Mặc định hành động: *chỉ nói* → giữ người nói; *chỉ hát* (không khớp hồ sơ) → bỏ toàn bộ giọng; *nói chồng lên hát* → giữ người nói, gắn **ước lượng**, "cần xem"; *người nói đang hát* → **giữ** (xem mục 4), "cần xem".
   - Đổi hành động từng đoạn hoặc hàng loạt: 1 bước undo; nghe lại ngay (≤ 300 ms).
   - Đoạn ngắn nhất hiển thị: **0,5 giây**; mép đoạn chỉnh được (≤ 10 ms).
3. **Chất lượng** (đề xuất)
   - **Có hồ sơ giọng**, đo trên bộ mẫu Q-16:
     - Phân loại đoạn ≥ 2 giây là giọng người nói hay giọng hát/khác: đúng ≥ **90%** theo thời lượng ở đoạn *chỉ nói* và *chỉ hát*.
     - Đoạn *chỉ hát*: giọng ca sĩ còn lại giảm ≥ **20 dB** (như nhạc ở F-056).
     - Đoạn *nói chồng lên hát*: giọng ca sĩ giảm ≥ **10 dB**; giọng người nói lệch mức ≤ ±2 dB; đánh giá nghe ≥ **60%** đoạn "dùng được" (thấp có chủ đích; phần còn lại người dùng xử lý bằng F-055).
   - **Không có hồ sơ**: phân biệt nói/hát đúng ≥ **80%** theo thời lượng ở đoạn *chỉ nói*/*chỉ hát*; đoạn *nói chồng lên hát* **luôn** gắn ước lượng, không đặt chỉ tiêu giảm giọng ca sĩ.
   - Đồng bộ: lệch thời gian ≤ 5 ms (như F-056).
4. **Trường hợp khó — hành vi bắt buộc**
   - **Người nói hát theo bài hát** (giọng khớp hồ sơ nhưng đang hát): mặc định **giữ**, gắn cờ *người nói đang hát* + "cần xem"; người dùng đổi sang **bỏ toàn bộ giọng** hoặc tạo vùng tắt (F-055) cho đoạn đó. Có lọc "chỉ hiện đoạn người nói đang hát". (Lý do giữ mặc định: tránh mất lời người nói; lưu ý lời hát của người nói vẫn có thể mang nguy cơ bản quyền.)
   - **Nói chồng lên đoạn hát:** chất lượng giảm; luôn đánh dấu *ước lượng*; nghe A-B được ngay từ danh sách.
   - **Ca sĩ có giọng giống người nói:** giọng ca sĩ có thể bị giữ nhầm. Given độ tương đồng nằm trong vùng không chắc chắn (ngưỡng Dev đề xuất), Then đánh dấu *ước lượng* thay vì tự giữ; không yêu cầu chỉ tiêu riêng.
   - **Không có hồ sơ giọng:** cho phép chạy; hiển thị cảnh báo "Chưa có hồ sơ giọng — app chỉ phân biệt nói và hát, độ chính xác thấp hơn, không nhận ra người nói hát theo"; có lối tắt tạo hồ sơ (F-060) từ đoạn *chỉ nói* trong chính clip này.
   - **Nhiều người nói** (talkshow): chọn nhiều hồ sơ; giọng không khớp hồ sơ nào nhưng đang **nói** (khách không đăng ký) → mặc định **giữ** và gắn "người nói chưa đăng ký".
5. **A-B & nghe riêng** (như F-056 mục 4): so sánh gốc/đã xử lý tại đúng vị trí, chuyển ≤ 150 ms; solo từng thành phần (gồm "Giọng hát & giọng khác").
6. **Thời gian xử lý** (đề xuất, trên thiết bị): ≤ **1,5 lần** thời gian của F-056 cho cùng độ dài (ví dụ 90 giây: ≤ 70 giây desktop — đo trên laptop i5-1135G7, ≤ 4,5 phút mobile — đo trên Galaxy S20 FE; MacBook Pro M1, iPhone 15 Pro Max cũng phải đạt — PRD mục 6.1).
7. **Phi phá huỷ, undo, đi theo clip, export, mạng**: như F-056 mục 8–11 (gỡ hiệu ứng → âm gốc; mỗi thao tác 1 bước undo; export khớp preview; chưa xử lý xong thì hỏi khi export; chạy trên thiết bị, không cần mạng, dữ liệu giọng không rời thiết bị — F-060 mục 4; chủ dự án chốt offline 2026-12-04).
8. **Lưu ý bản quyền**: như F-056 mục 12, bổ sung: *"App có thể nhận nhầm giọng ca sĩ là người nói (và ngược lại). Hãy nghe lại các đoạn được đánh dấu trước khi đăng."*

## Quy tắc nghiệp vụ & giới hạn
- Một clip có **một** hiệu ứng tách: hoặc F-056 hoặc F-061 (F-061 là chế độ mở rộng; chuyển giữa hai chế độ phải xử lý lại).
- Thứ tự xử lý âm: như F-056.
- Không lưu dữ liệu đặc trưng giọng vào dự án (chỉ tham chiếu hồ sơ — F-060).

## Trường hợp biên & lỗi
- Hồ sơ đã chọn bị xoá trong lúc xử lý: dừng xử lý, báo, dự án không đổi.
- Bài hát không lời: kết quả tương đương F-056.
- Clip không có người nói: toàn bộ giọng (hát) bị bỏ theo mặc định; không lỗi.
- Hát rap/đọc nhanh (gần với nói): dễ nhầm là *chỉ nói* khi không có hồ sơ → đánh dấu ước lượng nếu độ tin cậy thấp.
- Người nói dùng bộ đổi giọng/hiệu ứng giọng khi live: khớp hồ sơ kém; ghi chú cho Tester.

## Ngoài phạm vi
- Nhận diện tên bài hát/ca sĩ (Q-17). Nhận diện danh tính người nói ngoài các hồ sơ người dùng tự tạo.

## Phụ thuộc
- F-056 (bắt buộc — nền tảng tách), F-060 (hồ sơ giọng — khuyến nghị), F-057 (luồng duyệt, nhãn đoạn), F-055 (thay nhạc, tắt tay), F-005, F-006, F-007, F-023, F-001.

## Câu hỏi mở
- *(Đã trả lời 2026-12-04)* Chạy offline trên thiết bị; dữ liệu giọng không rời thiết bị.
- Q-16 (chung, liên kết Q-14): bộ clip mẫu có **nhạc có lời + streamer nói chồng**, có đoạn streamer **hát theo**, để đo các chỉ tiêu mục 3.
