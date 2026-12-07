# F-065 Tự học từ nhạy cảm từ thao tác tắt tiếng thủ công
Ưu tiên: Should | Giai đoạn: MVP (mốc M3) *(phần khớp theo phát âm có điều kiện — xem ghi chú)* | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ (được phép thiếu tính năng AI nặng; khi thiếu phải báo rõ — Q-33). Chỉ tiêu ghi "đo trên Galaxy S20 FE" đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên iPhone 15 Pro Max (và desktop tham chiếu), **mục tiêu mềm** trên Galaxy S20 FE. Câu chữ gốc giữ nguyên để lưu lịch sử.

> Ghi chú: yêu cầu mới của chủ dự án (2026-12-04): khi người dùng tự tắt tiếng thủ công (F-054) một từ mà danh sách từ cấm chưa có, app **ghi nhận** (văn bản nhận dạng tại vùng nếu có + mẫu âm thanh), **gợi ý** thêm vào danh sách từ cấm (F-052), và **lần quét sau** (F-053) bắt được cả từ đó/cách phát âm đó. **Người dùng duyệt trước khi thêm**; xem/xoá được dữ liệu đã học. Mọi xử lý **offline trên thiết bị**.
> - Tách 2 phần theo rủi ro:
>   - **Phần A — học theo văn bản** (văn bản nhận dạng tại vùng → mục mới/biến thể của F-052): rủi ro thấp, dùng lại nhận dạng của F-036/F-053.
>   - **Phần B — học theo phát âm** (dùng mẫu âm để tìm lại cách phát âm giống nhau, kể cả khi văn bản nhận dạng sai): rủi ro kỹ thuật cao hơn. Nếu spike không đạt chỉ tiêu mục 5 trước M3, Phần B chuyển **v2**; Phần A vẫn ở MVP.
> - Mọi số liệu là **đề xuất của BA**, hiệu chỉnh trên bộ dữ liệu mẫu (Q-14).

## Bối cảnh
- Danh sách từ cấm không bao giờ đủ: từ lóng mới, nói tắt, giọng địa phương, cách nói riêng của từng streamer. Editor phát hiện khi nghe và tắt tay bằng F-054.
- Mỗi lần tắt tay là một "bài học" — app nên nhớ để lần sau tự tìm, thay vì editor phải tự nhớ để thêm vào danh sách.
- Bộ nhận dạng có thể viết sai từ tục (ví dụ nghe thành từ khác) → học theo văn bản không đủ; cần học cả cách phát âm.

## Thuật ngữ
- **Ứng viên học:** bản ghi do app tạo khi có vùng thủ công tại chỗ chưa khớp từ cấm; gồm văn bản nhận dạng tại vùng (có thể rỗng), mẫu âm, nguồn (dự án, clip, thời điểm).
- **Mẫu âm (mẫu phát âm):** đoạn âm thanh của vùng (0,1–2,0 giây), ưu tiên thành phần giọng đã tách nếu có (F-056/F-051 mục 4b).
- **Danh sách gợi ý học:** nơi người dùng duyệt các ứng viên.
- **Danh sách bỏ qua:** văn bản/mẫu người dùng đã từ chối, để không gợi ý lại.

## User stories
- Là editor highlight, khi tôi tắt tay một từ tục app không bắt được, tôi muốn app gợi ý thêm từ đó vào danh sách để lần sau tự tìm.
- Là editor highlight, tôi muốn app nhận ra cách streamer phát âm từ tục đó ở các clip sau, kể cả khi bộ nhận dạng viết sai chữ.
- Là editor, tôi muốn duyệt và sửa chữ trước khi từ được thêm, để danh sách không bị rác.
- Là editor, tôi muốn xem và xoá dữ liệu app đã học bất cứ lúc nào.

