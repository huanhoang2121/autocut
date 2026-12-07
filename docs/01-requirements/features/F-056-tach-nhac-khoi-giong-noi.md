# F-056 Tách nhạc khỏi giọng nói (giữ giọng, bỏ/giảm nhạc)
Ưu tiên: Should | Giai đoạn: MVP (mốc M3) *(có điều kiện: spike → vòng tối ưu → mới quyết lùi v2 — chủ dự án đồng ý 2026-12-04)* | Trạng thái: Ready

> Ghi chú: tính năng bổ sung theo yêu cầu chủ dự án (2026-12-04) về nhạc bản quyền trong clip highlight. Cần **AI tách nguồn âm thanh** (tách một track âm thanh trộn sẵn thành các thành phần: giọng nói, nhạc, phần còn lại). Đây là phần **rủi ro kỹ thuật cao nhất** của nhóm nhạc bản quyền (F-055–F-061) ở MVP. F-061 (phân biệt người nói với ca sĩ) rủi ro còn cao hơn và được để v2.
> - Xếp **Should, MVP M3, có điều kiện** (không chặn phát hành MVP) — **chủ dự án đồng ý 2026-12-04** theo hướng *"làm thử nghiệm (spike) rồi tối ưu thêm"*. Trình tự quyết định:
>   1. **Spike** (nên bắt đầu từ M1/M2): đo chất lượng/thời gian theo mục 6–7 trên thiết bị tham chiếu.
>   2. Nếu spike chưa đạt: **một vòng tối ưu** (đổi/tinh chỉnh mô hình, tối ưu tốc độ…), đo lại. Dev đề xuất thời lượng vòng tối ưu, PM chốt trong kế hoạch.
>   3. Chỉ khi sau vòng tối ưu vẫn không đạt mới **lùi sang đầu v2** (kéo theo phạm vi "Chỉ giọng" của F-051; MVP vẫn có F-055 làm phương án thủ công, và F-051 dùng dự phòng tắt toàn bộ âm clip tại vùng).
> - **Chạy trên thiết bị, offline** (chủ dự án chốt 2026-12-04). Còn mở: Q-15b (chấp nhận chỉ desktop nếu mobile chậm), Q-15c (F-057 lên MVP — đề xuất không), Q-16 (dữ liệu mẫu; ưu tiên **sạch nhạc** hay **giọng tự nhiên**).
> - **Cập nhật 2026-12-04:** công nghệ tách nguồn này còn được dùng cho phạm vi **"Chỉ giọng"** của vùng tắt tiếng từ cấm (F-051 mục 4b) — chỉ bỏ giọng tại chỗ nói tục, giữ nhạc/tiếng game. Nếu F-056 lùi sang v2, phạm vi Chỉ giọng lùi theo.
> - Mọi số liệu là **đề xuất của BA**, phải hiệu chỉnh sau spike/vòng tối ưu và bộ dữ liệu mẫu (Q-16). Thiết bị tham chiếu: PRD mục 6.1.
> - **Cập nhật 2026-12-05 (Đã chốt 2026-12-05 — ưu tiên nền tảng):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ, **được phép thiếu** tính năng này trên bản Android (báo rõ "chưa hỗ trợ trên Android"; F-051 dùng dự phòng Toàn bộ âm clip). Cột "Mobile — đo trên Galaxy S20 FE (và iPhone 15 Pro Max)" ở mục 7 nay **bắt buộc trên iPhone 15 Pro Max**, **mục tiêu mềm trên S20 FE** (PRD mục 6.1 bản 0.13). Kết quả spike/vòng tối ưu quyết định MVP **chỉ xét 3 nền tảng chính**; S20 FE chậm không còn là lý do lùi F-056 sang v2. Q-15b thu hẹp về iPhone. Câu chữ gốc giữ nguyên để lưu lịch sử.

