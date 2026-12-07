# F-036 Phụ đề tự động tiếng Việt
Ưu tiên: Must | Giai đoạn: MVP (mốc M3) | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ — được phép **thiếu** tính năng AI nặng như tính năng này trên bản Android (khi thiếu phải báo rõ "chưa hỗ trợ trên Android"; danh sách tối thiểu của bản Android — Q-33). Chỉ tiêu ghi "đo trên Galaxy S20 FE"/"mobile tham chiếu" đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên iPhone 15 Pro Max (và desktop tham chiếu), **mục tiêu mềm** trên Galaxy S20 FE. Câu chữ gốc giữ nguyên để lưu lịch sử.

> Ghi chú: chủ dự án chốt **đưa vào MVP** (Q-01, 2026-12-04); nhận dạng giọng nói chạy **offline trên thiết bị** (Q-02). Dùng chung nền tảng nhận dạng có mốc thời gian từng từ với F-053. Yêu cầu mới của chủ dự án: **từ tục trong phụ đề mặc định thay bằng chữ "piu"**, mỗi âm tiết một "piu" (mục 7).
> Mọi số liệu là **đề xuất của BA**, phải hiệu chỉnh khi có bộ dữ liệu mẫu (Q-14). Thiết bị tham chiếu: PRD mục 6.1.

> **Cập nhật 2026-12-04 (từ skill của chủ dự án):** thêm **lọc câu ảo giác** của bộ nhận dạng (mục 13) và **từ điển tên riêng** theo creator (mục 14). Ghi nhận: highlight talkshow của chủ dự án **không có phụ đề chạy**, chỉ có một dòng chữ câu hỏi (F-063 mục 10); vlog của chủ dự án **không có chữ trên màn hình**. Phụ đề vẫn cần cho P3 và cho phân tích (F-053, F-063, F-068).

## Bối cảnh
- P2 (highlight) và P3 (talkshow) cần phụ đề tiếng Việt cho gần như mọi video; gõ tay là thao tác tốn thời gian nhất.
- Nhu cầu: app nghe và tạo phụ đề có dấu, chia đoạn hợp lý, đúng thời gian; người dùng sửa nhanh, đặt style một lần cho cả phụ đề; xuất kèm video (chữ in trên hình) hoặc file SRT.
- Clip highlight có từ tục đã được tắt tiếng (F-051/F-053/F-054); chữ trong phụ đề tại đó cũng phải được che, mặc định bằng "piu".

## Thuật ngữ
- **Track phụ đề:** track chứa các đoạn phụ đề của dự án (Designer quyết cách hiển thị trên timeline).
- **Đoạn phụ đề:** một khối chữ hiển thị trong một khoảng thời gian (thời điểm đầu, cuối, văn bản 1–2 dòng).
- **Từ có mốc:** mỗi từ trong đoạn có mốc đầu/cuối do bộ nhận dạng cung cấp; dùng cho che chữ, cho F-053 và F-065.
- **Chữ thay thế:** chuỗi dùng để che một âm tiết tục trong phụ đề; mặc định "piu".
- **Văn bản gốc / văn bản hiển thị:** văn bản gốc là chữ nhận dạng hoặc người dùng sửa; văn bản hiển thị là văn bản gốc sau khi áp che chữ.

## User stories
- Là editor talkshow, tôi muốn bấm một lần để app tạo phụ đề tiếng Việt có dấu cho toàn bộ video 30 phút.
- Là editor highlight, tôi muốn phụ đề clip dọc ngắn gọn mỗi lần một dòng, chữ to, dễ đọc.
- Là editor, tôi muốn sửa chữ sai, gộp/tách đoạn và kéo thời gian đoạn ngay trên timeline.
- Là editor, tôi muốn đặt style (font, màu, viền, nền, vị trí) một lần cho toàn bộ phụ đề.
- Là editor highlight, tôi muốn từ tục trong phụ đề tự biến thành "piu", khớp với chỗ đã tắt tiếng, để video sạch cả tiếng lẫn chữ.
- Là editor, tôi muốn nhập/xuất file SRT để dùng phụ đề có sẵn hoặc đăng kèm video.

