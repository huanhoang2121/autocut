# F-051 Vùng tắt tiếng trên clip (tắt hẳn / âm thay thế "piu" / giảm âm lượng)
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> Ghi chú: tính năng bổ sung theo yêu cầu chủ dự án (2026-12-04) về tắt tiếng chửi tục trong clip highlight. Đây là **nền tảng chung** cho F-053 (tự động theo danh sách từ cấm) và F-054 (thủ công bằng click). Mọi số liệu là **đề xuất của BA**, cần xác nhận sau khi có dữ liệu mẫu (Q-14). Thiết bị tham chiếu: PRD mục 6.1.
>
> **Cập nhật 2026-12-04 (chủ dự án trả lời Q-F051-1/2/3, Q-F054-1):**
> - Kiểu "Bíp" đổi thành **"Âm thay thế"**; âm mặc định là tiếng **"piu"** kiểu thổi kèn/còi (vui, không phải bíp 1000 Hz khô); **số tiếng "piu" = số âm tiết** của từ bị tắt; người dùng đổi được âm (bộ âm có sẵn hoặc file tự import) — mục 4a.
> - Khi tắt từ tục, **ưu tiên chỉ bỏ giọng nói** trong vùng, giữ nhạc nền/tiếng game (dùng tách nguồn F-056); không tách được thì tắt toàn bộ âm của clip chứa giọng như cũ — mục 4b.
> - Vùng tắt tiếng chỉ tác động **clip chứa nó**, không tác động track khác (Q-F051-1).
> - **Không** che/làm mờ miệng (Q-F051-2). Chữ trong phụ đề được che bằng "piu" — xem F-036 mục 7.
> - Kiểu xử lý mặc định cho vùng mới: **Âm thay thế "piu"** — BA diễn giải từ câu trả lời "âm thanh thay thế cho từ tục mặc định tiếng piu"; người dùng đổi mặc định được.
>
> **Cập nhật 2026-12-04 (lần 3 — đối chiếu skill tắt tiếng talkshow của chủ dự án):**
> - Thói quen hiện tại của chủ dự án trong app edit hiện tại là **tắt hẳn** (âm lượng 0, "không bíp") và tắt **toàn bộ âm của đoạn** (nguồn talkshow không có nhạc/game nền). Quyết định đã chốt **giữ nguyên**: mặc định "piu" + Chỉ giọng; "Tắt hẳn" và "Giảm âm lượng" là tuỳ chọn có sẵn. Điểm khác biệt ghi ở open-questions (Q-27) — BA không tự đổi. *(Q-27 đã chốt 2026-12-05: preset theo creator, mục 4c.)*
> - Độ dài vùng thực tế: **0,15–0,45 giây mỗi âm tiết**; vùng rộng 0,5–1,5 giây bị chủ dự án làm lại toàn bộ vì ăn mất chữ bên cạnh (chi tiết tìm biên ở F-053 mục 7, F-054 mục 3).
> - Chủ dự án coi **âm lượng 0,001** là đã tắt — thêm quy tắc "mức coi như tắt" (mục Quy tắc nghiệp vụ).
>
> **Cập nhật 2026-12-05 (chủ dự án chốt Q-27):** kiểu xử lý từ tục (Âm thay thế "piu" / Tắt hẳn / Giảm âm lượng) đặt được **riêng cho từng creator** (preset theo creator); **mặc định chung vẫn là "piu"**. Ví dụ: creator talkshow có thể đặt "Tắt hẳn" như thói quen trong skill, các creator khác giữ "piu". Chi tiết mục 4c.
>
> **Cập nhật 2026-12-05 (lần 2 — Đã chốt 2026-12-05, DQ-20):** preset theo creator **mang kèm tham số** (âm thay thế + mức âm thay thế khi là Âm thay thế; mức giảm % khi là Giảm âm lượng) — đề xuất BA cũ ở mục 4c nay là yêu cầu, có acceptance criteria.

## Bối cảnh
- P2 (highlight) cắt clip từ livestream; streamer thường nói tục. Clip đăng lên nền tảng video ngắn phải tắt các từ tục để tránh bị hạn chế phân phối/vi phạm tiêu chuẩn cộng đồng.
- Khác với "tắt tiếng clip" ở F-014 (tắt **cả clip**), tính năng này tắt **một đoạn ngắn** bên trong clip, còn lại giữ nguyên: thường **0,15–0,45 giây cho một âm tiết**, cụm nhiều âm tiết ("mẹ mày") là một vùng liền; vùng dài tới 1,5 giây chỉ khi từ bị kéo dài/hét.
- Trong clip livestream, giọng streamer trộn chung một track với nhạc nền và tiếng game. Tắt cả âm tại chỗ có từ tục làm "hụt" cả nhạc/tiếng game, nghe giật cục; chủ dự án muốn chỉ bỏ giọng.
- P3 (talkshow) và P1 (vlog) cũng dùng được để tắt từ lỡ lời, tên riêng, thông tin nhạy cảm.

