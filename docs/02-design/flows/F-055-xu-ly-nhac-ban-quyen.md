# Luồng: Xử lý nhạc bản quyền — vùng nhạc, tách nhạc, thay nhạc
Mã liên quan: **F-055** (vùng nhạc + thay nhạc), **F-056** (tách nhạc khỏi giọng — Should, có điều kiện Q-15), **F-058** (Nhạc của tôi + trích từ clip). F-057, F-059 là v2: chỉ chừa chỗ (mờ, "Sắp có").
Màn hình: `screens/editor.html` (mục "Trạng thái & component": `MusicRegionInspector`, `MusicPicker`, `StemMixer`) · `screens/m2-inspector.html` S5, P5 (panel và khay Vùng nhạc đầy đủ, 2026-12-24)

## 1. Chọn cách xử lý
Câu hỏi quyết định mà giao diện giúp người dùng trả lời: **đoạn nhạc có lời nói quan trọng chồng lên không?**

```mermaid
flowchart TD
    Q0[Nghe thấy nhạc bản quyền] --> Q1{Có lời nói quan trọng<br/>trong đoạn đó?}
    Q1 -->|Không - mở đầu, chờ, chuyển cảnh| V[Vùng nhạc F-055<br/>tắt hẳn / giảm cả đoạn]
    Q1 -->|Có| T[Tách nhạc F-056<br/>giữ giọng, bỏ nhạc]
    V --> R{Thay nhạc?}
    T --> R
    R -->|Có| P[Bộ chọn nhạc thay thế<br/>Gần đây · Nhạc của tôi · Trích từ clip ·<br/>Thư viện online - v2 · Nhập tệp]
    R -->|Không| E[Nghe thử ±2 s → xong]
    P --> E
```
Trong `MusicRegionInspector` luôn có dòng cảnh báo: "Vùng nhạc tắt **cả giọng nói và tiếng game** trong đoạn này. Cần giữ giọng? **Tách nhạc thay thế**" (F-055 quy tắc nghiệp vụ).

## 2. Luồng A — Vùng nhạc (F-055)
```mermaid
flowchart TD
    A0{Cách tạo} -->|Phím G / nút Vùng nhạc rồi kéo chọn trên sóng âm| A2
    A0 -->|I tại đầu, O tại cuối, Shift+G| A2
    A0 -->|Chuột phải vùng chọn: Tạo vùng nhạc| A2
    A0 -->|Mobile: công cụ Vùng nhạc → kéo 2 tay nắm → Tạo| A2
    A2{Lần đầu dùng?} -->|có| A3[Thông báo lưu ý bản quyền<br/>Không hiện lại]
    A3 --> A4
    A2 -->|không| A4[Vùng nhạc vàng, tắt hẳn, fade 300 ms<br/>vượt 2 clip → mỗi clip một vùng]
    A4 --> A5[Panel: kiểu Tắt hẳn/Giảm, mức %, fade 0–2000 ms]
    A5 --> A6[Nghe thử P: 2 s trước → 2 s sau<br/>vùng > 10 s: nghe 2 mép]
    A5 --> A7[Thay nhạc R]
    A7 --> A8[MusicPicker mở ở nguồn dùng gần nhất]
    A8 -->|chọn bài| A9[Clip nhạc thay thế trên track âm trống gần nhất<br/>đúng mép vùng, dài bằng vùng, fade theo vùng<br/>1 bước undo]
    A9 -->|bài ngắn hơn vùng| A10[Mặc định fade ra cuối bài<br/>tuỳ chọn Lặp lại]
    A9 -->|sau này clip nguồn bị dời| A11[Chip ⇄ đổi cam + cảnh báo lệch vùng<br/>nút Căn lại theo vùng]
```
- Kéo chọn dưới 0,5 s: vùng tự nới thành 0,5 s + snackbar "Vùng nhạc tối thiểu 0,5 giây".
- Đổi mục đích vùng (từ cấm ↔ nhạc) qua segmented "Mục đích" trên panel hoặc menu chuột phải.
- **"Căn lại theo vùng"** là nút trên cảnh báo lệch: dời/trim clip nhạc thay thế về đúng khoảng vùng (đây là cách trình bày của Designer cho cảnh báo F-055 mục 5; nếu BA thấy là tính năng mới thì bỏ nút, chỉ giữ cảnh báo — xem `open-questions.md` DQ-07).

### 2a. Bổ sung 2026-12-24 — vị trí, điều khiển, nhiều vùng, các trường hợp đã làm rõ
Mockup: `screens/m2-inspector.html` S5, P5 (thay phần panel C3 của `editor.html`).

