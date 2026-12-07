# Luồng: Tự dựng talkshow (bộ quy tắc Talkshow hỏi–đáp)
Mã liên quan: **F-063** (Should, MVP M3, **chỉ máy tính** — Q-20e) · F-062 (nguồn từ link, ngày live) · F-002 (nhập tệp, lô bản ghi màn hình) · F-036 (nhận dạng có mốc từng từ, từ điển tên riêng, lọc câu ảo giác) · F-053/F-051 4c (quét từ tục, preset creator) · F-015 (mẫu chữ câu hỏi) · F-013/F-064 (khung nguồn, bố cục) · F-023 (xuất) · F-073 (gói dự án) · F-066 (thumbnail làm tay từng phần)
Màn hình: `screens/talkshow-auto.html` (chính) · `screens/home.html` (lối vào: mục "Tự dựng talkshow" ở sidebar, hộp thoại link; mobile C3) · `screens/mute-review.html` (duyệt từ tục sau khi tạo dự án) · `screens/project-package.html` B4 (dự án tự dựng mở trên điện thoại)

> Ngày: 2026-12-05 · Người viết: Designer (đợt 4) · Dựa trên F-063 bản cập nhật 2026-12-05 lần 3 (Ready cho Talkshow hỏi–đáp). Highlight game (mục 18) là Draft/v2 → chỉ hiện thẻ "Sắp có".
> Đợt 5 (2026-12-05): clip con, nút Autocut highlight và xuất chọn lọc thuộc **F-074** — có cả trên điện thoại (`editor.html` E4, `subclip-export.html` B); chế độ Tự dựng talkshow vẫn chỉ máy tính.
> Điện thoại: **không vẽ thêm**. Lối vào vô hiệu "Tự dựng talkshow chỉ có trên máy tính (Windows, macOS)" đã có ở `home.html` C3 (DQ-27 đã chốt); dự án tự dựng mở trên điện thoại dùng thông báo một lần `project-package.html` B4.

