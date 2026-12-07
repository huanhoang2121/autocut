# Luồng: Quản lý danh sách từ cấm & dữ liệu đã học
Mã liên quan: **F-052** (danh sách từ cấm), **F-065** (tự học từ nhạy cảm). Liên quan F-053 (dùng danh sách khi quét, "So khớp lại"), F-054 (nguồn ứng viên học), F-036 mục 7 (che chữ "piu").
Màn hình: `screens/banned-words.html` (đầy đủ), `screens/mute-review.html` C3 (bản rút gọn trong panel trái), `screens/settings.html` (công tắc tự học).
Việc **ghi nhận** ứng viên học khi tắt tay một từ đã có ở `flows/F-053-tat-tieng-tu-tuc.md` mục 4 — tài liệu này chỉ mô tả phần quản lý và duyệt.

> Dữ liệu mặc định: chờ skill của chủ dự án (Q-F052-1). Mockup dùng dữ liệu giả trung tính ("từ cấm 1"…).

## 1. Điểm vào
| Từ đâu | Mở tới |
|---|---|
| Rail "Từ cấm" trong màn hình dựng → nút "Mở đầy đủ" | Tab Danh sách |
| Huy hiệu cam (số gợi ý) trên rail / banner gợi ý trong panel Duyệt từ tục | Tab Dữ liệu đã học › Gợi ý chờ duyệt |
| Cài đặt › Tắt tiếng & che chữ › "Danh sách từ cấm" / "Dữ liệu đã học" | Tab tương ứng |
| F-053 báo "Danh sách từ cấm đang trống" | Tab Danh sách, trạng thái rỗng |

## 2. Sơ đồ — quản lý danh sách (F-052)
```mermaid
flowchart TD
    S[Tab Danh sách] --> Q{Thao tác}
    Q -->|Gõ vào ô Tìm/thêm + Enter| A1{Hợp lệ?}
    A1 -->|trùng mục/biến thể| E1[Báo trùng + nút Mở mục]
    A1 -->|quá 5 âm tiết / > 50 ký tự / ký tự lạ / rỗng| E2[Lỗi cụ thể dưới ô, không lưu]
    A1 -->|không dấu, chưa bật khớp không dấu| W1[Nhắc: thêm dạng có dấu / bật khớp không dấu<br/>vẫn cho lưu]
    A1 -->|ok| A2[Tạo mục nguồn Người dùng, chọn mục → panel chi tiết]
    W1 --> A2
    Q -->|Chọn hàng| D1[Panel chi tiết: nội dung, biến thể ≤ 10,<br/>dễ bắt nhầm, khớp không dấu, bật/tắt, mẫu âm ≤ 20]
    D1 -->|sửa| D2[Lưu ngay khi rời ô / Enter — dấu ✓ Đã lưu]
    D1 -->|bật khớp không dấu| D3[Banner cảnh báo tăng bắt nhầm]
    D1 -->|xoá mẫu âm| D4[Xoá hẳn mẫu]
    Q -->|Space / công tắc| T1[Bật/tắt mục — mục tắt không dùng khi quét]
    Q -->|Del / menu| X1[Xoá mục + snackbar Hoàn tác 8 s]
    X1 -->|hết 8 s| X2[Xoá hẳn mục và mẫu âm]
    X1 -->|Hoàn tác / Ctrl+Z| X3[Khôi phục]
    Q -->|Nhập…| I1[Chọn tệp] --> I2{Đọc được UTF-8?}
    I2 -->|không| I3[Báo lỗi, danh sách không đổi]
    I2 -->|có| I4[Gộp hoặc Thay thế] --> I5[Tổng kết: thêm N · trùng M · lỗi K kèm số dòng]
    Q -->|Xuất…| O1[Tệp UTF-8: nội dung, biến thể, cờ, không dấu, bật/tắt<br/>không kèm mẫu âm]
    Q -->|⋯ Khôi phục mặc định| R1[Hỏi: thêm lại mục mặc định còn thiếu / thay toàn bộ]
    D2 & T1 & X2 & I5 & R1 --> N[Áp dụng cho lần quét sau<br/>hoặc So khớp lại trong Duyệt từ tục]
```

