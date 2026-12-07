# F-060 Hồ sơ giọng người nói
Ưu tiên: Should | Giai đoạn: v2 | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ (được phép thiếu tính năng AI nặng). Chỉ tiêu ghi "đo trên Galaxy S20 FE" đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên iPhone 15 Pro Max (và desktop tham chiếu), **mục tiêu mềm** trên Galaxy S20 FE. Câu chữ gốc giữ nguyên để lưu lịch sử.

> Ghi chú: tính năng bổ sung theo yêu cầu chủ dự án (2026-12-04): *"Thay nhạc anh vẫn muốn lọc tiếng người đang nói, có thể nhận diện đâu là ca sĩ đâu là người đang nói không?"* Hồ sơ giọng là **đầu vào** cho F-061 (giữ giọng người nói, bỏ giọng ca sĩ) và giúp F-057 phân biệt nói/hát. Tách thành mã riêng vì có thể dùng lại về sau (ví dụ gắn tên người nói cho phụ đề/lower-third của talkshow — F-036, F-017) và vì là **dữ liệu sinh trắc học** cần quy tắc riêng.
> Mọi số liệu là **đề xuất của BA**.
>
> **Cập nhật 2026-12-04 (chủ dự án):**
> - Xử lý **offline trên thiết bị**; dữ liệu giọng không rời thiết bị (bỏ nhánh cloud).
> - **Tự học giọng người trong clip** (mục 5): app tự đề xuất tạo/cập nhật hồ sơ từ các đoạn chỉ có giọng nói trong clip, thay vì bắt buộc chọn mẫu tay; người dùng xác nhận và gán tên. Cách chọn mẫu tay (mục 1) vẫn giữ.
> - App dùng nội bộ: câu chữ đồng ý/giải thích do team soạn, **không cần pháp lý duyệt** (Q-17b). Ô xác nhận "đã được người có giọng đồng ý" vẫn giữ.

## Bối cảnh
- Editor làm cho một số creator cố định; giọng của creator xuất hiện trong mọi clip. Đăng ký giọng một lần bằng đoạn mẫu giúp app nhận ra "đây là người nói cần giữ" trong mọi dự án.
- Talkshow (P3) có 2–4 người nói → cần nhiều hồ sơ.
- Đặc trưng giọng nói dùng để nhận dạng một người là **dữ liệu sinh trắc học**: phải lưu cục bộ, xoá được, người dùng hiểu rõ mục đích.

## Thuật ngữ
- **Hồ sơ giọng:** tên + **đoạn mẫu** (chọn tay: 1..3; học tự động: thêm tới tổng 10 đoạn) + dữ liệu đặc trưng giọng do app tính từ đoạn mẫu.
- **Đoạn mẫu:** âm thanh **chỉ có giọng người đó nói** (không nhạc, không người khác), lấy từ timeline, từ file, hoặc do app tự tìm (mục 5).
- **Nhóm giọng đề xuất:** kết quả tự học — một tập các đoạn chỉ có giọng nói trong clip mà app cho là cùng một người, chưa được người dùng xác nhận.

## User stories
- Là editor highlight, tôi muốn đăng ký giọng của streamer tôi hay edit một lần và dùng cho mọi dự án.
- Là editor talkshow, tôi muốn đăng ký giọng của từng khách mời.
- Là editor, tôi muốn xoá hồ sơ giọng bất cứ lúc nào và chắc chắn dữ liệu bị xoá hẳn.
- Là editor, tôi muốn app tự nhận ra các giọng trong clip và đề xuất hồ sơ, tôi chỉ cần nghe thử, xác nhận và đặt tên, thay vì tự đi tìm đoạn mẫu sạch.

