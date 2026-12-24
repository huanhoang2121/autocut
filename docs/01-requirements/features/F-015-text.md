# F-015 Text: font, màu, viền, bóng, nền
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ. Yêu cầu "giống nhau trên 4 nền tảng" bắt buộc giữa iOS, macOS, Windows; Android áp dụng khi có bản Android (PRD NFR-01, NFR-08 bản 0.13). Câu chữ gốc giữ nguyên để lưu lịch sử.
>
> **Cập nhật 2026-12-17 — yêu cầu chủ dự án (nguyên văn):** "Có thể cho phép đổi font có sẵn trên máy, tải thêm 1 số font tiếng Việt nhé".
> - Người dùng đổi được font của mọi lớp chữ (chữ thường, chữ tiêu đề F-074, style phụ đề F-036, chữ thumbnail F-066), chọn từ **(a) bộ font kèm app** và **(b) font đã cài trên máy** — mục 2, **mục 2a mới**.
> - Bộ font kèm app (PM đã tải, kiểm đủ chữ có dấu tiếng Việt): ~~12~~ **16 họ font** (thêm Lora, Merriweather, Playfair Display có chân, và Texturina cho phụ đề highlight — Đã chốt 2026-12-17), đều giấy phép **SIL OFL 1.1**, lấy từ kho mã nguồn mở `google/fonts` — danh sách ở mục 2a (2a.1). Nguyên tắc **không lấy file font từ app khác** giữ nguyên.
> - Phần "font trên máy": **Should, M2**. **Đã chốt 2026-12-17 — chủ dự án "Theo đề xuất":** Q-F015-6 (15 họ, có font có chân; cộng Texturina 700 cho phụ đề highlight — Q-F036-7 — thành **16 họ**), Q-F015-7 (không thêm dòng nhắc giấy phép), Q-F015-9 (không làm đậm giả), Q-F015-1 (nhập font vào app để v2, tuỳ kết quả Q-F015-8). **Còn mở:** Q-F015-8 (Dev — iPhone/Android liệt kê được font nào).

## Bối cảnh
Text dùng cho tiêu đề vlog (P1), phụ đề chữ to nổi bật (P2), tên người nói/lower-third làm thủ công (P3) trước khi có template (F-017) và phụ đề tự động (F-036). Hiển thị **tiếng Việt có dấu đúng** là yêu cầu bắt buộc. Animation in/out là F-016.

## User stories
- Là editor, tôi muốn thêm chữ tiếng Việt lên video và chỉnh font, cỡ, màu để làm tiêu đề.
- Là editor highlight, tôi muốn chữ có viền đậm và bóng để đọc rõ trên mọi nền.
- Là editor talkshow, tôi muốn chữ có nền khối màu để làm tên người nói.
- Là editor, tôi muốn sao chép style chữ sang chữ khác để đồng bộ.
- *(2026-12-17)* Là editor trên máy tính, tôi muốn dùng font tôi đã cài trên máy (font nhận diện của creator) để chữ đúng phong cách kênh.
- *(2026-12-17)* Là editor, tôi muốn xem trước từng font bằng chữ tiếng Việt có dấu và biết ngay font nào thiếu dấu, để không phải thử từng font rồi mới phát hiện lỗi.
- *(2026-12-17)* Là editor, tôi muốn mở dự án trên máy khác không có font đó mà dự án vẫn mở được, app báo rõ chỗ nào đang dùng font thay thế.

## Acceptance criteria (Given/When/Then)
1. **Thêm & sửa nội dung**
   - Given đang dựng, When thêm text, Then một clip text mới tạo trên track text tại playhead, thời lượng mặc định 3,0 giây, nội dung mặc định có thể sửa ngay, đặt ở giữa khung.
   - Given gõ tiếng Việt bằng bộ gõ hệ điều hành (Telex/VNI trên desktop, bàn phím mobile), Then mọi ký tự có dấu (ví dụ "Phượng, Nguyễn, Đắk Lắk, ỷ, ữ") hiển thị đúng trong ô nhập, preview và file export, không tách dấu, không lỗi ô vuông.
   - Nội dung 1–1000 ký tự, cho phép nhiều dòng (xuống dòng thủ công) và tự xuống dòng khi vượt chiều rộng hộp chữ.
   - Căn lề: trái / giữa / phải.
