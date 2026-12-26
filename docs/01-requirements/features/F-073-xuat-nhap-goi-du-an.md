# F-073 Xuất/nhập gói dự án (chuyển dự án kèm media giữa các thiết bị)
Ưu tiên: Must | Giai đoạn: **MVP (M3)** | Nền tảng: ~~**cả 4 (Windows, macOS, iOS, Android)**~~ **bắt buộc Windows, macOS, iOS; Android khi có bản Android** *(Đã chốt 2026-12-05 — Android là nền tảng phụ)* | Trạng thái: Ready

> **Tình trạng 2026-12-26:** đã làm loại **"Đầy đủ"** (xuất, "Kiểm kỹ", nhập, nhập phần còn lại, xoá kèm media) và **"Chỉ đoạn được dùng"** (7b, gồm giới hạn trim và liên kết lại về media gốc) trên Windows, qua test tự động và khứ hồi với engine thật. Bản ghi thử 3 giờ dùng 15 đoạn 2 phút: gói bằng 18% bản Đầy đủ. FLV, TS, MP3, MP4 phân mảnh và MKV không có chỉ mục vẫn đóng gói cả tệp. **Chưa:** hồ sơ creator và âm thay thế tự import (app chưa có), chia sẻ tệp trên điện thoại, mở gói bằng nhấp đúp, bấm tay trên giao diện, chạy trên macOS/iPhone, ổ FAT32 và ổ mạng, gói trên 4 GB. Tốc độ: tệp 600 MB xuất 1,08 và nhập 0,81 lần thời gian chép; tệp 1,9 GB chưa kết luận được vì ổ thử gần đầy.
>
> **Cập nhật 2026-12-17:** F-015 cho đổi font (font kèm app + font trên máy). Gói **chỉ ghi tên** font kèm app; font trên máy **không** đóng gói (giấy phép có thể không cho phân phối lại) — **Đã chốt 2026-12-17, Q-F073-6** (mục 9). Máy nhận thiếu font → font thay thế + báo rõ, không làm hỏng dự án.
>
> **Cập nhật 2026-12-07 (Đã chốt 2026-12-07 — chủ dự án chốt theo đề xuất):**
> - Gói dự án có đuôi **`.acpkg`** (thuật ngữ, mục 1).
> - Xuất xong **không đọc lại toàn bộ gói** để kiểm tra; có tuỳ chọn **"Kiểm kỹ sau khi xuất"** (mục 3).
> - Nhập xong trên **điện thoại** → app **gợi ý xoá file gói** để giải phóng bộ nhớ (mục 8).
> - Android: F-073 thuộc **bản Android tối thiểu** (Q-33 đã chốt 2026-12-07 — PRD NFR-01).
> - Trả lời báo cáo Tester (`04-test/bao-cao-ac-cho-ba-2026-12-05.md`: F-073 m1, m3/8, m6): mục 13 "Làm rõ 2026-12-07".
>
> **Cập nhật 2026-12-05 (lần 3 — Đã chốt 2026-12-05, ưu tiên nền tảng & phân phối iOS):**
> - iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ. Mọi chỗ "cả 4 nền tảng" trong file này: **bắt buộc** giữa Windows, macOS, iOS (mọi chiều); chiều có Android **áp dụng khi có bản Android** và không chặn nghiệm thu MVP. Quy tắc đặt tên file (mục 1) vẫn tránh ký tự không hợp lệ trên cả 4 hệ điều hành để gói mở được trên Android về sau.
> - Gói từ máy tính mở trên bản Android **thiếu tính năng nặng**: phần dữ liệu của tính năng không có trên Android được **giữ nguyên**, chỉ đọc hoặc báo rõ — cùng quy tắc với phần thiết bị đích không hỗ trợ (mục 10).
> - Chỉ tiêu hiệu năng "Mobile tham chiếu (S20 FE)" ở mục 3, 8 nay **bắt buộc trên iPhone 15 Pro Max**, **mục tiêu mềm trên S20 FE** (PRD mục 6.1 bản 0.13) — vẫn là số liệu đề xuất (Q-F073-5).
> - **Phân phối iOS giai đoạn 1 (tài khoản Apple miễn phí, bản cài hết hạn 7 ngày):** gói dự án là cách **sao lưu** dự án khỏi iPhone trước khi xoá/cài mới app (PRD mục 6.2). Việc nhận file gói từ ứng dụng khác/AirDrop trên iPhone có thể phụ thuộc capability bị giới hạn ở tài khoản miễn phí — Dev xác minh (Q-36); tối thiểu phải nhập được qua trình chọn file của hệ thống (mục 5).

> **Đã chốt 2026-12-05 (Q-F063-2, kéo theo Q-F001-2):** chủ dự án **cần** chuyển dự án đã dựng trên máy tính sang điện thoại để sửa tiếp **ngay ở bản đầu (MVP)**. Vì vậy xuất/nhập gói dự án kèm media được đưa vào MVP dưới mã mới **F-073** (trước đây chỉ là câu hỏi Q-F001-2 trong F-001). Đồng bộ qua máy chủ (F-050) vẫn ở v3 — F-073 **không cần máy chủ**.
>
> **Cập nhật 2026-12-05 (lần 2 — Đã chốt 2026-12-05: Q-F073-1 … Q-F073-4, theo đề xuất BA):**
> - Q-F073-1: gói **"Đầy đủ"** là mặc định, bắt buộc (Must); **"Chỉ đoạn được dùng"** là yêu cầu **Should ở MVP (M3)** — có acceptance criteria ở mục 7b; **"Bản nhẹ (proxy)"** để **v2** (mục 7c, không làm ở MVP).
> - Q-F073-2: nhập gói của dự án đã có trên máy **luôn tạo dự án mới**; **không** có lựa chọn ghi đè/thay thế ở MVP (mục 11).
> - Q-F073-3: **không** chia gói thành nhiều file ở MVP — gói luôn là một file.
> - Q-F073-4: **không** đặt mật khẩu/mã hoá gói ở MVP.
> - Các số liệu hiệu năng/kích thước ghi "đề xuất BA" trong file này **vẫn là đề xuất, chưa chốt**.
>
> Mốc **M3** (cùng F-063): lý do chính của nhu cầu là sửa tiếp trên điện thoại dự án do F-063 (chỉ có trên máy tính) tạo ra. Dev có thể làm sớm hơn nếu thuận tiện (chỉ phụ thuộc F-001, F-002 ở M1).

