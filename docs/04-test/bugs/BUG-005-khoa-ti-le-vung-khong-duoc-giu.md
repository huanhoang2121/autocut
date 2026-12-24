# BUG-005 — Khoá tỉ lệ vùng không được giữ khi gõ số, khi vẽ và khi đổi vùng

| Mục | Nội dung |
|---|---|
| Mức độ | **Minor** |
| Tính năng | F-064 AC 2 |
| Test case | TC-F-064-45 |
| Môi trường | Windows 11, commit `7549ad9` |
| Ngày | 2026-12-24 |
| Trạng thái | **Đã sửa** 2026-12-24, có test tự động ở `region_layout_test.dart` |
| Cách xác nhận | Đọc code; chưa bấm lại trên app |

## Bước tái hiện
Nguồn 1920×1080, khoá tỉ lệ **1:1**.
1. Gõ rộng = 1920.
2. Bấm "Vẽ vùng", kéo một hình chữ nhật dẹt.
3. Chọn một vùng 16:9 khác (khoá vẫn hiện 1:1), kéo góc.

## Kết quả thực tế
1. Vùng thành 1920×1080, không còn 1:1.
2. Vùng mới không theo 1:1.
3. Vùng 16:9 nhảy sang 1:1 dù người dùng không đặt khoá cho nó.

## Kết quả mong đợi
Vùng luôn đúng tỉ lệ đang khoá; khoá thuộc về từng vùng, hoặc màn hình nói rõ là khoá chung.

## Nguyên nhân (cho Dev)
`layout_panel.dart:505-510` kẹp cạnh còn lại về 1,0 mà không giảm cạnh vừa gõ; `layout_stage.dart:329-341` (vẽ) không đọc `ratioOf`; `LayoutEdit.ratio` dùng chung cho mọi vùng.