## 1. Quyết định thiết kế
| # | Nội dung | Quyết định |
|---|---|---|
| 1 | Hình thức | **Chế độ làm việc toàn cửa sổ** "Tự dựng talkshow" (như trình sửa thumbnail), không phải hộp thoại: buổi live 1,5–4 giờ cần preview lớn, danh sách dài và timeline cả buổi. Thoát về màn hình Dự án bằng "‹ Dự án"; công việc của từng buổi live được lưu (phân tích, duyệt dở). |
| 2 | Đơn vị làm việc | **Buổi live** (một nguồn = một buổi). Cột "Buổi live" ở màn hình thiết lập/phân tích liệt kê mọi buổi và trạng thái; ở màn hình duyệt đổi buổi bằng ô chọn trên thanh tiêu đề. Lô bản ghi màn hình → mỗi tệp một buổi. |
| 3 | 4 bước hiển thị | **Thiết lập → Phân tích (chạy nền) → Duyệt đề xuất → Tạo dự án**; sau đó là dự án bình thường: duyệt từ tục (F-053), chỉnh, **xuất hàng loạt `_HLxx`** từ panel "Highlight" trong màn hình dựng. |
| 4 | Không cắt chữ (mục 5) là trọng tâm duyệt | Màn hình duyệt có **2 ô kính lúp mép** (±3 s quanh mép đầu, mép cuối) hiện từng từ có mốc + điểm trũng năng lượng + khoảng cách tới từ trước/sau; nút nghe mép. Người duyệt không phải phóng timeline để kiểm tra biên. |
| 5 | Timeline 2 tầng | Tầng **Cả buổi** (phân loại nói chuyện/game/vlog/chuẩn bị, ngoặc phạm vi nói chuyện chính, vạch đề xuất) + tầng **Chi tiết đề xuất** (sóng âm cả clip, đoạn bỏ, chữ nhận dạng). Nhấp vạch ở tầng trên = chọn đề xuất. |
| 6 | "Điểm" của đề xuất | Hàng đề xuất hiện **thời điểm nguồn (điểm vào), thời lượng, câu hỏi, cờ, lý do**. **Không** hiện điểm số/độ tin cậy dạng số (design-system mục 10: không hiện "confidence"); độ tin cậy thấp chuyển thành cờ "Câu hỏi không rõ" (mục 9). Xem DQ-28. |
| 7 | Ba danh sách | Tab **Đề xuất** (chọn sẵn theo quy tắc) · **Ngắn — cân nhắc** (20–30 s, không chọn sẵn) · **Đã loại** (kèm lý do; gồm loại tự động và gợi ý loại; khôi phục 1 thao tác). Gợi ý loại (anti-fan, trả lời 1 câu, gọi điện, câu hỏi không rõ) nằm ở tab Đề xuất nhưng **bỏ chọn sẵn** + cờ — người duyệt quyết. |
| 8 | Cờ đề xuất | Glyph + chữ, không chỉ màu (N6): `⏱ Dài hơn 3 phút` · `⇥ Mép cuối chạm câu kế tiếp` · `♪ Trả lời bằng bài hát` · `✂ n đoạn bỏ` · `? Câu hỏi không rõ` · `⊘ Gợi ý loại: …` · `✎ Đã chỉnh tay`. |
| 9 | Đoạn bỏ (chen ngang) | Vẽ sọc chéo trên tầng Chi tiết, có nhãn lý do; kéo chọn trên sóng âm rồi `Del` = thêm đoạn bỏ; chọn đoạn bỏ rồi `Del` = xoá đoạn bỏ (lấy lại phần đó). Thời lượng cập nhật ngay. Phát clip tự nhảy qua đoạn bỏ. |
| 10 | Chữ câu hỏi | Ô 2 dòng, đếm ký tự từng dòng (giới hạn theo hồ sơ, mặc định 35), tên riêng đã sửa theo từ điển gạch chân chấm `info` (di chuột xem chữ gốc); câu gốc nhận dạng hiện bên dưới để đối chiếu; "Về đề xuất" khôi phục. Preview 9:16 hiện chữ theo mẫu của hồ sơ. |
| 11 | Tạo dự án | Hộp thoại chọn (a) highlight 9:16 (một dự án nối tiếp / mỗi clip một dự án), (b) talkshow dài 16:9, mặc định cả hai; cảnh báo (không chặn) khi còn đề xuất có cờ chưa xem. Xong → tổng kết, quét từ tục **tự chạy nền** và đưa vào bước duyệt (không tự áp). |
| 12 | Xuất hàng loạt | ~~Panel "Highlight" riêng + hộp thoại "Xuất hàng loạt" riêng.~~ **Đợt 5 (F-074, 2026-12-05):** mỗi clip highlight là một **clip con**; dùng panel rail **"◧ Clip con"** chung của mọi dự án và **hộp thoại Xuất dùng chung** (`subclip-export.html`: danh sách chọn, trạng thái Chưa xuất / Đã xuất / Đã sửa sau khi xuất / Lỗi lần trước, mẫu tên — hồ sơ talkshow mẫu `{ngày live}_{HL}`, mã HL khoá sau lần xuất đầu). Xem `flows/F-074-clip-con-autocut-highlight-xuat-chon-loc.md`. |
| 15 | Clip thủ công | **Đợt 5 (DQ-33 đóng):** không bắt buộc nhập chữ câu hỏi; panel chi tiết có nút **✦ Autocut highlight** (F-074); "Tạo dự án" tự Autocut clip thủ công chưa có chữ, không ra chữ thì vẫn tạo + cờ "Chưa có chữ tiêu đề" (`talkshow-auto.html` C9, B1, B2). |
| 13 | Nguồn bị thay (mục 16) | Khi mở dự án: tự dời theo độ lệch đo được rồi **báo bằng hộp thoại** (số lệch, số mục đã dời, Hoàn tác dời); không xác định được → báo, không sửa gì. |
| 14 | Phím tắt | Không thêm phím toàn cục. Trong chế độ duyệt dùng lại nghĩa của phím đã duyệt (mục 4). |

