# F-074 Clip con highlight: nút "Autocut highlight" & xuất chọn lọc theo title
Ưu tiên: Should | Giai đoạn: **MVP (M3)** | Nền tảng: **Windows, macOS, iOS** bắt buộc; Android khi có bản Android (phần AI theo Q-33) | Trạng thái: **Ready** *(~~phần chạy nền trên iOS: chờ xác minh kỹ thuật~~ — Đã chốt 2026-12-05: iPhone tạm dừng khi rời app + tự tiếp tục, xem F-023 mục 8a)*

> **Đã chốt 2026-12-05 (yêu cầu mới của chủ dự án, nguyên văn):** "Clip tự thêm có nút nhấn autocut highlight nhé, sẽ tự động chèn text, format, có thể xuất các clip con trong đó theo title, khi xuất có thể list ra để chọn cái nào được xuất, khi xuất thì ở điện thoại có thể chạy ngầm không cần phải ở app".
>
> Diễn giải (PM/BA):
> 1. Đoạn clip người dùng **tự thêm/tự khoanh** (không do bộ quy tắc F-063 đề xuất) có nút **"Autocut highlight"**: app tự lấy câu hỏi/nội dung trong đoạn (từ phụ đề/nhận dạng), tự chèn **chữ tiêu đề** và áp **format highlight** (khung 9:16, bố cục, phụ đề, kiểu chữ… theo hồ sơ creator) giống clip do app đề xuất. Người dùng **không bắt buộc gõ tay** chữ câu hỏi nữa (thay thiết kế "bắt buộc nhập" ở DQ-33), vẫn sửa tay được.
> 2. Một dự án có nhiều **clip con** (HLxx), mỗi clip con có **title**; xuất được từng clip con thành **file riêng**, đặt tên theo title.
> 3. Khi xuất, app **liệt kê clip con để chọn** cái nào xuất (chọn tất/bỏ chọn, thấy trạng thái đã xuất/đã sửa sau khi xuất).
> 4. ~~Trên điện thoại (iOS chính, Android phụ), việc xuất **chạy nền** — rời app vẫn tiếp tục, có thông báo tiến trình/xong.~~ **Đã chốt 2026-12-05 (lần 2, chủ dự án):** **iPhone không xuất ngầm** — rời app thì lô **tạm dừng an toàn**, thông báo nhắc mở app, mở lại **tự tiếp tục** (không xuất lại clip đã xong), trong lúc xuất màn hình không tự khoá; **Android** vẫn xuất ngầm có thông báo tiến trình/xong. Yêu cầu đặt ở **F-023 mục 8a** (áp dụng cho mọi lần xuất, kể cả xuất một dự án), F-074 dùng lại.
>
> **Vì sao tách mã mới F-074 (không nhét vào F-063):** F-063 ở MVP **chỉ có trên máy tính** (Q-20e), còn chủ dự án cần nút Autocut highlight và xuất chọn lọc **cả trên điện thoại** và cho **mọi dự án** (không chỉ dự án do F-063 tạo). Tách mã giúp Designer/Dev/Tester làm một khối dùng chung: F-063 gọi F-074 trong bước duyệt và cho dự án highlight; màn chỉnh sửa thường (mọi nền tảng) cũng gọi F-074. Phần "xuất hàng loạt `<MMDDYYYY>_HLxx`" của F-063 mục 15 nay **do F-074 đảm nhận** (F-063 mục 15 chỉ còn quy tắc riêng của talkshow).
>
> **Cập nhật 2026-12-07 (Đã chốt 2026-12-07 — chủ dự án chốt theo đề xuất):**
> - **Q-F074-1** tên file mặc định `{ngày live}_{HL}_{title}`; ký tự không hợp lệ ở **đầu/cuối** title bị **bỏ** (ở giữa mới thay `_`); title tạm `HLxx` (chưa đặt) tính là **rỗng** để không lặp `_HL06_HL06` (DQ-37) — mục 7.
> - **Q-F074-2** xuất lại clip con "Đã sửa sau khi xuất" lưu bản mới `_v2`, `_v3`…; không ghi đè — mục 7.
> - **Q-F074-3** mã HL **khoá** sau lần xuất đầu — mục 8.
> - **Q-F074-4** Autocut highlight trong dự án không phải 9:16 → **tạo dự án highlight mới** — mục 4.
> - **DQ-36** Autocut trên đoạn chưa là clip con → **tự tạo clip con** rồi chạy, chung **một** bước undo — mục 3.
> - **DQ-34** phím tắt desktop: `Ctrl/⌘+Shift+H` Autocut highlight · `Ctrl/⌘+Shift+N` tạo clip con · `Ctrl/⌘+Shift+E` xuất các clip con — mục 12.
> - iPhone bị hệ điều hành tắt khi lô đang tạm dừng → lần mở sau **hỏi Tiếp tục / Huỷ** (F-023 mục 8a) — mục 11.
> - Trả lời báo cáo Tester (`04-test/bao-cao-ac-cho-ba-2026-12-05.md` mục 3, A8–A22): ghi ở mục 13 "Làm rõ 2026-12-07"; chỗ ghi "đề xuất BA" là BA tự quyết, chủ dự án chưa duyệt riêng.
>
> **Cập nhật 2026-12-17 — yêu cầu chủ dự án:** "Có thể cho phép đổi font có sẵn trên máy, tải thêm 1 số font tiếng Việt nhé" → chữ tiêu đề clip con **đổi được font** (font kèm app hoặc font trên máy — F-015 mục 2a); font mặc định của mẫu "Highlight vàng" là **Baloo 2 ExtraBold** (OFL 1.1, đóng gói trong app); giới hạn 2 dòng vẫn đo theo bề rộng thật với font mới, quá dài chỉ gắn cờ — **mục 4b mới**. Đề xuất BA chưa duyệt riêng: phạm vi áp khi đổi font (Q-F074-7).
>
> **Cập nhật 2026-12-17 (lần 2) — clip mẫu thứ hai `12132026_HL01.mov`, chủ dự án: "mẫu hl có cả phụ đề":** preset "Highlight mặc định" nay **có phụ đề chạy** — 1 dòng, câu 1–3 từ, dưới khung nguồn (y ≈ 1475–1522), chữ trắng không viền + bóng mờ, **từ đang nói tô vàng #FAFF0B** (karaoke theo từ), từ tục "piu" — mục 4 và **mục 4a "Phụ đề chạy"**; quy tắc chung ở F-036 mục 4a, 6a. Câu hỏi: Q-F074-8, Q-F036-4 … 7.
>
> **Mốc M3:** phần Autocut highlight cần F-036 (nhận dạng có mốc từng từ) và hồ sơ creator (F-063) — cùng M3. Phần clip con + xuất chọn lọc (mục 1, 6–9) **không cần AI**; Dev làm sớm hơn được nếu thuận tiện.

## Bối cảnh
- Quy trình talkshow (skill của chủ dự án): mỗi cặp hỏi–đáp thành một clip highlight 9:16 có chữ câu hỏi, xuất thành từng file `<MMDDYYYY>_HLxx`. Bộ quy tắc F-063 đề xuất phần lớn clip, nhưng chủ dự án **thường tự thêm clip** mà bộ quy tắc bỏ sót, hoặc tự khoanh một đoạn bất kỳ trong dự án thường. Hiện các clip tự thêm phải gõ tay chữ câu hỏi và tự chỉnh format — tốn công, dễ lệch kiểu so với clip app đề xuất.
- Chủ dự án sửa nhiều sau khi dựng (buổi 11272026 mở lại ~25/36 clip) → cần **xuất lại có chọn lọc** (chỉ clip mới/đã sửa), không xuất lại cả lô.
- Xuất cả lô trên điện thoại lâu (nhiều clip × 1–3 phút) → người dùng muốn rời app làm việc khác. *(Đã chốt 2026-12-05: trên iPhone chấp nhận giữ app mở; rời app thì tạm dừng và tự tiếp tục khi quay lại — Q-F074-5.)*

## Thuật ngữ
- **Clip con:** một **khoảng liên tục trên timeline** của dự án được đánh dấu là một đầu ra riêng; có **mã HL**, **title**, trạng thái xuất. Một dự án có 0..n clip con. Clip con là **đánh dấu** trên timeline, không phải dự án riêng.
- **Mã HL:** `HLxx` (xx hai chữ số, từ 01; ≥ 100 clip thì ba chữ số). Dùng trong tên file theo mẫu (mục 7).
- **Title (tiêu đề clip con):** chuỗi chữ đặt tên clip con, dùng để hiển thị trong danh sách và đặt tên file. Mặc định = **chữ tiêu đề** (chữ câu hỏi) của clip con nếu có.
- **Chữ tiêu đề:** lớp chữ F-015 hiển thị **xuyên suốt** clip con (với talkshow là chữ câu hỏi — F-063 mục 10).
- **Format highlight:** bộ thiết lập áp cho clip con: canvas/tỉ lệ, bố cục khung nguồn (crop F-013 hoặc preset F-064), mẫu chữ tiêu đề (font, cỡ, hiệu ứng, vị trí), phụ đề chạy bật/tắt và style (F-036), kiểu xử lý từ tục (F-051 mục 4c). Nguồn: **hồ sơ creator** gắn với dự án (F-063); không có hồ sơ → **preset "Highlight mặc định"** của app (mục 4).
- **Clip tự thêm:** clip con / đề xuất do người dùng tạo tay, không do bộ quy tắc F-063 đề xuất.

