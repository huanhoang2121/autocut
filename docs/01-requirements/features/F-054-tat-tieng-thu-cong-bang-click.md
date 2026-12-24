# F-054 Tắt tiếng thủ công bằng click trên sóng âm
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> Ghi chú: tính năng bổ sung theo yêu cầu chủ dự án (2026-12-04). Không phụ thuộc nhận dạng giọng nói — chỉ dựa trên **năng lượng/biên độ âm thanh** quanh điểm click, nên rủi ro kỹ thuật thấp và dùng được ngay cả khi F-053 chưa sẵn sàng. Mọi số liệu là **đề xuất của BA**.
>
> **Cập nhật 2026-12-05 (Q-27):** kiểu xử lý mặc định của vùng theo preset từ tục của creator gắn với dự án, không có thì "piu" (F-051 mục 4c).
>
> **Cập nhật 2026-12-04:** vùng tạo bằng click mặc định kiểu **Âm thay thế "piu"**, phạm vi **Chỉ giọng** (F-051 mục 4a, 4b); mỗi lần click/mở rộng = 1 âm tiết (1 tiếng "piu"). Vùng thủ công tại chỗ chưa có trong danh sách từ cấm được **ghi nhận để tự học** (F-065) — mục 9. Q-F054-1 đã trả lời: ưu tiên chỉ bỏ giọng, giữ tiếng game (qua tách nguồn).

> **Cập nhật 2026-12-04 (lần 3 — từ skill tắt tiếng talkshow của chủ dự án):** tắt tay là **bước bắt buộc** trong quy trình thật, không chỉ là "bù" cho F-053: bộ nhận dạng tham chiếu chỉ bắt được 35/64 từ chủ dự án tắt tay (buổi 11272026), buổi 11282026 chủ dự án thêm tay 18 vùng. Cách chủ dự án tắt: nhìn sóng âm, mỗi âm tiết là một "bướu", tắt **đúng bướu** của từ tục từ điểm trũng trước tới điểm trũng sau; "mẹ mày" tắt **một khối liền**. Mục 3 cập nhật ngưỡng điểm trũng **3 dB** (trước là 6 dB) và độ dài một âm tiết 0,15–0,45 giây cho khớp cách làm này. Thói quen hiện tại khi tắt tay trong app edit hiện tại: hạ âm lượng đoạn về **0,001** (coi như tắt hẳn) — xem F-051 quy tắc "mức coi như tắt".

## Bối cảnh
Nhận dạng tự động (F-053) sẽ bỏ sót: từ nói lóng, nói lắp, giọng địa phương nặng, từ không có trong danh sách, hoặc nền quá ồn. Editor nghe thấy từ đó và muốn tắt nhanh: **click/chạm vào sóng âm tại chỗ có từ**, app tự tìm điểm bắt đầu và kết thúc của từ quanh điểm click dựa trên mức năng lượng âm thanh (khoảng lặng hoặc điểm trũng hai bên), rồi tạo vùng tắt tiếng (F-051). Người dùng chỉnh lại nếu chưa chuẩn.

## Thuật ngữ
- **Điểm click:** thời điểm trên clip mà người dùng click/chạm (hoặc vị trí playhead khi dùng thao tác "tắt tiếng tại playhead").
- **Khoảng tìm kiếm:** phạm vi quanh điểm click mà app phân tích để tìm biên từ.
- **Khoảng lặng:** đoạn mức năng lượng thấp hơn đáng kể so với đỉnh lân cận, kéo dài đủ lâu.
- **Điểm trũng:** điểm năng lượng thấp cục bộ giữa hai âm tiết nói liền (không có khoảng lặng thật).
- **Vùng ước lượng:** vùng được tạo khi app không tìm thấy biên rõ ràng — được đánh dấu để người dùng kiểm tra.

