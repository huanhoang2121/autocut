# Luồng: Nhạc bị cấm & nhật ký nguồn dùng chung cả team — cấm, gỡ cấm, xuất/nhập
Mã liên quan: **F-058 mục 6, 7, 7a, 7b, 7c** (chốt Q-31, Q-F058-1 ngày 2026-12-05) · F-055/F-018 (bộ chọn nhạc ẩn bài cấm) · F-023 (cảnh báo khi xuất)
Màn hình: `screens/music.html` phần D (D1, DM1–DM3, DC1–DC7) · `screens/settings.html` C3 (Nhạc)

> Ngày: 2026-12-05 · Người viết: Designer · Giai đoạn 1 (MVP M2): xuất/nhập tệp. Giai đoạn 2 (dịch vụ nội bộ): chỉ đổi dòng "Nhập tệp gần nhất" thành "Đồng bộ gần nhất", luồng gỡ cấm giữ nguyên.

## 1. Quyết định thiết kế
| # | Nội dung | Quyết định |
|---|---|---|
| 1 | Gỡ cấm thao tác ở đâu | Ở **màn hình "Nhạc bị cấm & nhật ký nguồn"** (chi tiết bài) — mở từ tab "Nhật ký & cấm" trong panel Nhạc, Cài đặt › Nhạc, và từ banner "Dự án dùng nhạc đã bị khiếu nại" (Xem lịch sử). Không đặt nút gỡ cấm trong bộ chọn nhạc (bài cấm vốn bị ẩn ở đó). |
| 2 | Hỏi tên người dùng lần đầu | Ô "Tên của bạn" nằm **ngay trong** hộp xác nhận cấm/gỡ cấm khi chưa đặt tên; nút chính vô hiệu tới khi tên hợp lệ (1–50 ký tự). Tên và tên máy sửa ở Cài đặt › Nhạc. |
| 3 | Hoàn tác sau khi gỡ cấm | **Không** có "Hoàn tác" trên snackbar (lịch sử chỉ thêm). Đảo lại bằng "Đánh dấu bị khiếu nại…" (cấm lại) — tạo thay đổi mới. Snackbar có nút "Xuất tệp" để nhắc chia sẻ với team. |
| 4 | Ai thấy nút gỡ cấm | Mọi người dùng, cả 4 nền tảng. Cài đặt "Cho phép gỡ cấm nhạc" (Q-F058-2) **chưa vẽ** tới khi BA chốt; nếu chốt có, nút sẽ hiện vô hiệu kèm lý do "Đã tắt trong Cài đặt" (không ẩn, để người dùng biết vì sao). |
| 5 | Hiển thị trạng thái | Icon + chữ (⊘ Cấm, ↺ Đã gỡ cấm, "Bình thường"), không chỉ màu. Lịch sử: chấm đỏ/xanh kèm chữ "Cấm"/"Gỡ cấm". |

## 2. Sơ đồ
```mermaid
flowchart TD
    A[Panel Nhạc › tab Nhật ký & cấm<br/>Cài đặt › Nhạc · banner dự án] --> B[Màn hình Nhạc bị cấm & nhật ký nguồn<br/>lọc: Cấm / Đã gỡ cấm / Bình thường]
    B --> C[Chọn bài → chi tiết + lịch sử]
    C -->|bài đang Cấm| G1[Gỡ cấm…]
    C -->|bài Bình thường / Đã gỡ cấm| K1[Đánh dấu bị khiếu nại…<br/>nền tảng, ngày, ghi chú]
    G1 --> N{Đã đặt tên<br/>người dùng?}
    K1 --> N
    N -->|chưa| N1[Ô Tên của bạn trong cùng hộp<br/>bắt buộc trước khi lưu]
    N -->|rồi| D
    N1 --> D[Hộp xác nhận: tên bài, khiếu nại,<br/>người cấm gần nhất, câu cảnh báo team,<br/>lý do 0–500 ký tự]
    D -->|Huỷ| B
    D -->|Gỡ cấm| E[Trạng thái Đã gỡ cấm ≤ 1 s<br/>ghi thời điểm, người, máy, lý do vào lịch sử]
    E --> E1[Bỏ chặn thêm lại · tắt cảnh báo ở dự án đang dùng<br/>snackbar + Xuất tệp]
    D -->|Cấm| F[Trạng thái Cấm: ẩn khỏi bộ chọn,<br/>xoá tệp khỏi Nhạc của tôi, cảnh báo dự án]
    B -->|Xuất tệp…| X[Tệp UTF-8: toàn bộ bản ghi + lịch sử<br/>máy tính: chọn thư mục · điện thoại: bảng chia sẻ]
    B -->|Nhập tệp…| I[Đọc tệp → gộp<br/>mới nhất thắng, hoà → cấm]
    I -->|tệp lỗi / không UTF-8| I0[Báo lỗi, dữ liệu không đổi]
    I --> S[Tổng kết: thêm, cập nhật, mới bị cấm, được gỡ cấm,<br/>xung đột, dòng lỗi + số dòng, thời điểm bất thường]
    S --> B
```