## Bối cảnh
- Trong clip highlight, nhạc bản quyền thường phát **dưới giọng streamer** suốt clip, trộn chung một track. Tắt cả đoạn (F-055) làm mất giọng — không chấp nhận được với đoạn có lời nói quan trọng.
- Nhu cầu: **giữ giọng nói** (và tuỳ chọn giữ tiếng game/hiệu ứng), **bỏ hoặc giảm phần nhạc**, cho cả clip hoặc chỉ một vùng.
- Kỹ thuật tách nguồn có thể để lại **lỗi âm** ở giọng: méo, tiếng "lọc nước"/kim loại, giọng bị khuyết, nhạc còn sót (đặc biệt nhạc có lời hát). Người dùng cần **nghe so sánh A-B** để quyết định có dùng kết quả hay không.
- Cùng công nghệ được dùng cho F-051 mục 4b (chỉ tắt giọng tại vùng từ cấm, giữ tiếng game — yêu cầu của chủ dự án 2026-12-04) và có thể giúp F-053/F-054 (nhận dạng/tìm biên từ trên giọng đã tách, ít bị nền ồn — cơ hội, không bắt buộc).

## Thuật ngữ
- **Thành phần (stem):** một trong 3 phần sau khi tách: **Giọng nói** (lời nói, kể cả lời hát nếu có — xem trường hợp biên), **Nhạc** (nhạc cụ/nhạc đệm), **Còn lại** (tiếng game, hiệu ứng, tiếng ồn, mọi thứ không thuộc hai phần trên). Cách chia cụ thể do Dev chọn theo mô hình, nhưng giao diện người dùng thể hiện 3 phần này.
- **Hiệu ứng tách nhạc:** thiết lập gắn với một clip có âm thanh, gồm **phạm vi** (cả clip hoặc các vùng) và **mức của từng thành phần** (0–100%).
- **Xử lý:** bước chạy AI để tạo các thành phần; kết quả được lưu đệm để phát/xuất mà không phải chạy lại.
- **Trộn chuyển (crossfade) mép vùng:** đoạn chuyển dần giữa âm gốc và âm đã tách ở mép vùng.

## User stories
- Là editor highlight, tôi muốn bỏ nhạc nền bản quyền khỏi clip nhưng vẫn giữ giọng streamer, để clip đăng được mà không mất nội dung.
- Là editor highlight, tôi muốn giữ lại tiếng game/hiệu ứng (hoặc bỏ luôn nếu chúng lẫn nhạc), tuỳ clip.
- Là editor, tôi muốn chỉ tách trong một vùng có nhạc, phần còn lại giữ âm gốc để chất lượng tự nhiên nhất.
- Là editor, tôi muốn nghe so sánh trước/sau (A-B) và nghe riêng từng thành phần để biết kết quả có dùng được không.
- Là editor, tôi muốn biết trước mất bao lâu và vẫn làm việc khác trong lúc chờ.
- Là editor, sau khi bỏ nhạc tôi muốn bấm "thay nhạc" để lấp bằng nhạc tôi có quyền dùng.

## Luồng chính
1. Chọn clip (hoặc một/nhiều vùng trên sóng âm, hoặc đoạn do F-057 đề xuất) → chọn "tách nhạc".
2. Chọn thiết lập sẵn hoặc mức từng thành phần → xem ước tính thời gian → bắt đầu xử lý.
3. Xử lý chạy nền, có tiến độ; xong thì clip phát bằng âm đã tách theo mức đã chọn.
4. Nghe A-B, nghe riêng từng thành phần, chỉnh mức; giữ hoặc gỡ hiệu ứng.
5. Tuỳ chọn "thay nhạc" (F-055 mục 5).

