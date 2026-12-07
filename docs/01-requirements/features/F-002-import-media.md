# F-002 Import video/ảnh/nhạc
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ. Mọi chỉ tiêu ghi "đo trên Galaxy S20 FE", "mobile tham chiếu" hay "cả 4 thiết bị tham chiếu" trong file này đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên MacBook Pro M1, laptop i5-1135G7, iPhone 15 Pro Max; **mục tiêu mềm** trên Galaxy S20 FE (vẫn đo và ghi, không chặn nghiệm thu). Câu chữ gốc giữ nguyên để lưu lịch sử.

## Bối cảnh
Đưa media từ thiết bị vào dự án. Ba persona có nguồn rất khác nhau:
- P1 (vlog): nhiều clip ngắn từ điện thoại/máy ảnh (10–100 file, 1080p/4K, 30/60fps, có thể HEVC, HDR, tốc độ khung thay đổi).
- P2 (highlight): 1 file rất dài (livestream 1–4 giờ, 16:9, có thể vài chục GB).
- P3 (talkshow): video nhiều máy quay + file thu âm riêng (WAV/MP3).

## User stories
- Là editor vlog, tôi muốn chọn nhiều file cùng lúc để đưa vào dự án một lần.
- Là editor highlight, tôi muốn import video livestream dài 4 giờ mà app không treo, để tìm đoạn hay.
- Là editor talkshow, tôi muốn import file thu âm riêng để thay âm thanh của camera.
- Là editor, tôi muốn biết ngay file nào không hỗ trợ và vì sao.

## Acceptance criteria (Given/When/Then)
1. **Chọn file**
   - Given đang ở màn hình dựng, When người dùng mở chức năng import, Then có thể chọn từ thư viện ảnh/video của hệ điều hành (iOS/Android) hoặc hộp thoại chọn file/kéo thả file vào cửa sổ (Windows/macOS).
   - Given chọn nhiều file, Then cho phép chọn tối đa 200 file trong một lần.
2. **Đưa vào dự án**
   - Given chọn N file và xác nhận, When import, Then các file được thêm vào **kho media của dự án**; nếu người dùng import từ thao tác "thêm vào timeline" thì các clip được nối tiếp vào track chính tại vị trí playhead, theo đúng thứ tự người dùng đã chọn.
   - Given import ảnh tĩnh vào timeline, Then clip ảnh có thời lượng mặc định 3,0 giây.
   - Given import file nhạc (chỉ có audio) vào timeline, Then nó được đặt vào track audio (không phải track chính).
3. **Tốc độ & phản hồi**
   - Given import 1 file video 1080p dài 10 phút, When import, Then clip xuất hiện trên timeline và phát preview được trong ≤ 3 giây trên cả 4 thiết bị tham chiếu (PRD mục 6.1; máy yếu nhất: laptop i5-1135G7, Galaxy S20 FE) (ảnh thu nhỏ/sóng âm có thể tiếp tục tải dần).
   - Given import 1 file video 1080p dài 4 giờ, When import, Then clip xuất hiện trên timeline trong ≤ 10 giây và có thể tua tới bất kỳ vị trí nào; app không treo (giao diện vẫn phản hồi ≤ 200 ms trong suốt quá trình).
   - Given import 50 file cùng lúc, Then hiển thị tiến độ "x/50" và người dùng có thể huỷ; các file đã import xong được giữ lại.
4. **Định dạng hỗ trợ** (tối thiểu, xem Quy tắc nghiệp vụ)
   - Given file MP4/MOV mã hoá H.264 hoặc HEVC, độ phân giải tới 3840×2160, 24–60fps, When import, Then import thành công và phát đúng màu/âm thanh, đúng hướng xoay (video quay dọc trên điện thoại hiển thị dọc).
   - Given file video có tốc độ khung thay đổi (VFR) từ điện thoại, When import và phát, Then hình và tiếng không lệch quá 1 khung hình (≤ 40 ms) sau 60 phút phát liên tục.
   - Given file JPG/PNG/HEIC/WebP tới 8000×8000 px, Then import thành công, đúng hướng xoay theo EXIF.
   - Given file MP3/AAC(M4A)/WAV, mono hoặc stereo, 44,1 hoặc 48 kHz, Then import thành công.
   - Given file **MKV** hoặc **FLV** (file ghi livestream bằng phần mềm ghi hình trên máy tính) chứa video H.264/HEVC và audio AAC/MP3/PCM, tới 1920×1080 60fps hoặc 2560×1440 30fps, dài tới 4 giờ, When import, Then import thành công, tua được tới mọi vị trí và đạt cùng yêu cầu tốc độ ở mục 3 (Q-F002-1 đã trả lời 2026-12-04: hỗ trợ ở MVP).
   - Given file tải về từ link bằng F-062, Then file luôn import được (F-062 chịu trách nhiệm lưu ở định dạng/codec mà F-002 hỗ trợ).
5. **File không hỗ trợ / lỗi**
   - Given file không hỗ trợ (sai định dạng, hỏng, có DRM), When import, Then file đó bị bỏ qua, các file hợp lệ khác vẫn được import, và app hiển thị danh sách file lỗi kèm lý do ngắn ("định dạng không hỗ trợ", "file hỏng", "file được bảo vệ").
   - Given video có độ phân giải lớn hơn 3840×2160 hoặc fps > 60, Then vẫn cố gắng import; nếu thiết bị không giải mã được thì báo lỗi rõ ràng như trên.
