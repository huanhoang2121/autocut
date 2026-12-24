# F-053 Tự động tắt tiếng từ cấm
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ — được phép **thiếu** tính năng AI nặng như tính năng này trên bản Android (khi thiếu phải báo rõ "chưa hỗ trợ trên Android"; tắt tay F-054 vẫn dùng được; danh sách tối thiểu của bản Android — Q-33). Chỉ tiêu ghi "đo trên Galaxy S20 FE"/"mobile tham chiếu" đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên iPhone 15 Pro Max (và desktop tham chiếu), **mục tiêu mềm** trên Galaxy S20 FE. Câu chữ gốc giữ nguyên để lưu lịch sử.

> Ghi chú: tính năng bổ sung theo yêu cầu chủ dự án (2026-12-04). Cần **nhận dạng giọng nói tiếng Việt có mốc thời gian theo từng từ** — dùng chung nền tảng với phụ đề tự động F-036. Vì vậy F-053 ở MVP kéo theo nền tảng nhận dạng vào MVP **dù Q-01 trả lời thế nào cho F-036** (xem Q-13). Mọi số liệu là **đề xuất của BA**, phải hiệu chỉnh khi có bộ dữ liệu mẫu (Q-14). Thiết bị tham chiếu: PRD mục 6.1.
>
> **Cập nhật 2026-12-04 (chủ dự án trả lời Q-01, Q-02, Q-13, Q-F053-1):**
> - Nhận dạng giọng nói chạy **offline trên thiết bị**; bỏ mọi nhánh cloud. F-036 cũng vào MVP (Must), dùng chung nền tảng.
> - Vùng tạo ra mặc định: kiểu **Âm thay thế "piu"**, **số tiếng = số âm tiết** của chỗ khớp, phạm vi **Chỉ giọng** (bỏ giọng, giữ nhạc/tiếng game) — chi tiết F-051 mục 4, 4a, 4b.
> - Phụ đề che từ tục bằng "piu" đồng bộ với vùng đã áp dụng — F-036 mục 7.
> - Quét dùng thêm **dữ liệu tự học** (từ học được và mẫu phát âm) từ F-065 — mục 11.
>
> **Cập nhật 2026-12-04 (lần 3 — từ skill tắt tiếng talkshow của chủ dự án):**
> - **Tắt sát âm tiết** (mục 7 viết lại): mỗi âm tiết tục 0,15–0,45 giây, đệm trước ~0,03 s, sau ~0,05 s; cụm nhiều từ ("mẹ mày") là **một khối liền**; mép bám **điểm trũng năng lượng giữa hai âm tiết**; từ bắt đầu bằng phụ âm "đ" được dịch ~0,1 s. Chủ dự án đã phải làm lại **mọi** vùng tắt rộng 0,5–1,5 giây vì ăn mất chữ bên cạnh.
> - **Số liệu thực tế** (lượt so sánh trong skill trên buổi live 11272026): bộ nhận dạng tham chiếu chỉ bắt được **35/64** từ chủ dự án tắt tay (29 từ bị nghe thành chữ thường "nếu/có/là/tôi/tháng…"), **7** chỗ thừa, mép lệch ~0,1 s so với tay. Buổi 11282026: chủ dự án giữ gần hết vùng tự động, xoá **4** chỗ sai, **thêm tay 18** chỗ bị sót. → Tắt tay (F-054) là **bắt buộc song song**, thêm **quét kỹ có gợi ý từ vựng** (mục 12) và đánh dấu **clip "đoạn chửi nhiều"** cần nghe lại (mục 13).
> - Kiểu xử lý mặc định vẫn là **"piu"** (quyết định đã chốt). Thói quen hiện tại trong skill là **tắt hẳn** (âm lượng 0) — người dùng chọn được ở mục 6; điểm khác biệt ghi tại open-questions (Q-27).
>
> **Cập nhật 2026-12-05 (chủ dự án chốt Q-27, Q-32):** kiểu xử lý của vùng tạo ra theo **preset từ tục của creator** gắn với dự án (F-051 mục 4c); không có preset thì theo mặc định chung "piu". "đái", "ỉa" giữ trong bộ mặc định với cờ "dễ bắt nhầm" → luôn "cần xem", không chọn sẵn (mục 4).