## Acceptance criteria (Given/When/Then)
1. **Phạm vi tạo phụ đề**
   - Given dự án, When chọn tạo phụ đề tự động, Then chọn được phạm vi: **clip đang chọn** hoặc **toàn bộ dự án**; chỉ xử lý **phần đang dùng** (sau trim) của clip có âm thanh (+ tối đa 2 giây đệm mỗi bên để nhận dạng ổn định).
   - Mặc định **bỏ qua** clip nhạc nền (F-018), clip nhạc thay thế (F-055) và clip tắt tiếng cả clip (F-014); người dùng thêm/bỏ từng clip được trước khi chạy.
   - Given đoạn âm đã được nhận dạng (bởi F-053 hoặc lần chạy trước, **trong dự án này hoặc dự án khác trên cùng thiết bị** — mục 12) và nguồn chưa đổi, Then **không nhận dạng lại**; tạo phụ đề từ kết quả có sẵn trong ≤ **3 giây** cho 10 phút âm thanh.
   - Given dự án đã có phụ đề trong phạm vi, When tạo lại, Then hỏi: **thay thế** phụ đề trong phạm vi / **huỷ**; không tự ghi đè phần người dùng đã sửa khi chưa xác nhận.
2. **Nhận dạng, tiến độ, offline**
   - Hiển thị tiến độ %, thời gian còn lại, nút huỷ; huỷ thì dự án không thay đổi.
   - **Thời gian (đề xuất, trên thiết bị):** 10 phút âm thanh ≤ **3 phút** desktop tham chiếu (đo trên laptop i5-1135G7), ≤ **6 phút** mobile tham chiếu (đo trên Galaxy S20 FE); 90 giây ≤ **20 giây** desktop (i5-1135G7), ≤ **45 giây** mobile (S20 FE); MacBook Pro M1 và iPhone 15 Pro Max cũng phải đạt các mức tương ứng (cùng chỉ tiêu F-053, vì dùng chung nền tảng). Tối đa một lần chạy: ≥ **90 phút** âm thanh.
   - Chạy khi **không có mạng**; không gửi âm thanh/văn bản lên máy chủ. Mô hình nhận dạng **đóng gói sẵn trong app** (chủ dự án chốt 2026-12-04 — PRD NFR-05, NFR-10): Given app vừa cài xong, thiết bị chưa từng có mạng, When tạo phụ đề, Then chạy bình thường, không có bước tải mô hình.
   - Trong lúc chạy, người dùng vẫn xem preview và thao tác timeline (Should); clip bị trim/xoá trong lúc chạy thì kết quả của clip đó bị loại và báo cần chạy lại.
   - Mobile chuyển nền: được phép tạm dừng; quay lại tiếp tục hoặc báo cần chạy lại; không crash.
3. **Chất lượng nhận dạng** (đề xuất; đo trên bộ mẫu Q-14 có phụ đề chuẩn gõ tay)
   - **Tỉ lệ lỗi từ (WER)** ≤ **15%** với giọng nói rõ, ít nền (talkshow/podcast thu âm tốt); ≤ **25%** với clip highlight có nền game/nhạc vừa phải.
   - Đúng dấu tiếng Việt: chữ đúng nhưng sai dấu được tính là lỗi; văn bản ở dạng Unicode NFC.
   - **Thời gian đoạn:** mép đầu/cuối của đoạn lệch ≤ **200 ms** so với lúc bắt đầu/kết thúc lời nói tương ứng trong ≥ **90%** đoạn.
   - Có dấu câu cơ bản (chấm, phẩy, hỏi) và viết hoa đầu câu (Should); nếu mô hình không hỗ trợ, phụ đề vẫn hợp lệ không dấu câu.
4. **Chia đoạn**
   - Mỗi đoạn tối đa **2 dòng**; số ký tự tối đa mỗi dòng cấu hình được **10–60**; mặc định **42** với dự án 16:9/1:1/4:5 và **20** với dự án 9:16 (đề xuất, chờ xác nhận — Q-F036-1). Với 9:16 mặc định **1 dòng/đoạn**.
   - Thời lượng đoạn: tối thiểu **0,7 giây**, tối đa **7 giây** (trừ khi một từ dài hơn).
   - Ngắt đoạn ưu tiên tại: khoảng lặng ≥ **300 ms**, dấu câu, đổi người nói (nếu nhận biết được); không tách đôi một từ.
   - Các đoạn **không chồng thời gian** nhau; khoảng trống giữa 2 đoạn < **150 ms** thì kéo dài đoạn trước cho liền (tránh nhấp nháy).
