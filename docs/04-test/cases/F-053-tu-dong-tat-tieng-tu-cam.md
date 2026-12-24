# Test case — F-053 Tự động tắt tiếng từ cấm
Đặc tả: `docs/01-requirements/features/F-053-tu-dong-tat-tieng-tu-cam.md` (Ready) · Mốc: M3 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu: **bộ mẫu Q-14** (vùng chủ dự án tắt tay — chuẩn biên), MR-01 bản 10 phút (ground truth mốc âm tiết tục), clip "đoạn chửi" buổi 11272026 (64 từ tục — mốc so sánh 55%), MR-02 (nền game/nhạc), clip 90 s. Cách đo âm/"piu": `test-plan.md` mục 7.7, 8. Công cụ đo biên: script RMS 10 ms (dùng chung với F-054).

**Cột "Tự động"** (rà 2026-12-24): **TĐ** = test tự động phủ đủ phần kiểm được bằng máy · **MP** = test phủ một phần, phần còn lại làm tay · **Tay** = phải làm tay · **CCĐ** = chưa cài đặt, chưa chạy được. Các test engine nêu tên đã pass trên bản dựng debug + FFmpeg 2026-12-24 (Windows); test app chỉ đối chiếu nội dung, đợt này không chạy.

### A. Phạm vi, tiến độ, dùng lại kết quả
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-053-01 | P1 | AC 1 | Có/không có clip đang chọn | Mở quét | Chọn được clip đang chọn/toàn dự án; mặc định đúng. | **Tay** |
| TC-F-053-02 | P1 | AC 1 | Clip dùng 60 s từ nguồn 3 giờ | Quét; đo thời gian, kiểm log engine | Chỉ xử lý 60 s (+ ≤ 2 s đệm mỗi bên); thời gian tương ứng 60 s, không phải 3 giờ. | **MP** · engine `AsrTranscribe.BlocksJoinWithoutLosingOrRepeatingWords` |
| TC-F-053-03 | P1 | AC 1 | Nhạc nền, clip tắt tiếng cả clip | Quét toàn dự án; thêm/bỏ clip | Mặc định bỏ qua 2 loại đó; thêm/bỏ được. | **Tay** |
| TC-F-053-04 | P2 | AC 1 | Danh sách từ cấm tắt hết | Quét | Không quét, báo và dẫn tới F-052. | **Tay** |
| TC-F-053-05 | P1 | AC 2 | Clip 10 phút | Quét; huỷ ở 50% | Có %, thời gian còn lại, nút huỷ; huỷ không tạo đề xuất, dự án không đổi. | **Tay** |
| TC-F-053-06 | P1 | AC 2 | Âm 10 phút, 90 s (chưa có trong đệm) | Quét, bấm giờ trên từng máy | 10 phút: ≤ 3 phút desktop, ≤ 6 phút mobile. 90 s: ≤ 20 s desktop, ≤ 45 s mobile. | **Tay** |
| TC-F-053-07 | P2 | AC 2 | Đang quét | Thao tác timeline; trim clip đang quét | Thao tác được; kết quả clip bị trim bị loại, báo quét lại. | **Tay** |
| TC-F-053-08 | P2 | AC 2 | Mobile đang quét | Chuyển nền, quay lại | Tiếp tục hoặc báo chạy lại; không crash, không kết quả sai. | **CCĐ** · iPhone chưa có |
| TC-F-053-09 | P1 | AC 3 | Dự án 10 phút đã quét (hoặc đã tạo phụ đề F-036) | Quét lại; sửa danh sách rồi "so khớp lại"; bấm giờ | Không nhận dạng lại; ≤ 3 s; kết quả theo danh sách mới. | **MP** · engine `AsrTranscribe.BlocksJoinWithoutLosingOrRepeatingWords` (không đo giờ) |
| TC-F-053-10 | P1 | AC 3 | Dự án đã quét | Split/trim/di chuyển/2x clip; đóng mở dự án | Kết quả đi theo clip; lưu cùng dự án. | **Tay** |

