# F-063 Tự động dựng highlight / talkshow từ video nguồn
Ưu tiên: Should | Giai đoạn: **MVP (M3)** cho bộ quy tắc Talkshow hỏi–đáp *(chủ dự án chốt 2026-12-05 — Q-30)* · **v2** cho bộ quy tắc highlight game | Nền tảng MVP: **chỉ máy tính (Windows, macOS)** *(Đã chốt 2026-12-05 — Q-20e)* | Trạng thái: **Ready** cho bộ quy tắc Talkshow hỏi–đáp · Draft cho bộ quy tắc highlight game (chưa có skill)

> **Cập nhật 2026-12-07 (lần 6 — Đã chốt 2026-12-07, chủ dự án chốt theo đề xuất Designer/BA):**
> - **DQ-28:** danh sách đề xuất **không** hiện điểm số/độ tin cậy dạng số; sắp theo thời gian nguồn (mục 9a).
> - **DQ-29:** chạy lại bộ quy tắc **mặc định giữ** chỗ người dùng đã sửa tay (mục 2).
> - **DQ-32:** nguồn dài **> 4 giờ** thì **chặn** (mục 1).
> - **DQ-30:** buổi live đã tạo dự án vẫn mở lại để duyệt được; tạo lần nữa → **dự án mới** có hậu tố " (2)" (mục 13). **DQ-31** đã đóng 2026-12-05 (F-074) — mã HL nay khoá sau lần xuất đầu (Q-F074-3 Đã chốt 2026-12-07).
> - F-074 Q-F074-1…4 đã chốt (tên file `{ngày live}_{HL}_{title}`, `_v2`, khoá mã HL, dự án highlight mới) — mục 15 dùng theo F-074.
> - Trả lời báo cáo Tester (F-063 m5, m9; A14, A17): mục 20 "Làm rõ 2026-12-07".
>
> **Cập nhật 2026-12-05 (lần 5 — Đã chốt 2026-12-05, yêu cầu mới của chủ dự án → F-074):** "Clip tự thêm có nút nhấn autocut highlight, tự động chèn text, format, xuất các clip con theo title, khi xuất list ra để chọn, ở điện thoại chạy ngầm".
> - **Clip thêm thủ công** (luồng bước 4, mục 4, 10) **không bắt buộc gõ tay** chữ câu hỏi nữa — có nút **"Autocut highlight"** (F-074 mục 2–5) tự lấy câu hỏi từ nhận dạng, chèn chữ, áp format theo hồ sơ creator; vẫn sửa tay được. Đóng DQ-33 (thiết kế) theo hướng này.
> - Mỗi clip highlight của dự án (a) mục 13 là một **clip con** có mã HL và **title** (F-074 mục 1).
> - **Mục 15 (xuất hàng loạt)** nay thực hiện bằng **F-074** (danh sách chọn, trạng thái đã xuất/đã sửa, tên file theo title, chạy nền trên điện thoại — F-023 mục 8a); F-063 mục 15 chỉ giữ thông số riêng của hồ sơ talkshow.
> - **Mục 19:** trên điện thoại nay **có** xuất lô clip con và nút Autocut highlight (thuộc F-074, dùng phụ đề đã có/nhận dạng theo đoạn); phân tích cả buổi live và bộ quy tắc vẫn chỉ trên máy tính.
>
> **Cập nhật 2026-12-05 (lần 4 — Đã chốt 2026-12-05, ưu tiên nền tảng):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ. Không đổi phạm vi F-063 (vẫn chỉ Windows, macOS ở MVP). Việc sửa tiếp dự án F-063 trên điện thoại qua F-073 **bắt buộc trên iPhone**; trên Android chỉ khi có bản Android. Mục 19 "khi đưa lên mobile đặt chỉ tiêu trên Galaxy S20 FE" — S20 FE nay là mục tiêu mềm, chỉ tiêu bắt buộc đặt trên iPhone 15 Pro Max (PRD mục 6.1 bản 0.13).
>
> **Cập nhật 2026-12-05 (lần 3 — Đã chốt 2026-12-05, Q-F063-2):** chủ dự án **cần** sửa tiếp trên điện thoại dự án đã dựng trên máy tính ngay MVP → cách chuyển dự án là **gói dự án F-073** (Must, MVP M3, cả 4 nền tảng, không cần máy chủ). Mục 19 cập nhật: giới hạn "MVP chưa có cách chuyển dự án" không còn.
>
> **Cập nhật 2026-12-05 (lần 2 — Đã chốt 2026-12-05, Q-20e):** ở bản đầu (MVP), chức năng tự dựng talkshow **chỉ chạy trên máy tính (Windows, macOS)**. Trên điện thoại (iOS, Android) **không có** chức năng này ở MVP. Dự án do F-063 tạo ra là dự án bình thường nên điện thoại **mở và sửa tiếp được bằng các tính năng thường** nếu dự án có trên máy đó — xem **mục 19** (giới hạn: MVP chưa có cách chuyển dự án từ máy tính sang điện thoại, Q-F001-2). Chỉ tiêu mobile ở mục 2 bỏ.

> **Cập nhật 2026-12-05 (chủ dự án chốt Q-30, Q-27):**
> - Phần **tự dựng talkshow** (bộ quy tắc Talkshow hỏi–đáp, mục 1–17) vào **MVP M3**. Việc này cũng trả lời Q-20d. Highlight game (mục 18) vẫn **v2**, Draft.
> - Phụ thuộc cùng M3: F-036, F-037, F-052, F-053, F-062, F-066. Phần thumbnail tự động (F-067–F-069) vẫn v2 — ở M3, mục 14 (chia phần) chỉ cần giữ quan hệ thời gian nguồn để dùng về sau; thumbnail làm tay bằng F-066. F-057 (v2) chưa có → mục 8 dùng tín hiệu riêng như đã ghi.
> - **Hồ sơ creator** có thêm **preset xử lý từ tục** (kiểu piu / tắt hẳn / giảm — F-051 mục 4c); dự án tạo từ hồ sơ tự gắn creator nên vùng tắt tiếng mục 12 theo preset đó.
> - Còn mở: ~~Q-20e (F-063 trên mobile hay chỉ desktop)~~ *(Đã chốt 2026-12-05: chỉ máy tính ở MVP — mục 19)*, Q-F063-1 (gộp với template F-049).

