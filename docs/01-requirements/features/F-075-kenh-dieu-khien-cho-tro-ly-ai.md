# F-075 Kênh điều khiển cho trợ lý AI và script (điều khiển app đang mở, cập nhật realtime)
Ưu tiên: Should | Giai đoạn: **MVP (M2)** *(Đã chốt 2026-12-09 — Q-F075-1)* | Nền tảng: **Windows, macOS** (máy tính); iOS/Android không có ở MVP | Trạng thái: **Ready** *(các số liệu còn ghi "đề xuất BA" là tiêu chí tạm cho Tester tới khi chủ dự án chốt)*

> **Đã chốt 2026-12-09 (chủ dự án chốt "theo đề xuất" Q-F075-1 … 6, cùng ADR-012):**
> - Mốc **M2**, chỉ **Windows + macOS**.
> - Kênh nằm **trong app** (đi qua cùng đường lệnh engine như thao tác tay); chỉ **IPC cục bộ** (named pipe / unix socket), **không mở cổng HTTP/TCP** ở bản đầu; mặc định tắt, có token.
> - AI **tự xuất video không cần hỏi** (không ghi đè file). **Cần người dùng xác nhận:** xoá **≥ 10 clip** hoặc **> 30% thời lượng** timeline trong một lệnh/nhóm lệnh, **đổi khung hình (tỉ lệ) hoặc fps** dự án, **mở dự án khác**. Chưa có chế độ chạy lô nhiều dự án.
> - AI **chỉ undo bước do AI tạo**. Nhiều bước = **một nhóm lệnh nguyên tử, 1 bước undo**; **không** có giao dịch AI nhiều lượt giữ khoá — kênh **không bao giờ khoá** thao tác của người dùng.
> - Kết nối mới **không cần bấm "Cho phép"** (token là đủ); có tuỳ chọn bật "hỏi khi có kết nối mới".
> - AI **được đọc phụ đề/transcript và các chỗ từ tục đã gắn cờ**; có lệnh **nhập media** ngay đợt đầu.
> - **Không** điều khiển từ máy khác, **không** chế độ không giao diện ở MVP.

> **Yêu cầu mới của chủ dự án (2026-12-09, nguyên văn):** "A muốn thêm chức năng terminal cho các AI như e truy cập để chỉnh sửa timeline, k cần đóng app, chỉnh sửa và hiển thị realtime".
>
> Diễn giải (PM/BA):
> 1. App **đang mở** có một **kênh điều khiển cục bộ** cho trợ lý AI chạy trong terminal (ví dụ trợ lý lập trình dạng dòng lệnh) và cho script của team.
> 2. Qua kênh này, AI **đọc được trạng thái** dự án đang mở (timeline, clip, phụ đề, vùng tắt tiếng, playhead…) và **chạy các lệnh chỉnh sửa giống người dùng làm tay** (cùng bộ lệnh của engine — `docs/03-architecture/engine-api.md` §6.3 và các lệnh thêm ở các mốc sau).
> 3. Thay đổi **hiện ngay trên giao diện** (timeline, preview) — không phải đóng app, không phải mở lại dự án.
>
> **Cách truy cập (Đã chốt 2026-12-09 — chi tiết kỹ thuật ở `docs/03-architecture/adr/012-ai-control-channel.md`):**
> - (1) **MCP** — trợ lý AI có hỗ trợ MCP (Model Context Protocol) kết nối tới app đang mở (qua CLI làm cầu nối, theo ADR-012), thấy danh sách lệnh như "công cụ".
> - (2) **Công cụ dòng lệnh `autocut`** (CLI) gửi lệnh tới app đang chạy — dùng cho script và cho trợ lý AI không hỗ trợ MCP.
> - Cả hai **dùng chung một giao thức và một danh mục lệnh**; kết quả, mã lỗi, quy tắc an toàn giống hệt nhau. Kết nối chỉ qua IPC cục bộ, không qua HTTP.

## Bối cảnh
- Hai skill quy trình của chủ dự án (`talkshow-pewpew`, `huan-vlog-capcut`) hiện để trợ lý AI **ghi thẳng vào file dự án của một app edit video khác**, với điều kiện bắt buộc **app đó phải đóng** trong lúc ghi (skill kiểm tra tiến trình, yêu cầu người dùng thoát app, sao lưu thư mục dự án trước). Hệ quả: mỗi vòng "AI sửa → người xem lại → AI sửa tiếp" phải đóng/mở app; không xem được kết quả ngay; ghi sai định dạng có thể làm hỏng dự án.
- Việc AI làm trong skill: dựng timeline từ nguồn (chèn clip, cắt biên theo mốc từ), chèn chữ câu hỏi, tạo vùng tắt tiếng sát âm tiết, keyframe âm lượng nhạc, xuất từng clip `<MMDDYYYY>_HLxx`, "chỉnh nhạc lại cho khớp" sau khi người dùng tự sửa. Tất cả đều là lệnh chỉnh sửa có sẵn hoặc sẽ có trong engine Autocut (F-005, F-008, F-014, F-015, F-051, F-054, F-071, F-023, F-074).
- Autocut **khoá dự án khi đang mở** (engine §6.6) — tiến trình khác không ghi được file dự án. F-075 là **cách được hỗ trợ** để công cụ bên ngoài sửa dự án khi app đang mở. Sau này skill có thể chuyển sang điều khiển Autocut trực tiếp qua F-075 (viết lại skill là việc của chủ dự án/PM, ngoài phạm vi F-075).
- Người dùng là thành viên team (app nội bộ); trợ lý AI chạy trên **cùng máy** với app.

