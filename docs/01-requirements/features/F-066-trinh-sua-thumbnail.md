# F-066 Trình sửa thumbnail (lấy khung hình, mẫu bố cục, chữ, logo, xuất ảnh)
Ưu tiên: Should | Giai đoạn: MVP (mốc M3) | Trạng thái: Ready

> **Cập nhật 2026-12-30 (bản đầu đã code):** mục 1–5, 7–10 chạy trên Windows với engine thật, trừ các phần sau **chưa làm**: xoá nền người (mục 13, v2 — dùng PNG đã tách nền), cảnh báo chữ che mặt (mục 12), chọn nhiều lớp cùng lúc (mục 4), nhập/xuất mẫu ra file (mục 8), logo từ hồ sơ creator (mục 6, chờ F-046), "làm thumbnail" từ video vừa tải (mục 1, chờ F-062). Chi tiết: `docs/03-architecture/m3-thumbnail.md`.

> Ghi chú: yêu cầu mới của chủ dự án (2026-12-04): *"Muốn có chức năng tự tạo thumbnail cho talkshow, hoặc cho đúng link YouTube anh gửi: chọn 1 khoảnh khắc vui và 1 câu hỏi vui để làm thumb."* Trước đây team làm thumbnail trên một công cụ thiết kế online ở máy khác.
> Yêu cầu được tách 4 phần:
> - **F-066 (tài liệu này)** — trình sửa thumbnail **thủ công**: không cần AI, làm được sớm; là nơi mọi phương án thumbnail được dựng, sửa, xuất.
> - **F-067** — gợi ý khoảnh khắc vui (AI hình + âm, v2).
> - **F-068** — gợi ý câu chữ từ phụ đề (dựa F-036, v2).
> - **F-069** — tự tạo nhiều phương án thumbnail (ghép F-067 + F-068 + mẫu, v2).
>
> Xếp **Should M3**: không phụ thuộc AI, dùng lại thuộc tính chữ F-015 và thao tác biến đổi F-013/F-064; chưa Must vì team vẫn làm thumbnail bằng công cụ ngoài được (Q-23 hỏi chủ dự án vào M3 hay đầu v2).
> **Phần phụ thuộc skill thumbnail của chủ dự án** (phong cách, font, bố cục mẫu cụ thể, màu) được đánh dấu **[CHỜ SKILL]** — BA không tự đặt phong cách thay chủ dự án (Q-04).
> Mọi số liệu là **đề xuất của BA**. Thiết bị tham chiếu: PRD mục 6.1.
>
> **Cập nhật 2026-12-04 (đã nhận skill — phần thumbnail nằm trong skill talkshow của chủ dự án, không có skill thumbnail riêng):** thay các chỗ [CHỜ SKILL] bằng quy tắc thật: **2 mẫu mặc định** "Tâm sự đêm khuya" (mỗi phần talkshow) và "Thumbnail cả buổi live" (mục 7); quy tắc **ảnh người nói rất to** (đầu chạm mép trên, ngực tới đáy, mặt ~35–40% bề rộng), **chữ không che mặt/miệng**, **lật ảnh** khi hướng mặt quay ra khỏi chữ (mục 12); **2 dòng chữ cùng bề rộng, căn giữa** (mục 5); **xoá nền người** trên ảnh khung hình (mục 13 — chủ dự án dùng ở mọi thumbnail); xuất **PNG 1280×720**, đặt tên theo ngày live (mục 10). Font cụ thể của mẫu: chưa có trong skill (cần file mẫu gốc — Q-04 phần còn lại).
>
> **Cập nhật 2026-12-05 (chủ dự án chốt Q-29):** chữ thumbnail do **người dùng tự viết** (hoặc tự sửa từ câu trích của F-068); trình sửa **không** có chức năng tự viết lại/tóm tắt câu bằng mô hình ngôn ngữ — ngoài phạm vi.

## Bối cảnh
- P3 (talkshow) cần một thumbnail cho mỗi tập; P2 đôi khi cần cho video dài/highlight. Công thức của team: **một khoảnh khắc vui** (mặt người nói biểu cảm rõ, chiếm phần lớn ảnh) + **một câu hỏi/câu nói vui** viết chữ to có viền/nền + logo kênh/creator.
- Hiện phải tua tìm khung, chụp màn hình, chuyển sang công cụ thiết kế trên máy khác để ghép. Nhu cầu: làm ngay trong app, từ chính dự án hoặc video vừa tải bằng link (F-062), dùng lại mẫu của từng creator.

