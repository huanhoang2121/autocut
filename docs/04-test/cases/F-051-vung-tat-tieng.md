# Test case — F-051 Vùng tắt tiếng (tắt hẳn / "piu" / giảm; chỉ giọng / toàn bộ)
Đặc tả: `docs/01-requirements/features/F-051-vung-tat-tieng.md` (Ready) · Mốc: M2 (phạm vi "Chỉ giọng" phụ thuộc F-056/M3 — trước đó kiểm phương án dự phòng) · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Cách đo âm: `test-plan.md` mục 7.7 và mục 8. Dữ liệu: MA-02 (bộ trộn có stem giọng/nhạc/game), MS-06, MR-01, MR-02, MA-04.

**Cột "Tự động"** (rà 2026-12-24): **TĐ** = test tự động phủ đủ phần kiểm được bằng máy · **MP** = test phủ một phần, phần còn lại làm tay · **Tay** = phải làm tay · **CCĐ** = chưa cài đặt, chưa chạy được. Các test engine nêu tên đã pass trên bản dựng debug + FFmpeg 2026-12-24 (Windows); test app chỉ đối chiếu nội dung, đợt này không chạy.

### A. Tạo, xoá, chỉnh mép, gộp
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-051-01 | P1 | AC 1 | Clip video có âm (MR-01) và clip audio | Kéo chọn một khoảng trên sóng âm tạo vùng; phát; export | Vùng hiện trên clip; preview và export áp dụng kiểu + phạm vi mặc định trong vùng. | **MP** · engine `Mutes.FollowTheirClip`; kéo chọn khoảng trên sóng âm chưa có |
| TC-F-051-02 | P1 | AC 1 | Clip video không âm, ảnh, text | Thử tạo vùng | Không tạo được. | **MP** · engine `Mutes.FollowTheirClip` (clip hết tiếng: `no_audio`) |
| TC-F-051-03 | P1 | AC 1 | 1 vùng; 4 vùng trên 2 clip | Xoá 1 vùng; chọn 4 vùng xoá; undo | Âm gốc (theo âm lượng clip) trở lại; xoá 4 vùng = 1 bước undo. | **MP** · engine `Mutes.TouchingRegionsJoinAndBatchIsOneStep` |
| TC-F-051-04 | P1 | AC 2 | Vùng 3,00–3,40 s | Kéo mép từng bước nhỏ nhất; đọc thời lượng hiển thị khi kéo | Bước ≤ 10 ms, không khoá theo khung video (dự án 30fps vẫn đặt được 3,01 s); hiện thời lượng khi kéo. | **MP** · app `profanity_ui_test.dart`: "dragging the edge of a muted place resizes it in one step" |
| TC-F-051-05 | P1 | AC 2 | Clip đã trim 1–9 s nguồn | Kéo mép vùng ra ngoài phần đang dùng | Dừng tại mép clip. | **Tay** |
| TC-F-051-06 | P1 | AC 2 | Vùng 100 ms | Kéo mép thu nhỏ hết mức | Dừng ở 20 ms. | **TĐ** · app `profanity_ui_test.dart`: "dragging the edge of a muted place resizes it in one step"; engine `Mutes.UpdateRemoveAndErrors` |
| TC-F-051-07 | P1 | AC 2 | Desktop | Chỉnh mép bằng phím | Mỗi lần nhấn dịch 10 ms. | **Tay** |
| TC-F-051-08 | P1 | AC 3 | Vùng V1 (piu, N=2, chỉ giọng), tạo V2 (tắt hẳn, N=3, toàn bộ) chồng/chạm mép V1 | Tạo V2; kiểm; undo 1 lần | Gộp thành 1 vùng: kiểu tắt hẳn, phạm vi toàn bộ, N = 5; 1 undo trả về chỉ V1. | **MP** · engine `Mutes.TouchingRegionsJoinAndBatchIsOneStep` |
| TC-F-051-09 | P2 | AC 3 | V1 N=6, V2 N=7 | Gộp | N = 10 (kẹp tối đa). | **Tay** |
| TC-F-051-10 | P2 | AC 3 | 2 vùng cách nhau 10 ms | Kiểm | Vẫn 2 vùng riêng. | **TĐ** · engine `Mutes.ManyRegionsStayFast`; app `profanity_ui_test.dart`: "dragging the edge of a muted place resizes it in one step" |

