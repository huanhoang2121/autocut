# F-064 Bố cục nhiều vùng từ một clip gốc (khoanh vùng trên preview, sắp vào khung mới, preset theo creator)
Ưu tiên: Must | Giai đoạn: MVP (mốc M2) | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ. Mọi chỉ tiêu ghi "đo trên Galaxy S20 FE", "mobile" hay "cả 4 thiết bị tham chiếu" trong file này đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên MacBook Pro M1, laptop i5-1135G7, iPhone 15 Pro Max; **mục tiêu mềm** trên Galaxy S20 FE (vẫn đo và ghi, không chặn nghiệm thu). Câu chữ gốc giữ nguyên để lưu lịch sử.

> Ghi chú: yêu cầu mới của chủ dự án (2026-12-04): *"Trong 1 clip gốc, anh muốn chọn nhiều khung hình vào clip mới, anh khoanh vùng rồi gán vào ở ô preview."* Xếp **Must MVP** vì phục vụ trực tiếp đầu ra chính của P2 (highlight dọc 9:16).
>
> **Diễn giải của BA (chủ dự án xác nhận đúng 2026-12-04 — Q-19; tối đa 5 vùng/clip; facecam tròn và bố cục thay đổi theo thời gian: không yêu cầu ở MVP → v2):** video livestream thường có bố cục cố định: camera mặt streamer (facecam) ở một góc + màn hình game (+ ô chat). Người dùng **khoanh nhiều vùng chữ nhật** trên khung hình gốc ngay trong ô preview (ví dụ vùng facecam, vùng game, vùng chat); **mỗi vùng trở thành một lớp hình đồng bộ thời gian** lấy từ cùng clip nguồn; người dùng **gán/sắp các lớp vào khung hình dự án mới** (ví dụ 9:16: facecam ở trên, game ở dưới). Bố cục **lưu thành preset theo creator** để dùng lại cho video sau và áp cho nhiều clip một lần.
>
> Mọi số liệu là **đề xuất của BA**.

## Bối cảnh
- Cách làm hiện tại khi chỉ có crop (F-013) + PiP (F-031): nhân bản clip nhiều lần, mỗi bản crop một vùng, đặt lên các track khác nhau. Nhược điểm: âm thanh bị nhân lên, mỗi lần split/trim/di chuyển phải làm trên mọi bản sao, dễ lệch hình giữa các lớp; làm lại từ đầu cho mỗi clip highlight.
- Editor làm cho một số creator cố định; mỗi creator có bố cục livestream gần như không đổi → bố cục khoanh một lần, dùng lại cho mọi video sau.

## Thuật ngữ
- **Vùng nguồn:** hình chữ nhật khoanh trên khung hình gốc của clip (toạ độ theo pixel nguồn và theo % khung nguồn).
- **Lớp vùng:** hình ảnh của một vùng nguồn hiển thị trên canvas dự án; có vị trí, kích thước, bo góc, viền, thứ tự lớp.
- **Bố cục vùng:** tập các vùng nguồn + lớp vùng tương ứng gắn với **một clip** trên timeline.
- **Mẫu bố cục:** cách sắp lớp có sẵn của app (trên–dưới, PiP…), chưa gắn vùng cụ thể.
- **Preset bố cục:** bố cục vùng đã lưu (vùng theo %, lớp theo %, style, tỉ lệ khung, nền), có tên và gắn **creator**; dùng lại cho clip khác.

## User stories
- Là editor highlight, tôi muốn khoanh vùng facecam và vùng game ngay trên ô preview của clip livestream 16:9, rồi xếp facecam lên trên, game xuống dưới trong khung 9:16.
- Là editor highlight, tôi muốn bo góc và thêm viền cho lớp facecam để nhìn gọn.
- Là editor highlight, tôi muốn chọn nhanh một mẫu bố cục có sẵn (trên–dưới, PiP) thay vì kéo tay từng lớp.
- Là editor highlight, tôi muốn lưu bố cục của từng creator để video sau chỉ cần áp preset.
- Là editor highlight, tôi muốn áp preset cho 10 clip highlight cùng lúc.
- Là editor, tôi muốn khi cắt/trim/di chuyển clip thì mọi lớp vùng đi theo, không lệch nhau.

## Acceptance criteria (Given/When/Then)
1. **Vào chế độ khoanh vùng**
   - Given chọn một clip video (hoặc ảnh) trên timeline, When vào chế độ "khoanh vùng", Then ô preview hiển thị **toàn bộ khung hình gốc** của clip (không crop) tại playhead, kèm các vùng đã có.
   - Given clip đang có crop F-013, When tạo vùng đầu tiên, Then báo crop sẽ được thay bằng bố cục vùng (xác nhận; 1 bước undo); vùng đầu tiên mặc định = vùng crop cũ.
