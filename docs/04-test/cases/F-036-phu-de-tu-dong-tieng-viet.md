# Test case — F-036 Phụ đề tự động tiếng Việt
Đặc tả: `docs/01-requirements/features/F-036-phu-de-tu-dong-tieng-viet.md` (Ready) · Mốc: M3 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu: MA-03 (30 phút giọng Việt có transcript chuẩn), bộ mẫu Q-14 (phụ đề chuẩn gõ tay — chủ dự án cung cấp), MR-01 (PewPew có chửi, ground truth), MR-02 (game + nhạc), file 90 phút; file nhạc dài không lời (kiểm ảo giác). Tính WER bằng script (chuẩn hoá NFC, bỏ dấu câu, giữ dấu thanh).

**Cột "Tự động"** (rà 2026-12-24): **TĐ** = test tự động phủ đủ phần kiểm được bằng máy · **MP** = test phủ một phần, phần còn lại làm tay · **Tay** = phải làm tay · **CCĐ** = chưa cài đặt, chưa chạy được. Các test engine nêu tên đã pass trên bản dựng debug + FFmpeg 2026-12-24 (Windows), trừ `Captions.ThousandsStayFast` lúc trượt lúc đạt (BUG-006); test app đợt này không chạy.

### A. Tạo phụ đề, tiến độ, offline, chất lượng
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-036-01 | P1 | AC 1 | Dự án 3 clip (1 trim 10–40 s) + nhạc nền + nhạc thay thế + clip tắt tiếng | Tạo phụ đề: phạm vi clip đang chọn; rồi toàn bộ dự án; bỏ/thêm clip trước khi chạy | Chỉ xử lý phần đang dùng (phụ đề không có lời nằm ngoài 10–40 s); mặc định bỏ qua nhạc nền, nhạc thay thế, clip tắt tiếng; thêm/bỏ từng clip được. | **MP** · app `captions_ui_test.dart`: "generate, cancel, run again and keep edits"; tick từng clip chưa có |
| TC-F-036-02 | P1 | AC 1, 12 | Clip 10 phút đã nhận dạng ở dự án A; cùng file đổi tên/chuyển thư mục dùng ở dự án B | Tạo phụ đề ở A lần 2 và ở B; bấm giờ | Không nhận dạng lại; có phụ đề ≤ 3 s. | **MP** · engine `AsrTranscribe.BlocksJoinWithoutLosingOrRepeatingWords` (không đo giờ) |
| TC-F-036-03 | P1 | AC 1 | Phạm vi đã có phụ đề, người dùng đã sửa 3 đoạn | Tạo lại; chọn huỷ; lặp chọn thay thế | Hỏi thay thế/huỷ; huỷ giữ nguyên 3 đoạn đã sửa; thay thế mới ghi đè. | **MP** · app `captions_ui_test.dart`: "generate, cancel, run again and keep edits"; engine `Captions.ApplyIsOneUndoStepAndReplaces` |
| TC-F-036-04 | P1 | AC 2 | Clip 10 phút | Chạy; quan sát; huỷ ở 40% | Có %, thời gian còn lại, nút huỷ; huỷ thì dự án không đổi (JSON trùng). | **MP** · app `captions_ui_test.dart`: "generate, cancel, run again and keep edits" |
| TC-F-036-05 | P1 | AC 2 | Âm 10 phút và 90 giây chưa có trong đệm | Chạy, bấm giờ, từng thiết bị | 10 phút: ≤ 3 phút desktop (i5, M1), ≤ 6 phút mobile (S20 FE, iPhone). 90 s: ≤ 20 s desktop, ≤ 45 s mobile. | **Tay** |
| TC-F-036-06 | P2 | AC 2 | Âm 90 phút; 95 phút | Chạy | 90 phút chạy được một lần; ghi hành vi với 95 phút. | **Tay** |
| TC-F-036-07 | P1 | AC 2 / NFR-05 | Cài app mới trên máy **chưa từng có mạng** (chế độ máy bay từ trước khi cài) | Tạo phụ đề | Chạy bình thường, không có bước tải mô hình. | **Tay** |
| TC-F-036-08 | P1 | NFR-06 | Giám sát mạng (Wireshark / Little Snitch / proxy trên mobile) | Tạo phụ đề, sửa, xuất SRT | Không có kết nối gửi âm thanh/văn bản. | **Tay** |
| TC-F-036-09 | P2 | AC 2 | Đang chạy | Phát preview, kéo clip khác; trim clip đang được nhận dạng | Thao tác được; clip bị trim/xoá thì kết quả của nó bị loại, báo cần chạy lại. | **MP** · engine `Captions.ApplySkipsClipsChangedMeanwhile` |
| TC-F-036-10 | P2 | AC 2 | Mobile đang chạy | Chuyển nền 1 phút, quay lại | Tiếp tục hoặc báo cần chạy lại; không crash. | **CCĐ** · iPhone chưa có |
| TC-F-036-11 | P1 | AC 3 | Bộ mẫu talkshow thu âm tốt (MA-03 phần rõ, Q-14) | Tạo phụ đề, tính WER (sai dấu = lỗi) | WER ≤ 15%; văn bản NFC. | **Tay** · chờ Q-14 |
| TC-F-036-12 | P1 | AC 3 | Bộ highlight có nền game/nhạc vừa phải (MR-02, Q-14) | Tính WER | WER ≤ 25%. | **Tay** · chờ Q-14; mới đo 1 clip 34,5 s: 23,4 % |
| TC-F-036-13 | P1 | AC 3 | Bộ mẫu có mốc đầu/cuối lời nói gõ tay | So mép đoạn | Lệch ≤ 200 ms trong ≥ 90% đoạn. | **Tay** · chờ Q-14 |
| TC-F-036-14 | P3 | AC 3 | — | Kiểm dấu câu, viết hoa đầu câu | Có (Should); nếu không, ghi lại. | **Tay** |