### B. Kiểu xử lý và âm thay thế
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-051-11 | P1 | AC 4 | App mới cài, dự án không gắn creator | Tạo vùng | Kiểu mặc định = Âm thay thế "piu"; phạm vi = Chỉ giọng. | **MP** · app `profanity_ui_test.dart`: "M mutes at the playhead; extend, restyle, remove"; phạm vi thực tế là toàn bộ âm |
| TC-F-051-12 | P1 | AC 4 | Đổi mặc định mức ứng dụng sang Giảm | Tạo vùng mới; kiểm vùng cũ | Vùng mới kiểu Giảm; vùng cũ không đổi. | **Tay** |
| TC-F-051-13 | P1 | AC 4 | 5 vùng chọn | Đổi kiểu; đổi âm; đổi phạm vi; mỗi lần undo | Áp cho cả 5, mỗi lần 1 bước undo. | **MP** · engine `Mutes.TouchingRegionsJoinAndBatchIsOneStep` |
| TC-F-051-14 | P1 | AC 4 | 20 vùng nhiều kiểu | "Áp dụng kiểu cho toàn bộ vùng trong dự án"; undo | Tất cả đổi; 1 undo. | **MP** · app `profanity_ui_test.dart`: "M mutes at the playhead; extend, restyle, remove"; engine `Mutes.TouchingRegionsJoinAndBatchIsOneStep` |
| TC-F-051-15 | P1 | AC 4 | Clip sine −6 dBFS, phạm vi **Toàn bộ**, kiểu Tắt hẳn | Export; `astats` trong vùng | Mức ≤ −90 dBFS trong toàn bộ vùng (trừ phần fade ngoài mép). | **MP** · engine `MuteSound.SilenceReduceAndFades` (trong bộ trộn, chưa qua file xuất) |
| TC-F-051-16 | P1 | AC 4 | Như trên, kiểu Giảm 10% (mặc định); thử 0%, 50%, 55%, bước 5% | Export, so mức trong/ngoài vùng | 10% ≈ −20 dB (±0,5 dB); 0% ≤ −90 dBFS; 50% ≈ −6 dB; 55% không nhận; chỉ đặt được bội số 5%. | **MP** · engine `MuteSound.SilenceReduceAndFades` (10 %) |
| TC-F-051-17 | P1 | AC 4a | — | Mở bộ âm | ≥ 5 âm; mặc định "piu" (không phải sine 1000 Hz, mỗi tiếng 150–300 ms — đo bằng `silencedetect`); có ít nhất 1 âm bíp 1000 Hz (đo phổ). | **MP** · engine `MuteSound.BuiltInSounds` |
| TC-F-051-18 | P1 | AC 4a | MA-04: WAV 0,2 s; MP3 1,0 s; M4A 2,0 s; WAV 0,04 s; WAV 2,1 s; MP3 hỏng | Import từng file làm âm thay thế | 0,2/1,0/2,0 s thêm được; 2,1 s: báo "âm thay thế tối đa 2 giây", không thêm; 0,04 s: báo "Âm thay thế phải dài tối thiểu 0,05 giây", không thêm; hỏng: lỗi theo F-002, bộ âm không đổi. | **CCĐ** · nhập âm riêng chưa có |
| TC-F-051-19 | P1 | AC 4a | Âm đã import | Xoá/di chuyển file gốc trên đĩa; dùng âm; đặt tên 1 ký tự, 30 ký tự, 31 ký tự; nghe thử | Vẫn dùng được (đã sao chép); tên 1–30 nhận, 31 chặn; nghe thử phát. | **CCĐ** · nhập âm riêng chưa có |
| TC-F-051-20 | P2 | AC 4a | — | Import 50 âm (script) | Thêm được ≥ 50 âm; danh sách vẫn dùng được. | **CCĐ** · nhập âm riêng chưa có |
| TC-F-051-21 | P1 | AC 4a | Vùng N=3 không có mốc âm tiết, dài 0,75 s | Export; đếm tiếng "piu" (test-plan 8.2) | 3 tiếng, bắt đầu ở 0, 0,25, 0,50 s của vùng (±5 ms); không chồng nhau; không phát ra ngoài vùng. | **TĐ** · engine `MuteSound.PiuPerSyllableAtItsLevelWhateverTheBlockSize` |
| TC-F-051-22 | P1 | AC 4a | Vùng từ F-053 khớp "địt mẹ mày" có mốc âm tiết (khi có F-053; ở M2 tạo qua engine API với mốc giả) | Export | 3 tiếng "piu", tiếng i bắt đầu tại mốc âm tiết i (±5 ms). | **Tay** |
| TC-F-051-23 | P1 | AC 4a | Vùng kéo tay dài 0,1 s; 0,6 s; 1,0 s; 4,0 s | Kiểm N | max(1, round(độ dài/250 ms)) kẹp 10: 1; 2 (0,6/0,25 = 2,4 → 2); 4; 10 (16 → 10). | **CCĐ** · kéo chọn khoảng chưa có |
| TC-F-051-24 | P1 | AC 4a | Vùng N=2 khe 100 ms, âm "piu" 250 ms | Export, xem dạng sóng | Mỗi tiếng cắt ở cuối khe, có fade ra 10 ms; không chồng. | **MP** · engine `MuteSound.PiuPerSyllableAtItsLevelWhateverTheBlockSize` |
| TC-F-051-25 | P1 | AC 4a | Vùng | Sửa N = 0, 1, 10, 11 | 1–10 nhận; 0/11 chặn; 1 bước undo. | **Tay** |
| TC-F-051-26 | P1 | AC 4a | — | Mức âm thay thế mặc định; đặt −40, −6, −41, −5 dBFS; export đo đỉnh tiếng "piu" (âm lượng clip 100%) | Mặc định đỉnh −18 dBFS (±0,5); −40/−6 nhận; ngoài khoảng chặn. Đổi âm lượng clip 50% → đỉnh giảm thêm 6 dB (áp trước âm lượng clip). | **MP** · engine `MuteSound.PiuPerSyllableAtItsLevelWhateverTheBlockSize` (mức mặc định) |
| TC-F-051-27 | P1 | AC 4a | Clip tốc độ 2x có vùng "piu" | Export, đo độ dài/tần số tiếng piu | Âm "piu" không đổi cao độ/tốc độ (cùng độ dài và phổ như ở 1x). | **CCĐ** · chờ F-009 |
| TC-F-051-28 | P2 | AC 4a | Âm tự thêm "còi" dùng bởi 4 vùng trong dự án đang mở và 2 vùng ở dự án khác | Xoá âm "còi"; mở dự án khác | Cảnh báo "4 vùng bị ảnh hưởng"; sau xác nhận 4 vùng dùng "piu". Dự án khác: vùng dùng "piu" và có thông báo khi mở. | **CCĐ** · nhập âm riêng chưa có |

