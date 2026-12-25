# F-018 Nhạc nền
Ưu tiên: Must | Giai đoạn: MVP (mốc M2) | Trạng thái: Ready

> Viết 2026-12-24. Mục gắn **[ĐX]** là **đề xuất của BA, chưa chốt**. Mức nhạc (1,0 / 0,7 / 0,2 / 0,15), nối bài (1,0 giây ra, 0,6 giây vào), nhạc mở đầu 0,6 giây và kết thúc 3–4 giây lấy từ skill vlog, đã ghi ở F-070 mục 6 và F-071 mục 1, 3.

## Bối cảnh
P1 cần nhạc chạy suốt video, nhiều bài nối tiếp theo phần. P2 thêm nhạc cho highlight. Ở M2 người dùng tự đặt nhạc và mức âm; tự giảm nhạc khi có giọng là **F-071 (M3)**, tự dựng theo nhịp là **F-070 (v2)**.

## User stories
- Là editor vlog, tôi muốn chọn một bài và nhạc tự nằm đúng độ dài video, vào ra êm.
- Là editor vlog, tôi muốn thêm vài bài nối tiếp nhau.
- Là editor, tôi muốn chọn nhanh mức nhạc phù hợp với đoạn có lời hoặc không lời.

## Phạm vi
- **Có:** thêm nhạc từ Nhạc của tôi, trích từ clip, file trên máy; nối nhiều bài; mức nhanh; fade tự đặt; khớp cuối video; thay bài; lặp bài (Should).
- **Không có ở M2:** keyframe âm lượng và tự giảm nhạc (F-071), bắt nhịp (F-022), thư viện online (F-059), cân độ to (F-072).

## Quy tắc nghiệp vụ & giới hạn
1. **Nguồn nhạc:** cùng bộ chọn với F-055 mục 5–6: **Nhạc của tôi**, **Trích từ clip**, **file trên máy** (MP3, AAC/M4A, WAV — F-002). Bài bị cấm không hiện và không thêm được (F-058 mục 6). File thêm từ máy cũng vào Nhạc của tôi, tắt được trong cài đặt (như F-055).
2. **Clip nhạc nền** là clip âm thanh bình thường trên track audio (F-005, F-008, F-009, F-014, F-021 áp dụng đủ), có thêm **vai trò "nhạc"**.
   - Vai trò: **nhạc** (F-018, nhạc thay thế F-055, lấy từ F-058), **giọng** (F-020), **khác** (audio import thường F-002, audio tách F-014). Người dùng đổi được vai trò. **[ĐX]**
   - F-036, F-053, F-057 mặc định bỏ qua clip vai trò "nhạc"; F-071 chỉ chỉnh clip vai trò "nhạc". Clip "giọng" và "khác" **được** quét.
3. **Vị trí và độ dài khi thêm [ĐX — Q-F018-1]:**
   - Đặt tại playhead, trên track audio trống gần nhất (không có chỗ thì tạo track, tối đa 10).
   - Bài dài hơn phần video còn lại: trim tới **cuối track chính** (kéo dài lại được). Bài ngắn hơn: dừng ở cuối bài.
   - Track chính rỗng hoặc playhead ở cuối video: giữ nguyên độ dài bài, kèm chỉ báo "nhạc dài hơn video".