2. **Font**
   - Given chọn text, Then chọn được từ bộ font có sẵn, tối thiểu 15 font hỗ trợ đầy đủ tiếng Việt, gồm ít nhất: có chân, không chân, chữ đậm dày (cho highlight), viết tay. *(~~2026-12-17: bộ kèm app hiện có 12 họ font và chưa có font có chân~~ → **Đã chốt 2026-12-17 (Q-F015-6):** bộ kèm app **15 họ**, có 3 font có chân Lora, Merriweather, Playfair Display — đạt yêu cầu ≥ 15 font và đủ 4 nhóm; thêm Texturina (font phụ đề highlight, Q-F036-7) → **16 họ**; chi tiết chọn font ở mục 2a.)*
   - Cỡ chữ: 8 – 400 ~~pt~~ **px** (theo canvas 1080p — cạnh ngắn của canvas = 1080 px; *làm rõ 2026-12-07, đề xuất BA: đơn vị là px trên canvas 1080p, tự quy đổi theo độ phân giải export*), bước 1; kiểu: đậm, nghiêng (nếu font hỗ trợ), gạch chân; khoảng cách chữ và khoảng cách dòng chỉnh được. *(2026-12-17: "đậm" nay là chọn **độ đậm** theo các độ đậm font có — mục 2a.5.)*