## Bối cảnh
P2 cắt nhiều clip highlight mỗi ngày từ livestream có nhiều từ tục. Nghe lại từng clip để tìm và tắt tay rất tốn thời gian. App cần: nghe hộ → tìm các từ trong danh sách từ cấm (F-052) → đề xuất → người dùng duyệt nhanh → áp dụng thành vùng tắt tiếng (F-051). Vì nhận dạng có thể sai và nhiều từ đa nghĩa, **bước duyệt là bắt buộc**, không tự áp dụng âm thầm.

## User stories
- Là editor highlight, tôi muốn bấm một lần để app tìm mọi từ tục trong clip và đề xuất chỗ cần tắt.
- Là editor highlight, tôi muốn xem danh sách các chỗ tìm được kèm ngữ cảnh, nghe thử từng chỗ và bỏ chọn chỗ bắt nhầm (ví dụ "má ơi" gọi mẹ), rồi áp dụng tất cả một lần.
- Là editor, tôi muốn thấy các chỗ đề xuất trên timeline để biết nằm ở đâu.
- Là editor talkshow, tôi muốn dùng lại kết quả nhận dạng của phụ đề tự động để không phải chờ nhận dạng lại.

## Luồng chính
1. Người dùng chọn phạm vi quét và bấm quét.
2. App nhận dạng giọng nói trong phạm vi (hoặc dùng lại kết quả nhận dạng có sẵn), so khớp với danh sách từ cấm (F-052).
3. App hiển thị **kết quả duyệt**: danh sách chỗ khớp + đánh dấu đề xuất trên timeline.
4. Người dùng nghe thử, chọn/bỏ chọn, chỉnh mép nếu cần.
5. Người dùng bấm áp dụng → các chỗ được chọn trở thành vùng tắt tiếng (F-051) với nguồn tạo "tự động".

## Acceptance criteria (Given/When/Then)
1. **Phạm vi quét**
   - Given dự án, When mở chức năng quét, Then chọn được phạm vi: **clip đang chọn** hoặc **toàn bộ dự án**; mặc định là clip đang chọn nếu có, ngược lại toàn bộ dự án.
   - Chỉ quét **phần đang dùng** (sau trim) của các clip có âm thanh trong phạm vi. Given clip dùng 60 giây từ nguồn 3 giờ, Then chỉ xử lý 60 giây đó (cộng tối đa 2 giây đệm mỗi bên để nhận dạng ổn định), không xử lý cả nguồn.
   - Mặc định **bỏ qua** clip nhạc nền (F-018) và clip có tắt tiếng cả clip (F-014); người dùng bỏ/thêm từng clip được trước khi quét.
   - Given danh sách từ cấm rỗng/tắt hết, Then không quét, báo và dẫn tới F-052.
2. **Nhận dạng & tiến độ**
   - Given bắt đầu quét, Then hiển thị tiến độ (%), thời gian ước tính còn lại, có nút huỷ; huỷ thì không tạo đề xuất nào và dự án không thay đổi.
   - **Thời gian xử lý (đề xuất, nhận dạng trên thiết bị):** âm thanh dài **10 phút** hoàn tất ≤ **3 phút** trên desktop tham chiếu (đo trên laptop i5-1135G7) và ≤ **6 phút** trên mobile tham chiếu (đo trên Galaxy S20 FE); clip highlight **90 giây** ≤ **20 giây** desktop (i5-1135G7), ≤ **45 giây** mobile (S20 FE). MacBook Pro M1 và iPhone 15 Pro Max cũng phải đạt các mức tương ứng.
   - Trong lúc quét, người dùng vẫn xem preview và thao tác timeline được (Should); nếu thay đổi clip đang quét (trim/xoá), kết quả của clip đó bị loại và báo cần quét lại.
   - Mobile: app chuyển sang nền thì quét được phép tạm dừng; quay lại tiếp tục hoặc báo cần chạy lại — không crash, không tạo kết quả sai lệch.
