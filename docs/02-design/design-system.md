# Design system — Autocut

> Phiên bản: 0.9 (2026-12-24 — thêm **component 8.8** cho các tính năng M2: tốc độ, nền canvas, fade, nhạc nền, thu âm, chữ động, hình chồng; phím đề xuất ở 9.2 **chờ duyệt** DQ-47; mockup `screens/m2-inspector.html`; không đổi token) · 0.8 (2026-12-23 — tiêu đề `hl_yellow_v1` đổi sang **Texturina 700 opsz 12, 68 px** (px tính lại từ em), mép dải cọ 13.5 theo bộ thông số engine, đóng DQ-42) · 0.7 (2026-12-17 — thêm **mục 13.11 kiểu phụ đề "Phụ đề highlight" `hl_sub_karaoke_v1`** (karaoke theo từ, gắn preset "Highlight mặc định"), **mục 3.1 font người dùng chọn** (16 họ kèm app — chốt cuối ngày: thêm Lora, Merriweather, Playfair Display, Texturina; phụ đề highlight dùng Texturina 700 opsz 72; karaoke vào M3 + font trên máy), **component 8.7 bộ chọn font** (F-015 mục 2a); mockup mới `screens/font-picker.html`, luồng `flows/F-015-chon-font.md`; không đổi token UI) · 0.6 (2026-12-16 — thêm **mục 13 mẫu chữ trên video "Highlight vàng"** cho clip highlight 9:16, token `hl*` riêng cho video, font Baloo 2 OFL; không đổi token UI) · 0.5 (đợt 5 — F-074 clip con, Autocut highlight, xuất chọn lọc, xuất trên điện thoại: bổ sung component mục 8.6, thay `HighlightPanel`/`BatchExportDialog` của 8.5; không đổi token; **3 phím mới — đã duyệt 2026-12-07** — mục 9.2, DQ-34) · Ngày: 2026-12-05, cập nhật 2026-12-07 (duyệt phím; thêm component nhỏ ở 8.6: `ResumeExportPrompt`, `EncoderFallbackNotice`, `AppExpiryBanner`, `PackageCleanupPrompt`) · Người viết: Designer
> Trạng thái: **đợt 1 đã được chủ dự án duyệt** (gồm bộ phím tắt mục 9 và font mục 3.1). Đợt 2 chỉ bổ sung component mục 8.3; đợt 3 (yêu cầu đổi 2026-12-05: F-073, creator/preset từ tục, gỡ cấm nhạc, F-071, thumbnail chỉ trích câu, F-063 chỉ máy tính) chỉ bổ sung component mục 8.4 — không đổi token, không thêm phím tắt.
> Phạm vi: token, quy tắc bố cục responsive, màu timeline (track, vùng), danh sách component và trạng thái, bộ phím tắt desktop đề xuất.
> Nguồn yêu cầu: `CLAUDE.md` (Quyết định đã chốt), `docs/01-requirements/PRD.md` v0.4, `backlog.md`, đặc tả Ready trong `features/`.
> Mockup minh hoạ: `screens/*.html` (mở trực tiếp bằng trình duyệt, có nút đổi theme sáng/tối).
> Câu hỏi mở của Designer: `open-questions.md`.

---

## 1. Nguyên tắc thiết kế

| # | Nguyên tắc | Hệ quả cụ thể |
|---|---|---|
| N1 | **Preview là sân khấu, timeline là bàn làm việc** | Preview luôn chiếm vùng lớn nhất phía trên; không panel nào được che preview (panel đẩy bố cục, không nổi đè). Timeline luôn hiện ở đáy, không bị thu hẳn trong màn hình dựng. |
| N2 | **Bàn phím trước, chuột sau, chạm vẫn đủ** | Mọi thao tác lặp lại hằng ngày có phím tắt (mục 9). Tooltip luôn kèm phím tắt. Mobile: mọi vùng chạm ≥ 44 pt. |
| N3 | **Không chặn người dùng** | Nhận dạng giọng nói, tách giọng/nhạc, tải video, sóng âm đều chạy nền, hiển thị ở "Trung tâm tác vụ"; không có hộp thoại tiến độ chặn màn hình trừ Export. |
| N4 | **AI đề xuất, người duyệt** | Kết quả AI (quét từ tục, gợi ý học từ) luôn có trạng thái "đề xuất" nhìn khác hẳn "đã áp dụng" (nét đứt vs nét liền). Không có đường áp dụng âm thầm. |
| N5 | **Mật độ thông tin cho người làm nhiều giờ** | Desktop mặc định mật độ **Gọn**; có tuỳ chọn **Thoải mái**. Chữ nhỏ nhất 11 px desktop / 12 pt mobile. Theme tối mặc định, tương phản đạt WCAG AA. |
| N6 | **Màu không phải tín hiệu duy nhất** | Mỗi loại vùng/trạng thái có thêm ký hiệu hoặc hoạ tiết (nét đứt, gạch chéo, thanh trên/dưới, glyph) để người mù màu và khi in đen trắng vẫn phân biệt được. |
| N7 | **Nguyên bản** | Bảng màu (điểm nhấn xanh chanh), bố cục ba cột + timeline, icon line 1,5 px tự vẽ — không lấy bố cục, icon, màu thương hiệu, tên gọi của sản phẩm khác. |

Quy ước nền tảng: Material 3 làm nền cho Android, Windows (hành vi menu, snackbar, focus); Apple HIG cho iOS/macOS ở những điểm hệ thống: phím Cmd/Option, thanh menu macOS, bảng chia sẻ, chọn ảnh hệ thống, vùng an toàn (safe area), cử chỉ vuốt quay lại iOS. Giao diện trong app (timeline, panel) dùng chung một ngôn ngữ trên 4 nền tảng để team chuyển máy không phải học lại.

---

## 2. Màu

### 2.1 Màu nền và chữ (semantic)
Tên token dùng trong Flutter: `AcColors.<token>` (Dev FE đặt tên cụ thể; giữ nghĩa).

| Token | Tối (mặc định) | Sáng | Dùng cho |
|---|---|---|---|
| `page` | `#08090B` | `#E9ECF0` | Nền ngoài cùng (cửa sổ, vùng quanh preview) |
| `bg` | `#0E1013` | `#F4F5F7` | Nền màn hình, nền timeline |
| `surface1` | `#15181D` | `#FFFFFF` | Panel, thanh công cụ |
| `surface2` | `#1C2027` | `#F0F2F5` | Ô nhập, hàng được hover, header track |
| `surface3` | `#242932` | `#E6E9EE` | Nút phụ, chip, hàng được chọn |
| `surface4` | `#2C323C` | `#DCE0E6` | Nút phụ khi nhấn |
| `border` | `#2E343E` | `#D5DAE1` | Viền mảnh, đường chia |
| `borderStrong` | `#3D4552` | `#BAC1CB` | Viền ô nhập, viền focus phụ |
| `text1` | `#ECEFF3` | `#14171C` | Chữ chính |
| `text2` | `#A6AEBB` | `#4A5260` | Chữ phụ, nhãn |
| `text3` | `#7E8796` | `#687180` | Gợi ý, chú thích (không dùng trên `surface3`) |
| `accent` | `#C8F03C` (xanh chanh) | `#4D6A00` (ô liu đậm) | Nút chính, playhead, lựa chọn, focus ring |
| `onAccent` | `#141C05` | `#FFFFFF` | Chữ/icon trên nền `accent` |
| `accentSoft` | `accent` 14% | `accent` 12% | Nền hàng được chọn, nền chip đang bật |
| `danger` | `#F2555A` | `#C8323A` | Lỗi, xoá |
| `warning` | `#FF9B42` | `#B35A00` | Cảnh báo, "cần xem" |
| `success` | `#3FB57A` | `#1F7A4A` | Hoàn tất |
| `info` | `#5AA9F0` | `#1F6FB8` | Thông tin trung tính |
| `scrim` | đen 60% | đen 40% | Lớp phủ dưới dialog/sheet |

**Tương phản đo được (WCAG 2.1):**

| Cặp | Tối | Sáng | Đạt |
|---|---|---|---|
| `text1` / `surface1` | 15,4 : 1 | 18,0 : 1 | AAA |
| `text2` / `surface1` | 8,0 : 1 | 7,9 : 1 | AAA |
| `text2` / `surface3` | 6,5 : 1 | ≈ 6,3 : 1 | AA |
| `text3` / `surface1` | 4,9 : 1 | 4,9 : 1 | AA (chữ thường) |
| `text3` / `surface2` | 4,5 : 1 | ≈ 4,5 : 1 | AA — ngưỡng; **không** dùng `text3` trên `surface3` (4,0 : 1) |
| `onAccent` / `accent` | 13,3 : 1 | 6,2 : 1 | AAA / AA |
| `accent` / `bg` (playhead, viền) | 14,5 : 1 | 6,2 : 1 | ≥ 3 : 1 cho thành phần đồ hoạ |
| `danger` / `surface1` (chữ lỗi) | 5,3 : 1 | ≈ 5,6 : 1 | AA |
| `warning` / `surface1` | 8,5 : 1 | ≈ 5,0 : 1 | AA |

### 2.2 Màu track trên timeline
Clip vẽ bằng nền = màu track trộn 30% với `surface1` (tối) / 22% với `surface1` (sáng), viền trên 2 px màu track đậm, nhãn chữ `text1`. Header track có chấm màu 8 px.

| Track | Token | Tối | Sáng | Ký hiệu header |
|---|---|---|---|---|
| Video chính | `trackMain` | `#5577E8` | `#3456C9` | ▭ "Chính" |
| Overlay (video/ảnh chồng) | `trackOverlay` | `#2FB4C8` | `#12808F` | ▭▭ "Lớp 1…" |
| Âm thanh (nhạc, voiceover, nhạc thay thế, audio tách) | `trackAudio` | `#3FB57A` | `#23824F` | ∿ "Âm 1…" |
| Text | `trackText` | `#9B7BF2` | `#6B4BD1` | T "Chữ 1…" |
| Phụ đề (F-036) | `trackSubtitle` | `#C2AEFA` | `#8B6FE0` | "PĐ" "Phụ đề" — cùng họ màu với Text, nhạt hơn, luôn nằm trên cùng |

Sóng âm: `waveform` = `#C9D1DD` (tối) / `#3B4350` (sáng), vẽ đối xứng quanh trục giữa, cột 2 px, khe 0,6 px. Phần sóng âm đã bị xử lý (trong vùng) vẽ bằng `text3`.

### 2.3 Màu vùng trên sóng âm (F-051, F-053, F-054, F-055, F-056)
Mỗi vùng = **màu theo mục đích** + **hoạ tiết theo trạng thái** + **thanh/glyph theo kiểu và phạm vi**. Bảng đầy đủ:

| Loại vùng | Màu | Nền | Viền | Ký hiệu bắt buộc |
|---|---|---|---|---|
| **Từ cấm — đã áp dụng** (F-051) | `regionMute` `#FF4F7B` / sáng `#D61F55` | 28% màu vùng | 1 px liền | Thanh trên 3 px. Glyph trong thanh: `∿N` (âm thay thế, N = số tiếng), `∅` (tắt hẳn), `↓x%` (giảm) — chỉ hiện khi vùng ≥ 18 px. Âm thay thế còn có N chấm nhỏ ở đáy vùng đúng vị trí từng tiếng "piu". |
| ↳ phạm vi **Chỉ giọng** | | | | Chỉ có thanh trên; sóng âm nhạc/game còn lại vẫn vẽ (màu `text3`) |
| ↳ phạm vi **Toàn bộ âm clip** | | | | Thanh trên **và** thanh dưới 3 px ("kẹp kín"); sóng âm trong vùng phẳng |
| ↳ nguồn **Thủ công** (F-054) | | | | Tam giác trắng 6 px ở góc trên-trái. Nguồn tự động không có. |
| **Từ cấm — ước lượng** (F-054 khi không tìm được biên) | `regionMute` | 28% + gạch chéo 45° (2 px, cách 5 px) | 1 px liền | Huy hiệu `≈` cạnh thanh trên; tooltip "Vùng ước lượng — kiểm tra mép" |
| **Đang tách giọng** (F-051 4b) | giữ màu vùng | + sọc trắng 10% chạy chậm (1,2 s/chu kỳ; tắt khi giảm chuyển động) | | Vòng quay 10 px trong thanh trên |
| **Không tách được giọng (dự phòng)** | giữ màu vùng | | | Thanh dưới xuất hiện (thực tế = toàn bộ) + huy hiệu `!` màu `warning`; tooltip nêu lý do + "Thử tách lại" |
| **Đề xuất — đã chọn** (F-053 chưa áp dụng) | `regionMute` | 12% | 1,5 px **nét đứt** (4/3) | Không có thanh trên (chưa phải vùng thật) |
| **Đề xuất — cần xem** | `warning` | trong suốt | 1,5 px nét đứt màu `warning` | Huy hiệu `?` nền `warning` chữ `#1F1200` |
| **Đề xuất — bỏ qua** | `text3` | trong suốt | 1 px chấm | Ẩn mặc định; hiện khi bật "Hiện chỗ đã bỏ qua" |
| **Vùng nhạc** (F-055) | `regionMusic` `#F2C94C` / sáng `#A77A00` | 20% | 1 px liền | Thanh trên 3 px glyph `♫`; thanh dưới luôn có (vùng nhạc luôn toàn bộ âm). Fade vẽ thành dốc tam giác 20% ngoài mép. Kiểu giảm hiện `↓x%`. |
| ↳ có nhạc thay thế | | | | Chip `⇄` ở thanh trên; clip nhạc thay thế trên track âm có cùng chip ở đầu. Lệch > 1 khung: chip đổi `warning` + `!` |
| **Vùng tách nhạc** (F-056) | `regionStem` `#7FD3F7` / sáng `#1D7FB0` | không nền | không viền | Dải 4 px ở **đáy** sóng âm suốt độ dài vùng, dốc crossfade hai đầu. Đang xử lý: dải sọc chạy. Phần "chưa tách nhạc" (trim kéo dài): dải gạch chéo xám + nhãn |
| **Vùng đang chọn** (bất kỳ) | | | Viền 2 px `accent` ngoài vùng | 2 tay nắm mép (xem mục 7.3) + nhãn thời lượng nổi khi kéo |

**Khi zoom nhỏ** (vùng < 3 px): vẽ vạch tối thiểu 2 px màu vùng trên thanh trên của clip, các vạch sát nhau gộp thành một khối. Ở nhãn clip luôn có **chip đếm**: `∿ 12` (từ cấm, nền `regionMute`) và `♫ 2` (nhạc, nền `regionMusic`), chữ màu `onRegion` (`#1A0610` / `#1F1700`, tương phản 6,2 : 1 và 9,8 : 1).

**Chồng vùng** (F-055 mục 4): vùng nhạc vẽ dưới, vùng từ cấm vẽ trên; phần chồng hiển thị cả hai (không trộn màu).

**Thanh tổng quan** (dưới timeline): vạch hồng = vùng từ cấm, vạch vàng = vùng nhạc, vạch cam nét đứt = đề xuất cần xem → nhìn toàn dự án biết còn chỗ nào chưa duyệt.

### 2.4 Màu phụ đề trong trình sửa (F-036 mục 7)
| Trạng thái chữ | Hiển thị |
|---|---|
| Từ đã che ("piu") | Chữ thay thế in đậm, gạch chân 2 px `regionMute`; di chuột/giữ hiện chữ gốc trong tooltip |
| Từ khớp danh sách nhưng chưa có vùng ("cần xem") | Gạch chân chấm 2 px `warning`, nút nhỏ "Che + tắt tiếng" |
| Từ có mốc ước lượng | Chữ nghiêng nhẹ? **Không** — dùng chấm `text3` dưới từ (tránh làm xấu chữ có dấu) |

### 2.5 Màu nhận diện vùng bố cục (F-064, tối đa 5 vùng/clip)
Dùng cho khung vùng nguồn, chấm màu trong danh sách vùng, viền lớp khi chọn trên canvas. Chọn tông khác hẳn màu track/vùng âm thanh để không nhầm (chỉ xuất hiện trong chế độ Bố cục).

| Token | Tối | Sáng | Tên gợi ý mặc định |
|---|---|---|---|
| `layout1` | `#FF8FD8` (hồng tím) | `#B0207F` | Vùng 1 |
| `layout2` | `#6FE3FF` (xanh băng) | `#00799A` | Vùng 2 |
| `layout3` | `#FFD36E` (vàng nhạt) | `#8F6400` | Vùng 3 |
| `layout4` | `#B5F28A` (xanh lá nhạt) | `#3C7A12` | Vùng 4 |
| `layout5` | `#C9B5FF` (tím nhạt) | `#5A3FC0` | Vùng 5 |

Khung vùng: viền 2 px màu vùng + viền trong 1 px đen 40% (đọc được trên mọi khung hình), nhãn tên nền màu vùng chữ `#111`. Ngoài các vùng, khung nguồn phủ tối 35% để vùng nổi lên.

---

## 3. Typography