2a. **Chọn font — font kèm app và font trên máy** *(bổ sung 2026-12-17 theo yêu cầu chủ dự án; mọi số liệu ghi "đề xuất BA" chưa được chủ dự án duyệt riêng)*
   - **2a.1 Bộ font kèm app.** App mang sẵn các họ font sau (đều SIL OFL 1.1, nguồn `google/fonts`, mỗi họ kèm file giấy phép `OFL.txt`; PM đã kiểm đủ chữ có dấu tiếng Việt):

     | Họ font | Nhóm (để Designer xếp danh sách — đề xuất BA) | Ghi chú |
     |---|---|---|
     | Baloo 2 | Đậm dày / tiêu đề, nét tròn | **Font thay thế** của mẫu chữ "Highlight vàng" (`hl_yellow_v1`) khi thiếu Texturina (Đã chốt 2026-12-23; ~~font mặc định ExtraBold 78 px~~ — đổi vì câu mẫu tràn khung) — F-074 mục 4a |
     | Be Vietnam Pro | Không chân | Có Regular, Bold, ExtraBold |
     | Montserrat | Không chân | |
     | Nunito | Không chân, nét tròn | ~~Font dự phòng của mẫu "Highlight vàng"~~ (thay bằng Baloo 2 từ 2026-12-23) |
     | Lexend | Không chân | |
     | Roboto | Không chân | |
     | Oswald | Đậm dày / tiêu đề, chữ hẹp | |
     | Anton | Đậm dày / tiêu đề, chữ hẹp | Một độ đậm |
     | Paytone One | Đậm dày / tiêu đề | Một độ đậm |
     | Francois One | Đậm dày / tiêu đề, chữ hẹp | Một độ đậm. Thêm 2026-12-24 — font tiêu đề các mẫu thumbnail (F-066 mục 7) |
     | Lobster | Viết tay / trang trí | Một độ đậm |
     | Dancing Script | Viết tay | |
     | Patrick Hand | Viết tay | Một độ đậm |
     | Lora | **Có chân** | Thêm 2026-12-17 (Q-F015-6) |
     | Merriweather | **Có chân** | Thêm 2026-12-17 (Q-F015-6) |
     | Playfair Display | **Có chân**, dạng tiêu đề | Thêm 2026-12-17 (Q-F015-6) |
     | Texturina | Trang trí (nét kiểu chữ cổ mềm) | Thêm 2026-12-17 — **font phụ đề mẫu "Highlight mặc định", độ đậm 700** (Q-F036-7, chủ dự án chọn); từ **2026-12-23** cũng là **font mặc định chữ tiêu đề `hl_yellow_v1`, độ đậm 700, cỡ 68 px** (F-074 mục 4a) |

     - Given app vừa cài trên bất kỳ nền tảng chính nào (Windows, macOS, iOS), không có mạng, When mở danh sách font, Then thấy đủ **17** họ font trên, dùng được ngay, không cần tải thêm.
     - Given chữ mẫu "Phượng, Nguyễn, Đắk Lắk, ỷ, ữ, Ặ, ỗ, ỹ" đặt bằng từng font kèm app, When export 1080p, Then mọi chữ hiển thị đúng dấu bằng **chính font đó** (không rơi sang font dự phòng), không ô vuông, không dấu tách rời.
     - Cùng một lớp chữ dùng font kèm app cho kết quả giống nhau trên iOS, macOS, Windows (vị trí ≤ 2 px ở 1080p như mục 9; ngắt dòng giống hệt).
   - **2a.2 Font trên máy** *(Should, M2 — Đã chốt 2026-12-17)*.
     - **Windows, macOS:** Given máy có font đã cài (cài cho mọi người dùng hoặc chỉ người dùng hiện tại), When mở danh sách font, Then thấy các họ font đó trong nhóm riêng **"Font trên máy"**, tách khỏi nhóm **"Font của app"**. Font cài thêm khi app đang mở → xuất hiện sau khi người dùng mở lại danh sách (hoặc có nút làm mới — Designer quyết); không bắt buộc khởi động lại app.
     - **iOS:** liệt kê các font hệ thống mà hệ điều hành cho app dùng; font người dùng tự cài qua ứng dụng khác chỉ có khi nền tảng cho phép (Dev xác minh — Q-F015-8). Không liệt kê được gì thêm → chỉ có nhóm "Font của app", không báo lỗi.
     - **Android (khi có bản Android):** như iOS — chỉ khi nền tảng cho phép liệt kê.
     - Chỉ liệt kê font app vẽ được (file TrueType/OpenType hợp lệ); font hỏng/không đọc được bị bỏ qua, không làm treo danh sách.
     - Font kèm app trùng tên với một font trên máy → hai mục tách biệt, ghi rõ nguồn; mặc định dùng bản kèm app (đề xuất BA — để kết quả giống nhau giữa các máy).
   - **2a.3 Danh sách và xem trước.**
     - Mỗi dòng trong danh sách hiển thị **tên font** và **dòng xem trước vẽ bằng chính font đó**, nội dung là chữ tiếng Việt có dấu: mặc định "Phượng, Nguyễn, Đắk Lắk, ỷ, ữ" hoặc nội dung lớp chữ đang chọn (cắt ≤ 30 ký tự — đề xuất BA; Designer quyết dùng câu nào mặc định).
     - Given máy có tới **1000** họ font, When mở danh sách, Then danh sách hiện ≤ **1 giây** (desktop tham chiếu), cuộn mượt; dòng xem trước được phép hiện dần trong ≤ 1 giây sau khi dòng lộ ra (đề xuất BA).
     - Tìm font theo tên (gõ một phần tên, không phân biệt hoa thường, không phân biệt dấu) — **Should**.
     - Font dùng gần đây hiện ở đầu danh sách (≤ 5 font — đề xuất BA, Could).
     - Given đang chọn một lớp chữ, When rê/chọn thử một font trong danh sách, Then preview trên video đổi theo ≤ **200 ms** (mục 9); thoát danh sách mà không xác nhận → trở về font cũ (Designer quyết thao tác "xác nhận"). Mỗi lần đổi font đã xác nhận = **1 bước undo** (F-006).
   - **2a.4 Gắn cờ font thiếu chữ có dấu tiếng Việt.**
     - **Bộ ký tự kiểm tra (đề xuất BA):** 12 nguyên âm a ă â e ê i o ô ơ u ư y × 6 thanh (không dấu, huyền, sắc, hỏi, ngã, nặng) ở dạng dựng sẵn NFC, cả chữ thường và chữ hoa (144 ký tự), cùng đ, Đ. Font có **đủ** các ký tự này → coi là "đủ tiếng Việt".
     - Given một font trên máy thiếu ít nhất một ký tự trong bộ trên, Then dòng font đó có **cờ "Thiếu dấu tiếng Việt"** ngay trong danh sách (trước khi chọn); vẫn **cho chọn**.
     - Given người dùng chọn font có cờ, Then app hiện cảnh báo một lần cho lần chọn đó, nêu số ký tự thiếu và ví dụ (≤ 10 ký tự), ví dụ "Font này thiếu 37 chữ có dấu tiếng Việt (ặ, ỗ, ỹ…) — các chữ đó sẽ hiện bằng font khác"; người dùng chọn **Vẫn dùng** / **Chọn font khác**. Vẫn dùng → ký tự thiếu vẽ bằng font dự phòng (Trường hợp biên — không ô vuông), lớp chữ mang cờ "Font thiếu dấu tiếng Việt" nhìn thấy được trên lớp chữ (Designer quyết vị trí).
     - Font kèm app không bao giờ có cờ này (đã kiểm). Kiểm tra cờ chỉ dựa vào dữ liệu font, không cần mạng; tính lại khi file font trên máy thay đổi.
   - **2a.5 Độ đậm (kiểu chữ).**
     - Given font có **nhiều độ đậm** (font tách nhiều file hoặc font biến thiên độ đậm), When chọn font, Then chọn được độ đậm trong **đúng các độ đậm font có** (hiển thị tên như Thường, Đậm vừa, Đậm, Rất đậm, Đen… kèm số 100–900 — Designer quyết cách hiển thị); font biến thiên hiện các mức có tên của font (không bắt buộc kéo liên tục).
     - Given font chỉ có **một** độ đậm, Then lựa chọn độ đậm chỉ có mức đó (vô hiệu hoặc ẩn); app **không** tự làm đậm giả (**Đã chốt 2026-12-17** — Q-F015-9).
     - Nghiêng: chỉ khi font có kiểu nghiêng thật (như mục 2); gạch chân luôn có.
     - Đổi sang font không có độ đậm đang dùng → tự lấy độ đậm **gần nhất** font có (ưu tiên đậm hơn khi cách đều — đề xuất BA) và hiển thị độ đậm mới.
   - **2a.6 Đổi font không phá bố cục đã chốt.**
     - Đổi font **không** tự đổi cỡ chữ, màu, viền, bóng, nền, vị trí; khối chữ giữ điểm neo (với chữ tiêu đề F-074: neo đáy — F-074 mục 4a).
     - Nền theo từng dòng (mục 6) và tự xuống dòng (mục 1) tính lại theo **bề rộng thật** của chữ ở font mới, ≤ 200 ms trên preview.
     - Lớp chữ có giới hạn số dòng (chữ tiêu đề F-074: tối đa 2 dòng, cỡ cố định) → xem F-074 mục 4b; app **không** tự co chữ khi đổi font.
   - **2a.7 Dự án mở trên máy thiếu font** (máy khác, máy đã gỡ font, gói F-073, app phiên bản khác).
     - Dự án ghi cho mỗi lớp chữ: **tên họ font, độ đậm, kiểu nghiêng và nguồn** ("kèm app" hoặc "trên máy"). Chi tiết cách ghi do Dev quyết.
     - Given lớp chữ dùng font **không có** trên máy đang mở, When mở dự án, Then dự án **vẫn mở được bình thường**, không mất lớp chữ nào; lớp đó được vẽ bằng **font thay thế**:
       - lớp thuộc một mẫu chữ (ví dụ "Highlight vàng") → **font mặc định của mẫu** đó (Texturina 700 cho `hl_yellow_v1`); nếu chính font mặc định của mẫu cũng thiếu → **font thay thế khai báo trong mẫu** (Baloo 2 cho `hl_yellow_v1` — Đã chốt 2026-12-23), giữ cỡ chữ của mẫu (68 px);
       - lớp không thuộc mẫu nào → **font mặc định cho chữ của app** (đề xuất BA: Be Vietnam Pro, giữ độ đậm gần nhất — Designer chốt).
     - App báo **một lần mỗi lần mở dự án**: "Dự án dùng <n> font không có trên máy này: <tên font>… — <m> lớp chữ đang hiển thị bằng font thay thế", xem lại được sau (Designer quyết vị trí); mỗi lớp bị thay mang chỉ báo "Font thay thế" và tên font gốc.
     - **Không ghi đè** tên font gốc trong dự án: Given dự án mở ở máy thiếu font rồi lưu (có hoặc không sửa lớp chữ khác), When mở lại trên máy có font gốc, Then lớp chữ hiển thị lại bằng font gốc. Chỉ khi người dùng **tự chọn font khác** cho lớp đó thì font gốc mới bị thay (1 bước undo).
     - Given export khi còn lớp chữ dùng font thay thế, Then app cảnh báo trước khi xuất "<m> lớp chữ đang dùng font thay thế" với **Vẫn xuất** / **Huỷ**; không chặn xuất.
     - Có thao tác "Thay font thiếu bằng…" áp một font cho mọi lớp đang dùng một font thiếu, 1 bước undo — **Should** (đề xuất BA).
     - Font kèm app ở bản app khác không còn (ví dụ bản sau bỏ một font) → xử lý như font thiếu ở trên.
