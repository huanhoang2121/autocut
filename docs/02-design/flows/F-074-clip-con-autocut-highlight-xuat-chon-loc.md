# Luồng: Clip con · Autocut highlight · Xuất chọn lọc
Mã liên quan: **F-074** (Should, MVP M3) · F-023 (xuất, **mục 8a** — đổi 2026-12-05) · F-063 (hồ sơ creator, bước duyệt, mục 15 nay do F-074 đảm nhận) · F-036 (nhận dạng có mốc từng từ) · F-015 (lớp chữ) · F-053/F-051 4c (từ tục) · F-005/F-006 (timeline, undo) · F-073 (gói mang clip con + trạng thái xuất)
Màn hình: `screens/editor.html` phần E (dải + panel Clip con, nút Autocut desktop/mobile, Android) · `screens/subclip-export.html` (hộp thoại Xuất dùng chung, xuất trên điện thoại) · `screens/talkshow-auto.html` C9, A4, B1–B3 (bước duyệt F-063 dùng Autocut; panel và xuất dùng chung) · `screens/export.html` C2 (câu nhắc giữ app mở)

> Ngày: 2026-12-05 · Người viết: Designer (đợt 5). Dựa trên F-074 (Ready), F-023 mục 8a, F-063 ghi chú lần 5, open-questions BA lần 13.
> **Đổi yêu cầu (chủ dự án chốt 2026-12-05, qua điều phối):** **iPhone không xuất chạy ngầm.** Rời app khi đang xuất → tạm dừng an toàn; mở lại app → tự xuất tiếp từ chỗ dở (banner "Tiếp tục xuất (x/n xong)"); có thông báo cục bộ nhắc mở app; trong lúc xuất app giữ màn hình không tự khoá. **Không** có Live Activity / tiến trình trên màn hình khoá cho iPhone. **Android** (phụ) vẫn xuất ngầm với thông báo có tiến trình + Tạm dừng/Huỷ. BA cần cập nhật F-023 mục 8a và F-074 mục 11 cho khớp (xem `open-questions.md` DQ-35).
> **Chốt 2026-12-07 (đóng DQ-34 … DQ-37):** phím `Ctrl/⌘+Shift+H/N/E` được duyệt; iPhone bị iOS tắt hẳn khi đang tạm dừng xuất → lần mở sau **hỏi "Tiếp tục / Huỷ"** (`subclip-export.html` B6), không tự chạy; Autocut trên đoạn chưa là clip con tự tạo clip con, 1 bước hoàn tác; tên tệp bỏ ký tự không hợp lệ ở đầu/cuối title, title tạm "HLxx" tính là rỗng. Bộ mã hoá phần cứng lỗi → tự chuyển phần mềm và báo rõ (`subclip-export.html` C16, `export.html` B/C4).