### B. Chia đoạn, sửa, style
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-036-15 | P1 | AC 4 | Dự án 16:9 và 9:16 | Tạo phụ đề; kiểm từng đoạn bằng script | 16:9: ≤ 2 dòng, ≤ 42 ký tự/dòng; 9:16: 1 dòng ≤ 20 ký tự; đổi cấu hình 10 và 60 (9 và 61 chặn) áp đúng. | **CCĐ** · chế độ "Theo dòng" chưa có |
| TC-F-036-16 | P1 | AC 4 | Như trên | Script kiểm thời lượng/khoảng cách | Mọi đoạn 0,7–7 s (trừ từ đơn dài); không chồng; khoảng trống < 150 ms không tồn tại; không tách đôi từ; ngắt ưu tiên tại im ≥ 300 ms/dấu câu. | **CCĐ** · chế độ "Theo dòng" chưa có; câu ngắn xem TC-57…60 |
| TC-F-036-17 | P1 | AC 5 | Phụ đề có mốc từ | Sửa chữ; thêm đoạn tại playhead; xoá; tách đoạn tại con trỏ; gộp 2 đoạn; mỗi thao tác undo | Hoạt động; tách theo mốc từ; mỗi thao tác 1 undo (sửa chữ tính khi rời ô). | **MP** · engine `Captions.SplitAndMerge`, `Captions.EditTextKeepsOrEstimatesTimes`; app `captions_ui_test.dart`: "split, merge, times, add, delete" |
| TC-F-036-18 | P1 | AC 5 | — | Kéo mép đoạn; kéo chồng sang đoạn kề | Hút về khung theo fps; không chồng được. | **MP** · engine `Captions.EditTextKeepsOrEstimatesTimes` |
| TC-F-036-19 | P1 | AC 5 | 200 đoạn | Mở danh sách; chọn 1 đoạn; desktop sửa liên tục bằng bàn phím | Playhead nhảy tới và phát từ đầu đoạn; sửa liên tục được. | **MP** · app `captions_ui_test.dart`: "generate, cancel, run again and keep edits"; tự phát câu kế chưa có |
| TC-F-036-20 | P1 | AC 5 | — | Tìm "tam su" bỏ qua dấu → thay "Tâm sự"; tìm phân biệt dấu | Đúng theo tuỳ chọn. | **TĐ** · engine `Captions.FindAndReplace`; app `captions_ui_test.dart`: "find and replace, SRT out and in, clear" |
| TC-F-036-21 | P2 | AC 5 | Đoạn 5 từ | Sửa 1 từ (giữ 5 từ); sửa thành 7 từ | Giữ mốc khi số từ không đổi; 7 từ: mốc ước lượng theo ký tự, có cờ "ước lượng". | **TĐ** · engine `Captions.EditTextKeepsOrEstimatesTimes` |
| TC-F-036-22 | P1 | AC 6 | — | Đổi style track (font, cỡ, màu, viền, bóng, nền); undo | Áp mọi đoạn; 1 undo. | **MP** · engine `Captions.NamesLookAndSaving` |
| TC-F-036-23 | P1 | AC 6 | Dự án 9:16 và 16:9; chữ "Ỷ ỹ Ữ Ặ" | Kiểm vị trí mặc định, export | Căn giữa ngang; đáy chữ cách đáy 15% (9:16) / 8% (16:9) chiều cao (±2 px); dấu trên/dưới không bị cắt; kéo được. | **MP** · engine `TextRender.CaptionStaysInsideAFilledCanvas`; kéo vị trí chưa có |
| TC-F-036-24 | P3 | AC 6 | — | Lưu style thành preset, dùng ở dự án khác | Có (Should). | **Tay** |