## Bối cảnh
- F-063 tự dựng talkshow chỉ chạy trên máy tính ở MVP (Q-20e). Editor cần mở dự án đã dựng trên điện thoại để sửa tiếp (chỉnh chữ câu hỏi, tắt thêm từ tục, xuất lại) khi không ngồi máy tính.
- F-001 lưu dự án dưới dạng **tham chiếu** tới media gốc trên thiết bị (không sao chép media). Chép riêng file dự án sang máy khác sẽ thiếu toàn bộ media → cần một **gói** chứa đủ mọi thứ để mở lại được.
- Việc chuyển file giữa các thiết bị do **người dùng tự lo** (cáp, ổ ngoài, AirDrop, Google Drive/ổ mạng nội bộ, chia sẻ của hệ điều hành…). App chỉ cần **tạo ra một file** và **nhận một file**.
- Chiều chuyển: bất kỳ nền tảng nào sang bất kỳ nền tảng nào trong 4 nền tảng (máy tính → điện thoại là chính; điện thoại → máy tính, máy tính → máy tính giữa thành viên team cũng phải chạy).

## Thuật ngữ
- **Gói dự án:** **một file duy nhất** chứa dữ liệu dự án + media + tài nguyên liên quan (mục 2). ~~Phần mở rộng,~~ Cấu trúc bên trong, có nén hay không: **Dev quyết** (ghi ADR). **Phần mở rộng: `.acpkg`** *(Đã chốt 2026-12-07)* — tên file mặc định ở mục 1 kết thúc bằng `.acpkg`; trên mọi nền tảng, mở file `.acpkg` từ hệ điều hành/ứng dụng khác thì app nhận là gói (khi nền tảng cho phép — mục 5). File không có đuôi `.acpkg` nhưng đúng định dạng gói vẫn nhập được qua trình chọn file (đề xuất BA); file có đuôi `.acpkg` nhưng sai định dạng → báo "File không phải gói dự án hợp lệ" (mục 6).
- **Thiết bị nguồn / thiết bị đích:** nơi xuất gói / nơi nhập gói.
- **formatVersion:** số phiên bản định dạng gói (số nguyên tăng dần), tách biệt với số phiên bản định dạng dự án của F-001 nhưng gói phải ghi cả hai.

## User stories
- Là editor talkshow, tôi muốn xuất dự án highlight đã dựng tự động trên máy tính thành một file, chép sang điện thoại và mở sửa tiếp, để tranh thủ chỉnh khi không ngồi máy tính.
- Là editor, tôi muốn gói dự án mang theo mọi thứ dự án cần (video, nhạc, ảnh, phụ đề, vùng tắt tiếng, âm "piu" tự import, preset creator) để mở trên máy khác thấy giống hệt máy cũ.
- Là editor, tôi muốn biết trước gói nặng bao nhiêu và máy đích có đủ chỗ không, để không chép hỏng giữa chừng.
- Là editor, tôi muốn sửa trên điện thoại xong thì xuất gói ngược lại máy tính, để làm tiếp phần chỉ máy tính mới có.
- Là thành viên team, tôi muốn chuyển dự án cho đồng nghiệp bằng một file để họ làm tiếp.

## Acceptance criteria (Given/When/Then)
1. **Xuất gói — điều kiện và vị trí**
   - Given một dự án trong danh sách dự án (F-001) hoặc đang mở, When người dùng chọn "xuất gói dự án", Then app hiển thị: tên dự án, số file media sẽ đóng gói, **dung lượng gói ước tính** (sai lệch ≤ 10% so với thực tế), và cho chọn nơi lưu.
   - Nơi lưu: máy tính — chọn thư mục bất kỳ (gồm ổ ngoài/ổ mạng); điện thoại — lưu vào bộ nhớ thiết bị qua trình chọn file của hệ thống **và** mở được trình chia sẻ của hệ điều hành để gửi file đi (cách trình bày do Designer quyết).
   - Tên file mặc định: `<tên dự án>_<yyyyMMdd-HHmm>` + phần mở rộng của gói; ký tự không hợp lệ trên bất kỳ nền tảng nào trong 4 nền tảng được thay bằng `_`; đổi được trước khi lưu. Trùng tên tại nơi lưu → không ghi đè, thêm hậu tố ` (2)`, ` (3)`… và báo.
   - Nếu dự án đang mở có thay đổi chưa lưu, app lưu dự án (F-001) trước khi đóng gói; gói phản ánh trạng thái tại thời điểm bấm xuất.