## 1. Quyết định thiết kế
| # | Nội dung | Quyết định |
|---|---|---|
| 1 | Clip con hiển thị ở đâu | **Dải "Clip con"** cao 36 (mobile 32) trên cùng timeline — không phải track (không nhận clip thả vào) — và **panel rail "◧ Clip con"** có ở **mọi dự án**. Thay panel "◧ Highlight" riêng của dự án tự dựng. |
| 2 | Chọn đoạn | Desktop: `I`/`O`, kéo trên vùng trống của dải Clip con, hoặc chọn một/nhiều clip liền nhau. Mobile: công cụ **"⟷ Đoạn"** (2 tay nắm kẹo mút) hoặc chạm khối clip con có sẵn. Đoạn chọn = khung nét đứt `accent` trên dải + lớp phủ nhạt xuyên mọi track. |
| 3 | Lối vào Autocut | (a) 2 nút ngay trong khung đoạn chọn trên dải (desktop); (b) panel phải "Vùng chọn"/"Clip con"; (c) thanh công cụ timeline nhóm AI; (d) menu chuột phải clip con; (e) mobile: thanh ngữ cảnh của công cụ Đoạn; (f) bước duyệt F-063: panel chi tiết của đề xuất (thay ô "bắt buộc nhập"). Phím `Ctrl/⌘+Shift+H` (đã duyệt 2026-12-07 — DQ-34). |
| 4 | Autocut trên đoạn chưa là clip con | **Tự tạo clip con** (mã kế tiếp) rồi chạy — vì F-074 3e đặt title cho clip con. Một bước hoàn tác gỡ cả việc tạo. (Đã chốt 2026-12-07 — DQ-36.) |
| 5 | Trạng thái đang chạy | Panel phải (desktop) / sheet nửa màn hình (mobile) có các bước + % + "Huỷ — clip con giữ nguyên"; khối clip con có sọc chạy; sửa **bên trong** khoảng đó tạm khoá. Đã có phụ đề → thường ≤ 3–5 s nên thẻ tự chuyển sang kết quả. |
| 6 | Kết quả | `AutocutResultCard`: chữ tiêu đề đã chèn (+ Sửa), format, mép đã dời bao nhiêu (+ nghe), số chỗ từ tục chờ duyệt (+ Mở duyệt), cờ. Preview hiện ngay chữ + bố cục 9:16. Chip "✦ Autocut" trên preview, ✦ trên khối clip con. |
| 7 | Android không có nhận dạng | Vẫn áp format, chèn **khung chữ trống** (nét đứt trên preview), cờ "T Chưa có chữ tiêu đề", banner "Nhận dạng giọng nói chưa hỗ trợ trên Android", ô gõ chữ trong sheet; không nắn mép, không quét từ tục. |
| 8 | Trạng thái xuất | `SubclipStatusTag`: Chưa xuất (viền xám) · ✓ Đã xuất (`success`) · ↻ Đã sửa sau khi xuất (`warning`; panel hẹp ghi "↻ Đã sửa") · ! Lỗi lần trước (`danger`). Chữ + glyph + viền (N6). |
| 9 | Mã HL | Chữ liền = **đã khoá** (đã xuất); gạch chân nét đứt = **tạm** (còn đổi theo thứ tự timeline) — theo đề xuất BA Q-F074-3. "Đánh số lại theo timeline…" ở menu ⋯ panel, có xác nhận. |
| 10 | Hộp thoại Xuất | **Một hộp thoại dùng chung** (`SubclipExportDialog`): dự án có clip con → seg "Cả dự án thành 1 tệp" / "Các clip con". Thay hộp thoại "Xuất hàng loạt" riêng của F-063 (B3/B4 cũ). Chọn sẵn "Cần xuất" = chưa xuất + đã sửa + lỗi. |
| 11 | Tên tệp | Mẫu tên dạng thẻ biến (`{ngày live}` `{HL}` `{title}` `{tên dự án}`), mặc định theo hồ sơ creator; dòng "Ví dụ". Không ghi đè: đã xuất & chưa sửa → bỏ qua; đã sửa → `_v2`. Ký tự không hợp lệ ở đầu/cuối title bị bỏ, ở giữa thay `_`; title tạm "HLxx" tính là rỗng (chốt 2026-12-07 — DQ-37): `…không ạ.mp4`, `…bao nhiêu_v2.mp4`, `12042026_HL06.mp4`. |
| 12 | Xuất trên điện thoại | **iPhone:** chỉ xuất khi app mở — màn hình không tự khoá; rời app → dừng ≤ 2 s, xoá phần dở của clip đang xuất, thông báo cục bộ "Xuất tạm dừng — mở app để tiếp tục"; mở lại → tự xuất tiếp + banner; iOS đã tắt hẳn app trong lúc tạm dừng → lần mở sau hỏi "Tiếp tục / Huỷ" (B6, chốt 2026-12-07). **Android:** xuất ngầm, thông báo tiến trình (Tạm dừng / Huỷ), thông báo kết thúc. Desktop: như F-023 (Chạy nền → Trung tâm tác vụ). |

