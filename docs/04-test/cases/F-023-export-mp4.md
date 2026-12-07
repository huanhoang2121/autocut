# Test case — F-023 Export MP4
Đặc tả: `docs/01-requirements/features/F-023-export-mp4.md` (Ready, bản có mục 8a sửa lần 2 — 2026-12-05) · Mốc: M1 (mục 8a: **M3**, cùng F-074) · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Mọi file export kiểm theo `test-plan.md` mục 7 (ffprobe thông số, CFR, thời lượng, đồng bộ). "Nhanh" = bộ mã hoá phần cứng (`encoder: system`); "CLC" = Chất lượng cao (x264).

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-023-01 | P1 | AC 1 | Dự án có clip, fps dự án 30 | Mở export | Có: 720p/1080p/2K/4K (mặc định 1080p); 24/25/30/50/60 (mặc định = fps dự án); Thấp/Khuyến nghị/Cao (mặc định Khuyến nghị); bộ mã hoá Nhanh/CLC (mặc định Nhanh). |
| TC-F-023-02 | P1 | AC 1 | Dự án fps 25 | Mở export | Fps mặc định = 25. |
| TC-F-023-03 | P1 | AC 1 bảng | 4 tỉ lệ × 4 độ phân giải (16 tổ hợp), MS-01/MS-02 dài 10 s | Export từng tổ hợp (Nhanh, 30fps), ffprobe | Kích thước đúng bảng (ví dụ 4:5 2K = 1440×1800; 9:16 4K = 2160×3840). Tổ hợp thiết bị không hỗ trợ: xem TC-05. |
| TC-F-023-04 | P1 | AC 1 | 5 dự án mẫu khác nhau | Ghi dung lượng ước tính, export, so dung lượng thật | Lệch trong ±30% ở cả 3 mức chất lượng. |
| TC-F-023-05 | P1 | AC 1 / AC 9 | S20 FE và i5: chọn 4K60 (Nhanh) | Xem lựa chọn | Nếu thiết bị không mã hoá được: lựa chọn vô hiệu kèm lý do + gợi ý chuyển CLC nếu CLC làm được. Ghi bảng khả năng từng máy. |
| TC-F-023-06 | P1 | AC 2 | Dự án 9:16 MS-02 60 s, nhạc, text | Export 1080×1920 30fps (Nhanh), ffprobe theo test-plan 7.1–7.4 | MP4; H.264; yuv420p; AAC 48 kHz stereo; 1080×1920; `r_frame_rate = avg_frame_rate = 30/1`; CFR; thời lượng ±1 khung; lệch hình–tiếng ≤ 1 khung ở giây đầu và giây cuối. |
| TC-F-023-07 | P1 | AC 2 | File TC-06 | Mở trên trình phát mặc định Windows, macOS (QuickTime), iOS (Ảnh), Android (Thư viện) | Phát được, có tiếng, tua được, đúng hướng trên cả 4. |
| TC-F-023-08 | P1 | AC 2 | Nguồn VFR (MS-04) và nguồn 25fps trong dự án 30fps | Export 30fps | Đầu ra vẫn CFR 30fps; đồng bộ ≤ 1 khung. |
| TC-F-023-09 | P1 | AC 3 | Dự án 10 phút | Export; ghi lại thời điểm cập nhật % và ETA | % cập nhật ≥ 1 lần/giây; ETA hiện sau 5%; ETA không hiện trước 5%. |
| TC-F-023-10 | P1 | AC 3 | Export xong | Thử từng nút | Báo thành công; mở/xem file; mở thư mục chứa (desktop); chia sẻ qua hệ điều hành; quay lại dựng. |
| TC-F-023-11 | P1 | AC 4 | Export 10 phút đang ở ~50% | Huỷ → xác nhận; bấm giờ; kiểm thư mục đích/thư viện ảnh/thư mục tạm | Dừng ≤ 2 s; không còn file dở (kể cả file tạm); dự án không đổi (JSON trùng trước khi export). Lặp với CLC. |
| TC-F-023-12 | P2 | AC 4 | Đang export | Bấm huỷ → không xác nhận | Export tiếp tục bình thường; file cuối đạt TC-06. |
| TC-F-023-13 | P1 | AC 5 | iOS, Android | Export | File nằm trong thư viện ảnh/video (ghi album nào — Q-F023-4). |
| TC-F-023-14 | P1 | AC 5 | Desktop | 1) Export lần 1 chọn thư mục X. 2) Export lần 2. | Lần 2 mặc định thư mục X; tên mặc định = tên dự án + thời điểm xuất. |
| TC-F-023-15 | P1 | AC 5 | Desktop, trong X đã có file trùng tên | Export cùng tên | Hỏi xác nhận; không xác nhận thì không ghi đè (SHA-256 file cũ không đổi). |
| TC-F-023-16 | P1 | AC 5 | Dự án tên `Tâm sự đêm khuya – Phần 1 😂` | Export 4 nền tảng | Tên file đúng dấu (NFC) trên đĩa/thư viện; mở được. |
| TC-F-023-17 | P1 | AC 6 | Dự án 60 s 1080p30: 1 track video + text + nhạc | Export Nhanh, bấm giờ (3 lần) | ≤ 60 s trên từng thiết bị (nghiệm thu theo i5-1135G7 và S20 FE). |
| TC-F-023-18 | P1 | AC 6 | Dự án 10 phút 1080p30 | Export Nhanh | ≤ 10 phút trên từng thiết bị. |
| TC-F-023-19 | P2 | AC 7 | Nguồn 4K cảnh tĩnh (MR-10 đoạn tĩnh) | Export 4K Khuyến nghị; xem 100% + VMAF | Không thấy vệt khối bằng mắt; ghi điểm VMAF (tham khảo). |
| TC-F-023-20 | P1 | AC 7 | Dự án 30fps (MS-01) | Export 60fps; export 24fps; đọc số khung từng khung xuất | 60fps: mỗi khung nguồn lặp đúng 2 lần, không có khung nội suy (không có khung trộn). 24fps: bỏ khung đều (mẫu bỏ 1/5 khung lặp lại đều), không có chỗ khung lặp lại. |
| TC-F-023-21 | P1 | AC 7 | Dự án TC-12 của F-007 | So khung export ↔ preview | Khớp (F-007 AC 6). |
| TC-F-023-22 | P1 | AC 8 (cũ, gạch — chỉ dùng nghiệm thu **M1, M2**) | iOS/Android, export 10 phút | Chuyển app sang nền 30 s, quay lại; lặp với chuyển nền 5 phút; khoá màn hình | Tiếp tục ở nền hoặc tạm dừng rồi tiếp tục; trạng thái hiển thị rõ; file cuối đạt TC-06 (không hỏng); nếu thất bại phải báo rõ và không để file hỏng. **Từ M3 thay bằng TC-46…TC-66** (mục 8a). |
| TC-F-023-23 | P1 | AC 8 | Ổ còn trống < ước tính × 1,5 | Bấm export | Cảnh báo trước khi bắt đầu. |
| TC-F-023-24 | P1 | AC 8 | Ổ còn trống đủ để vượt cảnh báo nhưng hết giữa chừng (ME-06; đổ file rác trong lúc export) | Export | Dừng, xoá file dở, báo lỗi dễ hiểu, cho thử lại; dự án không hỏng. |
| TC-F-023-25 | P1 | AC 8 | Desktop, cài đặt ngủ sau 1 phút | Export 10 phút, không chạm máy | Máy không ngủ trong lúc export; sau export được ngủ lại. |
| TC-F-023-26 | P2 | AC 8 | Gây lỗi: rút USB thư mục đích giữa chừng | Export | Báo lỗi dễ hiểu, cho thử lại; dự án không hỏng; không crash. |
| TC-F-023-27 | P1 | AC 9 | Thiết bị mới cài | Mở export lần đầu; chọn CLC, export; mở export lần sau | Lần đầu mặc định Nhanh; lần sau nhớ CLC. Có mô tả ngắn cho mỗi lựa chọn; chọn CLC hiển thị thời gian ước tính trước khi bắt đầu (so thực tế: ±50%). |
| TC-F-023-28 | P1 | AC 9 | Cùng dự án 1080×1920 30fps | Export Nhanh và CLC, ffprobe | Cả hai đạt toàn bộ TC-06; CLC dùng x264 (`encoder` trong kết quả task / metadata `encoder` của file); phát được trên 4 nền tảng; khớp preview. |
| TC-F-023-29 | P1 | AC 9 | 5 dự án mẫu 1080p | Export Nhanh và CLC ở từng mức chất lượng; so bitrate trung bình | Chênh lệch bitrate trung bình giữa 2 chế độ ở mỗi mức ≤ 10%. |
| TC-F-023-30 | P1 | AC 9 | Ép lỗi encoder phần cứng giữa chừng (Dev cung cấp cờ debug giả lập lỗi, hoặc chạy nhiều export HW song song trên S20 FE) | Export Nhanh | Dừng, xoá file dở, báo lỗi và đề nghị "thử lại bằng Chất lượng cao" (1 thao tác). **Không tự chuyển** sang x264/OpenH264 mà không báo (lưu ý: engine-api §7.2 mặc định `allowFallback: true` — kiểm kỹ). |
| TC-F-023-31 | P1 | AC 9 | ≥ 5 dự án mẫu 1080p (gameplay MR-02, talkshow MR-01, vlog MR-15, MR-10, MS-05) | Export Khuyến nghị ở 2 chế độ; VMAF so bản tham chiếu (test-plan 7.6) trên desktop tham chiếu | CLC ≥ Nhanh trên **mọi** dự án và trung bình cao hơn ≥ 2 điểm VMAF. |
| TC-F-023-32 | P1 | AC 9 | Dự án 60 s 1080p30 (như TC-17) | Export CLC, bấm giờ | ≤ 3 phút desktop (i5), ≤ 5 phút mobile (S20 FE); ghi số của M1/iPhone. |
| TC-F-023-33 | P2 | AC 9 | Dự án 10 phút 1080p30 | Export CLC | ≤ 30 phút desktop, ≤ 50 phút mobile. |
| TC-F-023-34 | P2 | AC 9 | Mobile, CLC 4K60 | Mở export, chọn | Cho phép nhưng cảnh báo thời gian dài trước khi bắt đầu; nếu thiếu bộ nhớ thì vô hiệu kèm lý do. |
| TC-F-023-35 | P1 | AC 9 / NFR-08 | Cùng dự án (gói F-073 khi có; ở M1 sao chép dự án + media) | Export CLC 1080p trên 3 nền tảng chính (+ Android) | Khác biệt không nhận thấy bằng mắt; ghi VMAF chéo giữa các bản (tham khảo ≥ 95). Chế độ Nhanh: ghi lại khác biệt. |
| TC-F-023-36 | P1 | Quy tắc | Export 4K từ dự án đang xem preview giảm độ phân giải | ffprobe | Đúng độ phân giải export, không phụ thuộc preview. |
| TC-F-023-37 | P1 | Quy tắc | — | Kiểm khung hình export | Không có watermark của app ở mọi độ phân giải. |
| TC-F-023-38 | P2 | Quy tắc | Đang export | Thử export dự án thứ hai | Không cho (chỉ 1 export một lúc) — báo rõ. |
| TC-F-023-39 | P1 | Quy tắc | Đang export | Thử chỉnh dự án (kéo clip, đổi text) | Bị chặn, hoặc file export không bị ảnh hưởng (so với export không chỉnh). |
| TC-F-023-40 | P2 | Biên | Dự án thời lượng 0 | Xem nút export | Không khả dụng. |
| TC-F-023-41 | P1 | Biên | MR-03 4 giờ | Export 1080p Nhanh trên desktop (và thử trên mobile) | Hoàn thành không crash; file > 4 GB hợp lệ (ffprobe đọc được, tua cuối file được, thời lượng đúng). Ghi thời gian và RAM đỉnh. |
| TC-F-023-42 | P2 | Biên | Dự án trộn nguồn 24, 25, 29,97, 60fps (MS-03) | Export 30fps | Quy về 30fps CFR; không giật bất thường tại ranh giới clip. |
| TC-F-023-43 | P2 | Giấy phép | Bản build flavor `lgpl` (nếu phát hành) | Mở export | CLC không có hoặc báo rõ "không có trong bản build" (`encoder_not_in_build`). |
| TC-F-023-44 | P3 | Độ bền | — | 20 lần export liên tiếp 60 s, theo dõi RAM | Không crash; RAM trở về mức nền sau mỗi lần (không rò rỉ > 50 MB sau 20 lần). |
| TC-F-023-45 | P2 | Mở (Q-F002-2) | Nguồn HDR MR-08 | Export 1080p | Ghi màu thực tế (bạc/tối?) — dữ liệu cho BA, chưa có AC. |