5. **Sửa phụ đề**
   - Sửa văn bản một đoạn; thêm đoạn mới tại playhead; xoá đoạn; **tách** đoạn tại vị trí con trỏ chữ (thời gian chia theo mốc từ nếu có, không thì theo tỉ lệ ký tự); **gộp** 2 đoạn liền kề.
   - Kéo mép đầu/cuối đoạn trên timeline; mép hút về khung hình theo fps dự án; không kéo chồng sang đoạn bên cạnh.
   - Danh sách toàn bộ đoạn (thời điểm, văn bản); chọn một đoạn → playhead nhảy tới và phát từ đầu đoạn; desktop sửa liên tục được bằng bàn phím (Designer quyết phím).
   - **Tìm & thay thế** trong toàn bộ phụ đề (phân biệt/không phân biệt dấu tuỳ chọn).
   - Mỗi thao tác sửa là **1 bước undo** (sửa chữ tính khi rời ô sửa).
   - Sửa chữ một từ: mốc thời gian của từ đó được giữ nếu số từ không đổi; nếu số từ thay đổi, mốc các từ trong đoạn được ước lượng lại theo tỉ lệ ký tự (đánh dấu "ước lượng" cho F-053/F-065).
6. **Style**
   - Style của track phụ đề dùng thuộc tính text của F-015 (font, cỡ, màu, viền, bóng, nền chữ) và vị trí; áp dụng cho **mọi đoạn** trong 1 bước undo.
   - Vị trí mặc định: căn giữa ngang, đáy chữ cách đáy khung **15%** chiều cao (9:16) / **8%** (16:9); kéo được trên preview; hiển thị đúng dấu tiếng Việt, không bị cắt dấu trên/dưới.
   - Lưu style thành preset dùng lại giữa các dự án (Should; liên quan Q-F015-4).
7. **Che từ tục trong phụ đề ("piu")**
   - **Mặc định bật** (mức ứng dụng; tắt được).
   - **Chỗ cần che:** một từ trong phụ đề được che khi mốc thời gian của từ đó nằm **≥ 50%** trong một **vùng tắt tiếng mục đích "từ cấm"** đã áp dụng (F-051, tạo bởi F-053 hoặc F-054) **trên clip tương ứng**. Thêm/xoá/kéo mép vùng → phụ đề cập nhật theo trong ≤ **1 giây**, không cần chạy lại nhận dạng.
   - Ngoài ra, từ khớp danh sách từ cấm (F-052, cùng quy tắc khớp mục 4 của F-052) **nhưng chưa có vùng** được đánh dấu "cần xem" trong trình sửa phụ đề (không tự che), kèm thao tác "che và tắt tiếng chỗ này" (tạo vùng F-051 + che chữ, 1 bước undo).
   - **Quy tắc thay:** mỗi **âm tiết** tục được thay bằng **một** chữ thay thế, các chữ thay thế cách nhau bởi một khoảng trắng; dấu câu đứng sau từ được giữ. Ví dụ: "địt mẹ mày, nói gì vậy" → "piu piu piu, nói gì vậy". Chữ hoa đầu câu: nếu từ bị che đứng đầu câu, chữ thay thế viết hoa chữ cái đầu ("Piu").
   - **Chữ thay thế cấu hình được** (mức ứng dụng): 1–20 ký tự, không chứa khoảng trắng; mặc định "**piu**". Ví dụ đổi thành "***" → "*** *** ***".
   - Người dùng **bỏ che** hoặc **che thủ công** từng từ trong trình sửa (1 bước undo mỗi thao tác); che thủ công không tạo vùng tắt tiếng trừ khi chọn "che và tắt tiếng".
   - Văn bản gốc được giữ trong dự án (để bỏ che được); **preview, chữ in trên video và file SRT xuất ra** dùng văn bản hiển thị (đã che). Có tuỳ chọn khi xuất SRT: "xuất bản chưa che" (mặc định tắt).
   - Given F-053 quét xong và áp dụng 25 vùng, When mở phụ đề của cùng clip, Then 25 chỗ tương ứng đã hiển thị chữ thay thế, số chữ "piu" bằng số âm tiết từng chỗ.