3. **Màu chữ**
   - Chọn màu bằng bảng màu có sẵn (≥ 20 màu) hoặc nhập mã HEX; độ trong suốt 0–100%.
4. **Viền (stroke)**
   - Bật/tắt; màu; độ dày 0 – 20 px (theo canvas 1080p). Given viền 8 px đen trên chữ trắng, Then viền bao đều quanh mọi nét chữ kể cả dấu tiếng Việt.
5. **Bóng (shadow)**
   - Bật/tắt; màu; độ trong suốt 0–100%; độ mờ 0–20 px; khoảng lệch X/Y -50 đến 50 px.
6. **Nền chữ**
   - Bật/tắt; màu; độ trong suốt 0–100%; khoảng đệm 0–50 px; bo góc 0–50 px. Nền bao theo khối chữ (Designer quyết dạng theo từng dòng hay cả khối — xem câu hỏi mở).
   - *(Bổ sung 2026-12-16 — cần cho mẫu chữ "Highlight mặc định" F-074 mục 4a, chốt từ clip mẫu chủ dự án)*: nền phải có chế độ **theo từng dòng** (mỗi dòng một dải riêng, ôm theo bề rộng dòng) và **kiểu mép nét cọ / răng cưa** (ngoài hình chữ nhật/bo góc). Given chữ 2 dòng dài khác nhau, nền theo từng dòng, mép nét cọ, màu #F9D308, Then mỗi dòng có một dải vàng riêng dài theo dòng đó, mép răng cưa, hiển thị và export giống nhau trên iOS/macOS/Windows.