### C. Phạm vi "Chỉ giọng" / "Toàn bộ" (kiểm theo test-plan mục 8)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-051-29 | P1 | AC 4b | MA-02 (10 đoạn × 30 s; nhạc −6/−12/−18 dB so giọng) | Vùng Chỉ giọng + Tắt hẳn trên mọi âm tiết tục; export; đo bằng stem | Giọng còn lại giảm ≥ 20 dB so giọng gốc trong ≥ 90% mẫu; mức nhạc/game trong vùng lệch ≤ ±2 dB so 0,5 s ngay ngoài vùng; không click (TC-41). | **CCĐ** · chờ F-056 |
| TC-F-051-30 | P1 | AC 4b | Như trên, kiểu "piu" | Export; nghe + đo | Không còn giọng gốc trong vùng (như TC-29), chỉ còn "piu" + nhạc/game; nhạc không bị hụt. | **CCĐ** · chờ F-056 |
| TC-F-051-31 | P1 | AC 4b | Như trên, phạm vi **Toàn bộ**, Tắt hẳn (đối chứng) | Export | Trong vùng ≤ −90 dBFS (cả nhạc cũng mất) — khác rõ với TC-29. | **MP** · engine `MuteSound.SilenceReduceAndFades` |
| TC-F-051-32 | P1 | AC 4b | Clip MR-02 chưa có kết quả tách | Tạo vùng Chỉ giọng 1,5 s; bấm giờ đến khi chỉ báo "đang tách giọng" biến mất; kiểm âm ngoài vùng | Desktop ≤ 3 s, mobile ≤ 10 s (lần đầu không tính tải mô hình); trong lúc chờ preview dùng Toàn bộ, có chỉ báo, vẫn thao tác được; âm ngoài vùng không đổi (đảo pha với bản gốc ≤ −50 dB). | **CCĐ** · chờ F-056 |
| TC-F-051-33 | P2 | AC 4b | Clip 90 s | Tạo 50 vùng Chỉ giọng liên tiếp | Xếp hàng xử lý lần lượt; xong ≤ 60 s desktop. | **CCĐ** · chờ F-056 |
| TC-F-051-34 | P1 | AC 4b | Build chưa có F-056, hoặc thiết bị không đủ cấu hình, hoặc ép lỗi | Tạo vùng Chỉ giọng; export | Vùng áp dụng Toàn bộ; hiện rõ "toàn bộ âm (không tách được giọng)" + lý do; có nút thử tách lại. Không âm thầm báo "Chỉ giọng". | **Tay** · đây là hành vi hiện tại: kiểm ghi chú "toàn bộ âm" |
| TC-F-051-35 | P2 | AC 4b | Clip đã áp F-056 "Bỏ nhạc" (M3) | Tạo vùng Chỉ giọng | Vùng xử lý giọng trên kết quả F-056; thành phần khác theo thiết lập F-056. | **CCĐ** · chờ F-056 |
| TC-F-051-36 | P2 | AC 4b | Vùng mục đích "nhạc" (F-055) | Tìm lựa chọn phạm vi | Không có Chỉ giọng cho vùng nhạc. | **CCĐ** · chờ F-055 |
| TC-F-051-37 | P2 | Biên | Clip chỉ có giọng (không nhạc) | Vùng Chỉ giọng + Tắt hẳn | Kết quả tương đương Toàn bộ (giọng giảm ≥ 20 dB). | **CCĐ** · chờ F-056 |

