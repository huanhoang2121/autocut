# Màn hình — Autocut (đợt 1 → đợt 7)

> **Cập nhật 2026-12-24** (đợt 7): `m2-inspector.html` mới — panel và khay điện thoại cho các tính năng M2 còn thiếu (F-004, F-009, F-016, F-018, F-020, F-021, F-031, F-055). Chi tiết: mục 16 và bảng thay đổi (dòng 2026-12-24).

> **Cập nhật 2026-12-17** (đợt 6): bộ chọn font F-015 mục 2a (`font-picker.html` mới) và kiểu phụ đề "Phụ đề highlight · karaoke" (`hl_sub_karaoke_v1`, design-system 13.11) theo clip highlight mẫu thứ hai; preview `editor.html`, `subclip-export.html` có phụ đề. Chi tiết: bảng "2026-12-07 — thay đổi" (các dòng 2026-12-17).

> **Cập nhật 2026-12-07** (chủ dự án chốt DQ-28 … DQ-37 theo đề xuất): hộp hỏi "Tiếp tục / Huỷ" khi iOS đã tắt app lúc tạm dừng xuất, thông báo tự chuyển bộ mã hoá phần mềm, ô "Kiểm kỹ gói sau khi xuất", gợi ý xoá tệp gói sau khi nhập trên điện thoại, banner iPhone sắp hết hạn, tên tệp clip con theo DQ-37, phím F-074 đã duyệt, sửa lưới media `editor.html`. Chi tiết: bảng "2026-12-07 — thay đổi" cuối tệp.

> Đợt 5 (2026-12-05): F-074 clip con / ✦ Autocut highlight / xuất chọn lọc; xuất trên điện thoại theo quyết định mới (iPhone tạm dừng khi rời app + tự tiếp tục, Android xuất ngầm). Mục 14, 15 và bảng "Đợt 5 — thay đổi".

> Ngày: 2026-12-04 · cập nhật 2026-12-05 (đợt 3 — yêu cầu đổi: F-073 gói dự án, creator + preset từ tục, gỡ cấm nhạc dùng chung, F-071, thumbnail chỉ trích câu, F-063 chỉ máy tính; **đợt 4** — màn hình Tự dựng talkshow F-063, phần D của `editor.html`) · Người viết: Designer · Đợt 1 đã được chủ dự án duyệt; đợt 2–4 giữ nguyên token và component, chỉ bổ sung (`design-system.md` 8.3, 8.4, 8.5).
> Mỗi màn hình là **một tệp HTML tĩnh tự chứa** (CSS/JS nội tuyến, không tải tài nguyên ngoài, dữ liệu giả tiếng Việt). Mở trực tiếp bằng trình duyệt; nút **Tối / Sáng** ở đầu trang đổi theme. Chấm tím có số là chú thích, giải thích ngay dưới khung.
> Mỗi tệp có khung **desktop 1440 × 900** và **mobile dọc 390 × 844** (thân máy viền đen không tính vào kích thước). Token, số đo, phím tắt: `../design-system.md`. Luồng: `../flows/`.
> Icon trong mockup là ký tự tạm; bộ icon line 1,5 px nguyên bản vẽ ở đợt sau. Tên kênh/creator ("Cáo Đỏ"…) là hư cấu.

