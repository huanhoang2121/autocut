# F-057 Tự động phát hiện đoạn có nhạc / giọng hát
Ưu tiên: Should | Giai đoạn: v2 | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ (được phép thiếu tính năng AI nặng). Chỉ tiêu ghi "đo trên Galaxy S20 FE" đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên iPhone 15 Pro Max (và desktop tham chiếu), **mục tiêu mềm** trên Galaxy S20 FE. Câu chữ gốc giữ nguyên để lưu lịch sử.

> Ghi chú: tính năng bổ sung theo yêu cầu chủ dự án (2026-12-04) về nhạc bản quyền, mở rộng cùng ngày để phân loại **nói / hát** (phục vụ F-061). App **phân loại âm thanh** theo đoạn, đánh dấu trên timeline để người dùng **duyệt**, rồi áp dụng **hàng loạt** F-055 (tắt/giảm/thay nhạc), F-056 (tách nhạc) hoặc F-061 (giữ người nói, bỏ ca sĩ). Luồng duyệt dùng chung mô hình với F-053.
> Lý do xếp **v2**: clip highlight ngắn (15–90 giây) người dùng tự nghe tìm nhạc được và dùng F-055/F-056 thủ công ở MVP; giá trị hàng loạt tăng khi số lượng clip lớn/nguồn dài và khi đã có F-056, F-061 để áp dụng. Có thể kéo lên nếu chủ dự án cần (Q-15).
> Mọi số liệu là **đề xuất của BA**, hiệu chỉnh khi có dữ liệu mẫu (Q-16).

## Bối cảnh
- Editor không biết trước nhạc bản quyền xuất hiện ở đâu trong clip; với nhiều clip hoặc clip dài, nghe lại để tìm tốn thời gian.
- Cách xử lý phụ thuộc loại đoạn: **chỉ có nhạc** → tắt/thay (F-055) là đủ; **người nói chồng lên nhạc** → cần tách (F-056); **có giọng ca sĩ** → cần F-061 nếu muốn bỏ cả giọng hát.

## Thuật ngữ — nhãn đoạn (đề xuất)
| Nhãn | Ý nghĩa | Hành động gợi ý mặc định |
|---|---|---|
| **Im lặng** | Mức âm thấp (đề xuất < −50 dBFS) | Không đề xuất |
| **Chỉ nói** | Có người nói, không phát hiện nhạc | Không đề xuất |
| **Nhạc** | Có nhạc, không có người nói | F-055 Tắt hẳn |
| **Nói + nhạc** | Người nói chồng lên nhạc | F-056 "Bỏ nhạc" |
| **Khác** | Tiếng game/ồn, không nói, không nhạc | Không đề xuất |

- Cờ **"có lời hát"** gắn thêm cho đoạn **Nhạc** và **Nói + nhạc** khi phát hiện giọng hát. Ánh xạ sang 4 loại mà chủ dự án nêu: *chỉ nói* = Chỉ nói; *chỉ hát* = Nhạc + có lời hát; *nói chồng lên hát* = Nói + nhạc + có lời hát; *im lặng* = Im lặng. Với đoạn có cờ này, hành động gợi ý là **F-061** khi F-061 khả dụng (nếu không thì như bảng trên kèm cảnh báo "giọng ca sĩ sẽ còn lại").
- Cờ **"người nói đang hát"**: khi có hồ sơ giọng (F-060) và giọng hát khớp hồ sơ (streamer hát theo) — xem F-061.
- **Đoạn đề xuất:** đoạn có nhãn Nhạc hoặc Nói + nhạc, được đưa vào danh sách duyệt.

## User stories
- Là editor highlight, tôi muốn app tự đánh dấu chỗ nào trong clip có nhạc để không phải nghe lại toàn bộ.
- Là editor, tôi muốn biết đoạn nào chỉ có nhạc, đoạn nào có người nói chồng lên nhạc, đoạn nào có giọng ca sĩ, để chọn cách xử lý phù hợp.
- Là editor, tôi muốn duyệt nhanh, bỏ đoạn báo nhầm, chỉnh mép, rồi áp dụng một lần cho tất cả.
- Là editor, tôi muốn quét cả dự án nhiều clip một lần.

