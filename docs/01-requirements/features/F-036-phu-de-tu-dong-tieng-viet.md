# F-036 Phụ đề tự động tiếng Việt
Ưu tiên: Must | Giai đoạn: MVP (mốc M3) | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ — được phép **thiếu** tính năng AI nặng như tính năng này trên bản Android (khi thiếu phải báo rõ "chưa hỗ trợ trên Android"; danh sách tối thiểu của bản Android — Q-33). Chỉ tiêu ghi "đo trên Galaxy S20 FE"/"mobile tham chiếu" đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên iPhone 15 Pro Max (và desktop tham chiếu), **mục tiêu mềm** trên Galaxy S20 FE. Câu chữ gốc giữ nguyên để lưu lịch sử.

> Ghi chú: chủ dự án chốt **đưa vào MVP** (Q-01, 2026-12-04); nhận dạng giọng nói chạy **offline trên thiết bị** (Q-02). Dùng chung nền tảng nhận dạng có mốc thời gian từng từ với F-053. Yêu cầu mới của chủ dự án: **từ tục trong phụ đề mặc định thay bằng chữ "piu"**, mỗi âm tiết một "piu" (mục 7).
> Mọi số liệu là **đề xuất của BA**, phải hiệu chỉnh khi có bộ dữ liệu mẫu (Q-14). Thiết bị tham chiếu: PRD mục 6.1.

> **Cập nhật 2026-12-04 (từ skill của chủ dự án):** thêm **lọc câu ảo giác** của bộ nhận dạng (mục 13) và **từ điển tên riêng** theo creator (mục 14). Ghi nhận: highlight talkshow của chủ dự án **không có phụ đề chạy**, chỉ có một dòng chữ câu hỏi (F-063 mục 10); vlog của chủ dự án **không có chữ trên màn hình**. Phụ đề vẫn cần cho P3 và cho phân tích (F-053, F-063, F-068).

> **Cập nhật 2026-12-17 — chủ dự án gửi clip highlight mẫu thứ hai (`12132026_HL01.mov`) và nói "mẫu hl có cả phụ đề":** highlight 9:16 **có phụ đề chạy** (thay ghi nhận 2026-12-04 "highlight không có phụ đề chạy" ở trên — ghi nhận đó đúng với skill cũ, nay preset "Highlight mặc định" có phụ đề). Thêm **mục 4a** (chia **câu ngắn 1–3 từ** theo mốc từng từ, không xuống dòng) và **mục 6a** (kiểu **karaoke theo từ**: chữ trắng, từ đang nói tô vàng). Q-F036-2 (làm nổi từng từ) **chuyển vào MVP (M3)** vì preset highlight cần. Vị trí/kiểu cụ thể của preset ở F-074 mục 4a. **Đã chốt 2026-12-17 theo đề xuất:** Q-F036-4, Q-F036-5, Q-F036-6. Q-F036-7: font phụ đề highlight **Texturina 700** (chủ dự án chọn 2026-12-17).

## Bối cảnh
- P2 (highlight) và P3 (talkshow) cần phụ đề tiếng Việt cho gần như mọi video; gõ tay là thao tác tốn thời gian nhất.
- Nhu cầu: app nghe và tạo phụ đề có dấu, chia đoạn hợp lý, đúng thời gian; người dùng sửa nhanh, đặt style một lần cho cả phụ đề; xuất kèm video (chữ in trên hình) hoặc file SRT.
- Clip highlight có từ tục đã được tắt tiếng (F-051/F-053/F-054); chữ trong phụ đề tại đó cũng phải được che, mặc định bằng "piu".

## Thuật ngữ
- **Track phụ đề:** track chứa các đoạn phụ đề của dự án (Designer quyết cách hiển thị trên timeline).
- **Đoạn phụ đề:** một khối chữ hiển thị trong một khoảng thời gian (thời điểm đầu, cuối, văn bản 1–2 dòng).
- **Từ có mốc:** mỗi từ trong đoạn có mốc đầu/cuối do bộ nhận dạng cung cấp; dùng cho che chữ, cho F-053 và F-065.
- **Chữ thay thế:** chuỗi dùng để che một âm tiết tục trong phụ đề; mặc định "piu".
- **Văn bản gốc / văn bản hiển thị:** văn bản gốc là chữ nhận dạng hoặc người dùng sửa; văn bản hiển thị là văn bản gốc sau khi áp che chữ.

## User stories
- Là editor talkshow, tôi muốn bấm một lần để app tạo phụ đề tiếng Việt có dấu cho toàn bộ video 30 phút.
- Là editor highlight, tôi muốn phụ đề clip dọc ngắn gọn mỗi lần một dòng, chữ to, dễ đọc.
- Là editor, tôi muốn sửa chữ sai, gộp/tách đoạn và kéo thời gian đoạn ngay trên timeline.
- Là editor, tôi muốn đặt style (font, màu, viền, nền, vị trí) một lần cho toàn bộ phụ đề.
- Là editor highlight, tôi muốn từ tục trong phụ đề tự biến thành "piu", khớp với chỗ đã tắt tiếng, để video sạch cả tiếng lẫn chữ.
- Là editor, tôi muốn nhập/xuất file SRT để dùng phụ đề có sẵn hoặc đăng kèm video.
- *(2026-12-17)* Là editor highlight, tôi muốn phụ đề hiện từng cụm 1–3 từ theo lời nói, từ đang nói sáng màu vàng, để người xem đọc kịp và theo nhịp nói như clip mẫu.
- *(2026-12-17)* Là editor, tôi muốn sửa chữ/thời gian từng cụm và tắt được hiệu ứng tô màu từng từ khi không cần.

