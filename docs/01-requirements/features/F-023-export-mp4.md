# F-023 Export MP4 (720p–4K, 24–60fps, có tiến độ)
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> Cập nhật 2026-12-04 (chủ dự án chốt): thêm tuỳ chọn **bộ mã hoá** — "Nhanh (phần cứng, mặc định)" và "Chất lượng cao (x264/x265, chậm hơn)" (mục 9). Tuỳ chọn Chất lượng cao chỉ hợp lệ vì app dùng nội bộ (ràng buộc giấy phép — Quy tắc nghiệp vụ, PRD NFR-11). Thiết bị tham chiếu Android: Galaxy S20 FE bản Exynos 990.
>
> **Cập nhật 2026-12-05 (Đã chốt 2026-12-05 — ưu tiên nền tảng):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ, Galaxy S20 FE là **thiết bị tham chiếu phụ**. Chỉ tiêu tốc độ "mobile tham chiếu (đo trên Galaxy S20 FE)" ở mục 6, 9 nay **bắt buộc trên iPhone 15 Pro Max**, **mục tiêu mềm trên S20 FE** (PRD mục 6.1 bản 0.13). "Phát được trên trình phát mặc định của 4 nền tảng" và "nhất quán 4 nền tảng" (NFR-08) bắt buộc với iOS, macOS, Windows; Android vẫn kiểm tra khi có bản Android. Tuỳ chọn "Chất lượng cao" trên Android: được phép thiếu (Q-F023-5 thu hẹp về iOS). Câu chữ gốc giữ nguyên để lưu lịch sử.
>
> **Cập nhật 2026-12-05 (Đã chốt 2026-12-05 — yêu cầu chủ dự án "khi xuất thì ở điện thoại có thể chạy ngầm không cần phải ở app"):**
> - Thêm **mục 8a — xuất chạy nền trên điện thoại** (iOS bắt buộc, Android phụ), áp dụng cho **mọi lần xuất** (xuất một dự án ở F-023 và xuất lô clip con ở F-074). Thay câu "hoặc tiếp tục trong nền, hoặc tạm dừng" ở mục 8 (giữ gạch ngang để lưu lịch sử).
> - **Chờ xác minh kỹ thuật (Dev BE):** khả năng chạy nền của iOS (iOS hạn chế thời gian chạy nền và dùng GPU khi app ở nền; khả năng phụ thuộc phiên bản iOS và capability có ở tài khoản Apple miễn phí hay không — Q-36). Phương án dự phòng ghi trong mục 8a.
> - Mốc: yêu cầu 8a **không chặn M1** (M1 vẫn nghiệm thu theo mục 8 cũ); phải đạt khi F-074 lên (**M3**).
> - Q-F023-3 (xuất hàng loạt) **đã trả lời**: có — xuất các clip con của một dự án, có danh sách chọn → **F-074**.
>
> **Cập nhật 2026-12-05 lần 2 (Đã chốt 2026-12-05 — chủ dự án):** **bỏ xuất chạy ngầm trên iPhone**. iPhone (mọi iOS 15+): rời app khi đang xuất → **tạm dừng an toàn**, thông báo nhắc mở app, mở lại **tự tiếp tục**; trong lúc xuất màn hình không tự khoá. Android vẫn xuất ngầm; desktop như cũ. Lý do: xuất ngầm trên iPhone chỉ có ở iOS 26+ và bắt buộc làm thêm đường xử lý hình bằng CPU (iPhone không cho dùng GPU khi app ở nền) — ước 10–15 ngày công (ADR-011). Mục 8a viết lại; tiêu chí cũ giữ gạch ngang. Q-F074-5 đã trả lời; phần "chờ xác minh kỹ thuật iOS" ở trên **đóng**.

>
> **Cập nhật 2026-12-07 (Đã chốt 2026-12-07 — chủ dự án chốt theo đề xuất):**
> - **Bộ mã hoá phần cứng lỗi khi xuất → tự chuyển sang bộ mã hoá phần mềm nhưng phải báo rõ** (mục 9). Thay câu "app không tự chuyển chế độ mà không báo / đề nghị thử lại bằng Chất lượng cao" (giữ gạch ngang). Khớp `engine-api.md` §7.2 `allowFallback: true` — FE bắt buộc hiện thông báo khi engine báo đã chuyển.
> - **iPhone bị hệ điều hành tắt app khi xuất đang tạm dừng** → lần mở sau **hỏi "Tiếp tục / Huỷ"**, không tự chạy (mục 8a; thay đề xuất "tự tiếp tục nếu dự án không đổi" của Designer — DQ-35).
> - Trả lời báo cáo Tester (`04-test/bao-cao-ac-cho-ba-2026-12-05.md`: F-023 m2/m7/m9, A1–A8): ghi tại chỗ, đánh dấu "làm rõ 2026-12-07"; chỗ ghi "đề xuất BA" là BA tự quyết, chủ dự án chưa duyệt riêng.

