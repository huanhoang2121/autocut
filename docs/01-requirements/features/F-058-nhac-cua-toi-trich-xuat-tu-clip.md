# F-058 Nhạc của tôi & trích xuất nhạc từ clip
Ưu tiên: Should | Giai đoạn: MVP (mốc M2) | Trạng thái: Ready

> Ghi chú: tính năng bổ sung theo yêu cầu chủ dự án (2026-12-04): *"Phần nhạc thì có thể trích xuất từ 1 clip, có thể tải online nhạc free không bản quyền trên các nền tảng, nếu được có thể list sẵn ra khi có mạng."* Phần **không cần mạng** (thư viện cục bộ + trích từ clip) là tài liệu này, làm sớm cùng F-055. Phần **online** là F-059 (v2).
> Xếp **Should** vì F-055 vẫn thay nhạc được bằng import file trực tiếp; F-058 giúp dùng lại nhanh và lấy nhạc từ video sẵn có. Mọi số liệu là **đề xuất của BA**.
>
> **Cập nhật 2026-12-05 (chủ dự án chốt Q-31):** danh sách nhạc bị cấm và nhật ký nguồn nhạc **dùng chung cho cả team** (đồng bộ giữa các máy). Cơ chế đồng bộ phụ thuộc dịch vụ nội bộ giai đoạn sau; trước đó chia sẻ bằng **xuất/nhập file**. Mục 7 mới.
>
> **Cập nhật 2026-12-05 (lần 2 — Đã chốt 2026-12-05, Q-F058-1):** **người dùng nào cũng gỡ được** một bài khỏi danh sách nhạc cấm dùng chung, thao tác ngay trong app (vị trí do Designer quyết). Quy tắc hợp nhất cũ "cấm luôn thắng" được **thay** bằng: mỗi bản ghi có **trạng thái (cấm / đã gỡ cấm), thời điểm thay đổi, người thay đổi**; khi hợp nhất, **bản ghi có thời điểm thay đổi mới nhất thắng** (để việc gỡ cấm lan được sang máy khác), **giữ lịch sử thay đổi**. Xem mục 7a (mới), 7b, 7c; quy tắc cũ giữ dạng gạch ngang để lưu lịch sử.
>
> **Cập nhật 2026-12-05 (lần 3 — Đã chốt 2026-12-05):** (1) DQ-24: tên người dùng ở mục 7a **điền sẵn tên tài khoản hệ điều hành**, người dùng sửa được. (2) Nền tảng: iOS, macOS, Windows là chính, Android là phụ — chỉ tiêu "đo trên Galaxy S20 FE" ở mục 1 là **mục tiêu mềm**, bắt buộc trên iPhone 15 Pro Max và desktop tham chiếu (PRD mục 6.1 bản 0.13).

## Bối cảnh
- Editor thường có sẵn nhạc ở dạng **video** (video nhạc đã mua/được cấp phép, clip của creator có nhạc nền riêng, video nhạc tự làm) và muốn lấy phần âm thanh làm nhạc nền/nhạc thay thế.
- Editor làm cho nhiều creator, dùng lại cùng vài bài nhạc nền → cần thư viện cục bộ dùng chung mọi dự án.
- Thư viện này là một nguồn trong **bộ chọn nhạc thay thế** (F-055 mục 5) và cũng dùng khi thêm nhạc nền (F-018).

## Thuật ngữ
- **Nhạc của tôi:** thư viện nhạc ở **mức ứng dụng** (dùng chung mọi dự án), chỉ lưu trên thiết bị.
- **Mục nhạc:** một bài trong thư viện: tên, thời lượng, nguồn (import file / trích từ clip / tải từ thư viện online F-059), ngày thêm, yêu thích, ghi chú giấy phép (người dùng tự nhập; với bài từ F-059 là thông tin giấy phép đầy đủ).
- **Trích xuất nhạc từ clip:** lấy phần âm thanh của một video (hoặc một đoạn in/out của nó) thành một mục nhạc.