### 3.1 Font
- *(Đã duyệt 2026-12-04)* **UI và phụ đề mặc định: Be Vietnam Pro** (giấy phép SIL OFL 1.1, thiết kế cho tiếng Việt, đủ dấu chồng như "ỗ, ặ, ỹ"). Đóng gói trong app, **không** tải từ mạng (NFR-05). Trọng lượng dùng: 400, 500, 600, 700, 800 (800 dành cho phụ đề/tiêu đề trên video).
- **Số và mã thời gian: JetBrains Mono** (OFL 1.1), luôn `tabular-nums` để timecode không nhảy khi chạy.
- Dự phòng hệ thống: Segoe UI (Windows), SF Pro (Apple), Roboto/Noto Sans (Android).
- ~~Danh sách font cho người dùng chọn khi làm text/phụ đề: chờ Q-F015-2.~~ *(2026-12-17)* Font người dùng chọn cho chữ trên video (chữ thường, chữ tiêu đề, kiểu phụ đề, chữ thumbnail): **16 họ kèm app** (F-015 mục 2a.1, `engine/assets/fonts/`) + **font trên máy** (Windows, macOS; iOS nếu hệ điều hành cho liệt kê). Bộ chọn font: component 8.7, mockup `screens/font-picker.html`. Nhóm hiển thị (Designer chốt theo đề xuất BA):

  | Nhóm trong danh sách | Họ font (thứ tự hiển thị) |
  |---|---|
  | Đậm dày · tiêu đề | Baloo 2, Paytone One, Francois One, Anton, Oswald |
  | Không chân | Be Vietnam Pro, Montserrat, Nunito, Lexend, Roboto |
  | Viết tay | Lobster, Dancing Script, Patrick Hand |
  | Có chân | Lora, Merriweather, Playfair Display *(thêm 2026-12-17 — bộ kèm app nay **16 họ**)* |
  | Trang trí · gothic | Texturina *(font tiêu đề `hl_yellow_v1` và phụ đề highlight — 13.3, 13.11.3)* |
  Font mặc định cho lớp chữ không thuộc mẫu nào (và font thay thế khi thiếu font — F-015 2a.7): **Be Vietnam Pro**, độ đậm gần nhất với độ đậm gốc (Designer chốt đề xuất BA).
- *(2026-12-23 — chủ dự án chốt, thay Baloo 2 ExtraBold 78 px của 2026-12-16)* **Chữ tiêu đề highlight trên video: Texturina 700, `opsz = 12`, cỡ cố định 68 px** (OFL 1.1, kèm app); chuỗi font `["Texturina", "Baloo 2"]`. Chỉ dùng trong mẫu chữ "Highlight vàng" do engine vẽ, không dùng cho UI. Chi tiết mục 13.
- *(2026-12-17 — chủ dự án chốt)* **Phụ đề highlight trên video: Texturina 700, `opsz=72`** (OFL 1.1, đã kèm app ở `engine/assets/fonts/texturina/`, PM đã kiểm đủ dấu tiếng Việt); dự phòng của mẫu: Baloo 2 700. Chi tiết mục 13.11.3.

### 3.2 Thang chữ
| Token | Desktop (px) | Mobile (pt) | Trọng lượng | Dùng cho |
|---|---|---|---|---|
| `display` | 28 / 36 | 28 / 36 | 700 | Tiêu đề màn hình chính |
| `titleL` | 20 / 28 | 22 / 28 | 600 | Tiêu đề dialog, sheet |
| `titleM` | 15 / 22 | 17 / 24 | 600 | Tiêu đề panel |
| `titleS` | 13 / 20 | 15 / 22 | 600 | Tiêu đề nhóm, tên clip được chọn |
| `body` | 13 / 20 | 15 / 22 | 400 | Nội dung chính |
| `bodyS` | 12 / 18 | 13 / 20 | 400 | Mô tả phụ, hàng danh sách mật độ gọn |
| `label` | 12 / 16 | 13 / 18 | 500 | Nhãn nút, tab, chip |
| `caption` | 11 / 16 | 12 / 16 | 500 | Nhãn track, thước thời gian, huy hiệu (cỡ nhỏ nhất cho phép) |
| `monoL` | 20 / 28 | 17 / 22 | 500 | Timecode lớn ở thanh điều khiển preview |
| `monoS` | 12 / 16 | 12 / 16 | 400 | Timecode trong danh sách, ô nhập thời gian |

**Quy tắc tiếng Việt có dấu**
- Line-height tối thiểu **1,35** cho chữ một dòng, **1,45** cho đoạn nhiều dòng; không cắt `overflow` theo chiều dọc ở chip/nút (dấu "Ặ", "Ỹ" chồng hai tầng).
- Chuỗi kiểm thử hiển thị: `Ặc! Ỷ Ỹ Ở Ợ — Người dùng đã tắt tiếng → piu piu`.
- Mọi văn bản chuẩn hoá Unicode **NFC** trước khi hiển thị/so khớp (NFR-04).
- Rút gọn bằng dấu "…" ở cuối, không cắt giữa âm tiết có dấu ghép.
- Tìm kiếm không dấu ("nhac cua toi" tìm được "Nhạc của tôi") ở mọi ô tìm kiếm.

### 3.3 Định dạng số và thời gian
- Timecode dự án: `h:mm:ss:ff` (≥ 1 giờ) hoặc `mm:ss:ff` (F-005, F-007).
- Thời gian vùng tắt tiếng (độ phân giải 10 ms): `mm:ss.mmm` (ví dụ `00:47.200`), độ dài `440 ms` hoặc `1,25 s`.
- Số thập phân dùng dấu phẩy (`1,5 GB`), nghìn dùng dấu chấm (`1.024 mục`).
- Thời điểm tương đối: "vừa xong", "2 phút trước", "Hôm qua 21:40", sau 7 ngày `03/12/2026`.

---

## 4. Spacing, kích thước, radius, elevation

### 4.1 Spacing (lưới 4)
`space0 = 0`, `space1 = 2`, `space2 = 4`, `space3 = 8`, `space4 = 12`, `space5 = 16`, `space6 = 20`, `space7 = 24`, `space8 = 32`, `space9 = 48`.
Padding panel desktop 12; mobile 16. Khoảng giữa nhóm điều khiển 16 (desktop) / 20 (mobile).

### 4.2 Kích thước điều khiển
| Thành phần | Desktop Gọn | Desktop Thoải mái | Mobile |
|---|---|---|---|
| Nút / ô nhập | cao 28 | cao 32 | cao 44 (vùng chạm ≥ 44 × 44) |
| Nút icon | 28 × 28 (icon 16) | 32 × 32 (icon 18) | 44 × 44 (icon 22) |
| Hàng danh sách | 32 | 40 | 52 (2 dòng: 64) |
| Thanh tiêu đề | 44 | 48 | 44 + safe area |
| Thanh công cụ timeline | 36 | 40 | 64 (thanh công cụ đáy, icon + nhãn) |

### 4.3 Radius
`radiusXs = 3` (clip trên timeline, vùng) · `radiusSm = 4` (chip, huy hiệu) · `radiusMd = 6` (nút, ô nhập) · `radiusLg = 8` (card, panel nổi) · `radiusXl = 12` (dialog) · `radius2xl = 16` (bottom sheet góc trên) · `radiusFull` (pill, nút tròn).

### 4.4 Elevation
Theme tối dùng **độ sáng bề mặt** là chính, bóng chỉ cho lớp nổi.

| Mức | Dùng cho | Tối | Sáng |
|---|---|---|---|
| 0 | Nền, timeline | `bg` | `bg` |
| 1 | Panel cố định | `surface1` + viền `border` | `surface1` + viền `border` |
| 2 | Menu, popover, tooltip | `surface2` + bóng `0 8 24 / 50% đen` + viền trong 1 px trắng 4% | `surface1` + bóng `0 8 24 / 16% đen` |
| 3 | Dialog, sheet | `surface1` + bóng `0 16 48 / 60%` + `scrim` | `surface1` + bóng `0 16 48 / 20%` + `scrim` |

---

## 5. Chuyển động (motion)

| Token | Thời lượng | Đường cong | Dùng cho |
|---|---|---|---|
| `instant` | 0 ms | — | Playhead, scrub, kéo clip/mép (theo tay, không trễ) |
| `fast` | 80 ms | `standard` | Hover, nhấn nút, đổi trạng thái checkbox |
| `base` | 140 ms | `standard` | Mở menu, tooltip (trễ hiện 400 ms), đổi tab |
| `panel` | 200 ms | `emphasized` | Mở/đóng panel bên, sheet nửa màn hình |
| `sheet` | 260 ms | `emphasized` | Bottom sheet toàn màn hình, dialog |
| `snap` | 60 ms | `standard` | Clip/vùng hút vào điểm snap + vạch dẫn chớp |

- `standard` = cubic-bezier(0.2, 0, 0, 1); `emphasized` = cubic-bezier(0.3, 0, 0, 1).
- **Không** animate khi timeline đang cuộn/zoom (giữ ≥ 30 khung/giây — F-005).
- Tôn trọng cài đặt "giảm chuyển động" của hệ điều hành: tắt sọc chạy, thay bằng nhãn tĩnh "Đang tách…".
- Haptic (mobile): nhẹ khi snap; vừa khi tạo vùng tắt tiếng; cảnh báo khi thao tác bị từ chối ("không có âm tại vị trí này").

---

## 6. Responsive & bố cục

### 6.1 Breakpoint (theo chiều rộng cửa sổ, đơn vị dp/pt/px logic)
| Lớp | Khoảng | Thiết bị điển hình | Bố cục màn hình dựng |
|---|---|---|---|
| **Gọn** (compact) | < 600 | Điện thoại dọc (390 × 844) | Thanh tiêu đề · preview (≈ 36% chiều cao) · thanh phát · timeline (playhead cố định giữa) · thanh công cụ đáy cuộn ngang. Thuộc tính mở bằng **bottom sheet** (nửa màn hình, kéo lên toàn màn hình). Panel trái (media, vùng, phụ đề) mở thành **trang toàn màn hình**. |
| **Vừa** (medium) | 600–1023 | Tablet dọc, điện thoại ngang, cửa sổ desktop hẹp | Preview trên, timeline dưới; thuộc tính là **panel phải 320** đẩy preview sang trái (không đè); panel trái mở dạng ngăn kéo đẩy. Thanh công cụ thành hàng icon trên timeline. |
| **Rộng** (expanded) | 1024–1439 | Laptop 13–14", tablet ngang | Ba cột: rail 48 + panel trái 264 (thu được) · preview · panel phải 300; timeline đáy cao 320 (kéo được 200–60% chiều cao). |
| **Lớn** (large) | ≥ 1440 | Desktop 1440 × 900 trở lên | Như Rộng; panel trái 288, panel phải 320, timeline mặc định 380. Màn ≥ 1920: timeline 440, chữ không phóng thêm. |

- Điện thoại **ngang**: chế độ xem — preview lớn bên trái 60%, timeline rút gọn 2 track bên phải; chỉ dùng để xem/tua/cắt nhanh.
- Tablet dùng bút/chuột: dùng bố cục theo chiều rộng, nhưng giữ vùng chạm 44 pt khi đầu vào là chạm.
- Kích thước timeline và độ rộng panel nhớ theo từng thiết bị (không lưu trong file dự án).

### 6.2 Vùng an toàn
Tôn trọng safe area iOS/Android (tai thỏ, thanh điều hướng). Thanh công cụ đáy nằm trên chỉ báo Home (34 pt).

---

## 7. Timeline — số đo chi tiết

### 7.1 Track
| Track | Gọn | Vừa (mặc định) | Lớn | Mobile |
|---|---|---|---|---|
| Video chính (ảnh thu nhỏ + sóng âm) | 72 (32 + 40) | 112 (40 + 72) | 160 (56 + 104) | 72 (28 + 44) |
| Overlay | 40 | 48 | 64 | 36 |
| Âm thanh | 40 | 56 | 96 | 44 |
| Text / Phụ đề | 24 | 28 | 36 | 28 |

- Header track desktop rộng 168: chấm màu, tên (sửa được), nút tắt tiếng track, ẩn track, khoá track (*chờ Q-F005-3*), tay nắm đổi chiều cao ở mép dưới. Mobile: cột icon 28 không tên.
- Đổi chiều cao: kéo mép dưới header (từng track) hoặc nút S/M/L trên thanh công cụ (tất cả) — đáp ứng "tăng chiều cao để xem sóng âm" (F-005, Q-F005-5).
- Thứ tự từ trên xuống: Phụ đề → Chữ → Lớp (overlay) → **Chính** → Âm thanh. Track chính có nền đậm hơn 1 bậc.

### 7.2 Zoom
- Zoom tối thiểu: cả dự án vừa khung (dự án 4 giờ). Zoom tối đa: **16 px/khung** desktop, **24 px/khung** mobile (ở 30 fps = 480/720 px/s → sóng âm ≈ 2 ms/px, đạt yêu cầu ≤ 5 ms/px của F-005).
- Tâm zoom: con trỏ chuột (desktop) hoặc điểm giữa hai ngón (mobile); phím zoom: playhead.
- Thước thời gian: nhãn cách tối thiểu 64 px; ở mức tối đa hiện số khung `:ff`.

### 7.3 Tay nắm & vùng chạm
| Phần tử | Desktop (nhìn / bắt chuột) | Mobile (nhìn / vùng chạm) |
|---|---|---|
| Mép trim clip | 4 px / 8 px mỗi phía, con trỏ ↔ | 14 × 40 tay nắm sáng màu / 44 × 44 (lấn ra ngoài clip) |
| Mép vùng tắt tiếng/nhạc | 2 px / 6 px | Kẹo mút tròn 20 px dưới sóng âm / 44 × 44 |
| Playhead | Đầu 12 × 14 trên thước, kéo được cả trên thước | Cố định giữa; kéo timeline để tua |
| Điểm snap | Vạch dẫn 1 px `accent` toàn chiều cao + hình thoi 6 px | Như desktop + rung nhẹ |

Ngưỡng snap: 8 px (desktop), 12 pt (mobile). Giữ **Alt/Option** khi kéo để tạm tắt snap.

### 7.4 Thanh tổng quan (overview)
Cao 20 (desktop), 12 (mobile): toàn bộ dự án thu nhỏ, khung nhìn hiện tại là hình chữ nhật viền `accent` kéo được; vạch vùng theo mục 2.3. Click vào vạch → nhảy tới.

---

## 8. Component

Ký hiệu trạng thái: **M** mặc định · **H** hover · **N** nhấn · **F** focus bàn phím · **D** vô hiệu · **L** đang tải · **E** lỗi · **S** đã chọn/bật.

### 8.1 Cơ bản
| Component | Biến thể | Trạng thái | Ghi chú |
|---|---|---|---|
| `AcButton` | primary (nền `accent`), secondary (`surface3`), ghost, danger, icon, icon-toggle | M H N F D L | L: spinner thay icon trái, giữ độ rộng. Tooltip kèm phím tắt. |
| `AcSegmented` | 2–5 lựa chọn, có icon | M H F D S | Dùng cho kiểu xử lý, phạm vi, độ phân giải. Mục bị vô hiệu có lý do ở tooltip. |
| `AcToggle` (switch) | | M F D S | Mobile 51 × 31. |
| `AcCheckbox` | 2 trạng thái + nửa (indeterminate) | M H F D S | Vùng bắt ≥ 28 desktop / 44 mobile. |
| `AcTextField` | thường, tìm kiếm, nhiều dòng, dán link | M F D E | E: viền `danger` + thông điệp dưới. Tìm kiếm không dấu. |
| `AcNumberField` | có stepper ±, kéo ngang để chỉnh (scrub) | M F D E | Shift = bước ×10. Đơn vị bên phải (ms, %, dB). |
| `AcTimecodeField` | `mm:ss:ff` / `mm:ss.mmm` | M F E | Gõ số liền ("4720" → 00:47:20). ↑/↓ = ±1 đơn vị nhỏ nhất. |
| `AcSlider` | đơn, có ô số đi kèm | M H F D | Double-click = về mặc định. |
| `AcSelect` / `AcMenu` | danh sách, có nhóm, có icon, có phím tắt | M H F D S | Menu ngữ cảnh chuột phải dùng chung. |
| `AcTabs` | gạch chân / pill | M H F S | Có huy hiệu số. |
| `AcChip` / `AcBadge` | trung tính, accent, warning, danger, regionMute, regionMusic | M S | Chip lọc có số đếm. |
| `AcTooltip` | chữ + phím tắt | — | Trễ 400 ms, tắt trên mobile (dùng nhấn giữ). |
| `AcKbd` | phím | — | Hiển thị theo nền tảng: `Ctrl` (Win), `⌘` (mac). |
| `AcSnackbar` | thông tin, có hành động ("Hoàn tác"), cảnh báo | — | Đáy giữa preview (desktop) / trên thanh công cụ (mobile), 5 s; có hành động thì 8 s. |
| `AcBanner` | info / warning / danger trong panel | — | Có nút đóng và hành động. |
| `AcDialog` | xác nhận, form | — | Esc/Enter. Nút nguy hiểm không bao giờ là mặc định của Enter. |
| `AcSheet` | bottom sheet (nửa/toàn), side sheet | — | Có tay kéo 36 × 4; vuốt xuống đóng. |
| `AcProgress` | thanh, vòng, xác định/không xác định | — | Luôn kèm % và thời gian còn lại khi biết. |
| `AcEmptyState` | icon + tiêu đề + mô tả + 1–2 hành động | — | |
| `AcSkeleton` | hàng, ô lưới, dải ảnh thu nhỏ | — | Không nhấp nháy khi giảm chuyển động. |

