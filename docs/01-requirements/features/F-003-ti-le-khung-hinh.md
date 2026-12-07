# F-003 Tỉ lệ khung hình (9:16, 16:9, 1:1, 4:5)
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

## Bối cảnh
Tỉ lệ khung (canvas) quyết định hình dạng video đầu ra. P2 chủ yếu xuất 9:16 từ nguồn 16:9; P1 xuất 16:9 và thêm bản 9:16; ảnh/feed dùng 1:1, 4:5. Khi tỉ lệ media khác tỉ lệ khung, phần trống được lấp bằng nền canvas (F-004; MVP tối thiểu là nền đen).

## User stories
- Là editor highlight, tôi muốn đặt dự án 9:16 để xuất clip dọc cho nền tảng video ngắn.
- Là editor vlog, tôi muốn đổi tỉ lệ dự án giữa chừng (16:9 → 9:16) để làm thêm bản dọc mà không làm lại từ đầu.
- Là editor, tôi muốn chọn clip được "vừa khung" hay "lấp đầy khung" để nhanh chóng có bố cục phù hợp.

## Acceptance criteria (Given/When/Then)
1. **Chọn tỉ lệ**
   - Given tạo dự án hoặc đang dựng, When chọn tỉ lệ, Then có 4 lựa chọn: 9:16, 16:9, 1:1, 4:5; preview đổi ngay sang tỉ lệ mới trong ≤ 500 ms.
   - Kích thước canvas chuẩn (độ phân giải 1080p) tương ứng: 9:16 = 1080×1920; 16:9 = 1920×1080; 1:1 = 1080×1080; 4:5 = 1080×1350. Độ phân giải export khác (720p, 2K, 4K) được tính theo cạnh ngắn (xem F-023).
2. **Quy tắc đặt media vào khung khi thêm clip**
   - Given thêm clip có tỉ lệ khác khung, When clip được đặt lên track chính, Then mặc định ở chế độ **vừa khung (fit)**: toàn bộ hình hiển thị, căn giữa, phần trống lấp bằng nền canvas.
   - Given một clip đang chọn, When người dùng chọn "lấp đầy khung (fill)", Then clip được phóng to đều theo tỉ lệ để phủ kín khung, căn giữa, phần thừa bị cắt; ví dụ clip 1920×1080 trong khung 1080×1920: ở fit hiển thị 1080×608 px (căn giữa theo chiều dọc); ở fill hiển thị 3413×1920 px, chỉ thấy phần giữa rộng 1080 px.
   - Given clip ở chế độ fill, When người dùng kéo vị trí (F-013), Then có thể dịch ngang để chọn phần hình muốn giữ (ví dụ đưa người nói vào giữa).
3. **Đổi tỉ lệ giữa chừng**
   - Given dự án 16:9 có 30 clip đã chỉnh vị trí/scale, When đổi sang 9:16, Then mọi clip giữ nguyên chế độ (fit/fill) và tỉ lệ vị trí tương đối so với tâm khung; text và overlay giữ vị trí tương đối theo tỉ lệ khung (không bị rơi ra ngoài khung); thời lượng và điểm cắt không đổi.
   - Given đã đổi tỉ lệ, When bấm undo (F-006), Then quay về tỉ lệ cũ và toàn bộ bố cục cũ chính xác.
4. **Vùng an toàn**
   - Given khung 9:16, When người dùng bật hiển thị vùng an toàn, Then preview hiển thị đường viền vùng an toàn (chỉ hiển thị khi dựng, không xuất ra video). Kích thước vùng an toàn: câu hỏi mở.
5. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (đề xuất BA)
   - **m2 — chế độ fill, kéo ngang quá mức:** **cho phép** kéo tới mức lộ nền canvas (giống F-013, không chặn); khi mép hình đi vào trong khung, preview hiện chỉ báo "lộ nền" (chỉ khi dựng, không xuất ra video). Có thao tác đưa về căn giữa.

## Quy tắc nghiệp vụ & giới hạn
- Một dự án có đúng 1 tỉ lệ khung tại một thời điểm.
- Tỉ lệ mặc định cho dự án mới: 9:16 (do P2 là nhóm xuất dọc nhiều nhất) — chủ dự án có thể đổi (câu hỏi mở).
- Tỉ lệ tuỳ chỉnh (ví dụ 21:9, 2:3): không có trong MVP.
- Chế độ fit/fill áp dụng cho từng clip, có thể áp dụng cho tất cả clip trên track chính bằng một thao tác.

## Trường hợp biên & lỗi
- Clip quay dọc (metadata xoay 90°) phải được nhận đúng tỉ lệ dọc trước khi tính fit/fill.
- Ảnh rất nhỏ ở chế độ fill: cho phép phóng to, chấp nhận vỡ hình (không chặn).
- Đổi tỉ lệ khi có clip đang dùng mask/keyframe (v2): giữ tương đối, ghi chú khi đặc tả F-030/F-033.

## Phụ thuộc
- F-004 (nền canvas), F-013 (vị trí/scale), F-023 (độ phân giải export), F-006 (undo).

## Câu hỏi mở
- Q-F003-1: Tỉ lệ mặc định khi tạo dự án nên là 9:16 hay hỏi người dùng mỗi lần / nhớ lựa chọn lần trước?
- Q-F003-2: Có cần hiển thị vùng an toàn theo từng nền tảng đăng (vùng bị che bởi nút, chú thích)? Nếu có, chủ dự án cung cấp kích thước mong muốn.
- Q-F003-3: Có cần tạo nhiều phiên bản tỉ lệ (16:9 và 9:16) trong cùng một dự án, xuất cùng lúc không? (Hữu ích cho P1, P3.)