## User stories
- Là chủ dự án, tôi muốn trợ lý AI trong terminal dựng/sửa timeline của dự án tôi đang mở trong Autocut và thấy thay đổi ngay trên màn hình, để không phải đóng/mở app sau mỗi lượt AI sửa.
- Là editor highlight, tôi muốn AI tạo vùng tắt tiếng, chèn chữ câu hỏi, cắt biên clip trong khi tôi vừa xem preview vừa duyệt, để sửa lại ngay chỗ AI làm chưa đúng.
- Là editor, tôi muốn mọi thay đổi do AI làm **hoàn tác được** bằng undo như thao tác tay, để yên tâm cho AI sửa.
- Là editor, tôi muốn **biết rõ lúc nào AI đang điều khiển** và xem **nhật ký** AI đã làm gì, để kiểm soát.
- Là chủ dự án, tôi muốn kênh này **tắt mặc định**, chỉ nhận kết nối **từ chính máy tôi** và **cần mã truy cập**, để máy khác/chương trình lạ không điều khiển được app.
- Là trợ lý AI, tôi muốn **tự khám phá** danh sách lệnh (tham số, giới hạn, ví dụ), **chụp khung hình preview** để "nhìn" kết quả, và nhận **kết quả/lỗi có cấu trúc**, để tự sửa lệnh mà không cần người dùng giải thích.
- Là người viết script của team, tôi muốn gọi `autocut <lệnh>` từ terminal và nhận JSON + mã thoát rõ ràng, để ghép vào quy trình tự động.

## Acceptance criteria (Given/When/Then)
> Quy ước: "desktop tham chiếu" theo PRD mục 6.1 (MacBook Pro M1 16 GB và laptop i5-1135G7 16 GB, số liệu đặt theo máy yếu hơn). "Lệnh sửa" = lệnh làm thay đổi nội dung dự án; "lệnh đọc" = không thay đổi. Ví dụ tên lệnh trong mục này chỉ để minh hoạ, tên thật do Dev đặt.

### A. Bật/tắt và an toàn kết nối
1. **Mặc định tắt.** Given app vừa cài (hoặc chưa từng bật kênh), When một client (CLI hoặc MCP) cố kết nối, Then kết nối thất bại; CLI báo *"Autocut chưa bật kênh điều khiển (Cài đặt → Kênh điều khiển cho AI)"* và thoát với mã lỗi riêng (khác 0); app không hiện gì và không ghi nhận dữ liệu nào.
2. Given người dùng bật kênh trong Cài đặt, Then trong ≤ **2 s** kênh nhận kết nối; trạng thái bật/tắt được **nhớ qua các lần mở app** (đề xuất BA).
3. Given kênh đang bật và có client kết nối, When người dùng tắt kênh, Then trong ≤ **1 s** mọi kết nối bị đóng, lệnh đang xếp hàng bị huỷ (client nhận lỗi `channel_disabled`), lệnh đang chạy dở **chạy hết hoặc không áp dụng gì** (không để dự án nửa vời).
4. **Chỉ cục bộ.** Given kênh đang bật, When một máy khác trong cùng mạng LAN/Wi-Fi thử kết nối tới máy chạy app (bằng địa chỉ IP của máy, mọi cổng app mở), Then không kết nối được. Kênh chỉ nhận kết nối từ chính máy qua **IPC cục bộ (named pipe trên Windows / unix socket trên macOS)**; khi kênh bật, app **không mở cổng TCP/HTTP nào** cho kênh (Tester kiểm bằng danh sách cổng đang nghe của hệ điều hành — Đã chốt 2026-12-09).
5. **Mã truy cập (token).** Given kênh bật lần đầu, Then app tạo token ngẫu nhiên (khó đoán, ≥ 128 bit ngẫu nhiên — đề xuất BA); token hiện trong Cài đặt ở dạng **che** (bấm để hiện), có nút **sao chép** và **tạo mã mới**.
6. Given client gửi lệnh **không có token hoặc sai token**, Then lệnh bị từ chối với lỗi `unauthorized`, **không** trả bất kỳ dữ liệu dự án nào; sai **5 lần trong 60 s** từ cùng nguồn → chặn kết nối mới **60 s** (đề xuất BA) và ghi vào nhật ký.
7. Given người dùng bấm **tạo mã mới**, Then token cũ hết hiệu lực ngay; mọi kết nối đang dùng token cũ bị đóng trong ≤ **1 s**.
8. **CLI tự tìm app.** Given kênh đang bật, When người dùng (cùng tài khoản hệ điều hành) chạy `autocut status` mà không truyền địa chỉ/token, Then CLI tự tìm được app đang chạy và kết nối (thông tin kết nối được app để ở chỗ **chỉ tài khoản hệ điều hành hiện tại đọc được** — Dev chọn cách). Tài khoản hệ điều hành khác trên cùng máy **không** tự lấy được token.
8a. **Không cần bấm "Cho phép" khi kết nối** (Đã chốt 2026-12-09 — Q-F075-6): client có token đúng được kết nối ngay. Cài đặt có tuỳ chọn **"Hỏi khi có kết nối mới"** (mặc định **tắt**); khi bật, mỗi kết nối mới hiện hộp thoại *"<tên client> muốn kết nối. Cho phép / Từ chối"*; không bấm trong **60 s** → từ chối; client nhận `denied` (`reason: "user"` khi bấm Từ chối, `reason: "timeout"` khi hết giờ).
9. Cài đặt có **hướng dẫn kết nối** sao chép được: lệnh CLI mẫu và đoạn cấu hình mẫu để thêm Autocut vào trợ lý AI hỗ trợ MCP (nội dung do Dev/Designer viết).

