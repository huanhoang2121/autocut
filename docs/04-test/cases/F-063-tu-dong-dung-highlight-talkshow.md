# Test case — F-063 Tự động dựng highlight/talkshow (bộ quy tắc Talkshow hỏi–đáp)
Đặc tả: `docs/01-requirements/features/F-063-tu-dong-dung-highlight-talkshow.md` (Ready — phần Talkshow; mục 18 Highlight game là Draft v2, **không** viết case) · Mốc: M3 (Should) · Nền tảng: **chỉ Windows, macOS** (iOS/Android: kiểm lối vào bị vô hiệu, mở dự án qua F-073, và — cập nhật 2026-12-05 — xuất lô clip con + nút Autocut highlight qua **F-074**)
> Cập nhật 2026-12-05 theo F-063 lần 5 + mục 19: xuất hàng loạt (mục 15) nay chạy bằng F-074 (danh sách chọn, trạng thái, tên theo mẫu) → sửa TC-30, TC-31, TC-35; thêm TC-39 (mobile có xuất lô/Autocut), TC-40 (clip thêm thủ công không bắt buộc gõ chữ). Case chi tiết của danh sách/tên file/rời app: `F-074-clip-con-autocut-highlight-xuat-chon-loc.md`.
Trạng thái mọi case: **Chưa chạy**.
Dữ liệu (bộ mẫu Q-14 — cần chủ dự án cung cấp): ≥ 3 buổi live PewPew đầy đủ (gồm 11282026) **kèm bản dựng cuối của chủ dự án** (danh sách clip giữ, mép đầu/cuối, đoạn bỏ, chữ câu hỏi, file `_HLxx`), ≥ 36 clip có mép chuẩn; 1 bản ghi màn hình điện thoại ngang 2796×1290; 1 bản ghi chỉ hát/chat (không câu hỏi); hồ sơ creator mẫu (ngưỡng độ sáng 25, crop 8,99%–91,01%, từ điển tên riêng, preset từ tục "Tắt hẳn").

### A. Đầu vào, phân tích, phân loại
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-063-01 | P1 | AC 1 | Video trong kho media; video vừa tải F-062 | Chọn "dựng tự động" | Chọn được loại dựng + hồ sơ creator; chưa có hồ sơ → mặc định + gợi ý tạo hồ sơ. |
| TC-F-063-02 | P1 | AC 1 | Nguồn 4 giờ (MR-03) | Chạy | Chạy được hết. |
| TC-F-063-03 | P1 | AC 1 | Bản ghi màn hình 2796×1290; nguồn 1920×1080 | Chạy; xem khung dự án | 2796×1290: crop giữ 8,99%–91,01% ngang (≈ x 251–2545), toàn dọc, không mã hoá lại nguồn (SHA-256 nguồn không đổi); 1920×1080 dùng nguyên khung. |
| TC-F-063-04 | P1 | AC 1 | 3 file chọn cùng lúc (2 cùng ngày; 1 chỉ hát/chat) | Chạy | Mỗi file 1 buổi; ngày theo tên/metadata; cùng ngày đặt `MMDDYYYY_HHMMSS`; file không có câu hỏi → không tạo clip, giữ dự án toàn nguồn, báo trong tổng kết. |
| TC-F-063-05 | P1 | AC 2 | Nguồn 2 giờ | Chạy; huỷ lần đầu ở 30%; chạy lại hết; bấm giờ trên i5 và M1 | Có %, còn lại, chạy nền; huỷ không tạo gì; hoàn tất ≤ 30 phút. |
| TC-F-063-06 | P1 | AC 2 | Nguồn đã có nhận dạng F-036 | Chạy; chạy lại với bộ quy tắc khác | Dùng lại nhận dạng; chạy lại ≤ 10 s cho nguồn 2 giờ. |
| TC-F-063-07 | P1 | AC 2 | Nguồn có đoạn nhạc/im dài | Kiểm kết quả nhận dạng | Không có câu ảo giác lặp; các đoạn đó được dùng làm tín hiệu nhạc. |
| TC-F-063-08 | P1 | AC 2 | Chế độ máy bay; giám sát mạng | Chạy | Offline; không gửi dữ liệu. |
| TC-F-063-09 | P1 | AC 3 | Buổi live mẫu | So khoảng nói chuyện/game với ghi chú tay | Phân loại theo độ sáng (mẫu 5 s, 32×18, < 25 là nói chuyện), mép chỉnh theo lời (không cắt giữa từ). Đổi ngưỡng trong hồ sơ → kết quả đổi. |
| TC-F-063-10 | P1 | AC 3 | ≥ 3 buổi mẫu (11282026: chủ dự án chọn 2:14:24) | So mép phần nói chuyện chính | Bắt đầu ở câu hỏi thật đầu tiên, kết thúc sau donate cuối trước phần xem vlog; lệch ≤ 60 s so với chủ dự án; highlight chỉ từ phần này. |
| TC-F-063-11 | P1 | AC 4 | Văn bản chứa từng dấu hiệu ("donate", "anh ơi", "?"…); 2 ứng viên cách 15 s; cách 25 s | Kiểm ứng viên | Mọi dấu hiệu tạo ứng viên; cách < 20 s gộp lấy cái đầu; 25 s tách. Sửa danh sách từ khoá có hiệu lực. |

