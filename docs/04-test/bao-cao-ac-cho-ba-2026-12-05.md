# Báo cáo cho BA — acceptance criteria mơ hồ / chưa kiểm được

> Ngày: 2026-12-05 · Người viết: Tester · Phạm vi: 27 đặc tả Ready thuộc MVP (M1, M2, M3) đã chuyển thành test case trong `cases/`.
> Mỗi mục ghi: chỗ mơ hồ → ảnh hưởng tới test → đề xuất của Tester (BA/chủ dự án quyết). Case liên quan ghi trong ngoặc.

## 1. Vấn đề chung

| # | Vấn đề | Ảnh hưởng | Đề xuất Tester |
|---|---|---|---|
| C1 | Quyết định 2026-12-05 "Android là phụ" nhưng mọi chỉ tiêu "mobile tham chiếu" vẫn đặt theo **Galaxy S20 FE**; PRD NFR-01 vẫn ghi "phát hành cùng lúc 4 nền tảng"; F-058, F-073 ghi "cả 4 nền tảng". | Không biết fail trên S20 FE có chặn phát hành không; chỉ tiêu mobile có thể quá lỏng với iPhone. | Chốt: (a) chỉ tiêu mobile nghiệm thu đo trên **iPhone 15 Pro Max**, S20 FE chỉ ghi số tham khảo; hoặc (b) giữ S20 FE nhưng ghi rõ "không chặn phát hành". Cập nhật PRD NFR-01. |
| C2 | Nhiều ngưỡng là **"đề xuất BA"** (WER F-036, recall/precision F-053, chất lượng "Chỉ giọng" F-051, F-056, hiệu năng F-073, F-062, VMAF F-023…). | Không dùng làm tiêu chí ra được cho tới khi chốt. | Chốt danh sách ngưỡng trước M2; Tester ghi số đo thật lần đầu để BA hiệu chỉnh. |
| C3 | Cấu hình tối thiểu NFR-01 (Windows 10 RAM 8 GB, macOS 12, iOS 15, Android 9) — đội chưa có thiết bị; iPhone 15 Pro Max không chạy được iOS 15. | NFR-01 không kiểm được. | Cấp máy cũ (iPhone 8–X, máy Windows 8 GB) hoặc ghi rõ "chỉ kiểm trên thiết bị tham chiếu". |
| C4 | Tiêu chí bằng mắt/tai không định lượng: "không vệt khối nhìn thấy" (F-023 m7), "khác biệt không nhận thấy bằng mắt" (NFR-08, F-023 m9, F-073 m8), "phát đúng màu" (F-002 m4), "màu không khác biệt thấy được" (F-066 m10), "không vỡ tiếng cứng" (F-014 m1), "cuộn mượt" (F-001 m3), "chuyển động mượt" (F-009 m7). | Kết quả phụ thuộc người chấm. | Đề xuất số: VMAF ≥ 93 cho "không thấy vệt khối"; VMAF chéo nền tảng ≥ 95 cho NFR-08; ΔE2000 ≤ 3 cho màu; true peak ≤ 0 dBTP cho "không vỡ tiếng"; ≥ 30 fps giao diện cho "mượt". |
| C5 | Nhiều case cần **bộ mẫu Q-14, Q-16** và bản dựng cuối của chủ dự án; chưa có định nghĩa cách chú thích (đếm "từ cấm" theo mục hay theo âm tiết; mép tay đo thế nào). | F-036, F-053, F-054, F-056, F-063 không đo được. | BA cùng chủ dự án ra quy ước chú thích ground truth (một trang), Tester làm theo. |

## 2. Theo tính năng

