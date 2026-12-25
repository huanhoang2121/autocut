# F-055 Tắt tiếng / thay nhạc bản quyền theo vùng chọn
Ưu tiên: Must | Giai đoạn: MVP (mốc M2) | Trạng thái: Ready

> Ghi chú: tính năng bổ sung theo yêu cầu chủ dự án (2026-12-04): *"Cũng cần chức năng tắt tiếng nhạc vì clip hay có nhạc bản quyền."* Nhóm tính năng xử lý nhạc bản quyền được tách theo mức rủi ro:
> - **F-055 (tài liệu này):** thủ công theo vùng chọn, **không cần AI** — tái sử dụng cơ chế vùng tắt tiếng của F-051.
> - **F-056:** tách nhạc khỏi giọng nói bằng AI (giữ giọng, bỏ nhạc).
> - **F-057:** tự động phát hiện đoạn có nhạc để duyệt rồi áp dụng F-055/F-056 hàng loạt.
> - **F-058:** thư viện "nhạc của tôi" + trích xuất nhạc từ clip (nguồn nhạc thay thế, không cần mạng).
> - **F-059:** thư viện nhạc miễn phí online có thông tin giấy phép (nguồn nhạc thay thế, cần mạng).
> - **F-060 / F-061:** hồ sơ giọng người nói và lọc giữ giọng người nói, bỏ giọng ca sĩ khi thay nhạc (v2).
>
> Mọi số liệu là **đề xuất của BA**, cần xác nhận sau khi có dữ liệu mẫu (Q-16). Thiết bị tham chiếu: PRD mục 6.1.

## Bối cảnh
- Clip highlight (P2) cắt từ livestream/video dài thường có **nhạc nền bản quyền** phát cùng giọng streamer và tiếng game, **trộn chung trong một track âm thanh** của file nguồn. Đăng lên mạng xã hội, clip dễ bị nền tảng tắt tiếng, gỡ, hoặc không được kiếm tiền.
- Nhiều đoạn nhạc nằm ở chỗ **không có lời nói quan trọng**: đoạn mở đầu/chờ, đoạn chuyển cảnh, lúc streamer im lặng, hoặc đoạn donate/hiệu ứng phát nhạc. Với các đoạn này, cách nhanh nhất là **tắt hẳn hoặc giảm âm** cả đoạn, và nếu cần thì **thay bằng nhạc khác** mà người dùng có quyền dùng.
- Giới hạn của cách này: tắt cả đoạn thì **mất luôn giọng nói và tiếng game** trong đoạn đó. Khi nhạc nằm lẫn dưới giọng nói quan trọng, người dùng cần F-056 (tách nhạc).
- Khác với F-051 (đoạn ngắn 0,1–1,5 giây cho từ tục), vùng nhạc thường dài **vài giây đến cả phút**, cần **fade dài hơn** để không bị hụt tiếng đột ngột, và cần khả năng **thay nhạc**.

## Thuật ngữ
- **Vùng nhạc:** một vùng tắt tiếng của F-051 có **mục đích = "nhạc"** (để phân biệt với vùng **mục đích = "từ cấm"** của F-053/F-054). Dùng chung toàn bộ hành vi của F-051 (gắn với vị trí nguồn của clip, đi theo clip, undo, export…) trừ các điểm khác được nêu trong tài liệu này.
- **Nhạc thay thế:** một bài nhạc được đặt vào track audio đúng khoảng của vùng nhạc để lấp chỗ trống. Lấy từ **bộ chọn nhạc thay thế** gồm 3 nguồn: **Nhạc của tôi** (F-058), **Trích từ clip** (F-058), **Thư viện online** (F-059, khi có); ngoài ra import trực tiếp một file (F-002).

