# F-004 Nền canvas (màu, mờ, ảnh)
Ưu tiên: Should | Giai đoạn: MVP (mốc M2) | Trạng thái: Ready

> Viết 2026-12-24. Mục gắn **[ĐX]** là **đề xuất của BA, chưa chốt** (câu hỏi ở cuối file và `open-questions.md`). Các số đo khác không gắn nhãn là tiêu chí tạm của BA (Q-39). Khớp với F-064 mục 5 và mục 7.

## Bối cảnh
Khi hình không phủ kín khung (nguồn 16:9 trong khung 9:16 — F-003 "vừa khung"; các lớp vùng F-064 chừa khoảng trống), phần trống hiện **nền canvas**. Hiện chỉ có nền đen. Người dùng chính là P2 (highlight dọc).

## User stories
- Là editor highlight, tôi muốn phần trống trên/dưới clip 16:9 là bản mờ của chính clip đó để khung dọc không bị hai mảng đen.
- Là editor, tôi muốn đặt nền một màu hoặc một ảnh nhận diện của creator.
- Là editor highlight, tôi muốn preset bố cục của creator mang theo cả nền.

## Phạm vi
- **Có:** 3 kiểu nền: **Màu**, **Mờ** (từ clip đang hiển thị), **Ảnh**; nền chung của dự án và nền riêng cho từng clip trên track chính.
- **Không có ở MVP:** chuyển màu (gradient — F-066 có riêng cho thumbnail), video làm nền, chỉnh tối/sáng nền, nền chuyển động, làm mờ ảnh nền.

## Quy tắc nghiệp vụ & giới hạn
1. **Hai cấp [ĐX — Q-F004-1]:** dự án có đúng một **nền dự án**; mỗi clip trên track chính có thể có **nền riêng**. Khung tại thời điểm t dùng nền riêng của clip track chính tại t, không có thì dùng nền dự án. Clip overlay và chữ không có nền riêng.
2. **Mặc định:** nền dự án mới là màu **#000000**; dự án đã tạo trước F-004 mở lại vẫn hiển thị đúng như cũ.
3. **Thứ tự lớp:** nền nằm dưới mọi lớp hình; thấy qua vùng trống, vùng trong suốt của ảnh PNG và phần clip có độ mờ đục < 100%.
4. **Màu:** bảng màu như F-015 (≥ 20 màu + mã HEX), luôn đục hoàn toàn.
5. **Mờ**
   - Nguồn mờ = khung hình của **clip track chính** tại cùng thời điểm, lấy **toàn khung gốc** (đúng F-064 mục 5): sau xoay theo metadata, **bỏ qua** crop, vị trí, scale và bố cục vùng.
   - **[ĐX]** Nếu clip không có bố cục vùng, nền theo lật và xoay của người dùng, góc xoay làm tròn tới bội 90° gần nhất (clip quay sai hướng thì nền cũng đứng đúng chiều).
   - Khung nguồn mờ được phóng đều để **phủ kín** canvas, căn giữa, cắt phần thừa.
   - **Độ mờ** = độ lệch chuẩn Gauss tính theo px trên canvas 1080p (cạnh ngắn 1080): **5–100 px**, bước 1, mặc định **40 px [ĐX — Q-F004-2]**; tự quy đổi theo độ phân giải export.
   - Overlay và chữ không tham gia vào nền mờ.
6. **Ảnh:** JPG, PNG, HEIC, WebP theo F-002 (≤ 8000×8000 px), phủ kín canvas, căn giữa, cắt phần thừa. Vùng trong suốt của ảnh nền hiện màu đen. Ảnh vào kho media của dự án như ảnh import thường.
7. **Phạm vi áp dụng** (nơi đặt do Designer quyết):
   - *Clip đang chọn* (một hoặc nhiều): đặt nền riêng.
   - *Nền dự án*: đổi nền dự án; clip có nền riêng giữ nguyên.
   - *Áp cho mọi clip*: đặt nền dự án **và** xoá mọi nền riêng.
   - *Dùng nền dự án*: bỏ nền riêng của clip.