### M1
| Tính năng | Chỗ mơ hồ | Đề xuất |
|---|---|---|
| F-001 m6 | Relink file lệch thời lượng **> 0,1 s**: từ chối, cảnh báo cho tiếp tục, hay chấp nhận? (TC-F-001-14) | Cảnh báo, cho người dùng chọn; giữ điểm cắt nguồn. |
| F-001 m2 | "Không giật preview quá 1 khung hình" khi tự lưu — đo bằng gì? | Bộ đếm khung rớt của engine trong 10 s quanh lần lưu ≤ 1. |
| F-001 m5 | Tên > 100 ký tự / rỗng / chỉ khoảng trắng: chặn hay cắt? (TC-F-001-09) | Chặn nhập quá 100; không cho lưu tên rỗng. |
| F-002 m1 | Chọn > 200 file: chặn trước hay chỉ lấy 200 đầu? (TC-F-002-03) | Báo và chỉ lấy 200 đầu. |
| F-002 m2 | "Thêm vào timeline tại playhead" khi playhead **giữa** một clip: tách clip hay chèn sau clip? (TC-F-002-04) | Chèn sau clip chứa playhead (không tự split). |
| F-002 m6 | "Import lại file đã có" — so theo đường dẫn hay nội dung (bản sao khác thư mục)? (TC-F-002-21) | Theo nội dung (fingerprint engine đã có). |
| F-002 | Q-F002-2 HDR/10-bit chưa chốt; iPhone mặc định quay HDR. (TC-F-002-30, TC-F-023-45) | Chốt sớm: MVP chuyển HDR → SDR khi export, có tone-map. |
| F-003 m2 | Chế độ fill, kéo ngang quá mức có cho lộ nền không? (TC-F-003-05) | Cho phép (như F-013) nhưng có chỉ báo. |
| F-005 m2 | "Khoảng lặng 50 ms phân biệt bằng mắt" — không định lượng. | Chiều cao sóng tại khoảng lặng ≤ 20% chiều cao tại từ (−20 dBFS). |
| F-007 m6 | "Preview trùng khớp export" — không có dung sai số. | Dùng cùng dung sai F-013: ≤ 2 px ở 1080p. |
| F-007 | Đổi/rút thiết bị âm thanh trên desktop chưa có hành vi. | Tự dừng phát như mobile. |
| F-008 m1 | Tối thiểu 0,1 s ở 25 fps = 2,5 khung — làm tròn lên 3 khung hay xuống 2? (TC-F-008-04) | Làm tròn lên (≥ 0,1 s). |
| F-014 m1 | % âm lượng là hệ số **biên độ** tuyến tính? (400% ≈ +12 dB gợi ý đúng vậy.) Cách "chống clipping" không có tiêu chí. (TC-F-014-01, -04) | Ghi rõ "biên độ"; tiêu chí true peak bản export ≤ 0 dBTP. |
| F-023 m7 | 30 → 24 fps "bỏ khung đều, không giật lặp lại theo chu kỳ dễ nhận thấy" — bỏ 1/5 khung **vốn** là chu kỳ. (TC-F-023-20) | Đổi thành "bỏ đúng 1 khung mỗi 5 khung, phân bố đều". |
| F-023 m2 | Dự án **không có âm thanh**: file có luồng AAC im lặng hay không có luồng audio? | Luôn có luồng AAC (tương thích nền tảng đăng). |
| F-023 m2 | "Trình phát mặc định Android" khác nhau theo hãng. | Ghi rõ: Samsung Gallery (S20 FE) + Google Photos. |
| F-023 m9 | VMAF so "khung gốc" — bản tham chiếu là gì khi dự án có text/nhạc? | Engine xuất bản tham chiếu không nén (lossless) cùng dự án; Dev BE cần cung cấp. |
| F-023 m9 | **Mâu thuẫn với kiến trúc:** `engine-api.md` §7.2 mặc định `allowFallback: true` (tự chuyển x264/OpenH264 khi encoder hệ thống lỗi) trong khi AC ghi "app **không tự chuyển** chế độ mà không báo". (TC-F-023-30) | Chuyển PM: Dev FE phải gửi `allowFallback:false` hoặc báo người dùng khi fallback. |