## Acceptance criteria (Given/When/Then)
1. **Phạm vi áp dụng**
   - Given clip video có âm thanh (chưa tách) hoặc clip audio, Then áp dụng được hiệu ứng tách nhạc cho **cả clip** hoặc cho **một hoặc nhiều vùng** trên clip (vùng chọn bằng kéo trên sóng âm/đánh dấu điểm đầu-cuối như F-055 mục 1, hoặc từ F-057).
   - Vùng tách nhạc: tối thiểu **1,0 giây**, tối đa bằng phần đang dùng của clip; các vùng tách nhạc chồng/chạm nhau trên cùng clip được gộp.
   - Given chọn nhiều clip, When áp dụng, Then mỗi clip nhận hiệu ứng cùng thiết lập; xếp hàng xử lý lần lượt; toàn bộ là 1 bước undo.
   - Chỉ xử lý **phần đang dùng** của clip (sau trim) cộng tối đa **2 giây đệm** mỗi bên; không xử lý cả nguồn dài (ví dụ clip 60 giây từ nguồn 3 giờ chỉ xử lý ~64 giây).
   - Clip ảnh/text/video không tiếng: không khả dụng.
2. **Mức thành phần & thiết lập sẵn**
   - Mỗi thành phần (Giọng nói / Nhạc / Còn lại) có mức **0–100%**, bước 5%.
   - Thiết lập sẵn: **"Bỏ nhạc"** = 100 / 0 / 100 (**mặc định**); **"Chỉ giữ giọng"** = 100 / 0 / 0; **"Giảm nhạc"** = 100 / 20 / 100.
   - Given đã xử lý xong, When đổi mức thành phần, Then nghe thay đổi trong ≤ **300 ms** (không xử lý lại); 1 bước undo khi thả tay.
   - Given đặt cả 3 thành phần = 100%, Then âm phát ra tương đương âm gốc (sai khác do tách không phải mục tiêu kiểm thử chặt; Dev ghi chú mức sai khác đo được).
3. **Xử lý, tiến độ, huỷ**
   - Given bắt đầu, Then hiển thị **ước tính thời gian trước khi chạy** (cho người dùng xác nhận nếu ước tính > 2 phút), tiến độ %, thời gian còn lại, nút huỷ.
   - Huỷ: không thay đổi dự án (hiệu ứng không được thêm, hoặc trở về trạng thái trước nếu đang xử lý lại).
   - Trong lúc xử lý, người dùng vẫn xem preview, thao tác timeline và làm việc trên clip khác; clip đang xử lý phát **âm gốc** và có chỉ báo "đang tách nhạc".
   - Given người dùng trim/xoá clip đang xử lý, Then phần xử lý của clip đó bị huỷ hoặc điều chỉnh theo phần dùng mới; không crash, không áp dụng sai vị trí.
   - Mobile: chuyển app sang nền thì được phép tạm dừng; quay lại tiếp tục hoặc báo cần chạy lại.
   - Đóng app khi đang xử lý: mở lại dự án thì hiệu ứng ở trạng thái "chưa xử lý xong" và cho chạy tiếp.
4. **Nghe thử A-B & nghe riêng**
   - Given clip đã xử lý, When bật/tắt "so sánh với gốc" trong lúc đang phát, Then chuyển giữa âm gốc và âm đã tách **tại đúng vị trí đang phát**, thời gian chuyển ≤ **150 ms**, không dừng phát, không lệch vị trí.
   - Có chế độ **nghe riêng** từng thành phần (solo Giọng / Nhạc / Còn lại) để kiểm tra nhạc còn sót trong giọng; chỉ ảnh hưởng nghe thử, không ảnh hưởng export.
   - Desktop có phím tắt cho A-B (Designer quyết).
   - Given vùng tách nhạc, When nghe thử vùng, Then phát từ 2,0 giây trước mép đầu tới 2,0 giây sau mép cuối (vùng > 10 giây: như F-055 mục 7).
5. **Mép vùng**
   - Given tách theo vùng, Then tại mỗi mép vùng có trộn chuyển giữa âm gốc và âm đã tách, mặc định **200 ms** (nằm **bên ngoài** vùng, để bên trong vùng nhạc đã được bỏ đầy đủ), chỉnh **0–1000 ms**, bước 50 ms.
   - Không có bước nhảy mức âm tức thời > 6 dB giữa 2 mẫu liền kề do việc chuyển gây ra; không có tiếng click nghe thấy được.