## 3. Sơ đồ — duyệt gợi ý & dữ liệu đã học (F-065)
```mermaid
flowchart TD
    G0[(Ứng viên học từ F-054<br/>xem flow F-053 mục 4)] --> G1[Tab Dữ liệu đã học › Gợi ý chờ duyệt]
    G1 --> G2{Mỗi gợi ý}
    G2 -->|chữ trống, chưa nhận ra| G3[Bắt buộc nhập chữ — nút Thêm vô hiệu tới khi hợp lệ]
    G2 -->|chữ trùng mục có sẵn| G4[Chỉ đề xuất Thêm mẫu âm vào mục đó]
    G2 -->|sửa chữ nếu nhận dạng sai| G5
    G3 --> G5{Quyết định}
    G5 -->|Thêm mục mới Ctrl+Enter| H1[Mục nguồn ◆ Học được<br/>tuỳ chọn: dễ bắt nhầm, khớp không dấu, giữ mẫu âm]
    G5 -->|Thêm làm biến thể| H2[Chọn mục có sẵn → chữ thành biến thể, mẫu âm gắn vào mục]
    G5 -->|Để sau| H3[Giữ nguyên, tối đa 30 ngày]
    G5 -->|Bỏ qua| H4[Xoá gợi ý + mẫu âm; chữ vào danh sách Đã bỏ qua]
    G1 -->|chọn nhiều| B1[Thêm thành mục mới N / Bỏ qua N]
    H1 & H2 & B1 --> N2[Dùng ngay ở lần quét sau, không cần khởi động lại]
    Z0[Nút Xoá toàn bộ dữ liệu đã học…] --> Z1{Mục học được đã ở danh sách}
    Z1 -->|Giữ mục, chỉ xoá mẫu âm| Z2[Xoá gợi ý, bỏ qua, mọi mẫu âm]
    Z1 -->|Xoá cả mục| Z3[Xoá thêm các mục ◆ Học được]
    T0[Công tắc Tự học] -->|tắt| T2[Không ghi nhận mới; dữ liệu cũ và mục đã thêm giữ nguyên]
```
Không có đường nào thêm vào danh sách mà không qua bước duyệt (F-065 mục 3).

## 4. Bố cục
- **Desktop/tablet ngang (≥ 1024):** thanh tiêu đề (quay lại, Nhập, Xuất, ⋯) · 2 tab · cột danh sách co giãn + panel chi tiết 400 bên phải. Hàng 32 (Gọn) / 40 (Thoải mái).
- **Vừa (600–1023):** panel chi tiết 360 đẩy danh sách; ẩn cột "Không dấu" và "Mẫu âm" (hiện trong chi tiết).
- **Mobile (< 600):** trang toàn màn hình, segmented Danh sách | Đã học; chạm hàng → trang chi tiết; vuốt trái = Xoá; gợi ý hiển thị dạng thẻ như `mute-review.html` B2; Nhập/Xuất qua menu ⋯ (bảng chia sẻ / trình chọn tệp của hệ điều hành).

## 5. Phím tắt trong màn hình (desktop)
`Ctrl/⌘+F` tìm/thêm · `↑/↓` đi hàng · `Space` bật/tắt mục · `F2` sửa nội dung · `Del` xoá · `Ctrl/⌘+Z` hoàn tác xoá (khi snackbar còn) · `Ctrl/⌘+Enter` thêm gợi ý đang chọn thành mục mới · `Esc` về danh sách. Các phím một chữ không hoạt động khi đang gõ trong ô.

## 6. Trạng thái rỗng / đang tải / lỗi
| Chỗ | Rỗng | Đang tải | Lỗi / giới hạn |
|---|---|---|---|
| Danh sách | "Danh sách đang trống" + Thêm / Nhập / Khôi phục mặc định | Mở ≤ 1 s, không cần skeleton | Đủ 500 mục: ô thêm vô hiệu + banner; mục đủ 10 biến thể: ô thêm biến thể vô hiệu |
| Lọc/tìm | "Không có mục khớp 'xxx'. Enter để thêm." | — | — |
| Nhập tệp | — | ≤ 2 s cho 500 mục (không cần tiến độ) | Không đọc được / không phải UTF-8 → danh sách không đổi; dòng lỗi liệt kê số dòng |
| Gợi ý | "Chưa có gợi ý mới" | Gợi ý đang nhận dạng chữ ở nền: ô chữ hiện "Đang nhận dạng…" | Chưa nhận ra chữ → viền cam, bắt buộc nhập |
| Tự học tắt | "Tự học đang tắt" + nút Bật | — | — |
| Mẫu âm | "Chưa có mẫu phát âm" | — | ≥ 90% của 2000 mẫu: thẻ thống kê chuyển cam + "Xoá bớt mẫu" (không tự xoá mẫu của mục đã duyệt) |