## User stories
- Là editor talkshow, tôi muốn khoanh một đoạn bộ quy tắc bỏ sót rồi bấm một nút để app tự chèn chữ câu hỏi và áp đúng format highlight, để không phải gõ tay và chỉnh kiểu từng clip.
- Là editor trên điện thoại, tôi muốn bấm "Autocut highlight" trên đoạn đã chọn trong dự án (dùng phụ đề đã có), để làm nhanh một highlight khi không ngồi máy tính.
- Là editor, tôi muốn một dự án có nhiều clip con, mỗi cái có title, và xuất mỗi clip con thành một file đặt tên theo title.
- Là editor, tôi muốn khi xuất thấy danh sách clip con, chọn cái nào xuất, biết cái nào đã xuất/đã sửa sau khi xuất, để chỉ xuất lại phần cần.
- ~~Là editor trên iPhone, tôi muốn bấm xuất rồi rời app, nhận thông báo khi xong, để không phải giữ màn hình mở.~~ *(Thay 2026-12-05)* Là editor trên iPhone, tôi muốn nếu lỡ rời app giữa lúc xuất lô thì lô tạm dừng an toàn, có thông báo nhắc, và tự chạy tiếp khi tôi mở lại app, không mất các clip đã xuất xong.
- Là editor trên Android, tôi muốn bấm xuất rồi rời app, nhận thông báo khi xong.

## Acceptance criteria (Given/When/Then)
1. **Tạo clip con**
   - Given dự án đang mở (mọi nền tảng), When người dùng chọn một khoảng trên timeline (điểm vào/ra, hoặc chọn một/nhiều clip liền nhau) và chọn "tạo clip con", Then app tạo clip con phủ đúng khoảng đó (chính xác tới khung), gán mã HL kế tiếp (mục 8) và title tạm `HLxx`.
   - Given dự án do F-063 tạo (mục 13a), Then **mỗi clip highlight là một clip con**; title = chữ câu hỏi đã duyệt.
   - Given trong bước duyệt F-063 (máy tính) người dùng **thêm clip thủ công**, Then clip đó là clip tự thêm; khi tạo dự án nó thành clip con như mọi clip khác.
   - Clip con dài **≥ 1 giây**; hai clip con **không chồng nhau** trên timeline (đề xuất BA); tối đa **200** clip con/dự án (đề xuất BA).
   - **Ranh giới đi theo nội dung:** Given người dùng trim/chèn/xoá/đổi tốc độ clip trong hoặc trước clip con, Then ranh giới clip con dời theo nội dung (không bám vào thời điểm cố định); xoá toàn bộ nội dung trong clip con → clip con bị xoá (undo được — F-006).
   - Người dùng đổi tên (title), đổi ranh giới, xoá clip con; mọi thao tác undo/redo được.
2. **Nút "Autocut highlight" — phạm vi và nơi có**
   - Có trên: (a) **bước duyệt của F-063** (máy tính) cho đề xuất tự thêm; (b) **màn chỉnh sửa thường** cho clip con hoặc khoảng đang chọn — trên **Windows, macOS, iOS** (bắt buộc) và Android (khi có bản Android, phần AI theo mục 5).
   - Dùng được cho clip do app đề xuất (để áp lại format/chữ) và clip tự thêm; trọng tâm là clip tự thêm.
   - Given chọn **nhiều** clip con, When bấm Autocut highlight, Then chạy lần lượt cho từng clip, có tiến độ "i/n", huỷ được (clip đã xong giữ kết quả) — **Should**.
3. **Autocut highlight — làm gì** (Given một clip con/khoảng đã chọn, When bấm Autocut highlight)
   - **(0) Đoạn chưa là clip con** *(Đã chốt 2026-12-07 — DQ-36)*: Given người dùng chọn một khoảng/clip chưa thuộc clip con nào, When bấm Autocut highlight, Then app **tự tạo clip con** phủ đúng khoảng đó (mã HL kế tiếp theo mục 8, title tạm `HLxx`) rồi chạy (a)–(j); việc tạo clip con và toàn bộ thay đổi của Autocut là **một** bước undo — undo một lần thì clip con biến mất và mọi thứ trở về như trước khi bấm. Thao tác "tạo clip con" riêng (không AI — mục 1) vẫn có song song. Khoảng chọn chồng một phần lên clip con có sẵn → không tự tạo, báo "Khoảng chọn chồng lên clip con <HLxx>" (đề xuất BA, giữ quy tắc không chồng ở mục 1).
   - **(a) Lấy lời nói:** dùng phụ đề/kết quả nhận dạng có mốc từng từ **đã có** cho khoảng đó (F-036, gồm bộ đệm F-036 mục 12). Chưa có → chạy nhận dạng **chỉ cho khoảng đó** (± 5 giây quanh mép) theo mục 5.
   - **(b) Tìm câu hỏi/nội dung chính:** áp dấu hiệu câu hỏi của F-063 mục 4 (từ khoá trong hồ sơ creator, câu sau dòng TTS donate) trong khoảng; bỏ lời gọi/đệm (F-063 mục 5). Không thấy câu hỏi → lấy **câu nói có nghĩa đầu tiên** trong khoảng (bỏ đệm, bỏ câu ảo giác F-036 mục 13) và gắn cờ **"Không thấy câu hỏi — kiểm tra chữ"**.
   - **(c) Chèn chữ tiêu đề:** rút gọn theo F-063 mục 10 — **chỉ bỏ bớt từ**, đổi dấu câu/chữ hoa; 1–2 dòng, mỗi dòng **vừa bề rộng dải tối đa 972 px ở 78 px** (khoảng 26–28 ký tự/dòng — đo theo bề rộng thật, không đếm ký tự; ~~≤ 35 ký tự~~ bỏ 2026-12-16 theo Designer, design-system mục 13); xuống dòng ở ranh giới từ theo cách tách dòng cân ở **mục 4a** (câu quá dài: **luôn tối đa 2 dòng, cỡ cố định**, chỉ gắn cờ — Đã chốt 2026-12-16, Q-F074-6); sửa tên riêng theo từ điển hồ sơ creator (F-036 mục 14); che từ tục theo F-036 mục 7; Unicode NFC. Chữ là **một lớp chữ F-015 xuyên suốt** clip con (kể cả qua chỗ nối đoạn bỏ).
   - **(d) Áp format highlight** (mục 4): canvas, bố cục khung nguồn, mẫu chữ, phụ đề chạy bật/tắt theo hồ sơ.
   - **(e) Đặt title** clip con = chữ tiêu đề (gộp các dòng bằng một dấu cách) nếu title đang là title tạm `HLxx` hoặc do Autocut đặt trước đó; title người dùng đã sửa tay **không** bị đổi.
   - **(f) Nắn mép không cắt chữ** (tuỳ chọn, **mặc định bật** — đề xuất BA): mỗi mép clip con được dời **tối đa ± 1,0 giây** theo quy tắc F-063 mục 5 (mép đầu trước chữ đầu 0,3–0,5 s, mép cuối sau chữ cuối 0,5–1,5 s, bám điểm trũng năng lượng ± 0,15 s) để không nghe một phần âm tiết; nếu cần dời > 1,0 s thì **không dời**, gắn cờ "Mép có thể cắt chữ — kiểm tra". App hiện rõ mép nào đã dời và bao nhiêu giây. Tắt tuỳ chọn → giữ nguyên mép người dùng.
   - **(g) Từ tục:** chạy quét F-053 cho khoảng clip con (nếu F-053 có trên nền tảng đó) và đưa vào **bước duyệt** — **không tự áp dụng**; vùng khi áp dụng theo preset từ tục của creator (F-051 mục 4c).
   - **(h) Một bước undo:** toàn bộ thay đổi của một lần Autocut highlight trên một clip con là **một** bước undo (F-006).
   - **(i) Đã có chữ sửa tay:** Given clip con đã có chữ tiêu đề người dùng sửa tay, When bấm Autocut highlight, Then app hỏi "Giữ chữ đã sửa" (mặc định) / "Thay bằng chữ tự động"; format vẫn áp.
   - **(j) Kết quả:** sau khi chạy, app hiện tóm tắt: chữ đã chèn, cờ (không thấy câu hỏi / mép), số chỗ từ tục cần duyệt. Người dùng sửa tay mọi thứ như clip thường.
