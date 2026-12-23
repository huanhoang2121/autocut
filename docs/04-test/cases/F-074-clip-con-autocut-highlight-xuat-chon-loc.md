# Test case — F-074 Clip con highlight: nút "Autocut highlight" & xuất chọn lọc theo title
Đặc tả: `docs/01-requirements/features/F-074-clip-con-autocut-highlight-xuat-chon-loc.md` (Ready, 2026-12-05) · Mốc: **M3** (phần clip con + xuất lô không cần AI, có thể nghiệm thu sớm hơn) · Nền tảng: **Windows, macOS, iOS** bắt buộc; Android khi có bản Android (phần AI theo Q-33)
Trạng thái mọi case thủ công: **Chưa chạy**. Từ 2026-12-23 phần không cần AI có test tự động (chưa thay cho các case dưới đây): engine `engine/tests/unit/test_subclips.cpp`, `test_export.cpp`; app `app/test/features/subclips/`, `app/test/features/ai_control/ai_control_test.dart`. Phần chưa cài đặt: xem "Tình trạng cài đặt" cuối đặc tả. Rời app khi xuất dùng chung F-023 mục 8a (TC-F-023-46…69); ở đây chỉ có case riêng của xuất lô.

Dữ liệu:
- **DA-CC**: dự án 9:16 1080×1920 30fps, nguồn MS-01 (số khung in trên hình + bíp mỗi giây) 20 phút ghép với MR-01 (talkshow có câu hỏi, donate, từ tục), có phụ đề F-036, hồ sơ creator "PewPew" (mẫu chữ, từ điển tên riêng, preset từ tục, mẫu tên file `{ngày live}_{HL}`), 12 clip con 30 s–3 phút.
- **DA-CC-0**: như DA-CC nhưng **không** gắn hồ sơ creator và **chưa có** phụ đề.
- **DA-169**: dự án 16:9 thường (vlog MR-15).
- Dự án F-063 dựng sẵn từ buổi 11282026 (bộ mẫu Q-14) có ≥ 1 clip thêm thủ công.
- Ground truth câu hỏi/mốc từ của MR-01 (test-plan 6.4). Script kiểm chữ dùng lại của TC-F-063-22.

### A. Tạo và quản lý clip con (AC 1)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-01 | P1 | AC 1 | DA-CC-0, mọi nền tảng | Đặt điểm vào khung 900, điểm ra khung 1799 → "tạo clip con" | Clip con phủ đúng khung 900–1799 (xem khung đầu/cuối trong preview: số khung in trên hình); mã HL kế tiếp; title tạm `HLxx`. |
| TC-F-074-02 | P1 | AC 1 | DA-CC-0 có 3 clip liền nhau | Chọn 3 clip → "tạo clip con" | Clip con phủ đúng từ khung đầu clip 1 đến khung cuối clip 3. Chọn 2 clip **không** liền nhau → không cho, báo rõ (ghi hành vi — AC không nói, báo cáo BA A9). |
| TC-F-074-03 | P1 | AC 1 | Dự án F-063 11282026 (desktop) | Mở dự án highlight (a) | Mỗi clip highlight là một clip con; title = chữ câu hỏi đã duyệt (so từng clip). |
| TC-F-074-04 | P1 | AC 1 | Bước duyệt F-063, thêm 1 clip thủ công | Tạo dự án | Clip thủ công thành clip con như các clip khác (có HL, title). |
| TC-F-074-05 | P1 | AC 1 biên | 30fps | Tạo clip con 29 khung (0,967 s); 30 khung (1,000 s); 31 khung | 29 khung bị từ chối, báo rõ "≥ 1 giây"; 30 và 31 khung tạo được. |
| TC-F-074-06 | P1 | AC 1 biên | Clip con A khung 0–899 | Tạo B 899–1500 (chồng 1 khung); B 900–1500 (chạm sát) | Chồng 1 khung bị chặn, báo rõ; chạm sát tạo được. Kéo mép A đè sang B cũng bị chặn. |
| TC-F-074-07 | P2 | AC 1 biên | Dự án có 200 clip con (script tạo qua API/gói mẫu) | Tạo clip con thứ 201; cuộn danh sách 200 dòng | Thứ 201 bị từ chối, báo rõ giới hạn; danh sách 200 dòng cuộn mượt (ghi fps UI), mở dự án không chậm bất thường. |
| TC-F-074-08 | P1 | AC 1 ranh giới theo nội dung | Clip con C phủ khung nguồn 3000–3899 | Lần lượt: trim bớt 2 s clip **trước** C; chèn clip 5 s trước C; xoá 1 clip trước C; đổi tốc độ 2× clip **trong** C; trim một clip trong C | Sau mỗi thao tác: khung đầu/cuối của C vẫn là khung nguồn 3000/3899 (ở 2×: thời lượng C giảm đúng một nửa phần tăng tốc); C không "bám" thời điểm cũ trên timeline. |
| TC-F-074-09 | P1 | AC 1 | Clip con C | Xoá toàn bộ nội dung trong C; undo; redo | C bị xoá; undo khôi phục C đúng ranh giới + title + trạng thái; redo xoá lại. |
| TC-F-074-10 | P1 | AC 1 / F-006 | Clip con C | Đổi title; kéo mép; xoá C; undo/redo từng bước | Mỗi thao tác là 1 bước undo; undo/redo trả đúng trạng thái (so JSON dự án). |