### B. Biên clip, độ dài, đoạn bỏ, bài hát, loại bỏ
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-063-12 | P1 | AC 5 | Bộ ≥ 36 clip | 2 người nghe mép đầu/cuối mọi clip đề xuất | **0 clip** cắt mất chữ ở mép (chỉ tiêu bắt buộc). |
| TC-F-063-13 | P1 | AC 5 | Như trên + mốc chữ đầu câu hỏi chuẩn | Đo mép đầu | ≥ 90% mép đầu trong 1,0 s trước chữ đầu câu hỏi; không chứa TTS donate, "Nội dung chứa từ khóa không hợp lệ", "Chú Pew ơi…". |
| TC-F-063-14 | P1 | AC 5 | Như trên | Đo mép cuối | Cuối = chữ cuối + 0,5–1,5 s, sớm hơn chữ đầu câu kế ≥ 0,1 s; mép nằm ở điểm trũng năng lượng ±0,15 s; bỏ "Đấy/Ok/Thôi" kéo dài; câu trả lời "quay trở lại…" kéo tới kết luận sau. |
| TC-F-063-15 | P2 | AC 5 | Trường hợp mép cuối rơi vào câu kế ("…Những \| thành tựu") | Xem đề xuất | Có cờ "mép cuối chạm câu kế tiếp — kiểm tra". |
| TC-F-063-16 | P1 | AC 6 | Bộ mẫu (có clip 4:54, 5:05 của chủ dự án) | Kiểm độ dài đề xuất | Mục tiêu 30 s–3 phút; câu chuyện chưa kết luận không bị cắt; **100%** clip > 3 phút có cờ "dài hơn 3 phút" + lý do; không đề xuất chat < 20 s; 20–30 s nằm ở "ngắn — cân nhắc", không chọn sẵn. |
| TC-F-063-17 | P1 | AC 7 | Clip có đọc donate khác giữa chừng | Xem đề xuất; thêm/xoá/chỉnh đoạn bỏ | Có đoạn bỏ; mép đoạn bỏ không cắt chữ; 1 dòng chữ câu hỏi xuyên suốt cả chỗ nối; thời lượng cập nhật ngay. |
| TC-F-063-18 | P1 | AC 8 | Câu hỏi + bài hát ≥ 8 s bắt đầu trong 15 s; bài dài 4 phút; hát không đứng sau câu hỏi | Xem đề xuất | Clip từ chữ đầu câu hỏi tới hết bài; bài dài → cắt phần đầu bài để < 3 phút, giữ câu hỏi; chữ = câu hỏi; giữ trong bản dài; hát không sau câu hỏi → loại. |
| TC-F-063-19 | P1 | AC 9 | Đoạn chat < 20 s, hát lạc, xem vlog, quảng cáo đầu, "công ty … tuyển", phần game | Xem "đã loại" | Mỗi đoạn có lý do; khôi phục bằng 1 thao tác. |
| TC-F-063-20 | P1 | AC 9 | Câu hỏi không rõ, "nói dóc"/"anti", trả lời < 10 s, cuộc gọi "alo" | Xem đề xuất | Gắn nhãn gợi ý loại, không chọn sẵn. |
| TC-F-063-21 | P2 | AC 9 | ≥ 3 buổi | So với đoạn chủ dự án bỏ | ≥ 80% đoạn bỏ không nằm trong danh sách chọn sẵn. |