6. **Thời gian xử lý** (đề xuất, chạy trên thiết bị; mô hình đóng gói sẵn trong app nên không có bước tải mô hình). Số liệu đặt theo máy yếu nhất mỗi nhóm; máy mạnh hơn cùng nhóm cũng phải đạt.
   | Độ dài âm thanh | Desktop — đo trên laptop i5-1135G7 (và MacBook Pro M1) | Mobile — đo trên Galaxy S20 FE (và iPhone 15 Pro Max) |
   |---|---|---|
   | 90 giây (clip highlight) | ≤ **45 giây** | ≤ **3 phút** |
   | 10 phút | ≤ **5 phút** | ≤ **20 phút** (hoặc chỉ hỗ trợ desktop ở MVP — Q-15b) |
   - Tối đa một lần xử lý: ≥ **30 phút** tổng âm thanh trên desktop tham chiếu, ≥ **10 phút** trên mobile tham chiếu; vượt thì báo và gợi ý chia nhỏ.
   - Kết quả spike và vòng tối ưu được báo theo **từng thiết bị** trong 4 thiết bị tham chiếu.
7. **Chất lượng** (đề xuất; đo trên 2 bộ dữ liệu)
   - **Bộ tổng hợp:** giọng nói sạch tiếng Việt + nhạc đã biết (có lời và không lời) + tiếng game, trộn với nhạc ở mức **−6, −12, −18 dB** so với giọng. Với thiết lập "Bỏ nhạc":
     - Năng lượng nhạc còn lại giảm ≥ **20 dB** với nhạc không lời, ≥ **15 dB** với phần nhạc đệm của nhạc có lời, trong ≥ 90% mẫu.
     - Mức giọng nói sau tách lệch ≤ **±1 dB** so với giọng gốc (không bị nhỏ đi rõ rệt).
     - Chỉ số độ sạch của giọng (Dev chọn thước đo chuẩn ngành, ghi trong ADR) đạt ngưỡng Dev đề xuất sau spike; BA rà soát cùng chủ dự án.
   - **Bộ thật (Q-16):** ≥ 20 clip highlight có nhạc bản quyền. Chủ dự án + ít nhất 2 người nghe đánh giá: ≥ **80%** clip được đánh giá "giọng rõ, dùng được để đăng"; ≤ **10%** clip có lỗi âm rõ rệt (méo, "tiếng nước", giọng khuyết).
   - **Đồng bộ:** âm đã tách lệch thời gian so với âm gốc ≤ **5 ms** trên toàn clip (không lệch khẩu hình).
8. **Đi theo clip & bộ nhớ đệm**
   - Hiệu ứng và vùng tách nhạc gắn với **vị trí trong nguồn** của clip; đi theo khi di chuyển, split, trim, đổi tốc độ, nhân bản, tách audio, xoá/undo — như F-051 mục 7. Đổi tốc độ **không** cần xử lý lại.
   - Given trim kéo dài clip ra ngoài phần đã xử lý, Then phần mới phát âm gốc, có chỉ báo "chưa tách nhạc" và thao tác "xử lý phần còn thiếu".
   - Kết quả xử lý được lưu đệm để mở lại dự án không phải xử lý lại. Có hiển thị dung lượng đệm và thao tác dọn; khi đệm bị xoá thì hiệu ứng vẫn còn và hiển thị "cần xử lý lại".
   - Given cùng một đoạn nguồn đã được xử lý (ví dụ hai clip cắt chồng nhau từ cùng nguồn), Then dùng lại kết quả, không xử lý lại phần trùng.
9. **Undo, gỡ bỏ**
   - Mỗi thao tác là 1 bước undo: áp dụng hiệu ứng (cho 1 hoặc nhiều clip); đổi mức/thiết lập sẵn; thêm/xoá/kéo mép vùng tách; gỡ hiệu ứng. Bản thân việc chạy xử lý không phải bước undo (undo việc áp dụng thì kết quả đệm vẫn giữ để redo không phải xử lý lại).
   - Gỡ hiệu ứng → clip trở về âm gốc (phi phá huỷ, NFR-07).
