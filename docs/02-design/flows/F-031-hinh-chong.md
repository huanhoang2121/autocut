# Luồng: Hình chồng (clip hoặc ảnh khác trên track Lớp)
Mã liên quan: **F-031** (Should, M2, Ready) · F-013 (biến đổi — dùng chung) · F-005 (track Lớp, tối đa 10) · F-014, F-021, F-009 · **F-064** (nhiều vùng từ cùng clip — khác) · F-046 (v2)
Màn hình: `screens/m2-inspector.html` S8, P8, T1
Component: `TransformBox` (có sẵn) · `PositionPad`, `OverlayGroup` (mới, 8.8)

> Ngày: 2026-12-24 · Người viết: Designer. Theo đặc tả F-031 ngày 2026-12-24. Điểm BA còn chờ chốt: Q-F031-1 (mặc định), Q-F013-1 (độ đục), Q-F013-2 (bo góc, viền).

## 1. Khi nào dùng cái nào
| Muốn | Dùng |
|---|---|
| Chèn **tệp khác** lên trên: logo, ảnh minh hoạ, clip phụ | Hình chồng |
| Lấy **nhiều vùng của cùng một clip** (facecam trên, game dưới) | Bố cục F-064, `Ctrl`+`B` |

Khi lớp mới dùng cùng tệp và cùng thời điểm với clip track chính: vẫn cho, kèm dòng `info` "Muốn lấy nhiều vùng từ cùng clip? Dùng **Bố cục**".

## 2. Vị trí
| | Máy tính | Điện thoại |
|---|---|---|
| Thêm | Kéo media lên trên track chính (vạch thả "＋ Lớp mới") · chuột phải ô media › "Thêm làm lớp chồng" · `Shift`+`P` với media đang chọn trong kho *(đề xuất, DQ-47)* | Thanh công cụ dưới › **Lớp** › chọn từ media, Thư viện ảnh hoặc Tệp |
| Chỉnh | Panel phải › tab **Hình**: nhóm "Lớp chồng" ở đầu, rồi các mục F-013 | Khay › tab **Hình**; kéo, chụm, xoay ngay trên preview |

Tab của lớp: video = Hình · Âm thanh · Tốc độ; ảnh = Hình.

## 3. Điều khiển
| Điều khiển | Giá trị | Mặc định | Ghi chú |
|---|---|---|---|
| **Đặt nhanh** (`PositionPad` 3 × 3) | 4 góc, 4 cạnh, giữa | Góc phải trên | Cách mép 40 px ở canvas 1080p. Đặt theo khung bao của hình đã crop và xoay |
| **Cỡ** (Phóng của F-013) | 10–500% | 35% | Clip kéo từ track chính lên giữ cỡ và vị trí đang có |
| **Thứ tự lớp** | ↑ Lên một · ↓ Xuống một · ⤒ Trên cùng · ⤓ Dưới cùng, kèm "Lớp 2 / 3" | Mới thêm nằm trên cùng | Thời điểm không đổi; chữ luôn ở trên mọi lớp |
| **Độ đục** | 0–100%, bước 1 | 100% | Nằm chung ở tab Hình, có cả với clip track chính. Gọi là "Độ đục" để không nhầm với "Độ mờ" của nền |
| **Bo góc** (Should) | 0–200 px | 0 | Dùng lại điều khiển của F-064 |
| **Viền** (Should) | 0–20 px + màu | 0 | |
| **Phủ suốt video** (chỉ ảnh) | Nút | — | Đặt từ 0 tới cuối track chính. Không tự dài theo video |
| Vị trí X/Y, Xoay, Lật, Crop | như F-013 | — | |

Ảnh mới dài 3,0 s; video lấy toàn bộ độ dài. Tiếng của clip phụ giữ 100%, chỉnh ở tab Âm thanh. Mỗi lần thả tay = 1 bước hoàn tác.

