# F-031 Hình chồng (overlay / picture-in-picture)
Ưu tiên: Should | Giai đoạn: MVP (mốc M2) | Trạng thái: Ready

> Viết 2026-12-24. Mục gắn **[ĐX]** là **đề xuất của BA, chưa chốt**. Track overlay, kéo thả (F-005) và biến đổi hình (F-013) đã có từ M1; tài liệu này chốt phần còn thiếu để dùng overlay như một tính năng.

## Bối cảnh
Đặt **clip hoặc ảnh khác** lên trên video chính: logo creator, ảnh minh hoạ, clip phản ứng, cảnh chèn.

**Ranh giới với F-064:** cần nhiều vùng của **cùng một clip** (facecam + game) thì dùng F-064, không nhân bản clip làm overlay. F-031 dành cho **media khác**.

## User stories
- Là editor highlight, tôi muốn đặt logo PNG của creator ở góc suốt video.
- Là editor talkshow, tôi muốn chèn ảnh minh hoạ vài giây trong lúc người nói vẫn nói.
- Là editor, tôi muốn chỉnh độ mờ đục và bo góc của hình chồng.

## Phạm vi
- **Có:** thêm video/ảnh lên track overlay, vị trí/cỡ/xoay/crop (F-013), thứ tự lớp, độ mờ đục, phủ suốt video; bo góc và viền (Should).
- **Không có ở MVP:** mặt nạ hình tròn/tự do (F-033), chế độ hoà trộn (F-032), phông xanh (F-034), chuyển động/keyframe (F-029, F-030), GIF động (F-035), preset logo dùng lại (F-046).

## Quy tắc nghiệp vụ & giới hạn
1. **Thêm overlay:** từ kho media hoặc file mới, đặt tại playhead trên track overlay trống gần nhất, không có chỗ thì tạo track mới nằm trên cùng. Tối đa **10 track overlay** (F-005). Ảnh dài **3,0 giây** (F-002); video lấy toàn bộ độ dài.
2. **Cỡ và vị trí mặc định [ĐX — Q-F031-1]:** scale **35%** của cỡ vừa khung, góc **trên phải**, cách hai mép **40 px** trên canvas 1080p (cùng số với mẫu "PiP góc" của F-064). Clip **kéo từ track chính** lên giữ nguyên vị trí và cỡ đang có.
3. **Biến đổi:** như F-013 mục 1–7 (kéo, scale 10–500%, xoay, lật, crop, nhập số, hút mép/tâm).
4. **Thứ tự lớp:** track cao hơn đè track thấp hơn; overlay đè track chính (gồm mọi lớp vùng F-064); chữ và phụ đề luôn trên overlay. Có thao tác đưa lên/xuống một lớp, lên trên cùng/xuống dưới cùng.
5. **Độ mờ đục (opacity) [ĐX — Q-F013-1]:** 0–100%, bước 1, mặc định 100%; áp cho mọi clip hình, cả track chính (track chính nhìn thấy nền F-004). Phần trong suốt của PNG/WebP giữ đúng.
6. **Bo góc và viền — Should [ĐX — Q-F013-2]:** cùng dải với F-064: bo góc 0–200 px, viền 0–20 px, màu tuỳ chọn; tính trên canvas 1080p. Mặc định 0.
7. **Âm thanh:** overlay video **giữ tiếng ở 100% [ĐX]**; tắt tiếng/chỉnh bằng F-014.
8. **"Phủ suốt video"** (ảnh): đặt clip từ 0 tới cuối track chính. Không tự dài ra khi video đổi độ dài sau đó; app hiện chỉ báo khi lệch > 1 khung.
9. Phần overlay quá cuối track chính: có chỉ báo, không được xuất (đề xuất đang mở Q-F005-2).
10. Kênh F-075: được phép, theo ngưỡng xoá chung của F-075.