### M2
| Tính năng | Chỗ mơ hồ | Đề xuất |
|---|---|---|
| F-009 m1 | Ở 50x "preview/export mượt theo NFR-02" — NFR-02 đo khung rớt, mà ở 50x bỏ khung nguồn là có chủ đích. | Đo theo khung **đầu ra** (≤ 5% khung timeline bị rớt). |
| F-015 m2 | Cỡ chữ "8–400 **pt** theo canvas 1080p" — pt hay px? | Ghi đơn vị px trên canvas 1080p. |
| F-051 m4c | Preset creator "mức âm thay thế 80%" nhưng thang mức ứng dụng là **−40 đến −6 dBFS** — đơn vị không khớp. (TC-F-051-39) | Thống nhất một thang (dBFS) cho cả hai. |
| F-051 m4a | Import âm < 0,05 s: thông báo gì? (TC-F-051-18) | "âm thay thế tối thiểu 0,05 giây", không thêm. |
| F-051 m4b | Ngưỡng chất lượng "Chỉ giọng" (−20 dB giọng / ±2 dB nhạc / 90% mẫu) là đề xuất; khi F-056 chưa có (M2) thì mọi vùng mặc định "Chỉ giọng" sẽ rơi vào dự phòng "Toàn bộ". | Chốt: ở M2 mặc định phạm vi = Toàn bộ cho tới khi F-056 đạt, hay giữ "Chỉ giọng + dự phòng có báo"? |
| F-055 m1 | Đổi mục đích vùng "từ cấm" kiểu **piu** + **Chỉ giọng** sang "nhạc": kiểu đích là gì (piu không hợp lệ cho nhạc)? (TC-F-055-06) | Đổi về Tắt hẳn, phạm vi Toàn bộ, fade 300 ms; báo người dùng. |
| F-055 m1 | Vùng nhạc < 0,5 s sát mép clip: nới vào trong hay chấp nhận < 0,5 s? (TC-F-055-05) | Nới vào trong clip cho đủ 0,5 s (nếu clip đủ dài). |
| F-058 m6/7 | Chặn nhập lại "theo nội dung" phụ thuộc "dấu vân tay nếu Dev làm được" → kết quả không xác định. (TC-F-058-23) | Dev BE xác nhận có/không ở MVP để Tester chốt kỳ vọng. |
| F-058 m3 | Xoá mục đang dùng trong dự án: "Dev quyết cách giữ dữ liệu" — dung lượng có giảm không? | Ghi rõ hành vi trong ADR. |
| F-058 m7a | Q-F058-2 (cài đặt "Cho phép gỡ cấm") chưa chốt. | Chốt trước M2. |
| F-064 m4 | Kích thước ô các mẫu bố cục "Designer chốt" — chưa có số. (TC-F-064-15) | Designer ghi số px cho 1080×1920. |

