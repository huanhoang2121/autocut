# F-008 Split/trim/xoá/nhân bản clip
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

## Bối cảnh
Nhóm thao tác dùng nhiều nhất. P2 cắt 60 giây từ nguồn 2 giờ; P3 cắt hàng trăm điểm trong talkshow; P1 bỏ đoạn hỏng trong từng clip. Áp dụng cho mọi loại clip trên timeline (video, ảnh, audio, text, overlay).

## Định nghĩa
- **Split:** chia 1 clip thành 2 clip tại playhead.
- **Trim:** kéo mép đầu/cuối clip để rút ngắn hoặc kéo dài (trong giới hạn nguồn).
- **Xoá:** bỏ clip khỏi timeline.
- **Nhân bản:** tạo bản sao clip với mọi thuộc tính.

## User stories
- Là editor, tôi muốn tách clip tại playhead để bỏ đoạn giữa.
- Là editor highlight, tôi muốn trim đầu/cuối nhanh để giữ đúng đoạn hay.
- Là editor talkshow, tôi muốn xoá đoạn thừa và các đoạn sau tự dồn lên để không có khoảng đen.
- Là editor, tôi muốn nhân bản một text đã chỉnh style để dùng lại.

## Acceptance criteria (Given/When/Then)
1. **Split**
   - Given clip được chọn và playhead nằm trong clip, cách mỗi mép ≥ 0,1 giây, When split, Then clip thành 2 clip liền nhau tại đúng khung của playhead; phần sau bắt đầu đúng khung kế tiếp phần trước (không mất/không lặp khung); cả 2 giữ mọi thuộc tính (tốc độ, âm lượng, transform, filter, chỉnh màu, style text).
   - Given không chọn clip, When split, Then split clip ở track chính tại playhead (nếu có); phím tắt desktop: câu hỏi mở cho Designer.
   - Given playhead cách mép clip < 0,1 giây, When split, Then không thực hiện và báo "đoạn quá ngắn".
   - Given clip có tốc độ 2x, When split tại vị trí 5,0 giây tính từ đầu clip trên timeline, Then điểm cắt trong nguồn nằm 10,0 giây sau điểm bắt đầu đoạn nguồn của clip.
2. **Trim**
   - Given clip video/audio, When kéo mép đầu sang phải 2,0 giây, Then clip bắt đầu muộn hơn 2,0 giây trong nguồn, thời lượng giảm 2,0 giây; trên track chính các clip phía sau dồn lên 2,0 giây.
   - Given clip video/audio đã trim, When kéo mép ra ngoài, Then kéo dài được tối đa đến hết nguồn; không vượt quá đầu/cuối nguồn.
   - Given clip ảnh hoặc text, When trim, Then kéo dài/rút ngắn tự do trong khoảng 0,1 giây đến 4 giờ.
   - Trong khi trim, preview hiển thị khung tại mép đang kéo; hiển thị thời lượng mới của clip.
   - Độ chính xác trim: 1 khung hình theo fps dự án; snap theo F-005.
3. **Xoá**
   - Given chọn 1 clip trên track chính, When xoá, Then clip bị bỏ và các clip sau dồn lên (không để khoảng trống).
   - Given chọn 1 clip trên track phụ, When xoá, Then clip bị bỏ, để lại khoảng trống, các phần tử khác không di chuyển.
   - Given chọn nhiều clip, When xoá, Then tất cả bị xoá trong 1 bước undo.
   - Given xoá clip video trên track chính có transition ở hai đầu (F-024), Then transition liên quan bị bỏ.
4. **Nhân bản**
   - Given chọn 1 clip, When nhân bản, Then bản sao được chèn ngay sau clip gốc (track chính: các clip sau dồn ra sau; track phụ: đặt ngay sau nếu trống, nếu không đặt sang track mới), giữ mọi thuộc tính.
5. **Hiệu năng**
   - Given dự án 200 clip, When split/trim/xoá/nhân bản, Then timeline và preview cập nhật trong ≤ 300 ms.
6. Mỗi thao tác split/trim/xoá/nhân bản là 1 bước undo (F-006).
7. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (đề xuất BA)
   - **m1 — ngưỡng 0,1 giây khi fps không chia hết:** ngưỡng tính theo khung, **làm tròn lên**: tối thiểu **ceil(0,1 × fps dự án)** khung — 24 fps và 25 fps → 3 khung; 30 fps → 3 khung; 50 fps → 5 khung; 60 fps → 6 khung. Áp cho cả split (khoảng cách tới mỗi mép) và độ dài tối thiểu khi trim ảnh/text.

## Quy tắc nghiệp vụ & giới hạn
- Thao tác phi phá huỷ: file nguồn không thay đổi; phần bị trim có thể khôi phục bằng cách kéo mép ra lại.
- Thời lượng clip tối thiểu: 0,1 giây.
- Split clip video có audio chưa tách: audio được split cùng.
- Áp dụng split cho tất cả track tại playhead cùng lúc: Should (xem câu hỏi mở).

## Trường hợp biên & lỗi
- Split ngay tại mép giữa 2 clip: không có gì để split, không tạo bước undo.
- Trim làm clip ảnh/text về < 0,1 giây: chặn tại 0,1 giây.
- Clip thiếu file: vẫn trim/split được theo thời lượng đã biết.
- Xoá clip cuối cùng trên track chính: dự án thời lượng 0, preview đen, export bị vô hiệu cho đến khi có clip.

## Phụ thuộc
- F-005 (timeline, snap), F-006 (undo), F-007 (preview), F-009 (tốc độ ảnh hưởng điểm cắt nguồn), F-024 (transition).

## Câu hỏi mở
- Q-F008-1: Có cần "split tất cả track tại playhead" và "xoá đoạn giữa 2 điểm đánh dấu (in/out) trên mọi track" ở MVP? Rất hữu ích cho P3 khi cắt thủ công.
- Q-F008-2: Có cần thao tác "xoá phần bên trái/phải playhead" (cắt nhanh 1 bước) không?
- Q-F008-3: Phím tắt chuẩn cho desktop: chủ dự án có muốn theo bộ phím tắt quen thuộc của editor hay tự định nghĩa? (Chỉ ghi nhu cầu, không sao chép sản phẩm khác.)