## Acceptance criteria (Given/When/Then)
1. **Phạm vi quét**
   - Chọn: clip đang chọn (mặc định nếu có) / toàn bộ dự án. Chỉ quét phần đang dùng (sau trim), đệm tối đa 2 giây mỗi bên.
   - Mặc định **bỏ qua**: clip nhạc nền người dùng tự thêm (F-018), clip nhạc thay thế (F-055/F-058/F-059), clip tắt tiếng cả clip (F-014). Người dùng bỏ/thêm từng clip trước khi quét.
2. **Tốc độ** (đề xuất, chạy trên thiết bị, không cần mạng)
   - 90 giây âm thanh: ≤ **5 giây** desktop (đo trên laptop i5-1135G7), ≤ **15 giây** mobile (đo trên Galaxy S20 FE).
   - 10 phút: ≤ **30 giây** desktop (i5-1135G7), ≤ **90 giây** mobile (S20 FE).
   - MacBook Pro M1 và iPhone 15 Pro Max cũng phải đạt các mức tương ứng (PRD mục 6.1).
   - Có tiến độ, huỷ được; huỷ thì dự án không thay đổi. Vẫn thao tác timeline được trong lúc quét.
   - Cờ "có lời hát" / "người nói đang hát" được phép chạy chậm hơn (thêm tối đa 100% thời gian) nếu cần mô hình nặng hơn.
3. **Quy tắc tạo đoạn**
   - Độ phân giải nhãn nội bộ do Dev quyết; đoạn đề xuất có độ dài tối thiểu **1,0 giây**; hai đoạn cùng nhãn cách nhau < **1,0 giây** được gộp.
   - Đoạn đề xuất được nới thêm đệm **250 ms** mỗi bên (chỉnh 0–2000 ms, mức ứng dụng), cắt theo mép clip.
   - Mỗi đoạn có **độ tin cậy**; đoạn dưới ngưỡng (Dev đề xuất sau khi đo) không chọn sẵn và đánh dấu "cần xem".
4. **Độ chính xác** (đề xuất, đo trên bộ mẫu Q-16 có đánh dấu tay theo thời gian)
   - **Có nhạc (Nhạc hoặc Nói + nhạc)**, với nhạc ở mức ≥ **−20 dB** so với giọng: tỉ lệ phát hiện theo thời lượng ≥ **90%**; tỉ lệ đúng theo thời lượng của phần báo có nhạc ≥ **85%**.
   - Nhạc nhỏ hơn −20 dB so với giọng: không đặt chỉ tiêu (ghi chú: nền tảng vẫn có thể nhận diện phần này — xem lưu ý bản quyền).
   - **Mép đoạn** lệch ≤ **1,0 giây** so với mốc tay trong ≥ 90% trường hợp.
   - **Phân biệt Nhạc với Nói + nhạc:** đúng ≥ **85%** theo thời lượng.
   - **Cờ "có lời hát"** (không có hồ sơ giọng): đúng ≥ **75%** theo thời lượng; có hồ sơ giọng (F-060): ≥ **85%** (đề xuất, mức thấp do độ khó cao — xem F-061).
5. **Duyệt — danh sách** (giống F-053 mục 4)
   - Mỗi đoạn hiển thị: thời điểm bắt đầu–kết thúc trên timeline, độ dài, nhãn (+ cờ), clip/track, hành động gợi ý, trạng thái chọn, "cần xem".
   - Lọc theo nhãn, theo cờ "có lời hát", theo "cần xem"; sắp xếp theo thời gian.
   - Chọn tất cả / bỏ chọn tất cả / chọn tất cả cùng nhãn.
   - Đổi hành động cho từng đoạn hoặc nhóm: Tắt hẳn / Giảm âm lượng / Thay nhạc (F-055) / Tách nhạc (F-056) / Giữ người nói (F-061, khi có) / Bỏ qua.
   - Chạm một mục: playhead nhảy tới, phát từ 2,0 giây trước mép đầu; đoạn > 10 giây nghe như F-055 mục 7.
   - Desktop duyệt được bằng bàn phím.
