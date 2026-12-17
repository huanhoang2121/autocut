# Luồng: Chọn font (font kèm app + font trên máy) và font thiếu khi mở dự án
Mã liên quan: **F-015 mục 2a** (Must phần font kèm app; phần font trên máy Should M2 — đề xuất BA) · F-074 mục 4b (đổi font chữ tiêu đề) · F-036 (kiểu phụ đề, gồm `hl_sub_karaoke_v1`) · F-066 (chữ thumbnail) · F-073 (gói dự án chỉ ghi tên font) · F-006 (undo) · F-075 (lệnh đặt font theo tên)
Màn hình: `screens/font-picker.html` (chính) · `screens/editor.html` E2 (phụ đề highlight) · `screens/clip-inspector.html` C3 (tab Chữ — ô Font mở bộ chọn này; C6 cũ được thay)
Component: `design-system.md` 8.7 · Kiểu phụ đề highlight: `design-system.md` 13.11

> Ngày: 2026-12-17 · Người viết: Designer · Dựa trên F-015 bản cập nhật 2026-12-17. Các số "đề xuất BA" (≤ 1 s, ≤ 5 font gần đây, 30 ký tự) dùng nguyên; câu hỏi còn mở ghi ở mục 6.

## 1. Quyết định Designer (các điểm F-015 giao Designer)
| # | Điểm | Quyết định |
|---|---|---|
| 1 | Nơi mở bộ chọn | Vừa/Rộng/Lớn: **trang con trong panel phải** (không đè preview — N1). Gọn (điện thoại): **sheet 60%**, preview vẫn thấy. Nơi không có panel phải (thumbnail F-066): popover 360. |
| 2 | Câu xem trước mặc định | **Câu mẫu** `Phượng, Nguyễn, Đắk Lắk, ỷ, ữ` (đủ dấu chồng để lộ font thiếu dấu); seg "Chữ đang chọn" dùng nội dung lớp (≤ 30 ký tự). Nhớ lựa chọn. |
| 3 | Thao tác "xác nhận" | Desktop: nhấp / Enter = chọn; rê / ↑↓ = thử; Esc, "‹", nhấp ra ngoài = trả về font cũ. Mobile: chạm = thử, **Xong** = chọn, Huỷ / vuốt xuống = trả về. |
| 4 | Font máy cài thêm khi app đang mở | **Tự quét lại nền mỗi lần mở bộ chọn** + nút "↻ Làm mới"; không cần khởi động lại app. |
| 5 | Hiển thị độ đậm | Tên tiếng Việt + số ("Rất đậm · 800"), chỉ các độ đậm font có; font 1 độ đậm → ô vô hiệu kèm lý do. |
| 6 | Vị trí cờ "Font thiếu dấu tiếng Việt" trên lớp chữ | `FontFlagChip` "Ă! Thiếu dấu" ở ô Font của panel + glyph "Ă!" ở nhãn clip chữ trên timeline + `SubclipFlag` (clip con) + `PreflightItem` khi xuất. |
| 7 | Nơi xem lại thông báo font thiếu | ▾ cạnh tên dự án › **Font trong dự án** (`ProjectFontsDialog`) — cùng chỗ với Thông tin dự án (DQ-23). |
| 8 | Font mặc định khi lớp không thuộc mẫu | **Be Vietnam Pro**, độ đậm gần nhất (chốt đề xuất BA). |
| 9 | Font máy tên không phải Latin / trùng họ | Thêm tên kiểu + tên tệp ở dòng tên (màu `text3`). |
| 10 | Font trùng tên app/máy | Hai hàng riêng có thẻ nguồn **App** / **Máy**; mặc định (khi chỉ có tên) dùng bản kèm app. |

## 2. Sơ đồ — chọn font cho một lớp chữ / kiểu phụ đề
```mermaid
flowchart TD
    A[Chọn lớp chữ / kiểu phụ đề / chữ tiêu đề clip con] --> B[Nhấp ô Font ▾ · Enter · chạm]
    B --> C[Mở bộ chọn<br/>desktop: trang con panel phải · điện thoại: sheet 60%]
    C --> C1[Nhóm Gần đây + Font của app hiện ngay<br/>Font trên máy: dùng danh sách đệm, quét lại nền]
    C1 --> D{Thao tác}
    D -->|gõ tìm| D1[Lọc theo tên, không dấu<br/>không thấy → 'Không có font nào tên …' + Xoá tìm]
    D1 --> D
    D -->|rê / ↑↓ / chạm hàng| E[Thử: preview vẽ lại ≤ 200 ms<br/>chưa ghi vào dự án, không tạo bước undo]
    E --> D
    D -->|Esc · ‹ · nhấp ra ngoài · Huỷ · vuốt xuống| X[Đóng, trả về font cũ]
    D -->|nhấp · Enter · Xong| F{Font có cờ<br/>Thiếu dấu?}
    F -->|không| G[Áp font · 1 bước undo]
    F -->|có| H[MissingGlyphDialog<br/>thiếu n chữ + ví dụ ≤ 10]
    H -->|Chọn font khác| D
    H -->|Vẫn dùng| G2[Áp font · 1 bước undo<br/>lớp mang cờ Ă! Thiếu dấu]
    G --> I{Font mới có<br/>độ đậm đang dùng?}
    G2 --> I
    I -->|có| J[Xong]
    I -->|không| I1[Lấy độ đậm gần nhất, ưu tiên đậm hơn<br/>toast 'Đã đổi độ đậm 800 → 700']
    I1 --> J
    J --> K[Bố cục tính lại theo bề rộng thật:<br/>tiêu đề giữ neo đáy, ≤ 2 dòng, cờ ⇿ nếu dài<br/>phụ đề karaoke giữ đường cơ sở, chia cụm lại]
```