## Bối cảnh
Bước cuối của mọi quy trình. P2 xuất 9:16 1080×1920 nhiều lần mỗi ngày; P1 xuất 16:9 1080p/4K; P3 xuất bản dài 16:9 và clip dọc ngắn. File phải đăng được lên các nền tảng mạng xã hội phổ biến và phát được trên trình phát mặc định của 4 nền tảng.

## User stories
- Là editor, tôi muốn chọn độ phân giải và fps rồi xuất MP4 để đăng lên mạng xã hội.
- Là editor, tôi muốn thấy tiến độ và thời gian còn lại để chủ động công việc.
- Là editor, tôi muốn huỷ export đang chạy nếu phát hiện lỗi.
- Là editor highlight, tôi muốn file xuất xong nằm ngay trong thư viện ảnh để đăng từ điện thoại.
- Là editor, tôi muốn xuất nhanh bằng phần cứng cho bản nháp/đăng gấp, và chọn chế độ chất lượng cao (chậm hơn) cho bản cuối cần hình đẹp hơn ở cùng dung lượng.

## Acceptance criteria (Given/When/Then)
1. **Tuỳ chọn**
   - Given dự án có ít nhất 1 clip trên track chính, When mở export, Then chọn được:
     - Độ phân giải (theo cạnh ngắn): 720p, 1080p (mặc định), 2K (1440p), 4K (2160p).
     - Tốc độ khung: 24, 25, 30 (mặc định = fps dự án), 50, 60.
     - Chất lượng (bitrate): Thấp / Khuyến nghị (mặc định) / Cao.
     - **Bộ mã hoá:** "Nhanh (phần cứng, mặc định)" / "Chất lượng cao (x264/x265, chậm hơn)" — chi tiết mục 9.
   - Kích thước khung xuất theo tỉ lệ dự án, ví dụ:

     | Tỉ lệ | 720p | 1080p | 2K | 4K |
     |---|---|---|---|---|
     | 9:16 | 720×1280 | 1080×1920 | 1440×2560 | 2160×3840 |
     | 16:9 | 1280×720 | 1920×1080 | 2560×1440 | 3840×2160 |
     | 1:1 | 720×720 | 1080×1080 | 1440×1440 | 2160×2160 |
     | 4:5 | 720×900 | 1080×1350 | 1440×1800 | 2160×2700 |
   - Hiển thị dung lượng file ước tính trước khi xuất (sai số cho phép ±30%).
   - Given thiết bị không hỗ trợ mã hoá một độ phân giải/fps (ví dụ 4K60 trên máy yếu), Then lựa chọn đó bị vô hiệu kèm lý do.
2. **Định dạng file**
   - File MP4, video H.264, audio AAC 48 kHz stereo; phát được trên trình phát mặc định của Windows, macOS, iOS, Android.
   - Given export 1080×1920 30fps, When kiểm tra file bằng công cụ phân tích media, Then độ phân giải = 1080×1920, fps = 30 (hằng số), thời lượng = thời lượng dự án (sai số ≤ 1 khung), hình–tiếng lệch ≤ 1 khung tại cả đầu và cuối file.
   - *(Làm rõ 2026-12-07 — đề xuất BA)* **Dự án không có âm thanh** (mọi clip tắt tiếng/không có luồng âm): file **vẫn có** một luồng AAC 48 kHz stereo **im lặng** suốt thời lượng (tương thích nền tảng đăng).
   - *(Làm rõ 2026-12-07 — đề xuất BA, A17)* **Ngoại lệ tần số lấy mẫu:** preset xuất của hồ sơ creator (F-063/F-074) được phép đặt AAC **44,1 kHz**; khi xuất theo hồ sơ đó, kiểm tra 44,1 kHz thay cho 48 kHz. Mọi trường hợp khác: 48 kHz.
   - *(Làm rõ 2026-12-07 — đề xuất BA)* **"Trình phát mặc định"** dùng để kiểm: Windows — ứng dụng xem phim/ảnh mặc định của Windows 10/11; macOS — trình phát video mặc định của hệ điều hành; iOS — ứng dụng Ảnh; Android (khi có bản Android) — ứng dụng thư viện của Samsung trên S20 FE **và** ứng dụng ảnh của Google.
3. **Tiến độ**
   - Given đang export, Then hiển thị % hoàn thành (cập nhật ít nhất mỗi 1 giây) và thời gian còn lại ước tính (hiển thị sau khi đạt 5%).
   - Given export xong, Then báo thành công, cho phép: mở/xem file, mở thư mục chứa (desktop), chia sẻ qua hệ điều hành, quay lại dựng.