2. **Vẽ, sửa, xoá vùng**
   - Kéo chuột/ngón tay trên preview để vẽ vùng chữ nhật. Kích thước tối thiểu **5%** chiều rộng và chiều cao khung nguồn (như F-013); tối đa toàn khung.
   - Tối đa **5 vùng**/clip (chủ dự án chốt 2026-12-04). Given clip đã có 5 vùng, When vẽ hoặc nhân bản thêm vùng, Then thao tác bị chặn và báo "tối đa 5 vùng mỗi clip"; không tạo vùng thứ 6. Mỗi vùng có tên mặc định "Vùng 1", "Vùng 2"… đổi tên được (1–30 ký tự, ví dụ "Facecam", "Game", "Chat") và màu nhận diện khác nhau trên preview.
   - Sửa: kéo để di chuyển, kéo cạnh/góc để đổi kích thước; nhập số chính xác X, Y, rộng, cao theo **pixel nguồn**; hút (snap) vào mép khung nguồn và mép vùng khác (tắt được).
   - **Khoá tỉ lệ** vùng: tự do / theo ô đích của mẫu bố cục / 16:9 / 9:16 / 1:1 / 4:3 / 3:4 / 4:5.
   - Các vùng được phép chồng lên nhau trên khung nguồn. Xoá vùng; nhân bản vùng.
   - Mỗi thao tác (khi thả tay) là **1 bước undo**.
   - Cập nhật preview khi kéo ≥ **30 khung hình/giây** trên cả 4 thiết bị tham chiếu (PRD mục 6.1; máy yếu nhất: laptop i5-1135G7, Galaxy S20 FE).
3. **Gán vùng vào canvas**
   - Given đã có vùng, When kéo thả vùng (từ danh sách vùng hoặc từ preview nguồn) vào vị trí trên **canvas dự án** (preview ở tỉ lệ dự án, F-003), Then tạo lớp vùng tại vị trí thả; Designer quyết cách chuyển qua lại giữa xem "khung nguồn" và "canvas" (có thể cạnh nhau trên desktop).
   - Lớp vùng: vị trí, scale **10–500%** (giữ tỉ lệ của vùng, không méo), thứ tự lớp (đưa lên/xuống), ẩn/hiện; thao tác kéo/scale/snap/nhập số như F-013 mục 1, 5.
   - **Bo góc:** 0–200 px (tính trên canvas 1080p), bước 1 px. **Viền:** độ dày 0–20 px, màu chọn được (bảng màu như F-015).
   - Đổi hình dạng (tỉ lệ) của lớp = sửa vùng nguồn tương ứng (hai bên luôn cùng tỉ lệ).
   - Lớp vùng được kéo ra ngoài khung: cho phép, có chỉ báo (như F-013).
4. **Mẫu bố cục có sẵn**
   - Tối thiểu cho canvas **9:16**: (a) **Trên–dưới 1:1** — lớp A chiếm nửa trên, lớp B nửa dưới; (b) **Trên–dưới 1:2** — lớp A 1/3 trên, lớp B 2/3 dưới; (c) **PiP góc** — lớp B lấp đầy khung, lớp A rộng 35% chiều rộng khung đặt góc trên (cách mép 40 px ở 1080×1920); (d) **Một vùng toàn khung**. Cho canvas **16:9**: PiP góc và một vùng toàn khung. Kích thước cụ thể các ô: Designer chốt.
   - Given chọn một mẫu, Then người dùng gán vùng nào vào ô nào (mặc định theo thứ tự vùng); vùng có tỉ lệ khác ô: mặc định **lấp đầy ô** (hiển thị phần giữa vùng, phần thừa bị cắt, vùng nguồn đã vẽ **không** bị sửa), tuỳ chọn "vừa ô" (thấy trọn vùng, phần trống là nền); có lựa chọn "khoá tỉ lệ vùng theo ô" để chỉnh vùng nguồn cho khớp.
   - Áp mẫu là 1 bước undo; sau khi áp vẫn chỉnh tay từng lớp được.
5. **Nền**
   - Phần canvas không có lớp phủ hiển thị nền canvas F-004 (màu / mờ / ảnh). Với nền mờ, nguồn mờ mặc định là **toàn khung gốc** của clip.
   - *(2026-12-24 — đề xuất BA, chưa chốt: Q-F004-1)* Nền trong preset được áp thành **nền riêng của clip** nhận preset, không đổi nền chung của dự án (F-004 quy tắc 1, 8).