### B. Nút Autocut highlight — nơi có (AC 2)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-11 | P1 | AC 2 | Windows, macOS, iPhone (+ S20 FE) | Tìm nút: (a) bước duyệt F-063 (desktop) trên đề xuất tự thêm; (b) màn chỉnh sửa thường khi chọn clip con; (c) khi chọn một khoảng chưa là clip con | Có ở (a) trên desktop; có ở (b), (c) trên cả Windows, macOS, iOS (Android khi có). Ghi hành vi (c): tạo clip con rồi chạy, hay chạy trên khoảng (báo cáo BA A10). |
| TC-F-074-12 | P2 | AC 2 | Clip con do F-063 đề xuất, đã đổi font chữ tay | Bấm Autocut | Áp lại format/chữ theo hồ sơ (kèm hỏi theo AC 3i vì chữ đã sửa tay). |
| TC-F-074-13 | P2 | AC 2 (Should) | Chọn 5 clip con | Bấm Autocut; huỷ khi đang ở 3/5 | Chạy lần lượt, tiến độ "i/n"; huỷ → clip 1–2 (đã xong) giữ kết quả, clip 3–5 không đổi (so JSON). |

### C. Autocut highlight làm gì (AC 3)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-14 | P1 | AC 3a | DA-CC (đã có phụ đề + bộ đệm F-036) | Bấm Autocut trên 1 clip con; theo dõi log engine/CPU | **Không** chạy lại nhận dạng (log không có tác vụ ASR; thời gian theo TC-34); chữ lấy từ phụ đề đã có. |
| TC-F-074-15 | P1 | AC 3a | DA-CC-0 (chưa phụ đề), clip con 2 phút ở phút 10 của nguồn 20 phút | Bấm Autocut; xem log phạm vi nhận dạng | Nhận dạng **chỉ** khoảng clip con ± 5 s (log phạm vi thời gian; thời gian tỉ lệ với 2 phút + 10 s, không phải 20 phút); có tiến độ. |
| TC-F-074-16 | P1 | AC 3b | Clip con có câu hỏi chứa từ khoá hồ sơ; clip con có câu ngay sau TTS donate; có lời gọi "anh ơi…", đệm "ờ, à" | Bấm Autocut | Chữ = câu hỏi (so ground truth); bỏ lời gọi/đệm; không lấy câu TTS donate. |
| TC-F-074-17 | P1 | AC 3b | Clip con không có câu hỏi; đầu khoảng có đệm và một câu ảo giác F-036 (đoạn nhạc) | Bấm Autocut | Chữ = câu nói có nghĩa **đầu tiên** (bỏ đệm, bỏ câu ảo giác); cờ **"Không thấy câu hỏi — kiểm tra chữ"**. |
| TC-F-074-18 | P1 | AC 3c / Quy tắc | 20 clip con từ MR-01 (có tên riêng "Pew Noi", "Adipu"; có từ tục; câu dài > 70 ký tự) | Autocut; chạy script kiểm chữ (như TC-F-063-22) | Mọi từ trong chữ có trong câu gốc, đúng thứ tự (chỉ bỏ bớt từ; chỉ khác dấu câu/chữ hoa); 1–2 dòng, mỗi dòng ≤ 35 ký tự (đổi hồ sơ 20 và 50 → tuân theo); xuống dòng ở ranh giới từ; tên riêng sửa theo từ điển; từ tục che theo F-036 mục 7; NFC. Là **một** lớp chữ F-015 xuyên suốt clip con, kể cả qua chỗ nối đoạn bỏ (xem preview + export tại chỗ nối). |
| TC-F-074-19 | P1 | AC 3d | DA-CC (hồ sơ PewPew) | Autocut; so thông số canvas, bố cục, mẫu chữ, phụ đề chạy với hồ sơ | Khớp hồ sơ (so JSON dự án với hồ sơ). |
| TC-F-074-20 | P1 | AC 3e | 4 clip con: title tạm `HL03`; title do Autocut đặt lần trước; title sửa tay; chữ 2 dòng | Bấm Autocut (với clip 2: sau khi đổi ranh giới để câu hỏi đổi) | Clip 1, 2: title = chữ tiêu đề, 2 dòng gộp bằng **một** dấu cách; clip 3: title sửa tay **không** đổi. |
| TC-F-074-21 | P1 | AC 3f | Clip con có mép đầu đặt giữa một từ (0,4 s sau đầu từ), mép cuối cắt ngang chữ cuối | Autocut (tuỳ chọn nắn mép mặc định) | Tuỳ chọn mặc định **bật**; mỗi mép dời ≤ 1,0 s; mép đầu = trước chữ đầu 0,3–0,5 s, mép cuối = sau chữ cuối 0,5–1,5 s, nằm ở điểm trũng năng lượng ± 0,15 s (đo bằng ground truth + `astats`); app hiện mép nào dời và bao nhiêu giây (số hiển thị khớp số đo ± 1 khung). Nghe: không mất âm tiết. |
| TC-F-074-22 | P1 | AC 3f biên | Mép cần dời 1,6 s; mép cần dời đúng 1,0 s; 1,03 s | Autocut | 1,6 s và 1,03 s: **không** dời, cờ "Mép có thể cắt chữ — kiểm tra"; 1,0 s: dời. (Cách làm tròn tại 1,0 s — báo cáo BA A11.) |
| TC-F-074-23 | P2 | AC 3f | Tắt tuỳ chọn nắn mép | Autocut trên clip của TC-21 | Ranh giới không đổi (0 khung). |
| TC-F-074-24 | P1 | AC 3g / Quy tắc | Clip con có 3 từ tục; hồ sơ preset "Tắt hẳn" | Autocut; export ngay (trước khi duyệt); rồi duyệt "áp dụng" và export lại | F-053 quét khoảng clip con, đưa vào bước duyệt; **không tự áp**: file export trước duyệt còn nguyên âm gốc tại 3 vị trí (đảo pha với bản không xử lý ≤ −50 dB). Sau áp dụng: vùng kiểu "Tắt hẳn" (≤ −90 dBFS, test-plan 7.7). Nền tảng không có F-053: báo rõ phần không chạy. |
| TC-F-074-25 | P1 | AC 3h | Clip con chưa Autocut; lưu JSON dự án | Autocut; undo **một lần**; redo | Một lần undo trả JSON trùng trước Autocut (chữ, format, ranh giới đã nắn, title); redo trả lại toàn bộ. |
| TC-F-074-26 | P1 | AC 3i | Clip con có chữ tiêu đề đã sửa tay | Autocut; lần 1 chọn mặc định; lần 2 chọn "Thay bằng chữ tự động" | Hỏi 2 lựa chọn, mặc định "Giữ chữ đã sửa"; lần 1 chữ giữ nguyên, format vẫn áp; lần 2 chữ thay. |
| TC-F-074-27 | P2 | AC 3j | Clip của TC-17, TC-22, TC-24 | Xem tóm tắt | Hiện chữ đã chèn, các cờ đúng, số chỗ từ tục cần duyệt đúng; sửa tay mọi thứ như clip thường. |