4. **Huỷ**
   - Given đang export, When bấm huỷ và xác nhận, Then dừng trong ≤ 2 giây, file dở dang bị xoá, dự án không thay đổi.
5. **Nơi lưu & tên file**
   - Mobile: lưu vào thư viện ảnh/video của thiết bị (album riêng của app — câu hỏi mở).
   - Desktop: lưu vào thư mục người dùng chọn (nhớ thư mục lần trước); tên mặc định = tên dự án + thời điểm xuất; không ghi đè file trùng tên trừ khi người dùng xác nhận.
   - Tên file chứa tiếng Việt có dấu phải lưu đúng.
6. **Tốc độ — bộ mã hoá "Nhanh"** (mục tiêu đề xuất, phải đạt trên cả 4 thiết bị tham chiếu — PRD mục 6.1; máy yếu nhất: laptop i5-1135G7, Galaxy S20 FE bản Exynos 990). Chỉ tiêu của "Chất lượng cao" ở mục 9.
   - Dự án 60 giây 1080p30, 1 track video + text + nhạc nền: export ≤ 60 giây.
   - Dự án 10 phút 1080p30: export không vượt quá 10 phút.
7. **Chất lượng**
   - Given nguồn 4K, export 4K, Then hình sắc nét, không có vệt khối nhìn thấy bằng mắt ở chất lượng "Khuyến nghị" trong cảnh tĩnh.
   - Given dự án 30fps, export 60fps, Then được phép lặp khung (không nội suy); export 24fps từ nguồn 30fps: ~~bỏ khung đều, không giật lặp lại theo chu kỳ dễ nhận thấy~~ *(làm rõ 2026-12-07 — đề xuất BA)* bỏ **đúng 1 khung trong mỗi 5 khung** nguồn liên tiếp, các khung bị bỏ cách đều nhau (không bỏ 2 khung liền nhau), thời lượng giữ nguyên ± 1 khung.
   - *(Làm rõ 2026-12-07 — đề xuất BA, thay tiêu chí bằng mắt — PRD NFR-12)* "Không có vệt khối nhìn thấy bằng mắt" ở trên = **VMAF ≥ 93** (trung bình) và không khung nào < 80, so với bản tham chiếu ở mục 9 "Bản tham chiếu đo chất lượng".
   - Kết quả khớp preview (F-007, mục 6).
8. **Gián đoạn**
   - ~~Given mobile, When app bị chuyển sang nền trong khi export, Then hoặc tiếp tục export trong nền, hoặc tạm dừng và tiếp tục khi quay lại; trong mọi trường hợp không để lại file hỏng và báo rõ trạng thái cho người dùng (cách làm tuỳ giới hạn hệ điều hành — Dev quyết).~~ *(Thay bằng mục 8a — Đã chốt 2026-12-05. Áp dụng tới hết M2; từ M3 phải đạt mục 8a.)*
   - Given bộ nhớ không đủ, When bắt đầu export, Then cảnh báo trước nếu dung lượng trống < dung lượng ước tính × 1,5; nếu hết bộ nhớ giữa chừng thì dừng, xoá file dở, báo lỗi.
   - Given máy ngủ/tắt màn hình (desktop), Then app ngăn máy ngủ trong lúc export.
   - Given export lỗi vì bất kỳ lý do nào, Then báo lỗi dễ hiểu và cho phép thử lại; dự án không bị hỏng.