> Ghi chú: yêu cầu của chủ dự án (2026-12-04): sau khi tải video từ link (F-062) hoặc import file (F-002), app **tự động cắt highlight / talkshow theo quy trình trong bộ skill** của chủ dự án.
>
> **Cập nhật 2026-12-04 (lần 2 — đã nhận skill "talkshow" của chủ dự án):** đặc tả chi tiết bộ quy tắc **Talkshow hỏi–đáp** (livestream nói chuyện: streamer đọc câu hỏi từ chat/donate rồi trả lời). Mọi quy tắc trong tài liệu này có nguồn là skill (cách chủ dự án đã sửa các bản dựng ngày 11212026, 11272026, 11282026, 12022026), trừ chỗ ghi "đề xuất BA".
> - Skill **chưa** có quy tắc cho highlight **game** (facecam + game, "đoạn hay" theo phấn khích) → phần đó giữ Draft, dùng khung chung (mục 18).
> - Quy tắc đã đủ rõ và kiểm thử được → BA **đề xuất** kéo bộ quy tắc Talkshow hỏi–đáp lên MVP M3 (cần F-036, F-053, F-062 cùng M3). Chủ dự án chốt; hiện backlog vẫn ghi v2. *(Đã chốt 2026-12-05: vào M3.)*
> - Tên riêng của creator (PewPew, Pewnoy, POPO, Andipew) xuất hiện ở đây là **dữ liệu cấu hình mẫu** của hồ sơ creator, không phải nhãn hiệu của app.

## Tình trạng làm (2026-12-30)
Đặc tả kỹ thuật: `docs/03-architecture/m3-talkshow-auto.md` và `engine-api.md` §17.
- **Xong:** mục 1–11 (trừ hồ sơ creator đầy đủ), 9a, 9b, 12 (dự án highlight tự quét lần đầu mở; chỗ đã che dùng chung giữa highlight và bản dài), 13 (một dự án chứa mọi clip, bản dài, tạo lại ra ` (2)`, mở lại buổi từ dự án), 14 (chia phần, dời, gộp, xuất từng phần; thumbnail từng phần chờ F-066), 15 (qua F-074), vào từ sidebar, thả tệp và kho media.
- **Chưa:** mỗi clip một dự án (13a), nguồn bị thay (16), bảng ảnh khung đầu (15), lối từ link (chờ F-062), kênh AI, highlight game (18).
- **Chưa kiểm:** bấm tay trên màn hình, macOS, nguồn 4 giờ; chỉ tiêu mục 17 mới đo trên một buổi live.

## Bối cảnh
- Quy trình thật của chủ dự án với một buổi livestream nói chuyện (1,5–3,5 giờ): tải VOD (hoặc nhận bản ghi màn hình điện thoại) → nhận dạng lời nói toàn buổi → tìm từng câu hỏi chat/donate mà streamer đọc to và trả lời → mỗi cặp hỏi–đáp thành **một clip highlight dọc 9:16** có chữ câu hỏi trên màn hình → tắt từ tục → xuất từng file `<MMDDYYYY>_HLxx` → làm thêm **bản talkshow dài 16:9** chỉ gồm phần nói chuyện (không chữ) → chia phần và làm thumbnail cho từng phần (F-066–F-069).
- Phần tốn công nhất và hay phải làm lại: **biên clip** (buổi 11272026 chủ dự án mở lại ~**25/36** clip để sửa chữ bị cắt ở đầu/cuối) và **độ dài** (buổi 11282026 rút 206 s → 51 s, 251 s → 113 s, 202 s → 99 s bằng cách kết thúc ở kết luận đầu tiên và cắt chuyện phiếm ở giữa).
- P3 (talkshow/podcast thu sẵn) dùng cùng khung (phân tích → đề xuất → duyệt → tạo dự án).

## Thuật ngữ
- **Buổi live:** một video nguồn livestream (từ F-062 hoặc F-002). **Ngày live** = ngày bắt đầu phát theo **giờ Việt Nam (UTC+7)**, định dạng `MMDDYYYY`.
- **Phần nói chuyện:** khoảng thời gian streamer ngồi nói chuyện, đọc câu hỏi; khác với phần **chơi game**, phần **xem vlog** cuối buổi, phần quảng cáo/chuẩn bị đầu buổi.
- **Câu hỏi:** câu từ chat hoặc donate mà streamer đọc to. Thường đứng sau **dòng TTS donate** (giọng đọc tự động: "X đã donate 50.000 đồng cho bạn") hoặc bắt đầu bằng "Anh ơi…".
- **Lời gọi / đệm trước câu hỏi:** dòng TTS donate, "Nội dung chứa từ khóa không hợp lệ", "Chú Pew ơi…", tiếng đệm của streamer trước khi vào câu hỏi.
- **Câu trả lời / kết luận:** phần streamer trả lời; **kết luận** là câu chốt/bài học cuối cùng của câu trả lời.
- **Chen ngang:** đoạn ở giữa câu trả lời không thuộc chủ đề (đọc donate khác, câu hỏi phụ, "đọc lại donate…") — bị **bỏ** khỏi clip (clip gồm nhiều đoạn nguồn nối nhau).
- **Màn trả lời bằng bài hát:** streamer đọc câu hỏi rồi mở ngay một bài hát thay cho câu trả lời (ví dụ "chồng bỏ em quay lại mối tình đầu" → mở bài "Mối tình đầu"; "người yêu sắp lấy chồng" → "tặng mày một bài"). Đây là "chất riêng" của creator, **phải giữ**.
- **Clip highlight:** một cặp hỏi–đáp đã cắt, 9:16. **Bản talkshow dài:** dự án 16:9 gồm toàn bộ phần nói chuyện đã lọc. **Phần (part):** bản talkshow dài được chia thành `_01`, `_02`… nối tiếp nhau.
- **Hồ sơ creator:** gói thiết lập dùng lại cho một creator: bộ quy tắc, mẫu chữ câu hỏi, khung nguồn (crop), tỉ lệ/canvas, từ điển tên riêng (F-036 mục 14), danh sách từ cấm (F-052), **preset xử lý từ tục** (kiểu piu / tắt hẳn / giảm — F-051 mục 4c, Q-27 đã chốt 2026-12-05), mẫu thumbnail (F-066), quy tắc đặt tên file. Hồ sơ dùng chung danh sách creator với F-064/F-066.
- **Bộ quy tắc:** tập tham số và danh sách từ khoá cấu hình được (không cố định trong code) mô tả trong tài liệu này.

## User stories
- Là editor talkshow, tôi muốn dán link buổi live và nhận về danh sách clip hỏi–đáp đã cắt đúng chữ đầu câu hỏi tới câu kết luận, để chỉ việc duyệt.
- Là editor, tôi muốn app không bao giờ cắt mất chữ ở hai đầu clip, để không phải mở lại từng clip sửa.
- Là editor, tôi muốn app tự bỏ các đoạn chen ngang ở giữa câu trả lời mà vẫn giữ một dòng chữ câu hỏi xuyên suốt clip.
- Là editor, tôi muốn app nhận ra "màn trả lời bằng bài hát" và giữ lại, còn đoạn hát không phải trả lời thì bỏ.
- Là editor, tôi muốn chữ câu hỏi trên màn hình đã ngắn gọn 1–2 dòng và đúng tên riêng của creator.
- Là editor, tôi muốn từ một buổi live có cả bộ highlight 9:16 lẫn bản talkshow dài 16:9 chỉ phần nói chuyện, cùng các chỗ tắt tiếng.
- Là editor, tôi muốn xuất mọi highlight một lần thành từng file `<ngày live>_HLxx`, không ghi đè file cũ.