4. **Format highlight áp dụng**
   - Có hồ sơ creator gắn với dự án → dùng hồ sơ (F-063 thuật ngữ "Hồ sơ creator", mục 10, 11, 12).
   - Không có hồ sơ → preset **"Highlight mặc định"** (~~đề xuất BA, theo skill; chữ tiêu đề theo mẫu chữ mặc định của app~~ → **Đã chốt 2026-12-16 từ clip highlight mẫu do chủ dự án tự làm** — chi tiết **mục 4a**): canvas **9:16 1080×1920, 30 fps, nền đen**; khung nguồn 16:9 **vừa bề ngang, đặt giữa theo chiều dọc**; chữ tiêu đề theo **mẫu chữ "Highlight mặc định"** (mục 4a); ~~**không** phụ đề chạy~~ **có phụ đề chạy kiểu karaoke, câu 1–3 từ, nằm dưới khung nguồn** (*cập nhật 2026-12-17 — clip mẫu thứ hai `12132026_HL01.mov`, "mẫu hl có cả phụ đề"*; chi tiết mục 4a "Phụ đề chạy"); từ tục kiểu mặc định chung "piu". Hồ sơ creator talkshow mẫu (F-063) cũng dùng bố cục + mẫu chữ này làm mặc định.
   - **Dự án không phải 9:16** (ví dụ dự án 16:9 thường — ~~đề xuất BA~~ **Đã chốt 2026-12-07, Q-F074-4**): Given dự án có tỉ lệ khác tỉ lệ của format, When bấm Autocut highlight, Then app **không** tự đổi tỉ lệ của dự án đang mở; app đề nghị **tạo dự án highlight mới** (tỉ lệ theo format) chứa nội dung của khoảng đã chọn làm clip con và áp Autocut ở đó; người dùng huỷ được. Dự án mới gắn cùng creator với dự án gốc, tên mặc định `<tên dự án gốc> Highlight` (trùng → thêm ` (2)`…), dự án gốc **không** thay đổi; không có lựa chọn "thêm vào dự án highlight có sẵn" ở MVP (đề xuất BA).
   - Given dự án đã có format highlight và có nhiều clip con, Then mọi clip con sau Autocut có **cùng** mẫu chữ/bố cục như clip do F-063 đề xuất trong cùng dự án (Tester so thông số lớp chữ: font, cỡ, vị trí, hiệu ứng — phải trùng).