## 2. Sơ đồ — Autocut highlight
```mermaid
flowchart TD
    A[Chọn đoạn: I/O · kéo trên dải Clip con · chọn clip · mobile công cụ Đoạn<br/>hoặc chọn clip con có sẵn] --> B{Bấm ✦ Autocut highlight}
    B -->|đoạn chồng clip con khác / dưới 1 s / đủ 200| X0[Snackbar giải thích, không làm gì]
    B -->|dự án không cùng tỉ lệ format| N[Hỏi: tạo dự án highlight mới chứa đoạn này?]
    N -->|Huỷ| Z[Không đổi]
    N -->|Tạo & mở| B2
    B -->|clip con dài hơn 10 phút| W[Cảnh báo thời gian · Vẫn chạy / Huỷ]
    W --> B2
    B -->|clip con có chữ sửa tay| M[Giữ chữ đã sửa - mặc định / Thay bằng chữ tự động]
    M --> B2
    B --> B2[Đoạn chưa là clip con → tạo clip con HLxx]
    B2 --> C{Đã có phụ đề / nhận dạng cho đoạn?}
    C -->|có| D[Dùng văn bản đã có — ưu tiên phụ đề đã sửa tay]
    C -->|không, có F-036| E[Nhận dạng chỉ đoạn ± 5 s · % · Huỷ]
    C -->|không, Android thiếu F-036| G[Áp format · khung chữ trống · cờ Chưa có chữ<br/>báo Nhận dạng giọng nói chưa hỗ trợ trên Android]
    E -->|Huỷ| Z
    E --> D
    D --> F[Tìm câu hỏi theo hồ sơ · rút gọn 1–2 dòng · che từ tục<br/>chèn lớp chữ tiêu đề · áp format · đặt title nếu title tạm/do Autocut<br/>nắn mép ≤ ±1,0 s nếu bật · quét từ tục → chờ duyệt]
    F --> R[Kết quả: chữ · format · mép · số từ tục · cờ<br/>1 bước hoàn tác]
    G --> R
    R --> S[Sửa tay: chữ F-015 · mép khối clip con · Duyệt từ tục · title F2]
    S -->|Chạy lại| B
```

## 3. Sơ đồ — Xuất chọn lọc & xuất trên điện thoại
```mermaid
flowchart TD
    A[Xuất · Ctrl+E · ⇪ Xuất… ở panel Clip con] --> B{Dự án có clip con?}
    B -->|không| F023[Hộp thoại F-023 như cũ + gợi ý tạo clip con]
    B -->|có| C[Seg: Cả dự án / Các clip con]
    C -->|Cả dự án| F023
    C -->|Các clip con| D[Danh sách theo timeline · chọn sẵn Cần xuất<br/>mẫu tên · số bắt đầu · thư mục · thiết lập chung · kiểm tra]
    D -->|chọn 0| D0[Nút Xuất vô hiệu]
    D -->|Xuất n clip| E[Chụp trạng thái dự án · xuất lần lượt]
    E --> E1[Mỗi clip: % riêng · Huỷ clip này / Bỏ · lỗi → chạy tiếp]
    E -->|hết bộ nhớ| X1[Dừng cả lô · giữ clip xong]
    E -->|Huỷ cả lô| X2[Dừng ≤ 2 s · xoá tệp dở · giữ clip xong]
    E1 --> T[Tổng kết: xong / bỏ qua / lỗi / huỷ · tên tệp đầy đủ<br/>Xuất lại clip lỗi · Mở thư mục / Lưu ra Tệp / Chia sẻ]
    E --> P{Điện thoại: người dùng rời app?}
    P -->|iPhone| P1[Dừng ≤ 2 s · xoá phần dở clip đang xuất<br/>thông báo cục bộ: Xuất tạm dừng — mở app để tiếp tục]
    P1 -->|mở lại app, dự án không đổi| P2[Banner Tiếp tục xuất x/n xong · tự chạy từ clip dở]
    P1 -->|mở lại app, dự án đã đổi| P3[Hỏi: Xuất theo bản hiện tại / Dừng ở đây]
    P1 -->|iOS đã tắt hẳn app, mở lại| P4[Hộp thoại Xuất chưa xong: Tiếp tục xuất n clip / Huỷ]
    P4 -->|Tiếp tục| E
    P4 -->|Huỷ| P5[Giữ clip đã xong · clip còn lại thành Lỗi lần trước]
    P2 --> E
    P -->|Android| Q[Xuất ngầm · thông báo tiến trình: Tạm dừng / Huỷ<br/>xong → thông báo Đã xuất x/n clip → chạm mở tổng kết]
    Q --> T
```

## 4. Các bước chi tiết

### 4.1 Tạo clip con (`editor.html` E1, EM1)
1. Chọn đoạn (mục 1 bảng quyết định). Panel phải hiện "Vùng chọn": vào/ra, dài, nút Autocut, nguồn lời nói (phụ đề có sẵn / cần nhận dạng / không hỗ trợ), tuỳ chọn nắn mép (mặc định bật), "＋ Chỉ tạo clip con".
2. "Chỉ tạo clip con" → HLxx với title tạm `HLxx`. Không hợp lệ (< 1 s, chồng, quá 200) → snackbar, không tạo.
3. Ranh giới đi theo nội dung (trim/chèn/xoá/đổi tốc độ); xoá hết nội dung → clip con bị xoá kèm snackbar Hoàn tác.