### D. Preset theo creator (4c)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-051-38 | P1 | AC 4c | Creator A preset Tắt hẳn; dự án gắn A | Tạo 10 vùng (F-054 ở M2; F-053 ở M3, không chọn kiểu riêng) | 10 vùng Tắt hẳn (≤ −90 dBFS phần thuộc phạm vi). | **CCĐ** · preset theo creator chưa có |
| TC-F-051-39 | P1 | AC 4c | Creator B: Âm thay thế, âm "còi" (import), mức −12 dBFS; dự án gắn B | Tạo 5 vùng | 5 vùng: âm "còi", đỉnh −12 dBFS (±0,5), N theo âm tiết. | **CCĐ** · preset theo creator chưa có |
| TC-F-051-40 | P1 | AC 4c | Creator C: Giảm 20% | Tạo vùng F-054 | Kiểu Giảm 20%. | **CCĐ** · preset theo creator chưa có |
| TC-F-051-41 | P1 | AC 4c | Creator B preset Âm thay thế để trống âm | Tạo vùng | Dùng âm mặc định mức ứng dụng ("piu"). | **CCĐ** · preset theo creator chưa có |
| TC-F-051-42 | P1 | AC 4c | Âm "còi" của preset B bị xoá khỏi app | Tạo 3 vùng | Vùng dùng âm mặc định; báo **một lần** "Âm thay thế của creator B không còn — dùng âm mặc định"; preset B vẫn ghi "còi". | **CCĐ** · preset theo creator chưa có |
| TC-F-051-43 | P1 | AC 4c | Dự án không gắn creator / creator preset trống | Tạo vùng | Âm thay thế "piu" (hoặc mặc định chung đã đổi). | **MP** · app `profanity_ui_test.dart`: "M mutes at the playhead; extend, restyle, remove" |
| TC-F-051-44 | P1 | AC 4c | Dự án gắn A có 5 vùng "piu" | Đổi preset A sang Tắt hẳn; tạo vùng mới | 5 vùng cũ không đổi (ở mọi dự án); vùng mới Tắt hẳn. | **CCĐ** · preset theo creator chưa có |
| TC-F-051-45 | P1 | AC 4c | Preset A Tắt hẳn; đợt áp dụng F-053 chọn riêng "Giảm" | Áp dụng | Ưu tiên: lựa chọn riêng → Giảm. | **CCĐ** · preset theo creator chưa có |
| TC-F-051-46 | P2 | AC 4c | Preset A Tắt hẳn | Tạo vùng, kiểm phạm vi | Phạm vi vẫn theo mặc định ứng dụng (Chỉ giọng). | **CCĐ** · preset theo creator chưa có |
| TC-F-051-47 | P2 | AC 4c | Dự án gắn A (Tắt hẳn) có phụ đề (M3) | Xem phụ đề tại vùng | Chữ vẫn che "piu" (không phụ thuộc kiểu âm). | **CCĐ** · preset theo creator chưa có |
| TC-F-051-48 | P2 | AC 4c | Dự án gắn A | Đổi creator dự án sang B | Chỉ vùng tạo sau theo B. | **CCĐ** · preset theo creator chưa có |