3. **Dùng lại kết quả nhận dạng**
   - Given đoạn âm thanh đã được nhận dạng trước đó (bởi F-053 hoặc F-036) và chưa thay đổi nguồn, When quét lại, Then **không nhận dạng lại**, chỉ so khớp lại; hoàn tất ≤ **3 giây** cho dự án có tổng 10 phút âm thanh.
   - Given người dùng sửa danh sách từ cấm, When bấm "so khớp lại", Then kết quả cập nhật theo danh sách mới trong ≤ 3 giây (cùng điều kiện trên).
   - Kết quả nhận dạng được lưu cùng dự án, gắn với vị trí trong nguồn (đi theo clip khi split/trim/di chuyển/đổi tốc độ như F-051).
4. **Kết quả duyệt — danh sách**
   - Mỗi chỗ khớp hiển thị: thời điểm trên timeline (`mm:ss:ff` hoặc `h:mm:ss:ff`), nội dung nghe được (văn bản nhận dạng), mục từ cấm tương ứng (gồm biến thể nếu khớp qua biến thể), ngữ cảnh khoảng **3 từ trước và 3 từ sau**, clip/track chứa nó, trạng thái chọn.
   - **Trạng thái chọn mặc định:** chọn sẵn nếu mục **không** có cờ "dễ bắt nhầm" **và** độ tin cậy nhận dạng ≥ ngưỡng; ngược lại **không chọn sẵn** và được đánh dấu "cần xem". Ngưỡng tin cậy do Dev đề xuất sau khi đo trên bộ mẫu; người dùng không cần hiểu con số.
   - Lọc được theo: tất cả / đã chọn / cần xem; sắp xếp theo thời gian (mặc định).
   - Có thao tác chọn tất cả / bỏ chọn tất cả / chọn tất cả chỗ khớp cùng một mục.
   - Given chạm một mục, Then playhead nhảy tới, timeline cuộn tới chỗ đó và phát nghe thử từ 1,0 giây trước tới 1,0 giây sau (bản gốc, chưa xử lý), cho phép nghe lại dạng đã xử lý (theo kiểu xử lý mặc định).
   - Desktop: duyệt được hoàn toàn bằng bàn phím (lên/xuống, chọn/bỏ, nghe) — Designer quyết phím.
5. **Kết quả duyệt — trên timeline**
   - Given có kết quả, Then mọi chỗ khớp được đánh dấu trên sóng âm clip, phân biệt rõ: **đề xuất đã chọn**, **đề xuất chưa chọn/cần xem**, và **vùng đã áp dụng** (F-051).
   - Given chạm vào đánh dấu đề xuất trên timeline, Then mục tương ứng trong danh sách được chọn/hiện ra (đồng bộ hai chiều).
   - Mép đề xuất chỉnh được (kéo) trước khi áp dụng, cùng độ phân giải như F-051 (≤ 10 ms).