## User stories
- Là editor highlight, tôi muốn click vào sóng âm tại chỗ có tiếng chửi mà app không nhận ra, để app tự tắt đúng từ đó.
- Là editor, tôi muốn nghe ngay kết quả sau khi tạo và kéo mép nếu vùng chưa bao trọn từ.
- Là editor, tôi muốn mở rộng vùng sang âm tiết bên cạnh (ví dụ đã tắt "mẹ" muốn tắt cả "mẹ mày") bằng một thao tác.
- Là editor trên điện thoại, tôi muốn đặt playhead đúng chỗ rồi bấm nút tắt tiếng, vì chạm ngón tay khó chính xác.

## Acceptance criteria (Given/When/Then)
1. **Kích hoạt**
   - Given đang ở chế độ/công cụ "tắt tiếng thủ công" (Designer quyết cách vào), When click/chạm vào sóng âm của clip có âm thanh, Then app phân tích quanh điểm click và tạo vùng tắt tiếng (F-051) với nguồn tạo "thủ công".
   - Given clip có âm thanh nằm dưới playhead, When dùng thao tác "tắt tiếng tại playhead" (desktop có phím tắt — Designer quyết), Then hoạt động như click tại vị trí playhead. Nếu nhiều clip có âm thanh tại playhead: dùng clip đang chọn; không có clip chọn thì dùng clip trên track chính, rồi tới track audio trên cùng.
   - Ngoài chế độ này, click vào sóng âm giữ hành vi chọn clip/di chuyển playhead bình thường (F-005) — không tạo vùng ngoài ý muốn.
   - Given click trúng một vùng tắt tiếng đã có, Then **chọn** vùng đó (không tạo vùng mới).
2. **Thời gian phản hồi**
   - Given bất kỳ clip nào (kể cả nguồn dài 4 giờ), When click, Then vùng xuất hiện trong ≤ **300 ms** (chỉ phân tích cục bộ quanh điểm click).
   - Sau khi tạo, tự phát nghe thử như F-051 mục 6 (từ 1,0 giây trước đến 1,0 giây sau, đã xử lý). Tự phát mặc định **bật**, tắt được trong cài đặt.
3. **Xác định biên từ — quy tắc hành vi**
   - **Đường năng lượng:** RMS theo khung **10 ms**, làm mượt trung bình 3 khung, đơn vị dB (cùng định nghĩa F-053 mục 7, để Tester dùng một công cụ đo).
   - **Khoảng tìm kiếm:** tối đa **1,0 giây** mỗi bên điểm click.
   - **Một click = một bướu (một âm tiết):** vùng là bướu năng lượng chứa điểm click, giới hạn bởi điểm trũng gần nhất mỗi bên. Điểm trũng được coi là ranh giới âm tiết khi thấp hơn đỉnh nhỏ hơn của hai bướu hai bên ít nhất **3 dB** (theo skill của chủ dự án); bướu ngắn hơn **60 ms** được gộp vào bướu kề; bướu thấp hơn bướu to nhất trong khoảng tìm kiếm quá **20 dB** coi là tiếng nền.
   - **Khoảng lặng:** nếu phía nào có khoảng lặng thật (năng lượng thấp hơn đỉnh của bướu ít nhất **15 dB**, kéo dài ≥ **40 ms**) gần hơn điểm trũng, biên phía đó là đầu khoảng lặng.
   - **Nếu không tìm thấy biên:** tạo **vùng ước lượng** dài **300 ms** căn giữa điểm click (cắt theo mép clip), đánh dấu "ước lượng" để người dùng kiểm tra.
   - **Đệm:** trước **30 ms**, sau **50 ms** (cùng mặc định F-053 mục 7; chỉnh được 0–100 ms mỗi bên, mức ứng dụng).
   - **Độ dài vùng một click:** mục tiêu **0,15–0,45 giây** (một âm tiết, theo skill); tối thiểu **80 ms**; nếu bướu tìm được dài hơn **0,6 giây** thì giữ phần 0,45 giây quanh điểm click và đánh dấu "ước lượng". Tổng vùng sau khi mở rộng/gộp tối đa **1,5 giây**.
   - Các ngưỡng (3 dB, 15 dB, 40 ms, 60 ms, 20 dB…) là điểm khởi đầu; Dev được hiệu chỉnh để đạt tiêu chí độ chính xác ở mục 4, ghi lại giá trị cuối cùng.