### B. Chỉ báo và nhật ký
10. Given có ≥ 1 client đang kết nối, Then app hiện **chỉ báo "AI đang điều khiển"** luôn nhìn thấy được ở màn dựng và màn danh sách dự án, kèm **tên client** (client tự khai, ví dụ "Claude Code", "script xuất lô") và số kết nối; khi không còn kết nối, chỉ báo biến mất trong ≤ **1 s**.
11. Given chỉ báo đang hiện, When người dùng bấm **"Ngắt kết nối"** (trên chỉ báo hoặc trong Cài đặt), Then mọi client bị ngắt trong ≤ **1 s** (kênh vẫn bật, client có thể kết nối lại); muốn chặn hẳn thì tắt kênh (AC 3).
12. Given AI vừa chạy một lệnh sửa, Then các đối tượng bị đổi (clip, chữ, vùng tắt tiếng…) được **làm nổi bật** trên timeline ≥ **1,5 s** (cách hiển thị do Designer quyết) để người dùng nhận ra chỗ AI vừa sửa.
13. **Nhật ký thao tác:** mỗi lệnh nhận qua kênh (kể cả lệnh đọc, lệnh bị từ chối) có một dòng: thời điểm (đến giây), tên client, tên lệnh, tóm tắt tham số (≤ 200 ký tự), kết quả (thành công / mã lỗi), nhãn bước undo nếu có. Xem được trong app khi đang có hoặc đã hết kết nối; giữ **≥ 1000 dòng gần nhất** trong phiên app (đề xuất BA); **xuất ra file văn bản** được. Nhật ký **không** chứa token và không chứa nội dung media.
14. Lệnh đọc liên tục (ví dụ AI hỏi trạng thái mỗi giây) được phép **gộp dòng** trong nhật ký (ví dụ "status × 30 trong 30 s") để không che lệnh sửa (đề xuất BA).

### C. Đọc trạng thái
15. Given kênh bật, When client gửi lệnh **trạng thái**, Then nhận JSON gồm tối thiểu: phiên bản app, phiên bản giao thức, có dự án đang mở hay không; nếu có: id, tên, tỉ lệ khung, fps, thời lượng, **revision** (số phiên bản thay đổi), vị trí playhead, đối tượng đang chọn, đang phát hay dừng, **người dùng có đang thao tác dở hay không** (AC 27), các tác vụ đang chạy (xuất, nhận dạng…) kèm tiến độ.
16. Given dự án đang mở, When client đọc **toàn bộ dự án**, Then nhận đủ: track, clip (media, vị trí, in/out nguồn, tốc độ, biến đổi, âm lượng/tắt tiếng, keyframe âm lượng nếu có), chữ, phụ đề/transcript (đoạn + mốc từng từ nếu có — Đã chốt 2026-12-09: AI được đọc), **các chỗ từ tục đã gắn cờ** (kết quả quét F-053 kể cả mục "cần xem", mục từ khớp, trạng thái đã duyệt/bỏ qua — Đã chốt 2026-12-09), vùng tắt tiếng (kiểu, phạm vi, mép), clip con (mã HL, title, trạng thái xuất — khi có F-074), media (đường dẫn file trên máy, thời lượng, độ phân giải, fps, có âm thanh, trạng thái online/offline). Dữ liệu **cùng nội dung** với những gì giao diện đang hiển thị tại cùng revision.
17. Client đọc được **một phần** (một đối tượng theo id, một khoảng thời gian, chỉ phụ đề, chỉ vùng tắt tiếng) để không phải tải cả dự án lớn.
18. **Thời gian phản hồi (desktop tham chiếu, đề xuất BA):** lệnh trạng thái ≤ **100 ms**; đọc toàn bộ dự án 200 clip ≤ **300 ms**; đọc phụ đề dự án 3000 đoạn ≤ **1 s**.
19. **Đơn vị thời gian dễ dùng cho AI:** mọi thời điểm/thời lượng trong lệnh và kết quả dùng được ở đơn vị **giây** (số thập phân, chính xác tới mili-giây); app làm tròn về lưới khung hình như khi thao tác tay và trả lại giá trị **sau khi làm tròn** (đề xuất BA; đơn vị nội bộ khác do Dev quyết).
20. Không có dự án nào đang mở → lệnh đọc dự án và lệnh sửa trả lỗi `no_project_open`; lệnh trạng thái vẫn chạy.