## Thuật ngữ
- **Vùng tắt tiếng:** một khoảng thời gian gắn với một clip có âm thanh, trong đó âm thanh của clip đó bị xử lý theo một **kiểu xử lý** và một **phạm vi tắt**.
- **Kiểu xử lý:**
  - **Tắt hẳn:** im lặng hoàn toàn (phần âm thuộc phạm vi tắt) trong vùng.
  - **Âm thay thế:** thay phần âm thuộc phạm vi tắt bằng một âm ngắn lặp theo số âm tiết (mặc định tiếng "piu").
  - **Giảm âm lượng:** giảm phần âm thuộc phạm vi tắt xuống một mức % cấu hình được.
- **Phạm vi tắt:** **Chỉ giọng** (chỉ thành phần giọng nói sau tách nguồn bị xử lý; nhạc và tiếng game giữ nguyên) hoặc **Toàn bộ âm clip** (mọi âm của clip trong vùng bị xử lý).
- **Bộ âm thay thế:** danh sách âm dùng cho kiểu Âm thay thế, gồm âm có sẵn của app và âm người dùng tự import; lưu ở mức ứng dụng.
- **Số âm tiết của vùng (N):** số tiếng âm thay thế sẽ phát trong vùng (1–10).
- **Fade mép:** đoạn chuyển mức âm rất ngắn ở hai mép vùng để không phát ra tiếng "bụp/tách".
- **Nguồn tạo:** vùng được tạo **tự động** (F-053) hay **thủ công** (F-054 hoặc tạo/chỉnh tay).

## User stories
- Là editor highlight, tôi muốn tắt tiếng đúng một từ chửi tục trong clip mà không ảnh hưởng phần còn lại, để clip đăng được lên nền tảng.
- Là editor highlight, tôi muốn chỉ bỏ giọng streamer tại chỗ nói tục mà vẫn giữ nhạc nền và tiếng game, để clip nghe liền mạch.
- Là editor highlight, tôi muốn chỗ bị tắt phát ra tiếng "piu" vui tai, mỗi âm tiết một tiếng, để người xem hiểu là bị che mà vẫn thấy hài hước.
- Là editor, tôi muốn đổi tiếng "piu" sang âm khác có sẵn hoặc âm của riêng tôi, tuỳ phong cách creator.
- Là editor, tôi muốn kéo mép vùng tắt tiếng để chỉnh chính xác, nghe thử ngay, và xoá nếu sai.
- Là editor, tôi muốn vùng tắt tiếng vẫn đúng chỗ sau khi tôi cắt, trim, di chuyển hay đổi tốc độ clip, để không phải làm lại.
- Là editor, tôi muốn thấy rõ trên timeline chỗ nào đã bị tắt tiếng để kiểm tra nhanh trước khi xuất.

## Acceptance criteria (Given/When/Then)
1. **Tạo / xoá**
   - Given clip video có âm thanh (chưa tách) hoặc clip audio, When tạo vùng tắt tiếng (qua F-053, F-054, hoặc chọn một khoảng trên sóng âm của clip), Then vùng xuất hiện trên clip, preview và export áp dụng kiểu xử lý và phạm vi tắt trong vùng đó.
   - Given clip video không có âm thanh, clip ảnh, clip text, Then không tạo được vùng tắt tiếng.
   - Given một vùng đang chọn, When xoá, Then vùng biến mất, âm thanh gốc (theo âm lượng clip) trở lại tại khoảng đó.
   - Given chọn nhiều vùng (trên một hoặc nhiều clip), When xoá, Then tất cả bị xoá trong 1 bước undo.
2. **Chỉnh mép**
   - Given một vùng được chọn, When kéo mép đầu/cuối, Then mép di chuyển với độ phân giải **≤ 10 ms** (không bị khoá theo khung hình video); hiển thị thời lượng vùng trong lúc kéo.
   - Mép vùng không vượt ra ngoài phần đang dùng (sau trim) của clip; dừng tại mép clip.
   - Given kéo mép làm vùng ngắn hơn **20 ms**, Then dừng ở 20 ms (thời lượng tối thiểu).
   - Desktop: có cách chỉnh mép bằng bàn phím theo bước 10 ms (Designer quyết phím).
3. **Chồng / liền kề**
   - Given tạo hoặc kéo một vùng chồng lên (hoặc chạm mép) vùng khác trên cùng clip, Then hai vùng được **gộp thành một**; kiểu xử lý, phạm vi tắt và âm thay thế của vùng gộp lấy theo vùng vừa tạo/kéo; số âm tiết N của vùng gộp = tổng N của hai vùng (tối đa 10); gộp là một phần của cùng bước undo.
   - Hai vùng cách nhau > 0 ms trên cùng clip vẫn là 2 vùng riêng.