### B. Duyệt
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-053-11 | P1 | AC 4 | Kết quả có ≥ 20 chỗ | Xem danh sách | Mỗi chỗ có thời điểm (mm:ss:ff / h:mm:ss:ff), văn bản nghe được, mục (kèm "biến thể → mục"), ngữ cảnh 3 từ mỗi bên, clip/track, trạng thái. | **MP** · app `profanity_ui_test.dart`: "scan, review, mute in one step, undo" |
| TC-F-053-12 | P1 | AC 4 | Chỗ khớp mục có cờ; độ tin cậy thấp; mục không cờ tin cậy cao | Xem trạng thái | Chỉ mục không cờ + tin cậy ≥ ngưỡng chọn sẵn; còn lại "cần xem". Ghi ngưỡng Dev chọn. | **MP** · app `profanity_ui_test.dart`: "scan, review, mute in one step, undo"; ngưỡng tin cậy chưa có |
| TC-F-053-13 | P1 | AC 4 | — | Lọc tất cả/đã chọn/cần xem; chọn tất cả/bỏ tất cả/chọn tất cả cùng một mục | Đúng. | **Tay** |
| TC-F-053-14 | P1 | AC 4 | — | Chạm một mục; nghe dạng đã xử lý | Playhead nhảy tới, timeline cuộn tới; phát 1,0 s trước → 1,0 s sau bản gốc; nghe được dạng xử lý theo kiểu mặc định (hoặc preset creator). | **Tay** |
| TC-F-053-15 | P1 | AC 4 | Desktop | Duyệt hết danh sách chỉ bằng bàn phím | Lên/xuống, chọn/bỏ, nghe được bằng phím. | **Tay** |
| TC-F-053-16 | P1 | AC 5 | Có đề xuất + vùng đã áp dụng | Xem timeline; chạm đánh dấu trên timeline; kéo mép đề xuất | 3 trạng thái phân biệt rõ; đồng bộ 2 chiều với danh sách; kéo mép ≤ 10 ms. | **Tay** |

### C. Áp dụng
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-053-17 | P1 | AC 6 | 25 chỗ chọn; dự án không gắn creator | Áp dụng; undo; redo | 25 vùng nguồn "tự động", nhãn = mục, kiểu "piu", phạm vi Chỉ giọng; 1 bước undo. | **MP** · app `profanity_ui_test.dart`: "scan, review, mute in one step, undo" |
| TC-F-053-18 | P1 | AC 6 | Dự án gắn creator A preset Tắt hẳn | Xem bước duyệt; áp dụng; export | Hiển thị "Tắt hẳn — theo creator A" trước khi áp; nghe thử theo Tắt hẳn; vùng Tắt hẳn (≤ −90 dBFS phần giọng). | **CCĐ** · preset theo creator chưa có |
| TC-F-053-19 | P1 | AC 6 | Chỗ khớp "địt mẹ mày" | Áp dụng, export | 1 vùng N = 3; nghe "piu piu piu" (đếm theo test-plan 8.2), tiếng i tại mốc âm tiết i nếu có. | **MP** · engine `BadWords.DefaultListFollowsTheTeamsRules`, `MuteSound.PiuPerSyllableAtItsLevelWhateverTheBlockSize` |
| TC-F-053-20 | P1 | AC 6 | Phạm vi Chỉ giọng | Áp dụng 25 vùng | Không phải chờ tách xong; vùng hiện "đang tách giọng". | **CCĐ** · chờ F-056 |
| TC-F-053-21 | P1 | AC 6 | Bỏ chọn 3 chỗ | Áp dụng; quét lại | 3 chỗ không tạo vùng; lần quét sau không tự chọn lại ("đã bỏ qua"). | **TĐ** · app `profanity_ui_test.dart`: "a word left out or unmuted is not proposed again" |
| TC-F-053-22 | P1 | AC 6 | Đã có vùng F-054 chồng 1 chỗ khớp | Áp dụng | Không tạo vùng trùng (gộp theo F-051); danh sách ghi "đã có vùng". | **MP** · app `profanity_ui_test.dart`: "scan, review, mute in one step, undo" |
| TC-F-053-23 | P1 | AC 6 | — | Chọn kiểu Giảm, âm "còi", phạm vi Toàn bộ cho đợt áp dụng | Vùng theo lựa chọn riêng (ưu tiên hơn preset). | **MP** · app `profanity_ui_test.dart`: "scan, review, mute in one step, undo" |
| TC-F-053-24 | P2 | AC 6 | Đã áp dụng | Mở lại kết quả duyệt | Còn, đánh dấu đã áp dụng/bỏ qua. | **Tay** |

