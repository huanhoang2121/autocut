# Luồng: Fade vào / fade ra âm thanh
Mã liên quan: **F-021** (Should, M2, Ready) · F-014 (âm lượng) · F-018 (nhạc nền tự đặt fade) · F-055 (fade của vùng nhạc — khác) · F-008, F-009 · F-071 (M3)
Màn hình: `screens/m2-inspector.html` S3, P3, T1
Component: `FadeRow`, `FadeHandle` (mới, 8.8)

> Ngày: 2026-12-24 · Người viết: Designer. Theo đặc tả F-021 ngày 2026-12-24.

## 1. Phân biệt với fade khác
| | Fade clip (tài liệu này) | Fade vùng nhạc (F-055) |
|---|---|---|
| Tác động | Đầu và cuối **clip** | Hai mép của **vùng** trong clip |
| Chỗ chỉnh | Tab Âm thanh + tay nắm trên clip | Panel Vùng nhạc |
| Hình trên timeline | Đường dốc từ góc clip, sóng âm thấp dần theo | Tam giác vàng ngoài mép vùng |

## 2. Vị trí
- **Máy tính:** panel phải › tab **Âm thanh** › nhóm "Fade", ngay dưới Tắt tiếng. Thêm 2 tay nắm trên clip khi clip đang chọn hoặc rê chuột.
- **Điện thoại:** khay dưới › tab **Âm thanh** › nhóm "Fade". Chạm nút **⌓ Kéo trên clip** thì tay nắm trim của clip đang chọn đổi thành tay nắm fade (vùng chạm 44 pt); chạm lại, đóng khay hoặc bỏ chọn là về trim. Nhờ vậy hai loại tay nắm không chồng nhau. Clip hẹp hơn 96 pt: nút vô hiệu "Phóng to timeline để kéo".
- Có với clip âm thanh và clip video có tiếng (track chính, Lớp). Video không tiếng hoặc đã tách tiếng, ảnh, chữ: không có.

## 3. Điều khiển
| Điều khiển | Giá trị | Mặc định | Ghi chú |
|---|---|---|---|
| **Fade vào** (thanh trượt + ô số) | 0–10,00 s, bước 0,05 s | 0 (nhạc thêm bằng F-018: 0,6) | Nhấp đúp = 0 |
| **Fade ra** | 0–10,00 s, bước 0,05 s | 0 (nhạc: 3,5 hoặc 1,0) | |
| Giá trị nhanh | "Vào 0,6 s" · "Ra 3,5 s" | — | Hai chip riêng, có ở mọi clip có tiếng |
| Tay nắm trên clip (máy tính) | Kéo ngang, hút theo khung hình | — | Tròn 8 px, vùng bắt 16 px, ở mép trên phần sóng âm, luôn cách mép clip ≥ 10 px; phần dưới của mép vẫn là trim |

Thanh trượt chia theo căn bậc hai để đoạn 0–1 s dễ chỉnh. Nhãn nổi khi kéo: "Vào 0,60 s". Thả tay = 1 bước hoàn tác.

## 4. Sơ đồ
```mermaid
flowchart TD
    A[Chọn clip có tiếng] --> B{Cách đặt}
    B -->|Thanh trượt, ô số, chip nhanh| D
    B -->|Kéo tay nắm trên clip| D
    D{Vào + ra ≤ độ dài clip?}
    D -->|có| E[Áp · 1 bước hoàn tác]
    D -->|không| F[Giới hạn phần vừa chỉnh + báo] --> E
```

## 5. Khi clip thay đổi
| Thao tác | Fade |
|---|---|
| Cắt đôi | Phần đầu giữ fade vào, phần sau giữ fade ra; chỗ cắt = 0 |
| Clip ngắn lại tới mức không đủ chỗ | Hai fade **co cùng tỉ lệ**, số đã đặt vẫn giữ. Panel: ô số vẫn "3,5 s", dòng phụ "Đang chạy 1,75 s vì clip ngắn". Kéo dài lại thì về như cũ |
| Đổi tốc độ | Giữ số giây |
| Nhân bản / Tách âm thanh | Mang theo / chuyển sang clip âm mới |

Đường vẽ trên clip luôn theo fade **đang chạy**, không theo số đã đặt.

## 6. Trạng thái
| Tình huống | Hiển thị |
|---|---|
| Đặt quá chỗ còn lại | "Đã giới hạn fade ra còn 2,00 giây" |
| Clip đang tắt tiếng | Vẫn chỉnh được; dòng phụ "Clip đang tắt tiếng" |
| Hai clip liền nhau đều có fade | Dòng phụ "Tiếng về 0 ở chỗ nối hai clip" |
| Nhạc dài quá cuối video | "Fade ra nằm sau cuối video nên không nghe thấy" + **Khớp cuối video** (F-018) |
| **Nhiều clip** | Khác nhau hiện "—". Chỉnh = áp cho mọi clip có tiếng, giới hạn riêng từng clip, 1 bước hoàn tác: "Đã đặt fade cho 5 clip · bỏ qua 1 clip không có tiếng · Hoàn tác" |

## 7. Phím
Không thêm phím. Trong ô số: `↑`/`↓` ±0,05 s, `Shift` ±0,5 s. Khi kéo tay nắm, giữ `Alt` = tắt hút.