## Thuật ngữ
- **Thumbnail:** ảnh tĩnh đại diện video, xuất JPG/PNG.
- **Phương án:** một thiết kế thumbnail (canvas + các lớp). Một bộ thumbnail có nhiều phương án để so sánh.
- **Bộ thumbnail:** tập phương án gắn với **một dự án** (F-001).
- **Lớp:** phần tử trên canvas thumbnail: **lớp ảnh khung hình** (lấy từ video), **lớp chữ**, **lớp logo/ảnh** (file ảnh hoặc logo creator F-046), **lớp hình khối** (hình chữ nhật/bo góc dùng làm dải nền, khung).
- **Mẫu thumbnail:** bố cục + style đã lưu (vị trí/kích thước lớp theo % canvas, style chữ, màu, logo, nền), có tên và gắn **creator**; ô ảnh và ô chữ là **chỗ trống** để điền khoảnh khắc/câu chữ.

## User stories
- Là editor talkshow, tôi muốn dừng ở khung hình người nói đang cười trong dự án và đưa ngay khung đó vào thumbnail.
- Là editor, tôi muốn làm thumbnail cho video tải từ link YouTube mà không phải dựng dự án đầy đủ.
- Là editor, tôi muốn áp mẫu thumbnail của creator rồi chỉ việc thay ảnh và câu chữ.
- Là editor, tôi muốn kéo, phóng to, xoay ảnh và chữ, đổi font, màu, viền chữ cho nổi bật.
- Là editor, tôi muốn tạo vài phương án, xem cạnh nhau ở cỡ nhỏ như khi hiển thị trong danh sách video, rồi chọn phương án tốt nhất.
- Là editor, tôi muốn xuất JPG 1280×720 dưới giới hạn dung lượng của YouTube để tải lên ngay.

## Acceptance criteria (Given/When/Then)
1. **Mở trình sửa & nguồn**
   - Given dự án đang mở, When chọn "thumbnail", Then mở bộ thumbnail của dự án (tạo mới nếu chưa có).
   - Given video trong kho media hoặc vừa tải xong ở F-062 (lịch sử tải), When chọn "làm thumbnail", Then app tạo **dự án mới** chứa video đó (F-001, tỉ lệ theo video) và mở bộ thumbnail của dự án; nếu đang mở một dự án có video này thì hỏi dùng dự án hiện tại hay tạo mới. *(F-062 mục 6 thêm lựa chọn này khi có F-066.)*
   - Bộ thumbnail lưu cùng dự án (F-001), tự lưu như dự án; mở lại khôi phục đầy đủ.
2. **Lấy khung hình**
   - Given đang ở bất kỳ vị trí nào trên timeline, When chọn "lấy khung hình làm thumbnail", Then thêm lớp ảnh từ khung tại playhead, chính xác **đúng khung** (không lệch khung).
   - Hai chế độ lấy (mặc định **khung gốc**): **Khung gốc** — hình của clip ở **độ phân giải nguồn** (không qua proxy), không kèm phụ đề/chữ/hiệu ứng của dự án, chỉ áp xoay theo metadata; **Khung đã dựng** — đúng như preview (gồm bố cục vùng F-064, filter, chữ, phụ đề) ở độ phân giải dự án.
   - Trong trình sửa có thanh tua nguồn riêng để chọn khung khác cho lớp ảnh đang chọn: tua tự do, bước **±1 khung** và **±1 giây**; đổi khung giữ nguyên vị trí/kích thước/crop của lớp.
   - Lấy khung ≤ **1 giây** (nguồn 1080p H.264) và ≤ **2 giây** (nguồn 4K) trên thiết bị tham chiếu.
   - Lớp ảnh có **crop** (khoanh phần lấy từ khung, ví dụ chỉ mặt người nói) như F-013.
   - Lớp ảnh từ file ảnh trên thiết bị (định dạng ảnh F-002) cũng được.
