# F-007 Xem trước (preview) & tua
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ. Mọi chỉ tiêu ghi "đo trên Galaxy S20 FE", "mobile tham chiếu" hay "cả 4 thiết bị tham chiếu" trong file này đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên MacBook Pro M1, laptop i5-1135G7, iPhone 15 Pro Max; **mục tiêu mềm** trên Galaxy S20 FE (vẫn đo và ghi, không chặn nghiệm thu). Câu chữ gốc giữ nguyên để lưu lịch sử.

> Ghi chú: tính năng bổ sung bởi BA — không có trong danh sách gốc nhưng là điều kiện bắt buộc để dựng.

## Bối cảnh
Preview hiển thị kết quả dựng tại vị trí playhead và phát lại dự án. Với P2 phải tua nhanh trong nguồn livestream 1–4 giờ để tìm đoạn hay; với P3 phải nghe rõ để cắt đúng chỗ ngắt lời.

## User stories
- Là editor, tôi muốn phát/dừng để xem kết quả dựng với đầy đủ hiệu ứng, text, âm thanh.
- Là editor highlight, tôi muốn kéo playhead tua nhanh trong video 2 giờ mà hình cập nhật gần như tức thì.
- Là editor, tôi muốn đi từng khung hình để cắt chính xác.
- Là editor, tôi muốn xem toàn màn hình để kiểm tra bố cục 9:16 như trên điện thoại.

## Acceptance criteria (Given/When/Then)
1. **Phát/dừng**
   - Given playhead ở vị trí bất kỳ, When bấm phát, Then preview bắt đầu phát trong ≤ 500 ms, có cả hình và âm thanh của mọi track (trừ track/clip bị tắt tiếng hoặc ẩn).
   - Given đang phát, When bấm dừng, Then dừng ngay (≤ 100 ms), playhead đứng tại khung đang hiển thị.
   - Given phát tới cuối dự án, Then tự dừng ở cuối.
   - Desktop: phím Space để phát/dừng.
2. **Chất lượng phát**
   - Given dự án 1080p 30fps có ≤ 3 lớp video chồng (track chính + 2 overlay) và ≤ 5 text, When phát liên tục 60 giây, Then số khung hình bị rớt ≤ 5% trên cả 4 thiết bị tham chiếu (PRD mục 6.1: MacBook Pro M1, laptop i5-1135G7, iPhone 15 Pro Max, Galaxy S20 FE) và âm thanh không ngắt quãng.
   - Hình và tiếng đồng bộ: lệch ≤ 40 ms (1 khung ở 25fps) trong suốt quá trình phát.
   - Nếu thiết bị không đủ mạnh để phát mượt, ưu tiên giữ âm thanh liên tục và đồng bộ; được phép giảm độ phân giải preview (kết quả export không bị ảnh hưởng).
3. **Tua (scrub)**
   - Given dừng phát, When kéo playhead hoặc cuộn timeline, Then preview hiển thị khung tương ứng với độ trễ ≤ 200 ms sau khi ngừng kéo; trong lúc kéo hình được cập nhật liên tục (có thể dùng khung gần nhất).
   - Given nguồn 1080p dài 4 giờ, When nhảy playhead từ 00:05:00 tới 03:30:00, Then khung chính xác hiển thị trong ≤ 1 giây.
4. **Đi từng khung**
   - Given dừng phát, When bấm tiến/lùi 1 khung (desktop: phím mũi tên trái/phải), Then playhead dịch đúng 1 khung theo fps dự án và preview hiển thị đúng khung đó.
5. **Toàn màn hình**
   - Given đang dựng, When bật xem toàn màn hình, Then preview chiếm toàn màn hình theo đúng tỉ lệ khung dự án, vẫn phát/dừng/tua được; thoát về đúng vị trí playhead.
6. **Kết quả giống export**
   - Given bất kỳ khung nào, Then nội dung preview (bố cục, text, màu, hiệu ứng) trùng khớp với khung tương ứng trong file export (chấp nhận khác biệt do nén/độ phân giải preview).
7. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (đề xuất BA)
   - **m6 — dung sai "trùng khớp export":** vị trí/kích thước mọi phần tử (clip, chữ, lớp vùng) lệch **≤ 2 px** quy về canvas 1080p (cùng dung sai F-013); cùng khung thời gian (lệch 0 khung); màu theo PRD NFR-12 (ΔE2000 trung bình ≤ 3).
   - **Đổi/rút thiết bị âm thanh trên máy tính** (tai nghe, loa USB/Bluetooth): Given đang phát, When thiết bị âm thanh đang dùng bị rút/ngắt hoặc thiết bị mặc định của hệ điều hành đổi, Then preview **tự dừng phát** (như điện thoại) trong ≤ 1 giây, không treo, không phát tiếp ra loa khác; lần bấm phát sau dùng thiết bị mặc định hiện tại của hệ điều hành.

## Quy tắc nghiệp vụ & giới hạn
- Hiển thị thời gian: `h:mm:ss:ff` (hoặc `mm:ss:ff` khi dự án < 1 giờ) cho playhead và tổng thời lượng.
- Preview áp dụng mọi chỉnh sửa ngay khi thay đổi (không cần render trước) trong giới hạn hiệu năng nêu trên.
- Tốc độ phát preview (0,5x/1x/2x để duyệt nhanh nguồn dài): Should — xem câu hỏi mở.

## Trường hợp biên & lỗi
- Clip thiếu file: hiển thị khung báo thiếu file, âm thanh im lặng tại đoạn đó, không làm dừng phát.
- Bị gián đoạn âm thanh (cuộc gọi đến, rút tai nghe): tự dừng phát.
- App chuyển sang nền (mobile): dừng phát.
- Clip mã hoá thiết bị không giải mã được bằng phần cứng: vẫn hiển thị (có thể chậm), không crash.

## Phụ thuộc
- F-005 (playhead/timeline), F-002 (giải mã media), F-023 (kết quả export trùng khớp).

## Câu hỏi mở
- *(Đã trả lời 2026-12-04 — Q-03)* Q-F007-1: thiết bị tham chiếu = MacBook Pro M1 16 GB, laptop i5-1135G7 (RAM 16 GB — đã xác nhận, Q-03b), iPhone 15 Pro Max, Galaxy S20 FE (PRD mục 6.1).
- Q-F007-2: Có cần phát nhanh 1,5x/2x/4x và phím tắt J/K/L để duyệt nguồn dài (P2) ngay MVP không?
- Q-F007-3: Có cần chế độ "proxy" (tạo bản nhẹ để dựng mượt nguồn 4K/dài) và người dùng có được bật/tắt không?