8a. **Xuất khi rời app trên điện thoại** *(Đã chốt 2026-12-05; **sửa lần 2 — Đã chốt 2026-12-05**: chủ dự án **bỏ xuất chạy ngầm trên iPhone**, ADR-011)*. Áp dụng cho xuất một dự án và xuất lô clip con (F-074).
   - **iPhone (mọi bản iOS 15+) — tạm dừng an toàn + tự tiếp tục** *(Đã chốt 2026-12-05, trả lời Q-F074-5)*:
     - **Tạm dừng an toàn:** Given đang export trên iPhone, When người dùng về màn hình chính, chuyển sang app khác, khoá màn hình hoặc có cuộc gọi đến, Then export **tạm dừng** trong ≤ 2 giây, không để file hỏng; phần phải làm lại khi tiếp tục ≤ khoảng 10 giây video (đề xuất BA theo ADR-011).
     - **Thông báo nhắc:** Then hiện thông báo của hệ điều hành "Đã tạm dừng xuất (x/n xong) — mở app để tiếp tục" (tên dự án hoặc tên clip với F-074). Chạm thông báo mở app tại màn tiến độ xuất. Người dùng từ chối quyền thông báo → vẫn tạm dừng/tiếp tục như trên, chỉ không có nhắc; app báo trước điều này ở lần export đầu.
     - **Tự tiếp tục:** Given export đang tạm dừng, When người dùng mở lại app, Then export **tự chạy tiếp** không cần bấm (lô F-074: từ clip dở, không xuất lại clip đã xong). Given app đã bị tắt hẳn (vuốt tắt trong trình chuyển app, máy khởi động lại), When mở lại app, Then hiện "Tiếp tục xuất (x/n xong)" — bấm để tiếp tục hoặc huỷ; nếu dự án đã đổi sau khi bấm xuất, vẫn xuất theo nội dung lúc bấm xuất (ghi rõ trong thông báo).
     - **App bị hệ điều hành tắt khi export đang tạm dừng** *(Đã chốt 2026-12-07)*: Given export đang tạm dừng vì rời app, và trong lúc ở nền app bị **hệ điều hành tắt** (thiếu bộ nhớ, lâu không dùng…) — hoặc người dùng vuốt tắt, hoặc máy khởi động lại/hết pin, When người dùng mở lại app, Then app **không tự chạy tiếp**, mà hỏi **"Tiếp tục / Huỷ"** (cùng câu với trường hợp tắt hẳn ở trên; lô F-074 theo F-074 mục 11). Áp dụng **như nhau** dù dự án có đổi hay không. **Tiếp tục** → chạy tiếp từ điểm tiếp tục đã ghi (nếu còn dùng được) hoặc làm lại từ đầu file/clip dở; **Huỷ** → xoá file dở, dự án không đổi. Chưa trả lời mà đóng câu hỏi (vuốt tắt lần nữa) → lần mở sau hỏi lại; không bao giờ tự huỷ im lặng. *(Thay đề xuất "tự tiếp tục nếu dự án không đổi" của Designer — DQ-35.)*
     - *(Làm rõ 2026-12-07 — A1, đề xuất BA)* Nội dung thông báo tạm dừng: **xuất một dự án** → "Đã tạm dừng xuất <tên dự án> (xx%) — mở app để tiếp tục"; **lô F-074** → "Đã tạm dừng xuất (x/n clip xong) — mở app để tiếp tục". Cách đếm x/n chỉ dùng cho lô.
     - *(Làm rõ 2026-12-07 — A2, đề xuất BA)* **Chỉ tạm dừng khi app thật sự vào nền** (hệ điều hành báo app đã chuyển sang nền). Gián đoạn tạm thời mà app vẫn ở trên màn hình — kéo trung tâm điều khiển/trung tâm thông báo, trợ lý giọng nói, hộp thoại pin yếu, hộp thoại xác thực khuôn mặt, banner cuộc gọi đến chưa nhận — **không** tạm dừng, export chạy tiếp. Nhận cuộc gọi làm app vào nền → tạm dừng như rời app.
     - *(Làm rõ 2026-12-07 — A3, đề xuất BA)* **"Kết quả giống khi xuất liền mạch"** đo bằng: (1) cùng thông số từ công cụ phân tích media (codec, độ phân giải, fps, số kênh, tần số lấy mẫu); (2) **cùng số khung**; (3) với nguồn có đánh số khung, dãy khung liên tục — không mất/lặp khung; (4) SSIM từng khung so với bản xuất liền mạch cùng cài đặt **≥ 0,98**; (5) hình–tiếng lệch ≤ 1 khung tại mỗi điểm tiếp tục; (6) không có tiếng click: trong ± 50 ms quanh mỗi điểm tiếp tục không có bước nhảy biên độ > 6 dB giữa 2 mẫu liền kề mà bản liền mạch không có. Không so mã băm file (bộ mã hoá phần cứng không cho file trùng từng bit).
     - *(Làm rõ 2026-12-07 — A4, đề xuất BA)* "Phần phải làm lại ≤ khoảng 10 giây video" → số cứng: **≤ 12 giây video** mỗi lần tạm dừng (đo theo thời lượng video, không theo thời gian chạy).
     - *(Làm rõ 2026-12-07 — A5, đề xuất BA)* "Tạm dừng trong ≤ 2 giây" đo **từ lúc hệ điều hành báo app vào nền** tới lúc engine đã ghi xong điểm tiếp tục (sự kiện/nhật ký "paused" của engine).
     - **Tắt tự khoá màn hình:** trong lúc export với app đang mở, màn hình **không tự khoá/tắt**; hết export (xong/huỷ/tạm dừng) thì trả lại như cũ. *(Làm rõ 2026-12-07 — A6, đề xuất BA:)* khi app ở trên màn hình nhưng export **không** mã hoá (đang chờ người dùng trả lời "Tiếp tục / Huỷ", đã xong, lỗi) → **không** giữ màn hình sáng; chỉ giữ khi đang mã hoá thật.
     - **Báo trước:** When bắt đầu export trên iPhone, Then hiện ghi chú "Giữ app mở trong lúc xuất — rời app sẽ tạm dừng" (không chặn export).
     - **Kết quả giống khi xuất liền mạch:** file xuất có tạm dừng–tiếp tục (kể cả nhiều lần) đạt toàn bộ mục 2 và 7; Tester so với file xuất không gián đoạn: cùng thông số, nội dung khớp, không giật/lặp/mất khung ở điểm tiếp tục.
     - **Không áp dụng trên iPhone:** chỉ tiêu tốc độ chỉ tính thời gian app ở foreground (mục 6); iPhone **không** xuất khi app ở nền.
   - **Android (nền tảng phụ, khi có bản Android) — xuất ngầm** *(giữ như bản Đã chốt 2026-12-05 đầu)*:
     - **Tiếp tục khi rời app:** Given đang export trên Android, When người dùng về màn hình chính, chuyển sang app khác hoặc khoá màn hình, Then export **tiếp tục** mà không cần mở lại app.
     - **Thông báo tiến trình:** trong lúc chạy nền có thông báo của hệ điều hành hiện tên dự án (hoặc "clip i/n — <title>" với F-074) và % hoàn thành, cập nhật ít nhất mỗi **5 giây**, có nút Tạm dừng/Huỷ (đề xuất BA). Từ chối quyền thông báo → export vẫn chạy, app báo trước.
     - **Thông báo kết thúc:** xong → "Đã xuất xong" (hoặc "Đã xuất x/n clip"); lỗi → "Xuất lỗi" kèm tên dự án/clip. Chạm thông báo mở app tại màn kết quả/tổng kết (mục 3).
     - **Kết quả giống khi ở trong app** (mục 2, 7). Hệ điều hành dừng tác vụ (hết giới hạn thời gian, máy quá nóng…) → tạm dừng an toàn, thông báo "Xuất tạm dừng — mở app để tiếp tục", ~~mở app bấm tiếp tục~~; không "treo" im lặng.
     - *(Làm rõ 2026-12-07 — A7, đề xuất BA; thống nhất với iPhone)* Hệ điều hành dừng tác vụ nhưng **app còn sống** → mở app thì export **tự chạy tiếp** (như iPhone). App **bị tắt hẳn** → mở app thì **hỏi "Tiếp tục / Huỷ"** (như iPhone). Nút **Tạm dừng / Huỷ** trong thông báo tiến trình: giữ (đề xuất BA, Android là nền tảng phụ — không cần chủ dự án chốt riêng); "Tạm dừng" ở thông báo → bấm lại "Tiếp tục" trên thông báo hoặc trong app.
   - **Desktop:** export tiếp tục khi cửa sổ app bị thu nhỏ/ẩn hoặc người dùng chuyển sang app khác (đã là hành vi mặc định); đóng app khi đang export → hỏi xác nhận, đồng ý thì huỷ như mục 4. Thông báo hệ thống khi xong: Should.
   - *Lịch sử — các tiêu chí của bản 8a đầu (Đã chốt 2026-12-05, nay thay bằng các mục trên cho iPhone):*
   - ~~**Tiếp tục khi rời app:** Given đang export trên điện thoại, When người dùng về màn hình chính, chuyển sang app khác hoặc khoá màn hình, Then export **tiếp tục** mà không cần mở lại app.~~
   - ~~**Thông báo tiến trình:** trong lúc chạy nền có thông báo của hệ điều hành hiện tên dự án (hoặc "clip i/n — <title>" với F-074) và % hoàn thành, cập nhật ít nhất mỗi **5 giây** (đề xuất BA; cách hiển thị tuỳ hệ điều hành — Designer/Dev quyết). App xin quyền gửi thông báo ở lần export đầu tiên; người dùng từ chối quyền → export vẫn chạy, không có thông báo, app báo trước điều này.~~
   - ~~**Thông báo kết thúc:** xong → thông báo "Đã xuất xong" (hoặc "Đã xuất x/n clip"); lỗi → thông báo "Xuất lỗi" kèm tên dự án/clip. Chạm thông báo mở app tại màn kết quả/tổng kết (mục 3).~~
   - ~~**Kết quả giống khi ở trong app:** file xuất khi chạy nền đạt toàn bộ mục 2 và 7 (Tester so với file xuất khi giữ app mở: cùng thông số, nội dung khớp).~~
   - ~~**Chỉ tiêu (chờ xác minh kỹ thuật, đề xuất BA):** trên iPhone 15 Pro Max, chế độ "Nhanh", dự án 60 giây 1080×1920 30fps và lô 10 clip con × 60 giây: khoá màn hình ngay sau khi bấm xuất → **hoàn thành 100%** mà không mở lại app; thời gian không vượt quá **2 lần** chỉ tiêu mục 6 tương ứng. Sau khi Dev BE xác minh, BA chốt lại con số và phạm vi phiên bản iOS.~~
   - ~~**Phương án dự phòng khi hệ điều hành không cho chạy tiếp** (ví dụ phiên bản iOS cũ, hết thời gian chạy nền cho phép, máy quá nóng, chế độ tiết kiệm pin, thiếu capability ở tài khoản Apple miễn phí — Q-36): Then app **tạm dừng an toàn** — không để file hỏng (file dở bị xoá hoặc chỉ giữ phần hợp lệ để tiếp tục), gửi thông báo "Xuất tạm dừng — mở app để tiếp tục"; khi người dùng mở lại app, export **tự tiếp tục** (lô F-074: từ clip dở, không xuất lại clip đã xong) hoặc hỏi tiếp tục nếu dự án đã đổi. Trạng thái luôn rõ ràng, không "treo" im lặng.~~
   - ~~**Báo trước khi bắt đầu:** Given thiết bị/phiên bản hệ điều hành mà Dev xác định **không** chạy nền được trọn vẹn, When mở export, Then hiện ghi chú "Trên máy này, xuất sẽ tạm dừng khi rời app" (không chặn export).~~
   - ~~**Không ngủ khi ở trong app:** trong lúc export với app đang mở trên điện thoại, màn hình không tự tắt (đề xuất BA; tương tự desktop mục 8).~~
   - ~~**Rủi ro kỹ thuật (ghi nhận):** iOS giới hạn chặt thời gian chạy nền và quyền dùng GPU/bộ mã hoá phần cứng khi app ở nền; một số phiên bản iOS mới có cơ chế cho tác vụ do người dùng khởi động (như xuất video) tiếp tục chạy nền kèm tiến trình của hệ thống, phiên bản cũ có thể không — **Dev BE xác minh** cơ chế khả dụng trên iOS 15+ và với cách phân phối hiện tại (PRD 6.2), ghi ADR, báo PM phạm vi đạt được. Android dùng cơ chế tác vụ nền có thông báo của hệ điều hành (Dev quyết).~~