4. **Fade tự đặt khi thêm** (sửa được bằng F-021): vào **0,6 giây**; ra **3,5 giây [ĐX]** nếu clip kết thúc ở cuối video, **1,0 giây** nếu kết thúc trước đó.
5. **Nối nhiều bài:** chọn nhiều bài cùng lúc thì xếp nối tiếp theo thứ tự chọn trên cùng track, không hở, không chồng. Tại mỗi chỗ nối: bài trước ra 1,0 giây, bài sau vào 0,6 giây. Bài bắt đầu từ cuối video trở đi không được thêm và app báo số bài bỏ qua. Kéo chỗ nối tới điểm cắt video dùng snap của F-005.
6. **"Khớp cuối video":** đưa mép cuối của bài nhạc cuối cùng về cuối track chính (cắt bớt, hoặc kéo dài nếu bài còn) và đặt fade ra 3,5 giây. App **không** tự chạy khi video đổi độ dài; khi nhạc dài hơn hoặc hụt > 1 khung so với cuối video thì hiện chỉ báo kèm thao tác này. Áp cho nhạc hụt: bài còn đủ thì kéo tới cuối; không đủ thì kéo hết bài và báo còn thiếu bao nhiêu giây.
7. **Mức nhạc:** mặc định **100%** **[ĐX — Q-F018-1]**. Nút mức nhanh, đặt vào âm lượng F-014 của clip:

   | Mức nhanh | Âm lượng | Dùng cho (skill vlog) |
   |---|---|---|
   | Chỉ có nhạc | 100% | teaser, montage, timelapse |
   | Cảnh không lời | 70% | b-roll |
   | Dưới lời nói | 20% | đoạn đang nói |
   | Giữ tiếng gốc | 15% | cảnh "phim" |

   Muốn nhiều mức trong một bài ở M2: split clip nhạc rồi đặt mức từng phần (mức đổi ngay tại chỗ cắt). Chuyển mượt là F-071.
8. **Chuyển sang F-071 (M3) [ĐX — Q-F018-2]:** F-071 nhân mức cảnh với âm lượng clip (F-071 mục 8), nên clip đã để 20% sẽ còn 4% dưới lời nói. Khi áp F-071 lên clip nhạc có âm lượng khác 100%, app hỏi **Đưa về 100%** (chọn sẵn) hoặc **Giữ**. Dữ liệu clip nhạc phải chừa chỗ cho keyframe âm lượng.
9. **Thay bài:** giữ điểm bắt đầu, độ dài (tối đa bằng bài mới), âm lượng, fade; bài mới phát từ đầu bài.
10. **Lặp bài (Should):** tuỳ chọn lặp tới cuối video, chỗ lặp crossfade 100 ms, cùng cơ chế F-055 mục 5; mặc định tắt.
11. Nhắc bản quyền lần đầu theo F-058 mục 5. App không khẳng định nhạc an toàn bản quyền.
12. Kênh F-075: được phép, không cần xác nhận; bài bị cấm trả lỗi, không thêm.

## Acceptance criteria (Given/When/Then)
1. **Thêm một bài:** Given video 60,0 giây, playhead ở 0, When thêm bài 180 giây, Then clip nhạc nằm ở 0–60,0 giây (± 1 khung), âm lượng 100%, fade 0,6/3,5 giây, vai trò "nhạc"; thêm + trim + fade là 1 bước undo; xuất hiện trên timeline ≤ 3 giây (sóng âm được hiện dần).
2. **Bài ngắn:** Given video 60 giây, When thêm bài 25 giây tại 10 giây, Then clip ở 10–35 giây, fade ra 1,0 giây.
3. **Nối bài:** Given video 300 giây, playhead ở 0, When chọn 3 bài 120, 100, 150 giây, Then các clip ở 0–120, 120–220, 220–300; fade vào đều 0,6 giây, fade ra 1,0/1,0/3,5 giây; chỗ nối không hở (0 khung); 1 bước undo.
4. **Bài thừa:** Given video 100 giây và 3 bài trên, Then chỉ bài 1 được thêm (trim còn 100 giây), app báo bỏ qua 2 bài.
5. **Khớp cuối video:** Given AC 1 rồi cắt video còn 45 giây, Then hiện chỉ báo "nhạc dài hơn video 15,0 giây", nhạc chưa đổi; When bấm "Khớp cuối video", Then nhạc kết thúc ở 45,0 giây ± 1 khung, fade ra 3,5 giây, 1 bước undo.
6. **Mức nhanh:** When chọn "Dưới lời nói", Then âm lượng F-014 là 20% (≈ −14,0 dB) và file xuất đo được −14,0 ± 0,5 dB so với 100%.
7. **Trộn:** Given clip nói chuyện + nhạc, When export, Then cả hai cùng nghe được, khớp preview ± 0,5 dB, không mẫu nào chạm 0 dBFS (F-014 mục 6).
8. **Bài bị cấm:** Given bài X bị cấm (F-058), Then X không có trong bộ chọn; When thêm file trùng X từ máy, Then cảnh báo và mặc định không thêm.
9. **Quét giọng:** Given dự án có clip nhạc F-018 và audio import thường, When chạy F-036 hoặc F-053 (M3), Then clip nhạc bị bỏ qua, audio import được quét.
10. **Thay bài:** Given clip nhạc ở 0–60 giây, âm lượng 70%, When thay bằng bài 40 giây, Then clip ở 0–40 giây, giữ 70%, fade ra theo quy tắc 4, có chỉ báo nhạc hụt; 1 bước undo.
11. **Nghe thử** trong bộ chọn bắt đầu ≤ 500 ms (F-058 mục 3).
12. **Lưu:** vai trò, mức, fade giữ nguyên khi mở lại dự án và qua gói F-073.