## User stories
- Là editor, tôi muốn lấy phần âm thanh của một video làm nhạc nền và lưu lại để dùng cho dự án khác.
- Là editor, tôi muốn chỉ lấy một đoạn (ví dụ từ 0:15 đến 1:05) của video làm nhạc.
- Là editor, tôi muốn có thư viện nhạc của riêng tôi, đánh dấu yêu thích, tìm theo tên, nghe thử, dùng lại nhanh.
- Là editor, tôi muốn ghi chú giấy phép cho bài nhạc tôi tự thêm để nhớ bài nào được phép dùng kiếm tiền.

## Acceptance criteria (Given/When/Then)
1. **Trích xuất từ clip**
   - Nguồn chọn được: (a) một clip/media **trong dự án**, (b) một file video **import mới** (định dạng theo F-002, kể cả nguồn dài 4 giờ).
   - Given chọn nguồn, Then mở màn hình trích xuất có sóng âm, nghe thử, đặt **điểm vào/ra** (in/out) với độ chính xác **≤ 10 ms**; mặc định lấy **toàn bộ** âm thanh của nguồn (với clip trong dự án: mặc định là **phần đang dùng** sau trim).
   - Thời lượng đoạn trích: tối thiểu **1,0 giây**, tối đa **60 phút**.
   - Tuỳ chọn **fade vào/ra** cho đoạn trích, mặc định 0 ms, chỉnh 0–5000 ms, bước 100 ms.
   - Given bấm lưu, Then tạo mục nhạc trong Nhạc của tôi với tên mặc định = tên nguồn + khoảng thời gian (ví dụ "concert.mp4 00:15–01:05"), đổi tên được; có lựa chọn **thêm ngay vào dự án** (track audio tại playhead) hoặc **dùng làm nhạc thay thế** khi được mở từ F-055.
   - **Thời gian:** trích 5 phút âm thanh hoàn tất ≤ **10 giây** desktop (đo trên laptop i5-1135G7), ≤ **30 giây** mobile (đo trên Galaxy S20 FE); MacBook Pro M1 và iPhone 15 Pro Max cũng phải đạt (PRD mục 6.1); có tiến độ và huỷ được.
   - Âm thanh trích giữ chất lượng nguồn (không giảm sample rate/kênh; không nén lại thêm có mất mát nếu Dev có thể tránh — Dev quyết định dạng lưu).
   - Mục nhạc trích xuất là **bản lưu độc lập** trong dữ liệu app: xoá/di chuyển file video gốc sau đó **không** làm mất mục nhạc.
   - Given nguồn không có âm thanh, Then thông báo và không trích.
   - Given nguồn có nhiều track âm thanh, Then dùng track mặc định (theo Q-F002-3).
   - (Tuỳ chọn khi có F-056) Given F-056 khả dụng, Then màn hình trích xuất có lựa chọn **chỉ lấy phần nhạc** (bỏ giọng nói) — Could, không bắt buộc ở MVP.
2. **Thêm từ file âm thanh**: import file âm thanh (F-002) vào Nhạc của tôi; file được **sao chép** vào dữ liệu app (để không phụ thuộc vị trí file gốc) — hiển thị dung lượng chiếm dụng.
3. **Thư viện Nhạc của tôi**
   - Hiển thị danh sách: tên, thời lượng, nguồn, yêu thích, có ghi chú giấy phép hay không; sắp xếp theo ngày thêm (mặc định), tên, thời lượng; tìm theo tên (không dấu cũng tìm được có dấu).
   - Lọc: tất cả / yêu thích / nguồn (import, trích từ clip, tải online F-059).
   - Nghe thử bắt đầu ≤ **500 ms**; tua trong khi nghe thử.
   - Đổi tên, đánh dấu yêu thích, nhập **ghi chú giấy phép** tự do (≤ 500 ký tự), xoá (hỏi xác nhận; mục đang dùng trong dự án vẫn phát được trong dự án đó — Dev quyết cách giữ dữ liệu), xem tổng dung lượng.
   - Hỗ trợ tối thiểu **500 mục**; danh sách mở trong ≤ 1 giây.
   - Lưu ở mức ứng dụng, không mất khi cập nhật app; không gửi lên máy chủ (NFR-06).