8. **Nhập / xuất SRT**
   - **Xuất:** file SRT UTF-8, mốc thời gian theo timeline dự án (định dạng `hh:mm:ss,mmm`), sai lệch ≤ 1 ms so với timeline; tên file mặc định = tên dự án. Xuất được riêng (từ màn hình phụ đề) và cùng lúc khi export video (tuỳ chọn trong F-023 — liên quan Q-F023-2).
   - **Nhập:** file SRT UTF-8 (có/không BOM) → tạo đoạn trên track phụ đề theo thời gian timeline; nhập 2000 đoạn ≤ **2 giây**; dòng lỗi được bỏ qua và liệt kê số dòng lỗi; file không phải UTF-8 hoặc không đọc được → báo lỗi, dự án không đổi. Phụ đề nhập không có mốc từng từ (che chữ dựa trên ước lượng theo tỉ lệ ký tự).
   - Given phụ đề có sẵn tải kèm video từ link (F-062), Then nhập được như SRT.
9. **Hiển thị & export**
   - Phụ đề hiển thị trên preview đúng thời gian (lệch ≤ 1 khung theo fps dự án).
   - Export video (F-023): phụ đề được in lên hình, khớp preview (vị trí sai lệch ≤ 2 px ở 1080p; thời gian lệch ≤ 1 khung).
10. **Đi theo clip** (đề xuất BA; liên quan Q-F009-2)
    - Đoạn phụ đề tạo tự động gắn với **vị trí trong nguồn** của clip được nhận dạng: di chuyển clip → phụ đề đi theo; trim làm đoạn nằm ngoài phần dùng → đoạn bị ẩn (không mất), trim cắt một phần → đoạn rút ngắn theo; xoá clip → đoạn bị xoá theo (undo khôi phục); đổi tốc độ clip → thời gian đoạn co giãn theo tốc độ; split clip → đoạn nằm vắt qua điểm split được chia theo mốc từ.
    - Đoạn tạo tay hoặc nhập từ SRT gắn với **thời gian timeline** (không đi theo clip).
11. **Lưu**: phụ đề, văn bản gốc, mốc từ, trạng thái che lưu cùng dự án (F-001) và khôi phục đầy đủ.
12. **Bộ đệm nhận dạng mức ứng dụng** (quyết định 2026-12-04 trả lời câu hỏi của Dev BE — Q-F036-3; app nội bộ, offline)
    - **Được phép** lưu kết quả nhận dạng (văn bản + mốc từ) vào một bộ đệm **cục bộ trên thiết bị, mức ứng dụng**, dùng chung giữa mọi dự án trên thiết bị đó. Điều này **không trái** quy tắc "không lưu ra ngoài dự án" cũ: ý định của quy tắc là **không để dữ liệu rời khỏi thiết bị** (NFR-06); quy tắc đã được viết lại ở mục Quy tắc nghiệp vụ.
    - **Khoá nhận diện:** kết quả gắn với **nội dung âm thanh nguồn** (không phải đường dẫn file) + **phiên bản mô hình nhận dạng**; cách tính do Dev BE quyết (ADR). Given cùng một file nguồn (kể cả đã đổi tên/chuyển thư mục) được dùng ở dự án B sau khi đã nhận dạng ở dự án A, When tạo phụ đề ở B cho cùng đoạn, Then dùng lại kết quả theo chỉ tiêu mục 1 (≤ 3 giây/10 phút âm thanh).
    - Given nội dung file nguồn bị thay đổi, hoặc app cập nhật lên **phiên bản mô hình khác**, Then kết quả cũ trong bộ đệm **không** được dùng (nhận dạng lại).
    - Bộ đệm chỉ chứa **kết quả nhận dạng thô**; phụ đề người dùng đã sửa, trạng thái che chữ vẫn chỉ lưu trong dự án (mục 11). Dùng lại bộ đệm **không** ghi đè phần người dùng đã sửa ở dự án nào.
    - Dự án **không phụ thuộc** bộ đệm: Given xoá bộ đệm, When mở lại dự án đã có phụ đề, Then phụ đề và mốc từ vẫn đầy đủ (vì đã lưu trong dự án).
    - **Quản lý:** trong cài đặt hiển thị dung lượng bộ đệm và thao tác **xoá toàn bộ** (hỏi xác nhận). Giới hạn dung lượng mặc định **1 GB** (đề xuất BA, cấu hình được 100 MB–10 GB); vượt giới hạn thì tự xoá kết quả **lâu không dùng nhất** trước.
    - Bộ đệm **không** đi kèm khi xuất/chuyển dự án, **không** đồng bộ giữa thiết bị, **không** gửi lên máy chủ. Dùng chung cho F-053, F-065, F-060 (tự học giọng), F-063.
    - Xoá một dự án **không** bắt buộc xoá bộ đệm (dự án khác có thể đang dùng cùng nguồn).