2. **Nội dung bắt buộc của gói**
   - Given xuất gói, Then gói chứa:
     - (a) Toàn bộ dữ liệu dự án như F-001 lưu: timeline, mọi track/clip/điểm cắt, tốc độ, biến đổi khung, bố cục vùng F-064 đang dùng, chữ F-015 (gồm chữ câu hỏi F-063), **phụ đề F-036** (văn bản + mốc thời gian + style), **vùng tắt tiếng F-051** (từ F-053/F-054/kéo tay, kể cả kiểu xử lý, phạm vi, trạng thái), **vùng nhạc F-055**, keyframe âm lượng F-071, cài đặt khung hình/fps, vị trí playhead và mức zoom, ảnh đại diện.
     - (b) **Mọi file media mà dự án đang tham chiếu** (video, ảnh, nhạc, voiceover F-020, nhạc thay thế lấy từ "Nhạc của tôi" F-058, video tải từ link F-062) — mặc định **bản gốc đầy đủ** (mục 7 là tuỳ chọn giảm kích thước).
     - (c) **Âm thay thế tự import** (F-051 mục 4a) mà ít nhất một vùng tắt tiếng hoặc preset creator đi kèm đang dùng. Âm có sẵn của app **không** đóng gói (đã có trong app đích) — chỉ ghi mã âm.
     - (d) **Preset creator liên quan**: hồ sơ creator gắn với dự án (F-063) gồm preset xử lý từ tục (F-051 mục 4c), preset bố cục F-064 mà dự án dùng, từ điển tên riêng của creator (F-036 mục 14 — nếu thuộc hồ sơ creator), mẫu thumbnail F-066 của creator mà dự án dùng.
     - (e) Thông tin truy vết của media tải từ link (F-062: link nguồn, ngày live, thời điểm tải) và dữ liệu riêng của F-063 trong dự án (đề xuất đã duyệt/bỏ, chia phần, quan hệ thời gian nguồn) — để khi gói quay lại máy tính vẫn dùng tiếp được.
     - (f) Thiết kế thumbnail F-066 thuộc dự án (nếu có) cùng ảnh dùng trong đó.
     - (f2) *(Bổ sung 2026-12-05 — F-074, Đã chốt 2026-12-05)* **Clip con** của dự án: ranh giới, mã HL (kể cả trạng thái đã khoá), title, cờ, **trạng thái xuất** (Chưa xuất/Đã xuất kèm thời điểm và tên file/Đã sửa sau khi xuất/Lỗi lần trước), mẫu tên file. Nhập trên máy khác giữ nguyên trạng thái; file đã xuất **không** đi theo gói (chỉ ghi tên).
     - (g) Thông tin gói: **formatVersion**, phiên bản định dạng dự án (F-001), phiên bản app và nền tảng đã xuất, thời điểm xuất, danh sách nội dung kèm **mã kiểm tra toàn vẹn** của từng phần (thuật toán do Dev quyết).
   - Given xuất gói, Then gói **không** chứa (theo NFR-06 và các đặc tả đã chốt): bộ đệm nhận dạng mức ứng dụng (F-036 mục 12), dữ liệu tự học và mẫu phát âm (F-065), hồ sơ giọng (F-060), toàn bộ danh sách từ cấm mức ứng dụng (F-052 — chia sẻ bằng xuất/nhập riêng của F-052), danh sách nhạc bị cấm + nhật ký nguồn (F-058 mục 7 — chia sẻ bằng cơ chế riêng), cài đặt mức ứng dụng, dữ liệu tạm tạo lại được (ảnh thu nhỏ, sóng âm, proxy — trừ khi chọn tuỳ chọn proxy ở mục 7), mô hình AI (NFR-10c).
3. **Xuất gói — tiến độ, huỷ, kết quả**
   - Hiển thị tiến độ % và thời gian còn lại ước tính, cập nhật ≥ 1 lần/giây; người dùng vẫn duyệt danh sách dự án/dựng dự án **khác** trong lúc xuất (desktop); trên điện thoại được phép giữ màn hình tiến độ (Designer quyết) nhưng chuyển app sang nền không được làm hỏng gói (hoặc tiếp tục, hoặc báo bị gián đoạn và xoá file dở).
   - Given đang xuất, When huỷ, Then dừng trong ≤ 2 giây, **xoá file gói dở**, dự án gốc không thay đổi.
   - Given xuất xong, Then báo thành công kèm đường dẫn/tên file và dung lượng thực tế; file gói chỉ xuất hiện với tên cuối cùng khi đã ghi xong ~~và kiểm tra toàn vẹn đạt~~ (không để lại file trông như hoàn chỉnh nhưng thiếu dữ liệu).
   - **Kiểm tra sau khi xuất** *(Đã chốt 2026-12-07)*:
     - **Mặc định không đọc lại toàn bộ gói** sau khi ghi. Mã kiểm tra toàn vẹn (mục 2g) được tính **trong lúc ghi** và ghi vào gói; việc đối chiếu đầy đủ diễn ra khi **nhập** (mục 6, 8). Thời gian xuất (chỉ tiêu ở dưới) **không** gồm bước đọc lại.
     - Có tuỳ chọn **"Kiểm kỹ sau khi xuất"** (mặc định **tắt**; ghi nhớ lựa chọn mức ứng dụng — đề xuất BA): Given bật, When ghi xong, Then app đọc lại toàn bộ gói và đối chiếu mã kiểm tra của từng phần, hiển thị tiến độ riêng ("Đang kiểm tra gói… xx%"), huỷ được (huỷ kiểm tra **không** xoá gói, chỉ báo "Chưa kiểm tra"). Đạt → báo "Gói đã được kiểm tra đầy đủ". Không đạt → báo rõ phần hỏng, đổi tên file thành `<tên>_HONG.acpkg` để không bị nhầm là gói tốt (đề xuất BA) và đề nghị **xuất lại** (1 thao tác).
     - Chỉ tiêu (đề xuất BA): bước "Kiểm kỹ" ≤ **1,0 lần** thời gian hệ điều hành đọc cùng lượng dữ liệu trên cùng ổ.
     - Gói chép sang nơi khác bị hỏng (do đường truyền) vẫn được phát hiện khi nhập (Trường hợp biên) — "Kiểm kỹ" chỉ kiểm bản vừa ghi trên máy nguồn.
   - Xuất gói **không** sửa, di chuyển hay xoá media gốc (NFR-07) và không đổi dự án nguồn.
   - **Hiệu năng (desktop tham chiếu, đề xuất BA):** dự án 20 clip, media tổng 10 GB, xuất ra SSD trong máy: thời gian ≤ **1,5 lần** thời gian hệ điều hành chép cùng lượng file trên cùng ổ; phần không phải media (dữ liệu dự án, preset, âm) ≤ **5 giây**. **Mobile tham chiếu (S20 FE):** gói 5 GB xuất vào bộ nhớ trong ≤ 1,5 lần thời gian chép file tương ứng.
4. **Kiểm tra trước khi xuất**
   - Given dự án có clip "thiếu file" (F-001 mục 6), When xuất gói, Then app báo số clip thiếu + tên file, cho **Huỷ** hoặc **Tiếp tục**; nếu tiếp tục, gói ghi các clip đó là "thiếu file" (không chặn nhập; ở máy đích vẫn relink được theo F-001).
   - Given nơi lưu không đủ dung lượng (dung lượng trống < dung lượng ước tính + **5%**), Then báo trước khi ghi: cần bao nhiêu, còn bao nhiêu; không bắt đầu ghi.
   - Given nơi lưu không chứa được file lớn như gói (ví dụ hệ thống tệp giới hạn 4 GB/file), Then báo trước khi ghi (nếu phát hiện được), nêu lý do và gợi ý chọn nơi khác hoặc dùng tuỳ chọn "Chỉ đoạn được dùng" (mục 7b). App **không** tự chia gói thành nhiều file (Đã chốt 2026-12-05 — Q-F073-3).