4. **Dùng mục nhạc**
   - Từ thư viện: thêm vào dự án làm nhạc nền (F-018) tại playhead, hoặc chọn trong bộ chọn nhạc thay thế (F-055 mục 5): nhạc tự khớp độ dài vùng, có fade theo vùng.
   - Bài dùng gần đây (tối đa 20) hiển thị đầu bộ chọn.
5. **Lưu ý bản quyền**: khi trích xuất hoặc thêm file lần đầu, hiển thị lưu ý: *"Trích xuất nhạc từ video không làm bạn có quyền sử dụng bản nhạc đó. Chỉ dùng nhạc bạn có quyền sử dụng."* (câu chữ do team duyệt, không cần pháp lý — Q-17b đã trả lời 2026-12-04, app dùng nội bộ).

6. **Nguồn nhạc, nhạc an toàn bản quyền và danh sách nhạc bị cấm** (bổ sung 2026-12-04 từ skill vlog của chủ dự án)
   - Quy tắc của chủ dự án: nhạc nền phải **an toàn bản quyền trên YouTube, TikTok và Facebook**; chỉ dùng bài từ nguồn nhạc miễn phí **không đăng ký hệ thống nhận diện nội dung**; **không** lấy âm thanh từ YouTube/TikTok/Facebook làm nhạc nền; mọi nguồn được ghi vào **nhật ký nguồn nhạc**. "Không đăng ký nhận diện nội dung" **không** phải bảo đảm (nhiều bài do AI tạo bị khiếu nại sau đó).
   - **Nhật ký nguồn:** mỗi mục nhạc có thêm trường **nguồn** (tên nguồn + đường dẫn trang bài, 0–500 ký tự) và **ngày tải**; xuất được toàn bộ nhật ký thành file văn bản UTF-8 (tên bài, nguồn, đường dẫn, ngày, trạng thái). Bài tải từ F-059 tự điền.
   - **Đánh dấu "bị khiếu nại / cấm dùng":** Given người dùng đánh dấu một bài là bị khiếu nại (kèm nền tảng, ngày, ghi chú), Then bài chuyển trạng thái **cấm**: ẩn khỏi bộ chọn nhạc (F-018, F-055, F-070), không thêm được vào dự án mới; dự án đang dùng bài đó hiển thị cảnh báo khi mở và khi export (*"Dự án dùng nhạc đã bị khiếu nại: <tên bài>"*), có thao tác thay nhạc; file nhạc được xoá khỏi thư viện (giữ bản ghi trong nhật ký với trạng thái cấm).
   - **Chặn nhập lại:** Given thêm/tải một bài trùng tên + nghệ sĩ (hoặc trùng nội dung âm thanh) với bài trong danh sách cấm, Then cảnh báo và mặc định không thêm.
   - **Danh sách cấm mặc định** (từ skill, khiếu nại trên Facebook ngày 03/12/2026): "Upbeat Music" – The_Mountain; "Vlog Sunny Travel Diary" – alex-morgan.
   - Danh sách cấm lưu mức ứng dụng, xuất/nhập được để chia sẻ trong team (Q-31 hỏi có cần dùng chung qua kho nội bộ F-059). *(Q-31 đã chốt 2026-12-05 — xem mục 7.)*