9. **Bộ mã hoá** (chủ dự án chốt 2026-12-04; số liệu là đề xuất BA)
   - **Lựa chọn & mặc định**
     - Given mở export lần đầu trên thiết bị, Then bộ mã hoá = **"Nhanh (phần cứng, mặc định)"**. Lựa chọn được nhớ cho lần export sau (mức ứng dụng — đề xuất BA).
     - Mỗi lựa chọn có mô tả ngắn: Nhanh = dùng bộ mã hoá phần cứng của hệ điều hành, xuất nhanh; Chất lượng cao = mã hoá phần mềm, hình đẹp hơn ở cùng dung lượng, **chậm hơn**. Khi chọn Chất lượng cao, hiển thị thời gian export ước tính (sai số cho phép ±50%) trước khi bắt đầu.
     - Có trên cả 4 nền tảng (đề xuất BA — Q-F023-5).
   - **Định dạng giống nhau ở cả hai chế độ**
     - Video H.264 (bộ mã hoá Chất lượng cao dùng x264); x265 chỉ dùng khi bật xuất HEVC (Q-F023-2 còn mở — nếu HEVC không vào MVP thì Chất lượng cao ở MVP chỉ dùng x264). Audio AAC 48 kHz stereo như mục 2.
     - Given cùng một dự án, export 1080×1920 30fps ở cả hai chế độ, When kiểm tra bằng công cụ phân tích media, Then cả hai file đạt toàn bộ tiêu chí mục 2 (độ phân giải, fps hằng số, thời lượng sai số ≤ 1 khung, hình–tiếng lệch ≤ 1 khung), phát được trên trình phát mặc định của 4 nền tảng, và nội dung khớp preview (mục 7); khác biệt giữa hai file chỉ nằm ở chất lượng nén.
     - Mức chất lượng (Thấp/Khuyến nghị/Cao) áp dụng cho cả hai chế độ; bitrate trung bình mỗi mức giữa hai chế độ chênh lệch ≤ **10%** (để so sánh công bằng).
   - **Chất lượng "Chất lượng cao"**
     - Given bộ ≥ **5** dự án mẫu 1080p (gồm cảnh chuyển động nhanh kiểu gameplay và cảnh talkshow tĩnh), export cùng mức chất lượng "Khuyến nghị" ở cả hai chế độ, When Tester đo bằng chỉ số chất lượng khách quan so với khung gốc (công cụ do Tester chọn, ví dụ VMAF), Then điểm trung bình của "Chất lượng cao" **không thấp hơn** "Nhanh" trên mọi dự án mẫu và **cao hơn ≥ 2 điểm VMAF** tính trung bình cả bộ trên desktop tham chiếu (đề xuất, hiệu chỉnh sau lần đo đầu).
     - *(Làm rõ 2026-12-07 — đề xuất BA)* **Bản tham chiếu đo chất lượng** ("khung gốc"): bản xuất **không nén/không mất dữ liệu** của **cùng dự án** (gồm chữ, nhạc, hiệu ứng), cùng độ phân giải và fps, do engine cung cấp cho kiểm thử (chế độ dành cho kiểm thử, không cần có trên giao diện người dùng). PM chuyển Dev BE yêu cầu này.
   - **Tốc độ "Chất lượng cao"** (đề xuất BA)
     - Dự án 60 giây 1080p30 (1 track video + text + nhạc nền): ≤ **3 phút** trên desktop tham chiếu (đo trên i5-1135G7), ≤ **5 phút** trên mobile tham chiếu (đo trên Galaxy S20 FE Exynos 990).
     - Dự án 10 phút 1080p30: ≤ **30 phút** desktop tham chiếu, ≤ **50 phút** mobile tham chiếu.
     - Tiến độ, huỷ (≤ 2 giây), gián đoạn, hết bộ nhớ: như mục 3, 4, 8.
   - **Khi bộ mã hoá phần cứng không dùng được**
     - Given chế độ "Nhanh" và thiết bị không có/không hỗ trợ mã hoá phần cứng cho độ phân giải/fps đã chọn, Then lựa chọn đó bị vô hiệu kèm lý do (mục 1) **và** gợi ý chuyển sang "Chất lượng cao" nếu chế độ đó làm được.
     - ~~Given chế độ "Nhanh" bị lỗi bộ mã hoá phần cứng khi đang export, Then dừng, xoá file dở, báo lỗi và đề nghị **thử lại bằng "Chất lượng cao"** (1 thao tác). App **không tự chuyển** chế độ mà không báo.~~ *(Thay 2026-12-07)*
     - **Tự chuyển sang bộ mã hoá phần mềm khi bộ mã hoá phần cứng lỗi** *(Đã chốt 2026-12-07)*:
       - Given chế độ "Nhanh", When bộ mã hoá phần cứng lỗi lúc khởi tạo **hoặc** giữa chừng, Then app **tự chuyển** sang bộ mã hoá phần mềm (loại cụ thể do Dev quyết theo bản dựng — `engine-api.md` §7.2) và **tiếp tục** export mà người dùng không phải bấm lại; file cuối cùng không hỏng và đạt toàn bộ mục 2 (phần đã mã hoá bằng phần cứng trước khi lỗi được giữ hay làm lại — Dev quyết, miễn đạt mục 2 và 7).
       - **Báo rõ (bắt buộc):** ngay khi chuyển, màn tiến độ hiện thông báo **"Bộ mã hoá phần cứng gặp lỗi — đã chuyển sang mã hoá phần mềm (chậm hơn)"** và cập nhật lại thời gian còn lại trong ≤ 5 giây; màn kết quả ghi "Đã xuất bằng mã hoá phần mềm do bộ mã hoá phần cứng lỗi". Lô F-074: tổng kết ghi rõ **clip nào** đã dùng mã hoá phần mềm. Trên Android khi xuất ngầm: thông báo tiến trình ghi thêm "(mã hoá phần mềm)". Tester kiểm: không có lần chuyển nào mà không có thông báo trên.
       - Việc chuyển chỉ áp dụng cho **lần export đó**: lựa chọn "Nhanh" đã nhớ (mục 9 "Lựa chọn & mặc định") **không** bị đổi; lần sau vẫn thử phần cứng trước.
       - Chỉ tiêu tốc độ của lần export có chuyển: không áp chỉ tiêu "Nhanh" (mục 6); áp chỉ tiêu "Chất lượng cao" (mục 9) cho phần còn lại.
       - Bộ mã hoá phần mềm cũng lỗi → dừng, xoá file dở, báo lỗi dễ hiểu, cho thử lại (mục 8).
       - Ghi chú cho Dev (PM chuyển): engine phải phát sự kiện/ghi kết quả "đã chuyển bộ mã hoá" để FE hiển thị; giữ `allowFallback: true` là đúng yêu cầu. Case TC-F-023-30 cần sửa kỳ vọng (Tester).
     - Given chế độ "Chất lượng cao" với cấu hình rất nặng (ví dụ 4K60 trên mobile), Then được phép export nhưng cảnh báo thời gian dài trước khi bắt đầu; nếu thiết bị không đủ bộ nhớ thì vô hiệu lựa chọn kèm lý do.
   - **Nhất quán đa nền tảng (NFR-08, G4):** với cùng chế độ và cùng mức chất lượng, kết quả trên 4 nền tảng khác biệt không nhận thấy bằng mắt; chế độ "Nhanh" được phép khác nhau nhỏ về nén giữa các nền tảng do phần cứng khác nhau. *(Làm rõ 2026-12-07 — đề xuất BA, PRD NFR-12:)* "không nhận thấy bằng mắt" = VMAF giữa bản của hai nền tảng **≥ 95** (chế độ Chất lượng cao) / **≥ 93** (chế độ Nhanh), cùng thời lượng ± 1 khung.