### C. Che từ tục "piu" (xem `test-plan.md` mục 8.3)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-036-25 | P1 | AC 7 | App mới cài | Kiểm cài đặt | Che từ tục mặc định bật; tắt được. | **Tay** |
| TC-F-036-26 | P1 | AC 7 | Từ "đéo" mốc 1,00–1,30 s; vùng từ cấm 1,10–1,40 s (≥ 50%); vùng thứ hai 1,20–1,50 s trên từ khác 1,00–1,30 (33%) | Xem phụ đề | Trường hợp ≥ 50%: che; 33%: không che. | **Tay** |
| TC-F-036-27 | P1 | AC 7 | — | Thêm/xoá/kéo mép vùng F-051 (F-054); bấm giờ cập nhật phụ đề | Phụ đề cập nhật ≤ 1 s, không chạy lại nhận dạng. | **MP** · engine `Mutes.CaptionsShowPiu` |
| TC-F-036-28 | P1 | AC 7 | Từ khớp F-052 nhưng chưa có vùng | Xem trình sửa; bấm "che và tắt tiếng chỗ này"; undo | Từ có nhãn "cần xem", không tự che; thao tác tạo vùng F-051 + che chữ; 1 undo hoàn tác cả hai. | **Tay** |
| TC-F-036-29 | P1 | AC 7 | "địt mẹ mày, nói gì vậy" có vùng 3 âm tiết | Xem preview, export, SRT | "piu piu piu, nói gì vậy". | **MP** · engine `Mutes.CaptionsShowPiu` (SRT, dữ liệu; hình làm tay) |
| TC-F-036-30 | P1 | AC 7 | Từ tục đầu câu "Đéo hiểu" | Xem | "Piu hiểu". | **TĐ** · engine `Mutes.CaptionsShowPiu` |
| TC-F-036-31 | P1 | AC 7 | — | Đổi chữ thay thế thành "***"; thử "", 21 ký tự, "p u" | "*** *** ***"; rỗng, 21 ký tự, có khoảng trắng bị chặn. | **CCĐ** · chưa đổi được chữ thay thế |
| TC-F-036-32 | P1 | AC 7 | — | Bỏ che 1 từ; che thủ công 1 từ; undo mỗi thao tác | Mỗi thao tác 1 undo; che thủ công không tạo vùng tắt tiếng (âm vẫn nguyên). | **CCĐ** · chưa che/bỏ che từng từ |
| TC-F-036-33 | P1 | AC 7 | Phụ đề đã che | Xuất SRT mặc định; xuất với "xuất bản chưa che"; export video; mở lại dự án và bỏ che | Mặc định SRT và video đều đã che; tuỳ chọn cho bản chưa che; văn bản gốc vẫn còn để bỏ che. | **MP** · engine `Mutes.CaptionsShowPiu` |
| TC-F-036-34 | P1 | AC 7 | MR-01 bản 10 phút | F-053 quét, áp dụng 25 vùng; mở phụ đề | 25 chỗ hiện chữ thay thế; số "piu" mỗi chỗ = số âm tiết. | **Tay** |
| TC-F-036-35 | P1 | AC 7 / F-051 4c | Dự án gắn creator preset Tắt hẳn | Áp vùng, xem phụ đề | Chữ vẫn che "piu". | **MP** · engine `Mutes.CaptionsShowPiu` (vùng tắt hẳn vẫn che chữ); preset creator chưa có |
| TC-F-036-36 | P1 | F-051 quy tắc | Clip 1,5 s âm lượng 0,1% chứa từ tục | Xem phụ đề | Từ được che (coi như vùng tắt tiếng tay). | **Tay** |