5. **Nhập gói — lối vào**
   - Given người dùng có file gói trên thiết bị, When chọn "nhập gói dự án" và chọn file qua trình chọn file của hệ thống, Then app bắt đầu kiểm tra gói (mục 6). Bắt buộc trên **cả 4 nền tảng**.
   - Should: trên điện thoại, nhận gói khi người dùng mở/chia sẻ file gói tới app từ ứng dụng khác (ví dụ từ trình quản lý file, ứng dụng lưu trữ đám mây, AirDrop); trên máy tính, mở được bằng kéo thả file vào cửa sổ danh sách dự án hoặc mở file từ hệ điều hành. Cách cụ thể do Designer/Dev quyết.
   - Nhập **không cần mạng**; app không gửi gói đi đâu.
6. **Nhập gói — kiểm tra trước khi giải gói**
   - Given chọn một file, When kiểm tra, Then trong ≤ **5 giây** (không tính kiểm tra toàn vẹn media) app xác định: có phải gói dự án hợp lệ không, formatVersion, phiên bản app đã xuất, tên dự án, số media, **dung lượng cần sau khi nhập**; hiển thị cho người dùng xác nhận.
   - **Kiểm tra dung lượng trống:** Given dung lượng trống của nơi lưu dự án/media trên thiết bị đích < dung lượng cần + **1 GB** dự phòng (đề xuất BA, tối thiểu dự phòng cho tự lưu và dữ liệu tạm), Then **không** bắt đầu nhập, báo "Cần <X> GB, máy còn <Y> GB", gợi ý giải phóng bộ nhớ; không ghi gì xuống bộ nhớ.
   - **Phiên bản gói mới hơn app:** Given formatVersion (hoặc phiên bản định dạng dự án) lớn hơn mức app đích hỗ trợ, Then không nhập, báo rõ *"Gói được tạo bằng phiên bản app mới hơn — cần cập nhật app để mở"*, kèm phiên bản app đã xuất gói (nhất quán với F-001 mục "dự án do phiên bản mới hơn tạo").
   - **Phiên bản gói cũ hơn:** Given gói do phiên bản app cũ hơn tạo (formatVersion nhỏ hơn, vẫn trong danh sách hỗ trợ), Then nhập được bình thường, dự án được nâng lên định dạng hiện tại; file gói không bị sửa. Mọi phiên bản app phát hành phải nhập được gói của **mọi** phiên bản trước đó từ bản MVP đầu tiên trở đi.
   - Không phải gói / sai định dạng → báo *"File không phải gói dự án hợp lệ"*, không tạo dự án.
7. **Loại gói khi xuất** *(Đã chốt 2026-12-05 — Q-F073-1, theo đề xuất BA)*
   > Lịch sử: bản trước (cùng ngày) ghi mục này là "đề xuất BA — chủ dự án chưa chốt; bắt buộc ở MVP chỉ có Đầy đủ". Nay đã chốt: **Đầy đủ** Must (mặc định), **Chỉ đoạn được dùng** Should MVP (M3), **Bản nhẹ (proxy)** v2.

   **7a. Đầy đủ** (mặc định, **Must**, MVP)
   - Given mở hộp xuất gói, Then loại "Đầy đủ" được **chọn sẵn**; người dùng không đổi gì thì gói là Đầy đủ.
   - Gói chứa media gốc nguyên vẹn (mục 2b). Gói mở ở máy đích cho kết quả export giống máy nguồn (NFR-08, mục 8).

   **7b. Chỉ đoạn được dùng** (**Should, MVP M3** — Đã chốt 2026-12-05)
   - **Lựa chọn:** Given mở hộp xuất gói, Then app hiện hai loại "Đầy đủ" và "Chỉ đoạn được dùng", **mỗi loại kèm dung lượng ước tính** (sai lệch ≤ 10% so với thực tế) để so sánh. Kiểm tra dung lượng trống (mục 4) và cảnh báo giới hạn 4 GB/file (mục 4) tính theo loại đang chọn.
   - **Nội dung giữ lại:** Given chọn "Chỉ đoạn được dùng", When xuất, Then với mỗi file video/âm thanh, gói chỉ chứa các khoảng thời gian nguồn được **ít nhất một clip trên bất kỳ track nào** của timeline dùng tới, mở rộng thêm **đệm 2 giây mỗi bên** (không vượt quá đầu/cuối file nguồn). Các khoảng có phần đệm chạm hoặc chồng nhau được gộp thành một khoảng.
   - Media không chia theo thời gian (ảnh, âm thay thế tự import, preset, ảnh dùng trong thumbnail) giữ nguyên toàn bộ. Media không clip nào dùng tới (nếu dự án có giữ danh sách media đã import) không đóng gói.
   - **Vị trí trên timeline:** Given dự án nhập từ gói "Chỉ đoạn được dùng", When mở, Then mọi điểm cắt, clip, chữ, phụ đề, vùng tắt tiếng, vùng nhạc, keyframe âm lượng ở **đúng vị trí, lệch 0 khung hình** so với dự án nguồn tại thời điểm xuất.
   - **Chất lượng:** đoạn giữ lại không giảm chất lượng so với nguồn — giữ nguyên độ phân giải, fps, số kênh âm thanh và tần số lấy mẫu; cách cắt có cần mã hoá lại hay không do Dev quyết; nếu mã hoá lại thì không phân biệt được bằng mắt/tai ở độ phân giải dự án. Given export cùng cài đặt từ dự án nhập bằng gói "Chỉ đoạn được dùng" và từ dự án nguồn, Then kết quả đáp ứng NFR-08 như gói Đầy đủ (mục 8).
   - **Trim trong phần đệm:** Given clip trong dự án nhập từ gói này, When trim rộng ra trong phạm vi đệm, Then trim được bình thường. When kéo vượt quá phần media có trong gói, Then clip dừng ở giới hạn đó và app báo *"Gói chỉ chứa một phần media — cần media gốc để làm thao tác này"*.
   - **Thao tác cần toàn bộ nguồn** (ví dụ chạy lại phân tích F-063, phát hiện nguồn bị thay F-063 mục 16, thêm clip mới từ phần nguồn không có trong gói): không làm được trên dự án nhập từ gói này; app báo rõ câu như trên, không lỗi im lặng.
   - **Đánh dấu:** gói ghi rõ loại "Chỉ đoạn được dùng"; dự án nhập từ gói này hiển thị được trạng thái "media một phần" (vị trí, cách trình bày do Designer quyết).
   - **Trở về media gốc:** Given dự án nhập từ gói này được đưa về máy có media gốc (bằng gói xuất ngược lại), When relink từng media về file gốc (F-001 mục 6), Then mọi chỉnh sửa giữ nguyên, vị trí lệch 0 khung hình, giới hạn trim theo phần đệm không còn. (Dự án phải lưu thời gian theo media gốc để relink được — cách lưu do Dev quyết.)
   - **Xuất lại gói từ dự án "media một phần":** Given dự án đang dùng media một phần, When xuất gói (bất kỳ loại nào), Then gói chỉ chứa phần media đang có trên máy và vẫn ghi loại "media một phần"; app báo điều này trước khi xuất.
   - Clip "thiếu file" (mục 4) xử lý như với gói Đầy đủ.
   - **Mục tiêu kích thước (đề xuất BA, chưa chốt):** buổi live 3 giờ dựng 15 highlight ~2 phút → gói ≤ **20%** dung lượng bản Đầy đủ. **Thời gian xuất (đề xuất BA, chưa chốt):** không quá thời gian xuất gói Đầy đủ của cùng dự án trên cùng máy.

   **7c. Bản nhẹ (proxy)** (**v2** — Đã chốt 2026-12-05; **không làm ở MVP**)
   - Mô tả giữ lại cho v2: media đổi sang bản độ phân giải thấp (ví dụ ≤ 720p) để chép nhanh và sửa trên điện thoại; dự án nhập từ gói này được **đánh dấu rõ "đang dùng media bản nhẹ"** ở danh sách dự án và màn hình dựng; khi export, app cảnh báo chất lượng thấp hơn bản gốc; khi gói quay lại máy có media gốc, người dùng relink về bản gốc (F-001 mục 6) và mọi chỉnh sửa giữ nguyên. Sẽ viết acceptance criteria đầy đủ khi lên kế hoạch v2.
   - Ở MVP, hộp xuất gói **không** có loại này.