3. **Canvas & kích thước**
   - Kích thước: **16:9 1280×720** (mặc định — kích thước thumbnail YouTube khuyến nghị), **9:16 1080×1920**, **1:1 1080×1080**. Đổi kích thước giữa chừng: lớp giữ vị trí tương đối theo % canvas, lớp ra ngoài khung có chỉ báo (như F-064 trường hợp biên).
   - Nền canvas: màu đơn / chuyển màu 2 điểm / ảnh / bản mờ của lớp ảnh chính (như F-004).
   - Hiển thị **lưới căn** và đường căn giữa; hút (snap) vào mép, tâm canvas và mép lớp khác (tắt được).
   - Có thể bật lớp phủ **vùng hay bị che** (ví dụ góc dưới phải nơi nền tảng hiện thời lượng video) để tránh đặt chữ — kích thước vùng: Dev/Designer xác nhận theo nền tảng; mặc định tắt.
4. **Thao tác lớp**
   - Mọi lớp: kéo di chuyển, phóng to/thu nhỏ **10–500%**, **xoay −180° đến +180°** (bước 1°, hút về 0°/±90° khi gần trong 3°), lật ngang/dọc, độ mờ 0–100%, thứ tự lớp (lên/xuống/trên cùng/dưới cùng), ẩn/hiện, khoá, nhân bản, xoá; nhập số chính xác vị trí/kích thước/góc.
   - Chọn nhiều lớp để di chuyển/căn hàng cùng lúc (Should).
   - Tối đa **20 lớp**/phương án; vượt thì chặn và báo.
   - Mỗi thao tác (khi thả tay) là **1 bước undo** (F-006), undo/redo riêng trong trình sửa thumbnail.
   - Kéo/phóng/xoay cập nhật ≥ **30 khung hình/giây** trên cả 4 thiết bị tham chiếu.
5. **Lớp chữ**
   - Thuộc tính chữ dùng F-015: font, cỡ, màu, **viền** (độ dày 0–30 px trên canvas 1280×720), bóng, **nền chữ** (màu, bo góc, lề), căn trái/giữa/phải, khoảng cách dòng, khoảng cách chữ; chữ hoa/thường.
   - Tô **màu riêng một phần chữ** (chọn một hoặc vài từ để đổi màu/cỡ) — **Must** cho trình sửa thumbnail (mẫu B "Live hằng ngày": các từ đầu đen, các từ cuối đỏ cam trong cùng một dòng — mục 7). Sửa nội dung một từ giữ nguyên màu của từ đó.
   - **Tô chuyển màu (gradient) cho chữ**: 2 điểm màu, hướng chỉnh được (mẫu B "Live hằng ngày", các từ cuối).
   - **Lớp viền/bóng đi kèm:** mỗi lớp chữ có thể có viền đen dày và/hoặc **bóng khối** (bản sao chữ màu tối lệch phía sau); sửa nội dung lớp chữ thì viền/bóng **tự cập nhật theo** (trong công cụ hiện tại chủ dự án phải sửa hai lớp riêng — nguồn lỗi hay gặp).
   - **Căn bằng bề rộng nhiều dòng:** chọn 2+ lớp chữ (hoặc các dòng trong một lớp) → thao tác "cùng bề rộng": app chỉnh **cỡ chữ** từng dòng để mọi dòng có **cùng bề rộng** với dòng chọn làm chuẩn (lệch ≤ **2 px** trên canvas 1280×720) và căn giữa theo cùng trục. Chế độ "giữ cùng bề rộng" khi bật thì sửa chữ vẫn giữ bề rộng.
   - **Chữ cong** (độ cong chỉnh được, mặc định 0) — cần cho mẫu B.
   - Tự xuống dòng theo chiều rộng hộp chữ hoặc xuống dòng thủ công; tối đa **120 ký tự**/lớp chữ.
   - Hiển thị đúng dấu tiếng Việt (Unicode NFC), dấu trên/dưới **không bị cắt** kể cả khi viền dày và khoảng cách dòng nhỏ nhất.
   - Given chữ người dùng gõ khớp danh sách từ cấm (F-052, cùng quy tắc khớp), Then đánh dấu "cần xem" kèm thao tác **che** (thay mỗi âm tiết bằng chữ thay thế F-036 mục 7, mặc định "piu") hoặc **bỏ qua**; không tự che, không chặn xuất.
6. **Logo & ảnh**
   - Thêm logo creator từ preset F-046 (khi có) hoặc file ảnh PNG/JPG (PNG giữ nền trong suốt).
   - Trước khi có F-046: logo đã dùng được nhớ trong mẫu thumbnail của creator (mục 8).