## Acceptance criteria (Given/When/Then)
1. **Tạo hồ sơ**
   - Given chọn "tạo hồ sơ giọng", Then lấy đoạn mẫu bằng: (a) chọn khoảng trên sóng âm một clip trong timeline, (b) chọn file âm thanh/video (F-002) rồi đặt in/out.
   - Đoạn mẫu: **10–30 giây** mỗi đoạn (đề xuất); hồ sơ có **1–3** đoạn mẫu, tổng ≤ **90 giây**.
   - **Kiểm tra chất lượng mẫu** trong ≤ **5 giây** (desktop — đo trên laptop i5-1135G7) / ≤ **10 giây** (mobile — đo trên Galaxy S20 FE) cho đoạn 30 giây (MacBook Pro M1, iPhone 15 Pro Max cũng phải đạt — PRD mục 6.1):
     - Giọng nói thực có < **8 giây** (sau khi bỏ khoảng lặng) → **từ chối**, báo "đoạn mẫu quá ít lời nói".
     - Phát hiện **nhạc** hoặc **nhiều hơn một người nói** chiếm > **20%** thời lượng → **cảnh báo** (cho phép lưu nhưng báo độ chính xác sẽ giảm) và gợi ý chọn đoạn khác.
     - Mức âm quá nhỏ (đỉnh < −30 dBFS) hoặc clipping nặng → cảnh báo.
   - Đặt tên hồ sơ (1–50 ký tự, không trùng); ghi chú tuỳ chọn.
   - **Đồng ý:** lần đầu tạo hồ sơ (kể cả qua tự học), hiển thị giải thích mục đích + nơi lưu + cách xoá, và xác nhận người dùng **đã được người có giọng đồng ý** (một ô xác nhận). Câu chữ do team soạn (không cần pháp lý duyệt — Q-17b).
2. **Quản lý hồ sơ** (mức ứng dụng)
   - Danh sách hồ sơ: tên, số đoạn mẫu, tổng thời lượng mẫu, ngày tạo, lần dùng gần nhất; nghe lại đoạn mẫu.
   - Thêm/xoá đoạn mẫu, đổi tên. Tối thiểu **50 hồ sơ**.
   - **Xoá hồ sơ:** hỏi xác nhận; sau khi xoá, **đoạn mẫu và dữ liệu đặc trưng bị xoá hẳn** khỏi thiết bị (không còn bản sao trong bộ nhớ đệm); dự án đã áp dụng F-061 với hồ sơ này giữ kết quả đã xử lý nhưng hiển thị "hồ sơ đã xoá", không xử lý lại được.
   - Có thao tác "xoá tất cả hồ sơ giọng".
3. **Kiểm tra nhận ra giọng**
   - Given hồ sơ và một clip, When chạy "thử nhận diện", Then đánh dấu trên timeline các đoạn mà giọng khớp hồ sơ (để người dùng kiểm tra trước khi dùng F-061).
   - **Độ chính xác (đề xuất, đo trên bộ mẫu Q-16):** với đoạn **chỉ có tiếng nói** dài ≥ **2 giây**, xác định đúng "khớp / không khớp hồ sơ" ≥ **95%** khi người khác có giọng khác giới tính, ≥ **85%** khi cùng giới tính/giọng gần.
4. **Riêng tư**
   - Hồ sơ giọng **chỉ lưu trên thiết bị**; **không gửi lên máy chủ**, không đưa vào file dự án (dự án chỉ tham chiếu theo mã hồ sơ), không xuất/nhập ở v2 (chuyển máy thì đăng ký lại).
   - Mọi xử lý (tạo hồ sơ, tự học, nhận diện, F-061) chạy trên thiết bị, hoạt động khi không có mạng.
   - Dữ liệu hồ sơ được bảo vệ bằng cơ chế lưu trữ an toàn của hệ điều hành nếu có (Dev quyết).