8. **Preset F-064:** preset lưu thiết lập nền (kiểu + tham số). Áp preset, hoặc "sao chép bố cục sang clip khác", thì đặt **nền riêng** cho đúng các clip được áp, không đổi nền dự án **[ĐX — Q-F004-1]**.
   - Ảnh nền trong preset: app giữ bản sao ảnh ở mức ứng dụng để dùng cho dự án khác. **File preset xuất ra chỉ là văn bản nên không kèm ảnh [ĐX — Q-F004-3]**: máy nhận dùng nền đen và báo "Preset thiếu ảnh nền: <tên>".
9. Preset "Highlight mặc định" (F-074 mục 4a) giữ **nền đen #000000**.
10. Phi phá huỷ. Kênh F-075: được phép, không cần xác nhận.

## Acceptance criteria (Given/When/Then)
1. **Mặc định:** Given dự án 9:16 mới với clip 1920×1080 ở "vừa khung", Then vùng trống trên và dưới là #000000 (preview và export).
2. **Màu:** Given dự án trên, When đặt nền dự án #1E90FF, Then vùng trống là #1E90FF, ΔE2000 trung bình ≤ 3 trong file xuất; preview đổi trong ≤ 200 ms.
3. **Mờ — phủ kín:** Given clip nguồn toàn một màu #C04020, When đặt nền mờ, Then toàn vùng trống cùng màu đó (ΔE2000 ≤ 3), kể cả sát mép khung (không viền tối, không viền trong suốt).
4. **Mờ — độ mờ:** Given nguồn có một cạnh dọc đen/trắng ở giữa và độ mờ 40 px, When export 1080×1920, Then khoảng chuyển từ 10% tới 90% độ sáng trong nền rộng **102 px ± 15%** (2,56 × độ lệch chuẩn), cả ở preview lẫn export; ở export cạnh ngắn 2160 thì rộng gấp đôi ± 15%.
5. **Mờ — đúng nguồn:** Given clip đã crop facecam ở góc (F-013) hoặc có 2 lớp vùng (F-064), When đặt nền mờ, Then nền là bản mờ của **toàn khung gốc**, không phải của vùng crop hay lớp vùng.
6. **Đồng bộ:** Given nguồn có số khung in trên hình thay đổi mỗi khung, When phát/export, Then nền mờ và hình chính lấy cùng khung nguồn (lệch 0 khung).
7. **Ảnh:** Given ảnh 1200×1200 có dấu ở tâm, When đặt làm nền dự án 9:16, Then ảnh phủ kín 1080×1920 (hiển thị ở cỡ 1920×1920), dấu nằm giữa khung ± 2 px, không méo.
8. **Nền riêng:** Given 3 clip, nền dự án đen, When đặt nền mờ cho clip 2, Then clip 1 và 3 vẫn nền đen, nền đổi đúng tại khung ranh giới (lệch 0 khung).
9. **Áp cho mọi clip:** Given clip 2 có nền riêng, When "Áp cho mọi clip" với màu trắng, Then cả 3 clip nền trắng; undo 1 lần thì khôi phục cả nền dự án lẫn nền riêng của clip 2.
10. **Đi theo clip:** Given clip có nền riêng, When split, nhân bản, di chuyển, đổi tốc độ, Then mọi phần giữ nền riêng; When kéo clip sang track overlay, Then nền riêng không còn tác dụng, kéo về track chính thì có lại.
11. **Preset:** Given preset có nền mờ 60 px, When áp cho 10 clip, Then 10 clip có nền mờ 60 px, clip khác và nền dự án không đổi, toàn bộ là 1 bước undo.
12. **Đổi tỉ lệ khung:** Given nền mờ hoặc ảnh, When đổi 9:16 → 16:9, Then nền phủ kín khung mới, không méo; undo trở về như cũ.
13. **Undo:** mỗi lần đổi kiểu, màu, ảnh, phạm vi là 1 bước undo; kéo thanh độ mờ là 1 bước khi thả tay.
14. **Hiệu năng:** cùng chỉ tiêu F-064 mục 9: 9:16 1080p30, nguồn 1080p, 3 lớp vùng + nền mờ + ≤ 5 chữ, phát 60 giây rớt ≤ 5% khung trên MacBook Pro M1, laptop i5-1135G7, iPhone 15 Pro Max. Kéo thanh độ mờ: preview ≥ 30 khung/giây.
15. **Lưu:** Given dự án có cả 3 kiểu nền, When đóng và mở lại, hoặc chuyển qua gói F-073 sang máy khác, Then nền giữ nguyên (gói kèm ảnh nền).