7. **Dùng chung toàn team: danh sách nhạc bị cấm + nhật ký nguồn nhạc** (chủ dự án chốt 2026-12-05 — Q-31)
   - **Nguyên tắc:** danh sách nhạc bị cấm và nhật ký nguồn nhạc là dữ liệu **dùng chung cho cả team**, đồng bộ giữa các máy (mọi thành viên, mọi thiết bị thấy cùng một danh sách). **File nhạc** trong Nhạc của tôi **không** thuộc phạm vi dùng chung này (vẫn lưu từng máy — đồng bộ thư viện file vẫn ngoài phạm vi, xem Quy tắc nghiệp vụ).
   - **Bản ghi dùng chung** gồm: tên bài, nghệ sĩ, nguồn (tên + đường dẫn), ngày tải, trạng thái (bình thường / cấm), với bài cấm thêm nền tảng khiếu nại, ngày khiếu nại, ghi chú; *đề xuất BA:* thêm người/máy cập nhật gần nhất và thời điểm cập nhật để truy vết. Có **dấu vân tay nội dung âm thanh** (nếu Dev làm được) để chặn nhập lại theo nội dung (mục 6) trên máy khác.
     - *(Đã chốt 2026-12-05 — Q-F058-1, thay phần "đề xuất BA" ở trên thành bắt buộc)* Trạng thái cấm của bản ghi có hai giá trị **"cấm"** / **"đã gỡ cấm"** (bài chưa từng bị cấm: "bình thường"). Mỗi bản ghi **bắt buộc** có: **thời điểm thay đổi trạng thái gần nhất** (ngày giờ, lưu theo UTC, hiển thị giờ Việt Nam, chính xác tới giây), **người thay đổi** (tên người dùng — xem 7a) và **máy thay đổi** (tên thiết bị), cùng **lịch sử thay đổi** (mục 7c).
   - **Giai đoạn 1 — trước khi có dịch vụ nội bộ (MVP M2): xuất/nhập file.**
     - Xuất: một file văn bản UTF-8 chứa **toàn bộ** danh sách cấm + nhật ký nguồn (mục 6), đọc/sửa được bằng trình soạn thảo văn bản; cú pháp do Dev chốt trong tài liệu kiến trúc.
     - Nhập: **hợp nhất** vào dữ liệu trên máy — bài mới được thêm; bài trùng (cùng tên + nghệ sĩ, hoặc cùng dấu vân tay nội dung) được cập nhật; ~~**trạng thái "cấm" được ưu tiên** (bài đang cấm trên máy hoặc trong file thì sau khi nhập vẫn cấm)~~ *(quy tắc cũ — bỏ, Đã chốt 2026-12-05 Q-F058-1)* → trạng thái cấm/đã gỡ cấm hợp nhất theo **quy tắc "thay đổi mới nhất thắng"** ở mục 7b; nhập **không bao giờ xoá** bản ghi đang có (kể cả lịch sử). Sau khi nhập hiển thị tổng kết: số bản ghi thêm, số cập nhật, **số bài mới bị cấm**, **số bài được gỡ cấm**, số xung đột đã xử lý theo mục 7b, số dòng lỗi (kèm số dòng). File lỗi/không phải UTF-8 → báo lỗi, dữ liệu không đổi.
     - File xuất chứa cả trạng thái, thời điểm thay đổi, người/máy thay đổi và **lịch sử thay đổi** của từng bản ghi (mục 7c). File theo định dạng cũ (chưa có thời điểm thay đổi) vẫn nhập được: bản ghi trong file thiếu thời điểm được coi là **cũ hơn** mọi bản ghi có thời điểm (đề xuất BA).
     - Given file nhập có bài mới bị cấm mà trên máy đang có trong Nhạc của tôi, Then bài chuyển trạng thái cấm ngay theo mục 6 (ẩn khỏi bộ chọn, cảnh báo dự án đang dùng khi mở/export).
     - Nhập/xuất 1.000 bản ghi ≤ **2 giây** (đề xuất BA). Mobile: xuất qua chia sẻ/lưu file của hệ điều hành, nhập qua trình chọn file.
     - Màn hình danh sách cấm hiển thị **thời điểm nhập file gần nhất** để người dùng biết dữ liệu có thể cũ.
   - **Giai đoạn 2 — khi có dịch vụ nội bộ** (`services/`, cùng hạ tầng kho nội bộ F-059 — dự kiến v2; cơ chế đồng bộ do Dev BE/DevOps quyết): đồng bộ tự động khi có mạng.
     - Given thành viên A đánh dấu một bài là cấm trên máy A, When máy B có mạng, Then máy B nhận bản ghi cấm trong thời gian đồng bộ do Dev đề xuất (*đề xuất BA: ≤ 5 phút* khi cả hai máy online) và áp dụng như mục 6.
     - Không có mạng: dùng bản cục bộ gần nhất, mọi chặn/cảnh báo vẫn hoạt động; thay đổi trên máy được giữ và gửi khi có mạng lại. Hiển thị thời điểm đồng bộ gần nhất.
     - Hai máy sửa cùng bản ghi khi offline: hợp nhất theo cùng quy tắc như nhập file — ~~cấm được ưu tiên~~ *(bỏ, Đã chốt 2026-12-05)* → **thay đổi mới nhất thắng** (mục 7b), không mất bản ghi, giữ lịch sử của cả hai máy.
     - Given thành viên A gỡ cấm một bài trên máy A, When máy B có mạng, Then máy B nhận trạng thái "đã gỡ cấm" trong cùng thời gian đồng bộ như khi cấm và áp dụng mục 7a.
     - Xuất/nhập file vẫn giữ (sao lưu, máy chưa kết nối được dịch vụ).
     - Dữ liệu gửi lên dịch vụ chỉ gồm **bản ghi văn bản** ở trên (và dấu vân tay nội dung nếu có); **không** gửi file nhạc hay media dự án (NFR-06).
   - **Danh sách cấm mặc định** (mục 6) là dữ liệu khởi tạo; khi đã nhập/đồng bộ dữ liệu team thì hợp nhất như trên. Bản ghi mặc định có thời điểm thay đổi = ngày khiếu nại **03/12/2026** và người thay đổi = "Mặc định của app" (đề xuất BA) — nên mọi lần gỡ cấm thật của team (sau thời điểm đó) đều thắng bản mặc định, kể cả khi cài app mới.