## User stories
- Là editor highlight, tôi muốn chọn một đoạn trên sóng âm có nhạc bản quyền và tắt hẳn đoạn đó, để clip không bị nền tảng tắt tiếng hay gỡ.
- Là editor highlight, tôi muốn chỉ giảm nhỏ nhạc thay vì tắt hẳn khi đoạn đó vẫn cần nghe không khí.
- Là editor highlight, tôi muốn thay đoạn nhạc bản quyền bằng một bản nhạc tôi có quyền dùng, để clip không bị im lặng khó chịu.
- Là editor, tôi muốn đoạn tắt nhạc có fade vào/ra mượt, không bị hụt tiếng đột ngột.
- Là editor, tôi muốn bấm "thay nhạc" ngay tại vùng vừa tắt và chọn bài từ nhạc của tôi, trích từ một clip, hoặc thư viện online, để không phải tìm file mỗi lần.
- Là editor, tôi muốn xem riêng danh sách các vùng nhạc (không lẫn với vùng tắt từ tục) để kiểm tra trước khi xuất.

## Acceptance criteria (Given/When/Then)
1. **Tạo vùng nhạc**
   - Given clip video có âm thanh (chưa tách) hoặc clip audio, When người dùng chọn một khoảng trên sóng âm của clip (kéo chọn) và chọn mục đích "nhạc", Then tạo một vùng nhạc trên clip đó.
   - Given playhead, When dùng thao tác "đánh dấu điểm đầu" tại 00:12:10 và "đánh dấu điểm cuối" tại 00:31:00 trên cùng một clip, Then tạo vùng nhạc 12,10 giây → 31,00 giây (desktop có phím tắt — Designer quyết). Nếu điểm cuối trước điểm đầu thì hai điểm được đổi chỗ.
   - Given vùng nhạc tạo ra vượt qua mép clip (khoảng chọn trải qua 2 clip), Then tạo **mỗi clip một vùng** cho phần nằm trong clip đó, cùng thiết lập; toàn bộ là 1 bước undo.
   - Given clip không có âm thanh (video không tiếng, ảnh, text), Then không tạo được vùng nhạc.
   - Thời lượng vùng nhạc: tối thiểu **0,5 giây**, tối đa bằng phần đang dùng của clip. Given kéo chọn < 0,5 giây với mục đích "nhạc", Then vùng được nới thành 0,5 giây quanh khoảng chọn (cắt theo mép clip) và thông báo ngắn.
   - Given một vùng tắt tiếng đã có (mục đích "từ cấm"), When người dùng đổi mục đích sang "nhạc" (hoặc ngược lại), Then vùng giữ vị trí, áp dụng quy tắc của mục đích mới (fade, kiểu xử lý hợp lệ); 1 bước undo.
2. **Kiểu xử lý của vùng nhạc**
   - Kiểu hợp lệ: **Tắt hẳn** (mặc định) và **Giảm âm lượng**. Kiểu "Âm thay thế" (tiếng "piu") và phạm vi "Chỉ giọng" của F-051 **không** áp dụng cho vùng nhạc (vùng nhạc luôn xử lý toàn bộ âm của clip; muốn giữ giọng thì dùng F-056).
   - **Tắt hẳn:** mức âm của clip trong vùng (sau fade) ≤ −90 dBFS (như F-051).
   - **Giảm âm lượng:** âm gốc trong vùng còn X% so với ngoài vùng; X chỉnh 0–50%, bước 5%, mặc định **10%**. Khi chọn kiểu này, hiển thị lưu ý: nhạc giảm nhỏ vẫn có thể bị nền tảng nhận diện (xem mục 8).
   - Given chọn nhiều vùng nhạc, When đổi kiểu xử lý hoặc mức giảm, Then áp dụng cho tất cả trong 1 bước undo.
