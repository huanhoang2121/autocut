# Luồng: Trình sửa thumbnail thủ công
Mã liên quan: **F-066** (Should, M3 — Q-23 còn mở). Dùng lại F-013 (biến đổi, crop), F-015 (thuộc tính chữ), F-004 (kiểu nền), F-006 (undo), F-052 + F-036 mục 7 (che từ cấm), F-062 (video tải từ link), danh sách creator chung với F-064.
Chỗ chừa cho **F-067 / F-068 / F-069** (v2): chỉ hiển thị mờ "Sắp có", không có hành vi.
> *Đợt 3 (Q-29 đã chốt 2026-12-05):* chữ thumbnail do người dùng tự viết. F-068 chỉ **trích** câu (bản gốc + bản rút gọn chỉ bỏ bớt từ), không có bản viết lại. Chữ trích (F-068/F-069, v2) mang nhãn cam **"✎ Cần viết lại"** trên ô phương án, hàng lớp chữ và banner tab Chữ; chọn câu trích → con trỏ đặt sẵn trong ô Nội dung; nhãn mất khi người dùng sửa chữ; xuất ảnh khi còn nhãn chỉ nhắc, không chặn. Mockup: `screens/thumbnail.html` C9.
Màn hình: `screens/thumbnail.html`

> Phong cách, font, màu, bố cục mẫu theo creator: **chờ skill thumbnail của chủ dự án (Q-04)**. Kích thước ô mẫu dưới đây là khung trung tính do Designer chốt (F-066 mục 7 giao), BA cập nhật khi có skill.

## 1. Sơ đồ
```mermaid
flowchart TD
    E0{Điểm vào} -->|Màn hình dựng: nút Thumbnail trên thanh tiêu đề| B0
    E0 -->|Kho media: chuột phải video → Làm thumbnail| M1{Video đã thuộc dự án đang mở?}
    E0 -->|Hàng đợi tải F-062: mục xong → Làm thumbnail| M1
    M1 -->|có| M2[Hỏi: dùng dự án đang mở / tạo dự án mới]
    M1 -->|không| M3[Tạo dự án mới chứa video, tỉ lệ theo video]
    M2 --> B0
    M3 --> B0
    B0{Bộ thumbnail của dự án đã có?} -->|chưa| B1[Trạng thái rỗng: Chọn mẫu / Bắt đầu trống]
    B0 -->|có| B2[Mở phương án ★ đã chọn, hoặc gần nhất]
    B1 --> T1[Áp mẫu: ô ảnh/ô chữ là chỗ trống]
    B2 --> W
    T1 --> W[Sửa phương án]
    W --> F1[Thanh Lấy khung hình: tua dải khung của dự án<br/>±1 khung / ±1 giây · Khung gốc hoặc Khung đã dựng]
    F1 -->|Thêm làm lớp ảnh| F2[Lớp ảnh mới tại playhead thanh này<br/>vào ô ảnh đang trống nếu có]
    F1 -->|Đổi khung cho lớp ảnh đang chọn| F3[Giữ vị trí, kích thước, crop]
    W --> L1[Lớp chữ: gõ câu, font, viền, bóng, nền, tô màu một phần]
    L1 --> L2{Khớp từ cấm?}
    L2 -->|có| L3[Gạch chấm cam + Che thành piu / Bỏ qua — không chặn]
    W --> L4[Logo / ảnh / hình khối · kéo, phóng, xoay, thứ tự, khoá, ẩn]
    W --> V1{Thêm phương án?}
    V1 -->|Nhân bản Ctrl+D / Từ mẫu / Trống| W
    W --> C1[So sánh: 2–6 phương án ở 168 px / 360 px / cỡ thật]
    C1 --> C2[Chọn ★ phương án]
    W --> S1[Lưu thành mẫu: tên + creator + giữ cố định logo/chữ]
    C2 --> X1[Xuất ảnh: chọn phương án, JPG/PNG, chất lượng, thư mục]
    W --> X1
    X1 --> X2{Kiểm tra}
    X2 -->|ô chưa điền / ảnh có thể vỡ| X3[Cảnh báo trong hộp thoại, vẫn cho xuất]
    X2 --> X4{JPG > giới hạn?}
    X4 -->|có| X5[Tự giảm chất lượng, không dưới 70 → báo chất lượng thực tế]
    X5 -->|vẫn vượt| X6[Báo + gợi ý; nút Vẫn lưu nếu đồng ý]
    X4 -->|không| X7[Lưu tệp: tên dự án_thumb_tên phương án; không ghi đè]
    X5 --> X7
```