## Luồng chính
1. Chọn video nguồn (sau F-062, từ kho media, hoặc **một lô bản ghi màn hình**) → chọn **loại dựng** (Talkshow hỏi–đáp / Highlight game *[Draft]*) và **hồ sơ creator**.
2. App **phân tích** (chạy nền, có tiến độ, huỷ được, offline): nhận dạng lời nói có mốc từng từ (F-036), đường năng lượng âm thanh, phân loại khung hình nói chuyện/chơi game, đoạn nhạc.
3. App áp **bộ quy tắc** → danh sách **clip đề xuất** (biên, đoạn bỏ giữa, chữ câu hỏi, lý do) + danh sách **đoạn đã loại** kèm lý do + **phạm vi bản talkshow dài**.
4. Người dùng **duyệt**: xem/nghe, chỉnh biên, thêm/bỏ đoạn chen ngang, sửa chữ, chọn/bỏ, khôi phục đoạn đã loại, thêm clip thủ công — clip thủ công dùng nút **"Autocut highlight"** để app tự chèn chữ câu hỏi và áp format (F-074, Đã chốt 2026-12-05).
5. App **tạo dự án** (highlight 9:16 và/hoặc talkshow dài 16:9), tự chạy quét từ cấm (F-053, gồm quét kỹ cho clip đoạn chửi nhiều) và đưa vào bước duyệt.
6. Người dùng duyệt tắt tiếng, chỉnh, rồi **xuất hàng loạt** có danh sách chọn clip con (mục 15 → F-074).

## Acceptance criteria (Given/When/Then)
1. **Đầu vào**
   - Given video nguồn trong kho media hoặc vừa tải ở F-062, When chọn "dựng tự động", Then chọn được loại dựng và hồ sơ creator; chưa có hồ sơ thì dùng thiết lập mặc định và gợi ý tạo hồ sơ.
   - Video nguồn dài tới **4 giờ**.
   - **Nguồn dài hơn 4 giờ** *(Đã chốt 2026-12-07 — DQ-32)*: Given video nguồn có thời lượng **> 4:00:00** (đúng 4:00:00 vẫn được chạy), When chọn "dựng tự động", Then app **chặn** ở bước kiểm tra trước khi chạy, không bắt đầu phân tích, báo "Nguồn dài <h:mm:ss> — tự dựng hỗ trợ tối đa 4 giờ. Hãy cắt nguồn thành các phần ≤ 4 giờ rồi chạy từng phần." Lô bản ghi màn hình: chỉ file > 4 giờ bị chặn, các file khác vẫn chạy và tổng kết liệt kê file bị chặn.
   - **Khung nguồn theo hồ sơ creator:** bản ghi màn hình điện thoại ngang (ví dụ 2796×1290) được crop về 16:9 theo tỉ lệ cấu hình trong hồ sơ (mẫu của chủ dự án: giữ **8,99%–91,01%** chiều ngang, toàn bộ chiều dọc), không mã hoá lại nguồn; nguồn đã là 16:9 (1920×1080) dùng nguyên khung.
   - **Lô bản ghi màn hình:** Given chọn nhiều file cùng lúc, Then mỗi file thành một buổi live riêng; ngày live lấy theo ngày trong tên/metadata file; nhiều file cùng ngày đặt tên `MMDDYYYY_HHMMSS`. Bản ghi **không có câu hỏi nghe được** (chỉ hát/chat) → không tạo clip, giữ dạng dự án toàn nguồn và báo rõ trong tổng kết.
2. **Phân tích**
   - Tiến độ %, thời gian còn lại, huỷ được (huỷ không tạo gì); chạy nền.
   - Dùng lại kết quả nhận dạng đã có (F-036 mục 12) cho cùng nguồn. Kết quả phân tích lưu đệm gắn với nguồn; chạy lại với bộ quy tắc khác ≤ **10 giây** cho nguồn 2 giờ.
   - **Chạy lại bộ quy tắc khi đã sửa tay** *(Đã chốt 2026-12-07 — DQ-29)*: Given trong bước duyệt người dùng đã sửa tay một số đề xuất (mép, chữ câu hỏi, đoạn bỏ, chọn/bỏ chọn, khôi phục đoạn đã loại, clip thêm thủ công), When chạy lại bộ quy tắc (đổi hồ sơ/tham số), Then app hỏi **"Giữ các đề xuất đã sửa tay (mặc định) / Thay bằng kết quả mới"**:
     - **Giữ** (mặc định): mọi đề xuất đã sửa tay và clip thêm thủ công **giữ nguyên** từng thuộc tính đã sửa; đề xuất **chưa** sửa được thay bằng kết quả mới. Đề xuất mới chồng ≥ 50% thời lượng lên một đề xuất đã sửa tay → không thêm đề xuất mới đó (tránh trùng). Đề xuất đã sửa tay mà kết quả mới không còn → vẫn giữ, gắn cờ "Không còn trong kết quả mới".
     - **Thay:** toàn bộ danh sách theo kết quả mới; clip thêm thủ công vẫn giữ (đề xuất BA — clip thêm tay không do bộ quy tắc sinh ra). Thao tác này undo được (1 bước).
     - Đề xuất đã sửa tay mang dấu hiệu "đã chỉnh tay" (cách hiển thị do Designer quyết).
   - Thời gian (desktop tham chiếu — i5-1135G7, MacBook Pro M1 cũng phải đạt): nguồn **2 giờ** ≤ **30 phút** (tham khảo: quy trình hiện tại của chủ dự án mất ~10–20 phút nhận dạng cho 1,5 giờ trên máy Mac). ~~Mobile: chờ Q-20e.~~ Mobile: **không áp dụng ở MVP** (Đã chốt 2026-12-05 — Q-20e: F-063 chỉ chạy trên máy tính; mục 19).
   - Kết quả nhận dạng **không** được chứa câu ảo giác lặp lại trên đoạn nhạc/im lặng (F-036 mục 13); app dùng chính các đoạn này làm tín hiệu "đang có nhạc/không có lời".
   - Offline trên thiết bị.