## Acceptance criteria (Given/When/Then)
1. **Ghi nhận ứng viên**
   - Given cài đặt "tự học từ nhạy cảm" **bật** (mặc định **bật**, mức ứng dụng), When người dùng tạo vùng tắt tiếng **thủ công** mục đích "từ cấm" (F-054 hoặc kéo tay F-051) tại chỗ **không** trùng chỗ khớp/vùng tự động nào của F-053, Then app tạo một ứng viên học.
   - **Không** tạo ứng viên cho: vùng mục đích "nhạc" (F-055); vùng do F-053 tạo; vùng dài > **2,0 giây** (không phải một từ/cụm ngắn); clip không có lời nói tại vùng (năng lượng giọng quá thấp — dùng quy tắc mục 6 của F-054).
   - **Văn bản tại vùng:** nếu đoạn đó đã có kết quả nhận dạng (F-036/F-053), lấy các từ có mốc nằm ≥ 50% trong vùng; nếu chưa có, app nhận dạng cục bộ đoạn **vùng ± 2 giây** ở nền (offline) — xong trong ≤ **5 giây** desktop (đo trên laptop i5-1135G7), ≤ **15 giây** mobile (đo trên Galaxy S20 FE) (đề xuất; MacBook Pro M1, iPhone 15 Pro Max cũng phải đạt — PRD mục 6.1); nhận dạng không ra chữ thì văn bản để trống.
   - **Mẫu âm:** lưu đoạn âm của vùng (sau khi bỏ đệm); ưu tiên thành phần giọng đã tách nếu có.
   - Việc ghi nhận chạy nền, **không** hỏi chen ngang, không làm chậm thao tác click của F-054 (≤ 300 ms giữ nguyên).
   - Given vùng thủ công bị **undo hoặc xoá trong vòng 10 giây** sau khi tạo, Then ứng viên tương ứng bị huỷ (coi là tạo nhầm).
2. **Gom ứng viên**
   - Ứng viên có cùng văn bản (sau chuẩn hoá NFC, không phân biệt hoa thường) được gộp thành một gợi ý, đếm **số lần gặp**, giữ tối đa **20 mẫu âm** (ưu tiên mẫu rõ nhất, đa dạng nguồn).
   - Ứng viên văn bản rỗng được gộp với gợi ý khác nếu mẫu âm giống nhau (chỉ khi có Phần B); nếu không, là gợi ý riêng "chưa nhận ra chữ".
   - Ứng viên có văn bản trùng một mục/biến thể đã có trong F-052 (nhưng F-053 bỏ sót, ví dụ do nhận dạng lệch mốc): không tạo gợi ý thêm mục; chỉ đề xuất **thêm mẫu âm** vào mục đó (Phần B).
3. **Gợi ý & duyệt**
   - Có chỉ báo không chặn khi có gợi ý mới (Designer quyết, ví dụ số đếm ở màn hình danh sách từ cấm và trong kết quả quét F-053).
   - Danh sách gợi ý hiển thị: văn bản (sửa được), số lần gặp, nghe từng mẫu âm, nguồn (dự án, clip, thời điểm — chạm để mở/nhảy tới nếu dự án đang mở), ngày gặp gần nhất.
   - Hành động với mỗi gợi ý:
     - **Thêm thành mục mới**: văn bản phải hợp lệ theo F-052 mục 2 (gợi ý "chưa nhận ra chữ" bắt buộc nhập chữ trước); tuỳ chọn cờ "dễ bắt nhầm", "khớp không dấu"; mục có nguồn "học được", gắn các mẫu âm (tuỳ chọn "không giữ mẫu âm").
     - **Thêm làm biến thể** của một mục có sẵn (chọn mục): văn bản thành biến thể, mẫu âm gắn vào mục đó.
     - **Bỏ qua**: gợi ý bị xoá cùng mẫu âm; văn bản được ghi vào danh sách bỏ qua → không gợi ý lại văn bản đó.
     - **Để sau**: giữ nguyên.
   - Duyệt hàng loạt: chọn nhiều gợi ý → thêm thành mục mới / bỏ qua.
   - Given thêm thành công, Then mục dùng được ở lần quét kế tiếp (F-053) và thao tác "so khớp lại" (F-053 mục 3) — không cần khởi động lại.
   - Không có đường nào thêm vào danh sách từ cấm **mà không qua** bước duyệt.
4. **Phần A — dùng khi quét (theo văn bản)**
   - Mục "học được" khớp văn bản như mục thường (F-052 mục 4).
   - Given streamer nói lại đúng từ đó và bộ nhận dạng viết ra cùng chữ, Then F-053 phát hiện như mọi mục khác (cùng chỉ tiêu F-053 mục 8).