### 8.2 Ứng dụng (mới — cần dựng)
| Component | Mô tả | Trạng thái |
|---|---|---|
| `ProjectCard` | Ảnh đại diện theo tỉ lệ, tên, thời lượng, tỉ lệ, sửa cuối; menu ⋯ (Đổi tên, Nhân bản, Xoá; đợt 3 thêm Xuất gói dự án…); đợt 3: dòng phụ có tên creator | M H F S; **thiếu file** (huy hiệu `warning`); **đang mở ở cửa sổ khác**; **phiên bản mới hơn** (khoá, cần cập nhật app); đợt 3: **◐ Từ gói** (media một phần) |
| `NewProjectPanel` | Chọn tỉ lệ 9:16 (mặc định) / 16:9 / 1:1 / 4:5 + nguồn (tệp, thư viện, link); đợt 3: `CreatorSelect` (mặc định "Không gắn", nhớ lần trước) | M F |
| `LinkInput` | Ô dán link nhiều dòng (≤ 20), nút Phân tích, phím Ctrl/⌘+L | M F L E |
| `LinkAnalyzeDialog` | Ảnh, tiêu đề, kênh, thời lượng, ngày đăng; chọn chất lượng + dung lượng; chỉ âm thanh; phụ đề có sẵn; ô xác nhận quyền (bắt buộc nếu chưa là kênh của team) + "đánh dấu kênh của team"; hành động sau khi tải | M L E; nút Tải vô hiệu tới khi tick xác nhận |
| `DownloadItem` | Mục hàng đợi tải F-062 | đang phân tích · chờ · đang tải (%, đã/tổng, tốc độ, còn lại) · tạm dừng · chờ mạng (đếm ngược thử lại) · hoàn tất (hành động) · lỗi (lý do cụ thể) · nguồn đã thay đổi (nút Cập nhật) · đã huỷ |
| `TaskCenter` | Popover liệt kê tác vụ nền: tải, nhận dạng, tách giọng, tách nhạc, sóng âm | Nút trên thanh tiêu đề có vòng tiến độ tổng + số |
| `MediaTile` | Ô kho media: ảnh, loại, thời lượng, huy hiệu "đang dùng" | M H S, đang tạo ảnh/sóng âm, lỗi (lý do) |
| `PreviewStage` | Khung canvas theo tỉ lệ, nền sân khấu, lớp vùng an toàn, lớp khung báo thiếu file | phát / dừng / scrub / thiếu file / chất lượng preview giảm (nhãn) |
| `TransportBar` | Timecode lớn, về đầu, lùi/tiến 1 khung, phát, tới cuối, lặp, tốc độ phát (*chờ Q-F007-2*), A-B (khi có tách), âm lượng nghe, vùng an toàn, toàn màn hình | |
| `TimelineToolbar` | Công cụ: Chọn (V) · Tắt tiếng từ (B) · Vùng nhạc (G); thao tác: Cắt, Xoá, Nhân bản; AI: Quét từ tục, Phụ đề tự động, Tách nhạc; Snap, zoom, chiều cao track | Công cụ đang bật hiển thị S + gợi ý dưới con trỏ |
| `TimeRuler` | Thước thời gian + đầu playhead + điểm vào/ra (I/O) | |
| `TrackHeader` | Mục 7.1 | M H S, đã tắt tiếng track, ẩn, khoá |
| `ClipVideo` | Dải ảnh + sóng âm + nhãn + chip đếm vùng + chip tách nhạc | M H S (viền `accent` 2 px), đang kéo (mờ 60% + bóng), thiếu file (gạch chéo `danger`), tắt tiếng cả clip (sóng âm phẳng mờ + icon), tốc độ ≠ 1x (chip "2x") |
| `ClipAudio` | Sóng âm + nhãn + đường fade | như trên + "nhạc thay thế" (chip `⇄`) |
| `ClipText` / `SubtitleSegment` | Nội dung rút gọn; phụ đề che chữ hiển thị "piu" | M H S, đang sửa |
| `Waveform` | Vẽ theo zoom, phản ánh âm lượng/tắt tiếng/vùng | đang tạo (dải xám sọc + "Đang tạo sóng âm…"), sẵn sàng |
| `MuteRegion` | Mục 2.3 | đã áp dụng (3 kiểu × 2 phạm vi × 2 nguồn), ước lượng, đang tách giọng, dự phòng toàn bộ, chọn, hover (hiện tooltip: từ, kiểu, N, phạm vi, nguồn) |
| `ProposalMarker` | Đề xuất F-053 | đã chọn, cần xem, bỏ qua, đang focus (đồng bộ với hàng trong danh sách) |
| `MusicRegion` | Mục 2.3 | tắt hẳn, giảm, có nhạc thay thế, lệch |
| `StemBand` | Dải tách nhạc F-056 | đang xử lý, xong, chưa tách phần mới, cần xử lý lại |
| `SnapGuide`, `TrimHandle`, `RegionHandle` | Mục 7.3 | |
| `OverviewBar` | Mục 7.4 | |
| `RegionInspector` | Panel thuộc tính vùng từ cấm: thời gian đầu/cuối (±10 ms), mục đích, kiểu xử lý, âm thay thế + nghe, N, phạm vi + trạng thái tách, mở rộng trái/phải, nghe thử/bản gốc, nhãn từ, nguồn, vùng trước/sau | Một vùng · nhiều vùng (giá trị khác nhau hiển thị "—") |
| `MusicRegionInspector` | Kiểu (Tắt hẳn/Giảm), mức %, fade 0–2000 ms, **Thay nhạc**, cảnh báo tắt cả giọng + gợi ý Tách nhạc | |
| `ReplacementSoundPicker` | Bộ âm thay thế: có sẵn (≥ 5, mặc định "Piu"), âm tự thêm (≤ 50), nghe, nhập (0,05–2,0 s), đổi tên, xoá | |
| `MusicPicker` | Nguồn: Gần đây · Nhạc của tôi · Trích từ clip · Thư viện online (*v2, hiện mờ "Sắp có"*) · Nhập tệp; nghe thử, tìm không dấu, lặp lại khi ngắn hơn vùng | |
| `StemMixer` | 3 thanh mức Giọng/Nhạc/Còn lại, thiết lập sẵn (Bỏ nhạc mặc định / Chỉ giữ giọng / Giảm nhạc), solo từng phần, A-B, ước tính thời gian, phạm vi cả clip/vùng | chưa xử lý, đang xử lý, xong, thiết bị không hỗ trợ |
| `ScanSetupDialog` | Phạm vi (clip đang chọn / toàn dự án), danh sách clip có checkbox (mặc định bỏ nhạc nền, clip tắt tiếng), trạng thái "đã nhận dạng, chỉ so khớp lại" | |
| `ReviewPanel` (F-053) | Thanh lọc + danh sách `ReviewRow` + chân áp dụng hàng loạt | đang quét, kết quả, không tìm thấy, danh sách rỗng, thiếu mô hình, lỗi bộ nhớ |
| `ReviewRow` | Checkbox, timecode, văn bản nghe được (tô chỗ khớp), ngữ cảnh 3 từ, mục từ cấm/biến thể, lý do cần xem, nghe gốc/nghe đã xử lý | chọn, chưa chọn, cần xem, đã áp dụng, đã có vùng, bỏ qua, focus |
| `LearnSuggestionRow` (F-065) | Văn bản (sửa được), số lần gặp, mẫu âm (nghe), nguồn, hành động | mới, chưa nhận ra chữ (bắt buộc nhập), đã thêm, bỏ qua |
| `SubtitleRow` | Số thứ tự, đầu–cuối, ô văn bản, đếm ký tự/giới hạn dòng, từ đã che, từ cần xem | M F (đang sửa) E (vượt giới hạn) S (đang phát) |
| `SubtitleStylePanel` | Font, cỡ, màu, viền, bóng, nền, vị trí, preset | |
| `ExportDialog` | Tuỳ chọn F-023 + **danh sách kiểm tra trước khi xuất** | thiết lập, đang xuất, xong, lỗi, đã huỷ |
| `PreflightItem` | Một dòng kiểm tra: ok / cảnh báo / chặn + hành động ("Mở duyệt", "Chờ tách xong") | |
| `LayoutButton` (F-064) | Nút "Bố cục" trên thanh tiêu đề màn hình dựng (phím `Ctrl`+`B`), mở chế độ Bố cục cho clip đang chọn | M H F D (không có clip video/ảnh được chọn) S |
| `SourceRegionBox` (F-064) | Khung vùng nguồn vẽ trên khung gốc: màu nhận diện riêng (5 màu `layout1…5`), tên, 8 tay nắm, kích thước px nguồn | M H S, đang kéo, chồng vùng khác, quá nhỏ (< 5%) |
| `LayoutLayer` (F-064) | Lớp vùng trên canvas: viền màu nhận diện khi chọn, bo góc, viền, tay nắm scale (giữ tỉ lệ), chỉ báo ra ngoài khung | M S, ẩn, ra ngoài khung |
| `RegionListItem` (F-064) | Hàng vùng: chấm màu, tên sửa được, kích thước, nút ẩn/hiện, lật ngang, nhân bản, xoá, tay kéo để thả vào canvas/ô mẫu | M H S, đang kéo, chưa gán lên canvas |
| `LayoutTemplateTile` (F-064) | Ô mẫu bố cục (sơ đồ thu nhỏ) | M H S, không áp dụng cho tỉ lệ hiện tại (D) |
| `PresetRow` (F-064) | Ảnh xem trước, tên, creator, ngày sửa; Áp dụng / ⋯ (đổi tên, nhân bản, cập nhật từ clip này, xuất, xoá) | M H S, cảnh báo khác tỉ lệ |
| `ApplyPresetDialog` (F-064) | Chọn clip đích (đang chọn / nhiều clip / mọi clip video), tóm tắt số clip bị bỏ qua, hỏi tỉ lệ khi khác | |

### 8.3 Ứng dụng — bổ sung đợt 2 (cần dựng)
| Component | Mô tả | Trạng thái | Mockup |
|---|---|---|---|
| `ClipInspector` | Panel phải 320 khi chọn clip; tab theo loại clip (Hình · Âm thanh · Tốc độ · Chữ), tab không áp dụng thì ẩn; mobile là bottom sheet đỉnh 545 pt | một clip · nhiều clip (giá trị khác nhau "—") | `clip-inspector.html` |
| `TransformBox` | Khung chọn trên preview/canvas: 8 tay nắm + tay nắm xoay, phần ra ngoài khung vẽ mờ 20%, nhãn số nổi khi kéo; mobile tay nắm tròn 14 pt, vùng chạm 44 | M, đang kéo, hút (SnapGuide), ngoài khung | `clip-inspector.html`, `thumbnail.html` |
| `CropOverlay` | Chế độ crop: toàn nguồn, phủ tối 55% ngoài vùng, lưới 3×3, chip tỉ lệ (Tự do, Gốc, 9:16, 16:9, 1:1, 4:5, 3:4), Đặt lại / Huỷ / Xong | M, chạm giới hạn 5% (nhãn cam) | `clip-inspector.html` C4 |
| `SpeedControl` | `SpeedPresetGrid` 4 × 2 (0,25x…30x) + ô số 0,1–100x + thanh trượt log + Giữ cao độ + thời lượng trước → sau + `FitDurationRow` *(sửa 2026-12-24, xem 8.8)* | M, kẹp giới hạn (snackbar), vô hiệu khi chọn nhiều | `m2-inspector.html` S1, P1 |
| `TextStylePanel` | Nội dung (đếm ký tự), font, cỡ, B/I/U, chữ hoa, căn, khoảng cách, màu + HEX + trong suốt, viền, bóng, nền chữ (theo từng dòng), sao chép/dán kiểu; dùng chung cho chữ, phụ đề (SubtitleStylePanel), thumbnail | M, nhóm thu gọn | `clip-inspector.html` C3, `thumbnail.html` |
| `FontPicker` | ~~Popover tìm không dấu…~~ — **đã thay bằng bản 8.7** (2026-12-17) | — | `font-picker.html` |
| `ColorSwatchRow` | Ô màu 20 × 20 (mobile 30, vùng chạm 44) + HEX | M S | các panel chữ |
| `BannedWordTable` / `BannedWordRow` | Bảng mục từ cấm: bật/tắt, mục + biến thể, cờ, không dấu, nguồn (◆ Học được viền `info`), số mẫu âm | M H S, đang tắt, cảnh báo không dấu | `banned-words.html` A1 |
| `BannedWordDetail` | Panel 400: nội dung (lưu ngay, "✓ Đã lưu"), chip biến thể ≤ 10, cờ, khớp không dấu + cảnh báo, danh sách `SampleRow` | M, lỗi nhập (C1) | `banned-words.html` A1 |
| `SampleRow` | Mẫu phát âm: nghe, độ dài, nguồn dự án · thời điểm (nhấp để nhảy tới), xoá | M, đang phát | `banned-words.html` |
| `LearnedDataPanel` | Công tắc tự học + 4 thẻ thống kê + seg Gợi ý / Học được / Đã bỏ qua + thanh duyệt hàng loạt + "Xoá toàn bộ dữ liệu đã học…" | rỗng, tự học tắt, gần giới hạn mẫu | `banned-words.html` A2 |
| `ImportSummaryDialog` | Gộp/Thay thế + tổng kết (thêm, trùng, dòng lỗi kèm số dòng) | chọn, kết quả, lỗi tệp | `banned-words.html` C2 |
| `MusicLibraryList` / `MusicItem` | Hàng bài nhạc 44: nghe tại chỗ, tên, thời lượng, nguồn, giấy phép, yêu thích; hàng chọn mở rộng (tua, ghi chú giấy phép, thêm tại playhead) | M H S, đang phát | `music.html` A1 |
| `ExtractAudioDialog` | Nguồn (clip/tệp), sóng âm lớn với cờ I/O, ô thời gian ±10 ms, fade vào/ra, tên, lưu ý quyền; nút chính đổi theo nơi mở | thiết lập, đang trích, lỗi (không có âm, hết dung lượng) | `music.html` A2 |
| `MusicPicker` (đầy đủ) | Bản hộp thoại của MusicPicker đợt 1: điều hướng nguồn trái, cột "khớp vùng", thanh so độ dài bài/vùng, Lặp lại, Nghe thử với vùng | như đợt 1 | `music.html` A3 |
| `StemMixer` (panel) | Bản panel phải của StemMixer đợt 1 + danh sách vùng tách + trộn mép; các trạng thái C1–C3 | chưa xử lý (xác nhận > 2 phút), đang, xong, cần xử lý lại, chưa tách phần mới, không hỗ trợ, thiếu mô hình | `music.html` |
| `ThumbnailEditor` | Chế độ toàn cửa sổ: phương án + mẫu (trái), canvas (giữa), lớp + thuộc tính (phải), `FrameGrabBar` (đáy) | — | `thumbnail.html` A1 |
| `ThumbCanvas` | Canvas 1280×720 / 1080×1920 / 1080×1080, hút, lưới, lớp phủ "vùng hay bị che", chỗ trống mẫu nét đứt | M, lớp ra ngoài, ô trống | `thumbnail.html` |
| `LayerList` / `LayerRow` | ≤ 20 lớp: loại, tên, ẩn, khoá, kéo đổi thứ tự | M H S, ẩn, khoá | `thumbnail.html` |
| `FrameGrabBar` | Khung gốc / đã dựng, ±1 khung, ±1 giây, timecode, Thêm làm lớp ảnh, Đổi khung cho lớp ảnh, dải khung hình dự án, chỗ chừa mốc F-067 | M, đổi khung vô hiệu | `thumbnail.html` A1 |
| `VariantTile` / `TemplateTile` | Phương án (★ đã chọn) và mẫu bố cục (sơ đồ) — `TemplateTile` dùng chung hình thức với `LayoutTemplateTile` | M H S | `thumbnail.html` |
| `ThumbCompareView` | 2–6 phương án ở 168 / 360 px / cỡ thật, nền tối/sáng, chọn ★ | — | `thumbnail.html` A2 |
| `ThumbExportDialog` | Chọn phương án, JPG/PNG, chất lượng, giới hạn dung lượng, thư mục, tên tệp, cảnh báo | thiết lập, đã giảm chất lượng, vẫn vượt, PNG vượt | `thumbnail.html` C1–C2 |
| `ComingSoonBlock` | Khối nét đứt mờ 60% + chip "Sắp có · v2", không nhận tương tác, có nhãn đọc màn hình "Sắp có" | — | `thumbnail.html`, `music.html`, `settings.html` |
| `SettingsShell` / `SettingRow` | Nav trái 248 + nội dung; hàng: tiêu đề, mô tả, điều khiển phải; mobile: danh sách nhóm bo góc 12, hàng 52 pt | M, vô hiệu (v2), khoá (ví dụ Chỉ Wi-Fi trên điện thoại) | `settings.html` |
| `StorageBreakdown` | Thanh xếp chồng theo loại dữ liệu + hàng có dung lượng và hành động (Dọn…, Mở) | — | `settings.html` C5 |
| `EncoderOption` | Thẻ chọn một (radio card) trong nhóm Bộ mã hoá: radio + tiêu đề + mô tả 1–2 dòng về tốc độ/chất lượng; viền `ac` + nền `acs` khi chọn; desktop 2 thẻ cạnh nhau, mobile 2 thẻ cạnh nhau cao ≥ 48 pt (sheet Xuất) hoặc hàng 52 pt (Cài đặt); `←/→` đổi lựa chọn | M, chọn, vô hiệu (máy không hỗ trợ, kèm lý do) | `export.html`, `settings.html` C8 |
| `ModelRow` | Mô hình AI: dùng cho tính năng nào, dung lượng, trạng thái Đã cài / Chưa tải / Đang tải (%) / Không hỗ trợ / Sắp có | các trạng thái nêu | `settings.html` C6 |

### 8.4 Ứng dụng — bổ sung đợt 3 (2026-12-05, cần dựng)
Không thêm token màu mới; mọi trạng thái mới có icon/chữ đi kèm màu (N6).

