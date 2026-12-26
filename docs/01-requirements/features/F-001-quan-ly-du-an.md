# F-001 Quản lý dự án (tạo, lưu, tự lưu nháp, mở lại)
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ. Mọi chỉ tiêu ghi "đo trên Galaxy S20 FE", "mobile tham chiếu" hay "cả 4 thiết bị tham chiếu" trong file này đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên MacBook Pro M1, laptop i5-1135G7, iPhone 15 Pro Max; **mục tiêu mềm** trên Galaxy S20 FE (vẫn đo và ghi, không chặn nghiệm thu). Câu chữ gốc giữ nguyên để lưu lịch sử.

> **Đã chốt 2026-12-05 (Q-F001-2, qua Q-F063-2):** cần chuyển dự án giữa máy tính và điện thoại ngay MVP → **xuất/nhập gói dự án kèm media** tách thành tính năng riêng **F-073** (Must, MVP M3). F-001 giữ nguyên phạm vi (dự án lưu tham chiếu media); định dạng dự án của F-001 phải đóng gói/khôi phục được đầy đủ theo F-073.

## Bối cảnh
Mọi công việc dựng đều nằm trong một "dự án". Editor (P1–P3) làm nhiều dự án song song cho nhiều creator, thường bị gián đoạn (điện thoại có cuộc gọi, máy tính tắt đột ngột), nên dự án phải được tự lưu liên tục và tìm lại nhanh.

Dự án lưu **tham chiếu** tới file media gốc (không sao chép, không sửa file gốc — NFR-07) cùng toàn bộ trạng thái chỉnh sửa (timeline, hiệu ứng, cài đặt khung hình, fps).

## User stories
- Là editor, tôi muốn tạo dự án mới với tỉ lệ khung chọn sẵn để bắt đầu dựng ngay.
- Là editor, tôi muốn mọi thay đổi được tự lưu để không mất công khi app bị đóng đột ngột.
- Là editor, tôi muốn xem danh sách dự án (tên, ảnh đại diện, thời lượng, lần sửa cuối) để mở lại đúng dự án đang làm dở.
- Là editor, tôi muốn đổi tên, nhân bản, xoá dự án để quản lý nhiều dự án cho nhiều creator.
- Là editor highlight, tôi muốn nhân bản một dự án đã dựng để làm clip tiếp theo từ cùng nguồn với cùng bố cục.

## Acceptance criteria (Given/When/Then)
1. **Tạo dự án**
   - Given người dùng ở màn hình danh sách dự án, When chọn tạo dự án mới, Then một dự án rỗng được tạo với tên mặc định dạng `Dự án <dd-MM-yyyy HH:mm>`, tỉ lệ khung mặc định 9:16 (xem F-003), fps dự án mặc định 30, và mở thẳng vào màn hình dựng trong ≤ 1 giây.
2. **Tự lưu**
   - Given đang dựng, When người dùng thực hiện bất kỳ thay đổi nào (thêm/xoá/sửa clip, text, cài đặt), Then trạng thái dự án được lưu xuống bộ nhớ trong vòng ≤ 5 giây kể từ thay đổi, không chặn thao tác (không có hộp thoại, không giật preview quá 1 khung hình).
   - Given đã có thay đổi cách đây > 5 giây, When app bị buộc đóng (kill process/mất điện), Then mở lại app thấy dự án ở trạng thái chứa mọi thay đổi trước thời điểm đóng ít nhất 5 giây.
   - Given app chuyển sang nền (mobile) hoặc người dùng đóng cửa sổ (desktop), When sự kiện xảy ra, Then dự án được lưu ngay trước khi app tạm dừng/thoát.
3. **Danh sách dự án**
   - Given có ≥ 1 dự án, When mở màn hình danh sách, Then mỗi dự án hiển thị: tên, ảnh đại diện (khung hình đầu của timeline), thời lượng (mm:ss hoặc h:mm:ss), tỉ lệ khung, thời điểm sửa cuối; sắp xếp mặc định theo sửa cuối mới nhất trước.
   - Given có 200 dự án, When mở danh sách, Then danh sách hiển thị được trong ≤ 2 giây và cuộn mượt.
4. **Mở lại**
   - Given dự án có 100 clip, When mở dự án, Then màn hình dựng hiển thị đầy đủ timeline và preview khung hình tại vị trí playhead lần cuối trong ≤ 3 giây trên cả 4 thiết bị tham chiếu (PRD mục 6.1; máy yếu nhất: laptop i5-1135G7, Galaxy S20 FE).
   - Given dự án được mở lại, Then vị trí playhead và mức zoom timeline được khôi phục như lần đóng trước.
5. **Đổi tên / nhân bản / xoá**
   - Given một dự án, When đổi tên với chuỗi 1–100 ký tự (có dấu tiếng Việt, emoji), Then tên mới được lưu và hiển thị đúng.
   - Given một dự án, When nhân bản, Then dự án mới tên `<tên cũ> (bản sao)` có nội dung timeline giống hệt, tham chiếu cùng file media gốc, và chỉnh sửa bản sao không ảnh hưởng bản gốc.
   - Given một dự án, When xoá và xác nhận, Then dự án biến mất khỏi danh sách; file media gốc trên thiết bị KHÔNG bị xoá.