## 3. Sơ đồ — mở dự án trên máy thiếu font
```mermaid
flowchart TD
    A[Mở dự án / nhập gói .acpkg] --> B{Mọi font của các lớp<br/>có trên máy?}
    B -->|có| Z[Mở bình thường]
    B -->|không| C[Vẽ lớp thiếu bằng font thay thế<br/>lớp thuộc mẫu → font mặc định của mẫu<br/>lớp thường → Be Vietnam Pro]
    C --> D[MissingFontsNotice 1 lần/lần mở<br/>'Dự án dùng n font không có trên máy này… m lớp']
    D -->|Xem| E[Font trong dự án]
    D -->|✕| F[Tiếp tục làm việc<br/>lớp mang ⇄ Font thay thế]
    E -->|Thay font thiếu bằng…| G[FontPicker → áp cho mọi lớp dùng font đó<br/>1 bước undo, tên gốc bị thay]
    E -->|Chọn các lớp| H[Chọn các clip chữ trên timeline]
    F --> I{Lưu dự án}
    I --> J[Tên font gốc vẫn giữ trong dự án<br/>mở trên máy có font → hiện lại đúng font]
    F --> K[Xuất] --> L[Kiểm tra trước khi xuất:<br/>'m lớp chữ đang dùng font thay thế' — không chặn]
```
Font máy bị gỡ **trong lúc** dự án đang mở → lớp chuyển sang font thay thế ở lần vẽ kế tiếp, hiện `MissingFontsNotice` (không đóng app, không lỗi).

## 4. Trạng thái rỗng / đang tải / lỗi
| Tình huống | Hiển thị |
|---|---|
| Lần đầu mở trên máy nhiều font (tới 1000+ họ) | Danh sách hiện ≤ 1 s (ảo hoá); dòng xem trước hiện dần, chỗ chưa có là thanh xương `surface3`. |
| Đang quét lại font máy | Vòng quay nhỏ + "đang quét…" ở header nhóm "Font trên máy"; danh sách cũ vẫn chọn được; xong thì chèn/bớt hàng tại chỗ, không nhảy vị trí cuộn của hàng đang focus. |
| Không đọc được font máy | Header nhóm: "Không đọc được font trên máy" + Thử lại; nhóm Font của app vẫn dùng. |
| iPhone / Android không liệt kê được font máy | Nhóm "Font trên máy" ẩn hẳn, không báo lỗi. Khi tìm không ra: dòng gợi ý dùng máy tính / chờ nhập font. |
| Tìm không thấy | "Không có font nào tên “…”" + Xoá tìm. |
| Tệp font hỏng | Bỏ qua, không hiện hàng, không treo danh sách. |
| Lệnh F-075 đặt font theo tên không có trên máy | Lệnh trả lỗi (không tự thay) — không có UI riêng; nếu là thao tác AI, nhật ký kênh điều khiển ghi lỗi. |

## 5. Phím & cử chỉ
- Desktop (khi bộ chọn có focus): gõ = tìm · `↑`/`↓` thử · `PgUp`/`PgDn` · `Home`/`End` · `Enter` chọn · `Esc` huỷ · `Tab` sang Độ đậm. Không thêm phím toàn cục.
- Mobile: chạm = thử · Xong · Huỷ · vuốt sheet xuống = huỷ · kéo sheet lên 92% để tìm nhanh. Hàng 60 pt.
- Chuột phải trên clip chữ: thêm mục "Font…" (mở thẳng bộ chọn) và, khi lớp đang dùng font thay thế, "Thay font thiếu bằng…".

## 6. Câu hỏi mở (đã ghi ở `open-questions.md`)
- ~~DQ-46~~ **Đã chốt 2026-12-17 (theo đề xuất):** đổi font chữ tiêu đề chỉ áp clip con đang sửa + snackbar "Áp font này cho mọi chữ tiêu đề trong dự án?" [Áp tất cả] (1 bước undo); lệnh này cũng có trong menu ⋯ của panel Clip con. Clip con tạo sau theo font của hồ sơ creator/preset.
- ~~Q-F015-6~~ đã có: bộ kèm app **16 họ**, có nhóm Có chân (Lora, Merriweather, Playfair Display) và Trang trí · gothic (Texturina). Còn: Q-F015-7 (nhắc giấy phép font máy), Q-F015-8 (iPhone liệt kê được gì), Q-F015-9 (đậm giả) — của BA/Dev; thiết kế theo đề xuất BA.