### D. SRT, hiển thị, đi theo clip, lưu
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-036-37 | P1 | AC 8 | Phụ đề 300 đoạn | Xuất SRT riêng; xuất cùng export video (nếu có tuỳ chọn) | UTF-8; `hh:mm:ss,mmm`; lệch ≤ 1 ms so timeline (so JSON); tên = tên dự án. | **MP** · engine `Captions.SrtRoundTripAndBadLines`; app `captions_ui_test.dart`: "find and replace, SRT out and in, clear" |
| TC-F-036-38 | P1 | AC 8 | SRT UTF-8 có BOM, không BOM, 2000 đoạn; SRT có 3 khối lỗi; SRT Windows-1258; file nhị phân | Nhập | 2000 đoạn ≤ 2 s; khối lỗi bỏ qua + liệt kê số dòng; không UTF-8/nhị phân: báo lỗi, dự án không đổi. | **MP** · engine `Captions.SrtRoundTripAndBadLines`; app `captions_ui_test.dart`: "find and replace, SRT out and in, clear" |
| TC-F-036-39 | P2 | AC 8 | Video tải từ link F-062 có phụ đề kèm | Nhập | Như SRT. | **CCĐ** · chờ F-062 |
| TC-F-036-40 | P1 | AC 9 | MS-01 có phụ đề tổng hợp đặt đúng khung | Phát; export, trích khung tại mép đoạn | Hiện đúng thời gian ≤ 1 khung; export khớp preview (≤ 2 px, ≤ 1 khung). | **MP** · engine `ExportTest.TextLayersReachTheFileFrameExact`, `PreviewTest.TextLayerMatchesCpuRenderAndKaraokeSwitchesOnFrames` |
| TC-F-036-41 | P1 | AC 10 | Phụ đề tự động trên clip | Di chuyển clip; trim ẩn đoạn; trim cắt một phần; xoá + undo; 2x; split giữa đoạn | Đi theo; ẩn không mất; rút ngắn; xoá theo và khôi phục; co giãn; chia theo mốc từ. | **MP** · engine `Captions.FollowTheirClip`; 2x chờ F-009 |
| TC-F-036-42 | P2 | AC 10 | Đoạn tạo tay và đoạn từ SRT | Di chuyển clip | Không đi theo (gắn thời gian timeline). | **MP** · engine `Captions.ManualOnesStayAtTheirTime` |
| TC-F-036-43 | P1 | AC 11 | — | Đóng/mở lại | Phụ đề, văn bản gốc, mốc từ, trạng thái che khôi phục đầy đủ. | **TĐ** · engine `Captions.NamesLookAndSaving` |