**Vị trí**
- **Máy tính:** chọn vùng nhạc → panel phải đổi sang **Vùng nhạc**; `Esc` hoặc bấm vùng trống → về panel clip. Danh sách vùng ở rail trái › Vùng › lọc "Nhạc". Đặt đoạn bằng `I`/`O` thì panel phải "Vùng chọn" (F-074) có thêm nút phụ **"♫ Tạo vùng nhạc"** (`Shift`+`G`), để một đoạn chọn dùng được cho cả clip con lẫn vùng nhạc.
- **Điện thoại:** công cụ Vùng nhạc → hai tay nắm hiện quanh playhead (dài 5 s, không vượt clip) → **Tạo** (44 pt) → khay "Vùng nhạc".

**Điều khiển**
| Điều khiển | Giá trị | Mặc định |
|---|---|---|
| Đầu / Cuối | `mm:ss.mmm`, ±10 ms; vùng ≥ 0,5 s | theo vùng chọn |
| Mục đích | Từ cấm · Nhạc | Nhạc |
| Kiểu | Tắt hẳn · Giảm | Tắt hẳn |
| Còn lại (chỉ kiểu Giảm) | 0–50%, bước 5 | 10% |
| Fade hai mép | 0–2000 ms, bước 50 | 300 ms (đổi ở Cài đặt › Nhạc) |
| Nhạc thay thế | tên bài + "Đổi…" / "Gỡ"; công tắc **Lặp lại** khi bài ngắn hơn vùng | chưa có · tắt lặp |
| Nút | **⇄ Thay nhạc** `R` · **▶ Nghe thử** `P` · giữ `Q` nghe gốc · Xoá `Del` | |

"Gỡ" nhạc thay thế = xoá clip nhạc đó, vùng vẫn giữ. Kiểu Giảm có dòng phụ "Nhạc giảm nhỏ vẫn có thể bị nền tảng nhận ra."
Phím kiểu dùng lại của vùng từ cấm: `2` Tắt hẳn, `3` Giảm; `1` (Âm thay thế) báo "Vùng nhạc không dùng âm thay thế".

**Trường hợp**
| Tình huống | Hiển thị |
|---|---|
| Clip không có tiếng | Công cụ Vùng nhạc: con trỏ cấm + "Clip này không có âm thanh" |
| Kéo < 0,5 s giữa clip / sát mép clip | Nới quanh vùng / nới vào trong clip; clip < 0,5 s thì phủ cả clip. Snackbar "Vùng nhạc tối thiểu 0,5 giây" |
| Chồng hoặc chạm vùng nhạc khác | Gộp làm một, fade theo vùng vừa tạo; "Đã gộp 2 vùng nhạc · Hoàn tác" |
| Chồng vùng từ cấm | Không gộp, vẽ cả hai; panel có dòng "Có 2 vùng từ cấm nằm trong vùng này" |
| Đổi Từ cấm → Nhạc khi đang "piu" hoặc Chỉ giọng | "Đã đổi sang Tắt hẳn — vùng nhạc không dùng âm thay thế/Chỉ giọng" |
| Kéo qua ranh giới 2 clip | Mỗi clip một vùng, cả hai được chọn |
| **Nhiều vùng nhạc** | "3 vùng nhạc"; Đầu/Cuối ẩn; Kiểu, Còn lại, Fade áp cho tất cả ("—" khi khác nhau). Thay nhạc: vô hiệu "Chọn 1 vùng để thay nhạc" |
| Chọn lẫn vùng nhạc và từ cấm | Chỉ còn Xoá và Mục đích |
| Danh sách vùng trống | "Chưa có vùng nhạc. Bấm G rồi kéo trên sóng âm đoạn có nhạc." |
| Tách nhạc chưa có trên máy (M3) | Câu "Cần giữ giọng?" vẫn hiện, liên kết "Tách nhạc" mờ kèm "Sắp có" |

**Khay điện thoại thấy ngay:** Tắt hẳn · Giảm, thanh mức (khi Giảm), **Thay nhạc** và **Nghe thử** (44 pt). Fade, đầu/cuối, mục đích ở phần cuộn.