7. **Mẫu bố cục có sẵn** *(Đã chốt 2026-12-24 — chủ dự án gửi 7 thumbnail mẫu; thay hai mẫu tả theo skill trước đây. Số đo lấy từ ảnh mẫu, quy về canvas 1280×720, lệch vài px là bình thường. Dùng mẫu này trước, cần thì đổi sau.)*
   - Chữ mọi mẫu **in hoa**, sửa được. Tiêu đề dùng **Francois One**; nhãn dùng font ghi ở từng mẫu. "Cao chữ" = chiều cao chữ in hoa, không tính dấu.
   - **Mẫu A — "Tâm sự đêm khuya"** (từng phần của talkshow — F-063 mục 14):
     - Nền: ảnh tối theo chủ đề (mưa trên kính, bàn làm việc ban đêm…), phủ đen từ mép trái nhạt dần tới giữa khung.
     - Người đã **xoá nền**, rất to, nằm nửa phải, theo mục 12.
     - Tiêu đề 2 dòng, **trắng**, bóng mềm, **không viền**, căn trái x = 82; cao chữ 100; chân chữ dòng 1 y ≈ 335, dòng 2 y ≈ 488. Hai dòng **cùng cỡ**, bề rộng khoảng 440–510.
     - Nhãn "TÂM SỰ ĐÊM KHUYA": **Roboto đậm**, trắng, cao chữ 21, x = 73, chân chữ y ≈ 640.
     - Ví dụ: "NHÌN ĐỜI / MÀU XÁM", "16 TIẾNG / MỖI NGÀY".
   - **Mẫu B — "Live hằng ngày"** (cả buổi live):
     - Nền: ảnh theo chủ đề hoặc khung hình của buổi live, phủ kín khung; người đã xoá nền, rất to, ở giữa hoặc lệch phải.
     - Một dòng chữ ở phần dưới, giữa khung (y khoảng 460–640), hơi **cong võng xuống giữa**; rộng khoảng 820–1070.
     - Các từ đầu **đen**, 1–2 từ cuối **chuyển màu dọc** đỏ cam #F93209 (trên) → vàng cam #F5AA24 (dưới). Cả dòng **viền trắng** và **bóng khối đen** đổ xuống dưới.
     - Ví dụ: "SỨC MẠNH CỦA **TRI THỨC**", "CẢM GIÁC **MẠNH**".
   - **Mẫu C — "Đi cùng Pew"** (video ngoài trời):
     - Nền: một khung hình của video phủ kín khung, **không xoá nền người**; tối dần ở mép trái và mép phải.
     - Tiêu đề 2 dòng, **trắng**, bóng mềm, căn trái x ≈ 65–78, rộng 420–610. Cỡ chữ theo độ dài câu: câu ngắn cao chữ 95–112, câu dài khoảng 65. Khối chữ nằm giữa y 200 và 505.
     - Nhãn "ĐI CÙNG PEW": Francois One, trắng, bóng mềm, cao chữ 39, x = 73, chân chữ y ≈ 635; vị trí cố định.
     - Ví dụ: "ĐAM MÊ / TỐN KÉM", "NHIỆM VỤ TÂN THỦ / KHAI CẦN VIP 100".
   - Màn hình chọn mẫu hiện 3 mẫu này với ảnh xem trước dựng từ khung hình của dự án; khi chưa có khung hình thì dùng hình người dạng bóng. Không đưa ảnh thật của team vào app hay repo.
   - Francois One đã kèm app (OFL, đủ dấu tiếng Việt, 2026-12-24). Mẫu A và B cần xoá nền người (mục 13); trước khi có, người dùng nhập ảnh PNG đã tách nền.
   - Ngoài 3 mẫu trên, giữ tối thiểu **1 mẫu khung trống** cho mỗi kích thước 16:9, 9:16, 1:1 để người dùng tự dựng. Mỗi mẫu có chỗ cho logo (không bắt buộc dùng).
   - Mẫu A, B, C được cài sẵn gắn với **hồ sơ creator mẫu**; team nhân bản để làm mẫu cho creator khác.
   - Given áp mẫu, Then lớp ảnh/chữ hiện có được đưa vào ô tương ứng (ảnh **lấp đầy ô**, giữ tỉ lệ, phần thừa bị cắt, chỉnh lại được); ô trống hiển thị chỗ trống "chọn khung hình"/"nhập câu chữ"; áp mẫu là 1 bước undo; sau khi áp vẫn chỉnh tay mọi lớp.