### Mục 8a — Rời app khi đang xuất (M3; áp dụng cả xuất lô F-074 — case riêng của lô ở TC-F-074-67…73)
Quy ước: **"file liền mạch"** = file xuất cùng dự án, cùng cài đặt, giữ app mở từ đầu đến cuối (làm 2 lần để biết mức khác nhau tự nhiên giữa hai lần xuất không gián đoạn). **"So file"** = quy trình `test-plan.md` mục 7.10 (ffprobe thông số, số khung, OCR số khung MS-01, hash khung đã giải mã, SSIM từng khung, đồng bộ/âm). Dự án chuẩn **DA-8A**: MS-01 (số khung in trên hình + bíp mỗi giây) 3 phút + text + nhạc nền, 1080×1920 30fps, xuất "Nhanh"; lặp các case P1 với "CLC" nếu iPhone có CLC (Q-F023-5).

**iPhone (iOS 15+; nghiệm thu trên iPhone 15 Pro Max — xem rủi ro R2 về iOS 15):**

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-023-46 | P1 | AC 8a Báo trước | iPhone, DA-8A | Bấm xuất | Hiện ghi chú "Giữ app mở trong lúc xuất — rời app sẽ tạm dừng"; **không chặn** export (xuất bắt đầu không cần thêm thao tác ngoài thao tác bình thường). |
| TC-F-023-47 | P1 | AC 8a Tạm dừng an toàn | DA-8A đang xuất ~30% | Lần lượt (mỗi lần một phiên xuất mới): (a) vuốt về màn hình chính; (b) chuyển sang app khác bằng thanh đa nhiệm; (c) bấm nút nguồn khoá màn hình; (d) gọi đến máy (nghe máy 20 s rồi tắt). Đo thời điểm rời app → thời điểm engine báo `paused` (log engine/bộ đếm A8; hoặc quay màn hình + đồng hồ) | Tạm dừng **≤ 2 s** cả 4 tác nhân; không crash; ở nền engine không còn mã hoá (CPU/GPU của app về ≈ 0 trong Instruments); không có file nào trong thư viện ảnh trong lúc tạm dừng (file dở chỉ ở thư mục tạm của app). |
| TC-F-023-48 | P1 | AC 8a Thông báo nhắc | Như TC-47 (a), đã cấp quyền thông báo | Xem thông báo; chạm thông báo | Thông báo HĐH "Đã tạm dừng xuất (x/n xong) — mở app để tiếp tục" kèm **tên dự án**; x/n khớp tiến độ thực (ghi rõ "x/n" của xuất một dự án nghĩa là gì — xem báo cáo BA A1). Chạm → mở app **tại màn tiến độ xuất**. Không có thông báo trùng lặp khi rời–vào nhiều lần (ghi số thông báo còn trong Trung tâm thông báo). |
| TC-F-023-49 | P1 | AC 8a Tự tiếp tục | Đang tạm dừng (từ TC-47 a–d) | Mở lại app (từ biểu tượng, không qua thông báo) | Export **tự chạy tiếp, không cần bấm**; trạng thái chuyển "Đang xuất" ≤ 2 s sau khi app hiện; % không lùi quá phần tương ứng **~10 s video** (dự án 3 phút: lùi ≤ ~5,6%); ghi % trước rời app và % ngay khi tiếp tục. File cuối: **So file** đạt (TC-50). |
| TC-F-023-50 | P1 | AC 8a Kết quả giống liền mạch | DA-8A; 1 file liền mạch + 1 file có **1 lần** tạm dừng ở giây ~70 | So file (test-plan 7.10) | Cùng thông số ffprobe (codec, profile, kích thước, `r_frame_rate = avg_frame_rate`, CFR, sample rate, kênh); `nb_frames` bằng nhau; thời lượng ±1 khung; OCR số khung: dãy **liên tục, không lặp, không thiếu** đặc biệt quanh điểm tiếp tục (±2 s); SSIM từng khung so file liền mạch ≥ 0,98 (min) — không có khung lệch cục bộ ở điểm tiếp tục; đồng bộ hình–tiếng ≤ 1 khung tại đầu, **điểm tiếp tục**, cuối; âm không có click/khoảng lặng ở điểm tiếp tục (đảo pha vs file liền mạch, cửa sổ ±1 s). Đạt toàn bộ TC-06 và mục 7. |
| TC-F-023-51 | P1 | AC 8a Nhiều lần | DA-8A | Tạm dừng–tiếp tục **5 lần**: lúc 1–3%, ~25%, ~50% (khoá màn hình), ngay **< 2 s sau khi vừa tiếp tục**, lúc 98–99% | Mỗi lần đạt TC-47, TC-49; file cuối So file đạt như TC-50 (kiểm quanh cả 5 điểm). Rời app ở 99%: hoặc xong rồi mới dừng (file hoàn chỉnh trong thư viện), hoặc dừng và hoàn tất khi mở lại — **không** có file thiếu đoạn cuối. |
| TC-F-023-52 | P1 | AC 8a Tắt hẳn app — kill giữa đoạn | DA-8A (và bản 10 phút) | (a) Đang **tạm dừng** → vuốt tắt app trong trình chuyển app; (b) đang **chạy** → kill tiến trình (Xcode Stop / build debug có lệnh crash) ở giữa một đoạn mã hoá (~45%); (c) đang tạm dừng → khởi động lại iPhone. Mỗi trường hợp mở lại app | Không tự chạy; hiện "Tiếp tục xuất (x/n xong)" với lựa chọn Tiếp tục / Huỷ. **Tiếp tục** → file cuối So file đạt như TC-50, không lùi quá ~10 s video so với điểm dừng cuối đã lưu (ghi số thực tế). **Huỷ** → không còn file dở ở thư mục tạm/thư viện; dự án không đổi. Thư viện ảnh **không bao giờ** có file hỏng/thiếu (kiểm sau mỗi lần kill bằng cách mở mọi video mới trong album app). |
| TC-F-023-53 | P1 | AC 8a Dự án đã đổi | Như TC-52 (a), trước khi bấm Tiếp tục: mở dự án, đổi text + xoá 1 clip | Bấm "Tiếp tục xuất" | Thông báo ghi rõ đang xuất theo nội dung **lúc bấm xuất**; file = nội dung cũ (So file với file liền mạch xuất **trước** khi sửa: đạt); dự án vẫn giữ thay đổi mới. |
| TC-F-023-54 | P1 | AC 8a Không có quyền thông báo | Cài mới, từ chối quyền thông báo (và lần 2: cấp rồi tắt trong Cài đặt) | Export lần đầu; rời app; mở lại | Lần export đầu app **báo trước** sẽ không có nhắc; tạm dừng + tự tiếp tục vẫn hoạt động y TC-47/49; không crash, không hỏi quyền lặp mỗi lần xuất (ghi hành vi). |
| TC-F-023-55 | P1 | AC 8a Tắt tự khoá | Cài đặt iOS: Tự động khoá 30 giây | Export dự án 3 phút, không chạm máy; rồi sau khi xong / huỷ / tạm dừng (rời app rồi vào lại để thoát màn tiến độ) chờ 60 s không chạm | Trong lúc export màn hình **không** tắt/khoá. Sau xong, huỷ: màn hình tự khoá lại sau ~30 s (trả như cũ). Ghi hành vi lúc đang tạm dừng mà app ở foreground (ví dụ màn "Tiếp tục xuất" chờ bấm). |
| TC-F-023-56 | P1 | AC 8a + AC 9 | Như TC-50, chế độ **CLC** (nếu có trên iOS) | Xuất liền mạch và có 2 lần tạm dừng | So file đạt như TC-50; ghi thêm `framemd5` của luồng nén (x264 cùng cài đặt có thể ra bit trùng — ghi lại, **không** dùng làm tiêu chí). |
| TC-F-023-57 | P2 | AC 8a Không áp dụng tốc độ | Dự án 60 s 1080p30 như TC-17 | Xuất có 1 lần tạm dừng 60 s; đo tổng thời gian app ở foreground khi đang xuất | Thời gian foreground ≤ 60 s (mục 6); không tính 60 s tạm dừng. Ghi thời gian làm lại ở điểm tiếp tục. |
| TC-F-023-58 | P2 | AC 8a + AC 3 | Đang tạm dừng | Mở app rồi bấm Huỷ ngay khi tự tiếp tục; lần 2: huỷ trong màn "Tiếp tục xuất (x/n xong)" | Dừng ≤ 2 s; xoá file dở + file tạm; dự án không đổi. ETA sau tiếp tục hiện lại hợp lý (không âm, không nhảy > 2× giá trị trước khi rời app sau 10 s). |
| TC-F-023-59 | P2 | AC 8a + AC 8 lỗi | Đang tạm dừng | (a) Đổ file rác làm đầy bộ nhớ rồi mở app; (b) xoá video nguồn khỏi thư viện Ảnh rồi mở app | Báo lỗi dễ hiểu (hết bộ nhớ / thiếu file nguồn theo F-001 mục 6), cho thử lại; không file hỏng; dự án không hỏng. |
| TC-F-023-60 | P2 | AC 8a | Đang tạm dừng | Để máy ở nền **≥ 2 giờ** (mở game nặng để iOS thu hồi bộ nhớ của app) rồi mở app | Hoặc tự tiếp tục, hoặc hiện "Tiếp tục xuất (x/n xong)" như TC-52; không mất tiến độ quá ~10 s video; thông báo nhắc vẫn còn hoặc đã được thay đúng. |
| TC-F-023-61 | P3 | AC 8a (mơ hồ) | Đang xuất | Kéo Trung tâm điều khiển / Trung tâm thông báo xuống rồi thả; Siri; hộp thoại hệ thống (pin yếu) | Ghi hành vi (tạm dừng hay chạy tiếp); bắt buộc: không hỏng file, trạng thái rõ. AC chưa nói — báo cáo BA A2. |