| Component | Mô tả | Trạng thái | Mockup |
|---|---|---|---|
| `ExportPackageDialog` (F-073) | Hộp thoại 640 (mobile: sheet) — thông tin dự án, 2 `PackageTypeOption`, nơi lưu + dung lượng trống, tên tệp, danh sách `PreflightItem`, lưu ý riêng tư; chuyển sang tiến độ → xong/lỗi trong cùng hộp thoại (mobile: trang toàn màn hình) | thiết lập, có mục chặn (nút chính vô hiệu), đang xuất, chạy nền, xong, lỗi, bị gián đoạn | `project-package.html` A1, B1, B2, C1–C5 |
| `PackageTypeOption` (F-073) | Thẻ radio cùng hình thức `EncoderOption` + dòng dung lượng ước tính (mono 15). Desktop 2 thẻ cạnh nhau; mobile xếp dọc, cao ≥ 64 pt | M, chọn, vô hiệu (dự án media một phần → "Đầy đủ"), đang ước tính (skeleton số) | `project-package.html` A1, B1, C5 |
| `ImportPackageDialog` (F-073) | Hộp thoại 600 (mobile: sheet) — gói (tên, loại, nhãn dữ liệu đặc biệt), "Xuất từ …", media, dung lượng cần, creator, nơi lưu media (chỉ máy tính), kiểm tra; tiến độ; tổng kết + xung đột preset creator | đang kiểm tra, xác nhận, chặn (thiếu chỗ / gói mới hơn / không hợp lệ / hỏng), đang nhập, hỏng một số media (hỏi), tổng kết | `project-package.html` A2, B3, C6–C10 |
| `PackageDropOverlay` | Lớp phủ khi kéo tệp gói vào cửa sổ Dự án: viền nét đứt `accent` 2 px + "Thả để nhập gói dự án" | — | `project-package.html` C14 |
| `ProjectInfoPopover` | Thông tin dự án: tên, **creator** (`CreatorSelect`), khung/fps, nguồn gốc (nhập từ gói, media một phần), "Phần không hỗ trợ trên máy này (n) ›", Xuất gói. Desktop mở từ nút ▾ cạnh tên dự án (bấm chữ tên vẫn là sửa tên); mobile nút ⓘ | M, có phần không hỗ trợ | `project-package.html` C11 |
| `CreatorSelect` | `AcSelect` danh sách creator: "Không gắn" · creator (logo nhỏ + tên) · "＋ Thêm creator…" | M F; danh sách rỗng | `home.html` A, C2; `project-package.html` C11 |
| `PresetSourceLine` | Dòng chữ `caption` dưới thiết lập vùng mới: "Đổi cho đợt này" / "Theo preset creator X" / "Theo mặc định chung" (F-051 4c) | 3 nguồn | `mute-review.html` A, C4 |
| `UnsupportedDataNotice` | Sheet/hộp thoại một lần: "Phần chỉ có trên máy tính" — liệt kê phần không có và phần vẫn dùng được; xem lại trong `ProjectInfoPopover` | — | `project-package.html` B4 |
| `PartialMediaChip` / `PartialMediaLimit` | Chip "◐ Media một phần" dưới tên dự án / trên thẻ dự án ("◐ Từ gói"); khi trim: phần đệm còn lại sọc chéo mờ, vạch giới hạn `warning` 3 px + snackbar | M, chạm giới hạn | `project-package.html` B4, C13; `home.html` A |
| `BannedMusicTable` / `BannedMusicRow` (F-058) | Bảng: trạng thái (⊘ Cấm `danger` / ↺ Đã gỡ cấm viền / Bình thường chữ), bài + nghệ sĩ, nguồn, thay đổi gần nhất (thời điểm mono + người · máy), có tệp trên máy | M H S | `music.html` D1, DM1, DC6 |
| `ChangeHistoryList` (F-058 7c) | Dòng thời gian dọc: chấm 10 px (đỏ = cấm, xanh = gỡ cấm) + chữ trạng thái, thời điểm tới giây, người · máy, nền tảng/ngày, lý do; nhãn cam "kiểm tra giờ" khi bất thường | M, rỗng ("Chưa có thay đổi trạng thái") | `music.html` D1, DM2 |
| `UnbanDialog` / `BanDialog` (F-058) | Xác nhận gỡ cấm (câu cảnh báo team nguyên văn, lý do 0–500) / đánh dấu bị khiếu nại (nền tảng, ngày, ghi chú); khi chưa đặt tên có thêm ô "Tên của bạn" bắt buộc | chưa có tên (nút chính vô hiệu), sẵn sàng | `music.html` DC1, DC2, DM3 |
| `MergeSummaryDialog` | Tổng kết nhập gộp: thêm, cập nhật, mới bị cấm, được gỡ cấm, xung đột, dòng lỗi + số dòng, thời điểm bất thường (dùng cùng khung `ImportSummaryDialog`) | có / không có thay đổi, lỗi tệp | `music.html` DC4 |
| `SceneStrip` (F-071) | Dải "Cảnh" cao 28 (mobile 30) trên track chính: đoạn có nhãn "Loại · mức", vạch màu trên 2 px (nói = `info`, b-roll = `text3`, teaser/timelapse = màu track overlay), tam giác trắng ◤ = đặt tay | tự nhận, đặt tay, đang nhận dạng (sọc chạy) | `music.html` E1, EM1 |
| `VolumeKeyframeLine` (F-071) | Đường âm lượng 1,5 px `text1` trên clip nhạc, điểm 7 px (mobile 8 pt, vùng chạm 44); điểm chọn 10 px `accent` viền nền; điểm sửa tay = vòng rỗng; Alt+nhấp thêm điểm, kéo dọc = mức, Del xoá | M, chọn, sửa tay, mức &lt; 0,1 (viền `warning`) | `music.html` E1, EM1, EC3 |
| `SceneVolumePanel` (F-071) | Nội dung panel phải 320 / sheet: trạng thái, bảng mức (chỉ xem, có nguồn), cảnh ở playhead (đặt tay), điểm đang chọn, Áp lại, Xoá toàn bộ điểm | chưa áp, đang tìm đoạn nói, đã áp, cảnh đã thay đổi | `music.html` E1, EM1, EC1–EC2 |
| `RewriteNeededTag` (F-068/F-069, v2) | Nhãn `warning` "✎ Cần viết lại" trên ô phương án, hàng lớp chữ, banner tab Chữ; mất khi người dùng sửa chữ | có / không | `thumbnail.html` C9 |

### 8.5 Ứng dụng — bổ sung đợt 4 (2026-12-05, Tự dựng talkshow F-063, chỉ máy tính)
Không thêm token màu. Phân loại buổi live dùng màu có sẵn + hoạ tiết: nói chuyện = `info` 38% + vạch trên; chơi game = sọc chéo `surface3`/`surface2`; xem vlog = chấm; chuẩn bị = `surface4`.

| Component | Mô tả | Trạng thái | Mockup |
|---|---|---|---|
| `TalkshowWorkspace` | Chế độ toàn cửa sổ: thanh tiêu đề (đổi buổi live, Chạy lại bộ quy tắc, Tạo dự án) + nội dung theo bước | thiết lập, phân tích, duyệt | `talkshow-auto.html` A1–A3 |
| `SessionList` / `SessionRow` | Cột "Buổi live" 280: tên theo ngày live (mono), trạng thái | chờ bắt đầu, đang phân tích (%), đang chờ, sẵn sàng duyệt, đã tạo dự án, không có câu hỏi (`warning`), lỗi (`danger`) | A1, A2 |
| `AnalysisProgressCard` | % tổng, còn lại, 5 bước (✓ / đang chạy / chờ; "dùng lại"), dải phân loại lấp dần, Chạy nền / Huỷ | đang chạy, lỗi, đã huỷ | A2, C4, C5 |
| `ProposalList` / `ProposalRow` | Tab Đề xuất / Ngắn — cân nhắc / Đã loại; hàng 64: checkbox, số, câu hỏi 2 dòng, thời điểm nguồn, thời lượng, `ProposalFlag`; tab Đã loại có lý do + Khôi phục | chọn, không chọn, đang xem, đã xem, đã loại | A3, C6 |
| `ProposalFlag` | Tag viền + glyph + chữ: ⏱ dài hơn 3 phút, ⇥ mép cuối chạm câu kế, ? câu hỏi không rõ (`warning`); ⊘ gợi ý loại (`info`); ♪ bài hát, ✂ đoạn bỏ (trung tính); ✎ đã chỉnh tay | — | C7 |
| `QuestionTextEditor` | 2 ô dòng có đếm ký tự theo giới hạn hồ sơ, tên riêng đã sửa gạch chân chấm `info`, câu nghe được, "Về đề xuất" | M F E (vượt giới hạn), trống (clip thủ công — ~~bắt buộc nhập~~ **không bắt buộc, hiện nút ✦ Autocut highlight** — đợt 5, DQ-33 đóng) | A3, C9 |
| `DropSegmentRow` / `DropSegment` | Đoạn bỏ: hàng thời gian + lý do + nghe + xoá; trên sóng âm là sọc chéo có nhãn | M S | A3 |
| `SessionOverviewLane` | Tầng Cả buổi: dải phân loại, vạch đề xuất (chọn / không chọn / ngắn / đã loại), ngoặc phạm vi nói chuyện chính kéo được, khung nhìn | M, đang kéo ngoặc | A3 |
| `ProposalDetailLane` | Tầng Chi tiết: sóng âm nguồn, ngoài clip phủ tối, khung biên accent + 2 tay nắm (snap theo từ), đoạn bỏ, dải chữ nhận dạng | M, kéo mép, kéo chọn tạo đoạn bỏ | A3, C9 |
| `EdgeLoupe` | Ô kính lúp ±3 s quanh một mép: từng từ có mốc (từ bị bỏ in nghiêng mờ, từ câu kế viền nét đứt), vạch mép, ▾ điểm trũng năng lượng, đệm tới chữ đầu/cuối, ±10 ms, Nghe | M, mép chạm câu kế (từ viền `warning` + banner), đang tinh chỉnh | A3, C10 |
| ~~`HighlightPanel`~~ → `SubclipPanel` (8.6) | *Đợt 5:* thay bằng panel "◧ Clip con" dùng chung. Biến thể "◧ Phần" (chia phần, dự án `_Full`) giữ nguyên | — | A4, C11 |
| ~~`BatchExportDialog`~~ → `SubclipExportDialog` (8.6) | *Đợt 5:* thay bằng hộp thoại Xuất dùng chung; `ContactSheet` giữ, chuyển vào tổng kết của hộp thoại mới | — | B3 (thẻ trỏ) |
| `SourceReplacedDialog` | Nguồn bị thay: độ lệch, số mục đã dời, Hoàn tác dời / không xác định được → Liên kết lại / Mở như hiện tại | xác định được, không | B5 |

### 8.6 Ứng dụng — bổ sung đợt 5 (2026-12-05, F-074 clip con · Autocut highlight · xuất chọn lọc · xuất trên điện thoại)
Không thêm token màu. Glyph ✦ = do Autocut tạo/đặt. Trạng thái xuất luôn có chữ + glyph + viền (N6).

| Component | Mô tả | Trạng thái | Mockup |
|---|---|---|---|
| `SubclipBand` | Dải "Clip con" trên cùng timeline (cao 36 desktop / 32 mobile, header nền `surface1`, không phải track): khối clip con (glyph trạng thái + mã HL + title rút gọn), đoạn chọn chưa thành clip con (khung nét đứt `accent` + thời lượng + nút "✦ Autocut highlight" / "＋ Clip con" khi rộng ≥ 300 px), vạch sáng 3 px ở mép đã nắn; kéo vùng trống = chọn đoạn, kéo mép khối = đổi ranh giới | thường, chọn, đoạn chọn mới, đang Autocut (sọc chạy), chồng (đỏ nhạt) | `editor.html` E1, E2, EM1–EM4 |
| `RangeSelectionOverlay` | Lớp phủ dọc `accent` 7% + 2 viền 1 px xuyên mọi track cho đoạn chọn / clip con đang chọn; mobile kèm 2 tay nắm kẹo mút | — | E1, E2, EM1 |
| `SubclipPanel` / `SubclipRow` | Panel rail "◧ Clip con" (mọi dự án; thay `HighlightPanel`): tiêu đề + ⋯ (Đánh số lại…, Chọn mọi clip con) + "⇪ Xuất…"; lọc Tất cả / Cần xuất; hàng = mã HL · vị trí → thời lượng · `SubclipStatusTag` / title đầy đủ (xuống dòng) / cờ; chân "＋ Tạo clip con từ vùng chọn". Mobile: trang toàn màn hình | M H S, đang Autocut, rỗng | E1, E2; `talkshow-auto.html` A4 |
| `SubclipStatusTag` | Thẻ viền: Chưa xuất (`text2`/viền `borderStrong`) · ✓ Đã xuất (`success`) · ↻ Đã sửa sau khi xuất (`warning`, nơi hẹp: "↻ Đã sửa") · ! Lỗi lần trước (`danger`) | 4 trạng thái | E3h; `subclip-export.html` A1 |
| `HlCode` | Mã HLxx mono: chữ liền = đã khoá; gạch chân nét đứt `text3` + chữ `text2` = tạm (tooltip "Chưa xuất — mã còn đổi theo thứ tự timeline") | khoá, tạm | E2, E3h |
| `SubclipFlag` | Thẻ viền + glyph + chữ: ? Không thấy câu hỏi · ⇹ Mép có thể cắt chữ · T Chưa có chữ tiêu đề · ⇿ Chữ tiêu đề dài — nên rút gọn *(2026-12-16, mục 13.6)* · ∿ n từ tục chờ duyệt (`warning`); ⇤⇥ Mép đã nắn (`info`); ∅ Không có lời nói · ≡ Nhiều câu hỏi · ▯ Có khoảng trống (trung tính); ! Thiếu media (`danger`) | — | E3g |
| `AutocutButton` | Nút chính "✦ Autocut highlight" (tooltip kèm phím) ở panel phải, khung đoạn chọn, thanh công cụ timeline (nhóm AI), menu chuột phải, thanh ngữ cảnh mobile (44 pt), panel chi tiết đề xuất F-063; kèm dòng nguồn lời nói + công tắc "Nắn mép" | M H F D (không có đoạn/clip con) L | E1, EM1; `talkshow-auto.html` C9 |
| `AutocutProgress` | Thẻ các bước (`StepRow`: ✓ / đang chạy / chờ) + % + "Huỷ — clip con giữ nguyên"; biến thể nhận dạng đoạn ± 5 s có thời gian còn lại; biến thể nhiều clip "i/n" | đang chạy, nhận dạng, nhiều clip | E3a, E3b, E3f, EM2 |
| `AutocutResultCard` | "✦ Autocut xong · thời gian · 1 bước hoàn tác" + dòng kết quả (chữ + Sửa, format, mép ± s + Nghe, từ tục + Mở duyệt, cờ) + Chạy lại / Hoàn tác; mobile là sheet với hàng 44 pt | đủ, có cờ, Android không nhận dạng (khung chữ trống + banner) | E2, EM3, EM4 |
| `SubclipInspector` | Panel phải khi chọn clip con: mã, trạng thái, title (F2; "✦ do Autocut đặt"), khoảng thời gian, `AutocutResultCard` nếu có | M, chưa Autocut, sau Autocut | E2 |
| `SubclipExportDialog` | Hộp thoại Xuất dùng chung 760 (mobile: sheet): seg Cả dự án / Các clip con; chọn nhanh (Cần xuất — mặc định, Tất cả, Bỏ chọn); `SubclipExportRow` (ô chọn · mã · title + dòng phụ · dài · vị trí · trạng thái); `FileNamePatternField`; số bắt đầu; thư mục; thiết lập chung; `PreflightItem`; tiến độ → tổng kết trong cùng hộp thoại | thiết lập, chọn 0 (nút vô hiệu), đang xuất, chạy nền (desktop), xong, lỗi, đã huỷ | `subclip-export.html` A1, A2, B1 |
| `FileNamePatternField` | Ô mẫu tên có biến dạng thẻ (`acs`/`accent`), "＋ Biến ▾", dòng "Ví dụ" mono | M F E (rỗng → dùng `{HL}`) | A1 |
| `ExportQueueRow` | Hàng hàng đợi: biểu tượng (✓ / đang chạy / chờ / ✕), "HLxx · title", tên tệp mono (xuống dòng) hoặc % riêng, hành động (Huỷ clip này / Bỏ / ▶) | xong, đang chạy, chờ, lỗi, huỷ, bỏ qua | A2, B2, B4, B5 |
| `ExportResumeBanner` | Banner "Tiếp tục xuất (x/n xong)" + câu giải thích khi mở lại app sau tạm dừng (iPhone, app chưa bị iOS đóng) | tự tiếp tục, dự án đã đổi (hỏi) | B4, C14 |
| `ResumeExportPrompt` *(2026-12-07)* | Hộp thoại giữa màn hình 342 (mobile) "Xuất chưa xong": tên dự án, thời điểm tạm dừng, danh sách đã xong / còn lại, nút dọc 48 pt **Tiếp tục xuất n clip** (chính) / **Huỷ**; thêm dòng cảnh báo nếu dự án đã đổi. Hiện ngay khi mở app nếu iOS đã đóng app lúc đang tạm dừng xuất | lô clip con, một video, dự án đã đổi | `subclip-export.html` B6 |
| `EncoderFallbackNotice` *(2026-12-07)* | Dòng `PreflightItem` cảnh báo (`warning`) trên tiến độ và ở màn hình xong: "Bộ mã hoá phần cứng gặp lỗi ở x% — đã tự chuyển sang bộ mã hoá phần mềm"; tiêu đề phụ đổi thành "Phần mềm (Chất lượng cao)"; trong lô: dòng phụ ở hàng + đếm ở tổng kết | đang xuất, xong, trong lô | `export.html` B, C4; `subclip-export.html` C16 |
| `AppExpiryBanner` *(2026-12-07)* | Banner đầu màn hình Dự án trên iPhone (cài bằng tài khoản Apple miễn phí): "App sắp hết hạn — cài lại trong n ngày" + "Cách cài lại ›" + ✕ (44 pt, ẩn đến hôm sau). Hiện khi còn ≤ 2 ngày; ngày cuối đổi `danger`, không ẩn được | ≤ 2 ngày, ngày cuối | `home.html` C4 |
| `PackageCleanupPrompt` *(2026-12-07)* | Khung trong tổng kết nhập gói trên điện thoại: "Xoá tệp gói để giải phóng x GB?", đường dẫn tệp, nút "Giữ lại" / "Xoá tệp gói" (chữ `danger`); không có quyền xoá → "Mở trong Tệp" | gợi ý, đã xoá, không có quyền | `project-package.html` B5 |
| `ExportProgressChip` | Nút Xuất trên thanh tiêu đề đổi thành chip "⇪ i/n · %" khi có lô đang chạy; banner tương ứng ở màn hình Dự án; chạm = mở hàng đợi | — | C15 |
| `NotificationCopy` (đặc tả chữ, không phải widget) | iPhone: một thông báo cục bộ "Xuất tạm dừng — mở app để tiếp tục" + "tên dự án · x/n clip đã xong". Android: thông báo tiến trình "Clip i/n — HLxx title", % cả lô, còn lại, Tạm dừng / Huỷ; kết thúc "Đã xuất x/n clip" / "Xuất lỗi · tên". Không Live Activity cho iPhone | — | `subclip-export.html` B3, C12, C13 |