6. **Kho media**
   - Given dự án có media đã import, When mở kho media, Then thấy danh sách media với ảnh thu nhỏ, loại (video/ảnh/audio), thời lượng; có thể kéo từ kho vào timeline nhiều lần.
   - Given import lại một file đã có trong dự án, Then không tạo bản trùng trong kho media (dùng lại mục đã có).
7. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
   - **m1 — chọn > 200 file:** nếu trình chọn của hệ điều hành cho giới hạn số file thì đặt 200; nếu không, app nhận **200 file đầu** theo thứ tự trình chọn trả về, bỏ phần còn lại và báo "Chỉ import được 200 file một lần — đã bỏ qua <n> file".
   - **m2 — "thêm vào timeline tại playhead" khi playhead nằm giữa một clip:** **không tự split**; các clip mới được chèn **ngay sau clip đang chứa playhead** trên track chính (các clip phía sau dồn ra sau). Playhead nằm đúng ranh giới hai clip → chèn tại ranh giới đó.
   - **m6 — "import lại file đã có":** so theo **nội dung** (cùng dấu vân tay nội dung mà engine tính cho media), không theo đường dẫn — bản sao cùng nội dung ở thư mục khác cũng dùng lại mục đã có, kèm thông báo nhỏ "Media đã có trong dự án". File cùng đường dẫn nhưng nội dung đã đổi → coi là media mới.
   - **HDR / 10-bit (Q-F002-2 — đề xuất BA, chờ chủ dự án xác nhận):** MVP import và phát được video HDR 10-bit (đặc biệt video iPhone quay mặc định HDR); preview và export luôn ra **SDR BT.709 8-bit**, có chuyển đổi tông màu (tone-map) để không bị bạc/tối màu. Tiêu chí: khung xuất từ nguồn HDR, so với ảnh SDR tham chiếu do Dev BE/Tester tạo bằng cùng phép chuyển đổi chuẩn, đạt ΔE2000 trung bình ≤ 3 (PRD NFR-12). Xuất giữ HDR: v2.
   - **m4 — "phát đúng màu":** theo PRD NFR-12 (ΔE2000 trung bình ≤ 3 trên bảng màu chuẩn so với khung giải mã tham chiếu).

## Quy tắc nghiệp vụ & giới hạn
| Loại | Định dạng tối thiểu phải hỗ trợ | Giới hạn |
|---|---|---|
| Video | MP4, MOV (H.264, HEVC; AAC/PCM audio); **MKV, FLV** (H.264, HEVC; AAC/MP3/PCM audio) | Tới 3840×2160, 24–60fps, thời lượng tới 4 giờ/file |
| Ảnh | JPG, PNG (có trong suốt), HEIC, WebP (tĩnh) | Tới 8000×8000 px |
| Audio | MP3, AAC/M4A, WAV | Thời lượng tới 4 giờ/file |
- Định dạng mở rộng (WebM, FLAC, GIF động, video HDR 10-bit, ProRes…): câu hỏi mở.
- Nhập video từ đường link (YouTube/URL): tính năng riêng **F-062**; kết quả tải về đi vào kho media qua F-002.
- Import không sao chép file vào app (trên desktop); trên mobile, cách đảm bảo truy cập lại do Dev quyết (xem F-001).
- Không giới hạn dung lượng file ở mức nghiệp vụ; chỉ giới hạn bởi khả năng thiết bị.
- Kênh audio > 2 (ví dụ 5.1): trộn xuống stereo.

## Trường hợp biên & lỗi
- File có video nhưng không có audio: import bình thường, clip không có sóng âm.
- File có nhiều luồng audio (ví dụ OBS ghi nhiều track): MVP dùng luồng đầu tiên; ghi chú câu hỏi mở.
- Ảnh rất nhỏ (< 100×100 px): import được, hiển thị theo quy tắc fit của F-003.
- Thiếu quyền truy cập thư viện ảnh (mobile): hiển thị hướng dẫn cấp quyền; nếu chỉ cấp quyền một phần thì chỉ hiển thị file được phép.
- Bộ nhớ đầy khi tạo dữ liệu tạm (ảnh thu nhỏ, sóng âm): vẫn import được, báo cảnh báo.
- Tên file có ký tự tiếng Việt, khoảng trắng, đường dẫn dài > 260 ký tự (Windows): phải import được.

## Phụ thuộc
- F-001 (lưu tham chiếu), F-005 (đặt clip lên timeline), F-007 (preview), F-003 (quy tắc fit vào khung).

## Câu hỏi mở
- *(Đã trả lời 2026-12-04)* Q-F002-1: hỗ trợ MKV/FLV ở MVP; thêm tính năng nhập từ link F-062.
- Q-F002-2: Có cần hỗ trợ video HDR (10-bit) từ điện thoại đời mới ở MVP? Nếu có: chuyển về SDR khi export hay giữ HDR?
- Q-F002-3: File có nhiều track audio (ví dụ giọng và game tách riêng) — có cần chọn track không?
- Q-F002-4: Có cần import trực tiếp từ dịch vụ lưu trữ đám mây/ổ mạng không?