## Acceptance criteria (Given/When/Then)
1. **Mặc định:** Given dự án 9:16, When thêm video 1920×1080 làm overlay, Then hình 378×213 px, mép trái x = 662, mép trên y = 40 (± 2 px trên canvas 1080×1920); 1 bước undo.
2. **Khung 16:9:** Given dự án 16:9, When thêm ảnh 1080×1920, Then hình 213×378 px, cách mép phải và mép trên 40 px (± 2 px).
3. **PNG trong suốt:** Given logo PNG nền trong suốt, When xuất, Then vùng trong suốt thấy nguyên video bên dưới, không viền đen/trắng.
4. **Mờ đục:** Given overlay trắng 50% trên nền đen, When xuất, Then giá trị RGB vùng đó là 128 ± 5; 0% thì không thấy, tiếng vẫn phát.
5. **Thứ tự:** Given overlay A ở track 1, B ở track 2 chồng nhau, Then B đè A; When đưa A lên trên cùng, Then A đè B, thời điểm không đổi, 1 bước undo; chữ vẫn nằm trên cả hai.
6. **Cùng F-064:** Given clip chính có 3 lớp vùng, When thêm logo overlay, Then logo nằm trên cả 3 lớp và không đổi khi sửa bố cục vùng.
7. **Kéo lên track overlay:** Given clip giữa trên track chính đang scale 120%, When kéo lên overlay, Then giữ 120% và vị trí, track chính dồn lại (F-005).
8. **Phủ suốt video:** Given video 75,0 giây, When dùng cho logo, Then logo ở 0–75,0 giây (± 1 khung), 1 bước undo; cắt video còn 60 giây thì hiện chỉ báo, file xuất dài 60 giây.
9. **Âm thanh:** Given overlay video có tiếng, When phát/xuất, Then nghe cả tiếng video chính lẫn overlay; tắt tiếng overlay thì hình vẫn hiện.
10. **Bo góc/viền (Should):** Given bo góc 60 px, viền 8 px trắng, When xuất 1080p, Then khớp preview ≤ 2 px; crop hoặc scale sau đó thì độ dày viền trên canvas không đổi.
11. **Nhiều clip:** Given chọn 5 overlay, When đổi độ mờ đục, Then áp cho cả 5 trong 1 bước undo.
12. **Hiệu năng:** Given 1080p30, 1 clip chính + 2 overlay video 1080p + ≤ 5 chữ, When phát 60 giây, Then rớt ≤ 5% khung trên 3 thiết bị tham chiếu chính (F-007). Quá 3 lớp video: vẫn xuất đúng, preview được phép giảm độ phân giải.
13. **Preview khớp export:** vị trí ≤ 2 px, lệch 0 khung; giữ nguyên khi mở lại dự án và qua gói F-073.

## Trường hợp biên & lỗi
- Đủ 10 track overlay mà không còn chỗ: báo giới hạn, không thêm.
- Overlay nằm hẳn ngoài khung: cho phép, có chỉ báo (F-013).
- Đổi tỉ lệ khung: overlay giữ vị trí tương đối (F-003 mục 3).
- Thiếu file: không vẽ lớp đó, báo ở clip và trước khi xuất.
- Hình mờ do phóng to ảnh nhỏ: không chặn.
- Track chính rỗng: overlay thêm được nhưng chưa xuất được (F-005); gợi ý thêm clip chính.

## Khác biệt trên iOS
- Chọn từ Thư viện ảnh hoặc Tệp. Ảnh Live Photo dùng ảnh tĩnh.
- Chạm để chọn lớp trên cùng tại điểm chạm; chọn lớp bị che qua timeline. Chụm hai ngón để đổi cỡ/xoay; hút mép có rung nhẹ.
- Số bộ giải mã phần cứng có hạn: khi quá 3 lớp video, app được giảm độ phân giải preview, không được bỏ lớp và không ảnh hưởng file xuất.

## Phụ thuộc
- F-002, F-003, F-005, F-008, F-013, F-014, F-004 (nền dưới cùng), F-064 (ranh giới, dùng chung bo góc/viền), F-006, F-007, F-023.
- Dùng bởi: F-046 (logo creator), F-079 (cảnh chèn), F-035.

## Tình trạng cài đặt (2026-12-25, Windows)
**Đã có:** thêm lớp (kéo thả từ kho hoặc tệp ngoài, chuột phải, Shift+P, nút Lớp trên điện thoại), kéo clip track chính lên lớp, đặt nhanh 9 vị trí, thứ tự lớp (Ctrl+[ và Ctrl+]), phủ suốt video, độ đục cho mọi clip hình, bo góc, viền, các chỉ báo, lệnh cho trợ lý AI. PNG trong suốt thu nhỏ không còn viền đen/trắng (mép ảnh trong dự án cũ vì thế có thể khác trước chút ít).

**Đã kiểm:** test đo điểm ảnh theo AC 1–5, 8, 10; trong app thật: kéo ảnh vào track lớp, đổi thứ tự, kéo clip chính lên và hoàn tác một bước, thanh độ đục, "Tới lớp này", chip lệch cuối video, xuất video.

**Chưa có / chưa kiểm:** nhãn "Preview giảm chất lượng" khi quá 3 lớp video; kéo tệp từ ngoài vào chưa thử tay; AC 12 trên 3 thiết bị tham chiếu; gói F-073 (chưa làm); macOS/iOS.

## Câu hỏi mở (không chặn)
- **Q-F031-1** (Thấp): mặc định 35%, góc trên phải, cách mép 40 px; tiếng overlay giữ 100%? *[ĐX: có.]*
- **Q-F013-1** (TB, có sẵn): độ mờ đục 0–100% ở MVP? *[ĐX: có — đã đưa vào quy tắc 5.]*
- **Q-F013-2** (Thấp, có sẵn): bo góc/viền cho overlay ở MVP? *[ĐX: Should, dùng lại phần đã có của F-064.]*