7a. **Gỡ cấm một bài** (Đã chốt 2026-12-05 — Q-F058-1)
   - **Ai được gỡ:** **mọi người dùng** của app (không cần vai trò quản lý kho F-059 mục 9), trên **mọi nền tảng có app** (iOS, macOS, Windows; Android khi có bản Android — Đã chốt 2026-12-05), thao tác **trong app** (vị trí — trong Cài đặt, màn danh sách nhạc cấm hay màn nhạc — do Designer quyết).
   - **Tên người thay đổi:** app dùng một **tên người dùng** đặt trong app (1–50 ký tự). ~~Given chưa đặt tên, When người dùng cấm hoặc gỡ cấm lần đầu, Then app yêu cầu nhập tên trước khi lưu thay đổi.~~ *(thay bằng quy tắc dưới — Đã chốt 2026-12-05, DQ-24)*
     - **Điền sẵn (Đã chốt 2026-12-05 — DQ-24):** Given chưa đặt tên người dùng, When app cần tên lần đầu (cấm hoặc gỡ cấm lần đầu), Then ô tên được **điền sẵn tên tài khoản người dùng của hệ điều hành** trên máy đó; người dùng **sửa được** trước khi lưu, và sửa lại được về sau trong app. Tên sau khi xác nhận được lưu mức ứng dụng và dùng cho các thay đổi tiếp theo (không hỏi lại).
     - Tên điền sẵn dài quá 50 ký tự → cắt còn 50 ký tự; người dùng vẫn sửa được.
     - Given hệ điều hành không cung cấp được tên tài khoản (hoặc tên rỗng), Then ô tên để trống và người dùng **bắt buộc** nhập (1–50 ký tự) trước khi lưu thay đổi — như quy tắc cũ.
     - Đổi tên người dùng **không** sửa người thay đổi trong lịch sử đã ghi (mục 7c); chỉ áp dụng cho thay đổi sau đó.
     - Tên thiết bị lấy tự động (người dùng sửa được). Khi có dịch vụ nội bộ có xác thực thành viên, người thay đổi lấy theo tài khoản (Dev BE/DevOps quyết).
   - Given một bài đang ở trạng thái "cấm", When người dùng chọn gỡ cấm, Then app hiện hộp **xác nhận** gồm tên bài, nền tảng/ngày khiếu nại, người cấm gần nhất và thông báo: *"Gỡ cấm sẽ áp dụng cho cả team khi các máy nhập file/đồng bộ. Bài này đã từng bị khiếu nại."*; người dùng nhập được **lý do** (tuỳ chọn, 0–500 ký tự).
   - Given đã xác nhận, Then: trạng thái thành **"đã gỡ cấm"**; ghi thời điểm, người, máy, lý do vào bản ghi và lịch sử; bài **không còn bị chặn nhập lại** (mục 6); dự án đang dùng bài đó **không còn** hiện cảnh báo "nhạc đã bị khiếu nại" khi mở/export; bài lại được thêm vào dự án nếu có file.
   - File nhạc đã bị xoá khi cấm (mục 6) **không** tự khôi phục; người dùng thêm lại bài như bài mới (import/trích/tải) — bài thêm lại tự nối với bản ghi cũ (trùng tên + nghệ sĩ hoặc dấu vân tay) và giữ lịch sử.
   - Huỷ ở hộp xác nhận: không thay đổi gì.
   - **Cấm lại:** bài "đã gỡ cấm" cấm lại được theo mục 6 bất cứ lúc nào; tạo một thay đổi mới (thời điểm mới) trong lịch sử.
   - Thời gian: gỡ cấm có hiệu lực trên máy đang thao tác ≤ **1 giây** (đề xuất BA).
   - *Đề xuất BA (chưa chốt — Q-F058-2):* cài đặt **"Cho phép gỡ cấm nhạc"** trong app, mặc định **bật**. Khi tắt: trên máy đó không gỡ cấm được (thao tác bị ẩn hoặc khoá kèm lý do — Designer quyết); việc **nhận** trạng thái "đã gỡ cấm" từ file/đồng bộ của máy khác **vẫn áp dụng** theo mục 7b (cài đặt chỉ giới hạn thao tác trên máy, không chặn dữ liệu team). Cấm bài luôn được phép bất kể cài đặt.