4a. **Preset "Highlight mặc định" — bố cục và mẫu chữ** *(Đã chốt 2026-12-16 — chủ dự án gửi clip highlight tự làm trước đây "clip hl a làm trước đó như này nhé" (`Talkshow11092026_01.mov`, 64 s); PM đo trên khung 1080×1920 tại giây 25. Số đo ghi "≈" là đo từ clip mẫu, dung sai Tester ± 8 px; số ghi "đề xuất BA" là BA tự đặt khi clip mẫu không đo được)*
   - **Canvas:** 1080×1920, 30 fps, **nền đen** (#000000).
   - **Khung nguồn 16:9:** vừa bề ngang canvas (1080 × ≈ 607 px — tức `fit` theo chiều ngang, không crop, không phóng thêm), **căn giữa theo chiều dọc** (cạnh trên y ≈ 656, cạnh dưới y ≈ 1263). Nguồn không phải 16:9 → vẫn vừa bề ngang, căn giữa dọc (đề xuất BA).
   - **Chữ tiêu đề — vị trí:** **đứng yên suốt clip con** (không animation, không đổi vị trí), các dòng **căn giữa ngang**; khối chữ nằm **ngay trên khung nguồn**: **đáy khối chữ (mép dưới dải nền dòng cuối) cách cạnh trên khung nguồn ≈ 42 px** (y ≈ 614 khi khung nguồn ở y ≈ 656). Khối chữ **neo theo đáy** — thêm dòng thì khối mọc **lên trên**, đáy giữ nguyên. Mẫu 2 dòng: đỉnh khối y ≈ 410.
   - **Chữ tiêu đề — kiểu:**
     - Font: **kiểu tròn, đậm, dạng tiêu đề** (rounded bold display), hiển thị **đủ dấu tiếng Việt**; font cụ thể do Designer chọn trong bộ font tích hợp của app (F-015 — font phải có giấy phép dùng nội bộ và đóng gói được). Font gốc trong clip mẫu là font của một app edit video khác — **không** lấy file font từ app đó; ~~Designer đang tìm bản gốc có giấy phép hợp lệ hoặc font OFL tương tự (Q-04b — đang xử lý 2026-12-16)~~. *(Cập nhật 2026-12-17: Designer đã chọn **Baloo 2 ExtraBold** (SIL OFL 1.1, nguồn `google/fonts`) làm font mặc định của mẫu "Highlight vàng" `hl_yellow_v1`, dự phòng Nunito — design-system mục 13; font đã có trong bộ font kèm app (F-015 mục 2a.1). Người dùng đổi được font — mục 4b.)*
     - Cỡ chữ **cố định 78 px** (theo canvas 1080 px; đo mẫu ≈ 75–80 px) — **không tự giảm cỡ** (Đã chốt 2026-12-16, Q-F074-6).
     - Màu chữ **trắng** (#FFFFFF); **viền đen dày** (đề xuất BA 6–8 px — Designer chốt bằng so mẫu); **bóng đổ đen lệch xuống-phải** (độ lệch và độ mờ: Designer chốt bằng so mẫu).
     - **Nền mỗi dòng là một dải màu vàng #F9D308 dạng nét cọ, mép răng cưa** (không phải hình chữ nhật bo góc); **mỗi dòng một dải riêng**, dải **ôm theo bề rộng dòng chữ** (dòng ngắn → dải ngắn) + lề ngang như mẫu; cao ≈ **100 px** mỗi dải; các dải xếp sát nhau theo chiều dọc như mẫu (2 dải chiếm y ≈ 410–614). Mẫu: dòng 1 dải x ≈ 72–1003, dòng 2 dải x ≈ 284–791. Mép răng cưa có thể dùng một (vài) hình mẫu cố định — không bắt buộc ngẫu nhiên (đề xuất BA).
   - **Tự xuống dòng khi câu dài** *(giới hạn dòng **Đã chốt 2026-12-16 — Q-F074-6**; bề rộng 972 px theo Designer 2026-12-16 (design-system mục 13); cách tách dòng là đề xuất BA)*:
     - **Bề rộng dòng:** mỗi dải nền (kể cả mép răng cưa) rộng tối đa **972 px** ở cỡ 78 px, căn giữa (x ≈ 54 … 1026; mẫu dài nhất 931 px) — khoảng **26–28 ký tự/dòng** (mẫu: "Anh chúc mừng sinh nhật em" = 26 ký tự vừa một dòng). Giới hạn đo theo **bề rộng hiển thị thật** của dòng, không theo số ký tự (design-system mục 13); ~~≤ 35 ký tự/dòng~~ bỏ 2026-12-16.
     - **Luôn tối đa 2 dòng, cỡ chữ cố định 78 px** (như mẫu và skill: 1–2 dòng). Câu vừa 1 dòng trong vùng an toàn thì để **1 dòng**.
     - Câu **không vừa 2 dòng** (một dòng nào đó rộng hơn 972 px ở 78 px — đo bề rộng thật) → app **không** giảm cỡ, **không** thêm dòng thứ 3, **không** tự cắt chữ: vẫn chia 2 dòng theo cách cân nhất (bỏ qua ràng buộc 972 px — chữ có thể tràn ra ngoài bề rộng dải tối đa) và gắn cờ **"Chữ tiêu đề dài — nên rút gọn"** để người dùng tự sửa. Cờ hiện ở clip con và trong danh sách xuất (mục 9); không chặn xuất.
     - **Cách tách dòng (cân):** chỉ ngắt ở **ranh giới từ** (không tách giữa một từ/âm tiết, không để dấu câu đứng đầu dòng). Chỉ xét các cách ngắt mà **mọi dòng** rộng ≤ 972 px ở 78 px (đo bề rộng thật). Thứ tự ưu tiên: (1) có **dấu câu** (",", ".", "?", "!", ":") nằm trong khoảng 35–75% độ dài câu → ngắt sau dấu câu gần giữa nhất; (2) không có → chọn điểm ngắt làm **chênh lệch bề rộng các dòng nhỏ nhất**, khi hai cách gần bằng nhau (chênh ≤ 10%) thì chọn cách cho **dòng trên dài hơn hoặc bằng dòng dưới** (dạng "tam giác ngược" như mẫu); (3) tránh để **một từ đứng riêng** ở dòng cuối (dòng cuối ≥ 2 từ) khi có cách ngắt khác thoả (1)–(2).
     - Người dùng sửa tay vị trí xuống dòng (chèn ngắt dòng trong ô chữ) thì giữ đúng cách ngắt của người dùng; quy tắc tự tách chỉ áp cho chữ do Autocut tạo hoặc khi người dùng chọn "Tự xuống dòng lại".
   - **Phụ đề chạy** *(bổ sung 2026-12-17 — chủ dự án gửi clip mẫu thứ hai `12132026_HL01.mov`: "mẫu hl có cả phụ đề"; PM đo trên khung 1080×1920; số "≈" dung sai Tester ± 8 px; chỗ ghi "đề xuất BA" chưa duyệt riêng)*
     - **Nội dung:** phụ đề tự động tiếng Việt (F-036) của lời nói trong clip con, chế độ chia **"Câu ngắn theo từ"** (F-036 mục 4a): mỗi câu **1–3 từ** (thường 3), **1 dòng**, thay câu mới liên tục theo lời nói; khoảng lặng/đoạn không có lời → **không hiện gì**.
     - **Vị trí:** căn giữa ngang; **dưới khung nguồn**, cố định cho mọi câu: dòng chữ chiếm y ≈ **1475–1522** (cao dòng ≈ 47 px), tức đáy chữ cách cạnh dưới khung nguồn (y ≈ 1263) khoảng **210–260 px**. Neo theo đường giữa dòng (đề xuất BA) — câu dài/ngắn không làm chữ nhảy lên xuống.
     - **Cỡ chữ:** ≈ **52–56 px** trên canvas 1080 (đề xuất BA mặc định **54 px**; Designer chốt bằng so mẫu); cố định, không tự co.
     - **Kiểu karaoke theo từ** (F-036 mục 6a, bật mặc định trong preset): chữ **trắng #FFFFFF**, **từ đang được nói tô vàng #FAFF0B** (gần #FFFF00), vàng chạy lần lượt từng từ theo mốc phát âm (thường ~0,13–0,3 s/từ); chỉ một từ vàng tại một thời điểm.
     - **Hiệu ứng:** **không viền**; chỉ có **bóng mờ tối nhẹ quanh chữ** (bóng lệch 0, có độ mờ — giá trị Designer chốt bằng so mẫu; F-015 mục 5); không có nền chữ.
     - **Font:** clip mẫu dùng font trang trí (nét kiểu uncial/gothic mềm) của một app khác → **không lấy**; Designer đề xuất font OFL tương tự có đủ dấu tiếng Việt để đóng gói kèm app (Q-F036-7); người dùng **đổi được font** như chữ tiêu đề (F-015 mục 2a, mục 4b ở dưới — áp cho track phụ đề).
     - **Bề rộng:** câu rộng hơn **972 px** (đo bề rộng thật) → tự chia thành câu ít từ hơn, **không xuống dòng**, không co chữ (F-036 mục 4a — đề xuất BA, Q-F036-6).
     - **Từ tục:** theo F-036 mục 7 — mỗi âm tiết tục thành "piu", vẫn tô vàng theo mốc âm tiết.
     - **Autocut highlight (mục 3):** bước (d) tạo phụ đề cho khoảng clip con từ kết quả nhận dạng bước (a) (không nhận dạng lại), áp style preset; chung **một** bước undo với Autocut. Khoảng clip con đã có phụ đề người dùng sửa tay → hỏi "Giữ phụ đề đã sửa" (mặc định) / "Tạo lại", giống (i). Nền tảng không có F-036 (Android — mục 5) → không có phụ đề, báo rõ.
     - **Người dùng chỉnh:** sửa chữ, tách/gộp câu, kéo mép câu, kéo mốc từng từ (Should), đổi số từ tối đa, đổi màu, đổi font, kéo vị trí — theo F-036 mục 4a, 5, 6, 6a; **tắt karaoke** (chữ trắng toàn bộ) hoặc **tắt hẳn phụ đề** cho dự án (đề xuất BA: tắt/bật áp cho cả track phụ đề của dự án; tắt không xoá dữ liệu phụ đề). Mọi thao tác undo được; thay đổi phụ đề trong khoảng clip con làm clip "Đã sửa sau khi xuất" (mục 9).
     - **Acceptance criteria (cho Tester):**
       - Given dự án không có hồ sơ creator, nguồn 16:9 có lời nói, When Autocut highlight, Then khung xuất có phụ đề 1 dòng, căn giữa ngang, dòng chữ trong y ≈ 1475–1522 (± 8 px), mỗi câu ≤ 3 từ, chữ trắng không viền có bóng mờ tối, đồng thời vẫn có chữ tiêu đề trên khung nguồn như trên.
       - Given lời nói có khoảng lặng 1,0 s, Then trong khoảng lặng không có chữ phụ đề nào (chữ tiêu đề vẫn hiện).
       - Given câu "em mình chơi" có mốc từ, Then tại mỗi thời điểm chỉ từ đang nói có màu #FAFF0B (ΔE2000 ≤ 3), các từ khác #FFFFFF; thời điểm đổi màu lệch ≤ 1 khung so với mốc từ (30 fps).
       - Given người dùng tắt karaoke, Then mọi chữ phụ đề trắng; vị trí và cách chia câu giữ nguyên.
       - Given người dùng tắt phụ đề của dự án, Then file xuất không có phụ đề; bật lại → phụ đề trở lại nguyên như trước.
       - Given câu có từ tục đã tắt tiếng, Then phụ đề hiện "piu" theo số âm tiết, tô vàng lần lượt.
       - Given người dùng sửa chữ một câu và kéo mép câu, Then preview cập nhật ≤ 200 ms, xuất ra đúng chữ/thời gian đã sửa, 1 bước undo mỗi thao tác.
       - Given so khung xuất với clip mẫu `12132026_HL01.mov` tại cùng thời điểm (cùng nguồn, cùng chữ), Then vị trí dòng phụ đề lệch ≤ 8 px; chủ dự án xác nhận "giống mẫu" về cỡ, màu, bóng, nhịp tô vàng (nghiệm thu cảm quan — một lần cho preset; font theo Q-F036-7).
   - **Acceptance criteria (cho Tester):**
     - Given dự án không có hồ sơ creator, nguồn 16:9 1920×1080, When Autocut highlight một khoảng, Then khung xuất 1080×1920 có: nền đen ngoài khung nguồn; khung nguồn x = 0–1080, y ≈ 656–1263 (± 8 px); khối chữ căn giữa ngang, đáy cách cạnh trên khung nguồn 42 ± 8 px; chữ trắng viền đen, có bóng đổ xuống-phải; mỗi dòng có dải nền #F9D308 (ΔE2000 ≤ 3 — PRD NFR-12) riêng, mép răng cưa, ôm theo dòng; chữ giữ nguyên vị trí từ khung đầu tới khung cuối của clip con.
     - Given chữ tiêu đề "Anh chúc mừng sinh nhật em" (26 ký tự), Then hiển thị **1 dòng**, dải nền ≤ 972 px, không cờ.
     - Given câu tiêu đề vừa 2 dòng (mỗi dòng ≤ 972 px ở 78 px), Then chia 2 dòng theo quy tắc tách cân ở trên; mỗi dải nền ≤ 972 px, căn giữa; không cờ.
     - Given câu tiêu đề "AI phát triển quá nhanh, học lên Thạc sĩ, Tiến sĩ có còn ổn không?" (66 ký tự — ví dụ cũ của F-063 mục 10, vượt 2 dòng ở 78 px), Then vẫn **2 dòng**, cỡ 78 px, không mất ký tự, có cờ "Chữ tiêu đề dài — nên rút gọn".
     - Given câu có dấu phẩy ở vị trí < 35% độ dài câu (ví dụ "Anh ơi, em nên học gì để sau này làm streamer?"), Then **không** ngắt tại dấu phẩy đó; ngắt cân theo bề rộng ở ranh giới từ.
     - Given câu tiêu đề không vừa 2 dòng ở 78 px (ví dụ 90 ký tự), Then chữ vẫn **2 dòng**, cỡ **78 px**, không mất ký tự nào, đáy khối vẫn cách khung nguồn 42 ± 8 px, clip con có cờ "Chữ tiêu đề dài — nên rút gọn"; xuất vẫn chạy được.
     - Given so khung xuất tại cùng thời điểm với clip mẫu `Talkshow11092026_01.mov` (cùng nguồn và cùng chữ), Then vị trí khung nguồn, khối chữ, dải nền lệch ≤ 8 px; người xem (chủ dự án) xác nhận "giống mẫu" về font, viền, bóng, mép dải (nghiệm thu cảm quan — một lần cho preset).
     - *(2026-12-17)* Given máy mới cài app, không mạng, không có hồ sơ creator, When Autocut highlight, Then chữ tiêu đề dùng **Baloo 2 ExtraBold** kèm app trên cả Windows, macOS, iOS (không phụ thuộc font của hệ điều hành).
4b. **Đổi font chữ tiêu đề** *(bổ sung 2026-12-17 — yêu cầu chủ dự án; các điểm ghi "đề xuất BA" chưa duyệt riêng)*
   - **Chọn font:** chữ tiêu đề là lớp chữ F-015 nên đổi được font theo **F-015 mục 2a**: font kèm app (12 họ, OFL 1.1) hoặc font trên máy (Windows, macOS; iOS/Android: font hệ thống nếu nền tảng cho phép liệt kê). Danh sách có xem trước bằng chữ tiếng Việt có dấu (2a.3); font thiếu chữ có dấu có cờ "Thiếu dấu tiếng Việt", vẫn chọn được kèm cảnh báo (2a.4); font nhiều độ đậm cho chọn độ đậm (2a.5). Đổi font là **1 bước undo**.
   - **Giữ phần còn lại của mẫu:** đổi font **không** đổi cỡ (vẫn **78 px** trừ khi người dùng tự đổi cỡ), màu, viền, bóng, màu/kiểu dải nền vàng, vị trí neo đáy (đáy khối cách khung nguồn 42 ± 8 px). Dải nền mỗi dòng ôm theo bề rộng thật của dòng ở font mới.
   - **Giới hạn 2 dòng đo theo bề rộng thật:** Given đổi font, Then app đo lại **bề rộng hiển thị thật** của từng dòng bằng font mới (không đếm ký tự) với cùng ngưỡng **972 px ở cỡ đang dùng**, ≤ 200 ms trên preview:
     - chữ do Autocut tạo (người dùng chưa tự ngắt dòng) → **tách dòng lại** theo quy tắc tách cân ở mục 4a;
     - chữ người dùng đã tự ngắt dòng → **giữ** cách ngắt của người dùng, chỉ tính lại cờ;
     - vẫn **tối đa 2 dòng**; dòng nào > 972 px → **không** tự co chữ, **không** thêm dòng 3, **không** cắt chữ; gắn cờ **"Chữ tiêu đề dài — nên rút gọn"** (hiện ở clip con và danh sách xuất — mục 9);
     - font mới hẹp hơn làm câu vừa lại → cờ **tự gỡ**.
   - **Acceptance criteria (cho Tester):**
     - Given chữ tiêu đề "Anh chúc mừng sinh nhật em" ở Baloo 2 ExtraBold 78 px (1 dòng, không cờ), When đổi sang **Anton** (chữ hẹp), Then vẫn 1 dòng, không cờ, cỡ 78 px, đáy khối cách khung nguồn 42 ± 8 px; dải nền ngắn lại theo dòng.
     - Given cùng chữ đó, When đổi sang một font rộng hơn làm dòng > 972 px ở 78 px, Then chữ được tách thành 2 dòng theo quy tắc tách cân (nếu cả 2 dòng ≤ 972 px) và không cờ; nếu không tách được thành 2 dòng ≤ 972 px thì vẫn 2 dòng, cỡ 78 px, đủ ký tự, có cờ "Chữ tiêu đề dài — nên rút gọn".
     - Given chữ tiêu đề có cờ "dài" ở Baloo 2, When đổi sang font hẹp hơn mà cả 2 dòng ≤ 972 px, Then cờ biến mất trong danh sách xuất.
     - Given người dùng đã tự ngắt dòng "Anh chúc mừng / sinh nhật em", When đổi font, Then giữ nguyên 2 dòng như người dùng ngắt.
     - Given đổi font của lớp chữ tiêu đề trong clip con có trạng thái "Đã xuất", Then clip con chuyển "Đã sửa sau khi xuất" (mục 9 — chữ là thay đổi hình).
     - Given chọn font trên máy có cờ "Thiếu dấu tiếng Việt" cho chữ "Mẹ ơi, đặt gì ăn tối?", Then app cảnh báo trước khi áp (F-015 2a.4); Vẫn dùng → ký tự thiếu hiện bằng font dự phòng, không ô vuông, lớp chữ và dòng clip con trong danh sách xuất có cờ "Font thiếu dấu tiếng Việt" (không chặn xuất).
   - **Phạm vi áp khi đổi font** *(đề xuất BA — Q-F074-7)*: đổi font trên chữ tiêu đề của **một** clip con chỉ áp cho clip con đó; có thao tác **"Áp font này cho mọi chữ tiêu đề clip con trong dự án"** (1 bước undo — dùng sao chép style F-015 mục 8 nhưng chỉ đổi font + độ đậm). Muốn mọi lần Autocut sau dùng font mới → đặt font trong **mẫu chữ của hồ sơ creator** (F-063); dự án không có hồ sơ → lần Autocut sau dùng lại font của mẫu mặc định (Baloo 2), trừ khi chọn "áp cho mọi chữ tiêu đề" — khi đó các clip con tạo sau trong **cùng dự án** cũng dùng font đó (đề xuất BA). Quy tắc "mọi clip con cùng mẫu chữ" ở mục 4 hiểu là: cùng mẫu **tại thời điểm Autocut**, người dùng sửa tay sau đó được phép khác nhau.
   - **Mở trên máy thiếu font** (máy khác, gói F-073, iPhone không có font máy tính): theo **F-015 mục 2a.7** — chữ tiêu đề hiển thị bằng **font mặc định của mẫu** (Baloo 2 ExtraBold cho `hl_yellow_v1`; mẫu của hồ sơ creator → font mặc định của mẫu đó), báo rõ một lần khi mở dự án, **không** sửa dữ liệu dự án và không làm hỏng dự án. Cờ "dài" và cách tách dòng tự động **tính lại theo font đang hiển thị**. Clip con bị ảnh hưởng hiện cờ **"Font thay thế"** trong danh sách xuất (mục 9); trạng thái xuất **không** bị đổi chỉ vì mở trên máy thiếu font (đề xuất BA). Xuất khi còn font thay thế → cảnh báo trước (F-015 2a.7), không chặn.
5. **Nền tảng và giới hạn AI**
   - **Máy tính (Windows, macOS):** đầy đủ mục 3 (a)–(j), kể cả trong bước duyệt F-063.
   - **iOS (bắt buộc):** đầy đủ mục 3. Dùng phụ đề/nhận dạng đã có trong dự án (ví dụ dự án mở từ gói F-073 đã mang phụ đề); chưa có → chạy nhận dạng **chỉ cho khoảng clip con** theo F-036 trên iPhone. **Không** chạy phân tích cả buổi live/bộ quy tắc F-063 (vẫn chỉ có trên máy tính — Q-20e).
   - **Android (phụ):** nếu bản Android không có F-036 (Q-33) → Autocut highlight **chỉ dùng phụ đề đã có** trong dự án; không có phụ đề → vẫn áp format (mục 3d) và chèn **khung chữ trống** có cờ "Chưa có chữ tiêu đề", báo rõ "Nhận dạng giọng nói chưa hỗ trợ trên Android".
   - Clip con dài > **10 phút**: Autocut highlight vẫn chạy nhưng cảnh báo thời gian trước khi chạy (đề xuất BA).
6. **Hiệu năng Autocut highlight** (đề xuất BA; desktop tham chiếu = i5-1135G7 và MacBook Pro M1; mobile tham chiếu = iPhone 15 Pro Max bắt buộc, S20 FE mục tiêu mềm — PRD 6.1)
   - Clip con ≤ 3 phút **đã có** nhận dạng: xong ≤ **3 giây** desktop, ≤ **5 giây** mobile (không tính quét F-053).
   - Clip con ≤ 3 phút **chưa có** nhận dạng: thời gian nhận dạng theo chỉ tiêu F-036 cho độ dài tương ứng **+ ≤ 5 giây**; có tiến độ và huỷ được (huỷ → clip con không đổi).
   - Offline, không gửi dữ liệu lên máy chủ (NFR-05, NFR-06).
7. **Tên file theo title**
   - Mỗi clip con xuất thành **một file MP4** (định dạng F-023 mục 2). Tên file theo **mẫu tên file**, biến dùng được: `{ngày live}` (MMDDYYYY, giờ VN — F-062 mục 6; không có thì ngày tạo dự án), `{HL}` (mã HLxx), `{title}`, `{tên dự án}`.
   - Mẫu mặc định (~~đề xuất BA~~ **Đã chốt 2026-12-07 — Q-F074-1**): `{ngày live}_{HL}_{title}`, ví dụ `11282026_HL05_AI phát triển quá nhanh, học lên Thạc sĩ, Tiến sĩ có còn ổn không.mp4`. Hồ sơ creator đặt mẫu riêng được (ví dụ hồ sơ talkshow mẫu giữ đúng skill: `{ngày live}_{HL}`).
   - Phần `{title}` trong tên file *(sửa 2026-12-07 — Đã chốt, DQ-37)*, xử lý theo thứ tự:
     1. Xuống dòng thành dấu cách; chuẩn hoá Unicode NFC; gộp nhiều khoảng trắng liền nhau thành một.
     2. **Bỏ** mọi ký tự không hợp lệ (danh sách ở mục 13, A12a) và khoảng trắng ở **đầu và cuối** title (ví dụ title kết thúc bằng "?" → bỏ dấu "?").
     3. Ký tự không hợp lệ **ở giữa** title được thay bằng `_` (giống F-073 mục 1).
     4. Cắt còn **≤ 80 ký tự** (đếm theo grapheme sau NFC) ở ranh giới từ; không có ranh giới từ trong 80 ký tự đầu → cắt cứng ở 80 (mục 13, A13). Sau khi cắt, lặp lại bước 2 cho phần cuối.
     - Ví dụ: title "Lương tháng bao nhiêu thì nên cưới vợ?" → `11282026_HL07_Lương tháng bao nhiêu thì nên cưới vợ.mp4`; bản `_v2` → `11282026_HL07_Lương tháng bao nhiêu thì nên cưới vợ_v2.mp4`.
   - **Title rỗng** — gồm: title rỗng, chỉ có khoảng trắng/ký tự không hợp lệ, hoặc vẫn là **title tạm `HLxx`** chưa được đặt (Autocut chưa chạy, người dùng chưa sửa): biến `{title}` coi là rỗng; khi một biến rỗng, app bỏ luôn **một** ký tự phân cách (`_`, `-`, dấu cách) đứng **ngay trước** biến đó (nếu biến ở đầu mẫu thì bỏ phân cách đứng ngay sau). Ví dụ mẫu mặc định với clip HL06 chưa có title → `11282026_HL06.mp4` (không phải `11282026_HL06_HL06.mp4` hay `11282026_HL06_.mp4`). Người dùng gõ tay title đúng bằng "HL06" → **không** còn là title tạm, vẫn ghép vào tên (đề xuất BA). Mẫu chỉ có `{title}` mà title rỗng → dùng `{HL}`.
   - Hai clip con trong cùng lần xuất cho ra cùng tên → thêm hậu tố ` (2)`, ` (3)`… theo thứ tự timeline và báo trong tổng kết.
   - **Không ghi đè** file đã có tại nơi lưu (giữ quy tắc F-063 mục 15): clip con có trạng thái "Đã xuất" (không đổi) mà người dùng vẫn chọn xuất lại → tên trùng → **bỏ qua** và báo; clip con "Đã sửa sau khi xuất" → lưu bản mới với hậu tố `_v2`, `_v3`… (~~đề xuất BA~~ **Đã chốt 2026-12-07 — Q-F074-2**). Không có lựa chọn ghi đè/thay file cũ ở MVP.
     - Số phiên bản: lần xuất lại đầu tiên sau lần xuất gốc là `_v2`; số tiếp theo = số lớn nhất đã ghi nhận cho clip đó + 1; nếu tên `_vN` đã tồn tại tại nơi lưu (file lạ) thì tăng tới số chưa dùng nhỏ nhất (đề xuất BA). Hậu tố đặt **sau** phần tên đã cắt, trước đuôi `.mp4`.
     - Tên file của lần xuất mới nhất được ghi vào trạng thái "Đã xuất" (mục 9); file cũ không bị xoá/đổi tên.
   - Mobile: file lưu theo F-023 mục 5 (thư viện ảnh/video). Tên file phải giữ khi người dùng chia sẻ/lưu file ra "Tệp"/máy tính; nếu thư viện ảnh của hệ điều hành không hiển thị tên file, app phải có cách xem title/tên file của video đã xuất trong màn kết quả (Dev xác minh — Q-F023-4).
8. **Mã HL** (~~đề xuất BA~~ **Đã chốt 2026-12-07 — Q-F074-3**, thay cách "đánh lại lúc xuất" của DQ-31a)
   - Clip con **chưa từng xuất**: mã HL đánh theo **thứ tự trên timeline**, bắt đầu từ **số bắt đầu** người dùng chọn (mặc định 01 — giữ F-063 mục 15); thứ tự đổi → mã đánh lại. *(Làm rõ 2026-12-07, A15 — đề xuất BA:)* khi dự án đã có **ít nhất một** mã khoá, **mọi** clip chưa xuất được đánh số liên tiếp theo thứ tự timeline **sau** mã khoá lớn nhất (ví dụ khoá 01, 02, 05; hai clip chưa xuất đang mang HL03, HL04 → thành HL06, HL07); số nhỏ hơn mã khoá lớn nhất mà chưa dùng thì bỏ trống, không lấp.
   - Clip con **đã xuất ít nhất một lần**: mã HL **khoá** (không đổi khi thêm/xoá/đổi chỗ clip khác) để tên file không bị lệch giữa các lần xuất.
   - Clip con mới thêm sau khi đã có clip khoá mã → nhận số chưa dùng nhỏ nhất **lớn hơn** mọi mã đã khoá (ví dụ đã khoá 01–12, thêm clip mới ở giữa → HL13).
   - Có lệnh "Đánh số lại theo thứ tự timeline" (xác nhận trước; cảnh báo tên file mới sẽ khác file đã xuất).
9. **Danh sách chọn khi xuất**
   - Given dự án có ≥ 1 clip con, When mở xuất, Then app cho chọn **"Xuất cả dự án thành một file"** (F-023) hoặc **"Xuất các clip con"**. Dự án không có clip con → chỉ có xuất cả dự án như F-023.
   - Danh sách clip con theo thứ tự timeline, mỗi dòng: ô chọn, mã HL, title, thời lượng (mm:ss), vị trí trên timeline, **trạng thái**, cờ (mục 3: không thấy câu hỏi, mép, chưa có chữ, từ tục chưa duyệt; mục 4a/4b: chữ tiêu đề dài, *(2026-12-17)* font thay thế, font thiếu dấu tiếng Việt).
   - **Trạng thái** (mỗi clip con, lưu trong dự án và đi theo gói F-073):
     - **Chưa xuất**;
     - **Đã xuất** — kèm thời điểm và tên file lần xuất thành công gần nhất;
     - **Đã sửa sau khi xuất** — bất kỳ thay đổi nào ảnh hưởng hình/tiếng trong khoảng clip con (clip, chữ, phụ đề, vùng tắt tiếng, nhạc, hiệu ứng, lớp chồng trong khoảng, ranh giới, canvas) sau lần xuất thành công gần nhất; undo về đúng trạng thái cũ được phép vẫn hiển thị "Đã sửa";
     - **Lỗi lần trước** — lần xuất gần nhất của clip đó lỗi/bị huỷ/bị gián đoạn chưa xong *(làm rõ 2026-12-07, A19: chỉ gán khi lô đã **kết thúc** — xong, huỷ, hoặc người dùng chọn Huỷ ở câu hỏi tiếp tục — mà clip chưa xong)*;
     - **Đang tạm dừng** *(thêm 2026-12-07 — đề xuất BA, A19)* — trạng thái tạm của clip dở và các clip đang chờ trong một lô đang tạm dừng (iPhone rời app, chờ trả lời "Tiếp tục / Huỷ"). Khi lô chạy tiếp, clip trở về tiến trình bình thường; khi người dùng chọn Huỷ, clip dở thành "Lỗi lần trước" (lý do "bị gián đoạn"), các clip chưa chạy trở về trạng thái trước lô.
   - **Chọn nhanh:** "Chọn tất cả", "Bỏ chọn tất cả", "Chọn chưa xuất + đã sửa + lỗi" (**mặc định khi mở danh sách** — đề xuất BA). Chọn/bỏ từng dòng.
   - Hiển thị: số clip đã chọn, **tổng thời lượng**, **dung lượng ước tính** (± 30% — F-023 mục 1) và cảnh báo nếu dung lượng trống < ước tính × 1,5 (F-023 mục 8).
   - Thông số xuất (độ phân giải, fps, chất lượng, bộ mã hoá — F-023 mục 1, 9) **chung cho cả lô**; mặc định theo preset xuất của hồ sơ creator (talkshow mẫu và preset "Highlight mặc định": 1080×1920, 30 fps, H.264 **~6 Mbps**, AAC 192 kbps — **Đã chốt 2026-12-16**, thay ~12 Mbps; F-063 mục 15) hoặc mặc định F-023.
   - Nút xuất vô hiệu khi chọn 0 clip.
10. **Thực hiện xuất lô**
    - Nội dung xuất = trạng thái dự án **tại lúc bấm Xuất** (ảnh chụp trạng thái — đề xuất BA); sửa dự án trong lúc xuất **không** ảnh hưởng lô đang chạy, clip bị sửa sau đó chuyển "Đã sửa sau khi xuất".
    - Xuất **lần lượt** từng clip con theo thứ tự timeline (giữ quy tắc F-023 "một file tại một thời điểm"); clip kế tiếp bắt đầu ≤ **2 giây** sau khi clip trước xong.
    - Mỗi file: biên chính xác tới **khung** theo ranh giới clip con; thời lượng file = thời lượng clip con **± 1 khung**; đạt toàn bộ tiêu chí F-023 mục 2. Sau khi xuất, app kiểm tra thời lượng từng file và báo file lệch (F-063 mục 15).
    - Tổng thời gian lô ≤ tổng thời gian xuất từng clip riêng lẻ theo chỉ tiêu F-023 mục 6/9 **+ 2 giây mỗi clip**.
    - Tiến độ: clip đang xuất "i/n", title, % clip hiện tại, % cả lô, thời gian còn lại cả lô (sau khi đạt 5%).
    - Huỷ: "Huỷ clip này" (bỏ qua clip đang xuất, chạy tiếp) và "Huỷ cả lô"; dừng ≤ 2 giây, xoá file dở; clip đã xong **giữ file** và trạng thái "Đã xuất".
    - Lỗi ở một clip (ví dụ lỗi bộ mã hoá) → clip đó "Lỗi lần trước", **chạy tiếp** clip sau; hết bộ nhớ → dừng cả lô (F-023 mục 8).
    - **Tổng kết** sau lô: số clip xuất thành công / bỏ qua (trùng tên) / lỗi / huỷ, danh sách file kèm title, nút mở thư mục (desktop) hoặc mở thư viện/chia sẻ (mobile), "Xuất lại các clip lỗi" (1 thao tác). Should: bảng ảnh khung đầu mọi file (F-063 mục 15).
    - Thư mục xuất (desktop): mặc định theo hồ sơ creator (talkshow mẫu: thư mục ngày live `<MMDDYYYY>` cạnh file nguồn — F-063 mục 15), không có hồ sơ thì thư mục xuất lần trước (F-023 mục 5).
11. **Rời app khi đang xuất lô (điện thoại)** — theo **F-023 mục 8a** (~~chờ xác minh kỹ thuật iOS~~ **Đã chốt 2026-12-05**: iPhone tạm dừng + tự tiếp tục; Android xuất ngầm). Bổ sung riêng cho xuất lô:
    - **iPhone:** Given đang xuất lô, When rời app, Then lô tạm dừng ≤ 2 giây; thông báo "Đã tạm dừng xuất (x/n clip xong) — mở app để tiếp tục"; When mở lại app, Then lô tự chạy tiếp từ clip dở. Màn tiến độ lô ghi rõ "Giữ app mở trong lúc xuất". Màn hình không tự khoá trong lúc xuất.
    - **Android:** thông báo tiến trình hiển thị "Đang xuất clip i/n — <title>" và % cả lô; xong lô → một thông báo "Đã xuất x/n clip" (kèm số lỗi nếu có); chạm thông báo mở app tại màn tổng kết của lô.
    - Lô bị tạm dừng giữa chừng (iPhone rời app, hệ điều hành dừng, app bị tắt) → clip đã xong giữ nguyên; clip dở **không để file hỏng**, khi tiếp tục thì chạy tiếp từ điểm dừng (làm lại ≤ ~10 giây video) hoặc xuất lại từ đầu clip đó; **không** xuất lại clip đã xong.
      - *(Làm rõ 2026-12-07 — A8, đề xuất BA)* Tạm dừng do **rời app** (app vẫn còn trong bộ nhớ): clip dở chạy tiếp từ điểm dừng, phần làm lại **≤ 12 giây video** (như F-023 mục 8a); **không** được làm lại từ đầu clip. Chỉ khi app đã **bị tắt hẳn** (người dùng vuốt tắt, hệ điều hành tắt, máy khởi động lại, mất nguồn) mới được phép làm lại từ đầu clip dở (nếu điểm tiếp tục đã ghi còn dùng được thì vẫn chạy tiếp từ đó).
    - **App bị tắt hẳn khi lô đang chạy hoặc đang tạm dừng** *(Đã chốt 2026-12-07; thống nhất câu nhắc — A18)*: Given lô chưa xong và app bị tắt hẳn (kể cả **hệ điều hành tắt app iPhone trong lúc lô đang tạm dừng ở nền**), When mở lại app, Then app **không tự chạy**, mà hỏi một câu duy nhất: **"Lô xuất <tên dự án> chưa xong (x/n clip đã xong). Tiếp tục / Huỷ"**. Trong lúc chờ trả lời, clip dở và clip chưa chạy mang trạng thái "Đang tạm dừng". **Tiếp tục** → chạy tiếp từ clip dở, không xuất lại clip đã xong; nội dung xuất vẫn là ảnh chụp trạng thái lúc bấm Xuất (mục 10), nếu dự án đã đổi sau đó thì câu hỏi ghi rõ "Sẽ xuất theo nội dung lúc bấm Xuất". **Huỷ** → xoá file dở, clip dở "Lỗi lần trước", clip chưa chạy giữ trạng thái trước lô; người dùng có thể xuất lại từ danh sách (mục 9). Câu này thay câu "Tiếp tục xuất các clip còn lại" ở Trường hợp biên.

12. **Phím tắt desktop** *(Đã chốt 2026-12-07 — DQ-34)*
    - Windows: `Ctrl+Shift+H` = Autocut highlight cho clip con/khoảng đang chọn; `Ctrl+Shift+N` = tạo clip con từ khoảng đang chọn; `Ctrl+Shift+E` = mở danh sách "Xuất các clip con". macOS: thay `Ctrl` bằng `⌘`.
    - Given không có khoảng/clip con nào đang chọn, When bấm `Ctrl/⌘+Shift+H` hoặc `+N`, Then không làm gì và hiện gợi ý "Chọn một đoạn trên timeline trước" (đề xuất BA). Given dự án không có clip con, When bấm `Ctrl/⌘+Shift+E`, Then mở hộp xuất như F-023 (chỉ có "Xuất cả dự án").
    - Phím tắt không chạy khi đang gõ chữ trong ô nhập (title, chữ, tìm kiếm).
13. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md` mục 3; mọi mục là **đề xuất BA** trừ khi ghi "Đã chốt")
    - **A9 — chọn nhiều clip không liền nhau rồi tạo clip con:** không tạo; báo "Chọn các clip liền nhau trên cùng một khoảng thời gian". "Liền nhau" = giữa hai clip trên track chính không có khoảng trống > 1 khung.
    - **A10:** Đã chốt 2026-12-07 (DQ-36) — mục 3 (0).
    - **A11 — nắn mép ± 1,0 s:** tính theo khung: mép được dời tối đa **round(1,0 × fps dự án)** khung (30 fps → 30 khung; 25 fps → 25 khung). Dời 31 khung ở 30 fps = vượt → không dời, gắn cờ.
    - **A12 — mẫu tên file:** biến hợp lệ chỉ gồm `{ngày live}`, `{HL}`, `{title}`, `{tên dự án}` (viết đúng, phân biệt dấu). Mẫu có biến lạ hoặc ngoặc `{` `}` không khép → **không cho lưu**, báo biến lỗi. Mẫu rỗng/chỉ khoảng trắng → trở về mẫu mặc định. Mẫu **không chứa** `{HL}` lẫn `{title}` → không cho lưu (mọi clip sẽ trùng tên).
      - **A12a — ký tự không hợp lệ** (dùng chung với F-073 mục 1): `\ / : * ? " < > |`, ký tự điều khiển (U+0000–U+001F, U+007F); dấu chấm hoặc dấu cách ở **cuối** tên (Windows); tên trùng tên dành riêng của Windows (`CON`, `PRN`, `AUX`, `NUL`, `COM1`–`COM9`, `LPT1`–`LPT9`, không phân biệt hoa thường, kể cả khi có đuôi) → thêm `_` vào cuối phần tên.
    - **A13 — cắt title ≤ 80 ký tự:** đếm theo **grapheme** sau NFC (một chữ có dấu tiếng Việt = 1; một emoji = 1). 80 ký tự đầu không có ranh giới từ → cắt cứng ở grapheme thứ 80.
    - **A14 — clip bị bỏ qua do trùng tên:** file trùng đúng là file do **chính clip đó** xuất lần trước (tên khớp tên đã ghi trong trạng thái) → giữ "Đã xuất", lần sau **không** chọn sẵn. File trùng là **file lạ** (không do clip này xuất) → clip thành "Lỗi lần trước", lý do "Trùng tên với file có sẵn — đổi title/mẫu tên hoặc chuyển file đi", lần sau chọn sẵn. Áp dụng như nhau cho F-063.
    - **A15:** mục 8 (làm rõ đánh số lại sau mã khoá lớn nhất).
    - **A16 — từ 100 clip:** HL01…HL99 giữ hai chữ số; chỉ từ clip thứ 100 trở đi dùng ba chữ số (HL100, HL101…); mã đã có không đổi độ dài.
    - **A17 — tần số lấy mẫu âm thanh:** preset xuất của hồ sơ creator **được phép** đặt AAC **44,1 kHz** (hồ sơ talkshow mẫu theo skill); khi đó hồ sơ thắng, và đây là ngoại lệ được ghi ở F-023 mục 2. Không có hồ sơ/preset → 48 kHz theo F-023.
    - **A18:** mục 11 (câu hỏi "Tiếp tục / Huỷ" thống nhất).
    - **A19:** mục 9 (trạng thái "Đang tạm dừng").
    - **A20 — "Đã sửa sau khi xuất" với thay đổi phủ cả dự án:** mọi clip con có **hình hoặc tiếng trong khoảng của nó** bị thay đổi (đổi canvas/tỉ lệ, nhạc nền kéo qua nhiều clip con, áp kiểu từ tục cho toàn dự án, đổi bố cục áp cho mọi clip…) đều chuyển "Đã sửa sau khi xuất". **Không** tính là sửa: đổi title, đổi mẫu tên file, đổi số bắt đầu/đánh số lại, đổi thư mục xuất, đổi thông số xuất (độ phân giải, bộ mã hoá…), thao tác chỉ nằm ngoài khoảng của clip con.
    - **A21 — chỉ tiêu thời gian lô:** quy ra tỉ lệ theo F-023: chế độ "Nhanh" mỗi clip ≤ **1 ×** thời lượng clip; "Chất lượng cao" ≤ **3 ×** (desktop tham chiếu) và ≤ **5 ×** (mobile tham chiếu); tổng lô ≤ tổng các số trên **+ 2 giây mỗi clip**. Clip < 10 giây được cộng thêm 3 giây khởi động mỗi clip.
    - **A22 — ranh giới clip con khi nội dung ở mép bị sửa:** mép clip con bám **khung nguồn** tại mép; khung đó bị xoá/trim mất → mép dời tới khung **còn lại gần nhất ở bên trong** clip con; đổi tốc độ clip ở mép → mép vẫn bám cùng khung nguồn (vị trí trên timeline dời theo). Nếu thao tác làm clip con < 1 giây → vẫn giữ clip con, gắn cờ "Clip con ngắn hơn 1 giây".

## Quy tắc nghiệp vụ & giới hạn
- Autocut highlight **không bao giờ tự xuất** và **không tự áp vùng tắt tiếng** (F-053 vẫn qua bước duyệt); chỉ chèn chữ, áp format, (tuỳ chọn) nắn mép.
- Chữ tiêu đề tự động **chỉ trích** câu nói trong đoạn (bỏ bớt từ), không dùng mô hình ngôn ngữ để viết lại (cùng nguyên tắc Q-29).
- Clip con và trạng thái xuất là dữ liệu của dự án: lưu theo F-001, đi theo gói F-073 (mục 2a), undo/redo được (trừ trạng thái xuất — trạng thái xuất không bị undo).
- **Clip tự thêm không bắt buộc nhập chữ** (Đã chốt 2026-12-05, thay thiết kế "bắt buộc nhập" của DQ-33): trong bước duyệt F-063, khi bấm "Tạo dự án", clip tự thêm chưa có chữ được app **tự chạy Autocut highlight** (đề xuất BA); vẫn không ra chữ → clip vẫn được tạo, mang cờ "Chưa có chữ tiêu đề" và được liệt kê trong tổng kết (không chặn tạo dự án).
- Xuất lô dùng cùng bộ mã hoá, định dạng, quy tắc giấy phép như F-023.
- Mọi xử lý trên thiết bị (NFR-05, NFR-06).

## Trường hợp biên & lỗi
- Khoảng chọn không có lời nói (chỉ nhạc/im lặng): không chèn chữ, áp format, cờ "Không có lời nói — nhập chữ tay nếu cần".
- Khoảng chọn chứa **nhiều câu hỏi**: lấy câu hỏi **đầu tiên**, gắn cờ "Có nhiều câu hỏi — cân nhắc tách clip con" (đề xuất BA).
- Phụ đề trong dự án đã bị người dùng sửa tay: Autocut dùng **văn bản đã sửa** (ưu tiên hơn kết quả nhận dạng gốc).
- Media nguồn của clip con bị thiếu (F-001 mục 6): Autocut và xuất clip đó báo lỗi rõ; các clip khác vẫn xuất được.
- Clip con chứa khoảng trống (không có clip trên track chính): xuất khung đen như F-023; gắn cờ "Có khoảng trống" trong danh sách.
- Title chỉ gồm ký tự không hợp lệ/khoảng trắng → tên file dùng `{HL}`.
- Tên file sau khi ghép > giới hạn độ dài đường dẫn của hệ điều hành → cắt phần `{title}` thêm, báo trong tổng kết.
- Dự án mở trên Android/thiết bị thiếu F-036: Autocut chạy phần không cần AI (mục 5), báo rõ phần thiếu.
- ~~Mất nguồn điện/app bị hệ điều hành tắt giữa lô: lần mở sau, clip dở được đánh "Lỗi lần trước", app đề nghị "Tiếp tục xuất các clip còn lại".~~ *(Thay 2026-12-07 — Đã chốt: xem mục 11 "App bị tắt hẳn…": hỏi "Tiếp tục / Huỷ", clip dở "Đang tạm dừng" trong lúc chờ.)*

## Phụ thuộc
- F-001 (lưu clip con, trạng thái), F-005 (timeline, khoảng chọn), F-006 (undo), F-008, F-013, F-015 (lớp chữ), F-023 (định dạng, bộ mã hoá, **mục 8a rời app khi xuất (iPhone tạm dừng–tự tiếp tục, Android chạy ngầm)**), F-036 (nhận dạng có mốc từng từ, phụ đề, từ điển tên riêng, lọc câu ảo giác), F-051 mục 4c / F-053 (từ tục), F-063 (hồ sơ creator, quy tắc mục 4, 5, 10, 11, 15; bước duyệt), F-064 (preset bố cục), F-062 (ngày live), F-073 (gói mang clip con + trạng thái xuất).

## Câu hỏi mở
- ~~**Q-F074-1** — Tên file mặc định: `{ngày live}_{HL}_{title}` (đề xuất BA, vừa giữ thứ tự HL của skill vừa "theo title"), chỉ `{title}`, hay giữ `{ngày live}_{HL}` như skill và title chỉ để hiển thị?~~ **Đã chốt 2026-12-07:** `{ngày live}_{HL}_{title}`, bỏ ký tự không hợp lệ đầu/cuối title, title tạm `HLxx` tính là rỗng (mục 7).
- ~~**Q-F074-2** — Xuất lại clip con "Đã sửa sau khi xuất": lưu bản mới `_v2`, `_v3` (đề xuất BA, giữ "không bao giờ ghi đè"), hay cho phép chọn **thay file cũ**?~~ **Đã chốt 2026-12-07:** lưu `_v2`, `_v3`…, không ghi đè (mục 7).
- ~~**Q-F074-3** — Mã HL khoá sau lần xuất đầu (mục 8, đề xuất BA) có đúng ý anh, hay luôn đánh lại theo thứ tự timeline lúc xuất (thiết kế DQ-31a hiện tại)?~~ **Đã chốt 2026-12-07:** khoá sau lần xuất đầu (mục 8).
- ~~**Q-F074-4** — Autocut highlight trên dự án không phải 9:16: tạo dự án highlight mới (đề xuất BA), hay thêm vào một dự án highlight có sẵn do người dùng chọn?~~ **Đã chốt 2026-12-07:** tạo dự án highlight mới (mục 4).
- ~~DQ-36 (thiết kế) — Autocut trên đoạn chưa là clip con tự tạo clip con, một bước undo?~~ **Đã chốt 2026-12-07:** có (mục 3 (0)). ~~DQ-34 phím tắt~~ **Đã chốt 2026-12-07** (mục 12). ~~DQ-37 tên file khi title kết thúc bằng ký tự không hợp lệ / title tạm~~ **Đã chốt 2026-12-07** cùng Q-F074-1 (mục 7).
- ~~**Q-F074-5** — Nếu iOS không cho xuất chạy nền đầy đủ trên mọi phiên bản iOS 15+ (chờ Dev BE xác minh — F-023 mục 8a), anh có chấp nhận phương án dự phòng "tạm dừng an toàn khi hệ điều hành dừng + thông báo nhắc mở app + tự tiếp tục" không?~~ **Đã trả lời 2026-12-05:** chấp nhận — và chọn luôn cách này cho **mọi** bản iOS (bỏ xuất chạy ngầm trên iPhone; ADR-011).
- Các số liệu ghi "đề xuất BA" (≤ 200 clip con, nắn mép ± 1,0 s, tên ≤ 80 ký tự, chỉ tiêu thời gian mục 6, 10) chờ đo trên thiết bị tham chiếu rồi chốt.
- ~~**Q-F074-6** — Câu tiêu đề quá dài: tự giảm cỡ + 3 dòng, hay luôn tối đa 2 dòng cỡ cố định?~~ **Đã chốt 2026-12-16:** luôn tối đa 2 dòng, cỡ cố định 78 px, chỉ gắn cờ "Chữ tiêu đề dài — nên rút gọn", không tự cắt chữ (mục 4a).
- ~~**Q-04b** (chung, **đang xử lý 2026-12-16**) — Font chữ tiêu đề trong clip mẫu là font của một app edit video khác; không lấy file từ app đó. Designer đang tìm bản gốc có giấy phép hợp lệ hoặc font OFL tương tự (mục 4a).~~ *(2026-12-17: Designer chọn Baloo 2 ExtraBold, OFL 1.1, đã đóng gói trong app — mục 4a. Còn chờ chủ dự án nghiệm thu cảm quan "giống mẫu" theo AC cuối mục 4a.)*
- **Q-F074-8** *(mới 2026-12-17)* — Clip mẫu thứ nhất (`Talkshow11092026_01.mov`) và skill talkshow cũ **không** có phụ đề chạy; clip mẫu thứ hai (`12132026_HL01.mov`) có. BA hiểu là preset "Highlight mặc định" từ nay **bật phụ đề mặc định**, và **hồ sơ talkshow mẫu** (F-063) cũng bật (đề xuất BA). Đúng ý anh? Có creator nào cần tắt phụ đề mặc định trong hồ sơ không?
- Phụ đề trong preset: số từ tối đa có chỉnh không (Q-F036-4), kiểu tô (Q-F036-5), câu quá rộng (Q-F036-6), font phụ đề (Q-F036-7) — xem F-036.
- **Q-F074-7** *(mới 2026-12-17)* — Đổi font chữ tiêu đề trên một clip con: chỉ áp clip đó + có thao tác "áp cho mọi chữ tiêu đề trong dự án" (đề xuất BA, mục 4b), hay mặc định **luôn áp cho mọi clip con** trong dự án để giữ đồng bộ? Các clip con tạo sau (Autocut) trong cùng dự án có theo font mới không?