6. **Áp dụng**
   - Given 25 chỗ đang được chọn, When bấm áp dụng, Then tạo 25 vùng tắt tiếng (F-051) với nguồn tạo "tự động", nhãn là mục từ cấm, kiểu xử lý mặc định, phạm vi tắt mặc định (Chỉ giọng), âm thay thế mặc định; toàn bộ là **1 bước undo**. "Kiểu xử lý mặc định" và "âm thay thế mặc định" ở đây được xác định theo thứ tự ưu tiên của F-051 mục 4c: lựa chọn riêng của đợt áp dụng → **preset của creator gắn với dự án** → mặc định chung ("piu").
   - Given dự án gắn creator có preset **Tắt hẳn**, When áp dụng mà không chọn kiểu riêng, Then mọi vùng tạo ra có kiểu Tắt hẳn; bước duyệt hiển thị rõ kiểu sẽ áp dụng và nguồn của nó (ví dụ "Tắt hẳn — theo creator A") trước khi bấm áp dụng. Nghe thử dạng đã xử lý (mục 4) cũng theo kiểu này.
   - Mỗi vùng mang **số âm tiết N** = số âm tiết của văn bản khớp và mốc thời gian từng âm tiết (nếu bộ nhận dạng cung cấp) để đặt các tiếng "piu" (F-051 mục 4a). Ví dụ chỗ khớp "địt mẹ mày" → 1 vùng, N = 3, nghe "piu piu piu".
   - Vùng phạm vi Chỉ giọng tự chạy tách giọng nền theo F-051 mục 4b; việc áp dụng không phải chờ tách xong.
   - Chỗ không được chọn không tạo vùng; vẫn lưu trạng thái "đã bỏ qua" để lần quét sau **không** tự chọn lại.
   - Given chỗ khớp trùng/chồng với vùng tắt tiếng đã có, Then không tạo vùng trùng: gộp theo quy tắc F-051; danh sách hiển thị chỗ đó là "đã có vùng".
   - Có lựa chọn áp dụng kiểu xử lý (tắt hẳn / âm thay thế / giảm), âm thay thế và phạm vi tắt khác mặc định cho đợt áp dụng này.
   - Sau khi áp dụng, kết quả duyệt vẫn mở lại được (đánh dấu chỗ nào đã áp dụng/bỏ qua) cho tới khi người dùng xoá kết quả hoặc quét lại.
7. **Biên vùng: tắt sát âm tiết** (quy tắc lấy từ cách chủ dự án tắt tay — "mỗi âm tiết là một 'bướu' trên sóng âm; tắt đúng bướu của từ tục, từ điểm trũng trước tới điểm trũng sau")
   - **Đơn vị:** một âm tiết tiếng Việt = một "bướu" năng lượng. Vùng cho 1 âm tiết dài **0,15–0,45 giây** (đề xuất từ skill); vùng cho cụm n âm tiết là **một khối liền** từ đầu bướu đầu tới cuối bướu cuối (ví dụ "mẹ mày", "địt mẹ mày" — 1 vùng, không phải 2–3 vùng rời).
   - **Bám điểm trũng:** mép vùng được đặt tại **điểm trũng năng lượng** giữa âm tiết tục và âm tiết liền kề. Định nghĩa để Tester đo: đường năng lượng = RMS theo khung **10 ms**, làm mượt trung bình 3 khung, tính bằng dB; hai bướu được coi là hai âm tiết khi điểm trũng giữa chúng thấp hơn đỉnh nhỏ hơn của hai bướu ít nhất **3 dB**; bỏ qua bướu ngắn hơn **60 ms** hoặc thấp hơn bướu to nhất trong cửa sổ ±0,7 s quá **20 dB** (tiếng nền). Ngưỡng là điểm khởi đầu, Dev được hiệu chỉnh và ghi giá trị cuối.
   - **Đệm:** sau khi bám bướu, đệm **trước ~30 ms**, **sau ~50 ms** (mặc định; chỉnh được 0–200 ms mỗi bên, bước 10 ms, mức ứng dụng). Khi không xác định được bướu (không có điểm trũng ≥ 3 dB), dùng mốc từ của bộ nhận dạng + đệm, độ dài mỗi âm tiết bị chặn tối đa **0,35 giây** trước khi đệm.
   - **Phụ âm đầu "đ":** mốc đầu từ do bộ nhận dạng trả về cho từ bắt đầu bằng "đ" (đéo, địt, đụ…) thường rơi vào đoạn đóng hơi im lặng, bướu nguyên âm đến muộn ~**0,1 giây** → khi tìm bướu cho từ bắt đầu bằng "đ"/"d", cửa sổ tìm được dịch muộn **0,1 giây** (cấu hình được 0–0,3 s). Từ bắt đầu bằng phụ âm khác ("mẹ", "má", "fuck") không dịch.
   - **Chỉ tiêu** (đo trên bộ mẫu Q-14 có vùng tắt tay của chủ dự án làm chuẩn):
     - Vùng **bao trọn** âm tiết tục (không lọt phần nghe được của từ): kiểm bằng tai trên toàn bộ chỗ khớp đúng — ≥ **95%** không còn nghe thấy từ tục.
     - Mỗi mép lệch ≤ **±100 ms** so với mép tay của chủ dự án trong ≥ **90%** trường hợp (skill hiện đạt ~0,1 s).
     - Vùng **không ăn sang âm tiết liền kề**: phần vùng chồng lên bướu của âm tiết không tục bên cạnh ≤ **50 ms** trong ≥ **90%** trường hợp.
     - Không vùng 1 âm tiết nào dài quá **0,5 giây** trừ khi từ thực sự bị kéo dài (hét) — khi đó vùng bao trọn bướu kéo dài.
   - Lặp do bộ nhận dạng ("mẹ mẹ mẹ…" nhiều lần tại cùng mốc) → gộp thành một vùng, không lỗi.