10. **Export**
    - Given dự án có hiệu ứng tách nhạc đã xử lý xong, When export, Then âm thanh khớp preview (cùng mức thành phần, cùng mép vùng ±5 ms).
    - Given còn clip có hiệu ứng **chưa xử lý xong**, When export, Then hỏi: **chờ xử lý xong rồi xuất** (mặc định) / **xuất với âm gốc ở phần chưa xử lý** (cảnh báo nhạc bản quyền vẫn còn) / huỷ.
11. **Mạng, quyền riêng tư, mô hình**
    - Chạy **trên thiết bị**: hoạt động khi không có mạng; không gửi âm thanh lên máy chủ. Mô hình tách nguồn **đóng gói sẵn trong app** (chủ dự án chốt 2026-12-04 — PRD NFR-05, NFR-10): app vừa cài, chưa từng có mạng vẫn tách được; không có bước tải mô hình. Thiếu dung lượng lưu/bộ nhớ khi chạy thì báo rõ, không crash; tệp mô hình thiếu/hỏng → báo "cần cài lại/cập nhật app".
    - Thiết bị không đủ khả năng (dưới cấu hình tối thiểu Dev xác định, trong khung cấu hình tối thiểu của PRD NFR-01): tính năng hiện nhưng báo không hỗ trợ trên thiết bị này.
12. **Lưu ý bản quyền**: hiển thị thông báo lưu ý giống F-055 mục 8 khi dùng lần đầu, bổ sung câu: *"Kết quả tách có thể còn sót nhạc, nhất là lời hát. Hãy nghe lại trước khi đăng."* (câu chữ do team duyệt, không cần pháp lý — Q-17b).
13. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
    - **m1 — vùng tách ngắn hơn 1,0 giây:** app **nới** vùng thành 1,0 giây (nới đều hai bên, không vượt mép clip; sát mép clip thì nới vào trong), giống F-055; báo nhỏ "Đã nới vùng lên 1 giây".
    - **m7 — "chỉ số độ sạch giọng":** Dev BE ghi thước đo khách quan (ví dụ mức cải thiện SI-SDR của thành phần giọng/nhạc so với bản trộn trên bộ tổng hợp) và ngưỡng đạt trong ADR-005 **sau spike, trước vòng tối ưu**; BA đưa ngưỡng đó vào mục 7 khi có. Đánh giá nghe theo PRD mục 6.3. Q-15b (mobile) và Q-16 (ưu tiên sạch nhạc hay giọng tự nhiên) vẫn chờ chủ dự án.

## Quy tắc nghiệp vụ & giới hạn
- Thứ tự xử lý âm của một clip: **tách nhạc + trộn thành phần** → âm lượng clip (F-014) → vùng tắt tiếng/vùng nhạc (F-051/F-055) → trộn các track.
- Vùng tắt tiếng từ cấm (F-051) mặc định phạm vi **Chỉ giọng**: trong vùng chỉ thành phần Giọng nói bị xử lý, Nhạc và Còn lại giữ nguyên (F-051 mục 4b; chủ dự án 2026-12-04). Vùng tự chạy tách cho đoạn vùng ± 2 giây nếu clip chưa có hiệu ứng F-056; kết quả tách dùng chung bộ nhớ đệm mục 8 (đoạn đã tách không tách lại).
- F-053/F-054 có thể dùng thành phần giọng đã tách để tăng độ chính xác (Dev quyết; không bắt buộc).
- Phi phá huỷ; file nguồn không đổi.
- Một clip chỉ có 1 hiệu ứng tách nhạc (với 1 bộ mức thành phần cho mọi vùng của clip đó) ở MVP.

