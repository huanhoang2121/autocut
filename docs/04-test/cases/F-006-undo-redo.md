# Test case — F-006 Undo/redo
Đặc tả: `docs/01-requirements/features/F-006-undo-redo.md` (Ready) · Mốc: M1 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-006-01 | P1 | AC 1 | Dự án có 3 clip | Lần lượt mỗi loại thao tác: split, trim, xoá, nhân bản, kéo, scale, âm lượng, tách audio, đổi tỉ lệ, đổi fps dự án; sau mỗi thao tác bấm undo | Dự án về đúng trạng thái trước (so JSON tài liệu dự án qua engine API + trích khung preview); preview cập nhật ≤ 300 ms. |
| TC-F-006-02 | P1 | AC 2 | Tiếp TC-01 | Redo sau mỗi undo | Thao tác áp dụng lại y hệt (JSON trùng với sau thao tác ban đầu). |
| TC-F-006-03 | P1 | AC 3 | — | Thao tác X, undo, thao tác Y, thử redo | Redo không khả dụng; X không quay lại. |
| TC-F-006-04 | P1 | AC 4 | — | Thực hiện 150 thao tác (script/integration_test), undo liên tục | Undo được ≥ 100 bước; trạng thái sau 100 undo = trạng thái sau thao tác thứ 50. |
| TC-F-006-05 | P1 | AC 5 | Clip âm lượng 100% | Kéo thanh âm lượng liên tục 100% → 40% rồi thả; undo 1 lần | Chỉ 1 bước undo: về 100%. Tương tự với kéo clip trên timeline, kéo vị trí trên preview. |
| TC-F-006-06 | P1 | AC 6 | 30 clip track chính | Áp dụng biến đổi cho tất cả (F-013 AC 8); đổi tỉ lệ khung; xoá nhiều clip; undo mỗi lần | Mỗi thao tác hàng loạt hoàn tác trọn vẹn bằng 1 undo. |
| TC-F-006-07 | P1 | AC 7 | Dự án vừa mở | Kiểm nút undo/redo; làm 1 thao tác, undo | Mở: cả 2 nút vô hiệu. Sau undo hết: undo vô hiệu, redo khả dụng. |
| TC-F-006-08 | P1 | AC 8 | Windows | Ctrl+Z, Ctrl+Y, Ctrl+Shift+Z | Undo; redo; redo. |
| TC-F-006-09 | P1 | AC 8 | macOS | Cmd+Z, Cmd+Shift+Z | Undo; redo. |
| TC-F-006-10 | P1 | AC 8 | iOS/Android | Tìm nút undo/redo trên màn hình dựng | Có nút, hoạt động. |
| TC-F-006-11 | P1 | AC 9 | — | Thao tác, undo, chờ 6 s, kill app, mở lại | Dự án ở trạng thái sau undo. |
| TC-F-006-12 | P1 | Quy tắc | — | Di chuyển playhead, zoom/cuộn, chọn/bỏ chọn, phát/dừng, đổi cài đặt export; rồi undo | Các thao tác này không tạo bước undo; undo hoàn tác thao tác nội dung gần nhất trước đó. |
| TC-F-006-13 | P2 | Quy tắc | — | Đóng dự án, mở lại | Lịch sử undo trống (MVP). |
| TC-F-006-14 | P2 | Quy tắc | — | Import 3 file vào timeline, undo | Clip biến mất khỏi timeline (media trong kho còn hoặc không — ghi lại). |
| TC-F-006-15 | P1 | Biên | Đang export | Bấm undo / Ctrl+Z | Hoặc bị chặn, hoặc thực hiện nhưng file export không bị ảnh hưởng (so file với lần export không có undo: trùng khung). |
| TC-F-006-16 | P2 | Biên | Xoá clip; sau đó xoá file nguồn khỏi đĩa | Undo xoá clip | Clip trở lại ở trạng thái "thiếu file". |
| TC-F-006-17 | P2 | Biên | — | Đang kéo clip (chưa thả) bấm Ctrl+Z | Bỏ qua; sau khi thả mới undo được. |
| TC-F-006-18 | P3 | Biên | Máy bộ nhớ thấp (mobile mở nhiều app nặng, hoặc giả lập cảnh báo bộ nhớ) | 50 thao tác, undo | Undo được ≥ 30 bước. |
| TC-F-006-19 | P2 | AC 1 (hiệu năng) | Dự án 200 clip, 4 giờ | Undo/redo xen kẽ 20 lần | Preview cập nhật ≤ 300 ms mỗi lần. |

Tự động hoá đề xuất: ctest (engine là nguồn sự thật undo — overview A1): 150 lệnh ngẫu nhiên + undo/redo, so JSON; giao dịch gộp nhiều lệnh = 1 bước.