## 2. Lối vào (chỉ máy tính)
| Chỗ | Hành động |
|---|---|
| Màn hình Dự án — sidebar | Mục **"◧ Tự dựng talkshow"** (có số buổi đang chờ duyệt) → màn hình thiết lập/danh sách buổi live |
| Hộp thoại phân tích link (F-062) | "Sau khi tải xong: **Tự dựng talkshow**" → tải xong tự tạo buổi live ở trạng thái "Chờ bắt đầu" (người dùng bấm Bắt đầu phân tích; không tự chạy vì cần chọn hồ sơ) |
| Hàng đợi tải — mục hoàn tất | Hành động "Tự dựng talkshow…" |
| Kho media (màn hình dựng) | Chuột phải ô video › "Tự dựng talkshow…" |
| Thả nhiều tệp bản ghi màn hình vào màn hình Tự dựng | Mỗi tệp một buổi live (C2) |

Điện thoại: chỉ lối vào vô hiệu ở `home.html` C3; video tải trên điện thoại không tự vào tự dựng.

## 3. Sơ đồ chính
```mermaid
flowchart TD
    A[Lối vào: sidebar / link F-062 / kho media / thả tệp] --> B[Thiết lập buổi live<br/>nguồn · loại dựng · hồ sơ creator · ngày live · khung nguồn]
    B -->|chưa có hồ sơ| B1[Dùng thiết lập mặc định<br/>+ gợi ý Tạo hồ sơ…]
    B1 --> C
    B --> C{Kiểm tra trước khi chạy}
    C -->|thiếu chỗ cho đệm phân tích| C1[Chặn: cần / còn · Dọn bộ nhớ… · Chọn ổ khác]
    C -->|nguồn > 4 giờ| C2[Chặn: Tự dựng hỗ trợ nguồn tối đa 4 giờ]
    C -->|đạt| D[Phân tích chạy nền<br/>% · còn lại · từng bước · Huỷ]
    D -->|đã có nhận dạng F-036 cho nguồn này| D0[Bỏ qua bước nhận dạng]
    D0 --> D
    D -->|Huỷ| X1[Xác nhận → không tạo gì<br/>buổi về 'Chờ bắt đầu']
    D -->|tệp nguồn mất / hỏng giữa chừng| X2[Dừng, báo lỗi<br/>kết quả dở dang bỏ · Thử lại / Liên kết lại]
    D -->|không có lời nói / không có câu hỏi| X3[Báo rõ, không tạo clip<br/>lô: giữ dự án toàn nguồn + ghi trong tổng kết]
    D -->|xong| E[Duyệt đề xuất<br/>Đề xuất · Ngắn — cân nhắc · Đã loại<br/>phạm vi nói chuyện chính]
    E --> E1[Xem/nghe · chỉnh mép bằng kính lúp mép<br/>thêm/xoá đoạn bỏ · sửa chữ câu hỏi<br/>chọn/bỏ · khôi phục đã loại · thêm clip tay]
    E1 --> E
    E -->|Chạy lại bộ quy tắc / đổi hồ sơ| R[Áp lại trên kết quả đã lưu đệm ≤ 10 s<br/>hỏi giữ đề xuất đã chỉnh tay]
    R --> E
    E -->|Tạo dự án Ctrl+Enter| F[Hộp thoại tạo: highlight 9:16 / talkshow dài 16:9<br/>cảnh báo đề xuất có cờ chưa xem]
    F -->|tên đã tồn tại| F1[Thêm hậu tố ' (2)' và báo]
    F --> G[Tạo ≤ 30 s → Tổng kết<br/>quét từ tục tự chạy nền → bước duyệt F-053]
    G --> H[Màn hình dựng dự án highlight<br/>panel Highlight · duyệt từ tục · chỉnh]
    H -->|Xuất › Các clip con - F-074| I[Danh sách clip con · chọn sẵn Cần xuất<br/>mẫu tên ngày live_HL · thư mục ngày live · preset highlight<br/>đã xuất chưa sửa → bỏ qua · đã sửa → _v2]
    I --> J[Tiến độ từng clip · huỷ từng clip / cả lô → Tổng kết<br/>bỏ qua · lỗi · lệch hơn 1 khung · bảng ảnh khung đầu]
    H -.->|mở lại dự án, nguồn bị thay bằng bản cắt đầu| K{So đường năng lượng đầu/cuối}
    K -->|xác định được| K1[Dời mọi clip/vùng/phụ đề, giữ chỉnh sửa<br/>báo độ lệch · Hoàn tác dời]
    K -->|không| K2[Báo, không sửa gì<br/>Liên kết lại tệp khác / Mở như hiện tại]
```