### D. Format highlight (AC 4)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-28 | P1 | AC 4 | Dự án 9:16 không hồ sơ, nguồn 16:9 | Autocut; export clip con | Preset "Highlight mặc định": 1080×1920 30fps (ffprobe); khung nguồn 16:9 đặt giữa, tỉ lệ 1,0 (đo vị trí khung như TC-F-063-24); chữ mẫu mặc định; **không** phụ đề chạy; từ tục kiểu "piu". |
| TC-F-074-29 | P1 | AC 4 | DA-169 | Chọn khoảng → Autocut; lần 1 huỷ; lần 2 đồng ý | Không đổi tỉ lệ dự án đang mở (JSON không đổi). Đề nghị tạo dự án highlight mới; huỷ → không tạo gì. Đồng ý → dự án mới tỉ lệ theo format, chứa nội dung khoảng đã chọn làm clip con, đã áp Autocut; dự án gốc không đổi. |
| TC-F-074-30 | P1 | AC 4 nhất quán | Dự án F-063 có clip đề xuất + 3 clip tự thêm | Autocut 3 clip tự thêm; so thông số lớp chữ (font, cỡ, vị trí, hiệu ứng) và bố cục với clip đề xuất | **Trùng** hoàn toàn (so JSON); trích khung export: chữ cùng vị trí ± 2 px. |