**Phím đợt 5 (đã duyệt 2026-12-07 — DQ-34):** `Ctrl/⌘`+`Shift`+`H` Autocut highlight · `Ctrl/⌘`+`Shift`+`N` Tạo clip con từ đoạn chọn · `Ctrl/⌘`+`Shift`+`E` Xuất các clip con. Dùng lại: `I`/`O`/`Alt`+`X` (đoạn chọn), `F2` (đổi title), `Delete` (xoá clip con khi panel có focus). Luồng: `flows/F-074-clip-con-autocut-highlight-xuat-chon-loc.md`.

**Phím trong chế độ Tự dựng talkshow** (thuộc mục 8.5; không thêm phím toàn cục; dùng lại nghĩa đã duyệt): `↑`/`↓` đề xuất trước/sau · `X` chọn/bỏ · `Space` phát clip (nhảy qua đoạn bỏ) · `I`/`O` mép đầu/cuối tại playhead · `E` đổi mép · `Alt`+`←`/`→` ±10 ms · `P` nghe mép · `Delete` thêm/xoá đoạn bỏ · `F2` sửa chữ câu hỏi · `Ctrl/⌘`+`Enter` Tạo dự án. Chi tiết: `flows/F-063-tu-dung-talkshow.md` mục 6.

### 8.7 Ứng dụng — bổ sung đợt 6 (2026-12-17, F-015 mục 2a chọn font · kiểu phụ đề highlight)
Không thêm token UI. Cờ font dùng `warning` + glyph + chữ (N6). Bộ chọn font dùng chung cho **mọi** chỗ chọn font: tab Chữ (F-015), Kiểu phụ đề (F-036, gồm `hl_sub_karaoke_v1`), chữ tiêu đề clip con (F-074 4b), chữ thumbnail (F-066). Thay C6 "Bộ chọn font" cũ trong `clip-inspector.html`. Luồng: `flows/F-015-chon-font.md`; mockup: `screens/font-picker.html`.

| Component | Mô tả | Trạng thái | Mockup |
|---|---|---|---|
| `FontField` | Ô font trong panel thuộc tính: tên font **vẽ bằng chính font đó** (cỡ 13) + nhãn nguồn nhỏ ("App" / "Máy") + ▾; nhấp/Enter/chạm = mở `FontPicker`. Kèm `FontWeightSelect` ngay dưới. Khi lớp dùng font thay thế: tên gốc gạch ngang `text3` + "→ Be Vietnam Pro" + `FontFlagChip` "Font thay thế"; khi font thiếu dấu: `FontFlagChip` "Thiếu dấu" | thường, hover, focus, font thay thế, thiếu dấu, nhiều lớp khác font ("— nhiều font —") | `font-picker.html` A, C5, C6 |
| `FontPicker` | **Vừa / Rộng / Lớn (≥ 600, mục 6.1 — có panel phải):** **trang con trong panel phải** (rộng bằng panel, cao hết panel; đầu trang "‹ Chữ · Chọn font") — không nổi đè preview (N1), preview cập nhật khi thử. Nơi gọi không có panel phải (hộp thoại thumbnail F-066) → popover 360 × tối đa 560 neo dưới `FontField`. **Gọn (< 600, điện thoại dọc):** sheet cao 60% màn hình (preview vẫn thấy phía trên để xem thử), kéo lên được 92% (khi đó preview bị che — chỉ để tìm nhanh). Gồm: ô tìm (focus sẵn trên desktop), seg "Xem trước: Câu mẫu / Chữ đang chọn", danh sách ảo hoá theo nhóm (`FontGroupHeader`), chân "Nguồn: n font của app · m font trên máy" | M, đang quét font máy (dòng ↻ nhỏ ở header nhóm), tìm không thấy, iOS không có font máy (nhóm ẩn, không lỗi), thử font (preview đổi) | A, B1, B2, C1–C4 |
| `FontGroupHeader` | Header dính (sticky) 28 px: "Gần đây" (≤ 5) · "Font của app" (16) + các nhóm con (Đậm dày · tiêu đề / Không chân / Có chân / Viết tay / Trang trí · gothic) · "Font trên máy (m)" + nút ↻ "Làm mới" (desktop) | thường, đang quét | A |
| `FontRow` | Hàng 52 px desktop / 60 pt mobile: dòng 1 tên font (UI font, `text1` 12,5) + thẻ nguồn (chỉ khi trùng tên giữa app/máy) + số độ đậm ("3 độ đậm", `text3`); dòng 2 **xem trước bằng chính font đó** cỡ 20 px, cắt "…" phải; font thiếu dấu → ký tự thiếu trong dòng xem trước vẽ bằng font dự phòng, **tô `warning` + gạch chân chấm**, cuối hàng `FontFlagChip`. Font máy tên không phải Latin / trùng họ → dòng 1 thêm tên kiểu và tên tệp `text3` | thường, hover (= thử), đang chọn (✓ + nền `accentSoft`), focus bàn phím, đang tải xem trước (thanh xương `surface3` ≤ 1 s), thiếu dấu, khớp tìm (đoạn khớp in đậm) | A, C1, C2 |
| `FontWeightSelect` | Danh sách thả các **độ đậm font có**: "Đậm · 700", "Rất đậm · 800"… (tên tiếng Việt + số, mỗi mục vẽ bằng chính độ đậm đó). Tên chuẩn: 100 Rất mảnh · 200 Mảnh hơn · 300 Mảnh · 400 Thường · 500 Vừa · 600 Đậm vừa · 700 Đậm · 800 Rất đậm · 900 Đen. Font 1 độ đậm → hiển thị vô hiệu kèm "Font chỉ có 1 độ đậm". Đổi font thiếu độ đậm cũ → tự lấy gần nhất (ưu tiên đậm hơn khi cách đều) + toast "Đã đổi độ đậm 800 → 700 (font không có 800)" | M, vô hiệu, tự đổi | C3 |
| `FontFlagChip` | Thẻ viền `warning` 20 px: **"Ă! Thiếu dấu"** (font thiếu chữ có dấu) · **"⇄ Font thay thế"** (font gốc không có trên máy); tooltip/nhấn giữ nêu chi tiết (số ký tự thiếu + ví dụ ≤ 10; hoặc tên font gốc). Xuất hiện ở `FontRow`, `FontField`, nhãn clip chữ trên timeline (glyph "Ă!" / "⇄" khi clip ≥ 40 px), `SubclipFlag` (F-074) và `PreflightItem` khi xuất | 2 loại | A, C5, C6 |
| `MissingGlyphDialog` | Hộp thoại 420 khi **xác nhận** font có cờ: "Font này thiếu 37 chữ có dấu tiếng Việt (ặ, ỗ, ỹ…) — các chữ đó sẽ hiện bằng font khác" + dòng xem trước câu mẫu (ký tự thiếu tô `warning`); nút **Chọn font khác** (mặc định, Esc) / **Vẫn dùng** (Enter khi focus). Mỗi lần chọn hỏi 1 lần | — | C4 |
| `MissingFontsNotice` | Snackbar dài (không tự ẩn đến khi bấm) khi mở dự án thiếu font: "Dự án dùng 2 font không có trên máy này: Kenh B Display, Tieu De Sans — 5 lớp chữ đang hiển thị bằng font thay thế" + **Xem** + ✕. Xem lại sau: Thông tin dự án (▾ cạnh tên dự án, DQ-23) › "Font trong dự án" | — | C6 |
| `ProjectFontsDialog` | "Font trong dự án": bảng font đang dùng (tên · nguồn App/Máy · số lớp · trạng thái ✓ Có trên máy / ⇄ Thiếu → đang thay bằng …); với font thiếu: **"Thay font thiếu bằng…"** (mở `FontPicker`, 1 bước undo) và "Chọn các lớp" (chọn trên timeline) | đủ, có font thiếu | C7 |
| `SubtitleStyleCard` | Thẻ kiểu phụ đề trong panel Phụ đề › Kiểu phụ đề: ảnh thu nhỏ 9:16 + tên kiểu ("Phụ đề highlight · karaoke", "Phụ đề thường") + font/cỡ; kiểu karaoke có dải mô tả "cụm ≤ 3 từ · từ đang nói tô vàng". Đổi font của kiểu dùng `FontField`/`FontPicker` (áp mọi đoạn phụ đề của track) | thường, đang dùng, theo preset/hồ sơ creator ("✦ theo Highlight mặc định") | `font-picker.html` D; `editor.html` E2 |

**Phím trong `FontPicker` (khi có focus; không thêm phím toàn cục):** gõ chữ = tìm · `↑`/`↓` di chuyển **và thử** font trên preview · `PgUp`/`PgDn` · `Home`/`End` · `Enter` = chọn (1 bước undo) · `Esc` = đóng, **trả về font cũ** · `Tab` sang `FontWeightSelect`. Chuột: rê qua hàng = thử (trễ 120 ms để không nhảy khi lướt), nhấp = chọn, nhấp ra ngoài = như Esc. Mobile: chạm hàng = thử (✓ chuyển sang hàng đó, preview đổi), **Xong** = chọn, **Huỷ** / vuốt sheet xuống = trả về font cũ.

### 8.8 Ứng dụng — bổ sung đợt 7 (2026-12-24, tính năng M2 trong panel thuộc tính)
Không thêm token. Mockup: `screens/m2-inspector.html` (S = panel máy tính, P = khay điện thoại, T1 = timeline).

| Component | Mô tả | Trạng thái | Mockup |
|---|---|---|---|
| `SpeedPresetGrid` (F-009) | Lưới 4 × 2: 0,25x 0,5x 1x 1,5x / 2x 4x 10x 30x; ô cao 28 (mobile 44) | M H F S, không ô nào sáng khi giá trị khác | S1, P1 |
| `FitDurationRow` (F-009) | "Vừa với thời lượng": ô thời lượng đích + Áp dụng + tốc độ sẽ ra ("→ 2,5x") | M, ngoài khoảng tốc độ (E), ẩn khi chọn nhiều | S1 |
| `CanvasBackgroundPanel` (F-004) | Trang con của panel phải / sheet: Áp cho (Clip này · Cả dự án), Màu · Mờ · Ảnh, chân "Dùng nền dự án" + "Áp cho mọi clip" | cấp clip, cấp dự án, chưa có ảnh, ảnh thiếu, clip lấp kín khung | S2, P2 |
| `FadeRow` (F-021) | Nhãn + thanh trượt chia căn bậc hai + ô số 0–10,00 s bước 0,05 + dòng phụ "Đang chạy x s vì clip ngắn" | M, bị giới hạn, đang co, nhiều giá trị "—" | S3, P3 |
| `FadeHandle` (F-021) | Tay nắm tròn 8 px (vùng bắt 16; mobile 44 trong chế độ kéo fade) + đường dốc 1,5 px `text1` trên clip; sóng âm vẽ theo fade đang chạy | ẩn (clip không chọn, không rê), M, đang kéo (nhãn nổi) | T1 |
| `AudioRoleSelect` (F-018) | Thẻ vai trò cạnh tiêu đề panel: ♪ Nhạc · ● Giọng · ∿ Khác; cùng glyph trước tên clip âm trên timeline | M H F, "—" khi khác nhau | S4, P4, T1 |
| `MusicClipGroup` (F-018) | 4 mức nhanh (100 / 70 / 20 / 15%), Khớp cuối video, Lặp, Thay bài, hàng "Sắp có · M3" | khớp, dài hơn / hụt (`warning`), bài bị cấm (`danger`), nhiều clip | S4, P4 |
| `VoiceoverPanel` (F-020) | Trang con / sheet: micro, `LevelMeter`, đếm ngược, nghe tiếng dự án, `RecordButton` | chờ, đếm, đang thu, đã thu, chưa có quyền, không có micro, bị ngắt | S6, P6 |
| `LevelMeter` (F-020) | Thanh −60…0 dBFS cao 10, vạch giữ đỉnh ≥ 1 s, kèm chữ "Mức vừa" / "Quá to" | im, vừa, quá to (`danger` + chữ) | S6, P6 |
| `RecordButton` (F-020) | Máy tính: nút chính 36 "● Thu từ playhead". Mobile: tròn 64. Khi thu thành ■ Dừng | M H F D, đang thu | S6, P6 |
| `MotionTile` / `TextMotionPanel` (F-016) | Tab Chuyển động: Vào · Ra, lưới 5 kiểu, hướng, thời lượng, Xem thử, áp cho mọi chữ trên track | M H (diễn thử) F S; đứng yên khi giảm chuyển động | S7, P7 |
| `PositionPad` (F-031) | Lưới 3 × 3 đặt nhanh cách mép 40 px; ô 28 (mobile 44); mũi tên để đi, Enter để đặt; mỗi ô có nhãn đọc màn hình ("Góc phải trên") | M H F S, không ô nào sáng khi đặt tay | S8, P8 |
| `OverlayGroup` (F-031) | Nhóm "Lớp chồng": `PositionPad`, thứ tự lớp, Cỡ, Độ đục, Phủ suốt video | một lớp, nhiều lớp, lệch cuối video | S8, P8 |

**Tab theo loại clip (thay bảng C7 của `clip-inspector.html`):** video có tiếng = Hình · Âm thanh · Tốc độ; video không tiếng = Hình · Tốc độ; ảnh = Hình; âm thanh = Âm thanh · Tốc độ; chữ = Chữ · Hình · **Chuyển động**. Clip Lớp có thêm nhóm "Lớp chồng" ở đầu tab Hình; clip track chính có thêm hàng "Nền".

**Từ dùng thống nhất:** "Độ đục" = opacity của hình (F-013, F-031); "Độ mờ" chỉ dùng cho độ nhoè của nền (F-004).

**Thanh công cụ dưới trên điện thoại (không chọn gì), theo thứ tự:** Cắt · Tắt tiếng · Vùng nhạc · Quét · Phụ đề · Âm thanh · Chữ · **Lớp · Nhạc · Thu âm · Nền** · Bố cục · Media (cuộn ngang).

---

## 9. Phím tắt desktop (đã duyệt)

> Trạng thái: **đã duyệt** (chủ dự án, 2026-12-04). Còn mở: tự đổi phím, J/K/L (`open-questions.md` DQ-01b). Bổ sung đợt 2 theo quy ước nền tảng: `Ctrl` + `,` (mac `⌘` + `,`) mở Cài đặt. Phím trong màn hình Từ cấm và trình sửa thumbnail: xem `flows/F-052-F-065-quan-ly-tu-cam-tu-hoc.md` mục 5 và `flows/F-066-thumbnail.md` mục 4 (dùng lại phím đã duyệt). Bộ phím được chọn theo chữ cái gợi nhớ tiếng Việt/tiếng Anh và thói quen chung của người dựng, không sao chép bảng phím của sản phẩm cụ thể.
> macOS: `Ctrl` → `⌘`, `Alt` → `⌥ Option`. Phím một chữ không hoạt động khi đang gõ trong ô nhập.

### 9.1 Phát & điều hướng
| Phím | Hành động | F-xxx |
|---|---|---|
| `Space` | Phát / dừng | F-007 |
| `J` / `K` / `L` | Lùi nhanh / dừng / tiến nhanh (nhấn lặp: 2x, 4x) — *chờ Q-F007-2* | F-007 |
| `←` / `→` | Lùi / tiến 1 khung | F-007 |
| `Shift` + `←` / `→` | Lùi / tiến 1 giây | F-007 |
| `↑` / `↓` | Tới điểm cắt (mép clip) trước / sau | F-005 |
| `Home` / `End` | Về đầu / tới cuối dự án | F-007 |
| `,` / `.` | Tới vùng tắt tiếng/vùng nhạc trước / sau (theo bộ lọc danh sách vùng) | F-051 |
| `F` | Preview toàn màn hình (`Esc` thoát) | F-007 |
| `Ctrl` + `=` / `-` | Phóng to / thu nhỏ timeline (tâm playhead) | F-005 |
| `Ctrl` + cuộn chuột, chụm trackpad | Zoom tại con trỏ | F-005 |
| `Shift` + `Z` | Vừa toàn bộ dự án | F-005 |
| `Shift` + cuộn | Cuộn ngang timeline | F-005 |