### D. Lệnh chỉnh sửa và hiển thị realtime
21. **Cùng bộ lệnh với thao tác tay:** mọi lệnh sửa trong danh mục lệnh engine của mốc hiện hành (M1: dự án, **nhập media từ đường dẫn file trên máy — có ngay đợt đầu (Đã chốt 2026-12-09)**, clip insert/move/trim/split/delete/duplicate, biến đổi, crop, fit, âm lượng, tắt tiếng, tách audio, track…; M2: tốc độ, vùng tắt tiếng, chữ, bố cục, nền…; M3: phụ đề, tách nguồn, keyframe âm lượng…) **dùng được qua kênh**, trừ các lệnh bị chặn hoặc cần xác nhận ở mục F. Lệnh mới thêm vào engine ở mốc sau **tự có** trên kênh (không cần đợi làm riêng), trừ khi Dev ghi rõ lý do loại trừ.
22. **Cùng quy tắc nghiệp vụ:** Given cùng tham số, When lệnh chạy qua kênh, Then kết quả **giống hệt** khi người dùng làm tay (kẹp, làm tròn khung, giới hạn track, độ dài tối thiểu 0,1 s…) và lỗi trả **cùng mã lỗi nghiệp vụ** của engine (ví dụ `clip_too_short`, `track_limit`, `volume_out_of_range`).
23. **Realtime:** Given dự án đang mở trên màn dựng, When lệnh sửa thành công, Then timeline, bảng thuộc tính và preview hiển thị thay đổi trong ≤ **300 ms** kể từ lúc app nhận lệnh (desktop tham chiếu; cùng chỉ tiêu F-006 AC 1); người dùng **không** phải đóng/mở lại dự án hay bấm làm mới.
24. Thay đổi qua kênh được **tự lưu** như thao tác tay (F-001: mất tối đa 5 s khi app tắt đột ngột).
25. **Kiểm tra phiên bản (chống sửa trên dữ liệu cũ):** lệnh sửa có thể gửi kèm **revision mong đợi**; Given revision hiện tại khác (ví dụ người dùng vừa sửa tay), Then lệnh **không** áp dụng, trả lỗi `revision_conflict` kèm revision hiện tại. Không gửi revision mong đợi → lệnh chạy trên trạng thái hiện tại.
26. Kết quả lệnh sửa thành công gồm tối thiểu: `ok`, revision mới, có thay đổi hay không, id đối tượng tạo/đổi/xoá, giá trị đã bị kẹp/làm tròn (nếu có), nhãn bước undo.

### E. Undo, xung đột với thao tác tay
27. **Mỗi lệnh sửa = 1 bước undo**, nhãn có tiền tố nhận ra được là AI (ví dụ *"AI (Claude Code): Cắt clip"*). Given AI chạy lệnh X, When người dùng bấm undo trong app, Then X được hoàn tác như thao tác tay (F-006 AC 1–3).
28. **Nhóm lệnh = 1 bước undo (Đã chốt 2026-12-09):** client gửi được một **nhóm lệnh** (tối đa **1000 lệnh**/nhóm — theo ADR-012) kèm nhãn; lệnh sau trong nhóm dùng được kết quả của lệnh trước (ví dụ id clip vừa tạo); Given nhóm chạy, Then **hoặc tất cả thành công, hoặc không lệnh nào được áp dụng** (lỗi trả về chỉ rõ lệnh thứ mấy hỏng và mã lỗi); thành công → đúng **1** bước undo; giao diện cập nhật **một lần** sau khi cả nhóm xong (không nhấp nháy từng lệnh). Ví dụ: tạo 40 vùng tắt tiếng một lần → undo 1 lần là bỏ cả 40.
29. Lệnh có `changed:false` (hợp lệ nhưng không đổi gì) **không** tạo bước undo (giống engine §6.2).
30. **Undo/redo từ AI:** client gọi được undo/redo; Given bước trên cùng của lịch sử **không** do chính client đó tạo (người dùng hoặc client khác làm), Then lệnh undo của AI bị từ chối với lỗi `undo_not_owned` — **không** có cách nào để AI undo bước của người dùng, kể cả xin xác nhận (Đã chốt 2026-12-09 — Q-F075-3). Redo cùng quy tắc (chỉ redo bước do chính client đó tạo).
30a. **Không khoá thao tác người dùng (Đã chốt 2026-12-09):** kênh **không** có "giao dịch AI nhiều lượt" (AI mở giao dịch, gửi nhiều lệnh qua nhiều lượt, rồi mới chốt) và **không** có chế độ nào khoá thao tác sửa của người dùng trong lúc AI làm việc. Muốn nhiều thay đổi thành một bước, AI dùng nhóm lệnh nguyên tử (AC 28). Given AI đang gửi lệnh liên tục, When người dùng kéo/cắt/gõ, Then thao tác tay luôn làm được ngay (không hộp thoại chờ, không bị chặn).
31. **Người dùng đang thao tác dở** (đang kéo clip/mép trim/thanh trượt, đang gõ trong ô chữ chưa xác nhận, đang có hộp thoại sửa đổi dự án mở): Given AI gửi lệnh sửa, Then lệnh được **xếp hàng** và chạy ngay sau khi người dùng thả tay/xác nhận; nếu sau **5 s** người dùng vẫn đang thao tác → lệnh bị huỷ, trả lỗi `user_busy` kèm gợi ý thời gian thử lại (`retryAfterMs`) — theo ADR-012. Nhóm lệnh chờ/huỷ **cả nhóm** (không chạy một phần). Thao tác dở của người dùng **không bao giờ** bị lệnh AI cắt ngang hay huỷ. Lệnh đọc luôn chạy ngay.
32. Hàng đợi mỗi client tối đa **20** lệnh; vượt → lỗi `queue_full` (theo ADR-012). Lệnh từ nhiều client được chạy **lần lượt** theo thứ tự nhận, không xen kẽ trong một nhóm lệnh.
33. Kênh không làm giật app: Given client gửi liên tục **20 lệnh sửa/giây** trong 60 s trên dự án 1080p30, Then preview đang phát vẫn đạt NFR-02 (rớt ≤ 5% khung) và thao tác tay vẫn phản hồi. Giới hạn mỗi client: **≤ 50 lệnh/giây** (mỗi lệnh trong nhóm tính 1); vượt → `rate_limited` kèm `retryAfterMs` (theo ADR-012).