4. **Kiểu xử lý**
   - Có 3 kiểu: **Tắt hẳn**, **Âm thay thế**, **Giảm âm lượng**.
   - Given cài đặt kiểu xử lý mặc định (mức ứng dụng), When tạo vùng mới **trong dự án không có preset từ tục theo creator** (mục 4c), Then vùng có kiểu đó. Mặc định khi cài app: **Âm thay thế** với âm **"piu"**. Dự án gắn creator có preset thì dùng preset của creator (mục 4c).
   - Given một hoặc nhiều vùng được chọn, When đổi kiểu xử lý (hoặc đổi âm thay thế, hoặc đổi phạm vi tắt), Then áp dụng cho tất cả trong 1 bước undo.
   - Có thao tác "áp dụng kiểu xử lý cho toàn bộ vùng trong dự án" (1 bước undo).
   - **Tắt hẳn:** đo bằng phân tích tín hiệu, mức của phần âm thuộc phạm vi tắt trong toàn bộ vùng ≤ −90 dBFS (coi là im lặng số). Với phạm vi Toàn bộ âm clip: mức âm của clip trong vùng ≤ −90 dBFS.
   - **Âm thay thế:** xem mục 4a. Trong vùng không còn phần âm gốc thuộc phạm vi tắt (đo như Tắt hẳn), chỉ còn âm thay thế (và nhạc/tiếng game nếu phạm vi là Chỉ giọng).
   - **Giảm âm lượng:** phần âm thuộc phạm vi tắt trong vùng còn X% so với ngoài vùng; X chỉnh được 0–50%, bước 5%, mặc định **10%** (≈ −20 dB).
4a. **Âm thay thế ("piu")**
   - **Bộ âm có sẵn:** tối thiểu **5 âm**. Âm mặc định là **"piu"**: tiếng ngắn kiểu thổi kèn/còi đồ chơi, vui tai, mỗi tiếng dài khoảng **150–300 ms** (đề xuất), **không** phải tiếng bíp sóng sin 1000 Hz. Bộ có thêm ít nhất 1 âm bíp cổ điển 1000 Hz cho người cần. Âm cụ thể do Designer/Dev chọn; app phải có quyền sử dụng các âm này (tự tạo hoặc có giấy phép rõ ràng).
   - **Import âm riêng:** file WAV, MP3, AAC/M4A (định dạng F-002), độ dài **0,05–2,0 giây**. Given file dài hơn 2,0 giây, Then báo "âm thay thế tối đa 2 giây" và không thêm (Designer có thể cho chọn đoạn 2 giây trong file). Given file lỗi/không hỗ trợ, Then báo lỗi theo F-002, bộ âm không đổi.
   - Âm import được **sao chép vào dữ liệu ứng dụng** (xoá/di chuyển file gốc không ảnh hưởng); đặt tên được (1–30 ký tự); nghe thử được; xoá được; hỗ trợ tối thiểu **50 âm** tự thêm.
   - **Chọn âm:** âm mặc định ở mức ứng dụng (áp dụng cho vùng mới); đổi âm cho một hoặc nhiều vùng đã chọn (1 bước undo).
   - **Số tiếng = số âm tiết (N):** mỗi vùng có N trong khoảng 1–10, quyết định số tiếng âm thay thế phát trong vùng. Nguồn của N:
     - Vùng từ F-053: N = số âm tiết của văn bản khớp. Ví dụ khớp "địt mẹ mày" → N = 3 → nghe "piu piu piu".
     - Vùng từ F-054: mỗi lần click tạo vùng = 1 âm tiết; mỗi lần "mở rộng trái/phải" +1; gộp vùng → cộng N (tối đa 10).
     - Vùng tạo tay bằng kéo trên sóng âm (không có thông tin âm tiết): N = max(1, làm tròn(độ dài vùng tính theo âm nguồn / 250 ms)), tối đa 10.
     - Người dùng sửa N của vùng được (1–10; 1 bước undo).
   - **Đặt thời gian các tiếng:** nếu vùng có mốc thời gian từng âm tiết (F-053), tiếng thứ i bắt đầu tại mốc đầu âm tiết thứ i; nếu không, vùng được chia thành N khe bằng nhau, tiếng thứ i bắt đầu ở đầu khe i. Mỗi tiếng chỉ phát trong khe của nó: âm dài hơn khe → cắt tại cuối khe, có fade ra 10 ms; âm ngắn hơn khe → phát hết rồi im tới tiếng kế tiếp. Các tiếng không chồng nhau, không phát ra ngoài vùng.
   - **Mức âm:** âm thay thế được chuẩn hoá theo đỉnh; mức mặc định **−18 dBFS**, chỉnh được **−40 đến −6 dBFS** (mức ứng dụng), áp trước âm lượng clip.
   - Âm thay thế **không** đổi cao độ hay tốc độ theo tốc độ clip (F-009).
   - Given xoá một âm tự thêm đang được vùng trong dự án đang mở sử dụng, Then cảnh báo số vùng bị ảnh hưởng; sau khi xác nhận, các vùng đó chuyển sang âm mặc định "piu". Dự án khác dùng âm đã xoá: khi mở dự án, các vùng đó dùng âm mặc định và hiện thông báo.