### M3
| Tính năng | Chỗ mơ hồ | Đề xuất |
|---|---|---|
| F-036 m3 | WER: chưa định nghĩa chuẩn hoá (dấu câu, hoa thường, số "2" vs "hai", từ tiếng Anh, tên riêng). | Bỏ dấu câu, không phân biệt hoa thường, giữ dấu thanh, số viết bằng chữ; ghi trong quy ước C5. |
| F-053 m4 | Ngưỡng tin cậy chọn sẵn "Dev đề xuất sau khi đo" → TC-F-053-12 chưa có kỳ vọng. | Dev công bố ngưỡng trước nghiệm thu M3. |
| F-053 m7/8 | "Kiểm bằng tai ≥ 95% không còn nghe thấy" — ai nghe, bao nhiêu người, tai nghe/loa? | 2 người nghe độc lập, tai nghe, nghe mù; bất đồng → người thứ 3 (test-plan 8.4). |
| F-053 m8 | Recall 85% áp cho clip "không thuộc đoạn chửi nhiều" — nhưng nhãn "đoạn chửi nhiều" do chính app gán; nếu app gán sai thì tập đo đổi theo. | Tập đo xác định theo ground truth (mật độ từ tục thật), không theo nhãn của app. |
| F-056 m7 | "Chỉ số độ sạch giọng" và ngưỡng chưa có; Q-15b (mobile) chưa chốt. | Dev ghi thước đo (ví dụ SI-SDR) + ngưỡng trong ADR-005. |
| F-056 m1 | Vùng tách < 1,0 s: chặn hay nới? (TC-F-056-02) | Nới thành 1,0 s như F-055. |
| F-062 m4 | "1,5 lần công cụ tải phổ biến" — công cụ nào, tham số nào? | Ghi tên công cụ + lệnh đối chứng. |
| F-062 m1 | Dán > 20 link: lấy 20 đầu hay từ chối? (TC-F-062-02) | Lấy 20 đầu + báo. |
| F-062 m9 | Chặn cả **phân tích link** qua 4G là "đề xuất BA" chưa chốt. | Chốt trước M3. |
| F-062 m7 | Kiểm thông báo "trình tải cần cập nhật" cần bản build làm lỗi thời có chủ đích. | DevOps/Dev cung cấp build test (ghi vào kế hoạch M3). |
| F-063 m5 | "0 clip cắt mất chữ" — định nghĩa "nghe thấy một phần âm tiết" cần người chấm; ≥ 36 clip có mép chuẩn chưa có. | Theo quy ước C4/C5; chủ dự án cung cấp mép chuẩn. |
| F-063 m9 | Nhận biết "cuộc gọi điện thoại" — "Dev đề xuất". | Dev ghi cách nhận biết để Tester dựng dữ liệu. |
| F-066 m10 | Giới hạn dung lượng YouTube "Dev xác nhận"; hành vi khi **PNG** vượt giới hạn bị cắt dở trong đặc tả. (TC-F-066-33) | Ghi đầy đủ hành vi PNG. |
| F-066 m12 | Quy tắc người rất to/không che mặt/lật ảnh phụ thuộc "khi nhận biết được mặt" — không bắt buộc → không kiểm được pass/fail. | Ghi rõ MVP có nhận biết mặt hay không. |
| F-071 m1 | Cột "âm của chính clip" (teaser 15%, b-roll 35%…) — ở M3 app có tự đặt âm lượng clip không, hay chỉ track nhạc? (TC-F-071-03) | Ghi rõ M3 chỉ chỉnh track nhạc. |
| F-073 m6 | Gói hỏng một phần (mã toàn vẹn sai ở 1 media): từ chối cả gói, hay nhập phần đúng và đánh dấu media đó "thiếu file"? (TC-F-073-23) | Nhập phần đúng, media hỏng thành "thiếu file", báo rõ. |
| F-073 m1 | "Ký tự không hợp lệ trên bất kỳ nền tảng nào" — cần danh sách cụ thể. | `\ / : * ? " < > \|` + ký tự điều khiển + tên dành riêng Windows (CON, NUL…). |
| F-073 m3/8 | "≤ 1,5 lần thời gian HĐH chép" — đo chép bằng gì (Explorer/Finder/`cp`), cache nóng/lạnh? | Chép bằng lệnh hệ thống, sau khởi động lại (cache lạnh), lấy trung vị 3 lần. |

## 3. Bổ sung 2026-12-05 lần 2 — F-023 mục 8a (sửa lần 2), F-074 mới
Mã A1…A22 được tham chiếu trong `cases/F-023-export-mp4.md`, `cases/F-074-clip-con-autocut-highlight-xuat-chon-loc.md`, `cases/F-063-…md`.

