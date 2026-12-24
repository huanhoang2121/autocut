# BUG-006 — Test Captions.ThousandsStayFast trượt tuỳ tải của máy

| Mục | Nội dung |
|---|---|
| Mức độ | **Minor** |
| Tính năng | F-036 (test tự động) |
| Test case | TC-F-036-67 |
| Môi trường | Windows 11, commit `7549ad9` |
| Ngày | 2026-12-24 |
| Trạng thái | **Đã sửa** 2026-12-24: chỉ kiểm giờ ở bản Release |
| Cách xác nhận | Đã chạy: 3 lần trượt, 1 lần đạt |

## Bước tái hiện
1. Bản dựng `engine/build/windows-msvc-debug-ffmpeg` ngày 2026-12-24.
2. Chạy `ac_engine_unit_tests.exe` nhiều lần khi máy đang có việc khác.

## Kết quả thực tế
Xoá 1 clip khi có 3000 câu phụ đề mất 1904–2331 ms (3 lần chạy liên tiếp), ngưỡng 1500 ms → test trượt cả 3. Một lần chạy trước đó, cùng bản dựng, đạt.

## Kết quả mong đợi
Test cho cùng kết quả mỗi lần chạy. Thời gian nên đo trên bản Release; đặc tả chưa đặt chỉ tiêu cho thao tác này.

## Nguyên nhân (cho Dev)
`engine/tests/unit/test_captions.cpp:274` so giờ thật trong bản debug. Đề xuất: chỉ kiểm giờ ở bản Release, bản debug chỉ kiểm kết quả.