## Quy tắc nghiệp vụ & giới hạn
- Độ phân giải export không phụ thuộc độ phân giải preview.
- **Không** thêm watermark của app và **không** giới hạn độ phân giải ở mọi giai đoạn: app dùng nội bộ team, không thu phí (chủ dự án chốt 2026-12-04 — Q-05, Q-F023-1). Logo/watermark của creator là F-046.
- Bitrate cụ thể của từng mức chất lượng do Dev đề xuất, BA/chủ dự án duyệt (cần đảm bảo nằm trong giới hạn khuyến nghị của các nền tảng đăng).
- Chỉ export 1 file tại một thời điểm (MVP). Xuất lô clip con (F-074) xuất **lần lượt** từng file — không trái quy tắc này.
- **Ràng buộc giấy phép (bắt buộc ghi nhận):** x264/x265 dùng giấy phép GPL. Tuỳ chọn "Chất lượng cao" **chỉ hợp lệ vì app dùng nội bộ team, không phân phối ra ngoài** (chủ dự án chốt 2026-12-04 — PRD NFR-11). Nếu app được phân phối ra ngoài team/công khai/thương mại, phải rà soát lại giấy phép (gỡ tuỳ chọn hoặc tuân thủ GPL) **trước** khi phân phối. Bộ mã hoá phần cứng của hệ điều hành (chế độ "Nhanh") không có ràng buộc này. Dev BE ghi vào ADR danh sách thành phần bên thứ ba và giấy phép.
- Trong khi export không được chỉnh sửa dự án (hoặc chỉnh sửa không ảnh hưởng tới file đang xuất).