### E. Nền tảng (AC 5)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-31 | P1 | AC 5 iOS | iPhone: (a) DA-CC nhập từ gói F-073 (có phụ đề); (b) DA-CC-0 | Autocut | (a) đầy đủ AC 3 dùng phụ đề có sẵn; (b) nhận dạng chỉ khoảng clip con trên iPhone. Không có lối vào phân tích cả buổi/bộ quy tắc F-063. |
| TC-F-074-32 | P2 | AC 5 Android | S20 FE bản Android không có F-036: (a) dự án có phụ đề; (b) không có | Autocut | (a) dùng phụ đề có sẵn; (b) vẫn áp format, chèn **khung chữ trống**, cờ "Chưa có chữ tiêu đề", báo "Nhận dạng giọng nói chưa hỗ trợ trên Android". Không crash. |
| TC-F-074-33 | P2 | AC 5 biên | Clip con 10:00 đúng; 10:01 | Autocut | 10:01: cảnh báo thời gian trước khi chạy, cho chạy tiếp; 10:00: không cảnh báo. |

### F. Hiệu năng & offline (AC 6)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-34 | P1 | AC 6 | Clip con 3:00 đã có nhận dạng | Autocut (không tính F-053), đo 3 lần lấy trung vị | ≤ 3 s trên i5-1135G7 và M1; ≤ 5 s iPhone 15 Pro Max; S20 FE ghi số (mục tiêu mềm). |
| TC-F-074-35 | P1 | AC 6 | Clip con 3:00 chưa nhận dạng | Autocut; lần 2 huỷ ở ~50% | Thời gian ≤ chỉ tiêu F-036 cho 3 phút (+10 s đệm) **+ 5 s**; có tiến độ; huỷ → clip con không đổi (so JSON), không có chữ dở. |
| TC-F-074-36 | P1 | AC 6 / NFR-05, 06 | Chế độ máy bay; giám sát mạng (desktop: Wireshark/Little Snitch; iPhone: proxy) | Autocut + xuất lô | Hoạt động; không có kết nối ra ngoài. |

### G. Tên file theo title (AC 7)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-37 | P1 | AC 7 | Dự án không hồ sơ, nguồn tải F-062 live 28/11/2026 23:30 giờ VN (= 16:30 UTC); dự án khác không có ngày live, tạo 05/12/2026 | Xuất 1 clip con mỗi dự án | Tên mặc định `11282026_HL05_<title>.mp4` (ngày theo giờ VN); dự án không ngày live dùng `12052026_…`. Ví dụ đặc tả: `11282026_HL05_AI phát triển quá nhanh, học lên Thạc sĩ, Tiến sĩ có còn ổn không.mp4` ra đúng từng ký tự. |
| TC-F-074-38 | P1 | AC 7 | Hồ sơ PewPew mẫu `{ngày live}_{HL}`; mẫu tự đặt `{tên dự án}-{HL}-{title}` | Xuất | Đúng mẫu (`11282026_HL05.mp4`; mẫu tự đặt ra đúng); biến lạ/sai cú pháp → ghi hành vi (báo cáo BA A12). |
| TC-F-074-39 | P1 | AC 7 | Title: `Hỏi: lương 10/20 "triệu"?`; title 2 dòng; title NFD (gõ từ bàn phím macOS dạng tổ hợp); title 79/80/81/120 ký tự; title 1 từ 90 ký tự không dấu cách | Xuất trên Windows, macOS, iPhone | `\ / : * ? " < > \|` → `_`; xuống dòng → dấu cách; tên lưu NFC (so byte); phần title ≤ 80 ký tự cắt ở ranh giới từ (80 giữ nguyên, 81/120 cắt về từ trước); từ 90 ký tự không có ranh giới → ghi hành vi (báo cáo BA A13). Tên giống nhau trên 3 nền tảng. |
| TC-F-074-40 | P1 | AC 7 / Biên | Title rỗng; chỉ khoảng trắng; chỉ `???///` | Xuất | Tên dùng `{HL}` (ví dụ `11282026_HL07.mp4` — không có `__` hay `_` thừa cuối; ghi thực tế). |
| TC-F-074-41 | P1 | AC 7 trùng tên | 3 clip con cùng title "Hỏi về lương" | Xuất cả 3 | Với mẫu có `{HL}` tên đã khác nhau; với mẫu `{title}` (tự đặt): `Hỏi về lương.mp4`, `Hỏi về lương (2).mp4`, `Hỏi về lương (3).mp4` theo thứ tự timeline; tổng kết báo trùng. |
| TC-F-074-42 | P1 | AC 7 không ghi đè | Clip A "Đã xuất" (không đổi), clip B "Đã sửa sau khi xuất"; ghi SHA-256 các file cũ | Chọn cả A, B xuất; sửa B và xuất lần nữa | A: **bỏ qua**, báo trong tổng kết; B: `…_v2.mp4` rồi `…_v3.mp4`; SHA-256 file cũ không đổi; không có lựa chọn ghi đè. Trạng thái A giữ "Đã xuất" (ghi — báo cáo BA A14). |
| TC-F-074-43 | P2 | Biên đường dẫn | Windows, thư mục xuất sâu ~220 ký tự, title 80 ký tự (không bật long path) | Xuất | Phần title được cắt thêm để vừa giới hạn; file tạo được; tổng kết báo đã cắt. |
| TC-F-074-44 | P1 | AC 7 mobile | iPhone, xuất 3 clip con | Xem màn kết quả; chia sẻ 1 file qua AirDrop sang Mac và "Lưu vào Tệp" | Video nằm trong thư viện ảnh (album theo Q-F023-4); màn kết quả hiện title/tên file từng video; file nhận trên Mac/Tệp **giữ tên** theo mẫu (không thành `IMG_xxxx.MOV`/`.mp4`). |