## Acceptance criteria (Given/When/Then)
1. **Phạm vi tạo phụ đề**
   - Given dự án, When chọn tạo phụ đề tự động, Then chọn được phạm vi: **clip đang chọn** hoặc **toàn bộ dự án**; chỉ xử lý **phần đang dùng** (sau trim) của clip có âm thanh (+ tối đa 2 giây đệm mỗi bên để nhận dạng ổn định).
   - Mặc định **bỏ qua** clip nhạc nền (F-018), clip nhạc thay thế (F-055) và clip tắt tiếng cả clip (F-014); người dùng thêm/bỏ từng clip được trước khi chạy.
   - Given đoạn âm đã được nhận dạng (bởi F-053 hoặc lần chạy trước, **trong dự án này hoặc dự án khác trên cùng thiết bị** — mục 12) và nguồn chưa đổi, Then **không nhận dạng lại**; tạo phụ đề từ kết quả có sẵn trong ≤ **3 giây** cho 10 phút âm thanh.
   - Given dự án đã có phụ đề trong phạm vi, When tạo lại, Then hỏi: **thay thế** phụ đề trong phạm vi / **huỷ**; không tự ghi đè phần người dùng đã sửa khi chưa xác nhận.
2. **Nhận dạng, tiến độ, offline**
   - Hiển thị tiến độ %, thời gian còn lại, nút huỷ; huỷ thì dự án không thay đổi.
   - **Thời gian (đề xuất, trên thiết bị):** 10 phút âm thanh ≤ **3 phút** desktop tham chiếu (đo trên laptop i5-1135G7), ≤ **6 phút** mobile tham chiếu (đo trên Galaxy S20 FE); 90 giây ≤ **20 giây** desktop (i5-1135G7), ≤ **45 giây** mobile (S20 FE); MacBook Pro M1 và iPhone 15 Pro Max cũng phải đạt các mức tương ứng (cùng chỉ tiêu F-053, vì dùng chung nền tảng). Tối đa một lần chạy: ≥ **90 phút** âm thanh.
   - Chạy khi **không có mạng**; không gửi âm thanh/văn bản lên máy chủ. Mô hình nhận dạng **đóng gói sẵn trong app** (chủ dự án chốt 2026-12-04 — PRD NFR-05, NFR-10): Given app vừa cài xong, thiết bị chưa từng có mạng, When tạo phụ đề, Then chạy bình thường, không có bước tải mô hình.
   - Trong lúc chạy, người dùng vẫn xem preview và thao tác timeline (Should); clip bị trim/xoá trong lúc chạy thì kết quả của clip đó bị loại và báo cần chạy lại.
   - Mobile chuyển nền: được phép tạm dừng; quay lại tiếp tục hoặc báo cần chạy lại; không crash.
2a. **Nhận dạng video dài theo khối, dừng giữa chừng chạy tiếp được** *(bổ sung 2026-12-17 — **tham khảo tính năng** từ một dự án mã nguồn mở cùng loại; **Đã chốt 2026-12-17 theo đề xuất (Q-41h): M3** cùng F-036)*
   - Âm thanh dài được xử lý theo **khối ~5 phút** (độ dài cụ thể Dev quyết, có phần chồng ở mép để không mất/cắt đôi từ); kết quả mỗi khối **lưu ngay** vào bộ đệm nhận dạng (mục 12) khi khối xong.
   - Given đang nhận dạng buổi live 3 giờ và app bị tắt/máy ngủ/người dùng huỷ ở phút 95, When chạy lại cho cùng nguồn, Then app **chạy tiếp từ khối chưa xong** (làm lại ≤ 1 khối), không nhận dạng lại phần đã xong; tiến độ hiển thị đúng phần đã có.
   - Chỗ nối giữa hai khối: không lặp từ, không mất từ (Tester so văn bản quanh mép khối với lượt nhận dạng liền mạch trên bộ mẫu: chênh ≤ 1 từ mỗi mép — đề xuất BA); mốc từ liên tục.
   - Kết quả từng khối dùng được ngay khi khối xong (Should): phụ đề/transcript của phần đầu hiện dần, F-063 có thể bắt đầu phân tích phần đã có.
   - Trên iPhone: rời app → tạm dừng sau khối hiện tại hoặc giữa khối (Dev quyết), mở lại chạy tiếp (như mục 2 "Mobile chuyển nền").
3. **Chất lượng nhận dạng** (đề xuất; đo trên bộ mẫu Q-14 có phụ đề chuẩn gõ tay)
   - **Tỉ lệ lỗi từ (WER)** ≤ **15%** với giọng nói rõ, ít nền (talkshow/podcast thu âm tốt); ≤ **25%** với clip highlight có nền game/nhạc vừa phải.
   - Đúng dấu tiếng Việt: chữ đúng nhưng sai dấu được tính là lỗi; văn bản ở dạng Unicode NFC.
   - **Thời gian đoạn:** mép đầu/cuối của đoạn lệch ≤ **200 ms** so với lúc bắt đầu/kết thúc lời nói tương ứng trong ≥ **90%** đoạn.
   - Có dấu câu cơ bản (chấm, phẩy, hỏi) và viết hoa đầu câu (Should); nếu mô hình không hỗ trợ, phụ đề vẫn hợp lệ không dấu câu.