## 2. Bố cục
- **Desktop (≥ 1024):** thanh tiêu đề 44 (quay lại, kích thước canvas, undo/redo, So sánh, Xuất) · hàng giữa: panel trái 280 (Phương án ≤ 12, Mẫu bố cục theo creator, khối "Gợi ý tự động · Sắp có") · vùng làm việc (thanh công cụ canvas 36 + canvas ở 62% cho 1280×720) · panel phải 300 (danh sách lớp ≤ 20 + tab Chữ / Biến đổi / Thứ tự) · thanh Lấy khung hình 196 ở đáy (điều khiển, thước, dải khung hình, chỗ chừa mốc gợi ý F-067).
- **Vừa (600–1023):** panel trái thành ngăn kéo; thanh Lấy khung hình còn 1 dòng điều khiển + dải khung.
- **Mobile (< 600):** canvas trên cùng rộng hết màn hình; dải chip phương án; thanh công cụ đáy Khung · Chữ · Logo · Hình · Mẫu · Lớp (cuộn: Nền, So sánh); mỗi nút mở sheet nửa màn hình, đỉnh sheet không vượt đáy canvas. So sánh: danh sách dọc ở 168/360 px; Xuất lưu vào Thư viện ảnh.

## 3. Kích thước ô mẫu (Designer chốt, chờ skill)
| Mẫu | Canvas | Ô ảnh | Ô chữ | Khác |
|---|---|---|---|---|
| (a) Người nói lớn một bên | 1280×720 | x 0, y 0, 768×720 (60%), bên trái | x 800, y 160, 440×400, căn giữa, 3 dòng | Nền cột chữ: hình khối màu đơn; logo góc trên-phải x 1112, y 32, cao 56 |
| (b) Ảnh toàn khung + dải chữ | 1280×720 | 1280×720 lấp đầy | x 48, y 540, 1184×150, căn giữa | Dải nền x 0, y 520, 1280×200, đục 90%; logo góc trên-trái x 32, y 32 |
| (c) Hai khoảnh khắc | 1280×720 | A: x 0, y 0, 640×520 · B: x 640, y 0, 640×520 | x 48, y 545, 1184×150 | Dải nền y 520 cao 200; logo trên-phải |
| 9:16 — Ảnh trên, chữ dưới | 1080×1920 | x 0, y 0, 1080×1200 | x 60, y 1260, 960×500 | Logo trên-phải x 900, y 48 |
| 1:1 — Toàn khung + dải | 1080×1080 | 1080×1080 | x 48, y 820, 984×200 | Dải nền y 800 cao 280 |

Ô ảnh: ảnh **lấp đầy ô**, giữ tỉ lệ, phần thừa cắt, chỉnh lại bằng crop. Chữ mặc định trong mẫu trung tính: Be Vietnam Pro 800, vàng `#FFE14D`, viền đen 12 px (trên canvas 1280×720), chữ hoa.

## 4. Phím tắt (desktop, khi trình sửa có focus)
Dùng lại bộ phím chế độ Bố cục đã duyệt: mũi tên dịch lớp 1 px (`Shift` 10 px) · `Tab`/`Shift+Tab` lớp kế/trước · `Ctrl/⌘+D` nhân bản (lớp đang chọn; khi focus ở danh sách phương án = nhân bản phương án) · `Del` xoá · `H` ẩn/hiện · `Ctrl/⌘+]`/`[` lên/xuống · `Alt` khi kéo = tạm tắt hút · `Ctrl/⌘+Z` / `Ctrl/⌘+Shift+Z` undo/redo riêng của trình sửa · `Ctrl/⌘+E` mở Xuất ảnh · `F2` đổi tên phương án · `Esc` bỏ chọn lớp / thoát sửa chữ. Khi focus ở thanh Lấy khung hình: `←/→` ±1 khung, `Shift+←/→` ±1 giây, `Enter` = Thêm làm lớp ảnh.

## 5. Trạng thái rỗng / đang tải / lỗi
| Chỗ | Rỗng | Đang tải | Lỗi / giới hạn |
|---|---|---|---|
| Bộ thumbnail | "Chưa có phương án nào" + Chọn mẫu / Bắt đầu trống | — | Đủ 12 phương án: nút ＋ vô hiệu + tooltip |
| Ô mẫu | Ô nét đứt "Chọn khung hình" / "Nhập câu chữ" | — | Xuất khi còn ô trống: cảnh báo, vẫn xuất |
| Lấy khung | — | Lớp ảnh hiện skeleton tại chỗ (≤ 1 s 1080p, ≤ 2 s 4K) | Tệp nguồn mất: lớp giữ ảnh đã lưu, "Không đổi khung được"; ảnh phóng quá 2× nguồn: "Ảnh có thể bị vỡ" |
| Lớp | — | — | Đủ 20 lớp: chặn + báo; lớp ra ngoài canvas: viền cam nét đứt |
| Mẫu theo creator | "Chưa có mẫu cho {creator}. Lưu phương án hiện tại thành mẫu." | — | Tên trùng trong creator; nhập mẫu thiếu font → cảnh báo + thay Be Vietnam Pro |
| Xuất | — | Tiến độ trong hộp thoại khi nhiều phương án (lần lượt) | Vượt giới hạn dung lượng (mục 1); thiếu bộ nhớ: báo phương án lỗi, không tạo tệp hỏng |
| Gợi ý AI | Khối "✦ Gợi ý tự động · Sắp có · v2" (mờ, không bấm được) | — | — |