### H. Mã HL (AC 8)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-45 | P1 | AC 8 | 6 clip con chưa xuất | Số bắt đầu mặc định; đổi số bắt đầu 05; kéo đổi chỗ clip 2 và 5 | Mặc định HL01–HL06 theo timeline; số bắt đầu 05 → HL05–HL10; đổi chỗ → đánh lại theo thứ tự mới. |
| TC-F-074-46 | P1 | AC 8 khoá | Xuất xong HL01–HL06 | Thêm clip mới ở đầu timeline; xoá HL03; đổi chỗ HL01 và HL06 | Mã đã xuất **không đổi** (HL01, 02, 04, 05, 06 giữ nguyên dù thứ tự timeline khác). |
| TC-F-074-47 | P1 | AC 8 mã mới | (a) khoá 01–12, thêm clip giữa HL05 và HL06; (b) khoá 01, 02, 05 + 2 clip chưa xuất | Xem mã | (a) clip mới = HL13. (b) clip chưa xuất nhận số chưa dùng nhỏ nhất > 05 → HL06, HL07 theo timeline (không dùng 03, 04 — ghi thực tế; báo cáo BA A15). |
| TC-F-074-48 | P1 | AC 8 đánh số lại | Như TC-46 | "Đánh số lại theo thứ tự timeline": lần 1 huỷ, lần 2 xác nhận | Hỏi xác nhận kèm cảnh báo tên file mới sẽ khác file đã xuất; huỷ → không đổi; xác nhận → HL theo thứ tự timeline từ số bắt đầu; undo được (ghi). |
| TC-F-074-49 | P2 | Thuật ngữ biên | 99, 100, 101 clip con | Xem mã, xuất | HL99 hai chữ số; từ 100 ba chữ số; ghi cách hiển thị HL01…HL09 khi dự án có ≥ 100 clip (HL01 hay HL001 — báo cáo BA A16); thứ tự sắp xếp tên file trong Explorer/Finder đúng thứ tự timeline. |