7b. **Quy tắc hợp nhất: thay đổi mới nhất thắng** (Đã chốt 2026-12-05 — Q-F058-1; thay quy tắc "cấm luôn thắng")
   - Áp dụng cho **nhập file** (giai đoạn 1) và **đồng bộ** (giai đoạn 2). Với mỗi bài trùng (cùng tên + nghệ sĩ, hoặc cùng dấu vân tay nội dung), trạng thái cấm/đã gỡ cấm sau hợp nhất = trạng thái của **bản ghi có thời điểm thay đổi mới nhất**, bất kể đó là cấm hay gỡ cấm.
   - Ví dụ kiểm thử:
     - Máy A cấm bài X lúc 10:00; máy B gỡ cấm X lúc 11:00, xuất file; máy A nhập file → X ở trạng thái **đã gỡ cấm** trên máy A.
     - Máy B gỡ cấm X lúc 11:00; máy A cấm lại X lúc 12:00 (chưa nhận file của B); máy B nhập file của A → X ở trạng thái **cấm** trên máy B.
     - Nhập lại cùng một file hai lần → kết quả không đổi, lịch sử không bị nhân đôi.
   - **Hoà** (hai bản ghi cùng thời điểm tới giây nhưng khác trạng thái): chọn **"cấm"** (an toàn bản quyền — đề xuất BA) và ghi xung đột vào tổng kết.
   - Các trường thông tin khác (nguồn, đường dẫn, ghi chú, nền tảng khiếu nại) lấy theo bản ghi mới nhất; không bao giờ xoá bản ghi.
   - Given hợp nhất làm một bài trên máy chuyển sang "cấm" → áp dụng mục 6 ngay (ẩn khỏi bộ chọn, cảnh báo dự án). Given chuyển sang "đã gỡ cấm" → áp dụng mục 7a (bỏ chặn, bỏ cảnh báo).
   - Thời điểm dùng giờ của máy thực hiện thay đổi (UTC). Given bản ghi trong file có thời điểm **muộn hơn giờ hiện tại của máy nhập quá 24 giờ** (máy kia sai giờ), Then vẫn hợp nhất theo quy tắc nhưng **liệt kê bản ghi đó trong tổng kết** với cảnh báo "thời điểm bất thường — kiểm tra" (đề xuất BA).