4b. **Phạm vi tắt: Chỉ giọng / Toàn bộ âm clip**
   - Mỗi vùng mục đích "từ cấm" có phạm vi tắt; mặc định khi cài app: **Chỉ giọng** (chủ dự án 2026-12-04). Đổi được cho từng vùng, nhiều vùng, và mặc định mức ứng dụng.
   - **Chỉ giọng:** dùng tách nguồn âm thanh (cùng công nghệ F-056: Giọng nói / Nhạc / Còn lại). Trong vùng, **chỉ thành phần Giọng nói** bị xử lý theo kiểu (tắt/thay/giảm); thành phần Nhạc và Còn lại (tiếng game, hiệu ứng) giữ nguyên mức như ngoài vùng. Âm thay thế (nếu có) được trộn chồng lên nhạc/tiếng game còn lại.
   - **Tự tách cho vùng:** Given clip chưa có kết quả tách nguồn cho đoạn chứa vùng, When tạo vùng phạm vi Chỉ giọng, Then app tự chạy tách nguồn cho đoạn **vùng ± 2 giây** ở nền — không yêu cầu người dùng bật F-056 cho cả clip và **không** thay đổi âm ngoài vùng. Mục tiêu thời gian (đề xuất, trên thiết bị, không tính tải mô hình lần đầu): vùng ≤ 1,5 giây hoàn tất ≤ **3 giây** trên desktop tham chiếu, ≤ **10 giây** trên mobile tham chiếu; nhiều vùng xếp hàng xử lý lần lượt; 50 vùng trong clip 90 giây hoàn tất ≤ **60 giây** desktop.
   - Trong lúc chờ tách: preview áp dụng tạm phạm vi Toàn bộ âm clip cho vùng đó; vùng có chỉ báo "đang tách giọng"; người dùng vẫn thao tác bình thường.
   - **Phương án dự phòng:** Given tách nguồn không khả dụng (tính năng tách chưa phát hành, thiết bị không đủ cấu hình, lỗi xử lý), Then vùng áp dụng **Toàn bộ âm clip**, và hiển thị rõ phạm vi thực tế là "toàn bộ âm (không tách được giọng)" kèm lý do; có thao tác thử tách lại.
   - **Chất lượng** (đề xuất, đo trên bộ tổng hợp như F-056 mục 7): với vùng Chỉ giọng + Tắt hẳn, năng lượng giọng nói còn lại trong vùng giảm ≥ **20 dB** so với giọng gốc trong ≥ 90% mẫu; mức nhạc/tiếng game trong vùng lệch ≤ **±2 dB** so với 0,5 giây ngay ngoài vùng; không có tiếng click nghe thấy được ở mép (tiêu chí mục 5).
   - Given clip đã có hiệu ứng tách nhạc F-056 (ví dụ "Bỏ nhạc"), Then vùng Chỉ giọng xử lý thành phần giọng trên kết quả đó, mức các thành phần khác giữ theo thiết lập F-056.
   - Phạm vi Chỉ giọng **không** áp dụng cho vùng mục đích "nhạc" (F-055).