## 4. Các bước chi tiết

### 4.1 Thiết lập (`talkshow-auto.html` A1)
1. Nguồn: tệp từ kho media, tệp trên máy (một hoặc nhiều — lô), hoặc video vừa tải bằng link. Hiện tên, thời lượng, khung hình, ngày live.
2. **Ngày live** (giờ Việt Nam): lấy từ thông tin link (F-062) hoặc tên/metadata tệp; ô sửa được, hiện luôn tên sẽ dùng (`11282026Talkshow`, `11282026_HL01`). Nhiều tệp cùng ngày → `MMDDYYYY_HHMMSS`.
3. Loại dựng: thẻ "Talkshow hỏi–đáp" (chọn) · thẻ "Highlight game" `ComingSoonBlock` "Sắp có · v2".
4. Hồ sơ creator (`CreatorSelect`): tóm tắt preset đi kèm (kiểu xử lý từ tục, mẫu chữ câu hỏi, giới hạn ký tự/dòng, khung nguồn, số mục từ điển tên riêng) + "Sửa hồ sơ ›" (Cài đặt › Hồ sơ creator). Không có hồ sơ → "Thiết lập mặc định" + gợi ý "Tạo hồ sơ…".
5. Khung nguồn: ảnh khung có 2 vạch crop theo hồ sơ (ví dụ giữ 8,99–91,01% ngang) với bản ghi màn hình ngang; nguồn đã 16:9 → "dùng nguyên khung". Không mã hoá lại nguồn.
6. Kiểm tra trước khi chạy (`PreflightItem`): dung lượng đệm phân tích, nhận dạng đã có (dùng lại), thời gian ước tính, mô hình AI đã cài.
7. "Bắt đầu phân tích" (Enter). Ghi chú: chạy nền, có thể rời màn hình.

### 4.2 Phân tích (A2)
- Thẻ tiến độ: % tổng, thời gian còn lại, 5 bước (Đọc nguồn · Nhận dạng lời nói · Năng lượng & phân loại khung hình · Tìm câu hỏi & áp bộ quy tắc · Tinh chỉnh mép theo từng từ), bước đã xong có ✓, bước dùng lại kết quả ghi "dùng lại".
- Dải phân loại của buổi live **lấp dần** theo tiến độ (để người dùng thấy app đang hiểu buổi live thế nào).
- Hành động: "Chạy nền" (về Dự án; tác vụ ở Trung tâm tác vụ, xong có thông báo "Buổi 11282026 sẵn sàng duyệt · 28 đề xuất") · "Huỷ phân tích" (xác nhận C4).

### 4.3 Duyệt (A3)
- Danh sách trái: tab 3 loại; lọc Tất cả / Có cờ / Chưa xem; dòng tổng "Đã chọn 24/28 · tổng 52:10".
- Preview: seg **Nguồn 16:9 / Highlight 9:16**; ở 9:16 thấy khung nguồn giữa canvas + chữ câu hỏi theo mẫu hồ sơ. Phát = phát cả clip, nhảy qua đoạn bỏ (chỉ báo "đoạn 2/3").
- Panel phải: chữ câu hỏi, câu gốc, lý do đề xuất, mép đầu/cuối (ô thời gian ±10 ms), đoạn bỏ, thời lượng so với mục tiêu 30 s–3 phút.
- Timeline: tầng Cả buổi (ngoặc phạm vi nói chuyện chính kéo được, khung nhìn), tầng Chi tiết, 2 ô kính lúp mép.
- Mỗi thao tác chỉnh là 1 bước hoàn tác (`Ctrl/⌘+Z`). Đề xuất đã xem tự đánh dấu "đã xem" khi phát ≥ 1 lần hoặc chỉnh.