8. **Độ chính xác phát hiện** (đề xuất, đo trên bộ mẫu Q-14: giọng streamer, có nền game/nhạc vừa phải, nhiều giọng vùng miền)
   - **Tỉ lệ phát hiện** (recall) ≥ **85%** số lần từ cấm thực sự xuất hiện (tính theo mục có trong danh sách).
   - **Tỉ lệ đúng trong số được chọn sẵn** (precision của chỗ chọn sẵn) ≥ **90%** — tức chỗ người dùng phải bỏ chọn thủ công ≤ 10%.
   - Các ngưỡng trên được rà soát lại sau khi có dữ liệu mẫu; nếu không đạt, ưu tiên giữ precision của chỗ chọn sẵn và chuyển phần còn lại sang "cần xem".
   - **Mốc thực tế để so sánh:** quy trình hiện tại của chủ dự án (quét thường + quét kỹ có gợi ý) đạt **35/64 ≈ 55%** trên clip đoạn chửi của buổi 11272026. Chỉ tiêu tối thiểu không thương lượng: kết quả **quét thường + quét kỹ** của app trên cùng loại dữ liệu **không thấp hơn 55%** recall và **không quá 7 chỗ thừa trên 64 từ**. Chỉ tiêu 85% áp cho clip **không** thuộc "đoạn chửi nhiều" (mục 13); clip đoạn chửi nhiều được đánh dấu để nghe lại thay vì đặt chỉ tiêu 85%.
9. **Quyền riêng tư & mạng** (NFR-05, NFR-06)
   - Nhận dạng chạy **trên thiết bị**: quét hoạt động khi không có mạng (tắt mạng hoàn toàn vẫn quét được, kết quả như khi có mạng); không gửi âm thanh hay văn bản nhận dạng lên máy chủ.
   - Mô hình nhận dạng **đóng gói sẵn trong app** (chủ dự án chốt 2026-12-04 — PRD NFR-05, NFR-10): Given app vừa cài xong và thiết bị chưa từng có mạng, When quét, Then quét chạy bình thường; không có bước tải mô hình.