4c. **Preset xử lý từ tục theo creator** (chủ dự án chốt 2026-12-05 — Q-27)
   - **Danh sách creator** dùng chung với preset bố cục F-064, mẫu thumbnail F-066 và hồ sơ creator F-063 (một creator là một mục, không tạo danh sách riêng). Preset từ tục là **một phần của hồ sơ creator** (F-063); khi F-063 chưa có, preset vẫn đặt được trên danh sách creator của F-064.
   - Mỗi creator có thể đặt (hoặc để trống = "theo mặc định chung"): **kiểu xử lý từ tục** (Âm thay thế / Tắt hẳn / Giảm âm lượng). ~~*Đề xuất BA:* preset mang kèm tham số của kiểu đó — âm thay thế (khi là Âm thay thế) và mức giảm X% (khi là Giảm âm lượng); nếu để trống tham số thì lấy cài đặt mức ứng dụng.~~ *(đề xuất cũ — nay thành yêu cầu, Đã chốt 2026-12-05 — DQ-20)*
   - **Tham số kèm preset (Đã chốt 2026-12-05 — DQ-20, bắt buộc):** preset của creator **mang kèm tham số** của kiểu xử lý:
     - Kiểu **Âm thay thế:** **âm thay thế** (chọn trong các âm có sẵn hoặc âm đã import — mục 4) và **mức âm thay thế** (cùng thang và giới hạn như cài đặt mức ứng dụng).
     - Kiểu **Giảm âm lượng:** **mức giảm X%** (cùng thang, bước và giới hạn như mức giảm của vùng ở mục 4).
     - Kiểu **Tắt hẳn:** không có tham số.
     - Mỗi tham số có thể để trống = **lấy cài đặt mức ứng dụng** tại thời điểm tạo vùng.
     - Given creator "B" đặt preset Âm thay thế với âm "còi" (đã import) và mức ~~80%~~ **−12 dBFS**, dự án gắn creator B, When F-053 áp dụng 5 chỗ khớp không chọn kiểu riêng, Then 5 vùng có kiểu Âm thay thế, âm "còi", mức ~~80%~~ **−12 dBFS**, N theo số âm tiết. *(Sửa 2026-12-07 — trả lời Tester: mức âm thay thế chỉ có **một thang dBFS** −40 đến −6 như mục 4a, kể cả trong preset; "%" chỉ dùng cho mức **giảm âm lượng**.)*
     - Given creator "C" đặt preset Giảm âm lượng 20%, dự án gắn creator C, When tạo vùng bằng F-054, Then vùng có kiểu Giảm âm lượng, mức 20%.
     - Given creator "B" đặt preset Âm thay thế nhưng để trống âm, Then vùng mới dùng âm thay thế mặc định mức ứng dụng (mặc định "piu").
     - Given âm thay thế trong preset đã bị xoá khỏi app (hoặc thiếu sau khi nhập gói F-073 trên máy khác), When tạo vùng, Then vùng dùng âm thay thế mặc định mức ứng dụng và app báo rõ một lần "Âm thay thế của creator <tên> không còn — dùng âm mặc định"; preset không tự bị sửa.
     - Đổi tham số của preset chỉ ảnh hưởng vùng tạo **sau** đó (như quy tắc đổi kiểu ở dưới).
     - Thứ tự ưu tiên tham số giống thứ tự ưu tiên kiểu (bên dưới): lựa chọn riêng của đợt áp dụng → preset creator → mức ứng dụng.
   - **Mặc định chung** (mức ứng dụng, khi cài app): **Âm thay thế "piu"** — không đổi so với quyết định đã chốt. Creator mới tạo có preset trống (= mặc định chung).
   - **Dự án gắn creator:** dự án tạo bởi F-063 tự gắn creator của hồ sơ đã chọn; dự án khác người dùng chọn được creator cho dự án (hoặc "không gắn creator") — Designer quyết nơi chọn. Đổi creator của dự án chỉ ảnh hưởng vùng tạo sau đó.
   - **Thứ tự ưu tiên khi tạo vùng mục đích "từ cấm"** (F-053, F-054, kéo tay): (1) lựa chọn riêng cho đợt áp dụng (F-053 mục 6) → (2) preset của creator gắn với dự án (nếu đã đặt) → (3) mặc định chung mức ứng dụng.
   - Given creator "A" đặt preset **Tắt hẳn**, dự án gắn creator A, When F-053 áp dụng 10 chỗ khớp mà không chọn kiểu riêng, Then 10 vùng có kiểu **Tắt hẳn** (mức ≤ −90 dBFS theo mục 4). Given dự án không gắn creator hoặc creator chưa đặt preset, Then vùng mới có kiểu **Âm thay thế "piu"** (hoặc mặc định chung người dùng đã đổi).
   - Given đổi preset của creator A từ "piu" sang Tắt hẳn, Then vùng **đã có** trong mọi dự án **không đổi**; chỉ vùng tạo sau đó theo preset mới. Muốn đổi vùng cũ: dùng thao tác "áp dụng kiểu xử lý cho toàn bộ vùng trong dự án" (mục 4).
   - Preset theo creator chỉ quyết **kiểu xử lý** (và tham số kèm); **phạm vi tắt** vẫn theo mặc định mức ứng dụng (Chỉ giọng) — *đề xuất BA*, vì skill chỉ khác ở kiểu xử lý.
   - Phụ đề: chữ che "piu" trong phụ đề (F-036 mục 7) **không** phụ thuộc preset âm thanh — vùng Tắt hẳn vẫn che chữ phụ đề như vùng "piu" (*đề xuất BA*, giữ quyết định "phụ đề thay bằng piu").
   - Preset lưu mức ứng dụng; xuất/nhập cùng hồ sơ creator khi F-063 có chức năng đó.