### 4.2 Autocut highlight (E1→E2, E3a–f, EM2–EM4)
- Đang chạy: bước "Lời nói" (dùng lại / nhận dạng đoạn ± 5 s) → "Câu hỏi" → "Chèn chữ, áp format" → "Nắn mép" → "Quét từ tục → chờ duyệt". Huỷ → không đổi gì.
- Kết quả: như quyết định 6. Mép không dời được (> 1,0 s) → dòng cam "⇹ Mép có thể cắt chữ — kiểm tra". Không thấy câu hỏi → lấy câu có nghĩa đầu tiên + cờ "? Không thấy câu hỏi — kiểm tra chữ". Nhiều câu hỏi → cờ "≡ Nhiều câu hỏi". Không có lời nói → cờ "∅ Không có lời nói", không chèn chữ.
- Nhiều clip con (Should): "✦ Autocut i/n · HLxx", huỷ phần còn lại (clip xong giữ kết quả).
- Trong bước duyệt F-063 (`talkshow-auto.html` C9): clip thủ công không bắt buộc chữ; nút Autocut ở panel chi tiết; "Tạo dự án" tự Autocut các clip thủ công chưa có chữ; không ra chữ → vẫn tạo, cờ + liệt kê ở tổng kết.

### 4.3 Xuất chọn lọc (`subclip-export.html` A1, A2, B1)
- Hàng: ô chọn · mã · title (xuống dòng) + dòng phụ (cờ, "→ lưu bản mới _v2", "Lần trước: bị huỷ") · thời lượng · vị trí · trạng thái (+ thời điểm). Phím: `↑`/`↓`, `Space`, `Ctrl/⌘+A`, `Enter` = Xuất.
- Chân: số đã chọn, tổng thời lượng, dung lượng ước tính; kiểm tra trước khi xuất (từ tục chưa duyệt, đang tách, thiếu media, dung lượng).
- Tiến độ: "Đang xuất clip i/n", % cả lô + còn lại, hàng đang chạy có %; Huỷ clip này / Bỏ (hàng chờ) / Huỷ cả lô. Tổng kết: như sơ đồ; bảng ảnh khung đầu (Should).

### 4.4 Xuất trên điện thoại (`subclip-export.html` B, C9–C15; `export.html` C2)
- **iPhone**: dòng nhắc dưới nút Xuất "Giữ app mở khi xuất · rời app sẽ tạm dừng, mở lại tự xuất tiếp"; lần đầu xin quyền thông báo với lý do "nhắc bạn khi xuất bị tạm dừng" (C9). Trong lúc xuất: màn hình không tự khoá; banner "Giữ app mở…"; đi màn khác trong app vẫn xuất (chip "⇪ 2/4" để quay lại hàng đợi). Rời app → tạm dừng (B3) → mở lại → "Tiếp tục xuất (x/n xong)" (B4) → tổng kết (B5). Nếu trong lúc tạm dừng iOS đã tắt hẳn app → lần mở sau hiện hộp thoại "Xuất chưa xong" với **Tiếp tục xuất n clip / Huỷ** (B6); Huỷ giữ tệp đã xong, clip còn lại thành "Lỗi lần trước". Quyền thông báo bị từ chối → banner C11.
- **Bộ mã hoá phần cứng lỗi** (mọi nền tảng): tự chuyển sang bộ mã hoá phần mềm, báo ở hàng đang xuất và ở tổng kết (C16; xuất một video: `export.html` B, C4).
- **Android**: xuất ngầm; thông báo tiến trình "Clip i/n — HLxx title", % cả lô, còn lại, nút Tạm dừng / Huỷ; trạng thái tạm dừng có Tiếp tục / Huỷ; kết thúc "Đã xuất x/n clip" / "Xuất lỗi · tên" → chạm mở tổng kết (C12, C13).
- Áp dụng cho cả xuất một dự án (F-023) — cùng câu chữ, thay "clip i/n" bằng tên dự án.