### E. Bộ đệm, ảo giác, từ điển tên riêng
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-036-44 | P1 | AC 12 | Đã nhận dạng file X | Sửa nội dung X (cắt 1 s bằng ffmpeg, cùng tên); tạo phụ đề | Nhận dạng lại (không dùng kết quả cũ). | **Tay** |
| TC-F-036-45 | P2 | AC 12 | Đệm có kết quả của mô hình v1 | Cập nhật app có mô hình v2 | Kết quả cũ không dùng. | **MP** · engine `AsrTranscribe.DamagedStoreIsIgnored` |
| TC-F-036-46 | P1 | AC 12 | Dự án B đã sửa phụ đề | Dự án A tạo lại phụ đề cùng nguồn | Phụ đề đã sửa ở B không đổi. | **Tay** |
| TC-F-036-47 | P1 | AC 12 | — | Xoá toàn bộ đệm (có xác nhận); mở dự án có phụ đề | Phụ đề + mốc từ đầy đủ. | **MP** · app `captions_ffi_test.dart`: "real engine" (xoá đệm; cần có mô hình) |
| TC-F-036-48 | P2 | AC 12 | Giới hạn đệm 100 MB | Nhận dạng nhiều nguồn vượt 100 MB | Hiển thị dung lượng; tự xoá kết quả lâu không dùng nhất; giới hạn chỉnh 100 MB–10 GB. | **Tay** |
| TC-F-036-49 | P2 | AC 12 | — | Xuất gói dự án F-073; kiểm nội dung gói | Không có bộ đệm trong gói. | **Tay** |
| TC-F-036-50 | P1 | AC 13 | File nhạc không lời 20 phút + đoạn im 5 phút | Tạo phụ đề | Không có đoạn "Hãy subscribe…", "Cảm ơn các bạn đã theo dõi"…; ghi tín hiệu "có thể là nhạc". | **MP** · engine `AsrWords.FalsePhrasesAreDropped` |
| TC-F-036-51 | P1 | AC 13 | Âm 90 phút có đoạn nhạc dài | Script tìm lặp | Không có ≥ 3 đoạn liên tiếp trùng nguyên văn trải > 20 s. | **MP** · engine `AsrWords.LoopsAreCutButShortRepeatsStay` |
| TC-F-036-52 | P2 | AC 13 | — | Sửa danh sách câu ảo giác (thêm, xoá, 100 mục, 101 mục); tắt lọc 1 lần chạy | 0–100 mục; tắt lọc thì câu đó xuất hiện. | **CCĐ** · chưa sửa được danh sách trong app |
| TC-F-036-53 | P1 | AC 14 | Từ điển mẫu PewPew/Pewnoy/POPO/Andipew; âm nói "Piu Noi", "Adipu", "pewpew" | Tạo phụ đề | Thành "Pewnoy", "Andipew", "PewPew". | **TĐ** · engine `AsrWords.NamesAreFixed` |
| TC-F-036-54 | P1 | AC 14 | Vùng tục tạo "piu piu" ngay cạnh "Noi" | Xem phụ đề | "piu" không bị sửa thành "Pewnoy" (sửa tên chạy trước che). | **TĐ** · engine `AsrWords.NamesAreFixed` |
| TC-F-036-55 | P2 | AC 14 | — | Hoàn tác 1 chỗ sửa tên; sửa từ điển + "áp lại từ điển" trên 3000 đoạn | Undo 1 chỗ; áp lại ≤ 2 s. | **MP** · engine `Captions.NamesLookAndSaving` |
| TC-F-036-56 | P2 | AC 14 | — | Thêm mục: dạng đúng 40/41 ký tự; 10/11 dạng nhầm; dạng nhầm 6 âm tiết; 200 mục | Giới hạn đúng; ≥ 200 mục. | **CCĐ** · chưa sửa được từ điển trong app |