### I. Danh sách chọn khi xuất (AC 9)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-50 | P1 | AC 9 | DA-CC; dự án không clip con | Mở xuất | DA-CC: 2 lựa chọn "Xuất cả dự án thành một file" / "Xuất các clip con"; dự án không clip con: chỉ xuất cả dự án như F-023. |
| TC-F-074-51 | P1 | AC 9 | DA-CC (có clip mang đủ 4 loại cờ) | Mở "Xuất các clip con" | Thứ tự timeline; mỗi dòng: ô chọn, HL, title, thời lượng mm:ss (đúng ± 1 s), vị trí timeline, trạng thái, cờ (không thấy câu hỏi, mép, chưa có chữ, từ tục chưa duyệt, có khoảng trống). |
| TC-F-074-52 | P1 | AC 9 trạng thái | Clip con đã xuất | Lần lượt (mỗi lần trên clip vừa xuất lại): sửa clip trong khoảng; chữ; phụ đề; vùng tắt tiếng; nhạc; hiệu ứng; lớp chồng; ranh giới; canvas. Lần cuối: sửa rồi undo về đúng trạng thái cũ. Thêm: sửa **ngoài** khoảng clip con | Mỗi thay đổi trong khoảng → "Đã sửa sau khi xuất"; undo về cũ vẫn "Đã sửa"; sửa ngoài khoảng → **không** đổi trạng thái (lưu ý nhạc/canvas phủ cả dự án → các clip bị ảnh hưởng đều "Đã sửa"). "Đã xuất" kèm thời điểm + tên file lần thành công gần nhất. |
| TC-F-074-53 | P1 | AC 9 Lỗi lần trước | 3 clip: một ép lỗi encoder, một "Huỷ clip này", một bị gián đoạn (kill app) | Xem trạng thái | Cả 3 "Lỗi lần trước". |
| TC-F-074-54 | P1 | Quy tắc / AC 9 | Clip vừa chuyển "Đã xuất" | Undo nhiều bước; đóng/mở dự án; xuất gói F-073 → nhập máy khác | Trạng thái xuất **không** bị undo; giữ sau đóng/mở; đi theo gói (xem TC-F-073-47). |
| TC-F-074-55 | P1 | AC 9 chọn nhanh | 12 clip: 4 chưa xuất, 4 đã xuất, 2 đã sửa, 2 lỗi | Mở danh sách; bấm từng nút chọn nhanh; bỏ hết | Mặc định chọn sẵn 8 (chưa xuất + đã sửa + lỗi); "Chọn tất cả" 12; "Bỏ chọn tất cả" 0 → nút Xuất vô hiệu; chọn/bỏ từng dòng được. |
| TC-F-074-56 | P1 | AC 9 | Chọn 5 clip (tổng 7:30) | Xem tổng; xuất; so dung lượng thật; lần 2: ổ còn < ước tính × 1,5 | Số clip, tổng thời lượng đúng; dung lượng ước tính lệch ≤ ± 30% tổng thật; cảnh báo dung lượng trước khi bắt đầu. |
| TC-F-074-57 | P1 | AC 9 thông số | DA-CC (hồ sơ talkshow mẫu); DA-CC-0 | Mở xuất; xuất; ffprobe | Thông số chung cho cả lô; mặc định hồ sơ: 1080×1920, 30fps, H.264 ~12 Mbps, AAC 192 kbps (sample rate: ghi thực tế — xung đột 44,1 kHz F-063 vs 48 kHz F-023, báo cáo BA A17); không hồ sơ → mặc định F-023. Mọi file trong lô cùng thông số. |

### J. Thực hiện xuất lô (AC 10)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-58 | P1 | AC 10 ảnh chụp | Lô 5 clip | Khi đang xuất clip 2: sửa chữ clip 4, xoá 1 clip trong clip 5 | File clip 4, 5 theo nội dung **lúc bấm Xuất** (so file với lô xuất trước khi sửa: đạt test-plan 7.10); sau lô, clip 4, 5 "Đã sửa sau khi xuất". |
| TC-F-074-59 | P1 | AC 10 tuần tự | Lô 10 clip | Ghi thời điểm bắt đầu/kết thúc từng file (log engine; desktop theo dõi thư mục) | Lần lượt theo timeline, không chạy song song; clip kế tiếp bắt đầu ≤ 2 s sau clip trước xong. |
| TC-F-074-60 | P1 | AC 10 biên khung | DA-CC nguồn MS-01; 12 clip | Xuất; trích khung đầu/cuối mỗi file (test-plan 7.5); ffprobe | Khung đầu/cuối đúng ranh giới clip con (0 khung lệch); thời lượng = clip con ± 1 khung; đạt TC-F-023-06. Sửa tay 1 file lệch (ép bằng cờ debug nếu có) → app báo file lệch. |
| TC-F-074-61 | P1 | AC 10 thời gian | 10 clip × 60 s 1080×1920 30fps, "Nhanh" | Xuất lô; so với tổng thời gian xuất riêng 10 clip (đo trước) | Lô ≤ tổng riêng lẻ + 20 s, và mỗi clip đạt chỉ tiêu F-023 mục 6 (≤ 60 s) trên i5, M1, iPhone; S20 FE ghi số. |
| TC-F-074-62 | P1 | AC 10 tiến độ | Lô 10 clip | Quan sát | "i/n", title, % clip, % cả lô, ETA cả lô hiện sau 5% (không hiện trước 5%); % cả lô không lùi khi chuyển clip. |
| TC-F-074-63 | P1 | AC 10 huỷ | Lô 5 clip, đang ở clip 3 ~50% | "Huỷ clip này"; lần khác "Huỷ cả lô" | Huỷ clip: dừng ≤ 2 s, xoá file dở clip 3, chạy tiếp clip 4. Huỷ lô: dừng ≤ 2 s, xoá file dở; clip 1–2 giữ file + "Đã xuất"; clip huỷ "Lỗi lần trước"; clip chưa chạy giữ trạng thái cũ. Không còn file tạm. |
| TC-F-074-64 | P1 | AC 10 lỗi | Lô 5 clip: clip 2 media thiếu; clip 4 ép lỗi encoder; lần khác đầy bộ nhớ ở clip 3 | Xuất | Clip 2, 4 "Lỗi lần trước", lô **chạy tiếp**; hết bộ nhớ → dừng cả lô, xoá file dở, báo lỗi (F-023 mục 8). |
| TC-F-074-65 | P1 | AC 10 tổng kết | Lô có đủ: thành công, bỏ qua trùng tên, lỗi, huỷ | Xem tổng kết; bấm "Xuất lại các clip lỗi" | Số đếm đúng từng loại; danh sách file kèm title; mở thư mục (desktop) / thư viện, chia sẻ (mobile); "Xuất lại các clip lỗi" 1 thao tác chỉ xuất các clip lỗi. Should: bảng ảnh khung đầu (ghi có/không). |
| TC-F-074-66 | P1 | AC 10 thư mục | Desktop: DA-CC (hồ sơ talkshow); DA-CC-0 | Xuất | DA-CC: thư mục `<MMDDYYYY>` cạnh file nguồn (tự tạo nếu chưa có); DA-CC-0: thư mục xuất lần trước. |