## Trạng thái sẵn sàng cho Dev FE
| Màn hình | Tệp | Mã F | Sẵn sàng |
|---|---|---|---|
| Dự án (home) | `home.html` | F-001, F-003, F-002, F-062; đợt 3: F-073 (lối vào), F-051 4c (chọn creator), F-063 mục 19 | Sẵn sàng (đợt 3 thêm: nút Nhập gói, ô Creator, menu Xuất gói, nhãn ◐ Từ gói, C3 mobile Tự dựng talkshow vô hiệu; 2026-12-07: C4 banner iPhone sắp hết hạn) |
| Màn hình dựng | `editor.html` | F-005, F-006, F-007, F-008, F-002, F-062, F-051, F-053, F-054, F-055, F-056, F-058 (bộ chọn), F-036 (track), F-064 (lối vào) | Sẵn sàng — bố cục, timeline, vùng, panel thuộc tính vùng. Panel thuộc tính clip: xem `clip-inspector.html`. Cần thêm (đợt 2): nút "Thumbnail" ở thanh tiêu đề, nút "Mở đầy đủ" ở panel Từ cấm. Đợt 3 **đã vẽ** (phần D): nút ▾ cạnh tên dự án → Thông tin dự án (D1; mobile nút ⓘ ở `project-package.html` B4), chip "◐ Media một phần" (D1) + giới hạn trim (D3), dòng nguồn kiểu xử lý trong RegionInspector (D1), dải Cảnh + đường keyframe âm lượng (D2; panel ở `music.html` E1) |
| Duyệt từ tục | `mute-review.html` | F-053, F-052, F-051, F-065, F-054 | Sẵn sàng. Bản đầy đủ của danh sách từ cấm: `banned-words.html`. Đợt 3: dòng nguồn kiểu xử lý + popover "Đổi cho đợt này" (C4) |
| Phụ đề | `subtitles.html` | F-036, F-015 | Sẵn sàng (số ký tự/dòng mặc định chờ Q-F036-1, giá trị đổi được) |
| Export | `export.html` | F-023, F-001, F-051, F-053, F-056 | Sẵn sàng (tuỳ chọn kèm SRT chờ Q-F023-2). Đợt 2 thêm nhóm **Bộ mã hoá** — chờ BA bổ sung F-023 (DQ-18 a/b) trước khi dựng phần này. 2026-12-07: tự chuyển bộ mã hoá phần mềm + báo (B, C4) — sẵn sàng |
| Bố cục nhiều vùng | `layout.html` | F-064 | Sẵn sàng (Q-19 đã trả lời: tối đa 5 vùng, tròn và theo thời gian là v2) |
| *Đợt 2* | | | |
| Thuộc tính clip | `clip-inspector.html` | F-009, F-013, F-014, F-015 | Sẵn sàng. Chờ: độ mờ (Q-F013-1), tốc độ khi chọn nhiều clip (Q-F009-1). Bộ chọn font: dùng `font-picker.html` (C6 cũ đã thay) |
| *Đợt 6 (2026-12-17)* | | | |
| Bộ chọn font · kiểu phụ đề highlight | `font-picker.html` | F-015 mục 2a, F-036 (kiểu phụ đề), F-074 4b, F-066 | **Sẵn sàng** phần font kèm app (Must). Phần font trên máy: thiết kế xong, chờ BA chốt Should M2 + Dev trả lời Q-F015-8 (iPhone). Phần D (kiểu phụ đề karaoke): **sẵn sàng** — karaoke vào M3, font Texturina 700 opsz 72 (chốt 2026-12-17); engine vẽ, FE chỉ có thẻ chọn kiểu + ô font |
| Từ cấm & dữ liệu đã học | `banned-words.html` | F-052, F-065 | Sẵn sàng giao diện; danh sách mặc định chờ skill của chủ dự án (Q-F052-1), mockup dùng dữ liệu giả |
| Nhạc | `music.html` | F-058, F-055, F-056; đợt 3: F-058 mục 6–7c (phần D), F-071 (phần E) | Sẵn sàng. Nguồn online là "Sắp có". Phần D: cài đặt "Cho phép gỡ cấm" chưa vẽ (chờ Q-F058-2) |
| Thumbnail | `thumbnail.html` | F-066 (F-067..069 chỉ chừa chỗ) | Sẵn sàng khung chung; phong cách/mẫu theo creator chờ skill thumbnail (Q-04). Đợt 3: câu chữ chỗ chừa sửa theo Q-29 + C9 nhãn "Cần viết lại" (cho v2) |
| Cài đặt | `settings.html` | F-023, F-051, F-053, F-054, F-036, F-065, F-055, F-058, F-064, F-066, F-062; đợt 3: F-051 4c, F-058 7a, F-071 | Sẵn sàng. Đổi tên/xoá creator chờ DQ-15; mục Xuất video chờ DQ-18 |
| *Đợt 3* | | | |
| Gói dự án | `project-package.html` | F-073 (+ F-063 mục 19, F-051 4c, F-001) | Sẵn sàng. Đuôi `.acpkg` (chốt 2026-12-07); ô "Kiểm kỹ gói sau khi xuất" (A1, B1); gợi ý xoá tệp gói sau khi nhập trên điện thoại (B5). Số liệu hiệu năng chờ Q-F073-5 (không ảnh hưởng bố cục) |
| *Đợt 4* | | | |
| Tự dựng talkshow | `talkshow-auto.html` | F-063 (Talkshow hỏi–đáp, chỉ máy tính) + F-062, F-002, F-036, F-053, F-051 4c, F-015, F-023, F-073 | Sẵn sàng phần Thiết lập, Phân tích, Duyệt, Tạo dự án, Nguồn bị thay. *Đợt 5:* panel Highlight → panel Clip con dùng chung; Xuất hàng loạt (B3/B4 cũ) → hộp thoại Xuất dùng chung; clip thủ công có ✦ Autocut (C9). DQ-28 … DQ-30, DQ-32 đã chốt 2026-12-07 theo đúng thiết kế (không đổi mockup). Highlight game: chỉ thẻ "Sắp có" |
| *Đợt 5* | | | |
| Clip con & Autocut highlight | `editor.html` phần E | F-074 mục 1–6 (+ F-036, F-015, F-053, F-063 hồ sơ creator) | Sẵn sàng: dải + panel Clip con, đoạn chọn, nút Autocut, đang chạy, kết quả, sửa tay, các hộp thoại phụ (E3), mobile iPhone EM1–EM3, Android EM4. Phím đã duyệt (DQ-34) và Autocut trên đoạn chưa là clip con đã chốt (DQ-36) — 2026-12-07 |
| Xuất clip con & xuất trên điện thoại | `subclip-export.html` | F-074 mục 7–11, F-023 8a (đổi 2026-12-05), F-063 mục 15 | Sẵn sàng phần hộp thoại Xuất dùng chung (desktop + sheet mobile), tiến độ, tổng kết. Phần điện thoại theo quyết định mới (iPhone tạm dừng/tự tiếp tục, bị iOS tắt → hỏi Tiếp tục / Huỷ ở B6, Android xuất ngầm) — thiết kế đã chốt (DQ-35); BA vẫn cần sửa F-023 8a/F-074 11 trước khi Tester viết test. Tên tệp theo DQ-37 (đã sửa ví dụ); C16 tự chuyển bộ mã hoá phần mềm |
| *Đợt 7 (2026-12-24)* | | | |
| Panel & khay M2 | `m2-inspector.html` | F-004, F-009, F-016, F-018, F-020, F-021, F-031, F-055 | Sẵn sàng, trừ các điểm chờ chốt: phím mới (DQ-47), giá trị mặc định BA đề xuất (Q-F004-1/2, Q-F016-1, Q-F018-1, Q-F020-1/3, Q-F031-1), độ đục (Q-F013-1), bo góc/viền (Q-F013-2), tốc độ nhiều clip (Q-F009-1). F-075 **chưa có thiết kế** (DQ-49) |

---