## 5. Trạng thái
| Chỗ | Rỗng | Đang tải / chạy | Lỗi / biên |
|---|---|---|---|
| Panel Clip con | "Chưa có clip con — chọn một đoạn trên timeline rồi bấm ＋ Clip con hoặc ✦ Autocut highlight" | Đang Autocut: hàng có sọc chạy + % | Thiếu media: cờ đỏ "! Thiếu media"; khoảng trống: cờ "▯" |
| Dải Clip con | Chỉ hiện đường mảnh + gợi ý "Kéo để chọn đoạn" khi di chuột | Khối sọc chạy | Kéo chồng: phần chồng tô đỏ nhạt, snap dừng ở mép bên cạnh |
| Autocut | Nút vô hiệu khi không có đoạn/clip con chọn | E3a / E3b / EM2 | Thiếu mô hình (chặn + Cài đặt › Mô hình AI); Android không nhận dạng (EM4); không lời nói; huỷ |
| Hộp thoại Xuất | Không có clip con → chỉ F-023 + gợi ý (C1); chọn 0 → nút vô hiệu (C2) | A2a, B2 | Trùng tên bỏ qua (C3); hết bộ nhớ (C4); lệch khung (C5); gián đoạn (C6) |
| iPhone khi rời app | — | Tạm dừng + thông báo (B3) | Dự án đã đổi khi tạm dừng (C14); thông báo bị tắt (C11); iOS tắt hẳn app → hỏi Tiếp tục / Huỷ (B6) |
| Android nền | — | Thông báo tiến trình (C12) | Thông báo lỗi (C13) |

## 6. Phím tắt (đã duyệt 2026-12-07 — DQ-34)
| Phím | Hành động |
|---|---|
| `Ctrl/⌘` + `Shift` + `H` | ✦ Autocut highlight cho đoạn / clip con đang chọn |
| `Ctrl/⌘` + `Shift` + `N` | Tạo clip con từ đoạn chọn (không Autocut) |
| `Ctrl/⌘` + `Shift` + `E` | Mở hộp thoại Xuất ở tab "Các clip con" |
| `F2` | Đổi title clip con đang chọn (nghĩa sẵn có "đổi tên") |
| `Delete` | Khi focus ở panel Clip con: xoá clip con (chỉ xoá đánh dấu) |
| `I` / `O`, `Alt` + `X` | Đặt / bỏ đoạn chọn (nghĩa sẵn có) |

## 7. Responsive
| Lớp | Bố cục |
|---|---|
| Lớn / Rộng (≥ 1024) | Như E1/E2: rail + panel Clip con 276, panel phải thông tin clip con/Autocut 320, dải Clip con 36. Hộp thoại Xuất 760 (Rộng: 720, cột "Vị trí" ẩn, đưa xuống dòng phụ). |
| Vừa (600–1023) | Panel Clip con là ngăn kéo đẩy; Autocut ở side sheet 320; hộp thoại Xuất toàn chiều rộng − 48, cột Vị trí và Dài gộp vào dòng phụ. |
| Gọn (< 600, điện thoại) | Công cụ "⟷ Đoạn", thanh ngữ cảnh (EM1), sheet đang chạy/kết quả (EM2–EM4); danh sách clip con là trang toàn màn hình (mục "◧ Clip con" thanh đáy); Xuất là sheet (B1), hàng đợi toàn màn hình (B2). |

## 8. Ghi chú cho Dev FE
- Dải Clip con vẽ chung `CustomPainter` với thước; nút trong khung đoạn chọn là widget nổi đặt theo toạ độ đoạn (ẩn khi đoạn hẹp hơn 300 px — khi đó chỉ còn ở panel phải).
- Trạng thái "Đã sửa sau khi xuất" tính từ engine (thay đổi hình/tiếng trong khoảng sau lần xuất thành công) — UI chỉ hiển thị; trạng thái xuất không bị undo.
- iPhone: khi app vào nền trong lúc xuất, FE gọi engine dừng an toàn và đặt thông báo cục bộ (không đăng ký tác vụ nền); khi về trước, tự gọi tiếp tục nếu "ảnh chụp" dự án không đổi. Lưu trạng thái lô (đã xong / còn lại / thời điểm tạm dừng) xuống đĩa ngay khi tạm dừng để lần khởi động sau (app đã bị iOS tắt) hiện được hộp thoại B6. Giữ màn hình sáng (`wakelock`) chỉ trong lúc xuất.
- Màn hình khoá/thông báo trong mockup là minh hoạ; app chỉ cung cấp tiêu đề, nội dung, (Android) % và nút.