3. **Fade của vùng nhạc** (khác F-051)
   - Mỗi vùng nhạc có độ dài fade riêng, mặc định **300 ms**, chỉnh **0–2000 ms**, bước 50 ms. Giá trị mặc định cho vùng mới chỉnh được ở mức ứng dụng.
   - Vị trí fade theo quy tắc F-051 mục 5: giảm dần **ngay trước** mép đầu, tăng dần **ngay sau** mép cuối; bên trong vùng đạt mức xử lý đầy đủ (nhạc không lọt ra ở mép).
   - Given vùng nhạc 10,00–20,00 giây, fade 300 ms, kiểu Tắt hẳn, Then tại 9,70 giây mức âm bằng mức gốc, tại 10,00 giây ≤ −90 dBFS; tại 20,00 giây ≤ −90 dBFS, tại 20,30 giây trở lại mức gốc; không có bước nhảy biên độ tức thời > 6 dB giữa 2 mẫu liền kề do xử lý gây ra.
   - Given fade dài hơn khoảng trống tới mép clip, Then phần fade bị cắt tại mép clip (không tác động sang clip kề bên).
   - Given tổng 2 × fade > khoảng cách giữa hai vùng nhạc liền nhau trên cùng clip, Then không tạo bước nhảy mức âm (chấp nhận âm giữa hai vùng không trở về đầy đủ — như F-051).
4. **Chồng / gộp với vùng khác**
   - Hai vùng nhạc chồng hoặc chạm mép trên cùng clip → gộp thành 1 (quy tắc F-051 mục 3); fade lấy theo vùng vừa tạo/kéo.
   - Given vùng nhạc chồng với vùng "từ cấm" trên cùng clip, Then **không gộp**; tại phần chồng, áp dụng xử lý **mạnh hơn** (thứ tự mạnh → yếu: tắt hẳn > âm thay thế > giảm âm lượng; giữa hai mức giảm lấy mức % thấp hơn). Tiếng "piu" (âm thay thế) của vùng "từ cấm" nằm trong vùng nhạc kiểu Tắt hẳn vẫn phát (người dùng chủ động chọn âm thay thế).
5. **Thay bằng nhạc khác** (nút "thay nhạc")
   - Given một vùng nhạc vừa tạo/đang chọn, Then có thao tác "thay nhạc" ngay tại vùng (không phải vào màn hình khác để tìm). Given clip đã áp dụng tách nhạc (F-056) cho cả clip hoặc cho vùng, Then cũng có thao tác "thay nhạc" cho khoảng đã tách, hành vi như dưới đây với khoảng = khoảng đã tách.
   - When bấm "thay nhạc", Then mở **bộ chọn nhạc thay thế** có các nguồn: **Nhạc của tôi** (F-058), **Trích từ clip** (F-058 — trích xong được dùng ngay và lưu vào Nhạc của tôi), **Thư viện online** (F-059; khi chưa có tính năng này hoặc mất mạng thì chỉ hiện nhạc đã tải), và **import file** (định dạng âm thanh theo F-002). Bộ chọn mở bằng nguồn dùng gần nhất.
   - When chọn một bài, Then:
     - Tạo 1 clip audio trên track audio (track trống gần nhất; không có thì tạo track mới — F-005) bắt đầu đúng tại mép đầu vùng (sai số 0 khung theo fps dự án), dài bằng vùng.
     - Clip nhạc thay thế có fade vào/ra bằng độ dài fade của vùng (F-021 nếu có; nếu F-021 chưa xong thì dùng fade tương đương trong chính tính năng này), âm lượng mặc định **100%** (chỉnh theo F-014).
     - Nếu vùng đang ở kiểu "Giảm âm lượng", vẫn cho thay (nhạc gốc nhỏ + nhạc thay thế chồng lên) kèm lưu ý.
     - Tạo vùng (nếu chưa có) + chèn clip nhạc thay thế là **1 bước undo**.
   - Given file nhạc thay thế ngắn hơn vùng (ví dụ nhạc 8 giây, vùng 20 giây), Then mặc định nhạc phát hết rồi fade ra tại cuối file; có tuỳ chọn **lặp lại** để lấp đủ vùng (điểm nối lặp có crossfade 100 ms).
   - Given file nhạc thay thế dài hơn vùng, Then dùng từ đầu file, cắt tại cuối vùng với fade ra.
   - Clip nhạc thay thế là **clip audio bình thường** sau khi tạo: trim, di chuyển, đổi âm lượng, xoá được (F-005, F-008, F-014). Ở MVP clip này **không liên kết** với vùng nhạc: di chuyển clip nguồn sau đó thì clip nhạc thay thế không tự đi theo (nhất quán với F-005 mục 7, Q-F005-1); danh sách vùng nhạc hiển thị cảnh báo "nhạc thay thế lệch vùng" khi hai bên không còn trùng khoảng thời gian (lệch > 1 khung).
   - Clip nhạc thay thế mặc định được **bỏ qua** khi quét từ cấm (F-053) và khi quét phát hiện nhạc (F-057).
   - Given chọn bài từ Thư viện online (F-059) có giấy phép **yêu cầu ghi công**, Then sau khi chèn, dự án ghi nhận bài này vào danh sách ghi công của dự án (F-059 mục 6) và hiển thị nhắc ngắn.
   - Given import trực tiếp một file (không qua F-058), Then file cũng được thêm vào Nhạc của tôi (có thể tắt trong cài đặt).