### F. Thao tác nguy hiểm và dữ liệu ngoài dự án
34. **Không cho phép qua kênh** (luôn trả `not_allowed`, kể cả có token): xoá dự án; xoá/ghi đè/di chuyển **file** trên đĩa (file media, file đã xuất, file dự án); đọc/sửa file dự án trực tiếp; **nhập/xuất gói dự án `.acpkg`** (F-073); thay đổi cài đặt của chính kênh (bật/tắt, token); thoát app; undo/redo bước không do client đó tạo (AC 30).
35. **Cần người dùng xác nhận trong app** *(Đã chốt 2026-12-09)* — app hiện hộp thoại nêu rõ tên client, việc muốn làm và **tóm tắt thay đổi** (ví dụ *"Claude Code muốn xoá 14 clip (6 phút 20 giây, 42% thời lượng). Cho phép / Từ chối"*); người dùng không bấm trong **60 s** → `denied` (`reason: "timeout"`); bấm Từ chối → `denied` (`reason: "user"`); dự án không đổi gì. Áp dụng cho:
    - **xoá nhiều:** một lệnh hoặc một nhóm lệnh làm mất **≥ 10 clip** khỏi timeline, **hoặc** tổng thời lượng các clip bị xoá **> 30%** thời lượng timeline trước lệnh (đếm mọi track; ví dụ: xoá 9 clip dài 40% thời lượng → cần xác nhận; xoá 9 clip dài 20% → không);
    - **đổi tỉ lệ khung hình** hoặc **fps** của dự án;
    - **liên kết lại media ép buộc** (`media.relink` với `force:true` — file mới lệch thời lượng, clip có thể bị cắt; F-001 mục 6);
    - **mở dự án khác** hoặc đóng dự án đang mở (đổi thứ người dùng đang nhìn) — mỗi lần một xác nhận; **chưa có** chế độ cho AI chạy lô nhiều dự án không hỏi;
    - tải video từ link (F-062 — câu xác nhận quyền sử dụng **phải do người dùng** tích, AI không tích thay);
    - sửa dữ liệu **ngoài dự án, không undo được**: danh sách từ cấm (F-052), dữ liệu tự học (F-065), danh sách nhạc bị cấm/gỡ cấm (F-058 — dùng chung cả team), preset creator, cài đặt app.
    - Hộp thoại có ô **"Cho phép loại này đến hết phiên"** (theo ADR-012) — trừ mục tải link và dữ liệu ngoài dự án (luôn hỏi — đề xuất BA).
36. **Được phép không cần xác nhận** (vì không phá huỷ hoặc undo được): mọi lệnh sửa nội dung dự án đang mở dưới ngưỡng ở AC 35 (kể cả xoá < 10 clip và ≤ 30% thời lượng — undo được); tạo dự án mới (không mở thay dự án hiện tại khi chưa xác nhận AC 35); **nhập media** từ đường dẫn file trên máy (chỉ đọc file, undo được — có ngay đợt đầu); chạy tác vụ AI trên dự án (nhận dạng, quét từ tục — kết quả vẫn qua bước duyệt/undo như khi làm tay); **xuất video** theo AC 41–43 (*Đã chốt 2026-12-09:* không cần hỏi, không ghi đè).
37. Danh sách ở AC 34–36 có trong **danh sách lệnh tự mô tả** (AC 45): mỗi lệnh ghi rõ "được phép / cần xác nhận / không cho phép".

### G. Tua, xem, chụp khung hình
38. Client tua playhead tới thời điểm bất kỳ, phát, dừng; playhead trên giao diện di chuyển theo trong ≤ **300 ms**. Tua/phát **không** tạo bước undo.
39. **Chụp khung hình preview (để AI "nhìn"):** Given dự án đang mở, When client yêu cầu chụp tại thời điểm t (mặc định playhead), Then nhận ảnh (PNG hoặc JPEG) **đúng như preview sẽ hiển thị** tại t với mọi chỉnh sửa hiện tại (bố cục, chữ, phụ đề, crop…); cạnh dài mặc định **960 px**, chọn được tới cạnh dài **1920 px**; thời gian ≤ **1 s** với dự án 1080p trên desktop tham chiếu (đề xuất BA). Chụp tại t **không** di chuyển playhead của người dùng.
40. Chụp được **nhiều khung một lần** (ví dụ tối đa 20 thời điểm/lệnh — đề xuất BA) để AI xem nhanh một đoạn; ảnh trả qua file tạm trên máy hoặc dữ liệu trong kết quả (Dev chọn); file tạm tự dọn khi app đóng.