7. **Vị trí, kích thước, xoay**
   - Kéo/phóng to/xoay text trên preview như F-013 (không có crop).
8. **Sao chép style**
   - Given text A đã chỉnh style, When sao chép style và dán vào text B, C, Then B, C nhận font, cỡ, màu, viền, bóng, nền của A, giữ nguyên nội dung và thời gian; 1 bước undo.
   - Given text A, When "áp dụng style cho tất cả text trên cùng track", Then mọi text trên track đó nhận style của A.
9. **Hiển thị & export**
   - Preview cập nhật style ngay khi thay đổi (≤ 200 ms).
   - Given text có viền/bóng/nền, When export 1080p và 4K, Then text sắc nét (dựng theo độ phân giải export, không phóng to từ bản nhỏ), vị trí khớp preview (≤ 2 px ở 1080p).

## Quy tắc nghiệp vụ & giới hạn
- Text là clip trên track text: split/trim/xoá/nhân bản theo F-008, kéo thả theo F-005.
- Kích thước/khoảng cách tính theo canvas 1080p và co giãn tỉ lệ theo độ phân giải export.
- Chuỗi lưu dạng Unicode chuẩn hoá NFC để hiển thị dấu ổn định giữa các nền tảng.
- Font tích hợp phải có giấy phép cho phép nhúng vào app và dùng thương mại trong video người dùng xuất ra.
  - *(2026-12-17)* Bộ font kèm app hiện tại đều **SIL OFL 1.1**, lấy từ kho `google/fonts`; mỗi họ font đi kèm file `OFL.txt` trong app. OFL cho phép đóng gói kèm phần mềm và dùng trong video xuất ra; điều kiện cần giữ: đi kèm file giấy phép, **không bán riêng file font**, nếu sửa file font thì không dùng lại tên font gốc (Reserved Font Name). Thêm font kèm app sau này phải theo cùng tiêu chí và ghi nguồn.
  - **Không** lấy file font từ app/sản phẩm khác (kể cả font trong clip mẫu do app edit video khác tạo) — giữ nguyên quyết định 2026-12-16.
  - Font **trên máy** (2a.2): app chỉ dùng font hệ điều hành/người dùng đã cài để vẽ chữ trên máy đó; **không** sao chép, đóng gói hay phân phối lại file font đó (gói F-073 chỉ ghi tên — Đã chốt 2026-12-17, Q-F073-6). App không kiểm giấy phép font trên máy; danh sách ghi rõ nguồn "Font trên máy" để người dùng tự chịu trách nhiệm khi đăng video; **không** thêm dòng nhắc kiểm giấy phép (**Đã chốt 2026-12-17** — Q-F015-7).