8. **Nhập gói — tiến độ và kết quả**
   - Hiển thị tiến độ %, cho huỷ; huỷ → dừng ≤ 2 giây, **xoá mọi thứ đã ghi** của lần nhập này, không có dự án dở trong danh sách.
   - Given nhập xong, Then một dự án **mới** xuất hiện trong danh sách dự án (F-001) với tên như trong gói; media được lưu trong vùng lưu trữ app quản lý trên thiết bị đích (vị trí cụ thể do Dev quyết; máy tính có thể cho chọn thư mục) và dự án tham chiếu tới các bản đó.
   - Given dự án vừa nhập, When mở, Then timeline, clip, điểm cắt, chữ, phụ đề, vùng tắt tiếng (kiểu xử lý, âm thay thế, phạm vi), vùng nhạc, bố cục vùng, keyframe âm lượng, tỉ lệ khung, fps, vị trí playhead **giống hệt** dự án nguồn tại thời điểm xuất; thời gian mở theo F-001 mục 4 (≤ 3 giây với dự án 100 clip; dữ liệu tạm như ảnh thu nhỏ/sóng âm được phép tạo lại dần ở nền).
   - Given dự án vừa nhập trên điện thoại, When dùng các tính năng thường có trên mobile (cắt/trim, chữ F-015, bố cục F-013/F-064, vùng tắt tiếng F-051/F-054, quét từ cấm F-053, export F-023), Then hoạt động như với dự án tạo trên máy đó.
   - **Nhất quán export:** Given cùng một dự án (gói Đầy đủ), When export cùng cài đặt trên máy nguồn và máy đích, Then kết quả đáp ứng NFR-08 (cùng thời lượng ±1 khung hình, cùng nội dung hình/tiếng — không tính khác biệt nhỏ do bộ mã hoá phần cứng của mỗi nền tảng).
   - **Hiệu năng (đề xuất BA):** nhập gói 5 GB từ bộ nhớ trong của Galaxy S20 FE ≤ **1,5 lần** thời gian chép file 5 GB trên cùng máy; desktop tham chiếu tương tự với gói 10 GB.
   - **Gợi ý xoá file gói sau khi nhập trên điện thoại** *(Đã chốt 2026-12-07)*:
     - Given nhập gói **thành công** trên điện thoại (iOS; Android khi có bản Android), Then app hiện gợi ý **"Đã nhập xong. Xoá file gói (<X> GB) để giải phóng bộ nhớ?"** với hai lựa chọn **Xoá** / **Giữ lại**; **không** tự xoá khi người dùng chưa chọn; không chọn gì (đóng hộp) = Giữ lại.
     - **Xoá** → app xoá file gói (kể cả bản sao mà hệ điều hành chép vào vùng của app khi người dùng mở/chia sẻ file tới app), báo dung lượng đã giải phóng. Nếu app **không có quyền** xoá file ở vị trí gốc (ví dụ file trong thư mục của ứng dụng khác/ổ đám mây), Then app xoá bản sao của mình (nếu có) và báo "Không xoá được file gốc tại <vị trí> — hãy xoá bằng ứng dụng Tệp/quản lý file", không báo lỗi chung chung.
     - Nhập **thất bại/huỷ** hoặc nhập "phần còn lại" khi gói hỏng một phần → **không** gợi ý xoá (giữ gói để thử lại).
     - Máy tính: **không** gợi ý (đề xuất BA — ổ máy tính thường đủ chỗ, file gói có thể còn dùng để chuyển tiếp).