### H. Xuất video
41. Client bắt đầu xuất với **cùng tuỳ chọn** như F-023 (độ phân giải, fps, bộ mã hoá Nhanh/Chất lượng cao, vị trí lưu, tên file) và xuất clip con theo danh sách (F-074, khi có); nhận **id tác vụ**; hỏi được tiến độ (%), thời gian còn lại ước tính, trạng thái; huỷ được.
42. Tác vụ xuất do AI khởi động **hiện trong app như xuất thường** (tiến độ, nút huỷ — người dùng huỷ được); quy tắc F-023 giữ nguyên (snapshot dự án lúc bắt đầu, encoder phần cứng lỗi → tự chuyển phần mềm + báo rõ, kết quả có trong `result`).
43. **Không ghi đè:** Given đường dẫn đích đã có file, Then lệnh xuất trả lỗi `file_exists` (không tự đổi tên — AI tự chọn tên khác), trừ quy tắc `_v2` riêng của F-074 (xuất lại clip con đã sửa) vốn đã không ghi đè.
44. Tác vụ dài khác (nhận dạng F-036, quét từ tục F-053, tách nguồn F-056 khi có) chạy **bất đồng bộ** theo cùng cách: id tác vụ, tiến độ, huỷ.

### I. Danh sách lệnh tự mô tả và định dạng kết quả
45. Client gọi được lệnh **liệt kê lệnh** và **mô tả một lệnh**; mỗi lệnh có: tên, mô tả ngắn (tiếng Việt hoặc tiếng Anh — Dev chọn, nhất quán), tham số (tên, kiểu, bắt buộc/tuỳ chọn, giá trị mặc định, khoảng hợp lệ, đơn vị), kết quả trả về, mã lỗi có thể gặp, mức quyền (AC 37), tính năng `F-xxx` liên quan, **ít nhất 1 ví dụ**. Danh sách **chỉ gồm lệnh dùng được** ở bản app đang chạy.
46. Mọi kết quả là **JSON** có trường `ok`; lỗi có **mã lỗi ổn định** (chuỗi, không đổi giữa các bản) + thông điệp dễ hiểu + chi tiết (tham số sai, giá trị hợp lệ). Lệnh không tồn tại → `unknown_command` kèm gợi ý lệnh gần đúng nếu có; tham số sai kiểu/thiếu → `bad_params` chỉ rõ tham số.
47. **Phiên bản giao thức:** kết quả trạng thái có phiên bản giao thức; bản app mới **chỉ thêm** lệnh/trường, không đổi nghĩa lệnh cũ trong cùng phiên bản chính; client gửi phiên bản chính không hỗ trợ → lỗi `protocol_version` kèm phiên bản app hỗ trợ.
48. **CLI:** `autocut` in kết quả JSON ra stdout; mã thoát **0** khi `ok:true`, khác 0 khi lỗi (mã thoát riêng cho: app không chạy/kênh tắt, sai token, lỗi lệnh); có lệnh trợ giúp in danh sách lệnh (AC 45); nhận nhóm lệnh từ file JSON hoặc stdin.
49. **MCP:** trợ lý AI kết nối qua MCP thấy các lệnh dưới dạng công cụ với mô tả và tham số giống AC 45; gọi công cụ cho kết quả giống hệt gọi qua CLI.
50. **(Should trong F-075) Theo dõi thay đổi:** client đăng ký nhận thông báo khi dự án đổi (do người dùng hoặc client khác), kèm revision mới và id đối tượng đổi; nhận trong ≤ **500 ms** sau thay đổi — để AI biết người dùng vừa sửa tay (ví dụ trước khi "chỉnh nhạc lại cho khớp").

### J. Vòng đời
51. Given client đang kết nối, When người dùng đóng dự án / mở dự án khác / thoát app, Then client nhận thông báo (`project_closed` / `app_exiting`); lệnh đang xếp hàng bị huỷ với cùng mã; dự án được lưu như bình thường (F-001).
52. Given app bị tắt đột ngột khi AI đang gửi nhóm lệnh, Then khi mở lại dự án ở trạng thái **trước** nhóm hoặc **sau** cả nhóm (không nửa vời), theo cơ chế tự lưu.

