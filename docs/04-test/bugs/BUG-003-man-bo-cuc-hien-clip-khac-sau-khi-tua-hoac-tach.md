# BUG-003 — Màn bố cục hiện hình của clip khác sau khi tua hoặc tách clip

| Mục | Nội dung |
|---|---|
| Mức độ | **Major** |
| Tính năng | F-064 AC 1, 6 |
| Test case | TC-F-064-43 |
| Môi trường | Windows 11, commit `7549ad9` |
| Ngày | 2026-12-24 |
| Trạng thái | **Đã sửa** 2026-12-24, có test tự động ở `region_layout_test.dart` |
| Cách xác nhận | Đọc code; chưa bấm lại trên app |

## Bước tái hiện
1. Track chính có clip A (10 s) rồi clip B. Chọn A, mở Bố cục nhiều vùng, áp một mẫu.
2. Cách 1: bấm lên timeline để đưa playhead sang B.
3. Cách 2: đưa playhead tới 5 s, bấm `S` (tách A). Playhead lúc này là khung đầu của nửa sau.
4. Kéo một lớp trong khung kết quả.

## Kết quả thực tế
Khung kết quả vẽ hình ở playhead (B, hoặc nửa sau của A), nhưng khung viền, tay nắm và lệnh sửa vẫn thuộc A. Người dùng kéo mà hình không đổi. Khung nguồn thì đứng ở khung cuối của A.

## Kết quả mong đợi
Khung kết quả luôn là clip đang sửa: giữ playhead trong clip, hoặc chuyển màn bố cục sang clip dưới playhead, hoặc báo rõ.

## Nguyên nhân (cho Dev)
`region_layout_controller.dart:98` (`open`) chỉ đưa playhead vào clip lúc mở; sau đó không theo dõi playhead. `layout_stage.dart:260-264` kẹp thời điểm cho khung nguồn, còn `EnginePreviewView` ở khung kết quả dùng thẳng playhead.