10. **Export**: chỉ vùng đã áp dụng có tác dụng khi export; đề xuất chưa áp dụng không ảnh hưởng file xuất. Given còn đề xuất "đã chọn" mà chưa bấm áp dụng, When export, Then nhắc người dùng (có thể bỏ qua nhắc).
11. **Dùng dữ liệu tự học (F-065)**
   - Mục từ cấm có nguồn "học được" (đã được người dùng duyệt thêm vào F-052) được so khớp văn bản như mục thường.
   - Given mục có **mẫu phát âm** đã học (F-065), When quét, Then app tìm thêm các đoạn âm có cách phát âm giống mẫu kể cả khi văn bản nhận dạng khác; chỗ khớp loại này hiển thị nhãn "khớp theo phát âm (học được)" và mặc định ở trạng thái **cần xem** (không chọn sẵn) cho tới khi tiêu chí chính xác của F-065 mục 5 được xác nhận trên dữ liệu mẫu.
   - Chỗ khớp theo văn bản và theo phát âm trùng vị trí được gộp thành 1 chỗ khớp (ưu tiên hiển thị theo văn bản).
   - Lọc kết quả duyệt thêm được theo: khớp văn bản / khớp theo phát âm.
12. **Quét kỹ (nhận dạng lại có gợi ý từ vựng)**
   - Có thao tác **"quét kỹ"** cho phạm vi đã chọn (clip / toàn dự án / mặc định các clip "đoạn chửi nhiều"): app nhận dạng lại âm thanh với **cụm gợi ý nhận dạng** của F-052 mục 9 để bộ nhận dạng viết đúng từ tục thay vì chữ "sạch" ("đéo" → "liên/có/đeo", "mẹ mày" → "mẹ mình", bỏ "fuck").
   - Kết quả quét kỹ được **hợp nhất** với kết quả quét thường: chỗ khớp ở cả hai lượt (cách nhau < 1,0 giây hoặc chồng nhau) gộp làm một; chỗ chỉ có ở lượt quét thường vẫn giữ, nhãn "chỉ lượt thường — kiểm tra"; chỗ chỉ có ở quét kỹ nhãn "quét kỹ".
   - Kết quả quét kỹ được lưu riêng (không ghi đè kết quả nhận dạng dùng cho phụ đề F-036 — văn bản do gợi ý có thể thiên về từ tục).
   - Thời gian: quét kỹ một clip 90 giây ≤ **30 giây** desktop tham chiếu (i5-1135G7), ≤ **60 giây** mobile tham chiếu (S20 FE) — đề xuất.
   - Đo hiệu quả (Tester): trên bộ mẫu Q-14, recall của quét thường + quét kỹ phải **cao hơn** quét thường một mình.
13. **Clip "đoạn chửi nhiều" — cần nghe lại**
   - Given một clip (hoặc một khoảng 60 giây liên tục trên clip dài) có **≥ 5 chỗ khớp** (đề xuất BA; cấu hình được 2–20) hoặc mật độ ≥ **3 chỗ khớp/30 giây**, Then clip được đánh dấu **"đoạn chửi nhiều — cần nghe lại"** trên timeline và trong kết quả duyệt.
   - Kết quả duyệt có bộ lọc "đoạn chửi nhiều" và hiển thị nhắc: *"Đoạn chửi nhiều: nhận dạng thường bỏ sót khoảng 1/3–1/2 số từ tục. Hãy nghe lại và tắt tay (F-054)."*
   - Trong clip đoạn chửi nhiều: biến thể "mẹ mình" được chọn sẵn (F-052 mục 8); quét kỹ được đề xuất chạy (một thao tác).
   - App liệt kê thêm **mọi** chữ "mẹ"/"má" trong clip đoạn chửi nhiều (kể cả chỗ bị coi là nghĩa đen) với ngữ cảnh để người dùng quyết từng chỗ (skill: "liệt kê mọi chữ mẹ/má kèm ngữ cảnh rồi quyết").
   - Sau khi áp dụng, app hiển thị tổng kết: số vùng đã tạo, danh sách clip đoạn chửi nhiều, số chỗ "cần xem" chưa xử lý.