### D. Biên vùng sát âm tiết (mục 7) — đo trên Q-14
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-053-25 | P1 | AC 7 | Chỗ khớp 1 âm tiết, cụm 2–3 âm tiết | Áp dụng, kiểm vùng | 1 âm tiết: 0,15–0,45 s; cụm: 1 khối liền từ đầu bướu đầu tới cuối bướu cuối. | **MP** · engine `Syllables.TightenKeepsOffTheNextWord` |
| TC-F-053-26 | P1 | AC 7 | Bộ Q-14 | Nghe toàn bộ vùng đã áp dụng (2 người nghe, test-plan 8.4) | ≥ 95% không còn nghe từ tục. | **Tay** · chờ Q-14 |
| TC-F-053-27 | P1 | AC 7 | Bộ Q-14 | So mép với vùng tay chủ dự án | Mỗi mép ±100 ms trong ≥ 90%. | **Tay** · chờ Q-14 |
| TC-F-053-28 | P1 | AC 7 | Ground truth bướu âm tiết kề | Đo phần chồng sang âm tiết không tục | ≤ 50 ms trong ≥ 90%. | **Tay** · chờ Q-14 |
| TC-F-053-29 | P1 | AC 7 | — | Kiểm độ dài vùng 1 âm tiết | Không quá 0,5 s trừ từ bị kéo dài (hét) — vùng bao trọn bướu. | **MP** · engine `Syllables.TightenKeepsOffTheNextWord` |
| TC-F-053-30 | P2 | AC 7 | — | Đệm 0, 200, 210, 15 ms | 0–200 bước 10 nhận; ngoài/lệch bước chặn; vùng đổi theo. | **Tay** |
| TC-F-053-31 | P2 | AC 7 | Từ "đéo", "địt", "đụ" (đóng hơi trước nguyên âm); từ "mẹ", "fuck" | Áp dụng; đo mép đầu so bướu nguyên âm | Từ "đ"/"d": cửa sổ dịch muộn 0,1 s (mép đầu không quá sớm vào đoạn im); từ khác không dịch. Cấu hình 0–0,3 s hoạt động. | **MP** · engine `Syllables.TightenKeepsOffTheNextWord` |
| TC-F-053-32 | P2 | AC 7 | Không có điểm trũng ≥ 3 dB | Áp dụng | Dùng mốc từ + đệm, mỗi âm tiết ≤ 0,35 s trước đệm. | **TĐ** · engine `Syllables.TightenKeepsOffTheNextWord` |
| TC-F-053-33 | P2 | AC 7 | Nhận dạng lặp "mẹ mẹ mẹ" cùng mốc | Áp dụng | 1 vùng, không lỗi. | **Tay** |