4. **Chia đoạn**
   - Mỗi đoạn tối đa **2 dòng**; số ký tự tối đa mỗi dòng cấu hình được **10–60**; mặc định **42** với dự án 16:9/1:1/4:5 và **20** với dự án 9:16 (đề xuất, chờ xác nhận — Q-F036-1). Với 9:16 mặc định **1 dòng/đoạn**.
   - Thời lượng đoạn: tối thiểu **0,7 giây**, tối đa **7 giây** (trừ khi một từ dài hơn).
   - Ngắt đoạn ưu tiên tại: khoảng lặng ≥ **300 ms**, dấu câu, đổi người nói (nếu nhận biết được); không tách đôi một từ.
   - Các đoạn **không chồng thời gian** nhau; khoảng trống giữa 2 đoạn < **150 ms** thì kéo dài đoạn trước cho liền (tránh nhấp nháy).
4a. **Chế độ chia "câu ngắn theo từ"** *(bổ sung 2026-12-17 — clip mẫu `12132026_HL01.mov`; số liệu ghi "đề xuất BA" chưa duyệt riêng)*
   - **Từ** = một âm tiết/chữ cách nhau bởi khoảng trắng trong văn bản (dấu câu đi kèm từ đứng trước, không tính là từ).
   - Track phụ đề có hai chế độ chia: **"Theo dòng"** (mục 4 — mặc định cho dự án thường) và **"Câu ngắn theo từ"** (mặc định của preset "Highlight mặc định" — F-074 mục 4a). Đổi chế độ chia lại toàn bộ đoạn **tạo tự động** chưa sửa tay trong phạm vi, 1 bước undo; đoạn đã sửa tay → hỏi Giữ / Chia lại.
   - **Số từ tối đa mỗi câu:** mặc định **3**; chỉnh được **1–5** (Đã chốt 2026-12-17 — Q-F036-4). Mỗi câu chỉ **1 dòng**, **không bao giờ xuống dòng**.
   - **Chia theo mốc từng từ** của nhận dạng:
     - Bắt đầu câu mới tại: khoảng lặng giữa hai từ ≥ **300 ms**, sau dấu câu (. , ? ! :), đổi người nói (nếu nhận biết được), hoặc khi câu đã đủ số từ tối đa.
     - Một chuỗi từ liền (không có điểm ngắt trên) dài hơn số từ tối đa được chia **cân**, tránh câu 1 từ đứng lẻ khi có cách khác (đề xuất BA; với tối đa 3: 4 từ → 2+2, 5 → 3+2, 7 → 3+2+2, 8 → 3+3+2).
     - Câu hiển thị từ **mốc đầu của từ đầu** đến **mốc cuối của từ cuối**; không áp thời lượng tối thiểu 0,7 s của mục 4 (cụm 3 từ thường chỉ ~0,4–0,9 s).
     - Hai câu liền nhau cách < **150 ms** → kéo dài câu trước cho liền (như mục 4, tránh nhấp nháy); cách ≥ 150 ms → khoảng giữa **không hiện gì**. Khoảng lặng, đoạn chỉ có nhạc/tiếng nền → không hiện phụ đề.
     - Các câu không chồng thời gian.
   - **Câu rộng quá bề rộng cho phép** (Đã chốt 2026-12-17 — Q-F036-6): bề rộng tối đa một câu = bề rộng an toàn của preset (preset highlight: **972 px** trên canvas 1080, đo bằng **bề rộng hiển thị thật** với font và cỡ đang dùng). Câu vượt → app **tự chia câu đó thành các câu ít từ hơn** (chia thời gian theo mốc từ), **không** xuống dòng, **không** co chữ. Một từ riêng lẻ vẫn rộng hơn giới hạn → giữ nguyên, gắn cờ "Phụ đề tràn bề rộng". Đổi font/cỡ (F-015 mục 2a) → kiểm và chia lại các câu tự động chưa sửa tay.
   - **Acceptance criteria:**
     - Given lời nói "hôm nay anh em mình chơi game nhé" liền mạch (không lặng ≥ 300 ms, không dấu câu), tối đa 3 từ, Then 8 từ thành 3 câu "hôm nay anh" / "em mình chơi" / "game nhé" (3+3+2), mỗi câu 1 dòng, thời gian theo mốc từ.
     - Given 4 từ liền mạch, Then 2 câu 2+2 (không 3+1).
     - Given khoảng lặng 1,2 s giữa hai câu, Then trong khoảng đó không có chữ phụ đề nào trên preview và file xuất.
     - Given câu "à" (1 từ, đứng giữa hai khoảng lặng), Then là một câu 1 từ.
     - Given đổi số từ tối đa từ 3 sang 2, Then các câu tự động chưa sửa tay được chia lại ≤ 2 từ/câu, 1 bước undo.
     - Given câu 3 từ có bề rộng thật > 972 px ở font/cỡ của preset, Then câu được chia thành 2 câu (2+1 hoặc 1+2 theo bề rộng), mỗi câu ≤ 972 px, vẫn 1 dòng.