8. **Mẫu thumbnail theo creator**
   - Lưu phương án hiện tại thành mẫu: tên (1–50 ký tự, không trùng trong cùng creator), **creator** (dùng chung danh sách creator với F-064), ảnh xem trước. Mẫu lưu: kích thước canvas, nền, các lớp (vị trí/kích thước/góc theo % canvas, style chữ, logo, hình khối); lớp ảnh khung hình và nội dung chữ lưu thành **chỗ trống** (tuỳ chọn giữ chữ cố định, ví dụ tên chương trình).
   - Danh sách mẫu lọc theo creator; đổi tên, nhân bản, xoá (hỏi xác nhận); tối thiểu **100 mẫu**; lưu **mức ứng dụng**.
   - **Nhập/xuất mẫu** ra file để chia sẻ trong team (Should), gồm file logo/ảnh dùng trong mẫu; font không có sẵn trên máy nhận → cảnh báo và thay font mặc định có dấu tiếng Việt.
   - Sửa mẫu không thay đổi phương án đã tạo trước đó.
9. **Nhiều phương án & so sánh**
   - Một bộ thumbnail có tối đa **12 phương án**; tạo mới (trống / từ mẫu / **nhân bản** phương án đang chọn để làm biến thể), đổi tên, xoá.
   - **Chế độ so sánh:** hiển thị 2–6 phương án cạnh nhau; xem ở **cỡ nhỏ** mô phỏng khi hiển thị trong danh sách video (chiều rộng **168 px** và **360 px**) và cỡ thật; đánh dấu một phương án **"đã chọn"**.
10. **Xuất**
    - Định dạng **JPG** (chất lượng 60–100, mặc định **90**) hoặc **PNG**; hệ màu sRGB; đúng kích thước canvas (1280×720 / 1080×1920 / 1080×1080).
    - **Giới hạn dung lượng** (ràng buộc nền tảng — **Dev xác nhận giới hạn hiện hành của YouTube**; đề xuất mặc định **≤ 2 MB**, cấu hình được ở mức ứng dụng): Given xuất JPG vượt giới hạn, Then app tự giảm chất lượng (không thấp hơn **70**) để vừa giới hạn và báo chất lượng thực tế; nếu vẫn vượt → báo và gợi ý giảm chi tiết/chọn kích thước khác, vẫn cho lưu nếu người dùng đồng ý. Given xuất PNG vượt giới hạn, Then cảnh báo và gợi ý chuyển JPG.
    - Ảnh xuất **khớp hiển thị trong trình sửa** (vị trí lớp lệch ≤ **2 px**, màu không khác biệt thấy được bằng mắt, chữ và dấu tiếng Việt giống hệt).
    - Thời gian xuất một phương án ≤ **2 giây** desktop tham chiếu (i5-1135G7), ≤ **4 giây** mobile tham chiếu (Galaxy S20 FE).
    - Xuất **nhiều phương án một lần** (chọn trong danh sách); không ghi đè file trùng tên. Desktop: chọn thư mục (nhớ lần trước, mặc định thư mục ngày live cạnh video nguồn); mobile: lưu vào thư viện ảnh/thư mục thiết bị.
    - **Tên file mặc định** (theo quy trình chủ dự án; mẫu tên cấu hình được trong hồ sơ creator): thumbnail phần talkshow `<MMDDYYYY>Talkshow_0N_Thumb.png` (N = số phần); thumbnail cả buổi live `<MMDDYYYY>_Thumb.png` — nếu tên này đã tồn tại thì dùng `<MMDDYYYY>_Live_Thumb.png`; ngoài ra = tên dự án + "_thumb_" + tên phương án. Ảnh khung hình đã chọn được lưu kèm `<tên thumbnail>_anh.png` (Should — để làm lại sau).
    - Định dạng mặc định của mẫu A/B: **PNG 1280×720** (chủ dự án xuất PNG); giới hạn dung lượng ở trên vẫn áp dụng.
    - Không chèn watermark của app.
