# Luồng: Thu âm giọng đọc trong app
Mã liên quan: **F-020** (Must, M2, Ready) · F-018 (vai trò âm thanh) · F-014, F-021 (chỉnh sau khi thu) · F-005 (track Âm) · F-053/F-036 (có quét giọng) · F-073
Màn hình: `screens/m2-inspector.html` S6, P6
Component: `VoiceoverPanel`, `LevelMeter`, `RecordButton` (mới, 8.8)

> Ngày: 2026-12-24 · Người viết: Designer. Theo đặc tả F-020 ngày 2026-12-24. Điểm BA còn chờ chốt: Q-F020-1 (tắt tiếng dự án), Q-F020-3 (đếm 3 giây, tối đa 60 phút).

## 1. Vị trí
| | Máy tính | Điện thoại |
|---|---|---|
| Mở | Nút **● Thu âm** trên thanh công cụ timeline · `Shift`+`V` *(đề xuất, DQ-47)* | Thanh công cụ dưới › **Thu âm** |
| Nơi hiện | Trang con trong panel phải 320 ("‹ Thu âm"); preview vẫn thấy để đọc theo hình | Khay dưới; preview và timeline vẫn thấy |
| Kết quả | Clip trên track Âm trống gần nhất, tên "Thu âm 1", "Thu âm 2"…, vai trò **● Giọng**, âm lượng 100%, fade 0 | Như máy tính |

Micro chỉ mở khi trang này mở; đóng trang là ngừng.

## 2. Điều khiển
| Điều khiển | Giá trị | Mặc định | Ghi chú |
|---|---|---|---|
| **Micro** (`AcSelect`) | Danh sách thiết bị + "Theo hệ thống" | Theo hệ thống | iPhone: ưu tiên micro của máy, chọn được micro khác đang nối |
| Thanh mức (`LevelMeter`) | −60…0 dBFS | — | Chạy ngay khi mở trang. Đỉnh ≥ −1 dBFS: đoạn cuối đỏ + chữ "Quá to", giữ ≥ 1 giây. Bình thường: "Mức vừa" |
| **Đếm ngược 3 giây** | Bật / tắt | Bật | Số lớn trên preview |
| **Nghe tiếng dự án (dùng tai nghe)** | Bật / tắt | Tắt | Tắt = loa im khi thu, để micro không thu lại tiếng video. Nhớ lựa chọn |
| **● Thu** / **■ Dừng** | 0,5 giây – 60 phút mỗi lần | — | Bắt đầu đúng tại playhead |

## 3. Sơ đồ
```mermaid
flowchart TD
    A[Mở Thu âm] --> B{Quyền micro}
    B -->|chưa hỏi| B1[Hệ điều hành hỏi] --> B
    B -->|bị từ chối| B2[Hướng dẫn + Mở cài đặt]
    B -->|có| C{Có micro, còn track âm, còn ≥ 200 MB?}
    C -->|không| C1[Nói rõ lý do trước khi thu]
    C -->|có| D[Thử giọng: thanh mức chạy]
    D -->|● / Shift+V| E[Đếm 3 giây · Esc huỷ]
    E --> F[Đang thu: preview chạy từ playhead<br/>clip dài dần trên track Âm · khoá sửa, tua, đổi micro]
    F -->|■ / Space / Shift+V| G
    F -->|đủ 60 phút, mất micro, đầy bộ nhớ,<br/>cuộc gọi, khoá máy, rời app| G1[Tự dừng, giữ phần đã thu + lý do] --> G
    G[Đã thu · 1 bước hoàn tác]
    G -->|Bỏ và thu lại| R[Xoá bản vừa thu, playhead về chỗ bắt đầu] --> D
    G -->|● Thu lần nữa| E
    G -->|Xong| H[Clip được chọn, tab Âm thanh]
```

"Bỏ và thu lại" thay bản vừa thu. "Thu lần nữa" giữ cả hai bản (bản mới nằm ở track khác).

## 4. Khi đang thu
- Viền `danger` 2 px quanh preview + chip "● Đang thu 00:12,4". Chấm không nháy khi bật giảm chuyển động.
- Bấm vào timeline: "Đang thu. Bấm Dừng trước." Màn hình điện thoại không tự khoá.
- Qua cuối video: vẫn thu, preview đứng ở khung cuối, dòng `warning` "Đã qua cuối video. Phần này sẽ không được xuất."

## 5. Trạng thái
| Tình huống | Hiển thị |
|---|---|
| Bị từ chối quyền | "Micro đang bị chặn." + đường dẫn theo máy: Windows "Cài đặt › Quyền riêng tư › Micro"; macOS "Cài đặt hệ thống › Quyền riêng tư & Bảo mật › Micrô"; iPhone "Cài đặt › Autocut › Micrô" + "Mở cài đặt". Phần còn lại của app dùng bình thường |
| Không có micro | Nút Thu vô hiệu, "Không tìm thấy micro. Cắm micro để bắt đầu." Cắm vào là dùng được ngay |
| App khác giữ micro | "Micro đang được ứng dụng khác sử dụng." + "Thử lại" |
| Đủ 10 track âm | Nút Thu vô hiệu, "Đã đủ 10 track âm thanh tại vị trí này." |
| Còn dưới 200 MB | Banner `warning` "Máy còn 180 MB, thu được khoảng 30 phút." Vẫn thu được |
| Đầy bộ nhớ giữa chừng | "Đã dừng vì máy hết dung lượng. Đã giữ phần đã thu." |
| Rút micro giữa chừng | "Micro bị ngắt lúc 00:12. Đã giữ phần đã thu." Không tự đổi micro |
| Cuộc gọi, trợ lý giọng nói, khoá máy, chuyển app (iPhone) | "Đã dừng thu vì app bị ngắt. Đã giữ phần đã thu." Không tự thu tiếp |
| Tai nghe Bluetooth | Dòng `info` "Tai nghe Bluetooth có thể làm tiếng bị trễ hoặc kém nét. Lệch thì kéo clip cho khớp." |
| Bản thu im lặng | "Bản thu gần như không có tiếng. Kiểm tra micro." Vẫn giữ clip |
| Dưới 0,5 giây | "Đoạn thu quá ngắn nên đã bỏ." |
| Đủ 60 phút | "Đã dừng ở 60 phút. Bấm Thu để thu tiếp." |
| App tắt đột ngột | Mở lại dự án: "Đã khôi phục bản thu chưa lưu (04:55)." + "Thêm vào timeline" / "Bỏ" |
| Dự án chưa có clip | Vẫn thu được; "Thêm video vào track chính để xuất được" |
| Đang chọn nhiều clip | Không ảnh hưởng: thu tại playhead, giữ lựa chọn cho tới khi thu xong |
| Trợ lý AI (F-075) yêu cầu thu | Không có giao diện; lệnh trả "không cho phép" (Q-F020-2) |

## 6. Phím (khi trang Thu âm mở)
`Shift`+`V` thu/dừng · `Space` đang thu = dừng, chưa thu vẫn là phát/dừng · `Esc`: đang đếm = huỷ, đang thu = dừng và giữ, còn lại = đóng trang · `Enter` sau khi thu = Xong.

## 7. Điện thoại
Khay thấy ngay: thanh mức, nút thu tròn 64 pt ở giữa, hai nút ≥ 44 pt hai bên (Đếm 3 giây, Nghe tiếng dự án). Đang thu chỉ còn đồng hồ, thanh mức và nút Dừng. Thu xong: Nghe lại · Bỏ và thu lại · **Xong**.