**Android (phụ, khi có bản Android; S20 FE):**

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-023-62 | P1 | AC 8a Android tiếp tục | DA-8A (và bản 10 phút) | Bấm xuất; về màn hình chính / mở app khác (YouTube phát video) / khoá màn hình đến khi xong | Export **tiếp tục** không cần mở lại app; hoàn thành; file So file với file liền mạch đạt như TC-50; ghi thời gian so với khi giữ app mở. |
| TC-F-023-63 | P2 | AC 8a thông báo tiến trình | Như TC-62 | Quan sát thông báo; ghi thời điểm cập nhật %; bấm Tạm dừng, rồi Tiếp tục; lần khác bấm Huỷ | Thông báo hiện tên dự án + %, cập nhật ≥ 1 lần/5 s; Tạm dừng/Tiếp tục hoạt động (file cuối So file đạt); Huỷ dừng ≤ 2 s, xoá file dở. |
| TC-F-023-64 | P2 | AC 8a thông báo kết thúc | Xuất ở nền: 1 lần xong, 1 lần ép lỗi (cờ debug lỗi encoder) | Chạm thông báo | "Đã xuất xong" / "Xuất lỗi" kèm tên dự án; chạm mở app tại màn kết quả (mục 3). |
| TC-F-023-65 | P2 | AC 8a quyền | Android 13+: từ chối `POST_NOTIFICATIONS` | Export, rời app | App báo trước; export vẫn chạy ở nền đến xong. |
| TC-F-023-66 | P2 | AC 8a HĐH dừng | Bật tiết kiệm pin tối đa; `adb shell am kill <pkg>` khi app ở nền; giả lập nóng máy nếu được | Export ở nền | Tạm dừng an toàn; thông báo "Xuất tạm dừng — mở app để tiếp tục"; mở app bấm tiếp tục → file So file đạt; không "treo" im lặng (thông báo % đứng yên > 30 s mà không có trạng thái = fail). |