## 4. Sơ đồ
```mermaid
flowchart TD
    A{Thêm lớp} -->|Kéo media lên trên track chính| B
    A -->|Chuột phải media / Shift+P| B
    A -->|Điện thoại: Lớp| B
    A -->|Kéo clip từ track chính lên| K[Giữ cỡ và vị trí<br/>track chính dồn lại] --> D
    B{Còn chỗ trên track Lớp?}
    B -->|có| C
    B -->|không, dưới 10 track| B1[Tạo track mới trên cùng] --> C
    B -->|đủ 10 track| B2[Báo, không thêm]
    C[Góc phải trên, cỡ 35%<br/>được chọn, mở tab Hình]
    C --> D[Đặt nhanh / kéo trên preview / chỉnh số]
    D --> E{Ra ngoài khung?}
    E -->|có| E1[Chip ◩ Ngoài khung] --> F
    E -->|không| F[Xong]
```

## 5. Trạng thái
| Tình huống | Hiển thị |
|---|---|
| Kho media trống | "Chưa có media. Nhập ảnh hoặc video để chồng lên." + "Nhập tệp" |
| Chọn tệp chỉ có tiếng | "Tệp này chỉ có âm thanh." + "Thêm vào track Âm" |
| Track chính rỗng | Vẫn thêm được; "Thêm clip vào track chính để xuất được video" |
| Đủ 10 track Lớp | "Đã đủ 10 lớp tại vị trí này." |
| Playhead ngoài khoảng của lớp | Khung chọn trên preview ẩn; panel có "Tới lớp này" |
| Lớp dài quá cuối video | Phần vượt vẽ sọc mờ; "Phần sau cuối video sẽ không được xuất" |
| Đã Phủ suốt video rồi video đổi độ dài | Chip `warning` "↦ lệch cuối video"; panel "Lớp hết trước video 12,0 giây" (hoặc dài hơn) + **Phủ suốt video** |
| Độ đục 0% | "Hình đang ẩn hẳn, tiếng vẫn phát" (chỉ clip có tiếng) |
| Tệp thiếu / lỗi | Lớp không vẽ; clip gạch chéo `danger` + "Liên kết lại…"; cảnh báo khi xuất |
| Quá 3 lớp video | Nhãn "Preview giảm chất lượng" của `PreviewStage`; tooltip "Video xuất vẫn đủ nét" |
| **Nhiều lớp** | Đặt nhanh, Cỡ, Độ đục, Bo góc, Viền áp cho tất cả ("—" khi khác nhau), 1 bước hoàn tác; X/Y, Xoay, Crop, Thứ tự: "Chọn 1 lớp để chỉnh". Lẫn clip track chính: chỉ còn Độ đục |

## 6. Phím & cử chỉ
| | |
|---|---|
| `Shift`+`P` | Thêm media đang chọn trong kho làm lớp tại playhead *(đề xuất)* |
| `Ctrl`+`]` / `[` | Lên một / xuống một — cùng nghĩa với chế độ Bố cục *(đề xuất dùng cả ở màn hình dựng, DQ-47)* |
| `Alt` khi kéo | Tắt hút |
| Nhấp / chạm trên preview | Chọn lớp trên cùng tại điểm đó; lớp bị che thì chọn trên timeline |
| Điện thoại | 1 ngón di chuyển, chụm đổi cỡ, 2 ngón xoay; rung nhẹ khi hút |

Menu chuột phải clip Lớp thêm: Đặt vào góc ▸ · Lên một · Xuống một · Trên cùng · Dưới cùng · Phủ suốt video · Chuyển xuống track chính.

## 7. Điện thoại
Khay thấy ngay: `PositionPad` (ô 44 pt) bên trái; bên phải thanh Cỡ, thanh Độ đục, nút "Phủ suốt video". Cuộn: thứ tự lớp, bo góc, viền, xoay, lật, crop, số chính xác.