## 1. `home.html` — Dự án
**Kích thước:** sidebar 220 · vùng chính linh hoạt · cột Tải về 340. Thẻ dự án lưới 5 cột (≥ 1440), 4 cột (1024–1439), 3 cột (600–1023), 2 cột mobile.
**Nội dung:** 3 lối bắt đầu (Dự án mới với 4 tỉ lệ, 9:16 tô sẵn · Nhập từ link · Kéo tệp), lưới dự án (ảnh theo tỉ lệ, thời lượng, tỉ lệ, sửa cuối; trạng thái thiếu tệp, cần cập nhật app), hàng đợi tải (đang tải, chờ, chờ mạng, nguồn đã thay đổi, danh sách phát chưa hỗ trợ, xong). Hộp thoại phân tích link với ô xác nhận quyền bắt buộc. Trạng thái rỗng, xác nhận xoá, dùng lại tệp đã tải.
**Tương tác**
| | Desktop | Mobile |
|---|---|---|
| Tạo dự án | Click ô tỉ lệ; `Ctrl/⌘+N` (9:16) | Nút "＋ Dự án mới" → sheet tỉ lệ + nguồn |
| Mở dự án | Double-click / Enter | Chạm |
| Menu dự án | Chuột phải / nút ⋯: Mở, Đổi tên (F2), Nhân bản (Ctrl+D), Liên kết lại, Xoá (Del) | Nhấn giữ |
| Nhập link | Dán vào ô, `Ctrl/⌘+L` từ mọi nơi | Nút "Dán link" (tự đọc clipboard nếu có link) |
| Kéo tệp | Thả vào cửa sổ → dự án 9:16 mới | — |
| Hàng đợi | Kéo đổi thứ tự; tạm dừng/huỷ | Tab Tải về; vuốt trái để Huỷ/Xoá |