- Kết quả hiển thị phải giống nhau trên 4 nền tảng (cùng font tích hợp — không phụ thuộc font của hệ điều hành). *(2026-12-17: cam kết giống nhau áp cho **font kèm app**; lớp dùng font trên máy chỉ giống nhau giữa các máy có cùng font đó, máy thiếu font xử lý theo 2a.7.)*

## Trường hợp biên & lỗi
- Text rỗng khi thoát ô nhập: xoá clip text (hoặc giữ nội dung cũ nếu đang sửa) — Designer quyết, nhưng không được để clip text rỗng vô hình.
- Ký tự font không hỗ trợ (emoji, ký tự đặc biệt): hiển thị bằng font dự phòng, không hiện ô vuông.
- Chữ vượt ngoài khung: cho phép, có chỉ báo.
- Dán đoạn văn > 1000 ký tự: cắt ở 1000 và thông báo.
- *(2026-12-17)* Font trên máy bị gỡ **trong lúc** dự án đang mở → lớp chữ chuyển sang font thay thế ở lần vẽ tiếp theo, báo như 2a.7; app không lỗi/không đóng.
- *(2026-12-17)* Hai máy có font cùng tên nhưng khác phiên bản (độ rộng chữ khác) → dùng bản trên máy đang mở, không báo (đề xuất BA); ngắt dòng có thể khác — với chữ tiêu đề F-074 cờ "dài" được tính lại theo bản đang dùng.
- *(2026-12-17)* Font trên máy có tên chỉ bằng ký tự không phải Latin hoặc trùng tên nhiều họ → hiển thị đủ để phân biệt (ví dụ kèm tên kiểu) — Designer quyết.
- *(2026-12-17)* Máy có > 1000 họ font → vẫn liệt kê đủ, chỉ tiêu thời gian 2a.3 không bắt buộc (đề xuất BA).
- *(2026-12-17)* Font trên máy chỉ có kiểu nghiêng hoặc chỉ có độ đậm rất mảnh → vẫn chọn được, dùng đúng kiểu font có.