### Thêm 2026-12-24
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-036-57 | P1 | AC 4a | Lời "hôm nay anh em mình chơi game nhé" liền mạch; 4, 5, 7 từ; "à" đứng riêng | Tạo phụ đề tối đa 3 từ | 3+3+2; 2+2; 3+2; 3+2+2; câu 1 từ. | **TĐ** · engine `CaptionSplit.BalancedPhrases` ("à" xem TC-58) |
| TC-F-036-58 | P1 | AC 4a | Khoảng lặng 1,2 s; khoảng 100 ms | Tạo phụ đề; xem, xuất | Trong 1,2 s không có chữ; khoảng 100 ms được nối liền. | **MP** · engine `CaptionSplit.PausesBreakAndShortGapsClose` |
| TC-F-036-59 | P1 | AC 4a | Đã tạo 3 từ/câu, sửa tay 1 câu | Đổi còn 2 từ/câu; undo | Câu tự động chia lại ≤ 2 từ; hỏi về câu sửa tay; 1 undo. | **Tay** |
| TC-F-036-60 | P1 | AC 4a | Câu 3 từ rộng > 972 px; một từ rộng > 972 px | Tạo phụ đề với Texturina 700; đổi font rộng hơn | Câu được chia, không xuống dòng, không co; từ quá rộng giữ nguyên và gắn cờ. | **MP** · engine `CaptionSplit.TooWidePhrasesAreSplit` |
| TC-F-036-61 | P1 | AC 6a | Câu có mốc từ biết trước | Phát, xuất; đọc màu tại giữa từng từ; tắt karaoke | Đúng một từ vàng #FAFF0B (ΔE ≤ 3), đổi màu lệch ≤ 1 khung; tắt thì mọi chữ trắng. | **MP** · engine `TextKaraoke.ActiveWordSwitchesExactlyAtSpanBoundaries`, `PreviewTest.TextLayerMatchesCpuRenderAndKaraokeSwitchesOnFrames`, `ExportTest.TextLayersReachTheFileFrameExact` |
| TC-F-036-62 | P1 | AC 2a | Âm dài nhiều khối | Huỷ giữa chừng, chạy lại; tắt hẳn app giữa chừng, chạy lại | Làm lại ≤ 1 khối. | **MP** · engine `AsrTranscribe.CancelledRunContinuesAtTheLastBlock` |
| TC-F-036-63 | P1 | AC 2a | Từ nằm sát mép khối | So chữ quanh mép với lượt liền mạch | Không lặp, không mất từ. | **MP** · engine `AsrTranscribe.BlocksJoinWithoutLosingOrRepeatingWords` (âm giả; âm thật làm tay) |
| TC-F-036-64 | P1 | Lỗi | Bản cài thiếu mô hình | Mở hộp thoại tạo phụ đề | Nói rõ lý do, nút tạo vô hiệu. | **TĐ** · app `captions_ui_test.dart`: "no model: told why, nothing starts"; engine `AsrBundle.MissingBundleHasAReason` |
| TC-F-036-65 | P1 | F-074 | Clip con chưa có phụ đề | Autocut highlight; chạy lần 2 | Có phụ đề trong khoảng, gợi ý câu hỏi làm tiêu đề; lần 2 không tạo lại. | **TĐ** · app `captions_ui_test.dart`: "Autocut: captions, and the question as title" |
| TC-F-036-66 | P2 | F-075 | Kênh điều khiển bật | Tạo phụ đề và lấy SRT qua AI | Chạy nền, 1 bước undo; clip không có → lỗi rõ. | **TĐ** · app `ai_control_test.dart`: "captions: in the background, one undo step, SRT" |
| TC-F-036-67 | P2 | Hiệu năng | 3000 câu phụ đề | Xoá 1 clip trước đó | Bản phát hành ≤ 300 ms; mọi câu dời đúng. | **MP** · engine `Captions.ThousandsStayFast` (bản debug, hay trượt — BUG-006) |
| TC-F-036-68 | P2 | Tình trạng cài đặt | Phụ đề tự động; trim cắt hết phần tiếng của câu | Trim, kéo lại; undo | Hiện tại: câu bị xoá (khác AC 10), undo hoặc tạo lại thì có lại; không mất câu ngoài phần cắt. | **Tay** |
