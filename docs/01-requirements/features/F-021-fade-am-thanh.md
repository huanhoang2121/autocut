# F-021 Fade in/out âm thanh
Ưu tiên: Should | Giai đoạn: MVP (mốc M2) | Trạng thái: Ready

> Viết 2026-12-24. Mục gắn **[ĐX]** là **đề xuất của BA, chưa chốt**. Mức **0,6 giây đầu** và **3–4 giây cuối** là số từ skill vlog của chủ dự án (đã ghi ở F-070 mục 6, F-071 mục 3); **1,0 giây** cuối bài cũ khi nối bài cũng từ F-071 mục 3.

## Bối cảnh
Nhạc bật/tắt đột ngột nghe giật. P1 cần nhạc vào và ra êm; P3 cần làm mượt chỗ cắt giữa hai đoạn nói. Fade ở đây là **thuộc tính của một clip** ở hai đầu clip; giảm nhạc giữa bài khi có giọng là F-071.

## User stories
- Là editor vlog, tôi muốn nhạc tăng dần lúc mở đầu và nhỏ dần khi hết video.
- Là editor, tôi muốn kéo ngay trên clip âm thanh để đặt độ dài fade.
- Là editor talkshow, tôi muốn fade rất ngắn ở mép clip để không nghe tiếng "bụp".

## Phạm vi
- **Có:** fade vào, fade ra cho clip âm thanh và clip video có tiếng (track chính và overlay).
- **Không có ở MVP:** chọn dạng đường cong, crossfade tự động giữa hai clip, fade hình (F-024/F-029).

## Quy tắc nghiệp vụ & giới hạn
1. Mỗi clip có 2 giá trị: **fade vào**, **fade ra**; **0–10,0 giây**, bước **0,05 giây** (khớp bước 50 ms của F-055), nhập số trực tiếp được. Tính theo **thời gian timeline**, neo vào mép hiện tại của clip.
2. **Mặc định 0** cho mọi clip. Ngoại lệ: clip nhạc thêm bằng F-018 (F-018 mục 4) và nhạc thay thế F-055 (lấy fade của vùng).
3. **Giá trị nhanh [ĐX — Q-F021-1]:** vào **0,6 giây**; ra **3,5 giây** (giữa khoảng 3–4 giây của skill; trùng mặc định đang phác thảo cho F-071).
4. **Đường fade:** hệ số biên độ đi từ 0 lên 1 (ra: 1 về 0), không đảo chiều; đúng giữa đoạn fade hệ số là **0,5**. Dạng đường cong do Dev chọn, nên cùng dạng với F-071 **[ĐX]**.
5. **Tổng hai fade không dài hơn clip:**
   - Khi đặt tay: giá trị bị chặn ở (thời lượng clip − fade đầu kia).
   - Khi clip ngắn lại (trim, tăng tốc) làm tổng vượt thời lượng: hai fade **hiệu lực** co theo cùng tỉ lệ cho vừa clip; giá trị đã đặt vẫn giữ, kéo dài clip lại thì trở về.
6. **Thứ tự xử lý:** (tách nhạc) → vùng tắt tiếng/vùng nhạc → âm lượng clip → tốc độ → âm "piu" → **fade clip** → trộn track. Fade nhân lên kết quả trước đó, không đổi giá trị âm lượng F-014.
7. **Khi sửa clip:**
   - Split: phần đầu giữ fade vào, phần sau giữ fade ra; tại điểm cắt cả hai bên fade = 0 (nghe liền như trước khi cắt).
   - Trim: fade giữ độ dài, dời theo mép mới. Đổi tốc độ: độ dài fade tính bằng giây không đổi.
   - Nhân bản: giữ fade. Tách audio: fade chuyển sang clip audio mới, clip video về 0.
8. **Cùng F-071 (M3) [ĐX — Q-F021-2]:** hệ số keyframe âm lượng và fade clip nhân với nhau. Khi F-071 tạo keyframe cho clip nhạc **đã có** fade vào/ra > 0, F-071 **không** tạo thêm đoạn tăng/giảm ở đúng đầu đó, để nhạc không bị fade hai lần.
9. Kênh F-075: được phép, không cần xác nhận.