5. **Sửa phụ đề**
   - Sửa văn bản một đoạn; thêm đoạn mới tại playhead; xoá đoạn; **tách** đoạn tại vị trí con trỏ chữ (thời gian chia theo mốc từ nếu có, không thì theo tỉ lệ ký tự); **gộp** 2 đoạn liền kề.
   - Kéo mép đầu/cuối đoạn trên timeline; mép hút về khung hình theo fps dự án; không kéo chồng sang đoạn bên cạnh.
   - *(2026-12-17 — chế độ câu ngắn/karaoke, mục 4a, 6a)* Kéo mép câu làm mốc các từ trong câu **co giãn theo tỉ lệ** (từ đầu bám mép đầu, từ cuối bám mép cuối). **Sửa mốc từng từ** (kéo ranh giới giữa hai từ trong câu; mỗi từ ≥ 1 khung) — **Should** (đề xuất BA). Tách/gộp câu như đoạn thường; gộp tạo câu vượt số từ tối đa vẫn cho phép (người dùng quyết), nhưng câu vượt bề rộng gắn cờ "Phụ đề tràn bề rộng". Mỗi thao tác 1 bước undo.
   - Danh sách toàn bộ đoạn (thời điểm, văn bản); chọn một đoạn → playhead nhảy tới và phát từ đầu đoạn; desktop sửa liên tục được bằng bàn phím (Designer quyết phím).
   - **Tìm & thay thế** trong toàn bộ phụ đề (phân biệt/không phân biệt dấu tuỳ chọn).
   - Mỗi thao tác sửa là **1 bước undo** (sửa chữ tính khi rời ô sửa).
   - Sửa chữ một từ: mốc thời gian của từ đó được giữ nếu số từ không đổi; nếu số từ thay đổi, mốc các từ trong đoạn được ước lượng lại theo tỉ lệ ký tự (đánh dấu "ước lượng" cho F-053/F-065).
6. **Style**
   - Style của track phụ đề dùng thuộc tính text của F-015 (font, cỡ, màu, viền, bóng, nền chữ) và vị trí; áp dụng cho **mọi đoạn** trong 1 bước undo.
   - Vị trí mặc định: căn giữa ngang, đáy chữ cách đáy khung **15%** chiều cao (9:16) / **8%** (16:9); kéo được trên preview; hiển thị đúng dấu tiếng Việt, không bị cắt dấu trên/dưới.
   - Lưu style thành preset dùng lại giữa các dự án (Should; liên quan Q-F015-4).