5. **Tự học giọng từ clip**
   - **Kích hoạt:** (a) lệnh "tìm giọng trong clip" trên một clip/toàn dự án; (b) tự động sau khi chạy nhận dạng giọng nói (F-036/F-053) nếu cài đặt "tự học giọng" **bật** (mặc định **bật**, tắt được ở mức ứng dụng). Chạy nền, không chặn thao tác.
   - **Tìm đoạn mẫu:** app chỉ lấy các đoạn **chỉ có giọng nói** (không nhạc, không chồng tiếng người khác), mỗi đoạn ≥ **2 giây**; gom các đoạn theo người nói thành **nhóm giọng đề xuất**. Một nhóm chỉ được đề xuất khi có tổng ≥ **8 giây** giọng nói thực (cùng ngưỡng kiểm tra chất lượng mục 1).
   - **Thời gian (đề xuất):** clip 10 phút phân tích xong ≤ **2 phút** desktop (đo trên i5-1135G7), ≤ **6 phút** mobile (đo trên S20 FE) (khi dùng lại kết quả nhận dạng có sẵn thì không tính thời gian nhận dạng).
   - **Đề xuất cho người dùng:** mỗi nhóm hiển thị tên tạm ("Giọng 1", "Giọng 2"…), tổng thời lượng mẫu, số đoạn, nghe thử từng đoạn, nhảy tới vị trí trên timeline. Given nhóm khớp một hồ sơ đã có (theo tiêu chí độ chính xác mục 3), Then đề xuất **"cập nhật hồ sơ X"** thay vì tạo mới.
   - **Hành động:** **Tạo hồ sơ mới** (bắt buộc nhập tên theo quy tắc mục 1) / **Thêm vào hồ sơ có sẵn** (chọn hồ sơ) / **Bỏ đoạn** (bỏ từng đoạn sai người trước khi xác nhận) / **Bỏ qua nhóm**. Không có hành động nào tự lưu hồ sơ khi người dùng chưa xác nhận.
   - **Cập nhật hồ sơ có sẵn:** app chọn các đoạn tốt nhất để hồ sơ có tối đa **10 đoạn mẫu**, tổng ≤ **5 phút**; đoạn chọn tay (mục 1) không bị thay thế tự động. Lịch sử: hiển thị đoạn nào do tự học thêm vào và ngày thêm; xoá từng đoạn được.
   - **Dữ liệu tạm:** nhóm giọng đề xuất chưa xác nhận chỉ giữ tối đa **7 ngày** hoặc tới khi người dùng bỏ qua/đóng dự án — Dev quyết mốc nào tới trước; bỏ qua thì dữ liệu tạm (đoạn âm, đặc trưng giọng) bị xoá hẳn. Given cài đặt "tự học giọng" tắt, Then không tạo nhóm đề xuất mới.
   - **Độ chính xác gom nhóm** (đề xuất, đo trên bộ talkshow 2–4 người và highlight 1 streamer + khách): ≥ **90%** thời lượng mẫu trong một nhóm thuộc đúng một người; không đề xuất nhóm nào chứa nhạc có lời chiếm > 10% thời lượng.

## Quy tắc nghiệp vụ & giới hạn
- Hồ sơ dùng chung mọi dự án; không gắn với một dự án.
- Một clip có thể dùng nhiều hồ sơ cùng lúc (talkshow); tối đa **4 hồ sơ** mỗi lần xử lý (đề xuất).
- Hồ sơ: tối đa 3 đoạn chọn tay + tổng tối đa 10 đoạn (gồm đoạn tự học), tổng ≤ 5 phút.

## Trường hợp biên & lỗi
- Giọng thay đổi nhiều (ốm, hét, giả giọng, qua bộ đổi giọng của streamer): nhận diện kém hơn; gợi ý thêm đoạn mẫu đa dạng.
- Hai hồ sơ có giọng rất giống nhau: khi tạo hồ sơ thứ hai, cảnh báo "giọng gần giống hồ sơ X".
- Đoạn mẫu lấy từ clip đã tách nhạc (F-056): cho phép; dùng âm **gốc** hay âm đã tách do Dev quyết theo chất lượng.

- Tự học trên clip có giọng streamer qua bộ đổi giọng: có thể tạo nhóm riêng cho giọng đã đổi; người dùng gộp vào hồ sơ bằng "thêm vào hồ sơ có sẵn".
- Clip chỉ có 1 người nói liên tục với nền game/nhạc dày (ít đoạn chỉ có giọng): có thể không đủ 8 giây → không đề xuất; báo "chưa đủ đoạn giọng sạch".

## Phụ thuộc
- F-002, F-005, F-007. Tự học dùng kết quả nhận dạng (F-036/F-053) và tách nguồn (F-056) nếu có. Được dùng bởi: F-061, F-057 (tuỳ chọn). Cơ hội dùng lại: F-036, F-017 (gắn tên người nói), F-063 (dựng talkshow tự động) — chưa phải yêu cầu.

## Câu hỏi mở
- *(Đã trả lời 2026-12-04)* Q-15 phần on-device/cloud: offline trên thiết bị. Q-17b: không cần pháp lý duyệt câu chữ.
- Q-22: F-060 (kể cả tự học) đang ở **v2** cùng F-061. Anh có muốn kéo F-060 lên sớm hơn (ví dụ để gắn tên người nói vào phụ đề talkshow) không? Đề xuất BA: giữ v2.