3. **Phân loại nói chuyện / chơi game / phần đầu–cuối buổi**
   - App chia buổi live thành các khoảng **nói chuyện** / **chơi game** dựa trên **độ sáng khung hình**: lấy mẫu 1 khung mỗi **5 giây**, thu nhỏ còn 32×18, tính độ sáng trung bình (thang 0–255); bố cục nói chuyện của creator mẫu là **nền đen → độ sáng < 25**; game sáng hơn. Ngưỡng nằm trong hồ sơ creator. Sau đó mép mỗi khoảng được chỉnh theo lời nói (không cắt giữa từ).
   - **Phạm vi phần nói chuyện chính:** bắt đầu ở **câu hỏi–trả lời thật đầu tiên** (bỏ quảng cáo/khuyến mãi và chuyện chuẩn bị trước đó — buổi 11282026 chủ dự án dời điểm đầu từ 2:13:30 sang 2:14:24); kết thúc **sau câu trả lời donate cuối cùng**, trước khi streamer chuyển sang xem vlog ("anh em muốn xem vlog…").
   - Highlight **chỉ** lấy từ phần nói chuyện chính.
   - Chỉ tiêu: trên ≥ 3 buổi live mẫu của chủ dự án, mép phần nói chuyện chính lệch ≤ **60 giây** so với mép chủ dự án chọn trước khi người dùng chỉnh (đề xuất BA).
4. **Nhận diện câu hỏi** (danh sách từ khoá cấu hình được trong bộ quy tắc)
   - Ứng viên câu hỏi: câu đứng sau dòng TTS donate, hoặc chứa một trong các dấu hiệu mặc định: "donate", "anh ơi", "anh pew", "chú ơi", "không ạ", "không anh", "được không", "thế nào", "gì ạ", "sao ạ", "nào ạ", "chưa ạ", "làm sao", "có nên", "lời khuyên", dấu "?".
   - Hai ứng viên cách nhau < **20 giây** được coi là cùng một câu hỏi (lấy cái đầu).
5. **Biên clip — không bao giờ cắt mất chữ**
   - **Điểm đầu = chữ đầu tiên của chính câu hỏi.** Bỏ dòng TTS donate, "Nội dung chứa từ khóa không hợp lệ", lời gọi "Chú Pew ơi…" và tiếng đệm trước đó (chủ dự án thường dời điểm đầu muộn hơn 2–7 giây so với đầu đoạn phụ đề).
   - **Điểm cuối = câu cuối của câu trả lời (kết luận).** Bỏ "Đấy / Ok / Thôi" kéo dài và phần mở đầu chủ đề kế tiếp. Nếu câu trả lời bị ngắt rồi quay lại ("quay trở lại…"), kéo clip tới kết luận sau khi quay lại.
   - **Biên lấy theo mốc từng từ + đường năng lượng, không theo mốc đoạn phụ đề** (mốc đoạn thường "bắt đầu" 3–8 giây trước khi có người nói và "kết thúc" trước khi âm tiết cuối tắt):
     - đầu = điểm bắt đầu chữ đầu tiên của câu hỏi − **0,3–0,5 giây** (nằm trong khoảng nghỉ trước đó), không sớm hơn điểm kết thúc của từ đứng trước;
     - cuối = điểm kết thúc chữ cuối + **0,5–1,5 giây** (để âm tiết cuối và phản ứng ngắn của streamer kết thúc), nhưng sớm hơn chữ đầu của câu/chủ đề tiếp theo ít nhất **0,1 giây** (chủ dự án kết thúc 0,3–2 giây sau chữ cuối bộ nhận dạng trả về);
     - mỗi mép sau đó được dời tới **điểm trũng năng lượng** gần nhất trong **±0,15 giây** (định nghĩa đường năng lượng như F-053 mục 7).
   - Mốc biên tính trên lượt nhận dạng có mốc từng từ của cửa sổ ±3–5 giây quanh mép (không dùng mốc thô của lượt nhận dạng cả buổi, vốn lệch tới ±0,4 giây).
   - **Chỉ tiêu bắt buộc:** trên bộ mẫu ≥ 36 clip (Q-14), **0 clip** có chữ bị cắt mất (nghe thấy một phần âm tiết) ở mép đầu hoặc mép cuối; ≥ **90%** clip có mép đầu nằm trong 1,0 giây trước chữ đầu câu hỏi.
   - Given mép cuối đề xuất đã rơi vào câu hỏi kế tiếp (ví dụ "…Những | thành tựu"), Then đề xuất gắn cờ "mép cuối chạm câu kế tiếp — kiểm tra".
6. **Độ dài clip**
   - Mục tiêu **30 giây – 3 phút**. App đề xuất kết thúc ở **kết luận thật đầu tiên** và bỏ chuyện phiếm ở giữa (mục 7) để nằm trong khoảng này.
   - **Câu chuyện trọn vẹn được vượt 3 phút** (chủ dự án giữ nguyên clip 4:54 và 5:05): Given câu trả lời chưa tới kết luận khi đạt 3 phút, Then **không** cắt giữa câu chuyện; clip vẫn được đề xuất với cờ **"dài hơn 3 phút"** và lý do. 100% clip > 3 phút phải mang cờ này.
   - Không đề xuất đoạn chat < **20 giây**; đoạn hỏi–đáp 20–30 giây hiển thị ở danh sách "ngắn — cân nhắc" (không chọn sẵn).
7. **Cắt chen ngang ở giữa (đoạn bỏ)**
   - App đề xuất **đoạn bỏ** trong clip cho: đọc chat/donate khác, câu hỏi phụ, "đọc lại donate…", chuyện phiếm lạc đề. Clip = các đoạn nguồn còn lại nối liền; mép mỗi đoạn bỏ tuân theo quy tắc không cắt chữ ở mục 5.
   - Mỗi clip có **một** dòng chữ câu hỏi xuyên suốt toàn clip (kể cả qua chỗ nối).
   - Người dùng thêm/xoá/chỉnh đoạn bỏ trong bước duyệt; thời lượng clip cập nhật ngay.
8. **Màn trả lời bằng bài hát (giữ)**
   - Phát hiện: câu hỏi mà trong vòng **≤ 15 giây** sau đó bắt đầu một đoạn nhạc dài ≥ **8 giây** (nhạc nhận biết qua: đoạn không có lời/khoảng trống văn bản > 6 giây, câu ảo giác của bộ nhận dạng, lời bài hát trong văn bản), hoặc lời streamer chứa "tặng … bài", "mở bài", "tìm bài", "bài hát", "bài này".
   - Clip = từ chữ đầu câu hỏi tới **hết bài hát**; tối đa **< 3 phút** — nếu dài hơn, cắt bớt **phần đầu bài hát** (giữ nguyên câu hỏi). Chữ trên màn hình = câu hỏi.
   - Màn trả lời bằng bài hát cũng được **giữ trong bản talkshow dài**.
   - Hát/nhạc **không** đứng sau câu hỏi → loại (mục 9).