### E. Fade, nghe thử, đi theo clip, hiển thị, export
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-051-49 | P1 | AC 5 | Sine/giọng −6 dBFS, vùng Toàn bộ Tắt hẳn, fade 10 ms | Export WAV/MP4, phân tích mẫu tại mép | Giảm dần trong 10 ms trước mép đầu, tăng dần 10 ms sau mép cuối; trong vùng đạt mức đầy đủ; không có bước nhảy > 6 dB giữa 2 mẫu liền kề do xử lý; nghe không có click. | **MP** · engine `MuteSound.SilenceReduceAndFades` |
| TC-F-051-50 | P2 | AC 5 | — | Đặt fade 0, 25, 50, 55, 12 ms | 0–50 bước 5 nhận; 55/12 chặn hoặc làm tròn. Phạm vi Chỉ giọng: fade chỉ áp lên giọng (nhạc liền mạch qua mép). | **Tay** |
| TC-F-051-51 | P2 | AC 5 | 2 vùng cách nhau 15 ms, fade 10 ms | Export | Không có bước nhảy mức âm giữa 2 vùng. | **Tay** |
| TC-F-051-52 | P1 | AC 6 | Vùng 5,0–5,4 s, playhead ở 20 s | Nghe thử; bấm giờ; giữ "nghe bản gốc" | Phát 4,0–6,4 s có xử lý rồi tự dừng; bắt đầu ≤ 500 ms; playhead về 20 s. Giữ "nghe bản gốc" phát không xử lý; export không đổi. | **Tay** · "nghe bản gốc" chưa có |
| TC-F-051-53 | P1 | AC 7 | Clip có vùng 3,00–3,40 s | Kéo clip sang vị trí/track khác | Vùng vẫn 3,00–3,40 s tính từ đầu clip. | **Tay** |
| TC-F-051-54 | P1 | AC 7 | Vùng 3,00–3,40 s N=2 không mốc | Split tại 3,20 s | Clip trước 3,00–3,20; clip sau 0,00–0,20; cùng kiểu/phạm vi/âm; N mỗi phần = 1. Split ngoài vùng: vùng thuộc nguyên clip chứa nó. | **MP** · engine `Mutes.FollowTheirClip` — test ghi N = 2 ở **mỗi** nửa, khác kỳ vọng N = 1 |
| TC-F-051-55 | P1 | AC 7 | Vùng 1,0–1,4 s | Trim đầu tới 2,0 s; rồi kéo về 0 | Vùng ẩn nhưng không mất; hiện lại đúng chỗ. Trim cắt giữa vùng: chỉ áp phần còn lại. | **TĐ** · engine `Mutes.FollowTheirClip` |
| TC-F-051-56 | P1 | AC 7 | Vùng 0,40 s ở 1x | Đổi 2x; 0,5x; export | Bao đúng đoạn âm nguồn; trên timeline 0,20 s / 0,80 s; fade vẫn 10 ms; không tách giọng lại (không có chỉ báo "đang tách"). | **MP** · engine `MuteSound.SilenceReduceAndFades` (2x); đổi tốc độ chờ F-009 |
| TC-F-051-57 | P1 | AC 7 | Clip có 3 vùng | Nhân bản; tách audio; undo tách; xoá clip; undo | Bản sao có 3 vùng. Tách: vùng sang clip audio đúng vị trí, clip video hết vùng; undo trả về. Xoá clip mất vùng; undo khôi phục. | **MP** · engine `Mutes.FollowTheirClip` |
| TC-F-051-58 | P2 | AC 7 | Clip 70% có vùng | Tắt tiếng clip rồi bỏ; đổi âm lượng | Vùng giữ nguyên, vẫn hiệu lực. | **Tay** |
| TC-F-051-59 | P1 | AC 8 | Vùng 3 kiểu × 2 phạm vi, tự động và thủ công | Xem timeline ở các mức zoom | Phân biệt được kiểu, phạm vi, tự động/thủ công; sóng âm trong vùng thể hiện mức sau xử lý; zoom nhỏ vẫn có chỉ báo; clip có vùng có chỉ báo mức clip. | **Tay** |
| TC-F-051-60 | P1 | AC 8 | 30 vùng | Mở danh sách vùng; chọn 1 mục; tới vùng trước/sau | Danh sách đủ cột (thời điểm, độ dài, kiểu, phạm vi, âm, N, nguồn tạo, nhãn); playhead nhảy tới vùng và vùng được chọn. | **MP** · app `profanity_ui_test.dart`: "M mutes at the playhead; extend, restyle, remove" |
| TC-F-051-61 | P1 | AC 9 | — | Mỗi thao tác: tạo; áp hàng loạt; xoá nhiều; kéo mép; đổi kiểu; đổi phạm vi; đổi âm; đổi N; đổi mức giảm; rồi undo | Mỗi thao tác đúng 1 bước undo; tách giọng nền không tạo bước undo. | **MP** · engine `Mutes.TouchingRegionsJoinAndBatchIsOneStep`; app `profanity_ui_test.dart`: "dragging the edge of a muted place resizes it in one step" |
| TC-F-051-62 | P1 | AC 10 | 20 vùng ở vị trí đã biết trên MS-06 (sine liên tục) | Export, đo mép vùng (điểm sụt mức) | Mép lệch ≤ 5 ms so timeline. | **Tay** |
| TC-F-051-63 | P1 | AC 10 | Dự án MR-02 có 15 vùng các kiểu | Ghi âm preview (loopback) và export, so | Trùng: kiểu, phạm vi, âm, số tiếng, mức, fade. | **Tay** |
| TC-F-051-64 | P1 | AC 10 | 3 vùng Chỉ giọng đang "đang tách" | Bấm export | Hỏi 3 lựa chọn: chờ tách xong (mặc định) / xuất với Toàn bộ / huỷ; mỗi lựa chọn cho kết quả đúng. | **CCĐ** · chờ F-056 |
| TC-F-051-65 | P2 | AC 10 | — | So khung hình trong vùng với nguồn | Hình không đổi (không làm mờ). | **Tay** |
| TC-F-051-66 | P1 | AC 11 | Dự án 40 vùng (phạm vi, âm, N khác nhau) | Đóng/mở lại; xoá đệm tách giọng rồi mở | Vùng khôi phục đầy đủ. Đệm bị xoá: vùng hiện "cần tách lại" và tự tách lại. | **MP** · engine `Mutes.UpdateRemoveAndErrors` |