6. **Đồng bộ thời gian & âm thanh**
   - Mọi lớp vùng của một clip hiển thị **cùng một khung hình nguồn** tại mọi thời điểm (lệch **0 khung**) khi phát, tua, xuất.
   - Âm thanh của clip phát **một lần** (không nhân theo số lớp). Vùng tắt tiếng, tách nhạc… của clip (F-051, F-055, F-056) hoạt động như bình thường.
   - **Đi theo clip:** split → hai phần đều giữ bố cục vùng (sau split, sửa bố cục một phần không ảnh hưởng phần kia); trim, di chuyển, đổi tốc độ, nhân bản, xoá/undo → mọi lớp đi theo; không cần thao tác lại.
   - Bố cục vùng là **hằng số trong một clip** ở MVP; muốn đổi bố cục giữa chừng thì split rồi sửa phần sau. **Bố cục thay đổi theo thời gian** trong một clip: chủ dự án không yêu cầu ở MVP → **v2** (keyframe F-030).
7. **Preset bố cục theo creator**
   - Lưu bố cục vùng hiện tại thành preset: tên (1–50 ký tự, không trùng trong cùng creator), **creator** (chọn từ danh sách creator hoặc nhập mới, 1–50 ký tự), ảnh xem trước. Preset lưu vùng nguồn theo **% khung nguồn**, lớp theo **% canvas**, bo góc, viền, thứ tự lớp, tỉ lệ khung dự án, thiết lập nền.
   - Danh sách preset lọc theo creator; đổi tên, nhân bản, xoá (hỏi xác nhận); hỗ trợ tối thiểu **100 preset**. Lưu ở **mức ứng dụng** (dùng mọi dự án).
   - **Danh sách creator** ở đây là danh sách dùng chung của app (cũng dùng cho mẫu thumbnail F-066, hồ sơ creator F-063 và **preset xử lý từ tục** F-051 mục 4c — Q-27 đã chốt 2026-12-05). Mỗi creator mang được preset từ tục (piu / tắt hẳn / giảm); để trống = theo mặc định chung "piu".
   - **Áp preset** lên clip: vùng tính theo % nên đúng vị trí tương đối trên nguồn có độ phân giải khác (ví dụ preset tạo từ nguồn 1920×1080 áp lên nguồn 2560×1440 → vùng nằm cùng vị trí tương đối, sai lệch ≤ 1 px nguồn). Nguồn **khác tỉ lệ** với nguồn tạo preset (ví dụ 4:3 so với 16:9): vẫn áp, kèm cảnh báo "bố cục có thể lệch".
   - Preset có tỉ lệ khung khác dự án: hỏi **đổi tỉ lệ dự án theo preset** (F-003) hoặc **áp tương đối** theo tỉ lệ hiện tại.
   - Sửa preset **không** thay đổi các clip đã áp trước đó (clip giữ bản sao bố cục). Có thao tác "cập nhật preset từ clip này".
   - **Nhập/xuất preset** ra file để chia sẻ trong team (Should trong tính năng này): file văn bản, nhập trùng tên thì hỏi đổi tên/ghi đè/bỏ qua.
8. **Áp cho nhiều clip**
   - Given chọn nhiều clip video (cùng dự án), When áp preset (hoặc "sao chép bố cục từ clip đang chọn sang các clip khác"), Then mọi clip nhận bố cục trong **1 bước undo**; 100 clip hoàn tất ≤ **2 giây** trên cả 4 thiết bị tham chiếu.
   - Clip không phải video/ảnh trong lựa chọn bị bỏ qua, báo số clip bị bỏ qua.
   - Dựng tự động (F-063) dùng preset này khi tạo dự án từ đoạn đề xuất.
9. **Hiệu năng preview**
   - Given dự án 9:16 1080×1920 30fps, clip nguồn 1080p 30fps hoặc 60fps với **3 lớp vùng** + nền mờ + ≤ 5 text, When phát liên tục 60 giây, Then rớt ≤ **5%** khung hình, tiếng không ngắt quãng, trên cả 4 thiết bị tham chiếu (PRD mục 6.1; cùng chỉ tiêu F-007).
   - Given nguồn 1440p 60fps (file ghi livestream), Then đạt chỉ tiêu trên trên **desktop tham chiếu** (đo trên laptop i5-1135G7 và MacBook Pro M1); mobile: không rớt quá **10%** (đề xuất, đo trên **Galaxy S20 FE** — máy yếu nhất nhóm mobile; iPhone 15 Pro Max cũng phải đạt mức này).
   - Thêm lớp vùng từ cùng một clip **không được** làm hiệu năng thấp hơn chỉ tiêu trên khi tổng số lớp hình trong dự án vẫn trong giới hạn của F-007.