6. **Thiếu file media**
   - Given dự án tham chiếu một file đã bị xoá/di chuyển/ổ đĩa ngoài bị rút, When mở dự án, Then dự án vẫn mở được, các clip thiếu được đánh dấu "thiếu file" (preview hiển thị khung báo thiếu), và người dùng có thể chỉ định lại vị trí file (relink); khi chọn file có cùng thời lượng (sai lệch ≤ 0,1 giây) thì clip được khôi phục, giữ nguyên điểm cắt.
   - Given dự án còn clip thiếu file, When export, Then app cảnh báo số clip thiếu và cho phép huỷ hoặc tiếp tục (đoạn thiếu xuất ra khung đen + im lặng).
7. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
   - **m2 — "không giật preview quá 1 khung hình" khi tự lưu:** đo bằng bộ đếm khung rớt của engine trong cửa sổ 10 giây quanh mỗi lần tự lưu (đang phát 1080p30): số khung rớt **≤ 1** so với cùng cửa sổ khi không lưu.
   - **m5 — tên dự án:** ô nhập **không cho gõ/dán quá 100 ký tự** (đếm theo grapheme sau NFC; dán chuỗi dài hơn → chỉ nhận 100 ký tự đầu và báo). Khoảng trắng đầu/cuối tự bỏ khi lưu. Tên **rỗng hoặc chỉ khoảng trắng → không cho lưu**, giữ tên cũ, báo "Tên dự án không được để trống".
   - **m6 — relink file lệch thời lượng > 0,1 giây:** **không từ chối**; app cảnh báo "File mới dài <x> — khác file cũ <y> (lệch <z> giây). Điểm cắt có thể không còn đúng nội dung." với hai lựa chọn **Vẫn dùng** / **Chọn file khác**. Vẫn dùng → giữ nguyên điểm cắt tính theo thời gian nguồn; clip nào có điểm cắt vượt quá thời lượng file mới thì bị cắt ngắn tới hết file và đánh dấu "cần kiểm tra". Lệch ≤ 0,1 giây → khôi phục ngay, không hỏi (như trên). *(Cài đặt 2026-12-26: nếu nội dung file khác bản cũ — vân tay không khớp — thì dù cùng thời lượng app vẫn hỏi một lần "Vẫn dùng" / "Chọn file khác", để không nhầm file; đúng file cũ thì không hỏi. Chờ chủ dự án xác nhận.)*
   - **m3 — "cuộn mượt":** theo PRD NFR-12 (≥ 30 khung/giây, khung > 50 ms ≤ 5%).

## Quy tắc nghiệp vụ & giới hạn
- Tên dự án: 1–100 ký tự; cho phép trùng tên giữa các dự án.
- Số dự án: không giới hạn cứng, chỉ giới hạn bởi dung lượng bộ nhớ.
- Dự án không chứa media gốc; chỉ chứa tham chiếu + dữ liệu chỉnh sửa + ảnh đại diện + dữ liệu tạm có thể tạo lại (ảnh thu nhỏ, sóng âm, file proxy nếu có).
- Dữ liệu tạm có thể bị xoá để giải phóng bộ nhớ mà không làm hỏng dự án (cần tạo lại khi mở).
- Định dạng dự án phải có số phiên bản để tương thích ngược: dự án tạo bởi phiên bản app cũ phải mở được ở phiên bản mới hơn.
- Chuyển dự án sang thiết bị khác: dùng gói dự án F-073 (một file chứa dự án + media + tài nguyên liên quan). Dự án tạo từ gói là dự án bình thường; media của nó là bản sao do app quản lý (xoá dự án có hỏi xoá kèm media — F-073 mục 12).
- Trên iOS/Android, khi người dùng chọn media từ thư viện ảnh, app phải đảm bảo vẫn truy cập lại được file đó ở lần mở sau (cách làm do Dev quyết).

## Trường hợp biên & lỗi
- Bộ nhớ thiết bị đầy khi tự lưu: hiển thị cảnh báo "không đủ bộ nhớ để lưu", giữ trạng thái trong bộ nhớ RAM, thử lưu lại khi có thay đổi tiếp theo; không làm hỏng bản lưu trước đó.
- File dự án bị hỏng (ghi dở): app phải khôi phục được bản lưu hợp lệ gần nhất (không để mất toàn bộ dự án).
- Mở dự án được tạo bởi phiên bản app **mới hơn**: thông báo cần cập nhật app, không mở để tránh hỏng dữ liệu.
- Mở cùng một dự án ở 2 cửa sổ (desktop): không cho phép; cửa sổ thứ hai đưa cửa sổ đang mở lên trước.
- Thu hồi quyền truy cập thư viện ảnh (mobile): xử lý như "thiếu file media".

## Phụ thuộc
- F-003 (tỉ lệ khung mặc định), F-005 (timeline), F-006 (lịch sử undo có được lưu cùng dự án hay không — xem câu hỏi mở).
- F-073 (xuất/nhập gói dự án) phụ thuộc F-001.

## Câu hỏi mở
- Q-F001-1: Có cần lưu lịch sử undo/redo vào dự án để undo được sau khi mở lại không? (Đề xuất MVP: không.)
- *(Đã chốt 2026-12-05)* Q-F001-2: ~~Có cần xuất/nhập gói dự án (kèm media) để chuyển giữa máy tính và điện thoại trước khi có đồng bộ cloud (F-050) không?~~ → **Có, đưa vào MVP** (chủ dự án chốt Q-F063-2): đặc tả ở **F-073** (Must, MVP M3).
- Q-F001-3: Có cần thư mục/nhãn để nhóm dự án theo creator không? (Editor làm cho nhiều creator.)