### 4.4 Tạo dự án (B1, B2)
- Chọn đầu ra (mặc định cả hai), cách chia highlight (một dự án nối tiếp — mặc định / mỗi clip một dự án), creator gắn với dự án = hồ sơ đã chọn.
- Danh sách kiểm tra: đề xuất có cờ chưa xem (cảnh báo, "Xem các mục này"), tên trùng (thêm hậu tố), thiếu chỗ (chặn).
- Tổng kết: 2 dự án đã tạo, số clip, quét từ tục đang chạy nền (số clip "đoạn chửi nhiều" cần nghe lại khi xong), buổi không có câu hỏi (lô). Hành động: Mở dự án highlight · Mở duyệt từ tục · Về danh sách buổi.

### 4.5 Xuất hàng loạt (A4; B3/B4 cũ — **đợt 5 thay bằng F-074**, xem `subclip-export.html` và `flows/F-074-…`; phần dưới giữ để lưu lịch sử, chỗ khác F-074 thì F-074 thắng)
- Panel Highlight: hàng `HLxx` — câu hỏi, vị trí trên timeline, thời điểm nguồn, thời lượng, trạng thái xuất (✓ đã xuất / chưa / đã đổi sau khi xuất). Nhấp hàng = playhead tới clip.
- Hộp thoại: số bắt đầu (01–99), phạm vi "Tất cả / Chỉ clip chưa xuất", thư mục (mặc định thư mục `<MMDDYYYY>` cạnh nguồn), preset highlight (1080×1920, 30 fps, H.264 ~12 Mbps, AAC 192 kbps 44,1 kHz, BT.709 — "Đổi…" mở tuỳ chọn F-023, gồm bộ mã hoá), danh sách tên tệp xem trước (trùng → "đã có — sẽ bỏ qua"), kiểm tra trước khi xuất (vùng từ tục chưa duyệt, dung lượng).
- Biên mỗi tệp đọc từ timeline **lúc bấm Xuất**. Tổng kết: số tệp, bỏ qua, lệch > ±1 khung, bảng ảnh khung đầu 8×2 (Should) + Mở thư mục.

### 4.6 Chia phần bản dài (C11)
Trong dự án `…Talkshow_Full`: panel "Phần" (cùng chỗ panel Highlight) — "Chia tại playhead" tạo `_01`, `_02`… nối liền; mỗi phần ghi khoảng thời gian nguồn; "Thumbnail cho phần này…" mở F-066 (làm tay ở M3).

## 5. Trạng thái
| Chỗ | Rỗng | Đang tải | Lỗi / biên |
|---|---|---|---|
| Danh sách buổi live | "Chưa có buổi live nào" + Chọn tệp… / Dán link | Hàng có vòng tiến độ + % | Hàng lỗi `danger` + lý do ngắn; "Không có câu hỏi" `warning` |
| Thiết lập | Chưa chọn nguồn: vùng thả tệp + 3 nút nguồn | Đang đọc thông tin tệp: skeleton | Định dạng không hỗ trợ / > 4 giờ / thiếu chỗ: `PreflightItem` chặn |
| Phân tích | — | Thẻ tiến độ 5 bước, dải phân loại lấp dần | Mất tệp giữa chừng (C5a); thiếu mô hình (như F-036); thiếu bộ nhớ: dừng + Thử lại |
| Danh sách đề xuất | 0 đề xuất nhưng có lời nói: `AcEmptyState` "Không tìm thấy câu hỏi nào" + "Xem đã loại (n)" + "Thêm clip thủ công" | Chạy lại bộ quy tắc: skeleton hàng ≤ 10 s | Không có lời nói: "Buổi live không có lời nói nhận dạng được" |
| Kính lúp mép | Chưa chọn đề xuất: ẩn | Đang tinh chỉnh mép (sau khi người dùng kéo mép xa > 3 s): sọc chạy | Mốc ước lượng: viền gạch chéo + "kiểm tra mép" |
| Tạo dự án | — | Tiến độ trong hộp thoại (≤ 30 s) | Thiếu chỗ: chặn; tên trùng: hậu tố |
| Xuất hàng loạt | Không có clip chưa xuất: lựa chọn "Chỉ clip chưa xuất (0)" vô hiệu | Tiến độ "Tệp 7/24" + % tệp + còn lại; Huỷ (tệp dở bị xoá, tệp xong giữ) | Trùng tên → bỏ qua; lệch > 1 khung → liệt kê; hết chỗ giữa chừng → dừng, giữ tệp xong |
| Nguồn bị thay | — | "Đang so khớp nguồn…" (vài giây, khi mở dự án) | Không xác định được độ lệch (B5b) |