### K. Rời app khi xuất lô (AC 11 + F-023 mục 8a)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-67 | P1 | AC 11 iPhone | iPhone, lô 10 clip × 60 s; ghi SHA-256 + thời điểm tạo các file đã xong | Đang ở clip 4 ~40%: về màn hình chính; xem thông báo; mở lại app | Màn tiến độ ghi "Giữ app mở trong lúc xuất"; tạm dừng ≤ 2 s; thông báo "Đã tạm dừng xuất (3/10 clip xong) — mở app để tiếp tục" (kèm tên clip); mở app → **tự chạy tiếp từ clip 4**; clip 1–3 không xuất lại (không có file mới/`(2)`/`_v2`, SHA-256 không đổi); màn hình không tự khoá trong lúc xuất (Auto-Lock 30 s). |
| TC-F-074-68 | P1 | AC 11 + F-023 8a | Như TC-67 | So file clip 4 (bị tạm dừng giữa đoạn) với file clip 4 xuất liền mạch (test-plan 7.10) | Đạt như TC-F-023-50: cùng thông số, số khung liên tục, không lặp/mất khung ở điểm tiếp tục, đồng bộ ≤ 1 khung; biên khung đầu/cuối vẫn đúng ranh giới clip con. Phần làm lại ≤ ~10 s video hoặc làm lại từ đầu clip 4 (cả hai hợp lệ — ghi cách Dev chọn). |
| TC-F-074-69 | P1 | AC 11 / Biên kill | Lô 10 clip trên iPhone | (a) Kill app khi đang chạy clip 6; (b) khởi động lại máy khi đang tạm dừng ở clip 8. Mở lại app | Clip dở "Lỗi lần trước"; app đề nghị tiếp tục ("Tiếp tục xuất (x/n xong)" / "Tiếp tục xuất các clip còn lại" — ghi câu thực tế, báo cáo BA A18); Tiếp tục → chỉ xuất clip dở + chưa xuất; Huỷ → giữ clip đã xong; thư viện ảnh không có file hỏng. |
| TC-F-074-70 | P1 | AC 11 biên | Lô 3 clip | Rời app (a) đúng khoảng chuyển giữa clip 1 và 2 (≤ 2 s); (b) khi clip cuối 99%; (c) khi đang hiện tổng kết | Không mất/trùng clip; (a) x/n trong thông báo đúng; (b) hoặc xong trước khi dừng, hoặc tiếp tục khi mở lại — không file thiếu đoạn cuối; (c) không có thông báo tạm dừng thừa. |
| TC-F-074-71 | P2 | AC 11 Android | S20 FE, lô 5 clip (1 clip ép lỗi) | Bấm xuất, khoá màn hình đến khi xong; chạm thông báo | Thông báo tiến trình "Đang xuất clip i/n — <title>" + % cả lô, cập nhật ≥ 1 lần/5 s; xong → **một** thông báo "Đã xuất 4/5 clip" kèm số lỗi; chạm → màn tổng kết của lô. |
| TC-F-074-72 | P2 | AC 11 Android | Như TC-71, `adb shell am kill` / tiết kiệm pin tối đa ở clip 3 | Mở app | Clip 1–2 giữ; tạm dừng an toàn có thông báo; tiếp tục không xuất lại clip đã xong; không file hỏng. |
| TC-F-074-73 | P2 | AC 11 / F-023 8a desktop | Windows + macOS, lô 5 clip | Thu nhỏ app suốt lô; lần khác đóng app ở clip 3 → đồng ý | Thu nhỏ: lô chạy hết. Đóng: hỏi xác nhận; đồng ý → huỷ lô như TC-63 (clip 1–2 giữ file + "Đã xuất"). |