5. **Fade mép (chống tiếng "bụp")**
   - Given vùng có fade mép mặc định **10 ms**, Then phần âm bị xử lý giảm dần trong 10 ms **ngay trước** mép đầu và tăng dần trong 10 ms **ngay sau** mép cuối; bên trong vùng đã đạt mức xử lý đầy đủ (từ không lọt ra ở mép).
   - Fade mép chỉnh được 0–50 ms, bước 5 ms (mức ứng dụng). Với phạm vi Chỉ giọng, fade chỉ áp lên thành phần giọng.
   - Given phát qua vùng có fade 10 ms với nguồn giọng nói to (−6 dBFS), Then không có tiếng click/bụp nghe thấy được ở mép (kiểm thử bằng tai trên bộ mẫu và bằng phân tích: không có bước nhảy biên độ tức thời > 6 dB giữa 2 mẫu liền kề do việc xử lý gây ra).
   - Nếu fade làm hai vùng gần nhau (cách < 2 × độ dài fade) chồng phần fade, Then không tạo bước nhảy mức âm; âm giữa hai vùng có thể không trở về đầy đủ (chấp nhận).
6. **Nghe thử**
   - Given một vùng được chọn, When bấm nghe thử, Then phát từ **1,0 giây trước** mép đầu tới **1,0 giây sau** mép cuối với xử lý đã áp dụng, rồi tự dừng; playhead trở về vị trí cũ.
   - Given đang nghe thử, When bật "nghe bản gốc" (giữ nút/phím), Then phát cùng đoạn đó **không** xử lý để so sánh; không ảnh hưởng export.
   - Bắt đầu phát nghe thử trong ≤ 500 ms (như F-007).
7. **Đi theo clip** (vùng gắn với vị trí trong **nguồn** của clip, không gắn với thời gian timeline)
   - **Di chuyển:** Given clip có vùng tại 3,00–3,40 giây tính từ đầu clip, When kéo clip sang vị trí/track khác, Then vùng vẫn ở 3,00–3,40 giây tính từ đầu clip.
   - **Split:** Given vùng 3,00–3,40 giây và split tại 3,20 giây, Then clip trước có vùng 3,00–3,20, clip sau có vùng 0,00–0,20 (cùng kiểu xử lý, phạm vi, âm); N của mỗi phần chia theo mốc âm tiết nếu có, nếu không theo tỉ lệ độ dài (tối thiểu 1). Split ngoài vùng thì vùng thuộc nguyên về clip chứa nó.
   - **Trim:** Given trim mép đầu làm vùng nằm ngoài phần dùng, Then vùng bị ẩn nhưng **không mất**; When trim kéo dài trở lại, Then vùng hiện lại đúng chỗ. Vùng bị trim cắt một phần chỉ áp dụng phần còn trong clip.
   - **Tốc độ:** Given clip tốc độ 1x có vùng dài 0,40 giây, When đổi tốc độ 2x, Then vùng vẫn bao đúng cùng đoạn âm nguồn, độ dài trên timeline còn 0,20 giây; ở 0,5x là 0,80 giây. Fade mép tính theo thời gian timeline (vẫn 10 ms). Kết quả tách giọng không cần xử lý lại.
   - **Nhân bản:** bản sao clip có bản sao mọi vùng.
   - **Tách audio (F-014):** Given clip video có vùng, When tách audio, Then mọi vùng chuyển sang clip audio mới, đúng vị trí; clip video không còn vùng. Undo tách audio trả vùng về clip video.
   - **Xoá clip:** vùng bị xoá theo; undo khôi phục cả vùng.
   - **Âm lượng/tắt tiếng clip (F-014):** vùng giữ nguyên khi đổi âm lượng hoặc tắt tiếng cả clip; khi bỏ tắt tiếng clip, vùng vẫn có hiệu lực.
8. **Hiển thị**
   - Vùng hiển thị trên sóng âm của clip (F-005), phân biệt được 3 kiểu xử lý, phạm vi tắt (Chỉ giọng / Toàn bộ), và vùng **tự động** với **thủ công** (Designer quyết cách thể hiện).
   - Sóng âm trong vùng thể hiện mức âm **sau xử lý** (tắt hẳn: phẳng hoặc chỉ còn nhạc/game; giảm: thấp hơn; âm thay thế: thể hiện khác biệt).
   - Ở mức zoom mà vùng hẹp hơn mức nhìn được, vẫn có chỉ báo tối thiểu để biết clip có vùng tắt tiếng; clip có ít nhất 1 vùng có chỉ báo ở mức clip.
   - Có danh sách toàn bộ vùng trong dự án (thời điểm trên timeline, độ dài, kiểu, phạm vi tắt, âm thay thế, N, nguồn tạo, nhãn từ nếu có); chọn một mục thì playhead nhảy tới vùng đó và vùng được chọn; có thao tác tới vùng trước/sau.