### C. Chữ câu hỏi, bố cục, từ tục, tạo dự án
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-063-22 | P1 | AC 10 | Bộ mẫu | Script kiểm chữ câu hỏi | 1–2 dòng, mỗi dòng ≤ 35 ký tự (cấu hình 20–50), xuống dòng ở ranh giới từ; chỉ bỏ bớt từ của câu gốc (mọi từ của đề xuất có trong câu gốc, đúng thứ tự); NFC; sửa tự do được. |
| TC-F-063-23 | P1 | AC 10 | Câu có "Pew Noi", "Adipu", "pewpew", "popo"; câu có từ tục | Xem chữ | "Pewnoy", "Andipew", "PewPew", "POPO"; từ tục che theo F-036 mục 7; style theo mẫu chữ hồ sơ creator. ≥ 90% chữ đúng tên riêng trên bộ mẫu. |
| TC-F-063-24 | P1 | AC 11 | — | Xem dự án highlight | 9:16 1080×1920 30fps; khung nguồn 16:9 ở giữa tỉ lệ 1,0; hồ sơ có preset F-064 thì dùng preset. |
| TC-F-063-25 | P1 | AC 12 | Hồ sơ creator preset "Tắt hẳn"; buổi có đoạn chửi nhiều | Sau khi tạo dự án | F-053 tự chạy (quét kỹ cho clip chửi nhiều), vào bước duyệt, **không** tự áp; áp dụng → vùng Tắt hẳn; tổng kết liệt kê clip chửi nhiều; dự án gắn creator. |
| TC-F-063-26 | P1 | AC 12 | Đã duyệt từ tục ở highlight | Mở bản talkshow dài | Phần chung dùng cùng vùng đã duyệt (không duyệt lại); phần chỉ có ở bản dài được quét. |
| TC-F-063-27 | P1 | AC 13 | — | Tạo (a), (b), cả hai (mặc định); tuỳ chọn "mỗi clip một dự án" | (a) `<MMDDYYYY>Talkshow` 1 dự án chứa mọi clip theo thời gian, ranh giới rõ, danh sách clip (vị trí, thời điểm nguồn, độ dài, câu hỏi). (b) `<MMDDYYYY>Talkshow_Full` 16:9, không chữ câu hỏi, giữ bài hát, bỏ đọc mật khẩu/email, chờ tải, phát clip người khác, đi lấy nước, cuộc gọi, tuyển dụng. |
| TC-F-063-28 | P1 | AC 13 | 36 clip | Bấm tạo, bấm giờ (không tính phần chạy nền) | ≤ 30 s trên i5 và M1; dự án là dự án bình thường (mở/sửa như F-001). |
| TC-F-063-29 | P2 | AC 14 | Bản dài | Chia `_01`, `_02`, `_03` | Phần sau bắt đầu đúng khung phần trước kết thúc (0 khung chồng/hở); quan hệ thời gian nguồn giữ (cho F-067/F-069). |