## Trường hợp biên & lỗi
- Dự án thời lượng 0: nút export không khả dụng.
- Dự án có clip thiếu file: theo F-001 mục 6.
- Dự án dài 4 giờ export 1080p: phải hoàn thành không crash, dung lượng file > 4 GB vẫn hợp lệ.
- Clip nguồn có fps khác nhau trong cùng dự án: quy về fps export.

## Phụ thuộc
- F-003 (tỉ lệ), F-007 (khớp preview), F-001 (thiếu file), mọi tính năng dựng. F-074 (xuất lô clip con) dùng lại mục 1–9 và 8a. (F-047 chia sẻ MXH trực tiếp đã chuyển "Won't" — chia sẻ qua hệ điều hành ở mục 3 là đủ cho app nội bộ.)

## Câu hỏi mở
- *(Đã trả lời 2026-12-04)* Q-F023-1: không watermark app, không giới hạn độ phân giải (app nội bộ).
- Q-F023-2: Có cần xuất HEVC (file nhỏ hơn), chỉ xuất audio (MP3/WAV), xuất ảnh khung hình (PNG), xuất file phụ đề (SRT) ở MVP?
- *(Đã trả lời 2026-12-05)* ~~Q-F023-3: Có cần xuất hàng loạt (nhiều dự án/nhiều clip highlight trong một lần) — hữu ích cho P2?~~ → **Có**, xuất các clip con của một dự án có danh sách chọn — F-074. (Xuất nhiều **dự án** một lần: chưa có yêu cầu.)
- Q-F023-4: Mobile: lưu vào album riêng mang tên app hay album chung? *(Bổ sung 2026-12-05: với F-074 tên file theo title — thư viện ảnh có thể không hiện tên file; có cần lưu thêm vào "Tệp" để giữ tên không?)*
- ~~Q-F074-5 (xem F-074): chấp nhận phương án dự phòng "tạm dừng an toàn + tự tiếp tục" nếu iOS không chạy nền trọn vẹn?~~ **Đã trả lời 2026-12-05:** chấp nhận — iPhone dùng tạm dừng + tự tiếp tục cho mọi bản iOS (mục 8a).
- *(Đã trả lời 2026-12-04)* Bộ mã hoá: có hai chế độ Nhanh (phần cứng, mặc định) / Chất lượng cao (x264/x265); GPL chấp nhận vì app nội bộ.
- *(Đã chốt 2026-12-07)* Bộ mã hoá phần cứng lỗi khi xuất: tự chuyển sang mã hoá phần mềm, báo rõ (mục 9). iPhone bị hệ điều hành tắt khi đang tạm dừng xuất: lần mở sau hỏi "Tiếp tục / Huỷ" (mục 8a).
- Q-F023-5 *(thu hẹp 2026-12-05 — Android là nền tảng phụ, được phép thiếu; nay chỉ còn hỏi cho iPhone)*: "Chất lượng cao" có cần trên **mobile** không, hay chỉ desktop? (Đề xuất BA: có trên cả 4 nền tảng, chỉ tiêu tốc độ mục 9.) Chỉ tiêu tốc độ/chất lượng mục 9 anh thấy phù hợp không?