### 9.2 Dựng
| Phím | Hành động | F-xxx |
|---|---|---|
| `V` | Công cụ Chọn | F-005 |
| `S` | Cắt (split) clip đang chọn tại playhead; không chọn → clip track chính | F-008 |
| `Shift` + `S` | Cắt mọi track tại playhead — *chờ Q-F008-1* | F-008 |
| `Delete` / `Backspace` | Xoá (track chính tự dồn) | F-008 |
| `Ctrl` + `D` | Nhân bản | F-008 |
| `Ctrl` + `C` / `X` / `V` | Sao chép / cắt / dán tại playhead | F-005 |
| `Ctrl` + `A` | Chọn mọi clip trong track đang focus | F-005 |
| `Ctrl` / `Shift` + click | Chọn thêm / chọn dải | F-005 |
| `N` | Bật/tắt snap; giữ `Alt` khi kéo = tạm tắt | F-005 |
| `Ctrl` + `Z` | Hoàn tác | F-006 |
| `Ctrl` + `Shift` + `Z` (Win thêm `Ctrl` + `Y`) | Làm lại | F-006 |
| `I` / `O` | Đặt điểm vào / ra tại playhead | F-055 |
| `Alt` + `X` | Xoá điểm vào/ra | F-055 |
| `Ctrl` + `N` | Dự án mới 9:16 (màn hình Dự án) | F-001 |
| `Ctrl` + `O` | Chọn tệp để tạo dự án (màn hình Dự án) | F-002 |
| `Ctrl` + `F` | Tìm (dự án, media, phụ đề — theo ngữ cảnh) | F-001 |
| `F2` | Đổi tên dự án / clip / vùng đang chọn | F-001 |
| `Ctrl` + `I` | Nhập tệp | F-002 |
| `Ctrl` + `L` | Nhập từ link | F-062 |
| `Ctrl` + `E` | Mở Export | F-023 |
| `Ctrl` + `S` | Lưu ngay (tự lưu vẫn chạy) | F-001 |
| `Ctrl` + `/` hoặc `?` | Bảng phím tắt | — |
| `Ctrl` + `B` | Mở/đóng chế độ Bố cục cho clip đang chọn | F-064 |
| `Ctrl` + `Shift` + `H` | ✦ Autocut highlight cho đoạn / clip con đang chọn — *đợt 5, đã duyệt 2026-12-07 (DQ-34)* | F-074 |
| `Ctrl` + `Shift` + `N` | Tạo clip con từ đoạn chọn — *đã duyệt 2026-12-07* | F-074 |
| `Ctrl` + `Shift` + `E` | Xuất các clip con (hộp thoại Xuất, tab Clip con) — *đã duyệt 2026-12-07* | F-074 |

**Đề xuất 2026-12-24 — CHƯA DUYỆT (DQ-47), chưa gắn vào app:**
| Phím | Hành động | F-xxx |
|---|---|---|
| `Shift` + `T` | Mở tab Tốc độ của clip đang chọn | F-009 |
| `Shift` + `M` | Mở panel Nhạc, con trỏ ở ô tìm | F-018 |
| `Shift` + `V` | Mở trang Thu âm; khi trang đang mở = thu / dừng | F-020 |
| `Shift` + `P` | Thêm media đang chọn làm lớp chồng tại playhead | F-031 |
| `Ctrl` + `]` / `[` | Đưa lớp lên / xuống ngoài chế độ Bố cục (cùng nghĩa) | F-031 |
| `P` khi chọn clip chữ | Xem thử chữ động (cùng nghĩa "nghe/xem thử") | F-016 |

**Trong chế độ Bố cục (F-064):** giữ `Alt` khi kéo vùng trên khung nguồn = kéo vùng sang canvas (không giữ = di chuyển vùng) · `R` vẽ vùng mới · `Tab` / `Shift`+`Tab` vùng kế/trước · phím mũi tên dịch vùng/lớp 1 px (`Shift` 10 px) · `Ctrl`+`D` nhân bản vùng · `Delete` xoá vùng · `H` ẩn/hiện lớp · `Ctrl`+`]` / `[` đưa lớp lên/xuống · `Enter` xong · `Esc` thoát (thay đổi đã lưu từng bước, hoàn tác bằng `Ctrl`+`Z`).

### 9.3 Tắt tiếng từ tục, vùng nhạc, tách nhạc
| Phím | Hành động | F-xxx |
|---|---|---|
| `B` | Công cụ **Tắt tiếng từ** (click lên sóng âm tạo vùng; "B" = **b**ịt) | F-054 |
| `M` | Tắt tiếng tại playhead (không cần đổi công cụ) | F-054 |
| `[` / `]` | Mở rộng vùng đang chọn sang âm tiết trái / phải | F-054 |
| `E` | Đổi mép đang chỉnh của vùng (đầu ↔ cuối), mép đang chỉnh có tay nắm sáng | F-051 |
| `Alt` + `←` / `→` | Dịch mép đang chỉnh ±10 ms | F-051 |
| `Alt` + `Shift` + `←` / `→` | Dịch mép đang chỉnh ±50 ms | F-051 |
| `P` | Nghe thử vùng/đề xuất đang chọn (±1 s; vùng nhạc ±2 s) | F-051, F-055 |
| Giữ `Q` | Nghe bản gốc (không xử lý) trong lúc giữ | F-051, F-056 |
| `Shift` + `Q` | Bật/tắt so sánh A-B cố định | F-056 |
| `1` / `2` / `3` | Kiểu xử lý của vùng đang chọn: Âm thay thế / Tắt hẳn / Giảm | F-051 |
| `Ctrl` + `1` / `2` | Phạm vi: Chỉ giọng / Toàn bộ âm clip | F-051 |
| `G` | Công cụ **Vùng nhạc** (kéo chọn trên sóng âm) | F-055 |
| `Shift` + `G` | Tạo vùng nhạc từ điểm vào–ra | F-055 |
| `R` | Thay nhạc (vùng nhạc / khoảng tách nhạc đang chọn) | F-055 |
| `Ctrl` + `Shift` + `B` | Quét từ tục | F-053 |
| `Ctrl` + `Shift` + `T` | Phụ đề tự động | F-036 |

### 9.4 Trong panel Duyệt từ tục (khi panel có focus)
| Phím | Hành động |
|---|---|
| `↑` / `↓` | Mục trước / sau (playhead và timeline đi theo) |
| `Enter` | Nghe thử bản gốc mục đang focus |
| `Shift` + `Enter` | Nghe bản đã xử lý |
| `X` | Chọn / bỏ chọn mục |
| `Shift` + `X` | Chọn mọi chỗ khớp cùng mục từ cấm |
| `Ctrl` + `Enter` | Áp dụng các mục đã chọn |
| `Tab` | Chuyển giữa thanh lọc và danh sách |
| `Esc` | Trả focus về timeline |

### 9.5 Trong trình sửa phụ đề
| Phím | Hành động |
|---|---|
| `Enter` | Lưu đoạn, sang đoạn sau (phát từ đầu đoạn sau) |
| `Shift` + `Enter` | Xuống dòng trong đoạn (tối đa 2 dòng) |
| `Alt` + `↑` / `↓` | Đoạn trước / sau |
| `Ctrl` + `Enter` | Phát lại đoạn đang sửa |
| `Ctrl` + `K` | Tách đoạn tại con trỏ chữ |
| `Ctrl` + `J` | Gộp với đoạn sau |
| `Ctrl` + `F` / `Ctrl` + `H` (mac `⌘⌥F`) | Tìm / Tìm & thay |
| `Ctrl` + `M` | Che/bỏ che từ tại con trỏ |
| `Esc` | Thoát sửa, focus về danh sách |

### 9.6 Chuột phải (menu ngữ cảnh)
| Vị trí | Mục |
|---|---|
| Clip | Cắt tại playhead · Nhân bản · Xoá · Tách âm thanh · Âm lượng… · Tốc độ… · Quét từ tục clip này · Phụ đề tự động clip này · Tách nhạc… · Bố cục… (F-064) · Sao chép bố cục sang clip khác… · Áp preset bố cục ▸ |
| Clip Lớp (thêm vào menu Clip, F-031) | Đặt vào góc ▸ · Lên một · Xuống một · Trên cùng · Dưới cùng · Phủ suốt video (ảnh) · Chuyển xuống track chính |
| Clip track chính (thêm, F-004) | Nền canvas… |
| Clip âm thanh (thêm, F-018, F-021) | Vai trò ▸ · Fade… · Khớp cuối video · Thay bài… (vai trò Nhạc) |
| Clip chữ (thêm, F-016) | Chuyển động… |
| Ô media trong kho (thêm, F-031) | Thêm làm lớp chồng |
| Sóng âm (ngoài vùng) | Tắt tiếng tại đây · Tạo vùng nhạc từ vùng chọn · Tách nhạc vùng chọn · Đặt điểm vào/ra |
| Vùng từ cấm | Nghe thử · Kiểu xử lý ▸ · Âm thay thế ▸ · Phạm vi ▸ · Số tiếng ▸ · Mở rộng trái/phải · Đổi thành vùng nhạc · Xoá |
| Vùng nhạc | Nghe thử · Thay nhạc… · Kiểu ▸ · Fade… · Đổi thành vùng từ cấm · Xoá |
| Đề xuất | Chọn/Bỏ chọn · Nghe · Áp dụng chỗ này · Bỏ qua |
| Clip con / đoạn chọn (dải Clip con, đợt 5) | ✦ Autocut highlight · Đổi title (F2) · Chọn khoảng · ⇪ Xuất clip con này… · Đánh số lại theo timeline… · Xoá clip con (giữ nội dung) |
| Header track | Đổi tên · Chiều cao ▸ · Tắt tiếng track · Ẩn track · Xoá track rỗng |
| Vùng trống | Dán · Thêm track ▸ · Vừa toàn bộ |

### 9.7 Cử chỉ chạm (mobile/tablet)
| Cử chỉ | Hành động |
|---|---|
| Chạm clip / vùng | Chọn (thanh công cụ đáy đổi theo ngữ cảnh) |
| Chạm vùng trống | Bỏ chọn |
| Kéo ngang timeline | Tua (playhead cố định giữa) |
| Chụm / mở 2 ngón trên timeline | Zoom thời gian |
| Nhấn giữ clip (300 ms) rồi kéo | Di chuyển clip (rung nhẹ khi nhấc) |
| Kéo tay nắm mép | Trim clip / chỉnh mép vùng (kính lúp hiện sóng âm phóng to phía trên ngón tay) |
| Nhấn giữ clip/vùng không kéo | Menu ngữ cảnh (như chuột phải) |
| Chạm sóng âm khi công cụ Tắt tiếng từ bật | Tạo vùng tại điểm chạm (F-054) |
| Chạm đúp preview | Toàn màn hình |
| Vuốt xuống trên sheet | Đóng sheet |

---

## 10. Nội dung chữ (giọng văn)
- Câu ngắn, động từ đầu: "Áp dụng 19 chỗ", "Thay nhạc", "Thử tách lại".
- Gọi người dùng là "bạn" trong thông báo; tránh thuật ngữ kỹ thuật ("stem" → "thành phần", "confidence" → không hiện số).
- Lỗi luôn có: chuyện gì xảy ra + vì sao (nếu biết) + làm gì tiếp. Ví dụ: "Không tách được giọng ở vùng này (thiết bị không đủ bộ nhớ). Vùng đang tắt toàn bộ âm. [Thử tách lại]".
- Câu lưu ý bản quyền/quyền sử dụng lấy nguyên văn từ F-055 mục 8, F-056 mục 12, F-058 mục 5, F-062 mục 2.

## 11. Khả năng tiếp cận
- Focus ring 2 px `accent` + khoảng hở 2 px, luôn hiện khi điều hướng bằng bàn phím.
- Mọi nút icon có nhãn đọc màn hình tiếng Việt; vùng trên timeline có nhãn dạng "Vùng tắt tiếng, âm thay thế 2 tiếng, chỉ giọng, thủ công, từ 47,20 đến 47,60 giây".
- Hỗ trợ cỡ chữ hệ thống mobile tới 130% (timeline giữ cỡ, panel và danh sách co theo).
- Không truyền tin chỉ bằng màu (N6).

## 12. Việc cần Dev FE lưu ý
- Token màu/chữ/khoảng cách đặt trong một `ThemeExtension` duy nhất, có 2 bộ tối/sáng; mặc định tối, nhớ lựa chọn mức ứng dụng; có tuỳ chọn "theo hệ thống".
- Timeline và sóng âm vẽ bằng `CustomPainter` theo dữ liệu đỉnh từ engine; hoạ tiết vùng (nét đứt, gạch chéo, sọc chạy) vẽ trong painter, không dùng widget riêng cho từng vùng (yêu cầu 500 vùng/dự án, ≥ 30 khung/giây).
- Bảng phím tắt là dữ liệu (map hành động → phím) để sau này cho tuỳ chỉnh nếu chủ dự án yêu cầu.
- Mẫu chữ tiêu đề trên video (mục 13) do **engine** vẽ cho cả preview lẫn export; FE không tự vẽ lại bằng widget (tránh lệch giữa preview và file xuất). Kiểu phụ đề karaoke (13.11) cũng vậy: chia cụm + tô màu là việc của engine, FE chỉ truyền tham số kiểu.
- *(2026-12-17)* Dòng xem trước trong `FontPicker` (8.7) là UI, **FE tự vẽ** bằng Flutter (nạp font kèm app/font máy vào `FontLoader`); cờ "Thiếu dấu" lấy từ dữ liệu `cmap` (FE hoặc engine kiểm — Dev chọn), tính một lần mỗi tệp font rồi lưu đệm theo (đường dẫn, kích thước, ngày sửa). Danh sách phải ảo hoá (tới 1000+ họ font).

---

## 13. Mẫu chữ trên video — "Highlight vàng" (`hl_yellow_v1`)

> Thêm 2026-12-16 theo clip highlight talkshow mẫu chủ dự án tự làm. Dùng cho **chữ tiêu đề / chữ câu hỏi** của clip highlight 9:16 (F-063 mục 10–11, F-074 mục 3c–4). Là **mẫu chữ mặc định** của preset "Highlight mặc định" và của hồ sơ creator mới (**đã chốt 2026-12-16 — DQ-40**). MVP **chưa** cho đổi màu dải / kiểu mép trong UI; các giá trị vẫn là tham số của mẫu (13.9) để mở sau. Thay mẫu tạm "Dải vàng chữ đen" trong các mockup cũ.
> Đối tượng đọc chính: **Dev BE** (vẽ trong engine), Dev FE (tham số lớp chữ F-015), Tester (so thông số theo F-074 mục 4 "cùng font, cỡ, vị trí, hiệu ứng").
> *(2026-12-17)* Kiểu **phụ đề** đi cùng mẫu này trong preset highlight: mục **13.11** `hl_sub_karaoke_v1`.
> Thiết kế nguyên bản: chữ trắng viền đen trên dải màu mép cọ là kiểu trình bày phổ biến; mọi thông số, hình mép và tên mẫu dưới đây do đội tự đặt, **không** lấy font, ảnh hay texture của app/kênh khác.

### 13.1 Hình mẫu tham chiếu (khung 1080 × 1920)

```
y=0     ┌──────────────────────────────┐
        │                              │  nền đen #000000
        │                              │
y≈437   │ ▓ Anh chúc mừng sinh nhật em ▓│  ← dòng 1: dải cọ vàng ôm theo độ dài dòng
        │       ▓ được không ạ? ▓      │  ← dòng 2: dải ngắn hơn, căn giữa
y=614   │                              │  ← đáy khối chữ (Texturina 68 px: khối 2 dòng 437–614)
        │        khoảng hở 42 px       │
y=656   ├──────────────────────────────┤
        │                              │
        │   khung nguồn 16:9 1080×608  │  tỉ lệ 1,0 · vừa ngang · giữa dọc
        │                              │
y=1264  ├──────────────────────────────┤
        │                              │  nền đen
y=1920  └──────────────────────────────┘
```
Dải đo được trên **clip mẫu gốc** (font của app khác, không dùng): dòng 1 x≈72–1003 (rộng ≈931), dòng 2 x≈284–791 (≈507), mỗi dải cao ≈100 px; chữ ≈75–80 px; chữ **đứng yên suốt clip**, không hiệu ứng vào/ra. Thông số chốt cho app (Texturina 68 px, 2026-12-23) ở 13.3–13.7 — khối thấp hơn mẫu gốc nhưng đáy vẫn cách khung 42 px.

### 13.2 Token màu (cố định, không theo theme sáng/tối của app)
| Token | Giá trị | Dùng cho |
|---|---|---|
| `hlCanvasBg` | `#000000` | Nền canvas 9:16 ngoài khung nguồn |
| `hlBand` | `#F9D308` (alpha 100%) | Dải cọ sau mỗi dòng |
| `hlTextFill` | `#FFFFFF` | Thân chữ |
| `hlTextStroke` | `#000000` | Viền chữ |
| `hlTextShadow` | `#000000` (alpha 100%) | Bóng đổ cứng |

**Độ tương phản** (chữ trên video, ngoài phạm vi WCAG UI nhưng vẫn kiểm): trắng trên vàng chỉ ≈ 1,5 : 1 → **khả năng đọc dựa vào viền đen**: đen/vàng ≈ 14 : 1, đen/trắng 21 : 1. Vì vậy viền **không được tắt** và không mỏng hơn sàn ở 13.4 khi dùng mẫu này. MVP chưa cho đổi màu dải trong UI (DQ-40). Khi mở sau này: app kiểm tương phản `hlTextStroke`/`hlBand` ≥ 4,5 : 1, không đạt → cảnh báo (không chặn).

### 13.3 Font
| Vai trò | Font | Giấy phép | Ghi chú |
|---|---|---|---|
| **Chính** *(chủ dự án chốt 2026-12-23 sau khi xem ảnh engine vẽ)* | **Texturina — 700, `opsz = 12`** | SIL OFL 1.1 | Kèm app ở `engine/assets/fonts/texturina/` (bản đứng `Texturina[opsz,wght].ttf` + `OFL.txt`), PM đã kiểm đủ dấu tiếng Việt. **Cùng font với phụ đề highlight** (13.11.3) → tiêu đề và phụ đề đồng bộ một phong cách. |
| Dự phòng của mẫu | Baloo 2 — 700 | SIL OFL 1.1 | Chỉ dùng khi thiếu Texturina (nghĩa là bản cài hỏng, vì Texturina kèm app). Khi đó **có báo** như mọi font thiếu (F-015 2a.7): `MissingFontsNotice`, lớp mang `FontFlagChip` "⇄ Font thay thế", cảnh báo trước khi xuất. |