4. **Độ chính xác** (đo trên bộ mẫu có đánh dấu tay mốc từ, click tại điểm giữa từ ±30% độ dài từ)
   - **Từ có khoảng lặng ≥ 50 ms hai bên:** vùng bao trọn từ (mép đầu không muộn hơn 20 ms sau điểm bắt đầu từ, mép cuối không sớm hơn 20 ms trước điểm kết thúc) và mỗi mép lệch không quá **±50 ms** so với mốc tay, trong ≥ **90%** trường hợp.
   - **Từ nói liền (không có khoảng lặng):** mỗi mép lệch không quá **±80 ms** so với ranh giới âm tiết đánh dấu tay, trong ≥ **70%** trường hợp; các trường hợp còn lại phải được đánh dấu "ước lượng" hoặc người dùng chỉnh được bằng ≤ 2 thao tác kéo mép.
   - **So với cách tắt tay của chủ dự án** (bộ mẫu Q-14 lấy từ các vùng chủ dự án đã tắt): click vào giữa bướu của từ tục → vùng tạo ra khớp vùng tay (mỗi mép ±100 ms) trong ≥ **80%** trường hợp; "mẹ mày" tạo bằng 1 click + 1 lần "mở rộng phải" (hoặc 2 click liền kề) ra **đúng 1 vùng liền**.
   - **Có nền ồn (nhạc/game) thấp hơn giọng ≥ 10 dB:** đạt các tiêu chí trên với tỉ lệ giảm tối đa 10 điểm phần trăm. Nền ồn mạnh hơn: không đặt chỉ tiêu ở MVP (xem Q-F054-1).
5. **Chỉnh sau khi tạo**
   - Vùng vừa tạo ở trạng thái được chọn; kéo mép, xoá, đổi kiểu xử lý, nghe thử theo F-051.
   - **Mở rộng sang âm tiết kế bên:** Given vùng đang chọn, When chọn "mở rộng trái" hoặc "mở rộng phải", Then mép tương ứng dời tới biên của âm tiết liền kề (theo cùng quy tắc mục 3), tối đa tổng 1,5 giây; mỗi lần là 1 bước undo.
   - **Click liền kề:** Given click lần hai vào âm tiết ngay cạnh vùng vừa tạo và vùng mới chạm/chồng vùng cũ, Then gộp thành 1 vùng (F-051 mục 3).
   - **Thu hẹp:** người dùng thu hẹp bằng kéo mép (không cần thao tác riêng).
6. **Click vào chỗ không có tiếng**
   - Given điểm click nằm trong khoảng lặng (năng lượng tại ±50 ms quanh điểm click thấp hơn đỉnh trong khoảng tìm kiếm ≥ 15 dB, hoặc toàn khoảng tìm kiếm < −50 dBFS), Then **không tạo vùng**, hiển thị thông báo ngắn "không có âm tại vị trí này" kèm gợi ý click vào phần sóng âm cao hơn.
7. **Undo & export**
   - Mỗi lần click tạo vùng là **1 bước undo** (gồm cả việc gộp nếu có).
   - Vùng tạo bằng F-054 đi theo clip và có tác dụng khi export đúng như F-051.
8. **Hỗ trợ chính xác trên mobile**
   - Given mức zoom timeline mà 1 điểm chạm bao phủ > 100 ms âm thanh, When chạm tạo vùng, Then app vẫn thực hiện nhưng gợi ý phóng to để chính xác hơn (Designer quyết cách thể hiện, không chặn thao tác).