### D. Xuất hàng loạt, nguồn bị thay, chất lượng, nền tảng
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-063-30 | P1 | AC 15 (+ F-074 m7, m9) | Dự án 12 clip, đã sửa timeline sau khi dựng; hồ sơ talkshow mẫu (mẫu tên `{ngày live}_{HL}`) | "Xuất các clip con" → "Chọn tất cả", số bắt đầu 05 | 12 file `11282026_HL05`…`_HL16` trong thư mục `<MMDDYYYY>` cạnh nguồn; mỗi file đúng biên clip **hiện tại** (±0 khung; kiểm khung đầu/cuối); ffprobe: 1080×1920, 30fps CFR, H.264 ~12 Mbps, AAC 192 kbps 44,1 kHz, BT.709 (`color_primaries=bt709`). |
| TC-F-063-31 | P1 | AC 15 (+ F-074 m7, m9) | Thư mục đã có `_HL07` (file lạ, không do lô này tạo) | Xuất tất cả; sửa 2 clip; mở lại danh sách với lựa chọn mặc định | Không ghi đè: clip trùng tên bị bỏ qua, báo trong tổng kết (SHA-256 `_HL07` cũ không đổi). Lần 2 mặc định chọn "chưa xuất + đã sửa + lỗi" → chỉ 2 clip đã sửa + clip bị bỏ qua (ghi trạng thái clip bị bỏ qua — báo cáo BA A14); clip đã sửa lưu `_v2`. ~~"chỉ clip chưa xuất"~~ thay bằng danh sách chọn F-074. |
| TC-F-063-32 | P1 | AC 15 | Sau xuất | Xem kiểm tra tự động | App báo file lệch thời lượng > ±1 khung (Tester tự so lại bằng ffprobe); Should: bảng ảnh khung đầu 8×2. |
| TC-F-063-33 | P2 | AC 16 | Dự án đã sửa; thay nguồn bằng bản cắt bớt 37,5 s đầu cùng tên; và bản khác hẳn | Mở dự án | Phát hiện lệch 37,5 s, dời clip/vùng/phụ đề, giữ chỉnh sửa, báo độ lệch (so khung trước/sau: trùng). Bản khác hẳn: báo không xác định được, không tự sửa. |
| TC-F-063-34 | P1 | AC 17 | ≥ 3 buổi có bản dựng cuối | So đề xuất với clip chủ dự án giữ | ≥ 70% clip giữ có đề xuất chồng ≥ 50% thời lượng; 0 clip cắt chữ; 100% clip > 3 phút có cờ; ≥ 90% chữ đúng tên riêng. |
| TC-F-063-35 | P1 | AC 19 | iPhone 15 Pro Max, S20 FE | Tìm "dựng tự động"; tải video F-062 trên điện thoại | Không bắt đầu được; nếu có lối vào thì kèm "Tự dựng talkshow chỉ có trên máy tính (Windows, macOS)"; video tải về không tự vào F-063. Thông báo "chỉ có trên máy tính" **không** còn liệt kê xuất hàng loạt HL (nay có trên điện thoại qua F-074). |
| TC-F-063-36 | P1 | AC 19 + F-073 | Dự án F-063 dựng trên Windows | Xuất gói → nhập iPhone; sửa (trim, chữ câu hỏi, thêm vùng F-054, quét F-053, export 1 dự án) → xuất gói → nhập macOS | iPhone: mở được, một thông báo liệt kê phần chỉ có trên máy tính, dữ liệu giữ; sửa được bằng tính năng mobile. macOS: dữ liệu F-063 dùng tiếp được (chạy lại bộ quy tắc, xuất HL), thay đổi trên iPhone còn; nhập tạo dự án mới, không ghi đè. |
| TC-F-063-37 | P2 | AC 19 + F-073 7b | Gói "Chỉ đoạn được dùng" | Nhập lại máy tính, chạy lại phân tích | Báo rõ cần media gốc. |
| TC-F-063-38 | P1 | Kịch bản PRD 9.3 | 1 buổi live | Toàn luồng: tải F-062 → dựng → duyệt → từ tục → xuất HL; bấm giờ thao tác người dùng | Ghi thời gian so với quy trình hiện tại (đo G2). |
| TC-F-063-39 | P1 | AC 19 (cập nhật 2026-12-05) + F-074 | Dự án F-063 12 clip dựng trên Windows, đã xuất 6 clip; xuất gói → nhập iPhone 15 Pro Max (và S20 FE) | Trên điện thoại: mở thông báo "phần chỉ có trên máy tính"; sửa 1 clip; bấm Autocut highlight trên 1 clip con; "Xuất các clip con" với lựa chọn mặc định; giữa lô về màn hình chính rồi mở lại | Thông báo không liệt kê xuất HL; Autocut dùng phụ đề có sẵn, không có lối vào phân tích cả buổi; danh sách giữ trạng thái/HL khoá từ Windows; xuất đúng các clip chưa xuất + đã sửa, tên theo mẫu hồ sơ; iPhone: rời app → tạm dừng ≤ 2 s, thông báo nhắc, mở lại tự tiếp tục, không xuất lại clip đã xong (chi tiết TC-F-074-67…70); S20 FE: lô chạy tiếp ở nền. |
| TC-F-063-40 | P1 | Luồng bước 4 / mục 10 (DQ-33 đóng) | Bước duyệt, thêm 2 clip thủ công | (a) Bấm "Autocut highlight" trên clip 1; (b) không làm gì với clip 2; bấm "Tạo dự án" | Không có trường "bắt buộc nhập chữ câu hỏi"; (a) chữ câu hỏi + format theo hồ sơ, sửa tay được; (b) app tự chạy Autocut khi tạo dự án (chi tiết TC-F-074-75); cả 2 thành clip con. |