### F. Quy tắc, biên, hiệu năng
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-051-67 | P1 | Quy tắc | Clip giọng có vùng + nhạc nền track audio cùng thời điểm | Export | Nhạc nền track khác không bị ảnh hưởng (đảo pha phần nhạc ≤ −50 dB). | **Tay** |
| TC-F-051-68 | P1 | Quy tắc / NFR-07 | — | Áp vùng, export; xoá vùng | SHA-256 nguồn không đổi; xoá vùng là âm gốc. | **Tay** |
| TC-F-051-69 | P1 | Quy tắc | Dự án 500 vùng, 1 clip 200 vùng | Zoom/cuộn timeline, đo fps | ≥ 30 fps giao diện trên cả 4 thiết bị. | **MP** · engine `Mutes.ManyRegionsStayFast` (200 vùng, không đo fps) |
| TC-F-051-70 | P1 | Quy tắc "mức coi như tắt" | Clip 1,5 s (tạo bằng split) âm lượng 0,1%; clip 2,5 s âm lượng 0,1%; clip 1,5 s âm lượng 0,2% | Xem danh sách vùng, phụ đề (M3), tổng kết F-053 | Chỉ clip 1,5 s ở 0,1% được tính "vùng tắt tay (qua âm lượng)" và che chữ phụ đề. | **Tay** |
| TC-F-051-71 | P2 | Biên | Clip có vùng, file nguồn bị di chuyển | Mở dự án; relink | Vùng giữ; relink áp lại đúng vị trí (tách lại nếu cần). | **Tay** |
| TC-F-051-72 | P2 | Biên | Relink sang file ngắn hơn | Relink | Vùng ngoài thời lượng mới bị ẩn (không xoá), có thông báo số vùng. | **Tay** |
| TC-F-051-73 | P2 | Biên | Vùng sát mép cuối clip A, clip B liền sau có âm to | Export | Fade không tác động sang clip B. | **Tay** |
| TC-F-051-74 | P2 | Biên | Clip giọng và clip thu âm riêng chồng thời gian, mỗi clip 1 vùng | Export | Mỗi vùng chỉ xử lý clip của nó. | **Tay** |
| TC-F-051-75 | P2 | Biên | Bộ nhớ đầy khi lưu đệm tách giọng (ME-06) | Tạo vùng Chỉ giọng | Vùng dùng Toàn bộ, báo rõ. | **CCĐ** · chờ F-056 |
| TC-F-051-76 | P1 | NFR-05/06 | Thiết bị chế độ máy bay; giám sát mạng (Wireshark/Little Snitch/Charles) | Tạo vùng Chỉ giọng, tách giọng | Chạy được offline; không có kết nối mạng phát sinh. | **CCĐ** · chờ F-056 |