9. **Đoạn loại bỏ** (mỗi đoạn bị loại hiển thị trong danh sách "đã loại" kèm lý do, khôi phục được bằng 1 thao tác)
   - Loại **tự động** khi app xác định được: chat < 20 giây; hát/nhạc không phải trả lời câu hỏi; phần xem vlog cuối buổi; phần quảng cáo/chuẩn bị trước câu hỏi thật đầu tiên; **câu hỏi tuyển dụng** (dấu hiệu mặc định: "công ty" + "tuyển"); phần chơi game (mục 3).
   - **Gắn nhãn gợi ý loại, người duyệt quyết** (không chọn sẵn): câu hỏi không nghe rõ (độ tin cậy nhận dạng thấp hoặc không có câu hỏi rõ trước câu trả lời); **trả lời anti-fan** (dấu hiệu mặc định: "nói dóc", "anti" — cấu hình được); **câu trả lời chỉ một câu chung chung** (phần trả lời < 10 giây — đề xuất BA); **cuộc gọi điện thoại với bạn** (dấu hiệu: "alo"/tiếng chuông, hội thoại hai giọng qua điện thoại — Dev đề xuất cách nhận biết).
   - Chỉ tiêu (đề xuất BA): trên bộ mẫu ≥ 3 buổi live, ≥ **80%** đoạn chủ dự án đã bỏ thuộc các loại trên **không** nằm trong danh sách đề xuất chọn sẵn.
9a. **Hiển thị danh sách đề xuất — không có điểm số** *(Đã chốt 2026-12-07 — DQ-28)*
    - Mỗi đề xuất hiển thị: thời điểm nguồn (điểm vào), thời lượng, câu hỏi, cờ, lý do. **Không** hiển thị điểm số, xếp hạng hay độ tin cậy dạng số; độ tin cậy nhận dạng thấp chỉ thể hiện bằng cờ (ví dụ "Câu hỏi không rõ" — mục 9).
    - Danh sách sắp theo **thời gian nguồn** tăng dần; không có chế độ "sắp theo độ hay". Bộ quy tắc không cần tính điểm xếp hạng.
9b. **Giới hạn số clip chọn sẵn ("N clip tốt nhất")** *(bổ sung 2026-12-17 — **tham khảo tính năng** từ một dự án mã nguồn mở cùng loại; **Đã chốt 2026-12-17 theo đề xuất** (Q-F063-3), M3; giữ quyết định DQ-28 không hiện điểm)*
    - Tuỳ chọn **"Chỉ chọn sẵn tối đa N clip"** (N = 1–100, mặc định **tắt** = chọn sẵn mọi đề xuất hợp lệ như hiện nay).
    - Given bật N = 15 và có 32 đề xuất hợp lệ, Then đúng **15** đề xuất được chọn sẵn, 17 còn lại vẫn trong danh sách nhưng **không chọn**, danh sách vẫn sắp theo thời gian nguồn; **không** hiển thị điểm, hạng hay lý do "kém hơn".
    - Thứ tự ưu tiên để chọn sẵn là **quy tắc nhìn thấy được, không phải điểm** (đề xuất BA): (1) đề xuất **không có cờ** trước đề xuất có cờ; (2) có câu hỏi rõ (không mang nhãn "câu hỏi không rõ"); (3) thời lượng nằm trong 30 s–3 phút; (4) màn trả lời bằng bài hát; (5) còn bằng nhau → theo thời gian nguồn. App ghi lý do không chọn sẵn bằng chữ (ví dụ "Vượt giới hạn 15 clip").
    - Phân tích buổi live dài dùng nhận dạng theo khối, dừng chạy tiếp được (F-036 mục 2a).
10. **Chữ câu hỏi trên màn hình**
    - Nội dung = **câu hỏi**, rút gọn còn **1–2 dòng**, mỗi dòng **vừa bề rộng dải tối đa 972 px ở cỡ 68 px, font Texturina 700** (đổi 2026-12-23 — thay Baloo 2 ExtraBold 78 px; khoảng 26 ký tự/dòng; đo theo bề rộng thật, không đếm ký tự — ~~≤ 35 ký tự/dòng theo skill~~ bỏ 2026-12-16 theo Designer, design-system mục 13), xuống dòng ở ranh giới từ (cách tách cân và cờ "Chữ tiêu đề dài — nên rút gọn": F-074 mục 4a). Ví dụ vừa 1 dòng: "Anh chúc mừng sinh nhật em". Câu dài như "AI phát triển quá nhanh, học lên Thạc sĩ, Tiến sĩ có còn ổn không?" cần rút gọn (bị gắn cờ).
    - Bản đề xuất **chỉ bỏ bớt từ** của câu hỏi gốc, đổi dấu câu/chữ hoa (như F-068 quy tắc an toàn); người dùng sửa tự do.
    - **Sửa tên riêng** theo từ điển tên riêng của hồ sơ creator (F-036 mục 14) trước khi hiển thị — ví dụ mẫu: "Pew Noi"/"Piu Noi" → **Pewnoy**; "Adipu"/"Andepil"/"UPU" → **Andipew**; **PewPew**, **POPO** giữ đúng chữ hoa.
    - Style (font, cỡ, hiệu ứng chữ nổi nền màu, vị trí) lấy từ **mẫu chữ của hồ sơ creator**; chuẩn hoá Unicode NFC. Hồ sơ talkshow mẫu và trường hợp không có hồ sơ dùng **mẫu chữ "Highlight mặc định"** — chữ trắng viền đen, bóng đổ, mỗi dòng một dải nền vàng #F9D308 dạng nét cọ, font Texturina 700 (thiếu thì Baloo 2), cỡ cố định 68 px (đổi 2026-12-23), đứng yên, căn giữa, đáy khối cách khung nguồn ≈ 42 px; tự xuống dòng cân, **luôn tối đa 2 dòng** — quá dài thì không giảm cỡ, không cắt chữ, chỉ gắn cờ "Chữ tiêu đề dài — nên rút gọn" (Đã chốt 2026-12-16, Q-F074-6) — **Đã chốt 2026-12-16 từ clip mẫu của chủ dự án**, chi tiết F-074 mục 4a.
    - Từ tục trong chữ câu hỏi được che theo F-036 mục 7.
    - **Clip thêm thủ công** *(Đã chốt 2026-12-05 — thay "bắt buộc nhập" của thiết kế DQ-33)*: Given người dùng thêm clip thủ công trong bước duyệt, Then **không bắt buộc gõ tay** chữ câu hỏi; người dùng bấm **"Autocut highlight"** để app tạo chữ theo đúng các quy tắc mục này từ nhận dạng của đoạn (F-074 mục 3), vẫn sửa tay được. Khi bấm "Tạo dự án", clip thủ công chưa có chữ được tự chạy Autocut highlight; vẫn không có chữ → clip vẫn được tạo với cờ "Chưa có chữ tiêu đề" và liệt kê trong tổng kết (không chặn) — đề xuất BA, F-074 quy tắc.