## Trường hợp biên & lỗi
- File hỏng/không hỗ trợ/không có âm thanh: báo lỗi F-002, không tạo clip; các bài khác vẫn thêm.
- Đủ 10 track audio mà không còn chỗ: báo giới hạn, không thêm.
- Bài ngắn hơn tổng fade: fade co theo F-021 quy tắc 5.
- Sửa video làm đổi thứ tự/độ dài cảnh: nhạc đứng yên theo thời gian timeline.
- Xuất clip con (F-074) nằm giữa bài nhạc: nhạc bắt đầu/kết thúc ngay tại mép clip con, không tự thêm fade.
- Xoá bài khỏi Nhạc của tôi khi dự án đang dùng: theo F-058 mục 8.

## Khác biệt trên iOS
- Nguồn file: ứng dụng Tệp và video trong Thư viện ảnh (qua "Trích từ clip"). Bài trong ứng dụng nhạc của hệ thống có bảo vệ bản quyền không dùng được: báo "file được bảo vệ".
- File chọn từ Tệp được chép vào dữ liệu app (F-058 mục 2). File còn trên iCloud: tải về trước, có tiến độ và huỷ được.
- Công tắc im lặng của iPhone không làm mất tiếng khi phát preview trong app **[ĐX]**.

## Phụ thuộc
- F-002, F-005, F-008, F-014, F-021 (fade), F-055 (bộ chọn), F-058 (Nhạc của tôi, nhạc bị cấm), F-006, F-007, F-023.
- Dùng bởi: F-071 (M3), F-036/F-053/F-057 (vai trò "nhạc"), F-059, F-070, F-072 (v2).

## Tình trạng cài đặt (2026-12-25, Windows)
**Đã có:** panel Nhạc, thêm nhiều bài một lúc tại playhead (100%, tự cắt theo cuối video, fade vào 0,6 s, ra 1,0 s hoặc 3,5 s ở cuối video), kéo thả, Shift+M; mức âm lượng nhanh; Khớp cuối video; Thay bài; nghe thử; chặn bài bị cấm (cả với trợ lý AI); vai trò nhạc/giọng/khác; **lặp tới cuối video** (mục 10), chỗ nối trộn 100 ms, bài từ 1 giây; trích nhạc từ clip (F-058). Quét giọng và từ cấm bỏ qua clip nhạc.

**Đo trên file xuất:** nhạc vào đúng giây, fade đúng các mức trên; bài bắt đầu sau cuối video bị bỏ qua; bài 3 giây lặp phủ kín 8 giây, không hở ở chỗ nối.

**Chưa có / chưa kiểm:** mang nhạc theo gói F-073 (gói chưa làm); chưa nghe bằng tai chỗ nối khi lặp; chưa bấm tay kéo thả và công tắc lặp; sóng âm chưa vẽ đoạn trộn; macOS/iOS chưa chạy.

## Câu hỏi mở (không chặn)
- **Q-F018-1** (TB): thêm nhạc mặc định 100%, tự cắt theo cuối video và tự fade 0,6/3,5 giây? *[ĐX: có.]* 100% giúp F-071 áp đúng bảng mức, nhưng ở M2 nhạc có thể đè giọng cho tới khi người dùng chọn mức 20%.
- **Q-F018-2** (TB, trước M3): khi áp F-071 lên nhạc đã hạ mức tay, đưa về 100% trước? *[ĐX: hỏi, chọn sẵn "Đưa về 100%".]*