6a. **Kiểu karaoke theo từ** *(bổ sung 2026-12-17 — clip mẫu `12132026_HL01.mov`; trước đây là Q-F036-2 "Should v2", nay **MVP (M3)** vì preset highlight cần)*
   - Track phụ đề có tuỳ chọn **"Tô màu từ đang nói"** (bật/tắt cho cả track, 1 bước undo); thuộc tính: **màu chữ thường** (preset highlight: trắng #FFFFFF) và **màu từ đang nói** (preset highlight: vàng **#FAFF0B**). Màu chọn được như F-015 mục 3. Chỉ đổi màu — không phóng to, không đổi vị trí chữ (đề xuất BA; hiệu ứng khác ngoài phạm vi MVP).
   - **Quy tắc tô:** tại thời điểm t trong một câu, từ có mốc đầu ≤ t và (t < mốc đầu của từ kế tiếp trong câu, hoặc là từ cuối) được tô **màu từ đang nói**; **chỉ một từ** được tô tại một thời điểm, các từ đã nói và chưa nói đều màu chữ thường (đúng như clip mẫu — Đã chốt 2026-12-17, Q-F036-5). Khoảng lặng ngắn giữa hai từ trong cùng câu → giữ màu ở từ vừa nói tới khi từ sau bắt đầu.
   - Không có mốc từng từ (phụ đề nhập SRT, đoạn gõ tay, đoạn sửa làm đổi số từ — mục 5) → mốc **ước lượng theo tỉ lệ ký tự** trong thời gian câu, vẫn tô; đánh dấu "mốc ước lượng" trong trình sửa.
   - Từ bị che bằng "piu" (mục 7): mỗi "piu" thay một âm tiết và được tô theo mốc của âm tiết đó; số từ của câu không đổi khi che.
   - **Acceptance criteria:**
     - Given câu "em mình chơi" có mốc từ 10,00–10,20 / 10,20–10,45 / 10,45–10,70 s, karaoke bật, dự án 30 fps, When phát và khi export, Then khung tại 10,10 s: "em" vàng, hai từ còn lại trắng; tại 10,30 s: chỉ "mình" vàng; tại 10,60 s: chỉ "chơi" vàng; thời điểm đổi màu lệch ≤ **1 khung** so với mốc từ.
     - Given karaoke tắt, Then mọi chữ màu chữ thường suốt câu; cách chia câu không đổi.
     - Given màu vàng của preset, Then màu từ đang nói trong file xuất ΔE2000 ≤ 3 so với #FAFF0B (PRD NFR-12).
     - Given câu có từ tục đã có vùng tắt tiếng "đ** m* m**" → "piu piu piu", Then mỗi "piu" vàng lần lượt theo mốc ba âm tiết gốc.
     - Given người dùng kéo mốc một từ (mục 5), Then thời điểm tô của từ đó đổi theo ngay trên preview (≤ 200 ms sau khi thả).
     - Preview phát karaoke ở tốc độ khung của dự án không rớt khung do phụ đề trên thiết bị tham chiếu (cùng chỉ tiêu F-007).
     - **Mốc từ đủ chính xác để tô** (đề xuất BA — hiệu chỉnh khi có Q-14): ≥ **90%** từ có mốc đầu lệch ≤ **150 ms** so với chú thích chuẩn.
7. **Che từ tục trong phụ đề ("piu")**
   - **Mặc định bật** (mức ứng dụng; tắt được).
   - **Chỗ cần che:** một từ trong phụ đề được che khi mốc thời gian của từ đó nằm **≥ 50%** trong một **vùng tắt tiếng mục đích "từ cấm"** đã áp dụng (F-051, tạo bởi F-053 hoặc F-054) **trên clip tương ứng**. Thêm/xoá/kéo mép vùng → phụ đề cập nhật theo trong ≤ **1 giây**, không cần chạy lại nhận dạng.
   - Ngoài ra, từ khớp danh sách từ cấm (F-052, cùng quy tắc khớp mục 4 của F-052) **nhưng chưa có vùng** được đánh dấu "cần xem" trong trình sửa phụ đề (không tự che), kèm thao tác "che và tắt tiếng chỗ này" (tạo vùng F-051 + che chữ, 1 bước undo).
   - **Quy tắc thay:** mỗi **âm tiết** tục được thay bằng **một** chữ thay thế, các chữ thay thế cách nhau bởi một khoảng trắng; dấu câu đứng sau từ được giữ. Ví dụ: "địt mẹ mày, nói gì vậy" → "piu piu piu, nói gì vậy". Chữ hoa đầu câu: nếu từ bị che đứng đầu câu, chữ thay thế viết hoa chữ cái đầu ("Piu").
   - **Chữ thay thế cấu hình được** (mức ứng dụng): 1–20 ký tự, không chứa khoảng trắng; mặc định "**piu**". Ví dụ đổi thành "***" → "*** *** ***".
   - Người dùng **bỏ che** hoặc **che thủ công** từng từ trong trình sửa (1 bước undo mỗi thao tác); che thủ công không tạo vùng tắt tiếng trừ khi chọn "che và tắt tiếng".
   - Văn bản gốc được giữ trong dự án (để bỏ che được); **preview, chữ in trên video và file SRT xuất ra** dùng văn bản hiển thị (đã che). Có tuỳ chọn khi xuất SRT: "xuất bản chưa che" (mặc định tắt).
   - Given F-053 quét xong và áp dụng 25 vùng, When mở phụ đề của cùng clip, Then 25 chỗ tương ứng đã hiển thị chữ thay thế, số chữ "piu" bằng số âm tiết từng chỗ.
8. **Nhập / xuất SRT**
   - **Xuất:** file SRT UTF-8, mốc thời gian theo timeline dự án (định dạng `hh:mm:ss,mmm`), sai lệch ≤ 1 ms so với timeline; tên file mặc định = tên dự án. Xuất được riêng (từ màn hình phụ đề) và cùng lúc khi export video (tuỳ chọn trong F-023 — liên quan Q-F023-2).
   - **Nhập:** file SRT UTF-8 (có/không BOM) → tạo đoạn trên track phụ đề theo thời gian timeline; nhập 2000 đoạn ≤ **2 giây**; dòng lỗi được bỏ qua và liệt kê số dòng lỗi; file không phải UTF-8 hoặc không đọc được → báo lỗi, dự án không đổi. Phụ đề nhập không có mốc từng từ (che chữ dựa trên ước lượng theo tỉ lệ ký tự).
   - Given phụ đề có sẵn tải kèm video từ link (F-062), Then nhập được như SRT.
9. **Hiển thị & export**
   - Phụ đề hiển thị trên preview đúng thời gian (lệch ≤ 1 khung theo fps dự án).
   - Export video (F-023): phụ đề được in lên hình, khớp preview (vị trí sai lệch ≤ 2 px ở 1080p; thời gian lệch ≤ 1 khung).
10. **Đi theo clip** (đề xuất BA; liên quan Q-F009-2)
    - Đoạn phụ đề tạo tự động gắn với **vị trí trong nguồn** của clip được nhận dạng: di chuyển clip → phụ đề đi theo; trim làm đoạn nằm ngoài phần dùng → đoạn bị ẩn (không mất), trim cắt một phần → đoạn rút ngắn theo; xoá clip → đoạn bị xoá theo (undo khôi phục); đổi tốc độ clip → thời gian đoạn co giãn theo tốc độ; split clip → đoạn nằm vắt qua điểm split được chia theo mốc từ.
    - Đoạn tạo tay hoặc nhập từ SRT gắn với **thời gian timeline** (không đi theo clip).
11. **Lưu**: phụ đề, văn bản gốc, mốc từ, trạng thái che lưu cùng dự án (F-001) và khôi phục đầy đủ.
12. **Bộ đệm nhận dạng mức ứng dụng** (quyết định 2026-12-04 trả lời câu hỏi của Dev BE — Q-F036-3; app nội bộ, offline)
    - **Được phép** lưu kết quả nhận dạng (văn bản + mốc từ) vào một bộ đệm **cục bộ trên thiết bị, mức ứng dụng**, dùng chung giữa mọi dự án trên thiết bị đó. Điều này **không trái** quy tắc "không lưu ra ngoài dự án" cũ: ý định của quy tắc là **không để dữ liệu rời khỏi thiết bị** (NFR-06); quy tắc đã được viết lại ở mục Quy tắc nghiệp vụ.
    - **Khoá nhận diện:** kết quả gắn với **nội dung âm thanh nguồn** (không phải đường dẫn file) + **phiên bản mô hình nhận dạng**; cách tính do Dev BE quyết (ADR). Given cùng một file nguồn (kể cả đã đổi tên/chuyển thư mục) được dùng ở dự án B sau khi đã nhận dạng ở dự án A, When tạo phụ đề ở B cho cùng đoạn, Then dùng lại kết quả theo chỉ tiêu mục 1 (≤ 3 giây/10 phút âm thanh).
    - Given nội dung file nguồn bị thay đổi, hoặc app cập nhật lên **phiên bản mô hình khác**, Then kết quả cũ trong bộ đệm **không** được dùng (nhận dạng lại).
    - Bộ đệm chỉ chứa **kết quả nhận dạng thô**; phụ đề người dùng đã sửa, trạng thái che chữ vẫn chỉ lưu trong dự án (mục 11). Dùng lại bộ đệm **không** ghi đè phần người dùng đã sửa ở dự án nào.
    - Dự án **không phụ thuộc** bộ đệm: Given xoá bộ đệm, When mở lại dự án đã có phụ đề, Then phụ đề và mốc từ vẫn đầy đủ (vì đã lưu trong dự án).
    - **Quản lý:** trong cài đặt hiển thị dung lượng bộ đệm và thao tác **xoá toàn bộ** (hỏi xác nhận). Giới hạn dung lượng mặc định **1 GB** (đề xuất BA, cấu hình được 100 MB–10 GB); vượt giới hạn thì tự xoá kết quả **lâu không dùng nhất** trước.
    - Bộ đệm **không** đi kèm khi xuất/chuyển dự án, **không** đồng bộ giữa thiết bị, **không** gửi lên máy chủ. Dùng chung cho F-053, F-065, F-060 (tự học giọng), F-063.
    - Xoá một dự án **không** bắt buộc xoá bộ đệm (dự án khác có thể đang dùng cùng nguồn).
13. **Lọc câu ảo giác của bộ nhận dạng** (bổ sung 2026-12-04 từ skill của chủ dự án)
    - Bối cảnh: trên đoạn nhạc, tiếng ồn hoặc im lặng, bộ nhận dạng hay "bịa" các câu quen thuộc như "Hãy subscribe cho kênh Ghiền Mì Gõ…", "Cảm ơn các bạn đã theo dõi", "đăng ký cho kênh", "ủng hộ kênh", "hẹn gặp lại"; có lúc rơi vào vòng lặp lặp lại cùng một câu tới hết file.
    - Có **danh sách câu ảo giác** mức ứng dụng (mặc định gồm các cụm trên; sửa/thêm được, 0–100 mục). Given đoạn nhận dạng khớp một mục trong danh sách, Then đoạn đó **không** tạo phụ đề, **không** dùng cho F-053/F-063/F-068, nhưng được ghi nhận là tín hiệu "có thể là nhạc/không lời" (F-063 mục 8).
    - **Không lặp vòng:** Given âm thanh 90 phút, Then phụ đề không có ≥ **3 đoạn liên tiếp** trùng nguyên văn cùng một câu trải dài > **20 giây** (kiểm trên bộ mẫu có đoạn nhạc dài). Nếu xảy ra lặp, phần lặp bị bỏ và vùng đó được nhận dạng lại hoặc để trống.
    - Lời nói thật trùng chữ với một mục (streamer thực sự nói "cảm ơn các bạn đã theo dõi"): chấp nhận có thể bị lọc nhầm; người dùng thêm đoạn tay. Tuỳ chọn tắt lọc cho một lần chạy.
14. **Từ điển tên riêng** (bổ sung 2026-12-04 từ skill — bộ nhận dạng nghe sai tên creator/cộng đồng/thương hiệu)
    - Mỗi mục: **dạng đúng** (1–40 ký tự, giữ chữ hoa như nhập) + 1–10 **dạng nghe nhầm** (1–5 âm tiết mỗi dạng). Từ điển thuộc **hồ sơ creator** (F-063) hoặc mức ứng dụng khi chưa có hồ sơ; tối thiểu **200 mục**.
    - Mẫu từ skill (dữ liệu cấu hình của hồ sơ creator mẫu): **PewPew** (tên streamer); **Pewnoy** ← "Pew Noi", "Piu Noi"; **POPO**; **Andipew** ← "Adipu", "Andepil", "UPU".
    - Given văn bản nhận dạng chứa một dạng nghe nhầm (khớp nguyên âm tiết, không phân biệt hoa thường, NFC), When tạo phụ đề hoặc chữ câu hỏi (F-063 mục 10) hoặc gợi ý chữ thumbnail (F-068), Then thay bằng dạng đúng; dạng đúng viết sai hoa/thường ("pewpew") cũng được chuẩn hoá thành "PewPew".
    - Sửa tên chạy **trước** che từ tục (mục 7); chữ thay thế "piu" do che từ tục sinh ra **không** bao giờ bị sửa thành tên riêng (ví dụ không biến "piu piu" thành "Pewnoy").
    - Văn bản gốc của bộ nhận dạng được giữ; sửa tên áp lên văn bản hiển thị và có thể hoàn tác từng chỗ (1 bước undo).
    - Có thao tác "áp lại từ điển" cho phụ đề đã có sau khi sửa từ điển (≤ **2 giây** cho 3000 đoạn).
    - Should: Dev được dùng từ điển làm gợi ý từ vựng cho bộ nhận dạng nếu mô hình hỗ trợ.

**Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
- **m3 — chuẩn hoá văn bản khi tính WER:** theo PRD mục 6.3 — bỏ dấu câu; không phân biệt hoa thường; **giữ dấu thanh**; NFC; số viết bằng chữ ở cả hai phía ("2" ↔ "hai"); từ tiếng Anh so theo cách viết thông dụng; tên riêng theo từ điển hồ sơ creator (mục 14); tiếng đệm ("ờ", "à", "ừm") bỏ ở cả hai phía; chữ "piu" do che từ tục được so với **từ gốc** trước khi che (WER đo trên văn bản trước bước che). Ngưỡng WER hiện có vẫn là đề xuất BA, hiệu chỉnh sau lần đo đầu trên bộ mẫu Q-14.

## Quy tắc nghiệp vụ & giới hạn
- Ngôn ngữ: tiếng Việt (MVP); giọng Bắc/Trung/Nam. Đoạn nói tiếng Anh xen kẽ: nhận dạng theo khả năng mô hình, không đặt chỉ tiêu.
- MVP: **một** track phụ đề mỗi dự án; tối thiểu **3000 đoạn**/dự án mà thao tác timeline vẫn đạt hiệu năng F-005.
- Che chữ chỉ ảnh hưởng văn bản hiển thị; không thay đổi âm thanh (âm thanh do F-051 xử lý).
- Kết quả nhận dạng dùng chung với F-053, F-065 và tự học giọng (F-060 mục 5). Kết quả nhận dạng **không rời khỏi thiết bị** (không gửi máy chủ, không đồng bộ); được lưu trong dự án và trong bộ đệm cục bộ mức ứng dụng (mục 12); chỉ ra ngoài app khi người dùng xuất SRT. *(Thay câu cũ "không lưu ra ngoài dự án trừ khi người dùng xuất SRT" — Q-F036-3, 2026-12-04.)*
- Mọi xử lý chạy trên thiết bị (NFR-05, NFR-06).

## Trường hợp biên & lỗi
- Clip không có giọng nói: chạy xong báo "không tìm thấy lời nói", không tạo đoạn, không lỗi.
- Nhiều người nói chồng: chấp nhận chất lượng thấp hơn; không tách người nói ở MVP.
- Nhạc có lời trong clip: lời hát có thể bị nhận thành phụ đề; người dùng xoá đoạn.
- Từ tục bị nhận dạng sai chữ nhưng vùng tắt tiếng đã có (F-054): vẫn bị che (vì quy tắc che theo vùng), số chữ thay thế = số âm tiết của văn bản trong phụ đề tại đó.
- Vùng tắt tiếng chỉ phủ một phần âm tiết (< 50% mốc từ): không che; người dùng che thủ công nếu cần.
- Thiết bị thiếu bộ nhớ cho mô hình: báo rõ, gợi ý phạm vi nhỏ hơn, không crash.
- Tệp mô hình trong app thiếu/hỏng (cài đặt lỗi): báo "cần cài lại/cập nhật app", không crash.
- Bộ đệm nhận dạng hỏng/không đọc được: bỏ qua bộ đệm, nhận dạng lại, không báo lỗi chặn người dùng.
- Ổ đĩa đầy khi ghi bộ đệm: bỏ qua việc ghi bộ đệm, phụ đề vẫn tạo và lưu vào dự án bình thường.
- Font không có glyph tiếng Việt: không xảy ra với font có sẵn (F-015); font tự nhập thiếu glyph → cảnh báo.

## Phụ thuộc
- F-015 (thuộc tính text, font tiếng Việt), F-005 (track), F-006, F-007, F-023 (in phụ đề, xuất SRT), F-001.
- F-051 / F-053 / F-054 (vùng từ cấm → che chữ), F-052 (danh sách từ cấm và quy tắc khớp cho "cần xem").
- Dùng chung nền tảng nhận dạng với F-053; cung cấp dữ liệu cho F-065, F-060 (tự học giọng), F-063 (phân tích video).
- Quyết định kiến trúc: mô hình nhận dạng trên thiết bị — ADR của Dev BE.

## Câu hỏi mở
- Q-F036-1: Số ký tự tối đa mỗi dòng và số dòng mặc định anh hay dùng cho clip 9:16 và 16:9? (Đề xuất: 9:16 = 1 dòng, 20 ký tự; 16:9 = 2 dòng, 42 ký tự.)
- ~~Q-F036-2: Có cần kiểu phụ đề **làm nổi từng từ đang nói** (đổi màu/phóng to theo mốc từ) ngay MVP không? (Đề xuất: Should v2.)~~ *(Trả lời 2026-12-17 qua clip mẫu `12132026_HL01.mov` + "mẫu hl có cả phụ đề": **có, MVP (M3)** — đổi màu từ đang nói (mục 6a); phóng to/hiệu ứng khác ngoài phạm vi MVP.)*
- Q-F036-1 *(một phần 2026-12-17)*: với preset highlight 9:16 đã có câu trả lời — 1 dòng, 1–3 từ/câu (mục 4a). Dự án 16:9 và 9:16 không dùng preset vẫn theo đề xuất cũ.
- ~~**Q-F036-4**: Số từ tối đa mỗi câu có cho chỉnh không?~~ **Đã chốt 2026-12-17 (theo đề xuất):** chỉnh được **1–5**, mặc định **3** (mục 4a).
- ~~**Q-F036-5**: Chỉ tô từ đang nói hay thêm kiểu tô dồn?~~ **Đã chốt 2026-12-17 (theo đề xuất):** **chỉ tô từ đang nói**, không có kiểu tô dồn ở MVP (mục 6a).
- ~~**Q-F036-6**: Câu quá bề rộng?~~ **Đã chốt 2026-12-17 (theo đề xuất):** **tự chia thành câu ít từ hơn**, không xuống dòng, không co chữ (mục 4a).
- **Q-F036-7 — Đã chốt 2026-12-17 (chủ dự án chọn): Texturina, độ đậm 700** (OFL 1.1, kèm app — F-015 2a.1; DQ-43 đóng). Câu gốc: Font phụ đề của clip mẫu là font trang trí (nét kiểu uncial/gothic mềm) của app khác → không lấy. Designer đề xuất font OFL tương tự có đủ dấu tiếng Việt, thêm vào bộ font kèm app (F-015 2a.1, đồng thời giải phần nào Q-F015-6); trước khi có, preset dùng tạm một font kèm app (Designer chọn). Người dùng đổi được font (F-015 mục 2a).
- Q-F009-2 (đã có): phụ đề có co giãn theo khi đổi tốc độ clip — BA đề xuất "có" (mục 10), chờ anh xác nhận.
- Q-14 (chung): bộ dữ liệu mẫu có phụ đề chuẩn để đo WER.
- *(Đã quyết 2026-12-04)* Q-F036-3 (Dev BE hỏi): bộ đệm kết quả nhận dạng mức ứng dụng, dùng chung giữa các dự án — **được phép**, chỉ cục bộ trên thiết bị, xem/xoá được (mục 12). Chủ dự án có thể phản hồi nếu muốn khác.

## Tình trạng cài đặt (2026-12-23, Windows)
**Đã có:** nhận dạng tiếng Việt trên máy, có mốc từng từ; chạy theo khối ~5 phút, huỷ rồi chạy lại thì tiếp từ khối dở; kết quả lưu dùng lại cho mọi dự án, xem dung lượng và xoá được; chọn phạm vi (clip đang chọn / đoạn đánh dấu hoặc clip con / toàn dự án) và 1–5 từ mỗi câu; hỏi trước khi thay phụ đề cũ, giữ được câu sửa tay; phụ đề karaoke; panel danh sách câu: sửa chữ, tách (Ctrl/⌘+K), gộp (Ctrl/⌘+J), thêm, xoá, sửa thời gian, tìm và thay, xoá hết; nhập/xuất SRT; phụ đề tự động đi theo clip; bỏ câu ảo giác, sửa tên riêng theo danh sách mặc định; bật sẵn khi Autocut highlight, gợi ý câu hỏi nghe được làm tiêu đề (F-074); lệnh cho trợ lý AI và CLI (F-075).

**Thêm 2026-12-24:** từ nằm trong vùng che tiếng hiện "piu" (mỗi âm tiết một "piu") trong khung xem, video xuất và SRT; chữ gốc vẫn giữ, bỏ che thì hiện lại.

**Chưa có:**
- Từ thay thế khác "piu", che hoặc bỏ che riêng một từ trong phụ đề (mục 7).
- Chế độ "Theo dòng" (ký tự/dòng, 2 dòng) — cần mẫu chữ riêng; hiện chỉ có câu ngắn 1 dòng.
- Kéo mốc của từng từ; sửa danh sách tên riêng và câu ảo giác trong app; tick từng clip trong hộp thoại tạo; tự phát câu kế khi bấm Enter.
- macOS, iPhone: chưa đóng gói thư viện nhận dạng nên app báo chưa hỗ trợ. Android: ngoài phạm vi bản đầu.
- Autocut từ dự án không phải 9:16 (tạo dự án mới) chưa tự chạy phụ đề; mở dự án mới rồi bấm tạo.

**Khác đặc tả:**
- Câu bị cắt hết phần tiếng khi trim clip thì bị xoá, không giữ ẩn; hoàn tác hoặc tạo lại (dùng kết quả đã lưu) để lấy lại.
- Phụ đề nằm dưới khung nguồn như clip mẫu; khi hình đã đầy khung (nguồn 9:16, dự án 16:9) thì đặt trong hình, đường chân chữ cách đáy 15 % (khung dọc) hoặc 8 % (khung khác). Chưa kéo được vị trí.
- Trợ lý AI tạo lại phụ đề mà thay từ 10 câu trở lên thì app hỏi người dùng (luật xoá ≥ 10 clip của F-075).
- Rời màn hình dựng thì lượt nhận dạng dừng; các khối xong vẫn giữ.
- WER đo mới dựa trên **một** clip mẫu 34,5 giây (111 từ, 23,4 % — clip có nền ồn, ngưỡng ≤ 25 %). Mức ≤ 15 % với tiếng sạch và tỉ lệ bắt từ tục **chưa kiểm được**, chờ bộ dữ liệu Q-14.