9. **Tài nguyên đi kèm khi nhập (âm thay thế, preset creator)**
   - Âm thay thế tự import trong gói được thêm vào bộ âm thay thế của app đích (F-051) nếu chưa có (so theo nội dung, không theo tên); đã có nội dung giống hệt → dùng lại, không tạo bản trùng.
   - Preset creator / hồ sơ creator trong gói: nếu máy đích **chưa có** creator cùng tên → thêm vào (mức ứng dụng). Nếu **đã có** creator cùng tên với nội dung khác → **không ghi đè** cài đặt của máy đích; dự án vừa nhập vẫn dùng đúng preset đi kèm gói (để kết quả giống máy nguồn), và app báo *"Preset của creator <tên> trong gói khác preset trên máy — đang giữ preset của máy"* kèm lựa chọn **thay bằng preset trong gói** hoặc **lưu preset trong gói thành bản riêng** (ví dụ `<tên> (nhập <ngày>)`). Cách trình bày do Designer quyết.
   - Font người dùng tự import mà dự án dùng (nếu F-015 có nhập font): đóng gói và cài cho app đích như tài nguyên của dự án (Should). Font không có trên máy đích và không có trong gói → hiển thị bằng font thay thế, cảnh báo một lần khi mở, liệt kê tên font thiếu.
   - *(Bổ sung 2026-12-17 — F-015 mục 2a; **Đã chốt 2026-12-17, Q-F073-6**)* **Font trong gói:**
     - **Font kèm app** (bộ 16 họ OFL — F-015 2a.1): **không** đóng gói file font, chỉ ghi tên họ font + độ đậm + nguồn "kèm app" (máy nào cài app cũng có — giống âm có sẵn của app ở mục 2c).
     - **Font trên máy** (font hệ điều hành/người dùng cài — F-015 2a.2): mặc định **không** đóng gói file font (giấy phép font máy có thể không cho phân phối lại), chỉ ghi tên họ font + độ đậm + nguồn "trên máy".
     - Khi xuất gói, nếu dự án có lớp chữ dùng font trên máy, app báo trước một dòng: "Dự án dùng <n> font trên máy (<tên>…) — font không đi kèm gói; máy nhận thiếu font sẽ hiển thị bằng font thay thế". Không chặn xuất.
     - Given gói được nhập trên máy **có** font cùng tên → dùng font đó, không báo. Given máy đích **thiếu** font → xử lý theo F-015 mục 2a.7 (font mặc định của mẫu, hoặc font mặc định cho chữ của app), báo một lần khi mở, **không** sửa tên font gốc trong dự án.
     - **Khứ hồi:** Given gói từ máy tính (font trên máy "X") nhập vào iPhone (thiếu "X"), sửa trên iPhone (không đổi font lớp đó), xuất gói về máy tính có "X", Then lớp chữ hiển thị lại bằng "X".
10. **Dự án có phần thiết bị đích không hỗ trợ** (ví dụ dự án dựng bằng F-063 mở trên điện thoại; hoặc phần chỉ có trên máy tính khác nếu sau này chốt — F-056 trên mobile Q-15b, bộ mã hoá "Chất lượng cao" Q-F023-5)
    - Given gói chứa dữ liệu của tính năng không có trên thiết bị đích, When nhập và mở, Then dự án **vẫn nhập và mở được**; dữ liệu đó **được giữ nguyên** (không xoá, không làm hỏng) và hiển thị/hoạt động theo một trong hai cách, áp theo từng loại dữ liệu:
      - **Chỉ đọc:** phần đã tạo vẫn có hiệu lực trên timeline và trong export (ví dụ clip, chữ câu hỏi, vùng tắt tiếng do F-063 tạo là dữ liệu thường → sửa được); riêng thao tác của tính năng không có (chạy lại bộ quy tắc, duyệt đề xuất, xuất hàng loạt HL) không hiện hoặc hiện kèm thông báo.
      - **Báo rõ:** khi mở dự án lần đầu trên thiết bị đích, app hiện **một thông báo** liệt kê các phần không hỗ trợ trên thiết bị này, ví dụ *"Dự án có dữ liệu tự dựng talkshow — chỉ chạy lại/duyệt được trên máy tính (Windows, macOS)"*; xem lại được thông báo này sau (vị trí do Designer quyết).
    - Given một phần **cần kết quả xử lý mà máy đích không tự tạo được** để preview/export đúng (ví dụ vùng tắt tiếng phạm vi "Chỉ giọng" cần kết quả tách nguồn F-056, nếu F-056 không có trên máy đích), Then: nếu gói có kèm kết quả xử lý đó (đề xuất BA — Should: khi xuất gói, đóng gói kèm kết quả tách nguồn đã có cho các đoạn có vùng "Chỉ giọng") → dùng kết quả đó, preview/export giống máy nguồn; nếu không có → áp dự phòng của F-051 (tắt toàn bộ âm clip tại vùng) và **báo rõ** số vùng đang dùng dự phòng. Không được im lặng cho ra kết quả khác máy nguồn.
    - **Khứ hồi:** Given dự án nhập vào điện thoại, sửa, rồi xuất gói về lại máy tính, Then dữ liệu riêng của F-063 (và mọi dữ liệu chỉ-đọc khác) **vẫn còn** và dùng tiếp được trên máy tính; các thay đổi trên điện thoại được giữ.
11. **Nhập lại dự án đã có trên máy**
    - Given máy đích đã có một dự án cùng mã nhận dạng với dự án trong gói (đã nhập trước đó, hoặc chính là dự án gốc khi gói khứ hồi về), When nhập, Then app báo và **luôn tạo dự án mới** tên `<tên> (nhập <dd-MM-yyyy HH:mm>)`, **không ghi đè** dự án đang có; dự án đang có không thay đổi gì.
    - *(Đã chốt 2026-12-05 — Q-F073-2)* MVP **không** có lựa chọn "thay thế/ghi đè dự án đang có" (bản trước ghi là đề xuất chờ chốt). App không tự gộp thay đổi của hai bản; người dùng tự xoá bản cũ nếu muốn (F-001).
    - Media trùng nội dung với media đã nhập trước đó trên máy đích: được phép dùng chung để tiết kiệm dung lượng (Dev quyết), miễn xoá một dự án không làm hỏng dự án kia.
12. **Xoá dự án đã nhập**
    - Given dự án được tạo từ gói, When xoá dự án (F-001), Then app hỏi có xoá luôn media đã nhập cùng gói hay không (mặc định: **có xoá** media chỉ dự án này dùng — vì đây là bản sao app tạo ra, không phải file gốc của người dùng), hiển thị dung lượng sẽ giải phóng. Media còn dự án khác dùng thì không xoá.

13. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
    - **m1 — "ký tự không hợp lệ trên bất kỳ nền tảng nào":** danh sách dùng chung với F-074 mục 13 (A12a): `\ / : * ? " < > |`, ký tự điều khiển U+0000–U+001F và U+007F, dấu chấm/dấu cách ở cuối tên, tên dành riêng của Windows (`CON`, `PRN`, `AUX`, `NUL`, `COM1`–`COM9`, `LPT1`–`LPT9`, không phân biệt hoa thường) → thêm `_` vào cuối. Mỗi ký tự không hợp lệ thay bằng **một** `_`. Tên (không tính đuôi) tối đa 120 ký tự, cắt ở cuối.
    - **m6 — gói hỏng một phần (mã toàn vẹn sai ở 1 media):** đã đặc tả ở "Trường hợp biên & lỗi" — hỏi **Huỷ** / **Nhập phần còn lại**; chọn nhập → media hỏng thành "thiếu file", báo số clip bị ảnh hưởng. Không gợi ý xoá gói (mục 8).
    - **m3/m8 — "≤ 1,5 lần thời gian hệ điều hành chép":** mốc so sánh = chép cùng các file (cùng tổng dung lượng) bằng **lệnh chép của hệ điều hành ở dòng lệnh** từ cùng ổ nguồn sang cùng ổ đích; đo **sau khi khởi động lại máy** (bộ nhớ đệm lạnh), mỗi bên 3 lần, lấy **trung vị**. Điện thoại: mốc so sánh là thời gian app thử nghiệm của Dev/Tester chép cùng file trong bộ nhớ trong (do không có dòng lệnh).

## Quy tắc nghiệp vụ & giới hạn
- Gói là **một file**; không cần máy chủ, không cần mạng để xuất/nhập. Cách chuyển file do người dùng tự chọn.
- **formatVersion:** số nguyên, bắt đầu từ **1** ở bản MVP; tăng khi định dạng gói đổi theo cách app cũ không đọc được. App mới **phải** nhập được mọi formatVersion cũ hơn đã phát hành; app cũ **không** nhập gói có formatVersion mới hơn (báo cần cập nhật app). Dev ghi danh sách formatVersion và thay đổi trong ADR.
- Kích thước gói: phải hỗ trợ gói tới ít nhất **50 GB** trên máy tính và **20 GB** trên điện thoại (đề xuất BA — đủ cho livestream 4 giờ 1080p kèm media phụ); thực tế chỉ giới hạn bởi dung lượng trống. Không giới hạn số media (tối thiểu thử với **500** file media).
- Đường dẫn/tên file media trong dự án: hỗ trợ tên có dấu tiếng Việt, khoảng trắng, emoji; tên giống nhau từ thư mục khác nhau không được đè nhau trong gói.
- Dữ liệu trong gói giữ nguyên ở dạng chỉnh sửa được (không "làm phẳng" hiệu ứng, không render sẵn timeline).
- Media trong gói ở máy đích là **bản sao** do app quản lý; media gốc ở máy nguồn không bị ảnh hưởng (NFR-07).
- Riêng tư (NFR-06): gói chỉ chứa dữ liệu thuộc dự án ở mục 2; không chứa dữ liệu giọng nói đã học, hồ sơ giọng, bộ đệm nhận dạng. Phụ đề/văn bản nhận dạng **trong dự án** được đi theo gói vì là một phần dự án — người dùng chịu trách nhiệm nơi gửi file (app hiển thị một dòng lưu ý khi xuất: gói chứa toàn bộ media và phụ đề của dự án).
- *(Đã chốt 2026-12-05 — Q-F073-4)* Gói **không** mã hoá/không đặt mật khẩu ở MVP (app nội bộ). Bản trước ghi là đề xuất BA.
- *(Đã chốt 2026-12-05 — Q-F073-3)* Gói luôn là **một file**, **không** chia thành nhiều file ở MVP; nơi lưu giới hạn kích thước file thì xử lý theo mục 4 (chọn nơi khác hoặc dùng "Chỉ đoạn được dùng").
- *(Đã chốt 2026-12-05 — Q-F073-1)* Loại gói ở MVP: "Đầy đủ" (mặc định, Must) và "Chỉ đoạn được dùng" (Should); "Bản nhẹ (proxy)" ở v2 (mục 7).
- Không thay F-050 (đồng bộ qua máy chủ, v3): F-073 là chuyển **thủ công**, không tự gộp thay đổi giữa hai bản; mỗi lần nhập tạo bản riêng (mục 11).

## Trường hợp biên & lỗi
- **File gói hỏng hoặc chép thiếu** (bị cắt cụt khi chuyển, lỗi khi tải từ đám mây): kiểm tra mục 6 hoặc kiểm tra toàn vẹn khi giải gói phát hiện → báo *"Gói bị hỏng hoặc chưa chép xong"*, nêu phần hỏng.
  - Hỏng phần **dữ liệu dự án** → không nhập, không tạo dự án, xoá mọi thứ đã ghi.
  - Chỉ hỏng **một số media** → hỏi người dùng: **Huỷ**, hoặc **Nhập phần còn lại** — dự án được tạo, các clip dùng media hỏng đánh dấu "thiếu file" (relink theo F-001 mục 6); báo số clip bị ảnh hưởng.
  - Hỏng âm thay thế/preset → nhập dự án, vùng tắt tiếng dùng âm "piu" mặc định thay cho âm bị hỏng, báo rõ.