**Desktop:**

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-023-67 | P1 | AC 8a Desktop | DA-8A bản 10 phút, Windows + macOS | Thu nhỏ cửa sổ; chuyển sang app khác toàn màn hình; (macOS) ẩn app Cmd+H và che kín cửa sổ | Export tiếp tục đến xong; file đạt TC-06; thời gian không chậm hơn > 20% so với giữ cửa sổ trước mặt (chú ý App Nap trên macOS — chậm bất thường thì báo bug). |
| TC-F-023-68 | P1 | AC 8a Desktop đóng app | Đang export ~50% | Bấm đóng app (nút X / Cmd+Q / Alt+F4); lần 1 chọn không đồng ý; lần 2 đồng ý | Hỏi xác nhận. Không đồng ý → export tiếp tục, file đạt TC-06. Đồng ý → huỷ như TC-11 (≤ 2 s, không file dở, dự án không đổi), app đóng. |
| TC-F-023-69 | P3 | AC 8a Desktop (Should) | — | Export xong khi app ở sau | Có thông báo hệ thống khi xong (Should — ghi có/không). |

Tự động hoá đề xuất: script `engine/tests/tools/check_export.(py|sh)` nhận file + kỳ vọng (kích thước, fps, thời lượng) và chạy test-plan 7.1–7.4; ctest export ngắn MS-01 → so số khung/bíp. Mục 8a: script `engine/tests/tools/compare_exports.py <liền mạch> <có gián đoạn>` chạy test-plan 7.10; ctest engine (khi Dev có API tạm dừng/tiếp tục export) gọi pause/resume tại khung N ngẫu nhiên × 20 lần trên MS-01 720p và so hash khung đã giải mã với bản liền mạch (encoder phần mềm, cố định số luồng).