### E. Độ chính xác, quét kỹ, đoạn chửi nhiều, tự học
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-053-34 | P1 | AC 8 | Q-14 phần **không** phải đoạn chửi nhiều | Quét thường, tính recall/precision chỗ chọn sẵn | Recall ≥ 85%; precision chọn sẵn ≥ 90%. | **Tay** · chờ Q-14 |
| TC-F-053-35 | P1 | AC 8 | Clip đoạn chửi buổi 11272026 (64 từ) | Quét thường + quét kỹ | Recall ≥ 55% (≥ 35/64) **và** chỗ thừa ≤ 7. Chỉ tiêu không thương lượng. | **Tay** · chờ Q-14 |
| TC-F-053-36 | P1 | AC 9 | Máy cài mới chưa từng có mạng; giám sát mạng | Quét | Chạy, không tải mô hình; kết quả giống khi có mạng; không gửi dữ liệu. | **Tay** |
| TC-F-053-37 | P1 | AC 10 | 5 vùng áp dụng + 3 đề xuất "đã chọn" chưa áp dụng | Export; bỏ qua nhắc | Có nhắc; file chỉ có tác dụng của 5 vùng. | **Tay** |
| TC-F-053-38 | P1 | AC 11 | Mục "học được" (văn bản) | Quét | Khớp như mục thường. | **CCĐ** · chờ F-065 |
| TC-F-053-39 | P2 | AC 11 | Mục có mẫu phát âm (F-065); clip có từ phát âm giống nhưng nhận dạng ra chữ khác | Quét | Chỗ khớp nhãn "khớp theo phát âm (học được)", trạng thái cần xem; trùng vị trí với khớp văn bản thì gộp (hiện theo văn bản); lọc được văn bản/phát âm. | **CCĐ** · chờ F-065 |
| TC-F-053-40 | P1 | AC 12 | Clip 90 s đoạn chửi | Quét kỹ; bấm giờ; so với quét thường | ≤ 30 s desktop, ≤ 60 s mobile; hợp nhất: chỗ chung (< 1 s hoặc chồng) gộp một; nhãn "chỉ lượt thường — kiểm tra"/"quét kỹ" đúng; recall (thường + kỹ) > recall thường. | **MP** · engine `BadWords.SecondPassAddsWhatTheFirstMissed`; nhãn "chỉ lượt thường" chưa có |
| TC-F-053-41 | P1 | AC 12 | Đã có phụ đề F-036 | Quét kỹ; xem phụ đề | Phụ đề không bị ghi đè bởi văn bản quét kỹ. | **Tay** |
| TC-F-053-42 | P1 | AC 13 | Clip có 5 chỗ khớp; clip 4 chỗ trong 30 s; clip 2 chỗ/30 s | Quét | 2 clip đầu đánh dấu "đoạn chửi nhiều — cần nghe lại" (timeline + duyệt); clip 3 không. Đổi cấu hình 2/20 (1/21 chặn) áp đúng. | **MP** · engine `BadWords.SwearingRangesSelectTheMisheardOne` |
| TC-F-053-43 | P1 | AC 13 | Clip đoạn chửi nhiều | Xem kết quả | Có bộ lọc + câu nhắc đúng; "mẹ mình" chọn sẵn; đề xuất quét kỹ một thao tác; liệt kê **mọi** "mẹ"/"má" kèm ngữ cảnh; sau áp dụng có tổng kết (số vùng, clip đoạn chửi, số cần xem chưa xử lý). | **MP** · engine `BadWords.SwearingRangesSelectTheMisheardOne` |
| TC-F-053-44 | P3 | AC 14 | Vùng mép hẹp cố ý để lọt từ | "Kiểm tra vùng" | Vùng lọt bị đánh dấu "có thể còn nghe thấy"; câu ảo giác trên đoạn im không tính. | **Tay** |
| TC-F-053-45 | P1 | Kịch bản PRD 9.2 | Clip 60 s highlight từ MR-01 | Quét → duyệt → áp dụng → tắt tay 2 từ sót (F-054) → export | Từ tục nghe "piu piu", phụ đề "piu", nhạc/tiếng game còn (test-plan 8.1); ghi thời gian thao tác. | **Tay** |

### Thêm 2026-12-24
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-053-46 | P1 | AC 6 | Vùng do quét tạo | Xoá vùng; quét lại; che lại rồi quét lần nữa | Lần đầu: hiện "lần trước đã bỏ qua", không chọn sẵn; sau khi che lại thì hết nhớ. | **TĐ** · app `profanity_ui_test.dart`: "a word left out or unmuted is not proposed again" |
| TC-F-053-47 | P2 | Tình trạng cài đặt | Bỏ qua 1 chỗ ở dự án A; dự án B cùng file | Quét ở B; đóng mở app rồi quét | Vẫn nhớ theo file media, trên cùng máy. | **Tay** |
| TC-F-053-48 | P2 | F-075 | Kênh điều khiển bật | Quét, xem trạng thái, áp dụng qua AI | Mỗi lần áp dụng 1 bước undo; chỗ đã che không còn trong danh sách. | **TĐ** · app `ai_control_test.dart`: "swear words: scan, status, mute, one undo step" |