7c. **Lịch sử thay đổi**
   - Mỗi bài trong danh sách cấm/nhật ký có **lịch sử** các lần đổi trạng thái: thời điểm, người, máy, trạng thái mới (cấm / đã gỡ cấm), nền tảng + ngày khiếu nại (khi cấm), lý do/ghi chú. Người dùng xem được lịch sử của từng bài trong app.
   - Lịch sử **chỉ thêm, không sửa, không xoá** qua thao tác thông thường; khi hợp nhất, lịch sử của hai bên được **gộp** (loại mục trùng — cùng thời điểm, người, máy, trạng thái), sắp theo thời điểm.
   - Lịch sử nằm trong file xuất và dữ liệu đồng bộ (chỉ văn bản — NFR-06).
   - Hỗ trợ tối thiểu **50** mục lịch sử mỗi bài, **1.000** bài; chỉ tiêu nhập/xuất ≤ 2 giây (mục 7) tính cả lịch sử (đề xuất BA).
8. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
   - **m6/m7 — chặn nhập lại "theo nội dung":** chia hai mức để kỳ vọng xác định được: (a) **bắt buộc (MVP):** file có **nội dung giống hệt từng byte** (cùng mã băm) với bài đã cấm → bị chặn như mục 6, trên máy đã có bản ghi kèm mã băm (mã băm đi theo bản ghi dùng chung); (b) **Should, phụ thuộc Dev BE:** bản khác định dạng/bitrate của cùng bài (dấu vân tay âm thanh) — Dev BE xác nhận có/không ở MVP trong ADR trước M2; nếu không có thì Tester chỉ kiểm (a) và trùng tên + nghệ sĩ.
   - **m3 — xoá mục đang được dự án dùng:** mục biến mất khỏi danh sách "Nhạc của tôi" ngay; các dự án đang dùng vẫn phát/xuất được; dung lượng hiển thị ở "Nhạc của tôi" giảm ngay, còn bộ nhớ thực tế chỉ được giải phóng khi **không còn dự án nào** dùng file đó (app hiển thị "<x> MB đang được dự án giữ lại"). Cách lưu cụ thể do Dev ghi trong ADR.
   - **m7a — cài đặt "Cho phép gỡ cấm nhạc" (Q-F058-2):** đề xuất BA mới: **không** làm ở MVP (mọi người dùng gỡ cấm được theo quyết định Q-F058-1); Tester không viết case cho cài đặt này. Chủ dự án muốn có thì mở lại.

## Quy tắc nghiệp vụ & giới hạn
- Không cần mạng. Phi phá huỷ với file nguồn (chỉ đọc).
- App không kiểm tra/khẳng định quyền sử dụng của nhạc trích xuất hoặc import.
- Đồng bộ **thư viện file nhạc** giữa các máy: ngoài phạm vi (F-050, v3); chuyển máy bằng cách xuất/nhập file thủ công. Riêng **danh sách nhạc bị cấm + nhật ký nguồn** là dữ liệu dùng chung toàn team (mục 7): MVP chia sẻ bằng xuất/nhập file, đồng bộ tự động khi có dịch vụ nội bộ.
- Phần không cần mạng vẫn đúng: mọi chức năng mục 1–6 và nhập/xuất file mục 7 hoạt động offline; chỉ đồng bộ tự động (mục 7, giai đoạn 2) cần mạng.

## Trường hợp biên & lỗi
- Gỡ cấm một bài đúng lúc đang nhập file có bản ghi cấm mới hơn cho bài đó: kết quả cuối theo mục 7b (thời điểm mới nhất thắng); tổng kết nhập báo bài đó.
- Đồng hồ máy sai giờ có thể khiến một thay đổi cũ thắng thay đổi mới: lịch sử (mục 7c) cho người dùng thấy và sửa lại bằng một thay đổi mới; cảnh báo thời điểm bất thường theo mục 7b.
- Hết dung lượng lưu trữ khi trích/sao chép: dừng, báo rõ, không tạo mục hỏng.
- Nguồn VFR/âm thanh lệch: đoạn trích theo thời gian âm thanh của nguồn.
- Tên trùng: cho phép, tự thêm hậu tố "(2)".
- Trích từ clip có tốc độ khác 1x trong dự án: trích âm **nguồn ở tốc độ 1x** cho đoạn tương ứng (ghi rõ trên màn hình).
- Trích từ clip có vùng tắt tiếng/tách nhạc: trích âm **gốc** (không áp dụng xử lý của dự án).