### K. Ca sử dụng: sửa bằng câu lệnh thường *(bổ sung 2026-12-17 — **tham khảo tính năng** từ một dự án mã nguồn mở cùng loại; đề xuất BA)*
> Người dùng gõ câu tiếng Việt thường ("cắt 3 giây đầu", "bớt zoom") cho **trợ lý AI bên ngoài** đang kết nối qua kênh này; trợ lý tự hiểu câu và gọi các lệnh của kênh. **App không chứa mô hình ngôn ngữ** (giữ nguyên tắc Q-29 và quyết định không làm app nặng); việc của app chỉ là có **đủ lệnh**, mô tả lệnh rõ (AC 45) và trả kết quả/ảnh để trợ lý tự kiểm tra (AC 39). Ô gõ câu lệnh **bên trong** app: ngoài phạm vi.
53. **Bộ ca kiểm thử** (Tester dùng một trợ lý AI hỗ trợ MCP thật, đối chiếu kết quả với thao tác tay tương ứng; không chấm chất lượng hiểu câu của trợ lý, chỉ kiểm app **có lệnh** làm được và kết quả đúng):
    | Câu của người dùng | Lệnh kênh cần có | Kết quả mong đợi |
    |---|---|---|
    | "cắt 3 giây đầu" | trim/xoá khoảng thời gian trên timeline | dự án ngắn đi 3,0 s (± 1 khung), mọi track dồn theo như ripple tay; 1 bước undo |
    | "bớt zoom" / "tắt zoom ở đoạn này" | đọc/sửa scale các đoạn zoom (F-013, F-077 khi có) | mức zoom giảm theo giá trị trợ lý chọn (ví dụ 115% → 108%) hoặc về 100% |
    | "nhạc nhỏ lại khi tôi nói" | F-071 áp chế độ nhanh / chỉnh mức | như F-071 mục 9 |
    | "đổi chữ tiêu đề clip 5 thành …" | sửa chữ lớp tiêu đề của clip con | title + chữ đổi; cờ dài tính lại (F-074 mục 4a) |
    | "đổi font phụ đề sang Be Vietnam Pro" | đặt font theo tên (F-015 mục 2a) | font đổi; tên không có trên máy → lỗi, không tự thay |
    | "cắt mấy chỗ tôi nói lặp" | F-076 chạy phân tích + áp dụng đề xuất đã chọn | như F-076; xoá lớn cần xác nhận (AC 35) |
    | "xuất các clip chưa xuất" | xuất clip con theo trạng thái (F-074) | như AC 41–43 |
54. Câu lệnh mơ hồ là việc của trợ lý (hỏi lại người dùng); app không đoán. Lệnh tác động lớn vẫn theo AC 35 (xác nhận trong app).
55. Mỗi tính năng mới có thao tác chỉnh sửa (F-076, F-077, F-078, F-079, F-080) phải có lệnh tương ứng trên kênh và mức quyền ghi trong đặc tả của tính năng đó (backlog mục 5).

## Quy tắc nghiệp vụ & giới hạn
- **Nền tảng:** MVP chỉ **Windows 10 64-bit+ và macOS 12+**. iOS/Android: không có ở MVP (đề xuất BA — trợ lý AI dòng lệnh chạy trên máy tính; app điện thoại không giữ được kênh khi vào nền). Trên điện thoại mục Cài đặt này **không hiện**.
- **Chỉ khi app đang mở và có giao diện.** Chạy không giao diện (CLI tự dựng/xuất khi app không mở) **ngoài phạm vi MVP** (Q-F075-5).
- **Chỉ cục bộ, một tài khoản hệ điều hành.** Không điều khiển từ máy khác ở MVP (Q-F075-4).
- **Phi phá huỷ:** kênh không bao giờ xoá/ghi đè file trên đĩa (NFR-07).
- **Riêng tư:** dữ liệu qua kênh không rời khỏi máy (NFR-06). Lưu ý cho người dùng ở màn bật kênh: *"Trợ lý AI bạn kết nối có thể gửi dữ liệu đọc được (tên clip, phụ đề, ảnh chụp preview) tới dịch vụ của nó — chỉ kết nối trợ lý bạn tin cậy."* (Autocut không kiểm soát được trợ lý AI làm gì với dữ liệu nó đọc.)
- **Giới hạn (theo ADR-012, PM chốt 2026-12-09):** tối đa **4** client đồng thời (client thứ 5 → `too_many_clients`); nhóm lệnh ≤ **1000** lệnh; hàng đợi ≤ **20** lệnh/client (`queue_full`); ≤ **50** lệnh/giây/client (`rate_limited`), thiết kế cho **20 lệnh sửa/giây liên tục**; chờ người dùng thao tác dở ≤ **5 s** (`user_busy`); chờ xác nhận ≤ **60 s** (`denied`, `reason: "timeout"`); ngưỡng xác nhận xoá **≥ 10 clip** hoặc **> 30%** thời lượng. Đề xuất BA (tiêu chí tạm): chụp khung cạnh dài ≤ 1920 px, ≤ 20 khung/lệnh.
- **Mã lỗi của kênh** (danh mục chung với ADR-012): `channel_disabled`, `unauthorized`, `too_many_clients`, `protocol_version`, `app_not_running`, `no_project_open`, `unknown_command`, `bad_params`, `user_busy`, `queue_full`, `rate_limited`, `revision_conflict`, `undo_not_owned`, `not_allowed`, `denied` (`reason: user|timeout`), `file_exists`, `project_closed`, `app_exiting`; mã nghiệp vụ engine chuyển nguyên văn.
- **Ghi nhận nguồn thay đổi:** mỗi bước undo do AI tạo mang tên client; F-074 trạng thái "Đã sửa sau khi xuất" áp dụng như sửa tay.
- Lệnh do AI và do người dùng **dùng chung một lịch sử undo** (không có lịch sử riêng cho AI).
- `project.set_ui_state`/tua/phát/chọn không vào undo (như F-006).