## 6. Phím tắt trong chế độ Tự dựng (dùng lại nghĩa đã duyệt, không thêm phím toàn cục)
| Phím | Hành động |
|---|---|
| `↑` / `↓` | Đề xuất trước / sau (preview, timeline đi theo) |
| `X` | Chọn / bỏ chọn đề xuất (như panel Duyệt từ tục) |
| `Space` | Phát / dừng clip đề xuất (nhảy qua đoạn bỏ) |
| `←` / `→`, `Shift` + `←` / `→` | Lùi/tiến 1 khung, 1 giây |
| `I` / `O` | Đặt mép đầu / mép cuối tại playhead (khi chưa chọn đề xuất: tạo clip thủ công) |
| `E` | Đổi mép đang chỉnh (đầu ↔ cuối) |
| `Alt` + `←` / `→` (`Alt` + `Shift`: ±50 ms) | Dịch mép đang chỉnh ±10 ms |
| `P` | Nghe mép đang chỉnh (±1 s quanh mép) |
| `Delete` | Có vùng chọn trên sóng âm: thêm đoạn bỏ · đang chọn đoạn bỏ: xoá đoạn bỏ |
| `F2` | Sửa chữ câu hỏi |
| `Ctrl/⌘` + `Z` / `Shift` + `Z` | Hoàn tác / làm lại |
| `Ctrl/⌘` + `Enter` | Tạo dự án… |
| `Esc` | Bỏ chọn vùng / đóng hộp thoại |

## 7. Responsive (chỉ máy tính)
| Chiều rộng cửa sổ | Bố cục màn hình duyệt |
|---|---|
| ≥ 1440 (Lớn) | Danh sách 400 · preview linh hoạt · chi tiết 340 · timeline 380 (kéo được 260–60%) |
| 1024–1439 (Rộng) | Danh sách 340 · chi tiết 300 · preview co lại (tối thiểu 360); ô kính lúp mép xếp cạnh nhau, mỗi ô ≥ 320 |
| 600–1023 (Vừa, cửa sổ hẹp) | Cột trái có 2 tab **Danh sách / Chi tiết** (panel phải gộp vào), preview giữ nguyên; kính lúp mép chuyển thành 1 ô có seg Đầu/Cuối |
| < 600 hoặc điện thoại | Không có chế độ này (máy tính thu cửa sổ < 600: banner "Mở rộng cửa sổ để duyệt") |

Thiết lập/phân tích: cột Buổi live 280 + nội dung giữa tối đa 760 (căn giữa); dưới 1024 cột Buổi live thu thành ô chọn trên đầu trang.

## 8. Ghi chú cho Dev FE
- Tầng Cả buổi phải vẽ được buổi 4 giờ với vài trăm vạch (đề xuất + đã loại) bằng một `CustomPainter`.
- Kính lúp mép đọc mốc từng từ của **lượt nhận dạng cửa sổ ±3–5 s** (F-063 mục 5), không lấy mốc lượt cả buổi.
- Trạng thái duyệt (chọn/bỏ, chỉnh mép, đoạn bỏ, chữ) lưu theo buổi live, đi theo gói F-073 như "dữ liệu riêng của F-063".
- Câu hỏi DQ-28 … DQ-37 đã đóng hết (DQ-31, DQ-33 ngày 2026-12-05; còn lại 2026-12-07 theo đề xuất: không điểm số, chạy lại giữ chỗ sửa tay, mở lại buổi → dự án mới " (2)", nguồn > 4 giờ chặn).