## Acceptance criteria (Given/When/Then)
> Đo bằng file xuất, nguồn sin 1 kHz mức −12 dBFS, âm lượng 100%, RMS cửa sổ 10 ms. Riêng "mẫu đầu/mẫu cuối" và AC 3 đo từng mẫu trên bản trộn trước khi mã hoá AAC.
1. **Fade vào:** Given clip 10 giây, fade vào 0,6 giây, Then mẫu đầu tiên ≤ −60 dBFS; tại 0,30 giây mức thấp hơn gốc **6,0 ± 0,5 dB**; từ 0,60 giây bằng gốc ± 0,1 dB; mức không giảm ở bất kỳ đâu trong đoạn fade.
2. **Fade ra:** Given fade ra 3,5 giây, Then tại 6,50 giây bằng gốc ± 0,1 dB; tại 8,25 giây thấp hơn gốc 6,0 ± 0,5 dB; mẫu cuối ≤ −60 dBFS.
3. **Không nhảy bậc:** fade không gây bước nhảy hệ số > 1 dB giữa hai mẫu liền kề khi hệ số ≥ 0,01.
4. **Giới hạn khi đặt:** Given clip 3,0 giây có fade vào 1,0 giây, When nhập fade ra 5,0 giây, Then nhận 2,0 giây và báo đã giới hạn.
5. **Clip ngắn lại:** Given fade vào 0,6 và ra 3,5 giây, When trim clip còn 2,05 giây, Then fade hiệu lực là 0,30 và 1,75 giây (± 0,01); When kéo clip lại 10 giây, Then trở về 0,6 và 3,5.
6. **Split:** Given clip 10 giây fade 0,6/3,5, When split tại 5,0 giây, Then phần đầu 0,6/0, phần sau 0/3,5; file xuất trước và sau split giống nhau (chênh ≤ 0,1 dB tại mọi cửa sổ).
7. **Tốc độ:** Given fade ra 2,0 giây, When đặt 2x, Then fade ra vẫn 2,0 giây trên timeline.
8. **Cùng âm lượng:** Given âm lượng 50%, fade vào 1,0 giây, Then tại 0,5 giây hệ số tổng 0,25 (−12,0 ± 0,5 dB so với gốc).
9. **Nhiều clip:** Given chọn 5 clip dài ≥ 1 giây, When đặt fade vào 0,1 giây, Then cả 5 nhận giá trị trong 1 bước undo; clip không có tiếng bị bỏ qua và báo số lượng.
10. **Hiển thị:** đường fade và sóng âm trên clip thể hiện đúng fade hiệu lực (F-005); kéo tay nắm fade hiện giá trị giây; thả tay là 1 bước undo.
11. **Preview:** nghe đúng fade mới ≤ 300 ms sau khi thả tay; bắt đầu phát giữa đoạn fade thì mức đúng theo vị trí. Preview và export lệch ≤ 0,5 dB.
12. **Lưu:** fade giữ nguyên sau khi mở lại dự án và qua gói F-073.

## Trường hợp biên & lỗi
- Clip không có âm thanh, clip ảnh, chữ: không có mục fade.
- Clip đang tắt tiếng: vẫn đặt được, có tác dụng khi bật tiếng.
- Clip nhạc dài quá cuối track chính: phần quá không được xuất (đề xuất đang mở Q-F005-2) nên fade ra của clip không nghe thấy → cảnh báo và thao tác "Khớp cuối video" ở F-018 mục 6.
- Vùng tắt tiếng hoặc vùng nhạc nằm trong đoạn fade: hai hệ số nhân nhau, không lỗi.
- Hai clip liền nhau đều có fade: âm về 0 tại điểm nối (không phải crossfade).

## Khác biệt trên iOS
- Kéo tay nắm fade bằng ngón tay, vùng chạm ≥ 44 pt; luôn có ô nhập/thanh chỉnh thay thế khi clip hẹp. Kết quả âm thanh giống máy tính.

## Phụ thuộc
- F-005 (sóng âm), F-014 (âm lượng, tách audio), F-008, F-009, F-006, F-007, F-023, F-001.
- Dùng bởi: F-018 (fade tự đặt), F-055 (nhạc thay thế), F-020, F-071 (M3), F-070 (v2).

## Tình trạng cài đặt (2026-12-24, Windows)
**Đã có:** fade vào/ra tuyến tính 0–10 giây bằng thanh trượt, ô số, nút nhanh 0,6 s và 3,5 s, hoặc kéo chấm trên clip; đặt nhiều clip một lúc; sóng âm nhỏ dần theo fade. Có trong cả nghe thử và file xuất. Tách clip thì chỗ cắt không có fade. Trợ lý AI dùng `clip.set_fade`.

**Chưa có:** quan hệ với F-071 (Q-F021-2, M3).

## Câu hỏi mở (không chặn)
- **Q-F021-1** (Thấp): giá trị nhanh fade ra 3,5 giây (skill ghi 3–4 giây)? *[ĐX: 3,5.]*
- **Q-F021-2** (TB, cần Dev biết trước M3): khi áp F-071 lên clip đã có fade, giữ fade của clip và F-071 không tạo thêm đoạn đầu/cuối? *[ĐX: có.]*