## 3. Luồng B — Tách nhạc (F-056)
```mermaid
flowchart TD
    B0{Phạm vi} -->|Chọn clip → Tách nhạc| B1
    B0 -->|Kéo chọn trên sóng âm → chuột phải Tách nhạc vùng chọn| B1
    B0 -->|Chọn nhiều clip| B1
    B1{Thiết bị hỗ trợ?} -->|không| B1x[StemMixer hiện: Thiết bị không hỗ trợ tách nhạc<br/>gợi ý dùng Vùng nhạc]
    B1 -->|có| B2{Mô hình có sẵn?}
    B2 -->|chưa| B2a[Hỏi tải, hiện dung lượng]
    B2a --> B3
    B2 -->|có| B3[StemMixer: thiết lập sẵn Bỏ nhạc mặc định<br/>3 thanh Giọng/Nhạc/Còn lại<br/>ước tính thời gian]
    B3 -->|ước tính > 2 phút| B3a[Xác nhận]
    B3a --> B4
    B3 -->|Bắt đầu| B4[Xử lý nền<br/>dải sọc ở đáy sóng âm, clip phát âm gốc]
    B4 -->|lần đầu| B4n[Lưu ý: có thể còn sót lời hát]
    B4 --> B5[Xong: dải xanh băng, clip phát âm đã tách]
    B5 --> B6[A-B: Shift+Q hoặc nút A-B trên thanh phát<br/>chuyển tại chỗ, không dừng]
    B5 --> B7[Solo Giọng / Nhạc / Còn lại]
    B5 --> B8[Chỉnh mức → nghe ngay ≤ 300 ms]
    B5 --> B9[Thay nhạc → như Luồng A bước A8]
    B5 --> B10[Gỡ hiệu ứng → âm gốc]
```
- Chỉ báo trên clip: chip "Tách nhạc · Bỏ nhạc" ở nhãn clip; đang xử lý: chip có %; phần trim kéo dài chưa xử lý: dải gạch xám + "Chưa tách nhạc · Xử lý phần còn thiếu".
- Nút **A-B** trên `TransportBar` chỉ hiện khi dự án có ít nhất một clip đã tách; trạng thái bật hiện chữ "Đang nghe: GỐC" màu `warning` trên góc preview để không quên tắt.

## 4. Luồng C — Nhạc của tôi & trích từ clip (F-058)
1. Vào từ: rail trái **Nhạc** (tab "Nhạc của tôi"), `home` → Nhạc của tôi, hoặc nguồn "Trích từ clip" trong `MusicPicker`.
2. **Trích từ clip**: chọn clip trong dự án hoặc tệp video mới → màn hình trích: sóng âm lớn, điểm vào/ra (I/O, chính xác 10 ms), fade vào/ra, ghi chú "Trích âm gốc ở tốc độ 1x, không áp dụng vùng tắt tiếng", tên mặc định. Nút: **Lưu vào Nhạc của tôi** / **Lưu và dùng làm nhạc thay thế** (khi mở từ F-055) / **Lưu và thêm vào dự án**.
3. Lần đầu: lưu ý bản quyền nguyên văn F-058 mục 5.
4. Thư viện: tìm không dấu, lọc Tất cả/Yêu thích/Nguồn, sắp xếp, nghe thử, đổi tên, yêu thích, ghi chú giấy phép (≤ 500 ký tự), xoá, tổng dung lượng.
> Màn hình Nhạc của tôi và màn hình trích xuất đầy đủ: **đợt 2**. Đợt 1 có `MusicPicker` trong `editor.html`.

## 5. Trạng thái rỗng / đang tải / lỗi
| Chỗ | Rỗng | Đang tải | Lỗi |
|---|---|---|---|
| Vùng nhạc trên clip không có âm | — | — | Tooltip "Clip này không có âm thanh" |
| MusicPicker – Nhạc của tôi | "Chưa có nhạc. Nhập tệp hoặc trích từ một video." | Hàng skeleton | — |
| MusicPicker – Thư viện online | "Sắp có (v2)" mờ | — | Mất mạng (khi đã có): "Chỉ hiện bài đã tải" |
| Chèn nhạc thay thế | — | — | Tệp lỗi giải mã: thông điệp F-002, vùng vẫn giữ |
| Trích nhạc | — | Tiến độ + Huỷ | "Nguồn không có âm thanh" · hết dung lượng: dừng, không tạo mục hỏng |
| Tách nhạc | — | Dải sọc + %, TaskCenter, xếp hàng nhiều clip | Thiết bị không hỗ trợ; hết dung lượng: "Đã dừng tách nhạc: hết dung lượng. Dự án không bị ảnh hưởng."; đệm bị xoá: chip "Cần xử lý lại" |
| Export khi chưa tách xong | — | — | Mục preflight (xem `F-001-tao-du-an-den-export.md`) |