14. **Kiểm tra sau áp dụng**
   - Should: thao tác "kiểm tra vùng" nhận dạng lại phần âm **đã xử lý** của mỗi vùng; Given vẫn còn nhận ra từ tục trong vùng, Then vùng được đánh dấu "có thể còn nghe thấy" để người dùng nới mép. Câu ảo giác của bộ nhận dạng trên đoạn im lặng (F-036 mục 13) không tính là "còn nghe thấy".

**Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
- **m4 — ngưỡng tin cậy chọn sẵn:** Dev BE công bố giá trị ngưỡng (và cách tính) trong ADR **trước nghiệm thu M3**; Tester dùng đúng giá trị đó cho TC-F-053-12. Giá trị thay đổi sau đó phải cập nhật ADR.
- **m7/m8 — "kiểm bằng tai ≥ 95% không còn nghe thấy":** 2 người nghe độc lập, **tai nghe**, nghe **mù** (không biết vùng nào do app tạo/đã sửa tay), mỗi vùng nghe tối đa 2 lần ở tốc độ thường; bất đồng → người thứ 3 quyết (PRD mục 6.3, test-plan 8.4).
- **m8 — tập đo recall 85% và mốc 55%:** chia theo **ground truth**, không theo nhãn app: đoạn "chửi nhiều" = cửa sổ 30 giây có ≥ 3 chỗ từ cấm đã chú thích (PRD mục 6.3); recall ≥ 85% áp cho phần còn lại, mốc tối thiểu 55% áp cho đoạn chửi nhiều. Đếm chỗ từ cấm **theo mục** (cụm nhiều âm tiết = 1 chỗ). Riêng tiêu chí gán nhãn "đoạn chửi nhiều" của app (mục 13) được kiểm tách riêng.

## Quy tắc nghiệp vụ & giới hạn
- Ngôn ngữ nhận dạng: tiếng Việt (MVP). Hỗ trợ đúng dấu, giọng Bắc/Trung/Nam.
- Không bao giờ tự áp dụng mà không qua bước duyệt (kể cả khi tất cả chỗ đều chọn sẵn), trừ khi về sau có tuỳ chọn "áp dụng ngay chỗ chọn sẵn" (Could, v2).
- Âm thanh dài tối đa cho một lần quét: tối thiểu hỗ trợ **90 phút** tổng âm thanh (P3 talkshow).
- Kết quả nhận dạng chỉ dùng trong app, **không rời khỏi thiết bị**; được lưu trong dự án và trong **bộ đệm nhận dạng cục bộ mức ứng dụng** dùng chung giữa các dự án (F-036 mục 12); chỉ ra ngoài app khi người dùng xuất phụ đề (F-036).
- Từ cấm không xuất hiện trong danh sách thì không được đề xuất; từ nhận dạng sai/không nhận dạng được → người dùng dùng F-054.

## Trường hợp biên & lỗi
- Clip không có giọng nói (chỉ nhạc/tiếng game): quét xong báo "không tìm thấy", không lỗi.
- Nhiều người nói chồng lên nhau: chấp nhận phát hiện kém hơn; không yêu cầu tách người nói ở MVP.
- Nhạc nền có lời chứa từ cấm nằm trong cùng clip với giọng nói: có thể bị phát hiện; người dùng duyệt bỏ.
- Từ cấm bị nói kéo dài/hét: vùng phải bao trọn toàn bộ âm kéo dài (theo tiêu chí mục 7).
- Clip tốc độ khác 1x: nhận dạng trên âm nguồn, vị trí quy đổi theo tốc độ (F-051 mục 7).
- Thiết bị không đủ bộ nhớ/tài nguyên cho mô hình nhận dạng: báo rõ, không crash; gợi ý quét phạm vi nhỏ hơn.
- Tệp mô hình trong app bị thiếu/hỏng (cài đặt lỗi): báo rõ "cần cài lại/cập nhật app", không crash; các tính năng không dùng AI vẫn hoạt động.
- Nhận dạng trên giọng đã tách (F-056) có thể giúp khi nền game/nhạc mạnh — Dev quyết có dùng hay không; không bắt buộc ở MVP.

