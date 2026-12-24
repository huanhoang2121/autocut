# Luồng: Nền canvas (màu, mờ, ảnh)
Mã liên quan: **F-004** (Should, M2, Ready) · F-003 (vừa/lấp khung) · F-064 (bố cục nhiều vùng, preset mang nền) · F-074 (mẫu highlight nền đen)
Màn hình: `screens/m2-inspector.html` S2, P2
Component: `CanvasBackgroundPanel` (mới, 8.8) · `ColorSwatchRow`, `AcSegmented`, `AcSlider` (có sẵn)

> Ngày: 2026-12-24 · Người viết: Designer. Theo đặc tả F-004 ngày 2026-12-24. Điểm BA còn chờ chốt: hai cấp nền (Q-F004-1), độ mờ mặc định 40 px (Q-F004-2).

## 1. Vị trí
Mở bằng một trang con trong panel phải (giống bộ chọn font). Đầu trang luôn có thanh **Áp cho** để biết đang sửa cấp nào.

| Lối vào | Mở với "Áp cho" | Điện thoại |
|---|---|---|
| Chip khung hình trên thanh tiêu đề ("9:16 · 1080×1920 · 30 fps ▾") › **Nền canvas…** — dùng được khi không chọn gì | Cả dự án | Thanh công cụ dưới › **Nền** (không chọn clip) |
| Tab Hình của clip track chính › hàng "Nền" (ô mẫu nhỏ + "Đổi…") | Clip này | Tab Hình › hàng như vậy, hoặc **Nền** khi đang chọn clip |
| Chế độ Bố cục F-064 › hàng "Nền canvas" | Clip này | Thanh dưới › Nền (có sẵn) |

Clip trên track Lớp và chữ không có hàng Nền. Thoát: "‹ Nền canvas" hoặc `Esc`. Mở khi không chọn clip thì panel phải hiện ra, đóng thì ẩn lại.

## 2. Điều khiển
| Nhóm | Điều khiển | Giá trị | Mặc định |
|---|---|---|---|
| Áp cho | `AcSegmented` **Clip này · Cả dự án** (chọn nhiều: "3 clip · Cả dự án") | — | theo lối vào |
| Kiểu | `AcSegmented` **Màu · Mờ · Ảnh** | — | Màu |
| Màu | ≥ 20 ô màu như F-015 (panel hiện 2 hàng 10) + ô HEX | `#RRGGBB`, không trong suốt | `#000000` |
| Mờ | **Độ mờ** (thanh trượt + ô số) | 5–100 px, bước 1 | 40 px |
| Ảnh | Ô ảnh đang dùng + "Đổi ảnh…" (kho media hoặc nhập tệp JPG, PNG, HEIC, WebP) | luôn phủ kín, căn giữa | trống |
| Chân trang, cấp Clip | **Dùng nền dự án** (bỏ nền riêng) · **Áp cho mọi clip** | — | — |
| Chân trang, cấp Dự án | **Áp cho mọi clip** — kèm dòng "Đang có 2 clip dùng nền riêng" khi có | — | — |

- "Áp cho mọi clip" đổi nền dự án **và** xoá mọi nền riêng: 1 bước hoàn tác, snackbar "Đã áp nền cho mọi clip · Hoàn tác". Không hỏi lại.
- Nền Mờ lấy toàn khung gốc của clip track chính, không theo crop hay bố cục vùng. Dòng phụ: "Lấy từ toàn khung hình gốc của clip."
- Không có làm tối nền, chuyển màu hay video làm nền ở MVP.
- Mỗi lần đổi kiểu, màu, ảnh, cấp = 1 bước hoàn tác; thanh Độ mờ = 1 bước khi thả tay.

## 3. Sơ đồ
```mermaid
flowchart TD
    A{Lối vào} -->|Chip khung hình / Nền khi không chọn clip| B1[Áp cho: Cả dự án]
    A -->|Tab Hình / Bố cục / Nền khi chọn clip| B2[Áp cho: Clip này]
    B1 --> C{Kiểu}
    B2 --> C
    C -->|Màu| D[Ô màu / HEX]
    C -->|Mờ| E[Độ mờ 5–100 px]
    C -->|Ảnh| F{Đã có ảnh?}
    F -->|chưa| F1[Chọn từ kho media / nhập tệp] --> G[Phủ kín, căn giữa]
    F -->|có| G
    D --> Z[Preview đổi ngay]
    E --> Z
    G --> Z
    Z --> Y{Muốn mọi clip giống nhau?}
    Y -->|có| Y1[Áp cho mọi clip<br/>xoá nền riêng · 1 bước hoàn tác]
    Y -->|không| X[Xong]
```

## 4. Trạng thái
| Tình huống | Hiển thị |
|---|---|
| Dự án chưa có clip | Chỉ có cấp Cả dự án. Kiểu Mờ: "Thêm clip vào track chính để thấy nền mờ" |
| Clip chưa có nền riêng | Trang hiện giá trị nền dự án + dòng "Đang dùng nền dự án". Chỉnh bất kỳ giá trị nào = tạo nền riêng; "Dùng nền dự án" vô hiệu cho tới lúc đó |
| Clip có nền riêng | Hàng Nền ở tab Hình ghi "Riêng: Mờ 40 px" |
| Chưa chọn ảnh | Ô nét đứt "Chọn ảnh nền" + "Chọn từ media" / "Nhập ảnh…"; nền cũ giữ nguyên |
| Ảnh đang giải mã | Ô xương, nền cũ giữ nguyên |
| Ảnh hỏng hoặc quá 8000 × 8000 | Câu lỗi F-002 dưới ô ảnh, nền cũ giữ nguyên |
| Ảnh nền mất tệp | Nền đen; ô ảnh gạch chéo "Không tìm thấy ảnh nền" + "Liên kết lại…"; `PreflightItem` cảnh báo "Ảnh nền bị thiếu — sẽ xuất nền đen", không chặn |
| Clip mất tệp khi dùng nền Mờ | Nền đen tại đoạn đó, cùng thông báo thiếu tệp của clip |
| Clip lấp kín khung | Dòng `info` "Clip này lấp kín khung nên chưa thấy nền." |
| Áp preset bố cục có ảnh nền bị thiếu | "Preset thiếu ảnh nền: ten-anh.png. Đang dùng nền đen." |
| ✦ Autocut highlight khi nền dự án không phải đen | Clip được đặt nền riêng `#000000` để đúng mẫu, nền dự án giữ nguyên *(giả định, DQ-50)* |
| **Nhiều clip track chính** | "3 clip"; giá trị khác nhau: không ô nào được chọn, số hiện "—". Chỉnh = đặt nền riêng cho cả 3, 1 bước hoàn tác. Lẫn clip Lớp/chữ: "Áp cho 2 clip track chính" |

## 5. Phím & cử chỉ
Không thêm phím. `Esc` thoát trang; `←`/`→` đổi mục khi thanh chọn có focus. Kéo ảnh từ kho media thả vào ô ảnh nền = chọn ảnh đó.

## 6. Điện thoại
Khay "Nền canvas". Thấy ngay: Áp cho (44 pt), Màu · Mờ · Ảnh (44 pt), và điều khiển của kiểu đang chọn (hàng ô màu cuộn ngang 30 pt, vùng chạm 44; hoặc thanh Độ mờ; hoặc ô ảnh). Cuộn: Dùng nền dự án, Áp cho mọi clip. Ảnh chọn từ Thư viện ảnh hoặc Tệp; quyền một phần thì có dòng "Chỉ thấy ảnh bạn đã cho phép" + "Chọn thêm…".