## Trường hợp biên & lỗi
- Ảnh nền mất file: hiện nền đen, báo như media thiếu file (F-001), liên kết lại được; không chặn export nhưng cảnh báo trước khi xuất.
- Ảnh không đọc được hoặc quá 8000×8000: báo lý do như F-002, giữ nền cũ.
- Clip dùng nền mờ bị thiếu file: nền đen tại đoạn đó.
- Clip đã phủ kín khung: vẫn đặt được nền nhưng không thấy; giao diện nên gợi ý (Designer quyết).
- Clip track chính là ảnh tĩnh: nền mờ lấy từ ảnh đó.

## Khác biệt trên iOS
- Ảnh nền chọn từ Thư viện ảnh hoặc Tệp; app giữ bản sao để ảnh vẫn dùng được khi bản trong Thư viện bị xoá. Chỉ được cấp quyền một phần thư viện thì chỉ thấy ảnh được cấp.
- Ba kiểu nền, tham số và kết quả xuất giống Windows/macOS (vị trí ≤ 2 px, ΔE2000 ≤ 3).
- Rời app khi đang xuất: tạm dừng và tự tiếp tục theo F-023 mục 8a; nền ở các đoạn trước và sau chỗ dừng phải như nhau.

## Phụ thuộc
- F-003 (vừa khung/lấp đầy), F-002 (ảnh), F-013, F-007, F-006, F-023, F-001.
- Dùng bởi: F-064 (mục 5, 7), F-063/F-074 (nền theo hồ sơ creator), F-073 (đóng gói ảnh nền). F-024 (M3): cách chuyển nền giữa hai clip sẽ đặc tả ở F-024.

## Tình trạng cài đặt (2026-12-24, Windows)
**Đã có:** nền màu, nền mờ (lấy từ chính clip, 5–100 px, mặc định 40) và nền ảnh; nền dự án (mặc định đen) và nền riêng của clip trên track chính; "Áp cho mọi clip". Mở từ thanh tiêu đề, tab Hình, màn bố cục, menu chuột phải hoặc thanh công cụ điện thoại. Preset và lệnh chép bố cục (F-064) mang theo nền. Preview và xuất dùng chung một bộ dựng hình. Trợ lý AI dùng lệnh `background.set`.

**Chưa có:** nối lại ảnh nền bị mất, chép ảnh nền vào preset. Dựng hình mới có trên Windows. Chưa có bài thử tự động cho file xuất dùng nền ảnh.

## Câu hỏi mở (không chặn)
- **Q-F004-1** (TB): nền dự án + nền riêng từng clip, preset F-064 chỉ đổi nền của clip được áp? *[ĐX: có.]* F-064 cho preset mang nền và áp từng clip, nên nếu chỉ có một nền chung thì áp preset cho một clip sẽ đổi nền cả video.
- **Q-F004-2** (Thấp): độ mờ mặc định 40 px; dự án mới vẫn nền đen, hay nền mờ khi khung là 9:16? *[ĐX: 40 px, nền đen.]*
- **Q-F004-3** (Thấp): file preset chia sẻ trong team có cần kèm ảnh nền không? *[ĐX: không ở MVP, máy nhận báo thiếu ảnh.]*