### L. Quy tắc nghiệp vụ, biên, lỗi
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-074-74 | P1 | Quy tắc | Mọi case Autocut ở trên | Sau Autocut: kiểm thư mục xuất/thư viện; kiểm danh sách vùng tắt tiếng | Autocut **không bao giờ** tạo file xuất; **không** tạo/áp vùng tắt tiếng (chỉ đưa vào bước duyệt). |
| TC-F-074-75 | P1 | Quy tắc (DQ-33) | Bước duyệt F-063 có 3 clip tự thêm chưa có chữ: 1 có câu hỏi, 1 chỉ có lời không phải câu hỏi, 1 chỉ nhạc | Bấm "Tạo dự án" | Không bắt buộc nhập chữ; app tự chạy Autocut cho 3 clip; clip chỉ nhạc vẫn được tạo, cờ "Chưa có chữ tiêu đề", liệt kê trong tổng kết; không chặn tạo dự án. |
| TC-F-074-76 | P2 | Biên | Khoảng chỉ nhạc/im lặng | Autocut | Không chèn chữ; vẫn áp format; cờ "Không có lời nói — nhập chữ tay nếu cần". |
| TC-F-074-77 | P2 | Biên | Khoảng có 2 câu hỏi | Autocut | Lấy câu hỏi **đầu tiên**; cờ "Có nhiều câu hỏi — cân nhắc tách clip con". |
| TC-F-074-78 | P1 | Biên | Phụ đề trong khoảng đã sửa tay (đổi 3 từ so với nhận dạng gốc) | Autocut | Chữ tiêu đề dùng **văn bản đã sửa**. |
| TC-F-074-79 | P1 | Biên | Clip con có media nguồn bị xoá/đổi tên (F-001 mục 6) | Autocut; xuất lô gồm clip đó + 2 clip khác | Autocut và xuất clip đó báo lỗi rõ (tên file thiếu); 2 clip khác xuất được. |
| TC-F-074-80 | P2 | Biên | Clip con có khoảng trống 2 s trên track chính | Xem danh sách; xuất | Cờ "Có khoảng trống"; file có 2 s khung đen (YAVG ≈ 16 trong `signalstats`), thời lượng đúng. |
| TC-F-074-81 | P2 | Biên | Desktop, lô 10 clip | Kill tiến trình (Task Manager / `kill -9`) ở clip 4; lần 2 rút nguồn laptop (tháo pin nếu được, hoặc tắt cứng) | Lần mở sau: clip 4 "Lỗi lần trước", đề nghị "Tiếp tục xuất các clip còn lại"; thư mục xuất **không** có file mang tên cuối cùng mà bị cụt (mọi file trong thư mục ffprobe đọc được, thời lượng đúng). |
| TC-F-074-82 | P2 | F-073 (f2) | Windows: 12 clip con, 5 đã xuất (HL khoá), 2 đã sửa, 1 lỗi; mẫu tên riêng | Xuất gói → nhập iPhone → mở danh sách xuất | Ranh giới, HL (gồm khoá), title, cờ, trạng thái, mẫu tên file giữ nguyên; mặc định chọn đúng 3 + chưa xuất; xuất trên iPhone ra đúng tên (HL khoá giữ). |
| TC-F-074-83 | P3 | Độ bền | iPhone, lô 50 clip × 60 s | Xuất cả lô; theo dõi RAM, nhiệt | Không crash; RAM không tăng dần theo số clip (rò > 50 MB sau 50 clip = bug); ghi tổng thời gian, có/không giảm tốc do nhiệt. |

Tự động hoá đề xuất: unit Dart/engine cho quy tắc tên file (ký tự cấm, NFC, cắt 80 ký tự, `(2)`, `_v2`), quy tắc cấp mã HL (khoá, số mới), chuyển trạng thái xuất; script kiểm lô `engine/tests/tools/check_batch_export.py <thư mục> <danh sách clip con JSON>` (ffprobe + khung đầu/cuối MS-01 + thời lượng từng file).