## Phụ thuộc
- F-005, F-008, F-013, F-016 (animation), F-017 (template), F-036 (phụ đề dùng chung bộ style), F-023.
- *(2026-12-17)* F-074 mục 4a/4b (chữ tiêu đề highlight đổi font), F-066 (chữ thumbnail dùng cùng danh sách font), F-073 (gói dự án — font kèm app chỉ ghi tên, font trên máy không đóng gói: Q-F073-6), F-001 (dự án ghi tên font + nguồn), F-006 (đổi font = 1 bước undo), F-075 (kênh điều khiển đặt font bằng tên — tên không có trên máy → lệnh báo lỗi, không tự thay).
- *(2026-12-17)* Phụ đề karaoke của preset highlight (F-036 mục 6a, F-074 mục 4a) dùng thuộc tính chữ của F-015: màu, **bóng lệch 0 có độ mờ** (mục 5 — không viền), font chọn theo mục 2a; màu "từ đang nói" là thuộc tính của track phụ đề F-036, không phải của F-015.
- Bộ font kèm app: `engine/assets/fonts/` (mỗi họ một thư mục kèm `OFL.txt`) — Dev/DevOps đóng gói.

## Câu hỏi mở
- Q-F015-1: Có cần cho người dùng **nhập font riêng** (TTF/OTF) ở MVP? Editor thường dùng font nhận diện riêng của từng creator — đề xuất BA: Should MVP. *(2026-12-17: trên máy tính, cài font vào hệ điều hành rồi chọn ở nhóm "Font trên máy" (2a.2) đã đáp ứng phần lớn nhu cầu. Còn mở: có cần nhập font **vào app** — chủ yếu cho iPhone, nơi người dùng khó cài font hệ thống? Đề xuất BA mới: để v2 nếu iPhone không liệt kê được font người dùng tự cài (Q-F015-8).)* → **Đã chốt 2026-12-17 (theo đề xuất):** nhập font vào app để **v2**, chỉ làm nếu iPhone không liệt kê được font người dùng tự cài (chờ kết quả Q-F015-8).
- ~~Q-F015-2: Chủ dự án có danh sách font tiếng Việt mong muốn (và giấy phép) không?~~ **Đã chốt 2026-12-17:** bộ 16 họ font OFL kèm app (2a.1).
- ~~**Q-F015-6**: ≥ 15 font và nhóm có chân — thêm ≥ 3 họ OFL (đề xuất BA) hay hạ yêu cầu?~~ **Đã chốt 2026-12-17 (theo đề xuất):** thêm **Lora, Merriweather, Playfair Display** (có chân) → **15 họ**, giữ yêu cầu ≥ 15 font, đủ 4 nhóm. Sau đó thêm Texturina (Q-F036-7) → **16 họ**.
- ~~**Q-F015-7**: Có cần dòng nhắc giấy phép khi chọn font trên máy?~~ **Đã chốt 2026-12-17 (theo đề xuất):** **không** cần.
- **Q-F015-8** *(còn mở — Dev)* *(mới 2026-12-17 — chuyển PM → Dev)*: Trên iPhone (và Android sau này) app liệt kê được những font nào: chỉ font hệ thống, hay cả font người dùng cài qua ứng dụng khác? Kết quả quyết định có cần Q-F015-1 (nhập font vào app) sớm hơn không.
- ~~**Q-F015-9**: Font một độ đậm — có làm đậm giả?~~ **Đã chốt 2026-12-17 (theo đề xuất):** **không** làm đậm giả (2a.5).
- Q-F015-3: Có cần tô màu riêng từng từ trong một text (nhấn mạnh từ khoá — phổ biến trong phụ đề highlight)?
- Q-F015-4: Có cần lưu "style của tôi" (preset) để dùng lại giữa các dự án ở MVP?
- Q-F015-5: Nền chữ bao theo từng dòng hay một khối chung? *(2026-12-16: clip mẫu của chủ dự án dùng **theo từng dòng** → bắt buộc có chế độ này (mục 6); có cần thêm chế độ "một khối" hay không vẫn để Designer quyết.)*