6. **Duyệt — trên timeline**
   - Đoạn đề xuất hiển thị trên sóng âm (F-005), phân biệt theo nhãn và trạng thái (đã chọn / chưa chọn / đã áp dụng); đồng bộ hai chiều với danh sách.
   - Kéo mép đoạn trước khi áp dụng (độ phân giải ≤ 10 ms như F-051).
   - Có thể bật lớp hiển thị **mọi nhãn** (kể cả Chỉ nói, Im lặng, Khác) để người dùng nhìn tổng thể clip (Designer quyết).
7. **Áp dụng hàng loạt**
   - Given 12 đoạn được chọn (8 hành động Tắt hẳn, 4 hành động Tách nhạc), When áp dụng, Then tạo 8 vùng nhạc (F-055, nguồn tạo "F-057") và 4 vùng tách nhạc (F-056) đúng mép; toàn bộ là **1 bước undo**; các vùng F-056 vào hàng xử lý.
   - Hành động "Thay nhạc" cho nhiều đoạn: chọn **một** bài cho tất cả hoặc từng bài cho từng đoạn (Designer quyết luồng); mỗi đoạn một clip nhạc thay thế theo F-055 mục 5.
   - Đoạn bỏ chọn được lưu trạng thái "đã bỏ qua", lần quét sau không tự chọn lại.
   - Đoạn trùng vùng đã có: theo quy tắc gộp F-051/F-055/F-056; danh sách hiển thị "đã có vùng".
   - Không bao giờ áp dụng mà không qua bước duyệt.
8. **Lưu & dùng lại**: kết quả phân loại lưu cùng dự án, gắn vị trí nguồn, đi theo clip (như F-051 mục 7); quét lại phần chưa đổi chỉ cần ≤ 3 giây cho 10 phút âm thanh (không phân tích lại).
9. **Export**: chỉ vùng đã áp dụng có tác dụng; còn đoạn "đã chọn" chưa áp dụng thì nhắc khi export (bỏ qua được).
10. **Lưu ý bản quyền**: màn hình kết quả có dòng lưu ý cố định: *"Kết quả phát hiện có thể bỏ sót nhạc nhỏ hoặc ngắn. Hãy nghe lại trước khi đăng."* kèm lưu ý chung của F-055 mục 8.

## Quy tắc nghiệp vụ & giới hạn
- Phân tích trên âm thanh **gốc của từng clip** (trước xử lý F-051/F-055/F-056), không trộn các track.
- Tổng âm thanh mỗi lần quét: ≥ **90 phút**.
- Không cần mạng; không gửi âm thanh lên máy chủ (mọi AI chạy offline trên thiết bị — chủ dự án chốt 2026-12-04).
- Không nhận diện tên bài hát (ngoài phạm vi — Q-17).

## Trường hợp biên & lỗi
- Nhạc rất ngắn (< 1,0 giây: tiếng chuông donate, jingle): có thể không được đề xuất; người dùng dùng F-055 thủ công.
- Tiếng game có giai điệu (nhạc trong game): được tính là **nhạc** (vẫn có thể có bản quyền) — người dùng tự quyết khi duyệt.
- Người nói hát theo nhạc: không có hồ sơ giọng → thường được gắn "Nói + nhạc" + "có lời hát"; có hồ sơ → gắn "người nói đang hát" (xử lý ở F-061).
- Clip toàn nhạc: một đoạn đề xuất bao cả clip — hợp lệ.
- Không tìm thấy nhạc: báo "không phát hiện đoạn có nhạc", không lỗi.

## Phụ thuộc
- F-005, F-051, F-055 (áp dụng), F-056 (áp dụng), F-006, F-007, F-023, F-001.
- Tuỳ chọn: F-060 (hồ sơ giọng để tăng chính xác cờ "có lời hát"), F-061 (hành động "Giữ người nói").
- Dùng chung mô hình luồng duyệt với F-053.

## Câu hỏi mở
- Q-15c (chung, còn mở): có cần kéo F-057 lên MVP không (đề xuất: không)?
- Q-16 (chung): bộ dữ liệu mẫu có đánh dấu đoạn nhạc/hát.
