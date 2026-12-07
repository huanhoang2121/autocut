# F-006 Undo/redo
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

## Bối cảnh
Editor thử nhiều phương án cắt/bố cục; cần quay lại an toàn bất kỳ thao tác nào. Đặc biệt quan trọng với thao tác hàng loạt (đổi tỉ lệ khung, cắt khoảng lặng tự động, phụ đề tự động).

## User stories
- Là editor, tôi muốn hoàn tác thao tác vừa làm để sửa sai nhanh.
- Là editor, tôi muốn làm lại thao tác vừa hoàn tác nếu đổi ý.
- Là editor talkshow, tôi muốn hoàn tác toàn bộ kết quả của một thao tác tự động (ví dụ cắt khoảng lặng 120 đoạn) chỉ bằng 1 lần undo.

## Acceptance criteria (Given/When/Then)
1. Given đã thực hiện thao tác chỉnh sửa X, When bấm undo, Then dự án trở về đúng trạng thái trước X (timeline, thuộc tính clip, text, cài đặt dự án) và preview cập nhật trong ≤ 300 ms.
2. Given vừa undo X, When bấm redo, Then X được áp dụng lại y hệt.
3. Given đã undo rồi thực hiện thao tác mới Y, Then lịch sử redo bị xoá (không redo được X nữa).
4. Given đã thực hiện 150 thao tác, Then undo được tối thiểu 100 bước gần nhất.
5. Given một thao tác kéo liên tục (kéo clip, kéo thanh trượt âm lượng từ 100% tới 40%), When thả tay, Then chỉ tạo **1** bước undo (không tạo bước cho mỗi giá trị trung gian).
6. Given thao tác hàng loạt (áp dụng cho tất cả clip, đổi tỉ lệ khung, thao tác tự động sinh nhiều thay đổi), When undo, Then toàn bộ thay đổi của thao tác đó được hoàn tác bằng 1 bước.
7. Given không còn bước undo/redo, Then nút tương ứng ở trạng thái không khả dụng.
8. Desktop: undo/redo bằng phím tắt chuẩn của hệ điều hành (Ctrl+Z / Ctrl+Y hoặc Ctrl+Shift+Z trên Windows; Cmd+Z / Cmd+Shift+Z trên macOS). Mobile: có nút trên màn hình dựng.
9. Given undo/redo, Then trạng thái sau undo/redo cũng được tự lưu theo F-001.

## Quy tắc nghiệp vụ & giới hạn
- Những thứ ghi vào lịch sử: mọi thay đổi nội dung dự án (timeline, clip, text, âm thanh, hiệu ứng, tỉ lệ khung, nền, fps dự án).
- Những thứ KHÔNG ghi vào lịch sử: di chuyển playhead, zoom/cuộn timeline, chọn/bỏ chọn clip, phát/dừng preview, thay đổi cài đặt export, thao tác ở màn hình danh sách dự án (xoá dự án không undo được bằng tính năng này).
- Lịch sử chỉ tồn tại trong phiên mở dự án (MVP); đóng dự án là mất lịch sử (xem Q-F001-1).
- Import media: undo xoá clip khỏi timeline; media có thể vẫn còn trong kho media (Dev/Designer quyết, không bắt buộc).

## Trường hợp biên & lỗi
- Undo đúng lúc đang export: không cho phép chỉnh sửa trong khi export (hoặc export dùng bản chụp trạng thái — Dev quyết); kết quả export không bị ảnh hưởng bởi undo.
- Undo một thao tác liên quan tới file đã bị xoá khỏi thiết bị: clip trở về ở trạng thái "thiếu file" (F-001).
- Undo khi đang kéo dở: bỏ qua cho đến khi thả.
- Bộ nhớ thấp: được phép giảm số bước lưu nhưng không dưới 30 bước.

## Phụ thuộc
- F-001, F-005 và mọi tính năng chỉnh sửa.

## Câu hỏi mở
- Q-F006-1: Có cần hiển thị danh sách lịch sử thao tác (chọn quay lại một bước bất kỳ) không? Đề xuất: v2.
