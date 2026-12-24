# BUG-004 — Chép bố cục sang clip có nguồn khác tỉ lệ cắt mất hình, không báo

| Mục | Nội dung |
|---|---|
| Mức độ | **Minor** |
| Tính năng | F-064 AC 3, 8 |
| Test case | TC-F-064-44 |
| Môi trường | Windows 11, commit `7549ad9` |
| Ngày | 2026-12-24 |
| Trạng thái | **Đã sửa** 2026-12-24; chưa có test tự động riêng |
| Cách xác nhận | Đọc code và tính tay; chưa bấm lại trên app |

## Bước tái hiện
1. Track chính: clip X nguồn 1920×1080, clip Y nguồn 1440×1080.
2. Trên X vẽ một vùng 480×432 (lớp tự do).
3. Bấm "Mọi clip trên track chính".
4. Mở bố cục của Y.

## Kết quả thực tế
Ô của Y vẫn mang hình dạng tính cho X (10:9), trong khi vùng trên Y có tỉ lệ 5:6. Engine lấp đầy ô nên chỉ hiện 75 % chiều cao vùng. App chỉ báo "đã áp".

## Kết quả mong đợi
Lớp tự do giữ tỉ lệ của vùng trên từng clip (như khi áp preset), kèm cảnh báo "các vùng có thể lệch".

## Nguyên nhân (cho Dev)
`region_layout_controller.dart:270-271` (`copyTo`) gửi cùng một danh sách cho mọi clip, không `refit` theo nguồn từng clip; `applyPreset` (dòng 278-282) thì có. `engine/src/render/layout.cpp` (`region_quad`) coi lớp `free` lệch tỉ lệ như `fill`.