- **Đổi từ Baloo 2 ExtraBold 78 px (2026-12-16) sang Texturina 700 68 px (2026-12-23):** ở Baloo 2 78 px câu mẫu "Anh chúc mừng sinh nhật em" bị tràn bề rộng chữ tối đa; Texturina 68 px vẽ dòng đó rộng **920 px**, dưới giới hạn chữ **931 px** (13.6). Các giá trị theo `em` giữ nguyên, px tính lại ở 68.
- **Nguồn gốc font trong clip mẫu:** font có sẵn trong app khác → **không lấy**. ~~DQ-42 (tìm font gốc)~~ đóng 2026-12-23: không tìm font gốc nữa, dùng Texturina.
- **Khác biệt so với mẫu:** Texturina là gothic textura (góc nhọn, nét đậm-mảnh), khác dáng tròn của mẫu gốc; chủ dự án đã chấp nhận sau khi xem ảnh engine vẽ. Nét gothic mảnh ở phần nét nhỏ → viền đen 0,075 em là bắt buộc để đọc trên dải vàng.
- Không dùng font hệ thống làm dự phòng cho chữ trên video (khác máy sẽ ra khác hình).
- Chuỗi kiểm thử bắt buộc (Tester chụp so): `Anh chúc mừng sinh nhật em / được không ạ?` và `Ặc! Ỷ Ỹ Ở Ợ — quỹ, ngoặt, nghiêng, Pewnoy?`. Dấu trên/dưới không được chạm dấu của dòng kia, không bị dải hay viền dòng kia che.
- Văn bản chuẩn hoá NFC trước khi dựng chữ (NFR-04); shaping bằng HarfBuzz (hoặc tương đương) để dấu đặt đúng chỗ.

### 13.4 Thông số chữ
Đơn vị: **px ở canvas rộng 1080**; với canvas khác nhân hệ số `k = W / 1080` (ví dụ 720 × 1280 → k = 0,667). Thông số theo `em` tính trên cỡ chữ `S` = 68 px (1 em = 68 px ở canvas 1080).

| Thông số | Giá trị | Ghi chú |
|---|---|---|
| Cỡ chữ `S` | **68 px — cố định** *(chủ dự án chốt 2026-12-23; thay 78 px của 2026-12-16)* | Một cỡ chung cho mọi dòng; **không tự co chữ** dù dòng dài (xem 13.6) |
| Khoảng cách dòng (bước dòng) `P` | **1,30 em** (≈ 88 px ở 68) | Đủ chỗ dấu chồng tầng trên + dấu nặng dòng trên |
| Khoảng chữ | 0 (mặc định font) | Không giãn chữ |
| Căn | Giữa | Theo tâm ngang khung nguồn |
| Viền chữ | **0,075 em ngoài nét** (≈ 5 px ở 68; sàn 4 px ở mọi cỡ) | Vẽ nét viền rộng gấp đôi (≈ 10 px, căn giữa đường nét) **dưới** thân chữ → phần lộ ra là viền ngoài; nối góc **tròn** (round join/cap) |
| Bóng đổ | Lệch **(+0,05 em, +0,065 em)** ≈ (+3, +4) px; **không nhoè** (blur 0); alpha 100% | Bóng là bản sao hình (thân + viền) tô `hlTextShadow` — kiểu "nổi khối" xuống-phải |
| Chữ hoa/thường | Giữ nguyên như người dùng gõ | Không tự viết hoa |

### 13.5 Dải cọ vàng (nền từng dòng)
**Hình chữ nhật gốc của dòng i** (trước khi làm mép):
- Ngang: ôm **bề rộng thật của dòng** (đã tính viền + bóng) cộng đệm `padX` = **0,14 em** (≈ 10 px ở 68) mỗi bên. Không kéo dài dải bằng nhau giữa các dòng (dòng ngắn → dải ngắn).
- Dọc: cao `bandH` = **1,10 em** (≈ 75 px ở 68), tâm dải trùng tâm hộp dòng (hộp dòng cao `P`). Đường cơ sở chữ đặt tại `tâm dải + 0,35 em` (≈ 24 px; tâm chiều cao chữ hoa nằm giữa dải). Dấu trên của chữ hoa được phép nhô khỏi dải (như mẫu).

**Mép cọ** — sinh bằng **vector thủ tục** trong engine (không dùng ảnh/texture của bên khác; không cần tệp tài nguyên). *(2026-12-23: thay bộ "điểm mẫu + gai/khuyết" cũ bằng **bộ thông số engine đang dùng**, chủ dự án đã xem ảnh.)* Đơn vị **px ở canvas 1080, nhân `k`** (không theo em):

| Thành phần | Thông số | Ý nghĩa |
|---|---|---|
| Đoạn mép (cạnh trên/dưới) | dài **60–160 px** (ngẫu nhiên mỗi đoạn) | Mép trên/dưới chia thành các đoạn gần thẳng nối tiếp nhau |
| Lệch đoạn | **−2 … +6 px** so với cạnh hình chữ nhật gốc (dương = ra ngoài) | Mỗi đoạn nằm cao/thấp khác nhau một chút |
| Bậc giữa hai đoạn | **3–8 px** | Chỗ nối hai đoạn là một bậc ngắn (không vuốt mượt) |
| Gợn trên đoạn | biên độ **1 px**, bước sóng **40–90 px** | Đoạn không thẳng tuyệt đối — rung nhẹ như vệt cọ |
| Sợi lông ở bậc | xác suất **0,75** mỗi bậc; cao **1–3 px**, dài **5–25 px** | Sợi xơ mảnh chạy dọc mép tại chỗ bậc |
| Lông đầu dải (trái/phải) | cao **1–4 px**, dài **0–20 px**, **không vượt 0,16 em** (≈ 11 px ở 68) tính từ đầu dải | Hai đầu dải "xơ" như vệt cọ bắt đầu/kết thúc; giới hạn 0,16 em là `Ah` dùng ở 13.6 bước 4 |
| Hai dòng | dải dòng 1 và dòng 2 **chồng nhau 4 px** theo chiều dọc | Engine kéo mép giáp nhau của hai dải cho chồng đúng 4 px → hợp (union) thành một khối liền như mẫu |

Quy tắc chung:
1. Nối điểm bằng đoạn thẳng/đường gợn như bảng, tô kín `hlBand`, khử răng cưa điểm ảnh (AA) ở mép.
2. **Tất định**: bộ sinh số ngẫu nhiên gieo hạt bằng băm (ví dụ FNV-1a 64-bit) của `chuỗi NFC của dòng + chỉ số dòng + id mẫu "hl_yellow_v1"` → cùng chữ luôn ra cùng hình mép giữa preview, export, các máy và các lần mở lại (Tester so ảnh được). Đổi chữ → mép đổi (chấp nhận).
3. Mọi số px nhân `k` theo canvas (720 × 1280 → × 0,667); số ngẫu nhiên lấy trước khi nhân để hình mép giống nhau giữa các độ phân giải.

Hướng mở rộng (không làm ở bản đầu): hồ sơ creator dùng **ảnh mặt nạ mép** do đội tự vẽ (PNG alpha, cấu trúc 3 phần đầu–thân lặp–đuôi, thân lặp ngang) thay cho vector thủ tục. Ghi để Dev BE chừa chỗ trong tham số (`edge.mode = procedural | mask`).

### 13.6 Xuống dòng, cân dòng, chữ dài
*(Chủ dự án chốt 2026-12-16, F-074 mục 4a — đóng DQ-41)* Tối đa **2 dòng**, cỡ **cố định 68 px** *(2026-12-23; trước là 78)*, **không tự co chữ**, không cắt chữ, không dòng 3. Thứ tự xử lý:
1. **Giữ chỗ xuống dòng người dùng / bộ quy tắc đã đặt** (ký tự xuống dòng trong lớp chữ). Không tự gộp 2 dòng thành 1.
2. Chuỗi **1 dòng** đặt vừa ở 68 px trong bề rộng tối đa → giữ 1 dòng (không ép thành 2).
3. Chuỗi 1 dòng **không vừa** ở 68 px → tự tách 2 dòng tại ranh giới từ, chọn điểm tách có chi phí nhỏ nhất:
   - ưu tiên **dòng 1 dài hơn hoặc bằng dòng 2** (khối "đáy hẹp" như mẫu); phạt nặng khi dòng 2 dài hơn dòng 1 quá 10%;
   - thưởng điểm tách ngay sau `,` `?` `!` `.` `:` `;` `—`;
   - **cấm**: dòng 2 chỉ còn 1 âm tiết; tách giữa tên riêng có trong từ điển creator (F-036 mục 14) hoặc giữa số và đơn vị ("3 triệu", "2 giờ").
4. **Bề rộng tối đa của dải** = W − 2 × 54 px (lề an toàn 5% mỗi bên) = **972 px**; bề rộng tối đa của chữ = 972 − 2 × (`padX` + lông đầu dải `Ah`) = 972 − 2 × (0,14 + 0,16) em = 972 − 2 × 20,4 ≈ **931 px** ở 68.
5. **Chữ dài** — sau bước 1–3 mà dòng dài nhất vẫn rộng hơn bề rộng tối đa ở 68 px (hoặc chuỗi cần hơn 2 dòng mới vừa):
   - **Không co chữ, không cắt chữ, không thêm "…", không sinh dòng 3.** Chữ vẫn hiện **đủ** ở 68 px; dải cọ vẫn ôm theo dòng nên **tràn quá lề 54 px** (vượt mép canvas thì phần ngoài canvas bị khuất — đó là lý do phải gắn cờ).
   - Chuỗi 1 dòng tự tách vẫn tách đúng 2 dòng theo bước 3 (chọn điểm tách làm dòng dài nhất ngắn nhất có thể), không tách thêm.
   - Gắn cờ **"Chữ tiêu đề dài — nên rút gọn"** (`SubclipFlag`, mức `warning`, glyph ⇿) cho clip con / đề xuất F-063 đó; người dùng tự sửa chữ. Cờ tự mất khi chữ vừa lại.
   - Trên preview (chỉ trong app, không vào file xuất): phần dải vượt lề 54 px có viền chấm `warning` 1 px để thấy chỗ tràn; ô sửa chữ câu hỏi hiện dòng cam "Dòng 1 dài hơn khung — nên rút gọn" dưới dòng bị tràn.
   - Điều kiện gắn cờ đo theo **bề rộng thật** của dòng ở 68 px, không theo số ký tự: chữ rộng (nhiều "m", "w", chữ hoa) có thể bị cờ dù ngắn. Ở Texturina 700 68 px, trung bình ≈ 35 px/ký tự → một dòng vừa khoảng **25–26 ký tự** tiếng Việt thường (mẫu: "Anh chúc mừng sinh nhật em" = 26 ký tự, rộng **920 px** / giới hạn chữ 931 px — sát ngưỡng, thêm 1 ký tự rộng là bị cờ).
6. Xuất video vẫn được khi có cờ (cờ chỉ nhắc, không chặn), giống các cờ khác của F-074.

### 13.7 Vị trí — neo theo khung nguồn
- **Neo đáy**: đáy khối chữ (đáy hộp dòng cuối) = **mép trên khung nguồn − 42 px** (`gap` = 0,039 W). Khối 1 dòng và 2 dòng đều sát khung như nhau; khối 2 dòng mọc lên trên.
  - Mẫu 2 dòng ở 68 px: khối cao 2 × 88 = 177 → y ≈ 437 … 614 (clip mẫu gốc đo 410–614 với font khác, cỡ lớn hơn).
  - Mẫu 1 dòng: y ≈ 526 … 614.
- **Ngang**: tâm khối = tâm ngang khung nguồn (khung vừa ngang → x = 540).
- Khung nguồn đổi vị trí/tỉ lệ (crop F-013 hoặc bố cục F-064 trong hồ sơ creator) → khối chữ **đi theo mép trên của khung**; nếu đỉnh khối < 10% chiều cao canvas (y < 192) → kẹp đỉnh khối tại y = 192 và cho chồng lên khung nguồn (vẫn đọc được nhờ dải + viền).
- Bố cục F-064 nhiều vùng: neo vào mép trên của **vùng chính** (vùng 1).
- Chữ là **một lớp F-015 xuyên suốt clip con**, đứng yên, không hiệu ứng vào/ra, không đổi vị trí theo khung hình.

### 13.8 Thứ tự vẽ (engine)
Trong một lớp chữ, vẽ theo **tầng**, không theo từng dòng — để dải dòng 2 không đè lên dấu/viền dòng 1:
1. Hợp mọi dải cọ (`hlBand`).
2. Bóng của mọi dòng (hình thân + viền, lệch, `hlTextShadow`).
3. Viền của mọi dòng (`hlTextStroke`).
4. Thân chữ mọi dòng (`hlTextFill`).

Lớp chữ nằm trên khung nguồn và trên lớp phủ khác của clip (cùng thứ tự với lớp chữ F-015). Preview trong app và file xuất dùng **cùng đường vẽ của engine** (không vẽ lại bằng Flutter).

### 13.9 Tham số gợi ý cho lớp chữ (để Dev BE/FE thống nhất trong `docs/03-architecture/`)
```json
{
  "preset": "hl_yellow_v1",
  "font": { "family": ["Texturina", "Baloo 2"], "weight": [700, 700], "axes": { "Texturina": { "opsz": 12 } } },
  "sizePx": 68, "autoShrink": false, "refCanvasWidth": 1080, "maxTextWidthPx": 931,
  "lineHeightEm": 1.30, "maxLines": 2, "align": "center", "overflow": "show_and_flag",
  "fill": "#FFFFFF",
  "stroke": { "color": "#000000", "outerWidthEm": 0.075, "minPx": 4, "join": "round" },
  "shadow": { "color": "#000000", "dxEm": 0.05, "dyEm": 0.065, "blur": 0, "opacity": 1.0 },
  "band": { "color": "#F9D308", "perLine": true, "padXEm": 0.14, "heightEm": 1.10,
            "edge": { "mode": "procedural", "unit": "px@1080",
                      "segmentLenPx": [60, 160], "segmentOffsetPx": [-2, 6], "stepPx": [3, 8],
                      "ripple": { "ampPx": 1, "wavelengthPx": [40, 90] },
                      "hair": { "prob": 0.75, "heightPx": [1, 3], "lenPx": [5, 25] },
                      "endHair": { "heightPx": [1, 4], "lenPx": [0, 20], "maxEm": 0.16 },
                      "lineOverlapPx": 4,
                      "seed": "fnv1a(textNFC|lineIndex|preset)" } },
  "anchor": { "to": "sourceFrameTop", "gapPx": 42, "safeMarginXPx": 54, "minTopRatio": 0.10 },
  "animation": "none"
}
```
Tên trường chỉ là gợi ý; đơn vị và giá trị là phần thiết kế chốt.

### 13.10 Nghiệm thu nhanh (cho Tester)
- Render chuỗi mẫu 2 dòng trên canvas 1080 × 1920 (Texturina 700, 68 px): khối chữ y ≈ 437–614, đáy cách khung nguồn 40–44 px; dòng "Anh chúc mừng sinh nhật em" rộng ≈ 920 px, **không** có cờ ⇿; dải dòng 1 rộng hơn dải dòng 2, hai dải chồng 4 px; mép dải có đoạn/bậc/sợi lông theo 13.5; render 2 lần ra ảnh giống hệt (tất định).
- Clip con do F-063 đề xuất và clip con sau Autocut (F-074) trong cùng dự án: font, cỡ, vị trí, hiệu ứng trùng nhau (F-074 mục 4).
- Chữ dài hơn bề rộng tối đa (931 px): vẫn 68 px, đủ chữ, tối đa 2 dòng, dải tràn lề; clip mang cờ "Chữ tiêu đề dài — nên rút gọn"; sửa ngắn lại → cờ mất.
- Canvas 720 × 1280: mọi thông số nhân 0,667, bố cục tương đương.

### 13.11 Kiểu phụ đề "Phụ đề highlight" (`hl_sub_karaoke_v1`)

> Thêm 2026-12-17 theo **clip highlight mẫu thứ hai** của chủ dự án ("mẫu hl có cả phụ đề"). PM đo trên clip 1080 × 1920 30 fps. Là **kiểu phụ đề (style của track phụ đề F-036)**, không phải lớp chữ F-015: engine tự chia phụ đề thành cụm ngắn và tô màu theo mốc từng từ. Gắn vào preset **"Highlight mặc định"** cùng `hl_yellow_v1` (13.11.8).
> Trạng thái: **đã chốt 2026-12-17** — chủ dự án chốt karaoke theo từ vào **MVP M3** (DQ-44 đóng; BA cập nhật F-036 Q-F036-2 / F-074 mục 4) và font **Texturina 700** (DQ-43 đóng). Biến thể không karaoke (13.11.9) chỉ còn là công tắc trong kiểu.
> Nguyên bản: chữ trắng + từ đang nói đổi màu là kiểu trình bày phổ biến; font gốc trong clip mẫu là font của app khác → **không lấy** (quy định 2026-12-16); thông số, tên kiểu, quy tắc chia cụm do đội tự đặt.