9. **Undo** (F-006) — mỗi thao tác sau là đúng 1 bước undo: tạo 1 vùng; áp dụng hàng loạt từ F-053; xoá (1 hoặc nhiều vùng); kéo mép (tính khi thả tay); đổi kiểu xử lý; đổi phạm vi tắt; đổi âm thay thế; đổi N; đổi mức giảm của vùng. Bản thân việc chạy tách giọng nền không phải bước undo.
10. **Export & khớp preview**
    - Given dự án có vùng tắt tiếng, When export (F-023), Then file xuất áp dụng đúng mọi vùng; vị trí mép trong file xuất lệch ≤ **5 ms** so với vị trí trên timeline.
    - Kết quả nghe trong preview trùng với file export (cùng kiểu, phạm vi, âm, số tiếng, mức, fade).
    - Given còn vùng Chỉ giọng **chưa tách xong**, When export, Then hỏi: **chờ tách xong rồi xuất** (mặc định) / **xuất với Toàn bộ âm clip tại các vùng đó** / huỷ.
    - Vùng tắt tiếng **không** thay đổi hình ảnh (không làm mờ miệng — Q-F051-2 đã trả lời). Phụ đề tại vùng được che chữ theo F-036 mục 7.
11. **Lưu dự án**: vùng tắt tiếng (gồm phạm vi, âm, N) được lưu cùng dự án (F-001) và khôi phục đầy đủ khi mở lại. Kết quả tách giọng được lưu đệm như F-056 mục 8; đệm bị xoá thì vùng hiển thị "cần tách lại" và tự tách lại khi mở dự án.

**Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
- **m4c — thang mức âm thay thế:** một thang duy nhất **dBFS** (−40 đến −6, mặc định −18) cho cài đặt mức ứng dụng, preset creator và từng vùng; ví dụ "80%" ở mục 4c đã sửa thành −12 dBFS.
- **m4a — import âm thay thế ngắn hơn 0,05 giây:** không thêm vào bộ âm; báo "Âm thay thế phải dài tối thiểu 0,05 giây".
- **m4b — mặc định phạm vi ở M2 khi chưa có tách nguồn (F-056):** **giữ** mặc định "Chỉ giọng" (theo quyết định chủ dự án) và áp **phương án dự phòng có báo**; để tránh báo dồn dập, lý do dự phòng "tách giọng chưa có trong phiên bản này" chỉ báo **một lần mỗi dự án** (vùng vẫn có chỉ báo phạm vi thực tế "toàn bộ âm"). Khi phiên bản có F-056, các vùng này **tự** được tách và chuyển sang Chỉ giọng thật (không cần người dùng làm lại). Kỳ vọng kiểm ở M2: phát/xuất vùng "Chỉ giọng" = Toàn bộ âm clip. Ngưỡng chất lượng "Chỉ giọng" (−20 dB / ±2 dB / 90%) chỉ kiểm từ khi có F-056.
- **"Không vỡ tiếng"/"không click"** đã có tiêu chí số ở mục 5; nghe kiểm theo PRD mục 6.3.

## Quy tắc nghiệp vụ & giới hạn
- Phạm vi tác động: vùng chỉ xử lý âm thanh **của chính clip chứa nó**; các track khác (nhạc nền, SFX) tại cùng thời điểm **không** bị ảnh hưởng (Q-F051-1 đã trả lời). Trong clip, phạm vi Chỉ giọng giữ lại nhạc/tiếng game có sẵn trong clip.
- Phi phá huỷ (NFR-07): file nguồn không bị sửa; xoá vùng là trở lại âm gốc.
- Thời lượng vùng: tối thiểu 20 ms; tối đa bằng phần đang dùng của clip.
- Số vùng: hỗ trợ tối thiểu **500 vùng/dự án** và **200 vùng/clip** mà thao tác timeline vẫn đạt hiệu năng F-005 (≥ 30 khung hình/giây giao diện).
- Cài đặt mức ứng dụng (áp dụng cho vùng mới, không đổi vùng đã có): kiểu xử lý mặc định, phạm vi tắt mặc định, âm thay thế mặc định, mức âm thay thế, mức giảm mặc định, độ dài fade. Preset theo creator (mục 4c) ghi đè kiểu xử lý mặc định (và tham số kèm) cho dự án gắn creator đó.
- Thứ tự xử lý âm của một clip: tách nguồn (F-056 hoặc tự tách cho vùng) → âm lượng clip (F-014) → vùng tắt tiếng/vùng nhạc (F-051/F-055) → trộn các track.
- Tách nguồn chạy **trên thiết bị, offline** (chủ dự án 2026-12-04); không gửi âm thanh lên máy chủ.
- **Mức coi như tắt** (từ thói quen chủ dự án đặt âm lượng 0,001 để tắt): một đoạn âm có mức ≤ **0,1%** (≈ −60 dB) so với gốc được coi là **đã tắt**. Áp dụng khi: (a) F-036 xét che chữ phụ đề — một đoạn clip ngắn ≤ **2 giây** (tạo bằng split, F-008) có âm lượng ≤ 0,1% được coi như vùng tắt tiếng mục đích "từ cấm" do người dùng tạo; (b) F-065 ghi nhận ứng viên tự học từ đoạn đó như từ vùng F-054; (c) danh sách vùng (mục 8) và tổng kết F-053 đếm các đoạn này là "vùng tắt tay (qua âm lượng)". *(Đề xuất BA để dữ liệu thói quen cũ không bị bỏ sót; Designer có thể gợi ý chuyển đoạn đó thành vùng F-051 bằng một thao tác.)*