6. **Nguồn nhạc thay thế**: quản lý thư viện, trích xuất, thông tin giấy phép thuộc F-058 và F-059. F-055 chỉ yêu cầu bộ chọn hoạt động được **khi chỉ có F-058** (MVP) và tự có thêm nguồn online khi F-059 phát hành, không phải đổi luồng.
   - **Nhạc bị cấm (dùng chung toàn team — Q-31 đã chốt 2026-12-05):** bộ chọn nhạc thay thế **không hiển thị** bài thuộc danh sách nhạc bị cấm dùng chung (F-058 mục 6–7), kể cả bài cấm do thành viên khác đánh dấu và đã được nhập file/đồng bộ về máy. Given import trực tiếp một file trùng bài bị cấm, Then cảnh báo và mặc định không chèn (như F-058 mục 6 "chặn nhập lại").
7. **Hiển thị, danh sách vùng, nghe thử**
   - Vùng nhạc hiển thị trên sóng âm (F-005) **phân biệt được** với vùng "từ cấm" (Designer quyết).
   - Danh sách vùng của F-051 lọc được theo mục đích: tất cả / từ cấm / nhạc. Mỗi vùng nhạc hiển thị: thời điểm trên timeline, độ dài, kiểu xử lý, có nhạc thay thế hay không, cảnh báo lệch (nếu có), nguồn tạo (thủ công / F-057).
   - **Nghe thử vùng nhạc:** phát từ **2,0 giây trước** mép đầu tới **2,0 giây sau** mép cuối với xử lý đã áp dụng (gồm nhạc thay thế); với vùng dài hơn **10 giây**, chỉ phát 2,0 giây trước → 3,0 giây đầu vùng, rồi nhảy tới 3,0 giây cuối vùng → 2,0 giây sau (Designer có thể đề xuất cách khác, giữ mục tiêu nghe được cả hai mép). Bắt đầu phát ≤ 500 ms. Có "nghe bản gốc" để so sánh như F-051 mục 6.
8. **Lưu ý về bản quyền trên giao diện**
   - Given người dùng tạo vùng nhạc hoặc thêm nhạc thay thế **lần đầu** (mức ứng dụng), Then hiển thị thông báo lưu ý (có lựa chọn "không hiện lại"); thông báo vẫn xem lại được ở màn hình trợ giúp/thông tin của tính năng.
   - Câu chữ gợi ý (chủ dự án/team duyệt; **không cần bộ phận pháp lý duyệt** vì app dùng nội bộ — Q-17b đã trả lời 2026-12-04):
     - *"Tắt hoặc thay nhạc giúp giảm khả năng video bị nền tảng nhận diện nhạc bản quyền, nhưng **không đảm bảo** video sẽ không bị đánh dấu. Phần nhạc còn sót (kể cả khi đã giảm nhỏ) vẫn có thể bị phát hiện."*
     - *"Chỉ dùng nhạc thay thế mà bạn có quyền sử dụng. Autocut không kiểm tra bản quyền của file nhạc bạn tự thêm hoặc trích từ clip."*
