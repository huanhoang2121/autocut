# BUG-002 — Đổi chỗ 2 vùng ở mẫu khung nhỏ góc đẩy lớp nhỏ ra ngoài khung

| Mục | Nội dung |
|---|---|
| Mức độ | **Major** |
| Tính năng | F-064 AC 4 |
| Test case | TC-F-064-42 |
| Môi trường | Windows 11, commit `7549ad9` |
| Ngày | 2026-12-24 |
| Trạng thái | **Đã sửa** 2026-12-24, có test tự động ở `region_layout_test.dart` |
| Cách xác nhận | Đọc code và tính lại bằng cùng công thức; chưa bấm lại trên app |

## Bước tái hiện
1. Dự án 9:16, clip nguồn 1920×1080, mở Bố cục nhiều vùng.
2. Vẽ vùng game tỉ lệ 3:4 và vùng facecam 16:9 (facecam nằm trên).
3. Chọn mẫu "Khung nhỏ góc": facecam ở (40, 40), cỡ 378×213.
4. Bấm "Đổi chỗ 2 vùng trên".

## Kết quả thực tế
Lớp nhỏ nhận vùng game nhưng giữ nguyên **tâm** cũ, nên cao lên cả hai phía:

| Vùng đổi vào | Lớp nhỏ (x, y, rộng, cao) |
|---|---|
| 3:4 | 40, **−106**, 378, 504 |
| 9:16 | 40, **−190**, 378, 672 |
| 1:1 | 40, **−43**, 378, 378 |

Phần trên của lớp bị cắt khỏi video.

## Kết quả mong đợi
Lớp nhỏ vẫn cách mép trên và mép trái 40 px (x 40, y 40).

## Nguyên nhân (cho Dev)
`app/lib/features/region_layout/application/region_layout_controller.dart:227-234`: `put()` gọi `refit()`, mà `refit()` (`domain/region_layout.dart`) giữ tâm. Test "draw, move, template…" chỉ đổi chỗ ở mẫu trên–dưới (lớp theo ô, không refit) nên không bắt được.