## Trường hợp biên & lỗi
- **Nhạc có lời hát (giới hạn đã biết):** F-056 **không phân biệt** giọng ca sĩ với giọng người đang nói — giọng hát rơi vào thành phần "Giọng nói" và **được giữ lại** → vẫn có nguy cơ bị nhận diện bản quyền, và khi "thay nhạc" thì giọng ca sĩ vẫn chồng lên nhạc mới. Không đặt chỉ tiêu loại bỏ lời hát ở F-056; lưu ý ở mục 12. Cách xử lý: dùng F-055 (tắt/thay) cho đoạn chỉ có nhạc/hát; nhu cầu "giữ người nói, bỏ ca sĩ" được đặc tả riêng ở **F-061** (dùng hồ sơ giọng F-060, v2).
- Streamer hát theo nhạc: giọng hát được giữ như giọng nói (đúng hành vi).
- Clip không có nhạc: xử lý xong kết quả gần như âm gốc; không báo lỗi.
- Clip không có giọng (chỉ nhạc + game): "Bỏ nhạc" giữ lại tiếng game; hợp lệ.
- Âm thanh mono, sample rate thấp (ví dụ 22,05 kHz), bị nén nặng: vẫn xử lý; chất lượng có thể thấp hơn — không đặt chỉ tiêu.
- Âm bị clipping/méo sẵn: chấp nhận chất lượng thấp hơn.
- Clip bị thiếu file nguồn: không xử lý được; kể cả khi còn đệm, clip vẫn không export được (theo F-002/F-023); hiệu ứng giữ nguyên chờ liên kết lại.
- Hết dung lượng lưu trữ trong lúc xử lý: dừng, báo rõ, dự án không hỏng.

## Ngoài phạm vi
- Nhận diện bài hát/kiểm tra bản quyền (Q-17, xem xét v3).
- Phân biệt giọng người nói với giọng ca sĩ / tách riêng từng người nói: thuộc **F-061** (v2).
- Tách từng nhạc cụ.
- Đảm bảo video không bị nền tảng đánh dấu bản quyền.

## Phụ thuộc
- F-005 (sóng âm, chỉ báo trạng thái trên clip), F-014, F-051 (mô hình vùng, đi theo clip), F-055 (chọn vùng, "thay nhạc"), F-006, F-007, F-023, F-001.
- Được mở rộng bởi: F-061 (giữ giọng người nói, bỏ giọng ca sĩ — dùng chung bước tách và luồng A-B).
- Liên quan: F-057 (áp dụng hàng loạt cho đoạn "nói + nhạc"), F-058/F-059 (nguồn nhạc cho "thay nhạc"), F-038 khử ồn (có thể dùng chung nền tảng AI âm thanh), F-053/F-054.
- Được dùng bởi: F-051 mục 4b (phạm vi Chỉ giọng của vùng từ cấm).
- Quyết định kiến trúc: mô hình chạy trên thiết bị, cấu hình tối thiểu — ADR của Dev BE.

## Câu hỏi mở
- *(Đã trả lời 2026-12-04)* Chạy trên thiết bị, offline.
- *(Đã trả lời 2026-12-04)* Q-15a: đồng ý Should MVP M3 có điều kiện; spike → vòng tối ưu → vẫn không đạt mới lùi v2.
- Q-15b (còn mở): chấp nhận ở MVP **chỉ hỗ trợ desktop** (mobile làm sau) nếu sau vòng tối ưu mobile vẫn quá chậm trên ~~Galaxy S20 FE~~ **iPhone 15 Pro Max** *(thu hẹp 2026-12-05: Android là nền tảng phụ, được phép thiếu tính năng này — câu hỏi nay chỉ còn cho iOS)*?
- Q-16 (chung, còn mở): bộ dữ liệu mẫu clip có nhạc bản quyền (có cả nhạc có lời + streamer nói chồng) và khi phải chọn thì ưu tiên **sạch nhạc** hay **giọng tự nhiên** — cần để chốt hướng tối ưu sau spike.