- **Thiếu media trong gói** (gói được xuất khi dự án đang có clip thiếu file — mục 4): nhập bình thường, clip đó là "thiếu file"; khi mở báo số clip thiếu.
- **Gói do phiên bản app cũ hơn tạo:** nhập được (mục 6). Phần dữ liệu của tính năng mà phiên bản cũ chưa có → coi như không có, không lỗi.
- **Gói do phiên bản app mới hơn tạo:** không nhập, báo cần cập nhật app (mục 6). Trường hợp formatVersion bằng nhau nhưng dự án chứa loại dữ liệu app đích chưa biết (do phiên bản app nhỏ hơn): Dev quyết chặn hay mở chỉ đọc, nhưng **không được làm mất** dữ liệu đó nếu người dùng xuất lại gói (đề xuất BA: chặn và báo cần cập nhật app, giống F-001).
- **Hết dung lượng giữa chừng** (ứng dụng khác chiếm bộ nhớ trong lúc nhập/xuất): dừng, xoá phần đã ghi, báo; dự án nguồn và các dự án khác không bị ảnh hưởng.
- **App bị đóng/máy tắt khi đang nhập:** lần mở app sau không có dự án dở trong danh sách; phần đã ghi được dọn dẹp.
- **App bị đóng khi đang xuất:** file gói dở không được để lại với tên cuối cùng (mục 3).
- **Chọn nhầm file khác** (MP4, file dự án lẻ không có media…): báo không phải gói hợp lệ.
- **Gói đặt trên ổ ngoài/ổ mạng bị ngắt khi đang nhập:** dừng, dọn dẹp, báo lỗi đọc file.
- **Điện thoại thiếu quyền truy cập file** do người dùng từ chối: báo cần cấp quyền, không nhập.
- **Media trong gói có định dạng máy đích không giải mã được** (ví dụ codec chỉ có trên máy tính): dự án vẫn nhập; clip đó báo "không phát được trên thiết bị này" (không coi là "thiếu file"); gợi ý chuyển đổi định dạng trên máy tính rồi xuất gói lại (tuỳ chọn Bản nhẹ — mục 7c — chỉ có từ v2). F-062 tải H.264 + AAC nên trường hợp chính (talkshow từ link) không gặp.
- **Dự án đang mở ở cửa sổ khác (desktop) khi xuất:** vẫn xuất được, dùng trạng thái đã lưu gần nhất (mục 1).
- **Tên dự án trùng** với dự án khác (khác mã nhận dạng): cho phép trùng như F-001.

## Phụ thuộc
- F-001 (định dạng dự án, số phiên bản, thiếu file/relink, danh sách dự án), F-002 (định dạng media hỗ trợ).
- Dữ liệu được đóng gói: F-005, F-013, F-015, F-020, F-036, F-051–F-055, F-058, F-062, F-063, F-064, F-066, F-071.
- F-063 mục 19 (lý do nghiệp vụ chính: sửa tiếp trên điện thoại dự án dựng tự động trên máy tính).
- F-056 (kết quả tách nguồn đi kèm — mục 10, nếu F-056 không có trên mobile).
- Không phụ thuộc máy chủ. Liên quan F-050 (đồng bộ qua máy chủ, v3) — F-073 là cách chuyển thủ công trước khi có F-050.

## Câu hỏi mở
- *(Đã chốt 2026-12-05)* Q-F073-1 (TB): ~~Tuỳ chọn giảm kích thước (mục 7) — anh muốn có ngay MVP không? Đề xuất BA: **"Đầy đủ"** bắt buộc MVP; **"Chỉ đoạn được dùng"** Should MVP (rất có lợi cho buổi live 1–4 giờ chuyển sang điện thoại); **"Bản nhẹ (proxy)"** Could, để v2.~~ → **Theo đề xuất:** "Đầy đủ" mặc định, bắt buộc; "Chỉ đoạn được dùng" **Should MVP** (thành yêu cầu, mục 7b); "Bản nhẹ (proxy)" **v2** (mục 7c).
- *(Đã chốt 2026-12-05)* Q-F073-2 (Thấp): ~~Khi nhập gói của một dự án đã có trên máy (ví dụ sửa trên điện thoại xong chuyển về máy tính), có cần lựa chọn **"thay thế dự án đang có"** không, hay luôn tạo bản mới (hiện tại)? App **không** tự gộp thay đổi của hai bản.~~ → **Luôn tạo dự án mới**, không có lựa chọn ghi đè ở MVP (mục 11).
- *(Đã chốt 2026-12-05)* Q-F073-3 (Thấp): ~~Có cần **chia gói thành nhiều file nhỏ** (ví dụ mỗi phần ≤ 4 GB) để chép qua USB định dạng cũ hoặc dịch vụ giới hạn dung lượng file không? (Đề xuất BA: không ở MVP; dùng tuỳ chọn "Chỉ đoạn được dùng".)~~ → **Không** chia gói ở MVP (quy tắc nghiệp vụ, mục 4).
- *(Đã chốt 2026-12-05)* Q-F073-4 (Thấp): ~~Gói có cần **đặt mật khẩu/mã hoá** khi gửi qua dịch vụ đám mây không? (Đề xuất BA: không ở MVP — app nội bộ.)~~ → **Không** mật khẩu/mã hoá ở MVP.
- *(Đã chốt 2026-12-07)* Đuôi `.acpkg`; không đọc lại toàn gói sau xuất (tuỳ chọn "Kiểm kỹ"); gợi ý xoá gói sau khi nhập trên điện thoại.
- **Q-F073-6 — Đã chốt 2026-12-17 (theo đề xuất): gói không kèm file font trên máy, chỉ ghi tên; máy nhận thiếu font → font mặc định của mẫu + báo rõ.** Câu gốc: Gói `.acpkg` có **kèm file font trên máy** mà dự án dùng không? Lưu ý: font trên máy (font Windows/macOS, font mua, font tải về) có thể có giấy phép **không cho phân phối lại**; app không kiểm được giấy phép. **Đề xuất BA (mặc định):** **không kèm** font trên máy, chỉ ghi tên; máy thiếu font thì thay bằng font mặc định của mẫu và báo rõ (mục 9, F-015 2a.7); font kèm app thì máy nào cũng có. Nếu anh muốn kèm: chỉ là **tuỳ chọn tắt sẵn** khi xuất gói, người xuất tự xác nhận được phép chia sẻ, và font đi kèm chỉ dùng trong dự án đó (không cài vào hệ điều hành máy nhận).
- **Q-F073-5 (Thấp, còn mở — không chặn thiết kế):** các số liệu ghi "đề xuất BA" — hiệu năng xuất/nhập (mục 3, mục 8: ≤ 1,5 lần thời gian chép file; phần không phải media ≤ 5 giây), dự phòng 1 GB khi nhập (mục 6), kích thước gói tối thiểu 50 GB/20 GB (quy tắc), mục tiêu ≤ 20% và thời gian xuất của "Chỉ đoạn được dùng" (mục 7b) — chưa chốt; cần chủ dự án xác nhận hoặc Dev/Tester đo trên thiết bị tham chiếu rồi BA chốt.