9. **Số âm tiết, kiểu xử lý, tự học**
   - Vùng tạo bằng click có N = 1; mỗi lần "mở rộng trái/phải" N +1; gộp do click liền kề → cộng N (tối đa 10) — dùng để phát đúng số tiếng "piu" (F-051 mục 4a).
   - Vùng mới nhận kiểu xử lý, phạm vi tắt, âm thay thế mặc định (mức ứng dụng, F-051); nếu dự án gắn creator có **preset từ tục** thì kiểu xử lý (và tham số kèm) lấy theo preset đó (F-051 mục 4c — Q-27 đã chốt 2026-12-05).
   - Given vùng thủ công được tạo tại chỗ **không** trùng chỗ khớp/vùng nào của F-053, Then app ghi nhận một **ứng viên tự học** theo F-065 (không hỏi chen ngang, không làm chậm thao tác click: thời gian phản hồi ở mục 2 giữ nguyên).

## Quy tắc nghiệp vụ & giới hạn
- Phân tích trên âm thanh **của clip được click** (không trộn các track khác), ở mức âm lượng gốc (không phụ thuộc âm lượng clip hay trạng thái tắt tiếng clip).
- Với clip tốc độ khác 1x: phân tích trên âm nguồn; độ dài tối thiểu/tối đa và đệm tính theo âm nguồn, hiển thị quy đổi theo tốc độ.
- Kênh stereo: phân tích trên tổng hai kênh.
- Việc tìm biên từ không cần mạng, không cần mô hình AI. Nếu clip đã có thành phần giọng đã tách (F-056 / F-051 mục 4b), Dev được dùng thành phần giọng để tìm biên chính xác hơn khi nền ồn mạnh (không bắt buộc).

## Trường hợp biên & lỗi
- Click gần mép clip: khoảng tìm kiếm bị cắt tại mép clip; vùng không vượt mép.
- Click trên clip đã tắt tiếng cả clip (F-014): vẫn tạo vùng (vùng có tác dụng khi bỏ tắt tiếng clip), có thông báo clip đang tắt tiếng.
- Âm thanh bị méo/clipping liên tục (không có biến thiên năng lượng): tạo vùng ước lượng.
- Click trong lúc đang phát: dừng phát rồi tạo vùng (hoặc tạo vùng tại điểm click, phát tiếp — Designer quyết), không lệch vị trí.
- File nguồn thiếu: không tạo được vùng, báo thiếu file.

## Phụ thuộc
- F-051 (vùng tắt tiếng), F-005 (sóng âm và zoom chi tiết), F-006, F-007.
- Bổ sung cho F-053. Cung cấp dữ liệu cho F-065 (tự học từ nhạy cảm).

## Câu hỏi mở
- *(Đã trả lời 2026-12-04)* Q-F054-1: ưu tiên chỉ bỏ giọng, giữ tiếng game/nhạc (F-051 mục 4b). Chỉ tiêu độ chính xác tìm biên khi nền ồn mạnh vẫn chưa đặt ở MVP.
- Q-F054-2: Sau khi click tạo vùng, anh muốn app **tự phát nghe thử** hay giữ im để click liên tục nhiều chỗ? (Đề xuất: tự phát, tắt được.)

## Tình trạng cài đặt (2026-12-24, Windows)
**Đã có:** phím M hoặc nút "Tắt tiếng tại đây" che âm tiết tại vị trí phát (clip mẫu: dưới 0,2 giây); nới thêm một tiếng bên trái/phải; bỏ che.

Kéo mép vùng ngay trên sóng âm: một bước hoàn tác, ngắn nhất 20 ms, dừng trước vùng kế bên; vùng quá hẹp trên màn hình thì phóng to trước. Trên màn hình cảm ứng phải chọn clip trước.

**Chưa có:** công cụ bấm thẳng lên sóng âm.