11. **Bố cục highlight**
    - Canvas **9:16 1080×1920, 30 fps, nền đen**; mặc định khung nguồn 16:9 **vừa bề ngang (1080 × ≈ 607), căn giữa dọc** (bố cục của creator mẫu — **Đã chốt 2026-12-16 từ clip mẫu**, F-074 mục 4a); hồ sơ creator có thể dùng preset F-064 thay thế.
    - *(2026-12-17 — clip mẫu thứ hai `12132026_HL01.mov`, "mẫu hl có cả phụ đề")* Preset "Highlight mặc định" có **phụ đề chạy karaoke** (1 dòng, 1–3 từ/câu, dưới khung nguồn, từ đang nói tô vàng) — F-074 mục 4a "Phụ đề chạy", F-036 mục 4a, 6a. Hồ sơ talkshow mẫu dùng preset này nên **cũng bật phụ đề** (Đã chốt 2026-12-17 — Q-F074-8; thay ghi nhận cũ "highlight talkshow không có phụ đề chạy"). Khi tạo dự án, phụ đề mỗi clip highlight lấy từ kết quả nhận dạng đã có của buổi live (không nhận dạng lại).
12. **Tắt từ tục**
    - Sau khi tạo dự án, app tự chạy F-053 (quét thường, và quét kỹ cho clip "đoạn chửi nhiều") cho từng clip và đưa vào **bước duyệt** (không tự áp dụng). Tổng kết liệt kê các clip đoạn chửi nhiều cần nghe lại.
    - Dự án tạo ra được gắn creator của hồ sơ đã chọn; vùng tắt tiếng khi áp dụng có kiểu xử lý theo **preset từ tục của creator** (ví dụ hồ sơ talkshow mẫu đặt "Tắt hẳn" như skill), không có preset thì "piu" (F-051 mục 4c).
    - Bản talkshow dài dùng **cùng** các vùng tắt tiếng đã duyệt của phần chung với highlight (không phải duyệt lại chỗ đã duyệt), cộng quét cho phần chỉ có ở bản dài.
13. **Tạo dự án — hai đầu ra mỗi buổi live**
    - **(a) Dự án highlight** `<MMDDYYYY>Talkshow`: mặc định **một dự án chứa mọi clip highlight nối tiếp** theo thứ tự thời gian, mỗi clip có ranh giới rõ (mỗi clip một dòng chữ câu hỏi); tuỳ chọn "mỗi clip một dự án". *(Đã chốt 2026-12-05)* Mỗi clip highlight là một **clip con** (F-074 mục 1) có mã HL và **title** = chữ câu hỏi đã duyệt. Người dùng xem danh sách clip: vị trí trên timeline, thời điểm nguồn, độ dài, câu hỏi.
    - **(b) Dự án talkshow dài** `<MMDDYYYY>Talkshow_Full`: canvas **16:9 1920×1080**, chỉ phần nói chuyện chính, **không có chữ câu hỏi**, cùng vùng tắt tiếng, **giữ** màn trả lời bằng bài hát; bỏ thêm (riêng bản dài): đoạn streamer đọc/gõ mật khẩu hoặc email thành tiếng, chờ tải, tìm/phát clip của người khác, khoảng "đi lấy nước"; bỏ cuộc gọi với bạn và câu hỏi tuyển dụng như highlight.
    - Người dùng chọn tạo (a), (b) hoặc cả hai (mặc định cả hai).
    - Tạo 36 clip từ một nguồn: thao tác tạo (không tính bước tự động chạy nền) ≤ **30 giây** desktop tham chiếu.
    - Dự án tạo ra là dự án bình thường (F-001).
    - **Mở lại buổi live sau khi đã tạo dự án** *(Đã chốt 2026-12-07 — DQ-30, theo đề xuất Designer)*: buổi live giữ trạng thái **"Đã tạo dự án"** cùng kết quả duyệt và **mở lại được** để xem/duyệt tiếp (máy tính). Given buổi đã tạo dự án, When bấm "Tạo dự án" lần nữa, Then app tạo **dự án mới** với hậu tố ` (2)`, ` (3)`… (ví dụ `11282026Talkshow (2)`); dự án đã tạo trước đó **không** bị cập nhật hay ghi đè (người dùng có thể đã sửa nhiều trên timeline). Từ dự án đã tạo có lối mở lại buổi live nguồn (cách hiển thị do Designer quyết).
14. **Chia phần bản talkshow dài**
    - Người dùng chia bản dài thành các phần `_01`, `_02`… (phần sau bắt đầu đúng chỗ phần trước kết thúc); app giữ quan hệ thời gian nguồn giữa các phần để F-067/F-069 tìm khoảnh khắc **trong từng phần** và tạo **mỗi phần một thumbnail**.
15. **Xuất hàng loạt highlight** *(Đã chốt 2026-12-05: thực hiện bằng **F-074** — danh sách chọn clip con, trạng thái Chưa xuất/Đã xuất/Đã sửa sau khi xuất/Lỗi, tên file theo mẫu có title, mã HL, chạy nền trên điện thoại theo F-023 mục 8a. Các gạch đầu dòng dưới đây là thông số riêng của hồ sơ talkshow; chỗ nào khác F-074 thì F-074 thắng.)*
    - Xuất mỗi clip highlight thành **một file**: tên `<MMDDYYYY>_HLxx` (xx hai chữ số, ví dụ `11282026_HL05`) — *nay là mẫu tên file của hồ sơ talkshow mẫu; mẫu mặc định có title `{ngày live}_{HL}_{title}` (F-074 mục 7, Q-F074-1)*; người dùng chọn **số bắt đầu** và ~~**xuất tất cả / chỉ các clip chưa xuất**~~ chọn clip trong **danh sách** (chọn tất/bỏ chọn/chưa xuất + đã sửa — F-074 mục 9).
    - **Không bao giờ ghi đè**: file trùng tên → bỏ qua clip đó và báo trong tổng kết.
    - Biên mỗi file chính xác tới **khung** theo ranh giới clip trên timeline **tại thời điểm xuất** (người dùng thường sửa timeline sau khi app dựng — app đọc trạng thái mới nhất).
    - Thông số mặc định của preset xuất highlight: 1080×1920, 30 fps, H.264 ~**6 Mbps** (~~~12 Mbps theo skill~~ — **Đã chốt 2026-12-16** theo clip mẫu của chủ dự án), AAC **192 kbps 44,1 kHz**, chuẩn màu BT.709 (đổi được theo F-023).
    - Sau khi xuất: kiểm tra thời lượng mỗi file = thời lượng clip **±1 khung** (báo file lệch); Should: tạo **bảng ảnh khung đầu** của mọi file (ví dụ 8×2 ô) để kiểm nhanh chữ câu hỏi.
    - Thư mục xuất mặc định = thư mục ngày live `<MMDDYYYY>` cạnh file nguồn (cấu hình được).