## Phụ thuộc
- F-002 (import, định dạng), F-005 (sóng âm), F-007 (nghe thử), F-018 (nhạc nền), F-055 (bộ chọn nhạc thay thế), F-001.
- Tuỳ chọn: F-056 ("chỉ lấy phần nhạc"). Mở rộng bởi: F-059 (bài tải online lưu vào Nhạc của tôi).
- Mục 7 giai đoạn 2: dịch vụ nội bộ (`services/`, giai đoạn sau — dùng chung hạ tầng với F-059); xác thực thành viên team do Dev BE/DevOps quyết (PRD mục 7).

## Tình trạng cài đặt (2026-12-25, Windows)
**Đã có:** nhập (chép vào dữ liệu app), tìm, Gần đây, Yêu thích, đổi tên, xoá (giữ file khi còn dự án dùng), nghe thử; **trích nhạc** từ clip hoặc file (1 giây tới 60 phút, không mất mát, có fade, huỷ được); màn **Nhạc bị cấm & nhật ký nguồn**: cấm/gỡ cấm kèm người, máy, lý do và lịch sử, xuất/nhập file `.txt`, thay đổi mới nhất thắng; nhắc trong dự án và trước khi xuất khi còn bài bị cấm. Chi tiết: `docs/03-architecture/m2-music-regions.md`.

**Đo:** trích 5 phút từ nguồn 4 giờ mất 2,2–2,4 giây; máy bận 100% thì 9–11 giây.

**Cách cấm:** cấm bằng tay thì xoá file nhạc khỏi máy này (giữ khi còn dự án dùng); bài bị cấm do nhập danh sách chỉ bị ẩn.

**Chưa có / chưa kiểm:** nghệ sĩ chưa đọc từ thẻ của file nhạc (so theo tên file); thông báo sau khi cấm chưa ghi số dự án bị ảnh hưởng; chưa bấm tay trên app thật, chưa thử hộp mở/lưu của hệ điều hành; macOS/iOS chưa chạy.

## Câu hỏi mở
- Liên quan Q-F002-3 (file nhiều track audio), Q-17 (câu chữ lưu ý bản quyền).
- *(Đã chốt 2026-12-05)* Q-31: danh sách nhạc bị cấm và nhật ký nguồn nhạc **dùng chung cho cả team**, đồng bộ giữa các máy; trước khi có dịch vụ nội bộ thì xuất/nhập file — mục 7.
- *(Đã chốt 2026-12-05)* Q-F058-1: **mọi người dùng** gỡ cấm được, thao tác trong app; mỗi bản ghi có trạng thái cấm/đã gỡ cấm + thời điểm + người thay đổi; hợp nhất theo **thay đổi mới nhất thắng**, giữ lịch sử (mục 7a, 7b, 7c). Câu hỏi và đề xuất cũ giữ dưới đây để lưu lịch sử (phần "cấm vẫn được ưu tiên" **không còn hiệu lực**):
  - ~~Q-F058-1 (mới, Thấp)~~: khi dùng chung, **ai được gỡ** một bài khỏi danh sách cấm (mọi thành viên hay chỉ người quản lý kho như F-059 mục 9)? Tạm thời (đề xuất BA): mọi thành viên gỡ được nhưng phải xác nhận, bản ghi lưu người gỡ và thời điểm; khi nhập file/đồng bộ, trạng thái "cấm" vẫn được ưu tiên nên việc gỡ cấm phải được thực hiện trên bản dùng chung (dịch vụ) mới có hiệu lực cho cả team.
- *(Đã chốt 2026-12-05)* DQ-24 (câu hỏi thiết kế): tên người dùng (mục 7a) **điền sẵn tên tài khoản hệ điều hành**, người dùng sửa được.
- Q-F058-2 (mới 2026-12-05, Thấp): có cần cài đặt **"Cho phép gỡ cấm nhạc"** (đề xuất BA ở mục 7a, mặc định bật, chỉ giới hạn thao tác trên máy đó) không? Nếu không cần thì bỏ đề xuất này.