9. **Undo, lưu, export**
   - Mỗi thao tác là 1 bước undo: tạo vùng nhạc; xoá (1 hoặc nhiều); kéo mép (khi thả tay); đổi kiểu/mức/fade; đổi mục đích; thay bằng nhạc (gồm chèn clip).
   - Vùng nhạc đi theo clip khi di chuyển/split/trim/tốc độ/nhân bản/tách audio/xoá đúng như F-051 mục 7. Fade tính theo thời gian timeline.
   - Export (F-023) áp dụng đúng mọi vùng nhạc và nhạc thay thế; mép vùng trong file xuất lệch ≤ **5 ms** so với timeline; preview khớp export.
   - Vùng nhạc và clip nhạc thay thế được lưu và khôi phục đầy đủ cùng dự án (F-001); thư viện Nhạc của tôi lưu ở mức ứng dụng (F-058).

**Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
- **m1 — đổi mục đích vùng "từ cấm" sang "nhạc"** khi vùng đang ở kiểu/phạm vi không hợp lệ cho vùng nhạc (kiểu Âm thay thế "piu", phạm vi Chỉ giọng): vùng chuyển sang kiểu **Tắt hẳn**, phạm vi **Toàn bộ âm clip**, fade mặc định của vùng nhạc (**300 ms**), độ dài tối thiểu theo vùng nhạc; app báo "Đã đổi sang Tắt hẳn — vùng nhạc không dùng âm thay thế/Chỉ giọng". Thao tác này là 1 bước undo. Đổi ngược từ "nhạc" sang "từ cấm": giữ kiểu Tắt hẳn, phạm vi theo mặc định mức ứng dụng của vùng từ cấm.
- **m1 — vùng nhạc ngắn hơn 0,5 giây sát mép clip:** app **nới vào phía trong clip** cho đủ 0,5 giây (giữ mép sát mép clip cố định); clip ngắn hơn 0,5 giây → vùng phủ toàn bộ clip. Không tạo vùng < 0,5 giây trong mọi trường hợp còn lại.

## Quy tắc nghiệp vụ & giới hạn
- Vùng nhạc chỉ xử lý âm thanh **của chính clip chứa nó** (như F-051; Q-F051-1 đã trả lời). Vì nhạc bản quyền nằm chung track với giọng/tiếng game, tắt vùng nhạc **cũng tắt giọng và tiếng game** trong khoảng đó — giao diện phải cho người dùng hiểu điều này (Designer quyết cách thể hiện) và gợi ý F-056 khi cần giữ giọng.
- Thứ tự xử lý âm thanh của một clip: (tách nhạc F-056 nếu có) → âm lượng clip (F-014) → vùng tắt tiếng/vùng nhạc (F-051/F-055) → trộn các track.
- Phi phá huỷ (NFR-07); không cần mạng, không cần AI.
- Số vùng: tính chung giới hạn của F-051 (≥ 500 vùng/dự án, ≥ 200 vùng/clip).
- Nhạc thay thế ở MVP lấy từ file người dùng tự cung cấp hoặc tự trích từ clip (F-058). Thư viện nhạc miễn phí online là F-059 (v2, phụ thuộc khảo sát nguồn — Q-18).