11. **Offline**: toàn bộ tính năng chạy không cần mạng (NFR-05).
12. **Quy tắc ảnh người nói** (theo các lần chủ dự án sửa thumbnail 11272026, 11282026)
    - **Người rất to:** Given áp mẫu A/B với một khung hình, Then lớp ảnh được tự phóng/đặt sao cho đỉnh đầu **chạm mép trên** (khoảng cách ≤ **2%** chiều cao), phần ngực lấp tới **mép dưới**, bề rộng khuôn mặt ≈ **35–40%** bề rộng trang (cần nhận biết khuôn mặt — khi chưa có, người dùng tự chỉnh; thao tác "phóng theo mặt" là Should).
    - **Chữ không che mặt/miệng:** lớp chữ được đè lên tay đang giơ, nhưng **không** đè lên vùng mặt và miệng. Given lớp chữ chồng lên vùng mặt (khi app nhận biết được mặt), Then hiển thị cảnh báo trên canvas và trong danh sách phương án.
    - **Lật ảnh:** Given hướng mặt/cử chỉ của người quay **ra xa** ô chữ, Then app gợi ý "lật ngang" (khi nhận biết được hướng mặt); thao tác lật là 1 bước undo, giữ vị trí ô.
    - **Nhập vị trí/kích thước bằng số** (mục 4) phải có khoá tỉ lệ: Given khoá tỉ lệ bật, When nhập bề rộng, Then ảnh **co giãn đều**, không bị crop ngầm.
    - Không vẽ hộp đen che phần thừa của khung (ví dụ khung chat trên màn hình live) đè lên người — dùng **xoá nền** (mục 13) để bỏ phần thừa; chủ dự án đã gặp lỗi hộp đen cắt mất tóc.
13. **Xoá nền người trên lớp ảnh** (Should; giai đoạn đề xuất: **v2** cùng F-069, có thể kéo vào M3 nếu Dev đánh giá khả thi — Q-24)
    - Thao tác "xoá nền" trên lớp ảnh khung hình: giữ người (đầu, tóc, thân, tay), bỏ phần còn lại (nền, khung chat, lớp phủ màn hình live) thành trong suốt; chạy offline ≤ **5 giây**/ảnh 1920×1080 desktop tham chiếu (đề xuất).
    - Kết quả là phi phá huỷ: bật/tắt được, tinh chỉnh bằng cọ giữ/xoá (Should).
    - Chất lượng (đề xuất, bộ mẫu ≥ 30 khung hình talkshow): ≥ **90%** ảnh không mất tóc/tai/tay nhìn thấy được và không còn khung chat bên cạnh người, do người chấm đánh giá.
14. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
    - **m10 — PNG vượt giới hạn dung lượng:** app **không** tự đổi định dạng và **không** tự giảm chất lượng PNG; hiện cảnh báo "Ảnh PNG <x> MB vượt giới hạn <y> MB" với hai lựa chọn **Lưu PNG** (vẫn lưu đúng file PNG) / **Chuyển sang JPG** (áp quy tắc JPG ở trên). Giới hạn mặc định 2 MB (cấu hình được) cho tới khi Dev xác nhận giới hạn hiện hành của nền tảng.
    - **m10 — "màu không khác biệt thấy được":** theo PRD NFR-12 (ΔE2000 trung bình ≤ 3).
    - **m12 — nhận biết khuôn mặt ở M3:** **không bắt buộc** ở M3 (F-066 là trình sửa thủ công). Các quy tắc phụ thuộc nhận biết mặt (tự phóng theo mặt, cảnh báo chữ che mặt, gợi ý lật ảnh) là **Should**, đi cùng F-067 (v2); ở M3 Tester chỉ kiểm phần không cần nhận biết mặt (lật ảnh thủ công 1 bước undo, khoá tỉ lệ khi nhập số, không có hộp đen che). Nếu Dev làm sớm nhận biết mặt thì áp đúng tiêu chí mục 12.