### F-023 mục 8a — rời app khi xuất
| Mã | Chỗ mơ hồ | Đề xuất |
|---|---|---|
| A1 | Thông báo "Đã tạm dừng xuất (x/n xong)" — với xuất **một dự án** thì x/n là gì (%? đoạn?). (TC-F-023-48) | Một dự án: "Đã tạm dừng xuất <tên dự án> (xx%)"; x/n chỉ dùng cho lô F-074. |
| A2 | Các gián đoạn **không** rời app (kéo Trung tâm điều khiển/thông báo, Siri, hộp thoại pin yếu, Face ID) có phải tạm dừng không? (TC-F-023-61) | Chỉ tạm dừng khi app thật sự vào nền; gián đoạn tạm thời trong app → tiếp tục chạy. |
| A3 | "Nội dung khớp, không giật/lặp/mất khung" — chưa có ngưỡng đo; bộ mã hoá phần cứng không ra file bit-trùng nên không so hash file được. (TC-F-023-50, test-plan 7.10) | Đạt khi: cùng thông số ffprobe, cùng số khung, dãy khung liên tục (nguồn có số khung), SSIM từng khung so bản liền mạch ≥ 0,98, đồng bộ ≤ 1 khung tại mỗi điểm tiếp tục, không click âm. |
| A4 | "Phần phải làm lại ≤ **khoảng** 10 giây video" — "khoảng" không pass/fail được. (TC-F-023-49, 52) | ≤ 10 s video + 1 GOP (hoặc ghi số cứng, ví dụ ≤ 12 s). |
| A5 | "Tạm dừng trong ≤ 2 giây" — mốc bắt đầu/kết thúc đo? (iOS chỉ cho vài giây trước khi treo app) | Từ lúc app mất trạng thái active đến lúc engine đã ghi xong điểm tiếp tục (log `paused`). |
| A6 | Tắt tự khoá: khi export **đang tạm dừng mà app ở foreground** (màn "Tiếp tục xuất (x/n xong)" chờ bấm) có giữ màn hình sáng không? (TC-F-023-55) | Không giữ — chỉ giữ khi đang mã hoá thật. |
| A7 | Android: HĐH dừng tác vụ → "mở app **bấm** tiếp tục", còn iPhone thì **tự** tiếp tục — cố ý khác nhau? Nút Tạm dừng/Huỷ trong thông báo Android là "đề xuất BA" — chốt chưa? (TC-F-023-63, 66) | Thống nhất: mở app thì tự tiếp tục trên cả hai; chốt có nút Tạm dừng/Huỷ. |
| A8 | Lô bị gián đoạn: F-074 m11 cho phép "xuất lại **từ đầu clip đó**" — với clip con 3 phút là làm lại 3 phút, trái tinh thần "≤ ~10 s" ở F-023 8a. (TC-F-074-68) | Chốt một tiêu chí: iPhone tạm dừng do rời app → làm lại ≤ 10 s; chỉ khi app bị tắt hẳn mới cho làm lại từ đầu clip. |