13. **Lọc câu ảo giác của bộ nhận dạng** (bổ sung 2026-12-04 từ skill của chủ dự án)
    - Bối cảnh: trên đoạn nhạc, tiếng ồn hoặc im lặng, bộ nhận dạng hay "bịa" các câu quen thuộc như "Hãy subscribe cho kênh Ghiền Mì Gõ…", "Cảm ơn các bạn đã theo dõi", "đăng ký cho kênh", "ủng hộ kênh", "hẹn gặp lại"; có lúc rơi vào vòng lặp lặp lại cùng một câu tới hết file.
    - Có **danh sách câu ảo giác** mức ứng dụng (mặc định gồm các cụm trên; sửa/thêm được, 0–100 mục). Given đoạn nhận dạng khớp một mục trong danh sách, Then đoạn đó **không** tạo phụ đề, **không** dùng cho F-053/F-063/F-068, nhưng được ghi nhận là tín hiệu "có thể là nhạc/không lời" (F-063 mục 8).
    - **Không lặp vòng:** Given âm thanh 90 phút, Then phụ đề không có ≥ **3 đoạn liên tiếp** trùng nguyên văn cùng một câu trải dài > **20 giây** (kiểm trên bộ mẫu có đoạn nhạc dài). Nếu xảy ra lặp, phần lặp bị bỏ và vùng đó được nhận dạng lại hoặc để trống.
    - Lời nói thật trùng chữ với một mục (streamer thực sự nói "cảm ơn các bạn đã theo dõi"): chấp nhận có thể bị lọc nhầm; người dùng thêm đoạn tay. Tuỳ chọn tắt lọc cho một lần chạy.
14. **Từ điển tên riêng** (bổ sung 2026-12-04 từ skill — bộ nhận dạng nghe sai tên creator/cộng đồng/thương hiệu)
    - Mỗi mục: **dạng đúng** (1–40 ký tự, giữ chữ hoa như nhập) + 1–10 **dạng nghe nhầm** (1–5 âm tiết mỗi dạng). Từ điển thuộc **hồ sơ creator** (F-063) hoặc mức ứng dụng khi chưa có hồ sơ; tối thiểu **200 mục**.
    - Mẫu từ skill (dữ liệu cấu hình của hồ sơ creator mẫu): **PewPew** (tên streamer); **Pewnoy** ← "Pew Noi", "Piu Noi"; **POPO**; **Andipew** ← "Adipu", "Andepil", "UPU".
    - Given văn bản nhận dạng chứa một dạng nghe nhầm (khớp nguyên âm tiết, không phân biệt hoa thường, NFC), When tạo phụ đề hoặc chữ câu hỏi (F-063 mục 10) hoặc gợi ý chữ thumbnail (F-068), Then thay bằng dạng đúng; dạng đúng viết sai hoa/thường ("pewpew") cũng được chuẩn hoá thành "PewPew".
    - Sửa tên chạy **trước** che từ tục (mục 7); chữ thay thế "piu" do che từ tục sinh ra **không** bao giờ bị sửa thành tên riêng (ví dụ không biến "piu piu" thành "Pewnoy").
    - Văn bản gốc của bộ nhận dạng được giữ; sửa tên áp lên văn bản hiển thị và có thể hoàn tác từng chỗ (1 bước undo).
    - Có thao tác "áp lại từ điển" cho phụ đề đã có sau khi sửa từ điển (≤ **2 giây** cho 3000 đoạn).
    - Should: Dev được dùng từ điển làm gợi ý từ vựng cho bộ nhận dạng nếu mô hình hỗ trợ.

**Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
- **m3 — chuẩn hoá văn bản khi tính WER:** theo PRD mục 6.3 — bỏ dấu câu; không phân biệt hoa thường; **giữ dấu thanh**; NFC; số viết bằng chữ ở cả hai phía ("2" ↔ "hai"); từ tiếng Anh so theo cách viết thông dụng; tên riêng theo từ điển hồ sơ creator (mục 14); tiếng đệm ("ờ", "à", "ừm") bỏ ở cả hai phía; chữ "piu" do che từ tục được so với **từ gốc** trước khi che (WER đo trên văn bản trước bước che). Ngưỡng WER hiện có vẫn là đề xuất BA, hiệu chỉnh sau lần đo đầu trên bộ mẫu Q-14.