5. **Phần B — dùng khi quét (theo phát âm)** *(có điều kiện)*
   - Given mục có ≥ 1 mẫu âm, When F-053 quét, Then app tìm thêm đoạn có cách phát âm giống mẫu kể cả khi văn bản nhận dạng khác; chỗ khớp gắn nhãn "khớp theo phát âm (học được)", mặc định **cần xem** (F-053 mục 11).
   - **Chỉ tiêu (đề xuất, đo trên bộ mẫu Q-14):** với mục có ≥ **3 mẫu âm** từ cùng người nói, phát hiện ≥ **70%** lần từ đó xuất hiện lại trong clip mới của **cùng người nói** mà khớp văn bản bỏ sót; trong số chỗ khớp theo phát âm, ≥ **70%** là đúng.
   - Thời gian quét tăng thêm do Phần B ≤ **20%** so với F-053 khi tổng mẫu âm ≤ 500.
   - Không đạt chỉ tiêu trong spike → Phần B chuyển v2; mẫu âm vẫn được thu và lưu (để dùng khi Phần B có), người dùng vẫn xem/xoá được.
6. **Xem & xoá dữ liệu đã học**
   - Màn hình "dữ liệu đã học" (mức ứng dụng): danh sách mục "học được", số mẫu âm từng mục, tổng số mẫu, tổng dung lượng; danh sách gợi ý chưa duyệt; danh sách bỏ qua.
   - Xoá được: từng mẫu âm; mọi mẫu của một mục; một gợi ý; một dòng trong danh sách bỏ qua; **xoá toàn bộ dữ liệu đã học** (hỏi xác nhận; mục "học được" đã thêm vào F-052 được hỏi riêng: giữ mục, chỉ xoá mẫu âm / xoá cả mục).
   - Sau khi xoá, mẫu âm bị **xoá hẳn** khỏi thiết bị (không còn trong bộ nhớ đệm).
   - Given tắt "tự học từ nhạy cảm", Then không tạo ứng viên mới; dữ liệu cũ giữ nguyên tới khi người dùng xoá; mục đã thêm vẫn hoạt động.

## Quy tắc nghiệp vụ & giới hạn
- Mẫu âm: 0,1–2,0 giây; tối đa **20 mẫu/mục**, **2000 mẫu** toàn ứng dụng (đề xuất); vượt thì báo và gợi ý xoá bớt (không tự xoá mẫu của mục đã duyệt).
- Gợi ý chưa duyệt: giữ tối đa **500 gợi ý** hoặc **30 ngày** kể từ lần gặp gần nhất; quá hạn thì gợi ý cũ nhất bị xoá cùng mẫu âm.
- Dữ liệu đã học lưu ở **mức ứng dụng**, **chỉ trên thiết bị**, không gửi máy chủ, không đưa vào file dự án, không kèm trong file xuất danh sách F-052 (MVP — Q-21).
- Mẫu âm chứa giọng người thật: xử lý riêng tư như dữ liệu nhạy cảm (lưu an toàn theo khả năng hệ điều hành — Dev quyết), nhưng **không** phải hồ sơ giọng (F-060) và không dùng để nhận diện người nói.

## Trường hợp biên & lỗi
- Vùng thủ công bao 2–3 âm tiết (cụm): ứng viên là cả cụm (văn bản nhiều âm tiết), hợp lệ nếu ≤ 5 âm tiết (F-052 mục 2); dài hơn → người dùng phải sửa chữ khi duyệt.
- Văn bản nhận dạng là từ bình thường (ví dụ người dùng tắt tên riêng, thông tin nhạy cảm chứ không phải từ tục): vẫn là gợi ý; người dùng bỏ qua hoặc thêm (danh sách cho phép mọi từ).
- Kéo mép vùng sau khi tạo: ứng viên cập nhật theo vùng cuối cùng (khi thả tay), không tạo ứng viên mới.
- Cùng một chỗ bị tắt tay nhiều lần (xoá rồi tạo lại sau 10 giây): chỉ tính 1 lần gặp cho cùng vị trí nguồn.
- Thiết bị không đủ tài nguyên cho nhận dạng nền: ứng viên chỉ có mẫu âm, văn bản rỗng.

## Phụ thuộc
- F-054 (nguồn ứng viên chính), F-051 (vùng), F-052 (đích thêm mục, mẫu phát âm), F-053 (dùng dữ liệu khi quét), F-036 (kết quả nhận dạng), F-056 (giọng đã tách cho mẫu âm — tuỳ chọn).

## Câu hỏi mở
- Q-21 (chung): có cần chia sẻ danh sách từ cấm **kèm dữ liệu đã học** giữa các thành viên/máy trong team không? (Đề xuất MVP: không; chỉ xuất/nhập văn bản F-052.)
- Q-F065-1: Có muốn app **tự học cả từ vùng do F-053 tạo mà người dùng chỉnh mép** (để tăng độ chính xác biên từ) không? (Đề xuất: không ở MVP.)