### F-074
| Mã | Chỗ mơ hồ | Đề xuất |
|---|---|---|
| A9 | Chọn nhiều clip **không liền nhau** → tạo clip con: chặn, hay tạo phủ cả khoảng giữa, hay tạo nhiều clip con? (TC-F-074-02) | Chặn, báo "Chọn các clip liền nhau". |
| A10 | Bấm Autocut trên **khoảng chưa là clip con**: tự tạo clip con trước rồi chạy? (TC-F-074-11) | Tự tạo clip con (1 bước undo chung với Autocut). |
| A11 | Nắn mép "tối đa ± 1,0 s": làm tròn theo khung — 1,0 s = 30 khung ở 30fps; 1,03 s là dời hay không? (TC-F-074-22) | Tính theo khung: ≤ round(1,0 × fps) khung. |
| A12 | Mẫu tên file: biến không hợp lệ / sai cú pháp / mẫu rỗng xử lý thế nào? (TC-F-074-38) | Không cho lưu mẫu có biến lạ; mẫu rỗng → mặc định. |
| A13 | Cắt title ≤ 80 ký tự "ở ranh giới từ" — khi 80 ký tự đầu **không có** ranh giới (một từ rất dài/URL)? Đếm ký tự theo code point hay grapheme (tiếng Việt NFC, emoji)? (TC-F-074-39) | Không có ranh giới → cắt cứng ở 80 grapheme; đếm theo grapheme sau NFC. |
| A14 | Clip "Đã xuất" bị **bỏ qua** do trùng tên — trạng thái sau đó giữ "Đã xuất" hay "Lỗi lần trước"? Lần sau có còn chọn mặc định không? Nếu file trùng tên là file lạ (không do app xuất) thì sao? (TC-F-074-42, TC-F-063-31) | Giữ "Đã xuất" nếu file trùng do chính clip này xuất; file lạ → "Lỗi lần trước" kèm lý do "trùng tên". |
| A15 | Mã HL mới "số chưa dùng nhỏ nhất **lớn hơn** mọi mã đã khoá" — clip chưa xuất có số thấp hơn mã khoá lớn nhất (ví dụ đã khoá 01, 02, 05; clip chưa xuất trước đây mang HL03, HL04) có bị đánh lại thành 06, 07 không? (TC-F-074-47) | Ghi rõ: mọi clip chưa xuất luôn đánh lại sau mã khoá lớn nhất. |
| A16 | "≥ 100 clip thì ba chữ số": cả dự án chuyển HL001… hay chỉ từ HL100? (Ảnh hưởng thứ tự sắp xếp tên file.) (TC-F-074-49) | Chỉ từ HL100 trở đi (HL01…HL99 giữ để tên file đã xuất không đổi). |
| A17 | Preset talkshow: AAC **44,1 kHz** (F-063 m15) vs F-023 m2 "AAC **48 kHz**" bắt buộc. Lô theo hồ sơ dùng cái nào? (TC-F-074-57) | Hồ sơ thắng (44,1 kHz theo skill) và ghi ngoại lệ vào F-023 m2; hoặc chốt 48 kHz cho mọi trường hợp. |
| A18 | Câu nhắc khi mở lại app sau khi bị tắt hẳn: F-023 8a "Tiếp tục xuất (x/n xong)" vs F-074 biên "Tiếp tục xuất các clip còn lại" + clip dở "Lỗi lần trước". (TC-F-074-69) | Thống nhất một câu cho lô; ghi rõ clip dở hiển thị trạng thái gì trong lúc chờ. |
| A19 | Trạng thái của clip con **đang tạm dừng** trên iPhone (chưa bị tắt hẳn) — AC 9 nói "bị gián đoạn chưa xong" → "Lỗi lần trước", nhưng lô sẽ tự tiếp tục. | Thêm trạng thái "Đang tạm dừng" hoặc ghi rõ chỉ chuyển "Lỗi lần trước" khi lô kết thúc mà clip chưa xong. |
| A20 | "Đã sửa sau khi xuất" với thay đổi **phủ toàn dự án** (canvas, nhạc nền kéo qua nhiều clip con, preset từ tục) — mọi clip bị ảnh hưởng đều chuyển? Đổi mẫu tên file / số bắt đầu có tính là "sửa"? (TC-F-074-52) | Mọi clip có hình/tiếng bị ảnh hưởng → "Đã sửa"; đổi tên/mẫu/số → không. |
| A21 | Chỉ tiêu tổng thời gian lô dựa trên "chỉ tiêu F-023 mục 6/9" nhưng mục 6 chỉ có số cho 60 s và 10 phút; clip con 30 s–3 phút chưa có số. (TC-F-074-61) | Quy ra tỉ lệ: thời gian xuất ≤ thời lượng clip (Nhanh), ≤ 3× (CLC desktop). |
| A22 | Ranh giới clip con "đi theo nội dung" khi mép clip con nằm **giữa** một clip bị split/xoá một phần/đổi tốc độ ở đúng mép — dời về đâu? (TC-F-074-08) | Mép bám khung nguồn; khung đó bị xoá → bám khung còn lại gần nhất bên trong clip con. |
