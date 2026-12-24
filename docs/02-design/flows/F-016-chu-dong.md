# Luồng: Chữ động (vào / ra)
Mã liên quan: **F-016** (Should, M2, Ready) · F-015 (chữ) · F-074 4a (tiêu đề highlight đứng yên) · F-036 (phụ đề — không có chữ động ở M2) · F-030 (v2)
Màn hình: `screens/m2-inspector.html` S7, P7, T1
Component: `MotionTile`, `TextMotionPanel` (mới, 8.8)

> Ngày: 2026-12-24 · Người viết: Designer. Theo đặc tả F-016 ngày 2026-12-24. **Designer xác nhận bảng ở quy tắc 1** (120 px, 80%→100%, 0,3 giây, Gõ chữ 1,0 giây): giữ nguyên. Danh sách kiểu còn chờ chủ dự án (Q-F016-1).

## 1. Vị trí
- **Máy tính:** panel phải khi chọn clip chữ › tab thứ ba **Chuyển động** (Chữ · Hình · Chuyển động).
- **Điện thoại:** khay dưới › tab **Chuyển động**.

## 2. Điều khiển
Thanh **Vào · Ra** ở đầu, nhãn kèm kiểu đang dùng ("Vào · Trượt lên"). Mỗi bên có kiểu và thông số riêng.

| Kiểu (`MotionTile`) | Vào | Ra | Thông số riêng |
|---|---|---|---|
| **Không** (mặc định) | Hiện ngay | Tắt ngay | — |
| **Mờ dần** | Rõ dần | Mờ dần | — |
| **Trượt** | Từ chỗ lệch 120 px đi vào vị trí | Rời vị trí đi 120 px | Hướng chữ **đi**: ↑ Lên (mặc định) · ↓ Xuống · ← Trái · → Phải |
| **Phóng to** | 80% → 100% | 100% → 80% | — |
| **Gõ chữ** | Hiện từng ký tự | Xoá dần từ cuối | — |

| Điều khiển chung | Giá trị | Mặc định |
|---|---|---|
| **Thời lượng** | 0,10–2,00 s, bước 0,05 | 0,30 s; Gõ chữ 1,00 s |
| **▶ Xem thử** | Phát đoạn vào hoặc ra rồi trả playhead về chỗ cũ | `P` *(mở rộng nghĩa phím nghe thử, DQ-47)* |
| **Áp chữ động cho mọi chữ trên track** | Nút, áp cả vào và ra, 1 bước hoàn tác | — |

Chữ, viền, bóng, nền đi cùng nhau. Với Gõ chữ, nền hiện đủ từ đầu và chữ không nhảy dòng.

## 3. Sơ đồ
```mermaid
flowchart TD
    A[Chọn clip chữ] --> B[Tab Chuyển động] --> C[Vào / Ra] --> D{Kiểu}
    D -->|máy tính: rê chuột| E[Preview diễn thử, chưa ghi] --> D
    D -->|nhấp / chạm| F[Áp · 1 bước hoàn tác · diễn thử 1 lần]
    F --> G[Chỉnh hướng, thời lượng]
    G --> H{Vào + ra ≤ clip?}
    H -->|không| I[Giới hạn phần đang chỉnh + báo] --> J
    H -->|có| J[Timeline vẽ dốc hai đầu clip chữ]
```

## 4. Trạng thái
| Tình huống | Hiển thị |
|---|---|
| Chưa đặt | Ô "Không" sáng ở cả hai bên; Thời lượng ẩn |
| Đặt quá chỗ | "Clip chữ dài 0,80 s. Đã giới hạn còn 0,50 s." |
| Trim clip ngắn lại | Hai đoạn co cùng tỉ lệ, số đã đặt vẫn giữ; dòng phụ "Đang chạy 0,20 s vì clip ngắn" |
| Cắt đôi | Phần đầu giữ vào, phần sau giữ ra; chỗ cắt không có chuyển động |
| Tiêu đề mẫu "Highlight vàng" | Mặc định Không + dòng `info` "Mẫu Highlight vàng đứng yên suốt clip." Vẫn đổi được cho clip này; Autocut lại thì về Không |
| Phụ đề | Không có tab |
| Kiểu từ bản app mới hơn | Chữ đứng yên; "Kiểu chuyển động này cần bản app mới hơn", dữ liệu giữ nguyên |
| Sao chép kiểu chữ (F-015) | Không mang theo chuyển động (Q-F016-2) |
| **Nhiều clip chữ** | Tab áp cho tất cả, 1 bước hoàn tác; khác nhau: không ô nào sáng, Thời lượng "—"; giới hạn riêng từng clip. Lẫn loại khác: "Áp cho 3 clip chữ" |

`MotionTile` đứng yên khi hệ điều hành bật giảm chuyển động; chữ trong preview và video xuất không đổi.

## 5. Trên timeline
Clip chữ có dốc `text1` 25% ở hai đầu, rộng đúng thời lượng đang chạy, kèm glyph ▸ / ◂ khi dốc ≥ 14 px. Chỉ để xem; chỉnh trong panel (tránh nhầm với tay nắm trim trên track cao 28 px).

## 6. Phím
Trong lưới kiểu: phím mũi tên di chuyển và diễn thử, `Enter` chọn, `Esc` trả kiểu cũ. `P` xem thử *(đề xuất)*.

## 7. Điện thoại
Khay thấy ngay: Vào · Ra, hàng 5 ô kiểu (72 × 64 pt, cuộn ngang khi chật), thanh Thời lượng. Chạm ô = áp và diễn thử. Cuộn: Hướng, Áp cho mọi chữ trên track. Riêng khi chọn Trượt, hàng Hướng đứng ngay dưới hàng kiểu.