## Phụ thuộc
- F-051 (vùng tắt tiếng, âm thay thế, phạm vi Chỉ giọng), F-052 (danh sách từ cấm), F-005 (đánh dấu trên sóng âm), F-006 (undo), F-007 (nghe thử), F-036 (dùng chung nền tảng nhận dạng có mốc thời gian từng từ; che chữ phụ đề), F-054 (bổ sung cho từ không nhận dạng được), F-065 (dữ liệu tự học), F-056 (tách giọng cho phạm vi Chỉ giọng).
- Quyết định kiến trúc: mô hình nhận dạng trên thiết bị, cấu hình tối thiểu — ADR của Dev BE.

## Câu hỏi mở
- *(Đã trả lời 2026-12-04)* Q-13: nền tảng nhận dạng vào MVP, chạy offline trên thiết bị. Q-F053-1: phụ đề che từ tục bằng "piu" (F-036 mục 7).
- Q-14 (chung): Anh cung cấp **bộ dữ liệu mẫu** (đề xuất ≥ 20 clip highlight thật, tổng ≥ 30 phút, có từ tục, nền game/nhạc, nhiều giọng vùng miền) để đo ngưỡng và làm test?
- Q-F053-2: Có cần tuỳ chọn "áp dụng ngay không cần duyệt" cho người dùng tin tưởng danh sách của mình không? Đề xuất: Could v2.
- *(Đã chốt 2026-12-05)* Q-27: kiểu xử lý (piu / tắt hẳn / giảm) đặt được riêng cho từng creator; mặc định chung vẫn "piu" — F-051 mục 4c, mục 6 ở trên.
- *(Đã chốt 2026-12-05)* Q-32: "đái", "ỉa" giữ trong bộ mặc định với cờ "dễ bắt nhầm" (luôn "cần xem").

## Tình trạng cài đặt (2026-12-24, Windows)
**Đã có:** quét clip đang chọn, đoạn đánh dấu hoặc toàn dự án (Ctrl/⌘+Shift+B), chạy nền, dùng lại kết quả nhận dạng đã lưu; mép vùng bám âm tiết; danh sách duyệt có ngữ cảnh, lý do "cần xem", nghe thử; che nhiều chỗ trong một bước hoàn tác; nhắc đoạn chửi nhiều; chỗ đã che không hiện lại khi quét lần nữa; lệnh cho trợ lý AI và CLI.

**Quét kỹ** (mục 12) chạy luôn trong mỗi lần quét, không phải bấm riêng; chỗ chỉ lượt này nghe thấy có ghi chú. Chưa làm nhãn "chỉ lượt thường" và chưa cho sửa cụm gợi ý (cụm lấy từ danh sách từ cấm).

**Đo sơ bộ** trên một clip trò chuyện 2 phút 22 giây, mạng lag, 2026-12-24. Đối chiếu với bản nhận dạng của một mô hình khác, **chưa có người nghe xác nhận**, nên số chỉ để tham khảo:

| | Tự chọn đúng | Cần xem | Sót | Có thể nhầm |
|---|---|---|---|---|
| Chỉ lượt thường | 3/11 | 1 | 7 | 0 |
| Cả hai lượt | 6/11 | 2 | 3 | 1 |

Quét cả hai lượt mất 28 giây trên máy phát triển.

**Nhớ chỗ đã bỏ qua:** chỗ app tự chọn mà người dùng bỏ chọn rồi áp dụng, hoặc xoá vùng do quét tạo ra, thì lần quét sau hiện lại nhưng không tự chọn, ghi "lần trước đã bỏ qua". Nhớ theo file media, trên máy này; che lại chỗ đó thì hết nhớ.

**Chưa có:** ngưỡng độ tin cậy, số đo chính thức trên bộ clip có người đánh dấu (Q-14).