## Trường hợp biên & lỗi
- Clip thiếu file nguồn: vùng vẫn được giữ; khi liên kết lại file, vùng áp dụng lại đúng vị trí nguồn (tách giọng chạy lại nếu cần).
- Liên kết lại (relink) sang file khác thời lượng ngắn hơn: vùng nằm ngoài thời lượng mới bị ẩn (không xoá), có thông báo số vùng bị ảnh hưởng.
- Vùng nằm sát mép clip: fade phía ngoài mép clip bị bỏ (không tác động sang clip kề bên).
- Clip bị reverse (F-011, v2): vùng phải theo đúng đoạn âm nguồn — ghi chú cho v2.
- Hai vùng trên 2 clip khác nhau chồng thời gian (ví dụ clip giọng và clip audio thu riêng): mỗi vùng xử lý clip của nó độc lập.
- Clip chỉ có giọng (không nhạc/game): phạm vi Chỉ giọng cho kết quả tương đương Toàn bộ âm clip; hợp lệ.
- Giọng streamer hát theo nhạc tại vùng: thành phần giọng (gồm cả lời hát nếu bộ tách xếp vào giọng) bị xử lý; lời hát của ca sĩ trong nhạc có thể bị xử lý theo (giới hạn đã biết của F-056) — chấp nhận ở MVP.
- Hết dung lượng khi lưu đệm tách giọng: vùng dùng Toàn bộ âm clip, báo rõ.

## Phụ thuộc
- F-005 (sóng âm, timeline), F-006 (undo), F-007 (preview), F-008 (split/trim), F-009 (tốc độ), F-014 (âm thanh clip, tách audio), F-023 (export), F-001 (lưu dự án), F-002 (định dạng file âm thay thế).
- F-056 (công nghệ tách nguồn cho phạm vi Chỉ giọng; nếu F-056 lùi sang v2 thì phạm vi Chỉ giọng lùi theo, MVP dùng phương án dự phòng Toàn bộ âm clip).
- Preset theo creator (mục 4c): danh sách creator của F-064 (M2), hồ sơ creator F-063 (M3); dự án cần thuộc tính "creator" (liên quan F-001, Q-F001-3).
- Được dùng bởi: F-053, F-054, F-055 (vùng mục đích "nhạc" — có fade riêng 0–2000 ms, không có kiểu Âm thay thế và phạm vi Chỉ giọng, xem F-055), F-057, F-036 (che chữ phụ đề theo vùng), F-065 (học từ vùng thủ công).

## Câu hỏi mở
- *(Đã trả lời 2026-12-04)* Q-F051-1: chỉ tác động clip chứa giọng; ưu tiên chỉ bỏ giọng, giữ nhạc/tiếng game. Q-F051-2: không làm mờ miệng. Q-F051-3: âm thay thế mặc định "piu", đổi được, import được.
- *(Đã trả lời 2026-12-04)* Q-15a: chủ dự án đồng ý F-056 có điều kiện theo hướng spike → vòng tối ưu → vẫn không đạt mới lùi v2; khi đó phạm vi Chỉ giọng cũng lùi sang v2 (MVP chỉ có Toàn bộ âm clip).
- *(Đã chốt 2026-12-05)* Q-27: kiểu xử lý từ tục đặt được riêng cho từng creator (preset theo creator); mặc định chung vẫn "piu" — mục 4c.
- *(Đã chốt 2026-12-05)* DQ-20 (câu hỏi thiết kế): preset xử lý từ tục theo creator **mang kèm tham số** (âm thay thế, mức %) — đề xuất BA ở mục 4c chuyển thành yêu cầu.

## Tình trạng cài đặt (2026-12-24, Windows)
**Đã có:** vùng che nằm trong clip theo thời gian nguồn nên đi theo khi dời, cắt, trim, nhân bản, tách tiếng; ba kiểu piu / tắt hẳn / giảm nhỏ (0–50 %), độ to âm thay thế −40…−6 dBFS; 5 âm có sẵn do engine tự tạo (piu, còi, vịt, lò xo, bíp); mỗi âm tiết một âm; fade 10 ms ngoài hai mép; vùng chạm nhau tự gộp; đổi kiểu cho mọi vùng; nghe thấy khi xem trước và trong video xuất; vẽ trên timeline.

**Chưa có:**
- Phạm vi "Chỉ giọng": chờ tách nhạc khỏi giọng (F-056). Hiện che **toàn bộ âm của clip** trong vùng, gồm nhạc nền và tiếng game; app có ghi chú.
- Nhập âm thay thế riêng, preset theo creator (mục 4c), kéo mép vùng trên timeline, nghe tạm không che.