#### 13.11.1 Hình mẫu tham chiếu (khung 1080 × 1920)
```
y≈437   │  ▓ Có nên nghỉ việc để làm YouTube ▓ │  ← tiêu đề hl_yellow_v1 (13.1), neo đáy trên khung
y≈614   │        ▓ toàn thời gian không ạ? ▓   │
y=656   ├──────────────────────────────────────┤
        │      khung nguồn 16:9 1080×608        │
y=1264  ├──────────────────────────────────────┤  ← mép dưới khung nguồn (neo của phụ đề)
        │                                      │  nền đen
y≈1475  │          mình  [nghỉ]  việc           │  ← 1 dòng, căn giữa; [từ đang nói] màu vàng
y≈1512  │ ─ ─ ─ ─ ─ đường cơ sở ─ ─ ─ ─ ─ ─ ─ ─│     đường cơ sở = mép dưới khung + 248 px
y≈1522  │                                      │  ← đáy nét chữ (chân g, y, p)
y=1920  └──────────────────────────────────────┘
```
Đo trên mẫu: mỗi cụm 1–3 từ (thường 3), đổi liên tục theo lời; chữ cao dòng ≈ 47 px (đỉnh chữ hoa → chân chữ thường); khoảng lặng không có chữ; từ đổi màu từng từ ≈ 0,13–0,30 s/từ; không viền, chỉ có bóng mờ tối rất nhẹ.

#### 13.11.2 Token màu (cố định, không theo theme app)
| Token | Giá trị | Dùng cho |
|---|---|---|
| `hlSubFill` | `#FFFFFF` | Từ chưa nói / đã nói |
| `hlSubActive` | `#FAFF0B` | Từ đang nói (đo trên mẫu ≈ #FAFF0B–#FFFF00; chốt `#FAFF0B`). **Khác** `hlBand #F9D308` của tiêu đề — vàng chanh sáng hơn, cố ý tách khỏi dải cọ |
| `hlSubGlow` | `#000000`, alpha **40%** | Bóng mờ (13.11.4) |

Tương phản trên nền canvas đen: trắng 21 : 1, `#FAFF0B` ≈ 19,4 : 1. Trắng ↔ vàng chỉ ≈ 1,1 : 1 về độ sáng — từ đang nói phân biệt bằng **sắc màu**; chấp nhận vì đây là trang trí trên video (nội dung đọc được dù không thấy màu), không phải tín hiệu giao diện (N6 áp cho UI app). Khi khung nguồn che sau phụ đề (bố cục khác) độ đọc dựa vào glow — xem 13.11.4.

#### 13.11.3 Font — Texturina 700 (chủ dự án chốt 2026-12-17)
Font gốc trong mẫu: chữ trang trí kiểu **uncial / gothic nét mềm** ("w" cong, "P" có đuôi), lấy từ app khác → **không dùng**.

| Vai trò | Font | Tệp | Giấy phép | Thiết lập |
|---|---|---|---|---|
| **Chính** | **Texturina** (Omnibus-Type, nguồn `google/fonts` `ofl/texturina/`) | `engine/assets/fonts/texturina/` (bản đứng `Texturina[opsz,wght].ttf` + `OFL.txt`) — PM đã tải và kiểm đủ dấu tiếng Việt | SIL OFL 1.1 | **wght = 700**, **opsz = 72** (bản quang học cho cỡ hiển thị lớn — nét đậm-mảnh rõ, khoảng chữ chặt hơn opsz 12); không dùng bản nghiêng |
| Dự phòng của mẫu | Baloo 2 | `engine/assets/fonts/` | SIL OFL 1.1 | 700 |

- **Khác biệt so với mẫu:** Texturina là gothic textura — góc nhọn và cứng hơn nét "uncial mềm" của mẫu; "w", "P" không lượn bằng. Chủ dự án đã chấp nhận. Các phương án đã xem: Grenze Gotisch (không chọn); Uncial Antiqua, MedievalSharp, New Rocker, Fondamento, Jacquarda Bastarda 9 loại vì không có tiếng Việt.
- **Lưu ý đọc:** gothic ở 54 px với cụm đổi nhanh khó đọc hơn chữ tròn — vì vậy giữ glow (13.11.4) và tối thiểu 0,30 s/cụm (13.11.7). Tester nhìn chuỗi kiểm dưới đây ở 54 px.
- **Bộ ký tự kiểm tiếng Việt** (F-015 mục 2a.4, 146 ký tự — PM đã kiểm `cmap`; giữ lại để Tester kiểm hình):
  ```
  a à á ả ã ạ ă ằ ắ ẳ ẵ ặ â ầ ấ ẩ ẫ ậ e è é ẻ ẽ ẹ ê ề ế ể ễ ệ i ì í ỉ ĩ ị
  o ò ó ỏ õ ọ ô ồ ố ổ ỗ ộ ơ ờ ớ ở ỡ ợ u ù ú ủ ũ ụ ư ừ ứ ử ữ ự y ỳ ý ỷ ỹ ỵ đ
  A À Á Ả Ã Ạ Ă Ằ Ắ Ẳ Ẵ Ặ Â Ầ Ấ Ẩ Ẫ Ậ E È É Ẻ Ẽ Ẹ Ê Ề Ế Ể Ễ Ệ I Ì Í Ỉ Ĩ Ị
  O Ò Ó Ỏ Õ Ọ Ô Ồ Ố Ổ Ỗ Ộ Ơ Ờ Ớ Ở Ỡ Ợ U Ù Ú Ủ Ũ Ụ Ư Ừ Ứ Ử Ữ Ự Y Ỳ Ý Ỷ Ỹ Ỵ Đ
  ```
  Nhìn chuỗi `mình nghỉ việc · Ặc! Ỷ Ỹ Ở Ợ quỹ ngoặt nghiêng` ở 54 px (Texturina 700, opsz 72): dấu chồng (ặ, ỗ, ỹ) không chạm chữ, dấu hỏi/ngã phân biệt được.
- **Chuỗi font của mẫu: `["Texturina", "Baloo 2"]`**, độ đậm `[700, 700]`, trục `opsz = 72` cho Texturina. Thiếu Texturina (bản cài hỏng, vì font này kèm app) → vẽ bằng Baloo 2 và **báo như mọi font thiếu** (F-015 2a.7, chủ dự án chốt): `MissingFontsNotice` khi mở dự án, kiểu phụ đề/lớp tiêu đề mang "⇄ Font thay thế", có dòng trong "Kiểm tra trước khi xuất". Người dùng đổi font của kiểu này qua `FontPicker` (8.7) — khi đó áp quy tắc F-015 2a.
- Không dùng font hệ thống làm dự phòng (khác máy ra khác hình); NFC + HarfBuzz như 13.3.

#### 13.11.4 Thông số chữ
Đơn vị px ở canvas rộng 1080, nhân `k = W / 1080` như 13.4. `S` = cỡ chữ.

| Thông số | Giá trị | Ghi chú |
|---|---|---|
| Cỡ `S` | **54 px — cố định** | Mẫu: cao dòng mực ≈ 47 px ⇒ 52–56 px tuỳ font; chốt 54. Không tự co |
| Số dòng | **1 — luôn luôn** | Không xuống dòng; câu dài xử lý bằng chia cụm (13.11.6) |
| Bước dòng (hộp dòng) | 1,35 em (73 px) | Chỉ để tính hộp chữ/vùng an toàn; có 1 dòng |
| Khoảng chữ / khoảng từ | 0 / mặc định font | Từ đang nói **không** đổi cỡ, không nảy, không đổi khoảng — chỉ đổi màu (giữ cụm đứng yên, không xô chữ) |
| Màu | `hlSubFill`; từ đang nói `hlSubActive` | 13.11.7 |
| Viền | **Không** (0) | Đúng mẫu |
| Bóng | Glow mềm: màu `hlSubGlow` (đen 40%), **nhoè 14 px** (Gaussian σ ≈ 7 px), lệch **(0, +2) px**, không lan (spread 0) | Mẫu ~10–16 px, độ đậm thấp. Trên nền đen gần như không thấy; có tác dụng khi phụ đề nằm trên hình (bố cục khác, 13.11.5) |
| Chữ hoa/thường | Giữ như văn bản phụ đề | Không tự viết hoa |
| Căn | Giữa | Tâm ngang khung nguồn |
| Hiệu ứng vào/ra cụm | **Không** (xuất hiện/biến mất cắt thẳng theo khung hình) | Mẫu đổi cụm tức thì |

Thứ tự vẽ: glow của cả cụm → thân chữ (trắng/vàng). Cùng đường vẽ engine cho preview và xuất (không vẽ bằng Flutter).

#### 13.11.5 Vị trí — neo theo **mép dưới** khung nguồn
- **Đường cơ sở** của dòng phụ đề = **mép dưới khung nguồn + 248 px** (× k). Mẫu: 1264 + 248 = 1512 → mực chữ ≈ 1475–1522 (khớp đo). Neo theo đường cơ sở để đổi font không làm dòng nhảy lên xuống.
- **Ngang:** tâm dòng = tâm ngang khung nguồn (khung vừa ngang → x = 540). Bề rộng tối đa của dòng = W − 2 × 54 = **972 px** (lề an toàn 5% như 13.6).
- Khung nguồn đổi vị trí/tỉ lệ (crop F-013, bố cục F-064 trong hồ sơ creator) → phụ đề **đi theo mép dưới khung** (vùng 1 nếu nhiều vùng). Kẹp: đường cơ sở **≤ H − 192** (đáy hộp chữ không xuống quá 90% chiều cao canvas — chừa chỗ thanh nút của nền tảng đăng video); bị kẹp thì phụ đề chồng lên khung nguồn và glow giữ độ đọc.
- Không bao giờ chồng lên khối tiêu đề `hl_yellow_v1` (tiêu đề ở trên khung, phụ đề ở dưới khung).
- Dung sai nghiệm thu: ± 6 px (× k).

#### 13.11.6 Chia cụm hiển thị (câu dài → cụm ngắn hơn, không xuống dòng)
Đầu vào: đoạn phụ đề F-036 (đã NFC, đã che từ tục "piu" — mỗi âm tiết che = 1 từ) **có mốc từng từ**. "Từ" = một âm tiết/cụm ký tự cách nhau bởi khoảng trắng (như mẫu). Đoạn phụ đề trong trình sửa **giữ nguyên là câu**; engine chỉ chia cụm **lúc vẽ** — sửa chữ trong trình sửa thì cụm tự chia lại.
1. **Tối đa 3 từ/cụm**, nhắm 3. Không chia cụm vượt qua ranh giới đoạn phụ đề.
2. Số cụm của đoạn n từ = ⌈n / 3⌉, chia **đều**, cụm dài hơn đứng trước (4 → 2 + 2; 5 → 3 + 2; 7 → 3 + 2 + 2; 8 → 3 + 3 + 2). **Không** để cụm 1 từ trừ khi đoạn chỉ có 1 từ hoặc bị ép bởi bước 3–4.
3. **Ngắt ưu tiên** ngay sau `,` `.` `?` `!` `…` `:` `;` — được phép tạo cụm ngắn hơn ở đó. Khoảng nghỉ giữa hai từ liên tiếp **> 0,5 s** → bắt buộc ngắt cụm tại đó.
4. **Không tách** tên riêng trong từ điển creator (F-036 mục 14) và số + đơn vị ("3 triệu") nếu còn gói được trong ≤ 3 từ; tên > 3 từ thì tách theo bước 2.
5. **Đo bề rộng thật** của cụm ở 54 px: rộng hơn 972 px → bớt từ khỏi cụm (chia lại thành cụm ngắn hơn) cho đến khi vừa. Một từ đơn vẫn rộng hơn 972 px (hiếm: chuỗi liền rất dài như đường link) → vẫn vẽ 1 dòng, **không co, không xuống dòng**; preview trong app vẽ viền chấm `warning` 1 px quanh phần vượt lề (không vào tệp xuất), không gắn cờ.
6. Dấu câu dính vào từ đứng trước (không đứng riêng một cụm).

#### 13.11.7 Thời gian & karaoke
Tất cả là **hàm của thời gian** (không giữ trạng thái giữa các khung) → tua/scrub đến khung bất kỳ ra đúng hình; preview và xuất giống nhau.
| Quy tắc | Giá trị |
|---|---|
| Cụm hiện | Từ mốc bắt đầu của từ đầu cụm (làm tròn về khung gần nhất ở fps dự án) |
| Cụm ẩn | Mốc kết thúc từ cuối + **0,20 s** giữ; nếu cụm sau bắt đầu trong **≤ 0,40 s** sau từ cuối → giữ cụm hiện tới đúng lúc cụm sau xuất hiện (không nháy trống); nếu cụm sau bắt đầu sớm hơn mốc ẩn → cụm sau thay ngay |
| Khoảng lặng | Khoảng không lời > 0,40 s → không có chữ (đúng mẫu) |
| Thời gian hiện tối thiểu | 0,30 s/cụm — nếu cụm ngắn hơn, kéo dài vào khoảng lặng phía sau nếu có; không có chỗ thì chấp nhận ngắn |
| Từ đang nói | Từ i tô `hlSubActive` từ **mốc bắt đầu từ i** đến **mốc bắt đầu từ i+1** (khoảng nghỉ nhỏ giữa hai từ vẫn giữ từ i vàng); từ cuối cụm giữ vàng đến khi cụm ẩn |
| Từ khác | Trắng — cả từ **đã nói** lẫn **chưa nói** (chỉ một từ vàng tại một thời điểm, đúng mẫu) |
| Chuyển màu | Cắt thẳng theo khung hình, không chuyển dần |
| Không có mốc từng từ (phụ đề nhập SRT, đoạn gõ tay) | Ước lượng mốc từ theo tỉ lệ số ký tự trong đoạn (cùng cách F-036 dùng để che chữ); không gắn cờ |
| Đoạn phụ đề sửa tay làm số từ đổi | Từ mới nhận mốc ước lượng giữa hai từ có mốc gần nhất |
| Ranh giới clip con (F-074) | Chỉ dùng các từ có mốc bắt đầu nằm trong khoảng clip con; cụm cắt ngang mép được chia lại trong phạm vi đó |

#### 13.11.8 Gắn với preset & hồ sơ creator
- Preset **"Highlight mặc định"** (F-074 mục 4): `titleStyle = hl_yellow_v1` + **`subtitleStyle = hl_sub_karaoke_v1`, phụ đề chạy: bật**. Autocut highlight (F-074 3d) và clip do F-063 đề xuất áp cả hai → cùng font, cỡ, vị trí, hiệu ứng (F-074 mục 4).
- Hồ sơ creator mới lấy cùng mặc định; creator tắt phụ đề được (công tắc "Phụ đề chạy" sẵn có trong hồ sơ).
- Kiểu phụ đề áp cho **cả track phụ đề** của dự án highlight (một kiểu/track như F-036 "áp cho mọi đoạn"); trình sửa phụ đề và nhãn đoạn trên track Phụ đề hiện vạch mảnh `¦` (màu `text3` / chữ nhãn 55%) giữa các cụm trong mỗi đoạn; header track ghi "Phụ đề · karaoke" để người sửa thấy câu sẽ được chia thế nào (chỉ xem, MVP không kéo vạch — DQ-45).
- Panel Phụ đề › Kiểu phụ đề có `SubtitleStyleCard` "Phụ đề highlight · karaoke" (8.7); đổi font qua `FontPicker`.

#### 13.11.9 Tắt karaoke (công tắc trong kiểu)
Karaoke vào MVP M3 (chủ dự án chốt 2026-12-17, DQ-44). Công tắc "Tô từ đang nói" trong Kiểu phụ đề tắt được: cùng font, cỡ, vị trí, glow, chia cụm 13.11.6, **toàn bộ chữ trắng** (`karaoke.enabled = false`). Mặc định của preset: **bật**.

#### 13.11.10 Tham số gợi ý (để Dev BE/FE thống nhất trong `docs/03-architecture/`)
```json
{
  "preset": "hl_sub_karaoke_v1",
  "font": { "family": ["Texturina", "Baloo 2"], "weight": [700, 700], "axes": { "Texturina": { "opsz": 72 } } },
  "sizePx": 54, "autoShrink": false, "refCanvasWidth": 1080,
  "maxLines": 1, "align": "center", "lineHeightEm": 1.35,
  "fill": "#FFFFFF",
  "stroke": null,
  "shadow": { "color": "#000000", "opacity": 0.40, "blurPx": 14, "dxPx": 0, "dyPx": 2, "spreadPx": 0 },
  "chunk": { "maxWords": 3, "balance": true, "breakAfter": ",.?!…:;", "forceBreakGapSec": 0.5,
             "keepTogether": ["creatorDictionary", "numberUnit"], "maxWidthPx": 972 },
  "timing": { "holdSec": 0.20, "bridgeGapSec": 0.40, "minShowSec": 0.30, "transition": "cut" },
  "karaoke": { "enabled": true, "unit": "word", "activeColor": "#FAFF0B",
               "activeUntil": "nextWordStart", "pastColor": "#FFFFFF" },
  "anchor": { "to": "sourceFrameBottom", "baselineOffsetPx": 248, "safeMarginXPx": 54, "maxBaselineFromBottomPx": 192 },
  "overflow": "show_no_wrap"
}
```

#### 13.11.11 Nghiệm thu nhanh (cho Tester)
- Canvas 1080 × 1920, khung 16:9 vừa ngang: đường cơ sở y = 1512 ± 6; mực chữ ≈ 1475–1522; tâm ngang 540 ± 2; 1 dòng.
- Đoạn "có nên nghỉ việc để làm youtube toàn thời gian không ạ" (12 từ) → 4 cụm 3 từ, hiện lần lượt; mỗi lúc chỉ một từ vàng `#FAFF0B`, các từ khác trắng; khoảng lặng > 0,4 s → không có chữ.
- Đoạn 4 từ → 2 + 2 (không 3 + 1). Có dấu phẩy sau từ 2 của đoạn 5 từ → 2 + 3.
- Từ tục đã che → hiện "piu" mỗi âm tiết, karaoke chạy qua "piu" như từ thường.
- Tua tới khung bất kỳ (scrub, xuất từ giữa) → ra đúng cụm, đúng từ vàng như lúc phát liền.
- Đổi font (qua bộ chọn font) → đường cơ sở giữ nguyên, cụm chia lại theo bề rộng mới, vẫn 1 dòng.
- Canvas 720 × 1280: mọi thông số × 0,667.