16. **Nguồn bị thay bằng bản đã cắt** (Should)
    - Given người dùng thay file nguồn bằng bản đã cắt bớt đầu (cùng tên), When mở dự án, Then app phát hiện độ lệch thời gian bằng cách so sánh đường năng lượng âm thanh (đầu và cuối file), dời toàn bộ clip/vùng tắt tiếng/phụ đề theo độ lệch, **giữ mọi chỉnh sửa** của người dùng, và báo độ lệch đã áp dụng; không xác định được độ lệch → báo, không tự sửa.
17. **Chất lượng đề xuất** (bộ mẫu: ≥ 3 buổi live của chủ dự án đã có bản dựng cuối — Q-14)
    - ≥ **70%** clip chủ dự án giữ lại có một clip đề xuất chồng ≥ **50%** thời lượng (đề xuất BA).
    - 0 clip cắt mất chữ (mục 5); 100% clip > 3 phút có cờ (mục 6).
    - ≥ **90%** chữ câu hỏi đề xuất đúng tên riêng trong từ điển.
18. **Highlight game** *[Draft — chưa có skill]*: khung chung — thời lượng mặc định 15–90 giây, tối đa 20 đề xuất (1–50), áp preset F-064, tín hiệu phấn khích âm thanh/tiếng cười/từ khoá; chỉ tiêu ≥ 50% đề xuất được giữ.
19. **Nền tảng** *(Đã chốt 2026-12-05 — Q-20e)*
    - **Máy tính (Windows 10 64-bit+, macOS 12+):** có đầy đủ mục 1–17 (và mục 18 khi làm ở v2). Chỉ tiêu thời gian đo trên laptop i5-1135G7 và MacBook Pro M1 (mục 2, 13).
    - **Điện thoại (iOS, Android) ở MVP: không có** các phần riêng của F-063: chọn "dựng tự động", phân tích buổi live (mục 2–4), đề xuất/duyệt clip (mục 5–10), tạo dự án highlight/talkshow dài (mục 13), chạy lại bộ quy tắc, ~~xuất hàng loạt `<MMDDYYYY>_HLxx` (mục 15)~~, phát hiện nguồn bị thay (mục 16).
      - *(Đã chốt 2026-12-05)* **Xuất hàng loạt clip con** (mục 15) và nút **"Autocut highlight"** nay **có trên điện thoại** qua **F-074** (iOS bắt buộc, Android khi có bản Android): xuất lô có danh sách chọn, ~~chạy nền~~ rời app khi đang xuất theo F-023 mục 8a (**Đã chốt 2026-12-05 lần 2:** iPhone **không xuất ngầm** — tạm dừng an toàn, thông báo nhắc, mở lại tự tiếp tục từ clip dở, màn hình không tự khoá trong lúc xuất; Android xuất ngầm); Autocut highlight dùng phụ đề đã có trong dự án hoặc nhận dạng **chỉ đoạn đã chọn** (không phân tích cả buổi live).
      - Given người dùng trên điện thoại, When tìm chức năng dựng tự động, Then app **không** cho bắt đầu phân tích; nếu có hiển thị lối vào thì phải kèm thông báo rõ *"Tự dựng talkshow chỉ có trên máy tính (Windows, macOS)"* (có hiển thị lối vào hay không do Designer quyết).
      - F-062 trên điện thoại vẫn tải video bình thường (chỉ Wi-Fi); video tải về **không** được tự đưa vào F-063.
    - **Mở dự án đã dựng sẵn trên điện thoại:** dự án do F-063 tạo là dự án bình thường (F-001, mục 13). Given dự án đó có trên điện thoại, When mở, Then mở và sửa tiếp được bằng các tính năng có trên mobile (timeline, cắt/trim, chữ câu hỏi F-015, bố cục F-013/F-064, vùng tắt tiếng đã tạo xem/sửa/thêm theo F-051/F-054, quét từ cấm F-053, export từng dự án F-023); mọi clip, đoạn bỏ, chữ, vùng tắt tiếng giữ nguyên. Các thao tác riêng của F-063 nêu trên không có.
      - ~~**Giới hạn MVP:** hiện MVP **chưa có cách chuyển dự án** từ máy tính sang điện thoại (gói dự án kèm media — Q-F001-2 còn mở; đồng bộ dự án F-050 ở v3). Vì vậy ở MVP, việc sửa tiếp trên điện thoại chỉ khả thi khi có cách chuyển dự án — xem Q-F063-2.~~ *(Thay thế — Đã chốt 2026-12-05, Q-F063-2)*
      - **Chuyển dự án sang điện thoại (MVP M3):** dùng **gói dự án F-073**. Given dự án do F-063 tạo trên máy tính, When người dùng xuất gói (F-073) và nhập gói trên iOS/Android, Then dự án mở và sửa tiếp được như mô tả ở trên. Gói mang theo dữ liệu riêng của F-063 (đề xuất đã duyệt/bỏ, chia phần, quan hệ thời gian nguồn, thông tin buổi live F-062) và hồ sơ creator gắn với dự án (F-073 mục 2d, 2e).
      - Given dự án F-063 mở trên điện thoại từ gói, Then app hiện thông báo một lần liệt kê phần chỉ có trên máy tính (chạy lại bộ quy tắc, duyệt đề xuất, ~~xuất hàng loạt HL~~ *(có trên điện thoại qua F-074 — Đã chốt 2026-12-05)*, phát hiện nguồn bị thay) — F-073 mục 10; dữ liệu đó được **giữ nguyên**.
      - **Khứ hồi:** Given dự án đã sửa trên điện thoại được xuất gói về lại máy tính, Then dữ liệu riêng của F-063 vẫn dùng tiếp được và mọi chỉnh sửa trên điện thoại được giữ (F-073 mục 10). Nhập lại tạo dự án mới, không ghi đè bản trên máy tính (F-073 mục 11, Q-F073-2).
      - Gói dùng tuỳ chọn "Chỉ đoạn được dùng" (F-073 mục 7b — Should MVP, Đã chốt 2026-12-05, Q-F073-1) hoặc "Bản nhẹ" (F-073 mục 7c — v2) *(bản trước ghi "F-073 mục 7, đề xuất")*: thao tác cần toàn bộ nguồn buổi live (chạy lại phân tích, mục 16) không làm được trên dự án nhập từ gói đó — báo rõ.
    - Mobile ở giai đoạn sau: chưa lên kế hoạch; khi đưa lên mobile phải đặt chỉ tiêu riêng trên Galaxy S20 FE (Exynos 990) và iPhone 15 Pro Max.
20. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
    - **m5 — "0 clip cắt mất chữ":** chấm theo quy ước chú thích dữ liệu mẫu (PRD mục 6.3): một clip "cắt mất chữ" khi mép đầu nằm **sau** điểm bắt đầu âm tiết đầu của câu hỏi, hoặc mép cuối nằm **trước** điểm kết thúc âm tiết cuối của câu trả lời, theo mép chuẩn đã chú thích (lệch > 20 ms tính là cắt). Mép chuẩn của ≥ 36 clip do chủ dự án cung cấp (bản dựng cuối — Q-14) và được 2 người chú thích lại theo PRD 6.3.
    - **m9 — "cuộc gọi điện thoại":** đây là **nhãn gợi ý** (không chọn sẵn, không loại tự động), nên **không** là tiêu chí pass/fail độ chính xác; Tester chỉ kiểm: khi đoạn có dấu hiệu Dev đã công bố (Dev ghi trong ADR trước nghiệm thu M3, ví dụ từ "alo" + đổi đặc trưng âm thanh dải hẹp), đề xuất mang nhãn "cuộc gọi" và vẫn chọn/bỏ được.
    - **A14 (F-074):** clip bị bỏ qua vì trùng tên file áp như F-074 mục 13.
    - **A17:** hồ sơ talkshow mẫu xuất AAC 44,1 kHz như mục 15; đây là ngoại lệ được ghi ở F-023 mục 2.

## Quy tắc nghiệp vụ & giới hạn
- Không có bước nào tự đăng/tự xuất; người dùng duyệt trước khi tạo dự án và trước khi xuất. Tắt tiếng vẫn qua bước duyệt F-053.
- Bộ quy tắc (ngưỡng độ dài, khoảng đệm biên, từ khoá câu hỏi/loại bỏ, ngưỡng độ sáng, độ dài dòng chữ, mẫu tên file) **cấu hình được** theo hồ sơ creator để cập nhật khi chủ dự án sửa skill — hình thức do Dev quyết.
- Đặt tên theo **ngày live giờ Việt Nam**, không theo ngày đăng (F-062 mục 6).
- Mọi xử lý trên thiết bị, không gửi media lên máy chủ.

## Trường hợp biên & lỗi
- Bộ nhận dạng đặt một từ sớm ~1 giây (vào khoảng nghỉ trước đó): biên theo đường năng lượng (mục 5) bù lại; nếu vẫn lệch, người dùng chỉnh tay.
- Câu ảo giác ("Hãy subscribe cho kênh…", "Cảm ơn các bạn đã theo dõi") trên đoạn nhạc/im lặng: không được coi là câu hỏi hay câu trả lời.
- Buổi live không có lời nói hoặc không có câu hỏi nghe được: báo rõ, không tạo clip.
- Video nguồn thiếu file giữa chừng: dừng phân tích, báo lỗi; kết quả dở dang không dùng.
- Thiếu dung lượng cho đệm phân tích hoặc xuất: báo trước khi chạy.
- Tên dự án/file đã tồn tại (ví dụ `<date>_Thumb` đã dùng cho việc khác): không dùng lại, thêm hậu tố và báo.

## Phụ thuộc
- F-062 (nguồn từ link, ngày live), F-002, F-001, F-003, F-004, F-013 (crop khung nguồn), F-064 (preset bố cục), F-015 (mẫu chữ), F-036 (nhận dạng có mốc từng từ, từ điển tên riêng, lọc câu ảo giác), F-037 (khoảng lặng), F-052/F-053 (từ cấm, quét kỹ, đoạn chửi nhiều), F-023 (xuất), F-066–F-069 (thumbnail từng phần), F-057 (nhạc, v2 — mục 8 dùng tín hiệu riêng nếu F-057 chưa có), F-049 (template — xem Q-F063-1), F-073 (gói dự án — chuyển dự án sang điện thoại, mục 19), **F-074** (clip con, nút Autocut highlight, xuất lô có danh sách chọn — mục 10, 13, 15, 19; Đã chốt 2026-12-05).

## Câu hỏi mở
- **Q-F063-3 — Đã chốt 2026-12-17 (theo đề xuất):** có tuỳ chọn "chỉ chọn sẵn tối đa N clip" (mặc định tắt), ưu tiên theo quy tắc nhìn thấy được ở mục 9b, không hiện điểm. Câu gốc: "Tự dựng N clip tốt nhất" — anh có cần giới hạn số clip chọn sẵn không (mỗi buổi ~30–40 clip)? Nếu cần, ưu tiên theo quy tắc nhìn thấy được ở mục 9b (không có điểm số — giữ DQ-28) có đủ không, hay anh muốn tiêu chí khác (ví dụ ưu tiên câu hỏi donate, câu trả lời dài)?
- *(Đã chốt 2026-12-05 qua Q-30)* Q-20d: bộ quy tắc Talkshow hỏi–đáp vào **MVP M3**; highlight game để v2.
- *(Đã chốt 2026-12-05)* Q-27: hồ sơ creator có preset xử lý từ tục (F-051 mục 4c).
- *(Đã chốt 2026-12-05)* Q-20e: ~~F-063 cần trên mobile hay chỉ desktop? (Mục 2 chỉ tiêu mobile chờ câu này.)~~ → bản đầu **chỉ chạy trên máy tính (Windows, macOS)**; điện thoại không có chức năng này ở MVP, chỉ mở/sửa tiếp dự án đã dựng sẵn bằng tính năng thường (mục 19).
- *(Đã chốt 2026-12-05)* Q-F063-2: ~~MVP chưa có cách chuyển dự án từ máy tính sang điện thoại (Q-F001-2). Anh có cần **sửa tiếp trên điện thoại** dự án đã dựng ở máy tính ngay MVP không? Nếu cần, Q-F001-2 (xuất/nhập gói dự án kèm media) phải chốt và đưa vào MVP; nếu không, mục 19 phần "mở dự án trên điện thoại" chỉ có hiệu lực khi có cách chuyển dự án.~~ → **CẦN** ngay MVP; Q-F001-2 chốt theo; tính năng mới **F-073** xuất/nhập gói dự án (Must, M3) — mục 19.
- *(Đã chốt 2026-12-05)* DQ-33 (câu hỏi thiết kế): ~~clip thêm thủ công bắt buộc nhập chữ câu hỏi?~~ → **không bắt buộc**; dùng nút "Autocut highlight" (F-074), vẫn sửa tay được (mục 10).
- Q-F063-1: "Hồ sơ creator" có gộp với template dự án F-049 không?
- Câu mới liên quan ở F-074: Q-F074-1 (tên file mặc định có title), Q-F074-2 (xuất lại clip đã sửa), Q-F074-3 (khoá mã HL — đề xuất cho DQ-31a), Q-F074-4, Q-F074-5. *(Đã chốt 2026-12-07: Q-F074-1…4 theo đề xuất — xem F-074.)*
- *(Đã chốt 2026-12-07)* DQ-28 không điểm số (mục 9a); DQ-29 chạy lại giữ chỗ sửa tay (mục 2); DQ-30 mở lại buổi, tạo lần nữa ra dự án mới " (2)" (mục 13); DQ-32 chặn nguồn > 4 giờ (mục 1).
- Q-14 (chung): cần bản dựng cuối của ≥ 3 buổi live (danh sách clip + biên + vùng tắt tay) làm bộ mẫu đo mục 3, 5, 9, 17.