## 3. Các bước chi tiết
1. **Danh sách** (D1): cột Trạng thái · Bài + nghệ sĩ · Nguồn · Thay đổi gần nhất (thời điểm + người + máy) · Trên máy (có tệp không). Dòng đầu trang: "Nhập tệp gần nhất: <thời điểm> (từ tệp của <người>)". Tìm không dấu; lọc theo trạng thái.
2. **Chi tiết** (panel phải 420 / trang mobile): khiếu nại (nền tảng, ngày), ghi chú, nguồn + đường dẫn, ngày tải, có tệp trên máy không, dự án đang dùng (nhấp để mở), nút hành động, **Lịch sử** (mới nhất trên cùng; thời điểm tới giây, giờ Việt Nam; người · máy; trạng thái; nền tảng + ngày khi cấm; lý do). Bản ghi mặc định hiện người "Mặc định của app".
3. **Gỡ cấm** (DC1 / DM3): câu cảnh báo nguyên văn F-058 7a. Enter trong ô lý do không gửi. Xong → snackbar (DC3), bài đổi trạng thái ngay trong danh sách.
4. **Thêm lại bài đã gỡ cấm**: bài không còn trên máy → người dùng nhập/trích lại như bài mới; app tự nối bản ghi cũ (không hỏi). Bài vẫn đang cấm → hộp chặn (DC5), mặc định "Không thêm".
5. **Nhập tệp** (DC4): tổng kết luôn hiện kể cả khi không có thay đổi ("Không có thay đổi mới"). Bản ghi thời điểm bất thường liệt kê riêng với nhãn "kiểm tra giờ".
6. **Ảnh hưởng dự án** (DC7): banner khi mở dự án dùng bài cấm + dòng trong "Kiểm tra trước khi xuất"; biến mất ≤ 1 s khi bài được gỡ cấm (trên máy hoặc qua tệp nhập).

## 4. Trạng thái rỗng / đang tải / lỗi
| Chỗ | Rỗng | Đang tải | Lỗi |
|---|---|---|---|
| Danh sách | Chỉ có 2 bài mặc định (không bao giờ rỗng hẳn); lọc không có kết quả: "Không có bài khớp" | Nhập/xuất ≤ 2 giây: vòng quay trên nút | Tệp nhập lỗi / không UTF-8; dòng lỗi được bỏ qua và liệt kê số dòng |
| Chi tiết | Bài Bình thường: lịch sử "Chưa có thay đổi trạng thái" | — | Thời điểm bất thường: huy hiệu cam ở mục lịch sử |
| Tên người dùng | Thanh tiêu đề: "Chưa đặt tên" (cam) | — | Tên rỗng / > 50 ký tự: lỗi dưới ô |

## 5. Responsive
Máy tính ≥ 1024: bảng + panel chi tiết 420. Vừa 600–1023: bảng ẩn cột Nguồn, chi tiết mở thành panel đẩy 360. Điện thoại: danh sách hàng 60 pt → trang chi tiết; nhập/xuất ở hai nút đáy và menu ⋯.
