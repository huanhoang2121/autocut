# F-013 Crop/xoay/lật/scale/vị trí (biến đổi hình clip)
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ. Mọi chỉ tiêu ghi "đo trên Galaxy S20 FE", "mobile tham chiếu" hay "cả 4 thiết bị tham chiếu" trong file này đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên MacBook Pro M1, laptop i5-1135G7, iPhone 15 Pro Max; **mục tiêu mềm** trên Galaxy S20 FE (vẫn đo và ghi, không chặn nghiệm thu). Câu chữ gốc giữ nguyên để lưu lịch sử.

## Bối cảnh
Bắt buộc để chuyển nguồn 16:9 thành clip 9:16 (P2): phóng to, dịch để người nói vào giữa, crop facecam từ góc màn hình livestream để đặt thành overlay. P1 xoay clip quay sai hướng. Áp dụng cho clip video và ảnh trên track chính và overlay; text/sticker dùng vị trí/scale/xoay nhưng không crop.

## User stories
- Là editor highlight, tôi muốn phóng to và dịch khung hình để người nói nằm giữa clip dọc.
- Là editor highlight, tôi muốn crop vùng facecam ở góc video livestream rồi đặt nó lên trên.
- Là editor vlog, tôi muốn xoay 90° clip quay sai hướng và lật gương clip camera trước.

## Acceptance criteria (Given/When/Then)
1. **Vị trí & scale trực tiếp trên preview**
   - Given chọn clip, When kéo trên preview, Then clip dịch theo ngón tay/chuột; When chụm/mở 2 ngón (hoặc kéo góc khung chọn trên desktop), Then clip phóng to/thu nhỏ đều theo tỉ lệ quanh tâm clip.
   - Scale cho phép 10% – 500% (100% = kích thước theo chế độ fit/fill hiện tại của F-003).
   - Khi kéo gần tâm khung hoặc mép khung, clip hút vào (căn giữa ngang/dọc, căn mép) và có đường dẫn hiển thị; giữ phím bổ trợ (desktop) hoặc tắt snap để kéo tự do.
2. **Xoay**
   - Given chọn clip, When bấm "xoay 90°", Then clip xoay 90° theo chiều kim đồng hồ quanh tâm; bấm 4 lần trở về 0°.
   - Given xoay tự do bằng cử chỉ xoay 2 ngón hoặc nhập số, Then góc trong khoảng -360° đến 360°, bước 1°; hút về 0°/90°/180°/270° khi lệch ≤ 3°.
3. **Lật**
   - Given chọn clip, When lật ngang, Then hình lật gương trái-phải; lật dọc thì trên-dưới. Lật 2 lần trở về gốc.
4. **Crop**
   - Given chọn clip video/ảnh, When vào chế độ crop, Then có thể chọn vùng giữ lại theo tỉ lệ tự do hoặc tỉ lệ cố định (gốc, 9:16, 16:9, 1:1, 4:5, 3:4); vùng crop tối thiểu 5% chiều rộng và chiều cao của nguồn.
   - Given đã crop vùng facecam 480×270 px từ nguồn 1920×1080, When xác nhận, Then clip chỉ hiển thị vùng đó, và vùng này được dùng làm cơ sở cho fit/fill/scale.
   - Given đã crop, When vào lại chế độ crop, Then thấy lại toàn bộ nguồn và vùng crop cũ để điều chỉnh (phi phá huỷ); có nút đặt lại crop.
5. **Nhập số chính xác**
   - Given chọn clip, Then có thể nhập chính xác: vị trí X/Y (theo pixel của canvas 1080p hoặc %), scale (%), góc xoay (°).
6. **Đặt lại**
   - Given clip đã biến đổi, When đặt lại, Then vị trí về tâm, scale 100%, xoay 0°, không lật, không crop.
7. **Áp dụng & kết quả**
   - Mỗi lần kết thúc một thao tác (thả tay) là 1 bước undo.
   - Preview cập nhật theo thời gian thực khi kéo (≥ 30 khung hình/giây trên cả 4 thiết bị tham chiếu — PRD mục 6.1).
   - Given bất kỳ biến đổi nào, When export, Then vị trí/kích thước/góc trong file export khớp preview (sai lệch ≤ 2 px ở 1080p).
8. **Áp dụng cho tất cả**
   - Given đã chỉnh biến đổi cho 1 clip trên track chính, When chọn "áp dụng cho tất cả clip trên track chính", Then mọi clip trên track chính nhận cùng giá trị vị trí/scale/xoay/lật (không áp dụng crop) trong 1 bước undo.

## Quy tắc nghiệp vụ & giới hạn
- Biến đổi là thuộc tính hằng số của clip trong MVP; thay đổi theo thời gian dùng keyframe (F-030, v2).
- Phần clip nằm ngoài khung canvas bị cắt khi hiển thị/export.
- Vị trí lưu dạng tương đối theo canvas để giữ bố cục khi đổi tỉ lệ khung (F-003).
- Thứ tự áp dụng (crop → lật → scale → xoay → vị trí) do Dev quyết, miễn kết quả nhất quán preview ↔ export.

## Trường hợp biên & lỗi
- Kéo clip ra hoàn toàn ngoài khung: cho phép, nhưng hiển thị chỉ báo clip nằm ngoài khung.
- Scale lớn làm vỡ hình: không chặn.
- Clip có metadata xoay (quay dọc): xoay gốc theo metadata được xử lý trước, xoay của người dùng tính thêm.

## Phụ thuộc
- F-003 (fit/fill), F-007 (preview), F-006 (undo), F-031 (PiP dùng chung thao tác), F-023.
- Liên quan **F-064** (bố cục nhiều vùng từ một clip gốc — 2026-12-04): crop của F-013 cho ra **một** vùng của clip; F-064 cho ra **nhiều** vùng đồng bộ từ cùng clip. Thao tác kéo/scale/snap/nhập số trên canvas của F-064 dùng chung quy tắc mục 1, 5, 7 của tài liệu này.

## Câu hỏi mở
- Q-F013-1: Có cần độ trong suốt (opacity) của clip ở MVP không? Đề xuất: có, 0–100% (cần cho logo/overlay). *(2026-12-24: đặc tả theo đề xuất này ở F-031 quy tắc 5, chưa chốt.)*
- Q-F013-2: Có cần bo góc/viền cho clip overlay (facecam) ở MVP không, hay đợi mask (F-033)? *(Ghi chú 2026-12-04: bo góc/viền cho các lớp vùng của F-064 đã nằm trong MVP; câu hỏi chỉ còn cho clip overlay thông thường của F-031.)*