## 2. `editor.html` — Màn hình dựng (quan trọng nhất)
**Bố cục desktop 1440 × 900:** thanh tiêu đề 44 · hàng giữa 476 (rail 60 · panel trái 276 · preview linh hoạt · panel phải 320) · timeline 380 (thanh công cụ 36 · thước 24 · track 300 · tổng quan 20). Timeline kéo cao/thấp được (200 px – 60% chiều cao). Panel trái thu gọn bằng `Ctrl+\`, panel phải tự ẩn khi không chọn gì → preview rộng ra; panel **không bao giờ nổi đè** preview.
**Mobile 390 × 844:** thanh tiêu đề 44 · preview 280 · thanh phát 40 · timeline (playhead cố định giữa) · thanh công cụ đáy 64 cuộn ngang. Thuộc tính mở bằng bottom sheet nửa màn hình (đáy sheet không vượt quá track chính để vẫn thấy vùng đang chỉnh).
**Tablet:** xem `design-system.md` mục 6.

**Phần C (component phụ)** trong tệp: bảng ký hiệu 13 loại vùng; menu chuột phải vùng; panel vùng nhạc; bộ chọn nhạc thay thế; StemMixer tách nhạc; trung tâm tác vụ; snackbar; màn hình dựng rỗng.

**Tương tác chính**
| Thao tác | Desktop | Mobile |
|---|---|---|
| Phát/dừng, đi khung | Space, ←/→, Shift+←/→ (1 s), J/K/L (chờ Q-F007-2) | Nút phát; kéo timeline để tua |
| Zoom timeline | Ctrl+cuộn / chụm trackpad tại con trỏ; Ctrl+=/−; Shift+Z vừa | Chụm 2 ngón |
| Chọn / chọn nhiều | Click; Ctrl/Shift+click; kéo khung trên vùng trống | Chạm; nút "Chọn nhiều" trong thanh đáy |
| Di chuyển clip | Kéo (snap mặc định bật, giữ Alt để tạm tắt) | Nhấn giữ 300 ms rồi kéo |
| Trim | Kéo mép clip (vùng bắt 8 px) | Tay nắm 14 × 40, vùng chạm 44 × 44, kính lúp |
| Cắt | S (clip chọn, hoặc track chính) | Nút Cắt |
| Tắt tiếng từ (F-054) | Công cụ B rồi click sóng âm; M = tại playhead; [ ] mở rộng; E đổi mép; Alt+←/→ ±10 ms; P nghe; giữ Q nghe gốc | Nút "Tắt tiếng tại playhead" 48 pt hoặc chạm sóng âm; gợi ý phóng to khi 1 điểm chạm > 100 ms |
| Vùng nhạc (F-055) | Công cụ G rồi kéo chọn; I/O rồi Shift+G; R thay nhạc | Công cụ Vùng nhạc: 2 tay nắm → Tạo |
| Tách nhạc (F-056) | Menu clip / nút thanh công cụ; Shift+Q A-B | Thanh đáy khi chọn clip |
| Menu ngữ cảnh | Chuột phải (clip, sóng âm, vùng, đề xuất, header track, vùng trống) | Nhấn giữ |
| Hoàn tác | Ctrl/⌘+Z, Ctrl/⌘+Shift+Z | Nút ↶ ↷ trên thanh tiêu đề |

**Quy tắc hiển thị vùng** (tóm tắt, chi tiết `design-system.md` 2.3): hồng = từ cấm, vàng = nhạc, xanh băng (dải đáy) = tách nhạc; thanh trên = vùng thật; thêm thanh dưới = toàn bộ âm; nét đứt = đề xuất; cam + ? = cần xem; gạch chéo = ước lượng; sọc chạy = đang tách giọng; tam giác trắng = thủ công; chấm đáy = vị trí từng tiếng "piu".

## 3. `mute-review.html` — Duyệt kết quả quét từ tục
**Desktop:** panel duyệt 420 ở cột phải chiếm cả chiều cao (hàng giữa + timeline); panel trái thu về rail. Hàng danh sách cao tự động (2–3 dòng, tối thiểu 56). Chân panel cố định với nút Áp dụng.
**Mobile:** trang toàn màn hình; đầu trang dính: preview 9:16 thu nhỏ + dải sóng âm quanh chỗ đang chọn + 2 nút nghe; hàng 68 pt, checkbox vùng chạm 44 pt; nút Áp dụng 48 pt cố định đáy. Trang "Gợi ý học từ mới" (F-065) dạng thẻ.
**Nội dung khác:** hộp thoại bắt đầu quét, trạng thái đang quét / không tìm thấy / danh sách trống / cần tải mô hình, danh sách từ cấm rút gọn.
**Tương tác**
| | Desktop | Mobile |
|---|---|---|
| Đi mục | ↑/↓ (timeline + playhead theo) | Chạm hàng |
| Nghe | Enter (gốc), Shift+Enter (đã xử lý), tự nghe khi chọn (bật/tắt bằng nút loa) | Nút ▶ ở hàng / 2 nút ở đầu trang |
| Chọn/bỏ | X; Shift+X chọn cùng mục; Chọn tất cả / Bỏ chọn | Chạm checkbox |
| Chỉnh mép đề xuất | Kéo trên timeline (≤ 10 ms) | Mở hàng → tay nắm kẹo mút |
| Áp dụng | Ctrl/⌘+Enter | Nút đáy |
| Đồng bộ | Click đề xuất trên timeline → hàng tương ứng được focus | — |

## 4. `subtitles.html` — Phụ đề
**Desktop:** panel Phụ đề 420 cột trái (cả chiều cao), panel Kiểu 300 cột phải, timeline có track phụ đề cao 36. Thanh Tìm & thay mở ngay dưới thanh lệnh.
**Mobile:** trang Phụ đề có preview thu nhỏ, segmented Đoạn | Kiểu; chạm đoạn để sửa, bàn phím có thanh phụ (đoạn trước/sau, Tách, Gộp, Che, phát).
**Tương tác:** Enter lưu & sang đoạn sau (tự phát) · Shift+Enter xuống dòng · Alt+↑/↓ đoạn trước/sau · Ctrl+Enter phát lại · Ctrl+K tách · Ctrl+J gộp · Ctrl+M che/bỏ che · Ctrl+F / Ctrl+H tìm/thay · kéo mép đoạn trên timeline · kéo phụ đề trên preview (hút giữa + 15% đáy).
**Hộp thoại:** tạo phụ đề tự động (phạm vi, clip, ký tự/dòng, số dòng), xác nhận thay phụ đề có sẵn, trạng thái đang nhận dạng / rỗng / nhập SRT / lỗi tệp.

## 5. `export.html` — Xuất video
**Desktop:** hộp thoại 640 × 868 (đợt 2 nới rộng để chứa nhóm Bộ mã hoá) giữa màn hình trên lớp phủ; Enter = Xuất, Esc = Huỷ. Sau khi bấm Xuất, cùng hộp thoại chuyển sang tiến độ → xong / lỗi. Huỷ hỏi xác nhận.
**Mobile:** sheet tuỳ chọn kéo lên toàn màn hình; tiến độ toàn màn hình (nhắc giữ app mở); màn hình xong "Đã lưu vào Thư viện ảnh".
**Điểm thiết kế:** danh sách **Kiểm tra trước khi xuất** gom mọi câu hỏi khi export của F-001/F-051/F-053/F-056 vào một chỗ, mặc định phương án an toàn.
**Bộ mã hoá (đợt 2):** 2 thẻ `EncoderOption` "Nhanh (phần cứng)" (mặc định) / "Chất lượng cao (chậm hơn)" có mô tả ngắn; chọn sẵn theo Cài đặt › Xuất video, đổi ở hộp thoại chỉ áp lần đó; máy không có phần cứng phù hợp → thẻ Nhanh vô hiệu kèm lý do. Mobile: 2 thẻ cạnh nhau trong sheet, cao ≥ 48 pt.

## 6. `layout.html` — Bố cục nhiều vùng (F-064)
**Desktop:** thanh tiêu đề chế độ (Thoát / Xong) · panel trái 280 (mẫu bố cục, gán vùng vào ô, preset theo creator) · vùng làm việc 860 (khung nguồn 500 × 281 và canvas 9:16 304 × 540 cạnh nhau) · panel phải 300 (danh sách vùng ≤ 5, thuộc tính vùng nguồn và lớp) · timeline thu gọn 160.
**Mobile:** segmented Nguồn | Canvas; chip vùng (44 pt) nhấn giữ để kéo lên canvas; thanh dưới Vùng · Mẫu · Preset · Nền · Áp nhiều.
**Tương tác:** kéo trên khung nguồn = vẽ vùng (R); kéo vùng = di chuyển; Alt+kéo hoặc kéo tay ⠿ trong danh sách = thả vào canvas; mũi tên dịch 1 px (Shift 10 px); Tab chuyển vùng; H ẩn lớp; Ctrl+]/[ thứ tự; Del xoá; Enter xong. Mọi thao tác (khi thả tay) là 1 bước undo.
**Hộp thoại:** lưu preset (tên + creator), áp preset cho nhiều clip (báo số clip bị bỏ qua, nguồn khác tỉ lệ), preset khác tỉ lệ dự án.

## 7. `clip-inspector.html` — Thuộc tính clip (đợt 2)
**Desktop:** panel phải 320 của màn hình dựng; tab theo loại clip (video: Hình · Âm thanh · Tốc độ; ảnh: Hình; chữ: Chữ · Hình), tab không áp dụng thì ẩn (DQ-17). Khung chọn `TransformBox` trên preview, phần ra ngoài khung vẽ mờ; chế độ Crop thay preview bằng toàn nguồn. Chip trạng thái trên clip timeline (tốc độ, âm lượng, tắt tiếng, phóng).
**Mobile:** bottom sheet, đỉnh không vượt quá đáy preview; tab dạng segmented; điều khiển 44 pt.
**Tương tác:** kéo/xoay/phóng trên preview (Shift giữ tỉ lệ, Alt tạm tắt hút); chụm 2 ngón để phóng, xoay 2 ngón trên mobile; nhấp đúp trường số để gõ; `Enter` xác nhận crop, `Esc` huỷ; "Đặt lại" từng nhóm.
**Thẻ C:** Âm thanh, Tốc độ, Chữ (nền theo từng dòng), Crop, chọn nhiều clip, bộ chọn font, bảng tab theo loại clip, snackbar.

## 8. `banned-words.html` — Từ cấm & dữ liệu đã học (đợt 2)
**Desktop:** màn hình mức ứng dụng; 2 tab Danh sách | Dữ liệu đã học; bảng co giãn + panel chi tiết 400. Luồng: `../flows/F-052-F-065-quan-ly-tu-cam-tu-hoc.md`.
**Mobile:** segmented, chạm hàng mở trang chi tiết, vuốt trái xoá, gợi ý dạng thẻ.
**Tương tác:** `Ctrl/⌘+F` tìm/thêm, `↑/↓`, `Space` bật/tắt, `F2` sửa, `Del` xoá (Hoàn tác 8 s), `Ctrl/⌘+Enter` thêm gợi ý; chọn nhiều để duyệt hàng loạt.
**Thẻ C:** lỗi nhập, nhập tệp gộp/thay thế + tổng kết, xuất, khôi phục mặc định, xoá dữ liệu đã học, trạng thái rỗng, giới hạn, lối vào từ màn hình dựng. Dữ liệu là giả và trung tính ("từ cấm 1"…).

## 9. `music.html` — Nhạc (đợt 2)
**Desktop:** panel trái "Nhạc của tôi" (hàng 44, mục chọn mở rộng có ghi chú giấy phép) · panel phải StemMixer · hộp thoại Trích nhạc 960 × 680 · bộ chọn Thay nhạc 820 × 600.
**Mobile:** trang Nhạc, sheet trích nhạc toàn màn hình, StemMixer dạng sheet.
**Tương tác:** nghe tại chỗ trong hàng bài, "Thêm tại playhead" ở hàng đang chọn; trong Trích nhạc: `Space` nghe đoạn, `I/O` đặt vào/ra, `Ctrl`+cuộn phóng sóng âm tới 10 ms, `Enter` lưu & thêm vào dự án; StemMixer: `R` thay nhạc, `Shift+Q` A-B, Solo từng thành phần.
**Thẻ C:** các trạng thái StemMixer, lưu ý bản quyền, menu/xoá, lỗi trích, trạng thái rỗng, snackbar.

## 10. `thumbnail.html` — Trình sửa thumbnail (đợt 2)
**Desktop:** thanh tiêu đề 44 · panel trái 280 · canvas giữa · panel phải 300 · thanh Lấy khung hình 196 ở đáy. Chế độ So sánh. Luồng và số đo ô mẫu: `../flows/F-066-thumbnail.md`.
**Mobile:** canvas trên cùng, chip phương án, thanh công cụ đáy mở sheet.
**Tương tác:** phím của chế độ Bố cục (mũi tên, Tab, Ctrl+D, Del, H, Ctrl+]/[), `Ctrl/⌘+E` xuất ảnh, `←/→` trong thanh Lấy khung hình.
**Chừa chỗ:** F-067..069 hiện `ComingSoonBlock` mờ, không có hành vi.

## 11. `settings.html` — Cài đặt (đợt 2)
**Desktop:** nav 248 với 9 mục (Chung, Phím tắt, Tắt tiếng & che chữ, Nhạc, Xuất video, Hồ sơ creator, Lưu trữ, Mô hình AI, Tải video) + nội dung; mở bằng `Ctrl+,` / `⌘+,`.
**Mobile:** danh mục nhóm bo góc, hàng 52 pt; Tải video trên điện thoại khoá "Chỉ Wi-Fi".
**Nguyên tắc:** chỉ những tuỳ chọn đặc tả ghi "mức ứng dụng" (cộng quyết định bộ mã hoá của chủ dự án); thay đổi lưu ngay, chỉ áp cho thứ tạo sau đó.

## 12. `project-package.html` — Gói dự án (đợt 3, F-073)
**Desktop:** hộp thoại Xuất gói 640 (A1) và Nhập gói 600 (A2) giữa màn hình trên lớp phủ; Enter/Esc. Tiến độ, xong, lỗi trong cùng hộp thoại; xuất có "Chạy nền" (Trung tâm tác vụ).
**Mobile:** sheet Xuất (B1) → trình chọn nơi lưu của hệ thống → tiến độ toàn màn hình → Xong với "Chia sẻ tệp…" (B2); sheet Nhập khi mở/chia sẻ tệp gói tới app (B3); thông báo một lần "Phần chỉ có trên máy tính" khi mở dự án tự dựng (B4).
**Điểm thiết kế:** 2 thẻ loại gói ("Đầy đủ" chọn sẵn / "Chỉ đoạn được dùng") kèm dung lượng ước tính; kiểm tra trước khi xuất dùng chung `PreflightItem` với Export (thiếu tệp = cảnh báo; thiếu chỗ, giới hạn 4 GB = chặn); nhập luôn tạo dự án mới; xung đột preset creator xử lý ở tổng kết; "Thông tin dự án" (C11) là nơi đổi creator và xem phần không hỗ trợ.
**Lối vào:** `home.html` (nút Nhập gói, menu Xuất gói, thả tệp gói, ⋯ mobile), Thông tin dự án trong màn hình dựng. Luồng: `../flows/F-073-goi-du-an.md`.
**Thẻ C:** thiếu chỗ, giới hạn 4 GB, tiến độ, xong/lỗi, xuất lại từ media một phần, kiểm tra/không hợp lệ/hỏng, gói mới hơn, thiếu chỗ khi nhập, hỏng vài media, tổng kết + preset, Thông tin dự án, xoá dự án đã nhập, giới hạn trim media một phần, lớp phủ thả tệp, menu dự án, snackbar.

## Đợt 3 — thay đổi ở màn hình có sẵn
| Tệp | Thay đổi | Mã |
|---|---|---|
| `home.html` | Nút "⇩ Nhập gói…"; ô Creator trong thẻ Dự án mới (mobile: hàng trong sheet C2); thẻ thả tệp nhận tệp gói; menu dự án tách ra khỏi thẻ (trước đây bị thẻ cắt mất phần dưới) + "Xuất gói dự án…"; nhãn "◐ Từ gói" và tên creator ở thẻ; hộp thoại link: "Tự dựng talkshow" bật trên máy tính; **C3** mobile: lối vào Tự dựng talkshow vô hiệu kèm "chỉ có trên máy tính (Windows, macOS)" | F-073, F-051 4c, F-063 mục 19 |
| `mute-review.html` | Dòng nguồn dưới "Áp dụng với" (desktop + mobile); **C4** popover "Đổi cho đợt này" + 3 trường hợp nguồn | F-051 4c, F-053 mục 6 |
| `settings.html` | A: "Kiểu xử lý mặc định chung" + liên kết Hồ sơ creator; C3 Nhạc: nhóm nhạc bị cấm dùng chung (mở, xuất/nhập, tên của bạn, tên thiết bị) + bảng mức nhạc theo cảnh; C4 Hồ sơ creator: "＋ Thêm creator…", Xử lý từ tục, Mức nhạc theo cảnh; **B4** mobile Hồ sơ creator | F-051 4c, F-058 7a, F-071 |
| `music.html` | Tab "Nhật ký & cấm" trong panel (sắp xếp chuyển thành nút ↕); **phần D** nhạc bị cấm & nhật ký (D1 desktop, DM1–DM3 mobile, DC1–DC7); **phần E** âm lượng theo cảnh (E1 desktop, EM1 mobile, EC1–EC3) | F-058 6–7c, F-071 |
| `thumbnail.html` | Câu chữ khối "Gợi ý tự động": "trích câu hỏi để bạn tự viết lại" (không còn "câu chữ từ phụ đề" dễ hiểu là app tự viết); **C9** nhãn "✎ Cần viết lại" cho F-068/F-069 (v2) | F-066–F-069 (Q-29) |

**Tự dựng talkshow (F-063):** màn hình riêng ở đợt 4 (`talkshow-auto.html`, mục 13). Cách thể hiện "chỉ máy tính" giữ nguyên: desktop bật lối vào (đợt 4 thêm mục sidebar "◧ Tự dựng talkshow" ở `home.html`); điện thoại hiện lối vào vô hiệu + câu giải thích (`home.html` C3, DQ-27 đã chốt); dự án tự dựng mở trên điện thoại → thông báo một lần (`project-package.html` B4).

## 13. `talkshow-auto.html` — Tự dựng talkshow (đợt 4, F-063, chỉ máy tính)
**Hình thức:** chế độ toàn cửa sổ (như trình sửa thumbnail), thoát bằng "‹ Dự án". Luồng: `../flows/F-063-tu-dung-talkshow.md`.
**A1 Thiết lập / A2 Phân tích (1440 × 900):** cột "Buổi live" 280 (trạng thái từng buổi) + nội dung; thiết lập gồm nguồn (kho media / tệp / link), ngày live → tên tệp, loại dựng (Highlight game "Sắp có"), hồ sơ creator (tóm tắt preset), khung nguồn, kiểm tra trước khi chạy. Phân tích: thẻ tiến độ 5 bước, dải phân loại lấp dần, Chạy nền / Huỷ.
**A3 Duyệt (1440 × 900):** thanh tiêu đề 44 · hàng giữa 476 (danh sách 400 · preview linh hoạt · chi tiết 340) · timeline 380 (thanh công cụ 36 · tầng Cả buổi 70 · tầng Chi tiết 150 · 2 ô kính lúp mép 124). Hàng đề xuất cao 64.
**A4 Dự án highlight:** màn hình dựng thường + rail "◧ Highlight" (panel 300: HLxx, vị trí, nguồn, trạng thái xuất) + nút Xuất ▾ "Xuất từng highlight (_HLxx)…"; ranh giới HL là vạch trắng xuyên track, chỗ nối đoạn bỏ là vạch chấm.
**B (hộp thoại):** Tạo dự án 640 → tổng kết · Xuất hàng loạt 680 → tiến độ → tổng kết + bảng ảnh khung đầu 8×2 · Nguồn bị thay (xác định được / không).
**C:** lối vào, lô bản ghi màn hình (crop theo hồ sơ), chặn trước khi chạy, huỷ, lỗi/rỗng, tab Đã loại, bảng cờ, chạy lại bộ quy tắc, clip thủ công, mép cuối chạm câu kế, chia phần bản dài, snackbar.
**Tương tác:**
| | Desktop |
|---|---|
| Đi đề xuất / chọn | `↑`/`↓`, `X`; nhấp vạch ở tầng Cả buổi |
| Phát | `Space` (nhảy qua đoạn bỏ), `←`/`→` khung, `Shift`+`←`/`→` giây |
| Mép | Kéo tay nắm (snap theo từ, giữ `Alt` tắt); `I`/`O` tại playhead; `E` đổi mép; `Alt`+`←`/`→` ±10 ms; `P` nghe mép |
| Đoạn bỏ | Kéo chọn trên sóng âm + `Del` = thêm; chọn đoạn bỏ + `Del` = xoá |
| Chữ câu hỏi | `F2` |
| Tạo dự án | `Ctrl/⌘`+`Enter` |
| Hoàn tác | `Ctrl/⌘`+`Z` (mỗi thao tác chỉnh 1 bước) |
**Mobile:** không có (không vẽ).

## Đợt 4 — thay đổi ở màn hình có sẵn
| Tệp | Thay đổi | Mã |
|---|---|---|
| `editor.html` | Khung A: nút ▾ sau tên dự án. **Phần D**: D1 Thông tin dự án (popover 268 neo dưới ▾, nằm trên panel trái), chip "◐ Media một phần", RegionInspector có dòng nguồn kiểu xử lý; D2 dải Cảnh + đường keyframe âm lượng trong timeline màn hình dựng; D3 trim chạm giới hạn media một phần | F-073, F-051 4c, F-071, F-063 |
| `home.html` | Sidebar desktop thêm "◧ Tự dựng talkshow" (số buổi sẵn sàng duyệt); ghi chú C3 trỏ tới `talkshow-auto.html` | F-063 |

## 14. `editor.html` phần E — Clip con & ✦ Autocut highlight (đợt 5, F-074)
**Desktop E1/E2 (1440 × 900):** bố cục màn hình dựng giữ nguyên; thêm **dải Clip con** cao 36 trên cùng timeline (track: Clip con 36 · Phụ đề 28 · Chữ 28 · Chính 112 · Âm 56 · thêm 36), rail **"◧ Clip con"** (panel trái 276), panel phải 320 là "Vùng chọn" (E1) hoặc `SubclipInspector` + kết quả Autocut (E2).
**E3:** đang chạy (có phụ đề / nhận dạng đoạn ± 5 s), > 10 phút, chữ đã sửa tay, dự án không phải 9:16, nhiều clip i/n, cờ, trạng thái + mã HL + menu chuột phải, lỗi tạo clip con, snackbar.
**Mobile (E4):** EM1 công cụ "⟷ Đoạn" + thanh ngữ cảnh (Autocut 44 pt) · EM2 sheet đang chạy (đỉnh 530) · EM3 sheet kết quả (đỉnh 470) · EM4 Android không nhận dạng: khung chữ trống + banner.
**Tương tác:** `I`/`O` hoặc kéo trên dải = chọn đoạn · nút trong khung đoạn chọn / panel / thanh công cụ / chuột phải = Autocut (`Ctrl/⌘+Shift+H`, đã duyệt 2026-12-07) · kéo mép khối = đổi ranh giới · `F2` đổi title · Autocut = 1 bước hoàn tác. Luồng: `../flows/F-074-clip-con-autocut-highlight-xuat-chon-loc.md`.

## 15. `subclip-export.html` — Xuất clip con & xuất trên điện thoại (đợt 5, F-074, F-023 8a)
**Desktop A1:** hộp thoại Xuất dùng chung 760 (seg Cả dự án / Các clip con; danh sách 7 clip với ô chọn, trạng thái, cờ; mẫu tên dạng thẻ; số bắt đầu; thư mục; thiết lập chung; kiểm tra). **A2:** đang xuất (huỷ từng clip / bỏ / huỷ cả lô / chạy nền) → tổng kết (tên tệp đầy đủ, xuất lại clip lỗi, bảng ảnh khung đầu).
**iPhone B1–B5:** sheet chọn clip · hàng đợi trong app (màn hình không tự khoá) · rời app → tạm dừng + thông báo cục bộ (minh hoạ màn hình khoá) · mở lại → banner "Tiếp tục xuất (x/n xong)" tự chạy tiếp · tổng kết có tên tệp. **Không** Live Activity / tiến trình nền trên iPhone (chủ dự án chốt 2026-12-05). **B6** (2026-12-07): iOS đã tắt hẳn app lúc tạm dừng → lần mở sau hộp thoại "Xuất chưa xong" với Tiếp tục / Huỷ (nút dọc 48 pt).
**C:** không có clip con, chọn 0, trùng tên, hết bộ nhớ, lệch khung, gián đoạn, desktop chạy nền, đánh số lại, xin quyền thông báo, trình tự rời app, thông báo bị tắt, **Android xuất ngầm** (thông báo tiến trình + Tạm dừng/Huỷ, thông báo kết thúc), dự án đổi khi tạm dừng, chip quay lại hàng đợi, **C16** tự chuyển bộ mã hoá phần mềm trong lô (2026-12-07).

## Đợt 5 — thay đổi ở màn hình có sẵn
| Tệp | Thay đổi | Mã |
|---|---|---|
| `talkshow-auto.html` | Lead; A4 rail "◧ Clip con" + panel dùng chung (title xuống dòng, "↻ Đã sửa", lọc Cần xuất), nút Xuất một nút; B1 dòng "clip thủ công chưa có chữ → tự Autocut"; B2 dòng cờ "Chưa có chữ tiêu đề"; **B3/B4 cũ thay bằng thẻ trỏ** tới hộp thoại dùng chung (bản cũ để trong `<template>` lưu lịch sử, không hiển thị); **C9** clip thủ công không bắt buộc chữ + nút ✦ Autocut | F-074, F-063 lần 5 (DQ-33, DQ-31 đóng) |
| `export.html` | C2 câu nhắc: "Giữ app mở — màn hình sẽ không tự khoá. Nếu rời app, việc xuất tạm dừng an toàn và tự chạy tiếp khi bạn quay lại." | F-023 8a (đổi 2026-12-05) |
| `editor.html` | Phần E mới (mục 14) | F-074 |

## 16. `m2-inspector.html` — Panel và khay cho tính năng M2 (đợt 7)
**S1–S8:** panel phải 320 của màn hình dựng: tốc độ, nền canvas, fade, nhạc nền, vùng nhạc, thu âm, chữ động, hình chồng. S2 và S6 là trang con có nút "‹". Vài thẻ vẽ gộp nhiều trạng thái, có dòng "Khi…" ngăn cách.
**P1–P8:** phần thấy ngay của khay dưới 390 × 299 (đỉnh 545); dòng dưới mỗi khung ghi phần phải cuộn. Vuốt lên = toàn màn hình như các sheet khác.
**T1:** dấu hiệu trên timeline (dốc chữ động, đường và tay nắm fade, glyph vai trò âm thanh, clip Lớp).
**Tương tác, lỗi, nhiều clip:** `../flows/F-004-nen-canvas.md`, `F-009-toc-do-clip.md`, `F-016-chu-dong.md`, `F-018-nhac-nen.md`, `F-020-thu-am.md`, `F-021-fade-am-thanh.md`, `F-031-hinh-chong.md`, `F-055-xu-ly-nhac-ban-quyen.md` (mục 2a).

## 2026-12-07 — thay đổi (chủ dự án chốt DQ-28 … DQ-37 theo đề xuất)
| Tệp | Thay đổi | Mã |
|---|---|---|
| *(2026-12-24)* `m2-inspector.html` **(mới)** | Mục 16 | F-004, F-009, F-016, F-018, F-020, F-021, F-031, F-055 |
| *(2026-12-24)* `clip-inspector.html` | C1 âm lượng 0–400% + ô dB, trỏ tới fade; C2 và B2 tốc độ 0,1–100x với 8 giá trị nhanh; chip "2x"; C7 tab Chuyển động cho chữ; opacity gọi là "Độ đục" | F-014, F-009, F-016, F-013 |
| `subclip-export.html` | **B6** hộp thoại "Xuất chưa xong" — Tiếp tục xuất n clip / Huỷ khi iOS đã tắt app lúc tạm dừng (`ResumeExportPrompt`); chú thích B4, C6, C10 sửa theo; **C16** tự chuyển bộ mã hoá phần mềm trong lô; tên tệp ví dụ theo DQ-37 (bỏ ký tự không hợp lệ đầu/cuối title: `…không ạ.mp4`, `…bao nhiêu_v2.mp4`) ở A1, A2a, A2b, B5, C3 | F-074, F-023 8a |
| `export.html` | Phần B thêm 2 thẻ: đang xuất đã tự chuyển sang bộ mã hoá phần mềm + xong có nhắc (`EncoderFallbackNotice`); **C4** mobile đang xuất có banner chuyển phần mềm; chú thích C (xuất một video dùng chung hộp thoại B6) | F-023 |
| `project-package.html` | Đuôi `.acpkg` (A1, A2, B1, C4); ô **"Kiểm kỹ gói sau khi xuất"** (A1 chú thích 8, B1 hàng 44 pt), C3 tách "Kiểm tra nhanh" / "Kiểm kỹ"; **B5** tổng kết nhập trên điện thoại với gợi ý "Xoá tệp gói" (`PackageCleanupPrompt`) | F-073 |
| `home.html` | **C4** iPhone: banner "App sắp hết hạn — cài lại trong 2 ngày" (`AppExpiryBanner`), biến thể ngày cuối màu `danger` | — (phân phối iOS, CLAUDE.md 2026-12-07) |
| *(2026-12-16)* `talkshow-auto.html` | Preview A3/A4 dùng mẫu chữ **"Highlight vàng"** (chữ trắng viền đen + bóng, dải cọ vàng `#F9D308` từng dòng, neo đáy cách khung nguồn 42 px×k); CSS bảng ảnh khung đầu (`.sheet8`, bản lưu trong `<template>`) theo bố cục mới; hồ sơ creator ghi tên mẫu mới; **phần D mới**: tham chiếu bố cục 1080×1920 vẽ 1/3 (D1 2 dòng, D2 1 dòng) + bảng số đo | F-063, F-074 (`design-system.md` 13, DQ-40…42) |
| *(2026-12-16)* `subclip-export.html` | Ô bảng ảnh khung đầu (A2 tổng kết) theo bố cục "Highlight vàng" | F-074 |
| *(2026-12-16)* `editor.html` | Preview A, E2, EM3, EM4: chữ tiêu đề theo "Highlight vàng", neo đáy trên khung nguồn; chú thích E2 sửa tên mẫu | F-074 |
| *(2026-12-23)* `editor.html`, `font-picker.html`, `talkshow-auto.html`, `subclip-export.html` | Tiêu đề "Highlight vàng" đổi sang **Texturina 700 opsz 12, 68 px** (CSS `.qtx`/`.qtext`, phần D talkshow-auto vẽ lại khối 437–614, bảng số đo, ô bảng ảnh khung đầu); font-picker: Texturina là font đang dùng của tiêu đề, C7 sửa font mẫu | F-074 4a (design-system 13, DQ-42 đóng) |
| *(2026-12-17)* `font-picker.html` **(mới)** | Bộ chọn font F-015 mục 2a: A desktop (trang con trong panel phải, thử font trên preview), B1–B2 iPhone (sheet 60%, tìm, không có font máy), C1–C8 trạng thái (`FontRow`, tìm/quét/lỗi, độ đậm, hộp thoại font thiếu dấu, cờ trên lớp chữ, thông báo font thiếu khi mở dự án, "Font trong dự án", kiểm tra trước khi xuất), D kiểu phụ đề "Phụ đề highlight · karaoke" + hình mẫu 1080×1920 vẽ 1/4 | F-015 2a, F-036, F-074 4b (`design-system.md` 8.7, 13.11; `flows/F-015-chon-font.md`) |
| *(2026-12-17)* `editor.html` | Preview D1, E2, EM3: thêm **phụ đề karaoke** `hl_sub_karaoke_v1` dưới khung nguồn (cùng tiêu đề "Highlight vàng"); E2: dòng kết quả "Phụ đề highlight · karaoke" + nút Kiểu, vạch `¦` chia cụm trên nhãn đoạn phụ đề, chú thích 8 | F-074, F-036 (13.11) |
| *(2026-12-17)* `subclip-export.html` | Bảng ảnh khung đầu: ô 03 có phụ đề karaoke; chú thích nêu khung đầu thường chưa có phụ đề (đệm trước từ đầu) | F-074 |
| *(2026-12-17)* `clip-inspector.html` | C6 "Bộ chọn font" đánh dấu **đã thay** bằng `font-picker.html` | F-015 |
| `editor.html` | Sửa lỗi khung A: lưới media panel trái gọn lại (ảnh thu nhỏ 44, tệp "Định dạng không hỗ trợ" thành hàng ngang cả bề rộng) để thấy đủ 5 ô trong 476 px, vẫn cuộn khi nhiều tệp; phím F-074 bỏ "chờ duyệt" | F-002, F-074 |

---

## Ghi chú cho Dev FE
- Kích thước trong mockup theo px logic (= dp/pt). Desktop "mật độ Gọn" là mặc định; chế độ "Thoải mái" tăng chiều cao điều khiển theo `design-system.md` 4.2.
- Sóng âm trong mockup là dữ liệu giả vẽ bằng JS; trong app vẽ bằng `CustomPainter` từ dữ liệu đỉnh của engine.
- Mọi chuỗi giao diện bằng tiếng Việt, NFC; số dùng dấu phẩy thập phân.
- Review UI thực tế so với mockup: Designer sẽ ghi chênh lệch vào `docs/02-design/review/` khi có bản dựng.