## Trường hợp biên & lỗi
- Clip nguồn bị tắt tiếng cả clip (F-014): vẫn tạo được vùng nhạc; nhạc thay thế vẫn phát (vì nằm trên track khác).
- Clip nguồn đổi tốc độ sau khi đã chèn nhạc thay thế: vùng co giãn theo (F-051 mục 7) còn clip nhạc thay thế không đổi → hiện cảnh báo "nhạc thay thế lệch vùng".
- Xoá clip nguồn: vùng nhạc bị xoá theo; clip nhạc thay thế **không** tự xoá (là clip độc lập); undo khôi phục vùng.
- File nhạc thay thế có định dạng không hỗ trợ/lỗi giải mã: báo lỗi theo F-002, không tạo clip, vùng nhạc (nếu vừa tạo) vẫn giữ.
- File nhạc thay thế có sample rate/kênh khác dự án: phát và export bình thường (chuyển đổi do Dev lo).
- Vùng nhạc bao toàn bộ clip: hợp lệ (tương đương tắt tiếng clip nhưng có fade và nhạc thay thế); không tự chuyển thành tắt tiếng clip của F-014.

## Ngoài phạm vi
- **Nhận diện bài hát cụ thể / kiểm tra bản quyền** với cơ sở dữ liệu nhạc (cần dịch vụ bên thứ ba, có chi phí và vấn đề pháp lý): **không làm ở MVP và v2**; xem xét cho v3 (Q-17).
- App **không đảm bảo** video sau xử lý không bị nền tảng đánh dấu bản quyền (xem mục 8 và PRD mục 8).
- Thư viện nhạc miễn phí online: thuộc F-059 (v2).

## Phụ thuộc
- F-051 (cơ chế vùng — bắt buộc), F-005 (sóng âm, track audio), F-002 (import nhạc), F-014 (âm lượng), F-018 (nhạc nền — dùng chung cách đặt clip audio), F-021 (fade — dùng lại nếu có), F-058 (nhạc của tôi, trích từ clip), F-006, F-007, F-023, F-001.
- Được dùng bởi: F-057 (áp dụng hàng loạt). Liên quan: F-056 (khi cần giữ giọng; dùng chung nút "thay nhạc"), F-059 (nguồn online, v2).

## Tình trạng cài đặt (2026-12-25, Windows)
**Đã có:** tạo vùng (công cụ `G`, `I`/`O` + `Shift+G`, menu chuột phải, hai tay nắm trên điện thoại), kéo mép, sửa nhiều vùng, tắt hẳn hoặc giảm, fade 0–2 giây, gộp vùng chạm nhau, đổi qua lại với vùng từ cấm; thay nhạc từ Nhạc của tôi hoặc trích mới, nghe thử với vùng, lặp, căn lại khi lệch; nghe vùng (`P`), nghe gốc (giữ `Q`); trợ lý AI dùng được trừ bài bị cấm. Chi tiết: `docs/03-architecture/m2-music-regions.md`.

**Đo trên file xuất:** trong vùng tiếng gốc dưới −80 dB, ngoài vùng giữ nguyên, nhạc thay phủ đúng vùng; đổi tốc độ clip rồi căn lại vẫn đúng.

**Chưa có / chưa kiểm:** chưa bấm tay trên app thật; mức fade mặc định chưa đổi được; giữ giọng khi tắt nhạc cần F-056; macOS/iOS chưa chạy.

## Câu hỏi mở
- *(Đã trả lời 2026-12-04)* Q-17b: câu chữ lưu ý không cần pháp lý duyệt (app nội bộ). Q-F051-1: vùng chỉ tác động clip chứa nó.
- Q-17a (chung, còn mở): nhận diện bài hát/kiểm tra bản quyền có xem xét cho v3 không.
- Q-16 (chung, còn mở): dữ liệu mẫu và cách anh đang xử lý nhạc bản quyền.
- *(Đã chốt 2026-12-05)* Q-31: danh sách nhạc bị cấm dùng chung cả team — áp vào bộ chọn nhạc thay thế (mục 6).