10. **Export & lưu**
    - Export (F-023): vị trí, kích thước, bo góc, viền của mọi lớp khớp preview (sai lệch ≤ **2 px** ở 1080p); không lệch khung giữa các lớp.
    - Bố cục vùng lưu cùng dự án (F-001) và khôi phục đầy đủ.
    - *(Làm rõ 2026-12-07 — trả lời Tester m4)* Kích thước ô của các mẫu bố cục (px trên canvas 1080×1920) do **Designer** ghi số trong `docs/02-design/`; Tester lấy số từ đó (PM chuyển). BA không đặt số để tránh quyết thay thiết kế.

## Quy tắc nghiệp vụ & giới hạn
- Phi phá huỷ: vùng chỉ là thiết lập hiển thị; file nguồn không đổi.
- Vùng nguồn tính trên khung hình **sau** khi áp xoay theo metadata của file (video quay dọc hiển thị đúng chiều trước khi khoanh).
- Lật/xoay (F-013) áp được cho từng lớp vùng (Should); MVP tối thiểu: lật ngang từng lớp (facecam bị lật gương).
- Hình tròn/hình tự do cho lớp (ví dụ facecam tròn): chủ dự án không yêu cầu ở MVP (2026-12-04) → **v2**, dùng mask F-033. Bo góc tối đa với lớp vuông cho kết quả gần tròn.
- Khác với F-031 (PiP): F-031 chồng **clip khác** lên track overlay; F-064 tạo nhiều lớp **từ cùng một clip**. Hai tính năng dùng chung thao tác biến đổi trên canvas.

## Trường hợp biên & lỗi
- Relink sang file nguồn khác độ phân giải: vùng giữ theo %; vùng vượt khung mới (do khác tỉ lệ) bị cắt vào trong khung, báo số vùng bị ảnh hưởng.
- Clip ảnh: hỗ trợ như video (khoanh vùng trên ảnh).
- Nhập file preset (mục 7) chứa hơn 5 vùng (file bị sửa tay/hỏng): từ chối nhập preset đó, báo lý do; các preset hợp lệ khác trong cùng file vẫn nhập.
- Nguồn có thanh đen (letterbox) sẵn: người dùng tự khoanh tránh; không tự nhận diện ở MVP.
- Xoá hết vùng: clip trở về hiển thị toàn khung theo fit/fill F-003.
- Đổi tỉ lệ dự án (F-003) khi clip có bố cục vùng: lớp giữ vị trí tương đối theo % canvas; lớp có thể ra ngoài khung → chỉ báo.
- Bố cục creator thay đổi giữa buổi live (streamer đổi vị trí facecam): split clip và áp preset khác cho phần sau.

## Phụ thuộc
- F-013 (crop, thao tác biến đổi), F-031 (PiP — dùng chung thao tác), F-003 (tỉ lệ khung), F-004 (nền canvas), F-007 (preview), F-008 (split/trim), F-009 (tốc độ), F-006 (undo), F-023 (export), F-001 (lưu).
- Được dùng bởi: F-063 (dựng tự động áp preset theo creator). Liên quan: F-049 (template dự án), F-033 (mask, v2), F-030 (keyframe, v2).

## Câu hỏi mở
- *(Đã trả lời 2026-12-04)* Q-19: (a) diễn giải đúng; (b) tối đa **5 vùng**/clip; (c) facecam hình tròn → v2; (d) bố cục thay đổi theo thời gian → v2.
- Không còn câu hỏi chặn. (Mẫu bố cục cụ thể theo creator có thể bổ sung khi có bộ skill — Q-04, không chặn.)

## Tình trạng cài đặt (2026-12-24, Windows)
**Đã có:** mở bằng Ctrl/⌘+B, menu chuột phải hoặc bảng Hình. Khung nguồn (đúng khung hình tại vị trí phát) và khung dự án cạnh nhau, trên điện thoại chuyển qua lại; khoanh, dời, đổi cỡ, khoá tỉ lệ, hút mép (giữ Alt để tắt), nhập số; đổi tên, nhân bản, ẩn, đổi thứ tự, đổi chỗ; bo góc, viền, lật ngang. Mỗi thao tác là một bước hoàn tác.

Mẫu: trên–dưới 1:1, trên–dưới 1:2, hai người cạnh nhau (thêm theo clip highlight mẫu), khung nhỏ góc, toàn khung. Bố cục lưu theo creator, áp cho clip đang chọn hoặc mọi clip trên track chính. Trợ lý AI dùng lệnh `layout.set`.

**Chưa có:** nền mờ và nền ảnh (chờ F-004), nền trong preset, xuất/nhập file preset, xoay từng lớp. Mẫu khung nhỏ luôn đặt góc trên trái, góc khác thì kéo tay. Chưa đo hiệu năng mục 9; dựng hình mới có trên Windows.