## Quy tắc nghiệp vụ & giới hạn
- Phi phá huỷ: lấy khung hình không đổi file nguồn hay timeline dự án; thumbnail không ảnh hưởng export video (F-023).
- Lớp ảnh khung hình ghi nhớ **nguồn + thời điểm** để đổi khung/lấy lại ở độ phân giải cao; nếu file nguồn bị mất, lớp vẫn hiển thị bản đã lưu và báo "không đổi khung được".
- Cảnh báo chất lượng: Given lớp ảnh bị phóng đến mức **1 pixel nguồn > 2 pixel** trên canvas, Then hiện cảnh báo "ảnh có thể bị vỡ" (không chặn).
- Font: dùng bộ font có dấu tiếng Việt của F-015 (và font tự nhập nếu F-015 hỗ trợ). Màu và font mặc định của từng mẫu: mục 7. Font cụ thể của mẫu: chưa có trong skill — chủ dự án cung cấp file mẫu/font gốc (Q-04 phần còn lại); trước đó dùng font đậm có dấu tiếng Việt của F-015.
- **Mỗi phần talkshow một thumbnail** (mẫu A) + **một thumbnail cả buổi live** (mẫu B) là bộ chuẩn của một buổi live; thứ tự trong danh sách phương án: phần 01, phần 02…, rồi thumbnail cả buổi.
- Xoá nền người trên ảnh tĩnh: mục 13 (Should, đề xuất v2). Tách nền **video** vẫn thuộc F-041 (v3).
- ~~Có trên **cả 4 nền tảng** (theo quyết định phát hành cùng lúc)~~ → **Đã chốt 2026-12-05:** bắt buộc trên **iOS, macOS, Windows** (nền tảng chính); Android là nền tảng phụ — có khi có bản Android, không chặn phát hành; chỉ tiêu "mobile tham chiếu (Galaxy S20 FE)" ở mục 10 và "cả 4 thiết bị tham chiếu" ở mục 4 bắt buộc trên iPhone 15 Pro Max, mục tiêu mềm trên S20 FE (PRD mục 6.1 bản 0.13); trên điện thoại cho phép giao diện rút gọn (Designer quyết) nhưng đủ các thao tác mục 2–10.
- Nội dung chữ: người dùng gõ/sửa; nguồn gợi ý duy nhất là câu trích từ lời nói (F-068, v2). Không tự sinh/viết lại câu chữ (Q-29 đã chốt 2026-12-05).

## Ngoài phạm vi
- Tự viết lại/tóm tắt chủ đề thành chữ thumbnail bằng mô hình ngôn ngữ (Q-29, 2026-12-05) — tránh làm app nặng (NFR-10).

## Trường hợp biên & lỗi
- Khung tại playhead là khung đen/chuyển cảnh: vẫn lấy được; không tự né (F-067 mới lọc).
- Video HDR (nếu F-002 hỗ trợ): khung gốc chuyển về SDR sRGB khi đưa vào thumbnail.
- Video quay dọc làm thumbnail 16:9: lớp ảnh lấp đầy ô theo chiều rộng, người dùng chỉnh crop.
- Chữ rỗng: lớp chữ rỗng không hiển thị khi xuất; chỗ trống mẫu chưa điền → cảnh báo trước khi xuất ("còn ô chưa điền"), vẫn cho xuất.
- Thiếu bộ nhớ khi xuất nhiều phương án: xuất lần lượt, báo phương án lỗi, không tạo file hỏng.
- Đóng app khi đang sửa: khôi phục theo NFR-03.

## Phụ thuộc
- F-001 (lưu cùng dự án), F-002 (ảnh/video nguồn), F-007 (khung tại playhead), F-013 (biến đổi, crop), F-015 (thuộc tính chữ, font), F-004 (kiểu nền), F-006 (undo), F-062 (video từ link), F-052 + F-036 mục 7 (che từ cấm trong chữ).
- Dùng chung danh sách creator với F-064. Liên quan: F-046 (logo creator, v2), F-041 (tách nền, v3), F-049 (template dự án).
- Được dùng bởi: F-067, F-068, F-069 (gợi ý và tự tạo phương án đổ vào trình sửa này).
- Quy tắc thumbnail lấy từ skill talkshow của chủ dự án (mục 7, 12, 13); font gốc chờ file mẫu.

## Câu hỏi mở
- Q-23: F-066 (trình sửa thủ công) vào **MVP M3** như đề xuất, hay để đầu v2 cùng phần gợi ý?
- Q-24 (cập nhật): skill cho thấy chủ dự án **xoá nền người ở mọi thumbnail** → BA đề xuất làm "xoá nền ảnh tĩnh" (mục 13) ở **v2** cùng F-069 (hoặc M3 nếu Dev đánh giá khả thi). Anh chốt giai đoạn?
- Q-04 (phần còn lại): file mẫu/font gốc của mẫu "Tâm sự đêm khuya" và mẫu thumbnail cả buổi live.
- *(Đã chốt 2026-12-05)* Q-29: chữ thumbnail do người dùng tự viết; không tự viết lại bằng mô hình ngôn ngữ.