## Trường hợp biên & lỗi
| Tình huống | Hành vi mong đợi |
|---|---|
| App không chạy / kênh tắt | CLI báo rõ, mã thoát riêng; MCP báo công cụ không kết nối được |
| Hai cửa sổ/tiến trình Autocut cùng chạy (nếu có) | CLI liệt kê được và chọn theo dự án/tiến trình; không gửi nhầm (Dev xử lý); mặc định gửi tới tiến trình đang mở dự án |
| AI gửi đường dẫn media không tồn tại / không đọc được | `media_not_found` / lỗi đọc file, không đổi dự án |
| AI gửi id clip đã bị người dùng xoá | `clip_not_found` (mã engine) |
| AI và người dùng sửa cùng clip gần như cùng lúc | Thao tác tay ưu tiên (AC 31); lệnh AI có revision mong đợi → `revision_conflict`; không có → chạy trên trạng thái mới nhất |
| Người dùng undo một bước AI trong lúc AI đang gửi nhóm lệnh tiếp | Nhóm của AI chạy trên trạng thái sau undo; nếu AI gửi revision mong đợi → `revision_conflict` |
| Nhóm lệnh vượt ngưỡng xoá (AC 35) | Cả nhóm chờ xác nhận; từ chối/hết giờ → không lệnh nào áp dụng |
| AI cố chia nhỏ việc xoá thành nhiều lệnh dưới ngưỡng | Mỗi lệnh xét riêng (không cộng dồn — đề xuất BA); vẫn undo được từng bước và hiện trong nhật ký |
| Đang xuất | Lệnh sửa vẫn chạy (xuất dùng snapshot — F-006); lệnh đóng/mở dự án cần xác nhận và cảnh báo đang xuất |
| Dự án đang mở ở chế độ chỉ đọc / phần không hỗ trợ (F-073: gói "Chỉ đoạn được dùng", F-063 trên máy khác) | Cùng mã lỗi/kẹp như thao tác tay (ví dụ `partial_media_range`) |
| Hộp thoại xác nhận (AC 35) đang mở và AI gửi thêm lệnh cần xác nhận | Xếp hàng sau hộp thoại hiện tại; không chồng nhiều hộp thoại |
| Client ngắt giữa nhóm lệnh | Nhóm chưa gửi đủ → không áp dụng gì |
| Token lộ (dán nhầm vào nơi khác) | Người dùng tạo mã mới (AC 7); không có cơ chế thu hồi khác ở MVP |
| Phiên bản app cũ, AI dùng lệnh của bản mới | `unknown_command`; AI đọc danh sách lệnh (AC 45) để biết lệnh có |

## Phụ thuộc
- **Engine:** danh mục lệnh + giao dịch/undo (`engine-api.md` §6.2–6.4), sự kiện thay đổi dự án (`AC_EVENT_PROJECT_CHANGED`), render khung preview, tác vụ xuất — có từ M1.
- F-001 (tự lưu, khoá dự án), F-005, F-006 (undo, nhóm thao tác), F-007 (preview, tua), F-008, F-013, F-014, F-023 (xuất). Lệnh M2/M3 theo từng tính năng: F-009, F-015, F-051, F-054, F-055, F-064 (M2); F-036, F-053, F-056, F-071, F-074 (M3).
- **Kiến trúc (Đã chốt — ADR-012):** server nằm trong app Flutter, gọi engine qua cùng `EngineApi` như giao diện (một hàng đợi ghi duy nhất); IPC cục bộ, không HTTP; CLI `autocut` là cầu nối cho MCP. Engine bổ sung nhỏ: danh mục lệnh tự mô tả, nhãn nguồn undo, chụp khung không đụng playhead.
- DevOps: đóng gói và cài đặt CLI `autocut` cùng app trên Windows/macOS (đưa vào PATH hoặc hướng dẫn), ký file thực thi.
- Designer: màn Cài đặt kênh, chỉ báo "AI đang điều khiển", bảng nhật ký, hộp thoại xác nhận, làm nổi bật đối tượng AI vừa sửa.
- Skill của chủ dự án (`talkshow-pewpew`, `huan-vlog-capcut`): người dùng chính của kênh sau này; viết lại skill ngoài phạm vi F-075.

## Ngoài phạm vi (MVP)
- Điều khiển từ máy khác qua mạng; điều khiển app trên điện thoại (Đã chốt 2026-12-09 — Q-F075-4).
- Chạy không giao diện (headless) để dựng/xuất hàng loạt khi app không mở (Đã chốt 2026-12-09 — Q-F075-5).
- Kết nối qua HTTP/cổng TCP (bản đầu — ADR-012).
- Giao dịch AI nhiều lượt giữ khoá / chế độ khoá thao tác người dùng; chạy lô nhiều dự án không cần xác nhận.
- Phân quyền chi tiết theo từng lệnh/từng client (ngoài 3 mức ở mục F).
- Trợ lý AI tích hợp **bên trong** app (khung chat trong app) — F-075 chỉ mở cửa cho trợ lý bên ngoài; app không kèm mô hình ngôn ngữ (thống nhất với quyết định Q-29).
- Nhập/chuyển đổi file dự án của app edit video khác.

## Câu hỏi mở
- ~~Q-F075-1 … Q-F075-6~~ — **Đã chốt 2026-12-09** theo đề xuất (xem khối "Đã chốt" đầu file và `open-questions.md` mục 3).
- Không còn câu hỏi cho chủ dự án. Các số còn ghi "đề xuất BA" (thời gian phản hồi, kích thước ảnh chụp…) BA hiệu chỉnh sau lần đo đầu (Q-39).