## Quy tắc nghiệp vụ & giới hạn
- Ngôn ngữ: tiếng Việt (MVP); giọng Bắc/Trung/Nam. Đoạn nói tiếng Anh xen kẽ: nhận dạng theo khả năng mô hình, không đặt chỉ tiêu.
- MVP: **một** track phụ đề mỗi dự án; tối thiểu **3000 đoạn**/dự án mà thao tác timeline vẫn đạt hiệu năng F-005.
- Che chữ chỉ ảnh hưởng văn bản hiển thị; không thay đổi âm thanh (âm thanh do F-051 xử lý).
- Kết quả nhận dạng dùng chung với F-053, F-065 và tự học giọng (F-060 mục 5). Kết quả nhận dạng **không rời khỏi thiết bị** (không gửi máy chủ, không đồng bộ); được lưu trong dự án và trong bộ đệm cục bộ mức ứng dụng (mục 12); chỉ ra ngoài app khi người dùng xuất SRT. *(Thay câu cũ "không lưu ra ngoài dự án trừ khi người dùng xuất SRT" — Q-F036-3, 2026-12-04.)*
- Mọi xử lý chạy trên thiết bị (NFR-05, NFR-06).

## Trường hợp biên & lỗi
- Clip không có giọng nói: chạy xong báo "không tìm thấy lời nói", không tạo đoạn, không lỗi.
- Nhiều người nói chồng: chấp nhận chất lượng thấp hơn; không tách người nói ở MVP.
- Nhạc có lời trong clip: lời hát có thể bị nhận thành phụ đề; người dùng xoá đoạn.
- Từ tục bị nhận dạng sai chữ nhưng vùng tắt tiếng đã có (F-054): vẫn bị che (vì quy tắc che theo vùng), số chữ thay thế = số âm tiết của văn bản trong phụ đề tại đó.
- Vùng tắt tiếng chỉ phủ một phần âm tiết (< 50% mốc từ): không che; người dùng che thủ công nếu cần.
- Thiết bị thiếu bộ nhớ cho mô hình: báo rõ, gợi ý phạm vi nhỏ hơn, không crash.
- Tệp mô hình trong app thiếu/hỏng (cài đặt lỗi): báo "cần cài lại/cập nhật app", không crash.
- Bộ đệm nhận dạng hỏng/không đọc được: bỏ qua bộ đệm, nhận dạng lại, không báo lỗi chặn người dùng.
- Ổ đĩa đầy khi ghi bộ đệm: bỏ qua việc ghi bộ đệm, phụ đề vẫn tạo và lưu vào dự án bình thường.
- Font không có glyph tiếng Việt: không xảy ra với font có sẵn (F-015); font tự nhập thiếu glyph → cảnh báo.

## Phụ thuộc
- F-015 (thuộc tính text, font tiếng Việt), F-005 (track), F-006, F-007, F-023 (in phụ đề, xuất SRT), F-001.
- F-051 / F-053 / F-054 (vùng từ cấm → che chữ), F-052 (danh sách từ cấm và quy tắc khớp cho "cần xem").
- Dùng chung nền tảng nhận dạng với F-053; cung cấp dữ liệu cho F-065, F-060 (tự học giọng), F-063 (phân tích video).
- Quyết định kiến trúc: mô hình nhận dạng trên thiết bị — ADR của Dev BE.

## Câu hỏi mở
- Q-F036-1: Số ký tự tối đa mỗi dòng và số dòng mặc định anh hay dùng cho clip 9:16 và 16:9? (Đề xuất: 9:16 = 1 dòng, 20 ký tự; 16:9 = 2 dòng, 42 ký tự.)
- Q-F036-2: Có cần kiểu phụ đề **làm nổi từng từ đang nói** (đổi màu/phóng to theo mốc từ) ngay MVP không? (Đề xuất: Should v2.)
- Q-F009-2 (đã có): phụ đề có co giãn theo khi đổi tốc độ clip — BA đề xuất "có" (mục 10), chờ anh xác nhận.
- Q-14 (chung): bộ dữ liệu mẫu có phụ đề chuẩn để đo WER.
- *(Đã quyết 2026-12-04)* Q-F036-3 (Dev BE hỏi): bộ đệm kết quả nhận dạng mức ứng dụng, dùng chung giữa các dự án — **được phép**, chỉ cục bộ trên thiết bị, xem/xoá được (mục 12). Chủ dự án có thể phản hồi nếu muốn khác.
