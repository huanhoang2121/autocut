# Luồng: Tốc độ clip (hằng số)
Mã liên quan: **F-009** (Must, M2, Ready) · F-008 (thời lượng tối thiểu) · F-014 (âm thanh) · F-051/F-055 (vùng co giãn theo) · F-005 (track phụ không chồng) · F-010 (tốc độ biến thiên, v2 — không vẽ)
Màn hình: `screens/m2-inspector.html` S1, P1 · `screens/clip-inspector.html` C2, B2 (đã sửa theo giới hạn 0,1x–100x)
Component: `SpeedControl`, `SpeedPresetGrid`, `FitDurationRow` (design-system 8.8)

> Ngày: 2026-12-24 · Người viết: Designer. Dựa trên đặc tả F-009 đã có.

## 1. Vị trí
| | Máy tính | Điện thoại |
|---|---|---|
| Nơi chỉnh | Panel phải › tab **Tốc độ** | Khay dưới › tab **Tốc độ** |
| Mở nhanh | `Shift`+`T` *(đề xuất, DQ-47)* · chuột phải clip › "Tốc độ…" | Chọn clip › thanh công cụ › **Tốc độ** |
| Có tab khi | Clip video hoặc âm thanh (track chính, Lớp, Âm) | Như máy tính |
| Không có tab khi | Ảnh, chữ, phụ đề — tab **ẩn** (DQ-17b) | Như máy tính |

## 2. Điều khiển (thứ tự từ trên xuống)
| Điều khiển | Giá trị | Mặc định | Hành vi |
|---|---|---|---|
| Giá trị nhanh (`SpeedPresetGrid`, 4 × 2) | 0,25x · 0,5x · 1x · 1,5x / 2x · 4x · 10x · 30x | 1x | Bấm = áp ngay |
| **Tốc độ** (ô số + nút − / ＋) | 0,1x – 100x; bước **0,1** tới 10x, bước **1** trên 10x | 1x | Gõ "2,5" hoặc "2.5"; Enter = áp. `Shift`+bấm = 10 bước. Đang ở số lẻ (12,346x) thì − / ＋ về bước gần nhất (12x / 13x) |
| Thanh trượt | Thang log: 0,1x ở 0%, 1x ở 33%, 10x ở 67%, 100x ở 100% | — | Hút nhẹ tại 1x; nhấp đúp = 1x. Khi kéo chỉ đổi số và dòng thời lượng; **thả tay mới áp** |
| **Vừa với thời lượng** (`FitDurationRow`) | Ô thời gian `mm:ss:ff` + nút "Áp dụng" | Thời lượng hiện tại | Tốc độ = nguồn đã trim / đích, làm tròn 0,001x. Hiện trước dưới ô: "→ 12,346x" |
| **Giữ cao độ giọng** | Bật / tắt | Bật | Clip không có tiếng: ẩn dòng này |
| Dòng thời lượng | "Dài 20,0 s → **10,0 s**" | — | Đổi theo khi đang kéo |

Chip trên nhãn clip khi khác 1x: "2x", "1,5x", "12,3x" (làm tròn 1 số lẻ; tooltip hiện đủ 3 số lẻ). Mỗi lần áp = 1 bước hoàn tác.

## 3. Sơ đồ
```mermaid
flowchart TD
    A[Chọn 1 clip video / âm thanh] --> B[Tab Tốc độ]
    B --> C{Cách đặt}
    C -->|Giá trị nhanh| D
    C -->|Gõ số, − / ＋, kéo rồi thả| D
    C -->|Vừa với thời lượng| C1[Tính tốc độ, làm tròn 0,001x] --> D
    D{Trong 0,1x–100x và<br/>clip còn ≥ 0,1 giây?}
    D -->|không| E[Kẹp về giá trị gần nhất hợp lệ<br/>+ báo lý do] --> F
    D -->|có| F{Clip nằm ở track nào?}
    F -->|Chính| G[Clip sau dồn theo]
    F -->|Lớp / Âm| H{Dài ra có đè clip sau?}
    H -->|không| I
    H -->|có| H1[Chuyển clip sang track trống gần nhất<br/>+ báo]
    G --> I[Xong · 1 bước hoàn tác<br/>vùng tắt tiếng / vùng nhạc co giãn theo]
    H1 --> I
```

## 4. Trạng thái
| Tình huống | Hiển thị |
|---|---|
| Không chọn clip | Panel phải ẩn; `Shift`+`T` chỉ báo "Chọn một clip video hoặc âm thanh để đổi tốc độ" |
| Tốc độ cao làm clip < 0,1 giây | Kẹp (làm tròn **xuống** theo bước), snackbar "Tối đa 8,4x để clip còn ≥ 0,1 giây" |
| Gõ ngoài khoảng | Kẹp, viền ô `warning` 1 s, dòng dưới ô "Tốc độ từ 0,1x đến 100x" |
| Thời lượng đích ngoài khả năng | Nút "Áp dụng" vô hiệu, dòng dưới "Clip này đặt được từ 00:00:06 đến 03:20:00" (tính theo clip) |
| Ngoài 0,5x–2x và clip có tiếng | Dòng phụ dưới Giữ cao độ: "Ngoài 0,5x–2x âm thanh có thể méo" (`text3`, không phải lỗi) |
| Chậm hơn 1x, nguồn không đủ khung hình | "Nguồn 30 fps: chạy chậm sẽ lặp khung hình" (`text3`) |
| Clip track phụ phải đổi track | "Clip dài ra nên đã chuyển sang Âm 2 · Hoàn tác" |
| Có nhạc thay thế gắn với vùng nhạc của clip | Chip ⇄ đổi cam "lệch vùng" như luồng F-055 |
| Media đang thiếu | Tab vẫn chỉnh được; preview hiện khung báo thiếu tệp như F-001 |
| **Nhiều clip** | Tab hiện chữ mờ, nội dung "Chọn 1 clip để đổi tốc độ" — chờ Q-F009-1. Nếu chủ dự án đồng ý (Q-F009-1): lưới, ô số, thanh trượt áp cho mọi clip có tiếng/hình, giá trị khác nhau hiện "—", 1 bước hoàn tác; riêng "Vừa với thời lượng" ẩn |

## 5. Phím
`Shift`+`T` mở tab và đưa con trỏ vào ô Tốc độ *(đề xuất)* · trong ô: `↑`/`↓` ±1 bước, `Shift`+`↑`/`↓` ±10 bước, `Enter` áp, `Esc` trả số cũ.

## 6. Điện thoại
Khay cao như tab Hình, preview không bị che. Thấy ngay: lưới 4 × 2 (ô cao 44 pt), hàng − / số / ＋. Cuộn hoặc vuốt lên: thanh trượt, Giữ cao độ giọng, Vừa với thời lượng, dòng thời lượng. Bàn phím số mở thì khay tự nâng, vẫn thấy ô đang gõ.

## 7. Giả định
1. Track phụ bị đè sau khi clip dài ra → chuyển track (suy từ quy tắc "không ghi đè" của F-005 mục 3; F-009 chưa nói) — DQ-48.
2. "8 nhịp nhạc" trong F-009 mục 1 cần F-070 (v2); M2 chỉ nhập thời lượng.
3. Phụ đề có co giãn theo hay không chờ Q-F009-2 (BA đề xuất có); không vẽ tuỳ chọn riêng.
