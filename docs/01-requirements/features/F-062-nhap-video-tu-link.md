# F-062 Nhập video từ link (YouTube / URL)
Ưu tiên: Should | Giai đoạn: MVP (mốc M3) | Trạng thái: Ready

> Ghi chú: yêu cầu mới của chủ dự án (2026-12-04): *dán link YouTube vào app → app tự tải video về → tự động cắt highlight/talkshow theo quy trình trong bộ skill.* Yêu cầu được tách 2 phần: **F-062 (tài liệu này)** — nhập video từ link; **F-063** — tự động dựng highlight/talkshow từ video đã nhập.
> - Trước đây "tải video từ mạng xã hội bằng link" nằm **ngoài phạm vi** (PRD 5.3). Chủ dự án quyết định đưa vào vì app là **công cụ nội bộ** của team, chỉ dùng cho video team **có quyền sử dụng** (kênh của creator mà team đang edit).
> - Xếp **Should, M3**: không phụ thuộc AI, làm song song được; rủi ro nằm ở điều khoản nền tảng và thành phần tải có thể hỏng khi nền tảng thay đổi (mục Rủi ro). Chưa xếp Must vì luồng dựng chính vẫn chạy được bằng import file (F-002) — câu hỏi nâng Must chưa được trả lời (Q-20a), giữ Should.
> - **Cập nhật 2026-12-04 (chủ dự án trả lời Q-20 một phần):** (1) có trên **cả desktop và mobile**; (2) trên điện thoại **chỉ tải khi dùng Wi-Fi**, mạng di động bị chặn và có thông báo (mục 9); (3) **chỉ tải video công khai** — video riêng tư, không công khai cần đăng nhập, chỉ hội viên/thành viên kênh, cần đăng nhập (giới hạn độ tuổi…) **không hỗ trợ**, gặp thì báo lỗi rõ ràng (mục 1).
> - **Cập nhật 2026-12-04 (chủ dự án chốt):** khi trình tải lỗi thời do nền tảng thay đổi → báo lỗi rõ ràng *"Trình tải video cần được cập nhật — vui lòng cập nhật app / liên hệ người phụ trách"*, phân biệt với lỗi mạng và lỗi video không công khai; ghi log cho người bảo trì; sửa bằng **bản phát hành app mới**; **không có máy chủ tải hộ** (mục 7).
> - Mọi số liệu là **đề xuất của BA**.
> - **Tình trạng 2026-12-30:** đã làm cho Windows (macOS cùng mã nguồn, chưa đóng gói trình tải và chưa chạy thử). Chưa có trên điện thoại; chưa chuyển đổi VP9/AV1. Chi tiết: `docs/03-architecture/m3-link-download.md`.
> - **Cập nhật 2026-12-04 (từ skill talkshow của chủ dự án):** mặc định tải **H.264 + AAC ≤ 1080p** ghép MP4; **kiểm tra file có âm thanh**; mẫu tên **theo ngày live giờ Việt Nam** `<MMDDYYYY>` (mục 3, 6). Q-04 phần quy trình tải đã có.
>
> **Ghi chú cho Dev BE (khảo sát thành phần tải — chủ dự án biết có thư viện mã nguồn mở làm được việc này):** gợi ý khảo sát **yt-dlp** (công cụ dòng lệnh, phù hợp desktop) và thư viện thuần Dart như **youtube_explode_dart** (chạy được trên mọi nền tảng Flutter, kể cả iOS/Android). Dev BE so sánh (độ ổn định, chất lượng/codec lấy được, tiếp tục tải, giấy phép mã nguồn, kích thước, khả năng chạy trên iOS/Android) và **chốt bằng ADR**, trong đó bắt buộc có **cách nhận biết lỗi "trình tải lỗi thời"** và **quy trình đưa bản sửa tới team** khi nền tảng thay đổi (mục 7) cho từng hệ điều hành. Có thể dùng hai thành phần khác nhau cho desktop và mobile nếu hành vi người dùng thấy được vẫn như đặc tả này. Đây là gợi ý, không phải quyết định của BA.
>
> **Cập nhật 2026-12-05 (Đã chốt 2026-12-05 — nền tảng & phân phối):** (1) iOS, macOS, Windows là nền tảng chính; **Android là nền tảng phụ** — F-062 trên Android không chặn phát hành, được phép ra sau (yêu cầu "có trên desktop và mobile" nay bắt buộc với iOS, macOS, Windows). (2) Phân phối iOS giai đoạn 1 bằng **tài khoản Apple miễn phí** (cài từ Xcode, hết hạn 7 ngày): bản sửa khi "trình tải lỗi thời" (mục 7) chỉ tới iPhone khi người phụ trách cài lại từ Mac; tải chạy nền trên iPhone có thể bị giới hạn bởi capability của tài khoản miễn phí — Dev xác minh (PRD mục 6.2, rủi ro mục 8, Q-36). Android: bản sửa gửi APK mới. Câu chữ gốc giữ nguyên để lưu lịch sử.

## Bối cảnh
- P2/P3 nhận nguồn là video đã đăng (VOD livestream, video dài, podcast) trên kênh YouTube của creator. Hiện phải tải về bằng công cụ khác rồi mới import — thêm bước, khó quản lý file.
- Nhu cầu: dán link, chọn chất lượng, app tải về, theo dõi tiến độ, tiếp tục được khi mất mạng; tải xong đưa thẳng vào dự án hoặc chuyển sang dựng tự động (F-063).

## Thuật ngữ
- **Link hợp lệ:** đường dẫn tới **một** video YouTube **công khai** (dạng trang xem video, link rút gọn, video ngắn dạng dọc, VOD của livestream đã kết thúc). Nguồn khác: xem Quy tắc nghiệp vụ.
- **Video công khai:** video ai cũng xem được mà **không cần đăng nhập**. Không thuộc loại này: video riêng tư, video không công khai yêu cầu đăng nhập, video chỉ dành cho hội viên/thành viên kênh, video bị giới hạn độ tuổi cần đăng nhập để xem.
- **Thành phần tải:** phần của app chịu trách nhiệm đọc thông tin video và tải luồng hình/tiếng từ nền tảng (Dev chọn — có thể là thư viện bên thứ ba).
- **Mục tải:** một video trong hàng đợi tải, có trạng thái: đang phân tích / chờ / đang tải / tạm dừng / chờ mạng / chờ Wi-Fi (chỉ điện thoại) / tạm dừng — chờ cập nhật app / hoàn tất / lỗi / đã huỷ.
- **Kênh của team:** kênh người dùng đã đánh dấu là thuộc creator team đang edit (danh sách mức ứng dụng).

## User stories
- Là editor highlight, tôi muốn dán link video livestream đã đăng của creator để app tải về và mở ra dựng ngay.
- Là editor, tôi muốn chọn chất lượng tải (ví dụ 1080p) để cân bằng giữa chất lượng và thời gian tải.
- Là editor, tôi muốn thấy tiến độ, tạm dừng, huỷ, và tải tiếp từ chỗ dừng khi mạng chập chờn, không phải tải lại từ đầu video 3 giờ.
- Là editor, tôi muốn dán nhiều link một lần để app tải lần lượt trong khi tôi làm việc khác.
- Là editor, tôi muốn app nhắc tôi chỉ tải video của kênh team có quyền dùng.

## Acceptance criteria (Given/When/Then)
1. **Dán link & phân tích**
   - Given ô nhập link (Designer quyết vị trí: màn hình chính và trong kho media của dự án), When dán 1 link hợp lệ, Then trong ≤ **5 giây** (mạng ≥ 10 Mbps) hiển thị: ảnh đại diện, tiêu đề, tên kênh, thời lượng, ngày đăng, danh sách chất lượng có sẵn.
   - Given dán nhiều link (mỗi dòng một link), Then nhận tối đa **20 link** một lần; mỗi link thành một mục tải; link trùng nhau trong cùng lần dán chỉ giữ một.
   - Given link không hợp lệ hoặc không tải được, Then mục báo lỗi cụ thể, các link khác vẫn xử lý: "link không hợp lệ/không hỗ trợ", "video không tồn tại hoặc đã bị xoá", "video bị giới hạn khu vực", "livestream đang phát — chưa hỗ trợ, hãy đợi khi kết thúc", "không có mạng", "Trình tải video cần được cập nhật — vui lòng cập nhật app / liên hệ người phụ trách" (mục 7).
   - **Chỉ video công khai** (chủ dự án 2026-12-04): Given link tới video riêng tư / không công khai cần đăng nhập / chỉ hội viên (thành viên kênh) / giới hạn độ tuổi cần đăng nhập, When phân tích, Then mục chuyển "lỗi" với thông báo rõ ràng nêu **loại** video (ví dụ: *"Video này chỉ dành cho hội viên của kênh. Autocut chỉ tải được video công khai."*; tương tự cho "riêng tư", "cần đăng nhập", "giới hạn độ tuổi"); nếu không xác định được loại cụ thể thì báo *"Video không công khai hoặc cần đăng nhập. Autocut chỉ tải được video công khai."* App **không** hỏi tài khoản, không có ô đăng nhập, không dùng cookie/phiên đăng nhập của trình duyệt. Không tạo file, không tính vào hàng đợi.
   - Link chứa danh sách phát (playlist): chỉ lấy **video** được chỉ ra trong link (nếu có), không tải cả danh sách; nếu link chỉ là danh sách phát → báo "chưa hỗ trợ danh sách phát" (Q-20).
2. **Xác nhận quyền sử dụng**
   - Given bắt đầu tải một video mà kênh **chưa** được đánh dấu là kênh của team, Then bắt buộc tick ô xác nhận trước khi tải. Câu chữ gợi ý (team duyệt, không cần pháp lý): *"Tôi xác nhận video này thuộc kênh của creator mà team đang edit hoặc team có quyền sử dụng. Autocut là công cụ nội bộ, không dùng để tải video của người khác."*
   - Có lựa chọn kèm theo "đánh dấu kênh này là kênh của team" → các lần sau với kênh đó không hỏi lại. Danh sách kênh của team xem/xoá được ở cài đặt.
   - Mọi file tải về được lưu kèm **thông tin truy vết**: link, tiêu đề, tên kênh, ngày giờ tải, chất lượng, người dùng đã xác nhận quyền (thời điểm xác nhận hoặc "kênh của team").
3. **Chọn chất lượng**
   - Danh sách chất lượng theo nguồn (ví dụ 360p, 480p, 720p, 1080p, 1440p, 2160p kèm fps). Mặc định: **cao nhất ≤ 1080p** (mức ứng dụng, đổi được). Hiển thị dung lượng ước tính của từng lựa chọn (nếu nguồn cung cấp).
   - Có lựa chọn **chỉ âm thanh** (cho talkshow/podcast cần phụ đề, cắt lời).
   - Có lựa chọn tải kèm **phụ đề có sẵn** tiếng Việt của video (nếu nguồn có) — dùng cho F-036 mục 8 và F-063.
   - File kết quả phải **import được bằng F-002** (định dạng và codec F-002 hỗ trợ: MP4/MKV, H.264/HEVC, AAC). Nếu chất lượng chọn chỉ có ở codec F-002 chưa hỗ trợ, app chuyển đổi sau khi tải hoặc chọn luồng tương thích gần nhất và báo cho người dùng (Dev quyết, ghi trong ADR).
   - **Lựa chọn mặc định theo quy trình của chủ dự án** (skill 12022026): luồng hình **H.264 cao nhất ≤ 1080p** + luồng tiếng **AAC**, ghép thành **MP4** — tương thích nhất với các bước dựng sau. Given nguồn có H.264 ≤ 1080p, Then mặc định chọn luồng đó (không chọn VP9/AV1 cùng độ phân giải). Không có H.264 → chọn luồng tốt nhất ≤ 1080p và áp quy tắc chuyển đổi ở trên. Tham khảo dung lượng: buổi live 3,5 giờ 1080p H.264 ≈ **4,5 GB**.
   - **Kiểm tra có âm thanh** (skill: file tải bằng trình duyệt dạng WebM có thể **không có tiếng**): Given tải xong, When file kết quả **không có luồng âm thanh** hoặc luồng âm thanh dài ngắn hơn luồng hình quá **2 giây**, Then mục **không** chuyển "hoàn tất" mà báo lỗi *"File tải về không có âm thanh / thiếu âm thanh"* kèm thao tác tải lại (chọn luồng khác); không tự đưa file này vào dự án hay F-063. Lựa chọn "chỉ âm thanh" kiểm tra tương tự với luồng tiếng.
4. **Tải, tiến độ, hàng đợi**
   - Mỗi mục hiển thị: %, dung lượng đã tải/tổng, tốc độ hiện tại, thời gian còn lại; cập nhật ít nhất mỗi 1 giây.
   - Hàng đợi: tải đồng thời tối đa **2** mục (cài đặt 1–3); các mục khác chờ; sắp xếp lại thứ tự được.
   - Tải chạy nền trong app: người dùng vẫn dựng dự án khác, preview không bị giật quá mức F-007.
   - **Không đặt chỉ tiêu tốc độ tải** (phụ thuộc nguồn); app không được là nút thắt: với nguồn phục vụ ổn định, video 1080p dài 60 phút tải xong (không tính chuyển đổi) trong thời gian không quá **1,5 lần** thời gian tải cùng file bằng công cụ tải phổ biến trên cùng mạng (Tester đo đối chứng).
   - Video dài tới **4 giờ** tải được không lỗi; file > 4 GB hợp lệ.
   - Given dung lượng trống < dung lượng ước tính × **1,2**, Then cảnh báo trước khi tải; hết dung lượng giữa chừng → tạm dừng mục, báo rõ, không tạo file hỏng.
5. **Tạm dừng, huỷ, tiếp tục**
   - **Tạm dừng / tiếp tục** từng mục: tiếp tục từ phần đã tải (không tải lại từ đầu) nếu nguồn cho phép; nếu nguồn không cho tiếp tục, báo và tải lại từ đầu.
   - **Huỷ:** hỏi xác nhận; dừng trong ≤ **2 giây**, xoá phần dở dang, mục chuyển "đã huỷ".
   - **Mất mạng:** mục tự thử lại tối thiểu **3 lần** với khoảng chờ tăng dần (ví dụ 5 s, 15 s, 45 s); vẫn lỗi thì chuyển "chờ mạng"; khi có mạng lại, tự tiếp tục trong ≤ **30 giây** từ phần đã tải.
   - **Đóng app / mất điện:** mở lại app, các mục chưa xong hiện lại ở trạng thái "tạm dừng" và tiếp tục được từ phần đã tải; không có file hỏng trong kho media.
   - Mobile chuyển nền: tiếp tục tải nền hoặc tạm dừng tuỳ giới hạn hệ điều hành (Dev quyết); quay lại thì tiếp tục; báo rõ trạng thái.
6. **Sau khi tải xong**
   - Lựa chọn (mặc định nhớ lần trước): **thêm vào kho media của dự án đang mở** / **tạo dự án mới** với video này (tỉ lệ khung theo F-003) / **dựng tự động** (chuyển sang F-063) / **làm thumbnail** (chuyển sang F-066, khi có) / **chỉ lưu**.
   - Given link đã được tải trước đó ở cùng chất lượng và file còn tồn tại, When dán lại, Then hỏi dùng lại file đã có (mặc định) hoặc tải lại.
   - Desktop: lưu vào thư mục tải mặc định (cài đặt, nhớ thư mục); không ghi đè file trùng tên. Mobile: lưu trong dữ liệu của app (Dev quyết), có thao tác lưu ra thư viện/thư mục của thiết bị.
   - **Đặt tên file** (mẫu chọn được ở mức ứng dụng hoặc hồ sơ creator F-063):
     - **"Theo tiêu đề"**: tiêu đề video (bỏ ký tự không hợp lệ cho tên file, giữ dấu tiếng Việt) + mã video.
     - **"Theo ngày live"** (quy trình của chủ dự án): tên = `<MMDDYYYY>` là **ngày bắt đầu phát của livestream theo giờ Việt Nam (UTC+7)** — lấy từ thời điểm phát do nền tảng cung cấp, **không** dùng ngày đăng/tải lên; file lưu trong thư mục con `<MMDDYYYY>` (ví dụ `.../11282026/11282026.mp4`). Ví dụ kiểm thử: livestream bắt đầu 2026-11-28 20:30 UTC (= 2026-11-29 03:30 giờ VN) → tên `11292026`. Video không phải livestream hoặc nền tảng không cho thời điểm phát → dùng ngày đăng theo giờ VN và ghi rõ "ngày đăng" trong thông tin truy vết.
     - Hai video cùng ngày live: thêm hậu tố `_HHMMSS` (giờ bắt đầu phát, giờ VN).
   - Ngày live (giờ VN) được lưu trong thông tin truy vết và truyền sang F-063 để đặt tên dự án/file xuất (`<MMDDYYYY>Talkshow`, `<MMDDYYYY>_HLxx`).
   - Có màn hình **lịch sử tải** (mức ứng dụng): danh sách mục, thông tin truy vết (mục 2), mở thư mục chứa (desktop), xoá file.
7. **Trình tải lỗi thời do nền tảng thay đổi** (chủ dự án chốt 2026-12-04)
   - **Thông báo:** Given mạng hoạt động bình thường và video là video công khai, When trình tải không đọc/tải được do nền tảng thay đổi cách cung cấp video (tiêu chí nhận biết do Dev BE định nghĩa trong ADR), Then mục chuyển "lỗi" với thông báo đúng nguyên văn: *"Trình tải video cần được cập nhật — vui lòng cập nhật app / liên hệ người phụ trách"*. Không thử lại tự động nhiều lần với loại lỗi này (tối đa 1 lần kiểm tra lại để loại trừ lỗi thoáng qua).
   - **Phân biệt với lỗi khác** — mỗi loại có thông báo riêng, không dùng lẫn:

     | Tình huống | Thông báo / trạng thái |
     |---|---|
     | Không có mạng / mất mạng giữa chừng | "không có mạng" → thử lại theo mục 5, trạng thái "chờ mạng" |
     | Điện thoại không có Wi-Fi | "chờ Wi-Fi" (mục 9) |
     | Video riêng tư / cần đăng nhập / chỉ hội viên / giới hạn độ tuổi | thông báo theo loại ở mục 1 ("Autocut chỉ tải được video công khai") |
     | Video bị xoá / không tồn tại / giới hạn khu vực / livestream đang phát | thông báo tương ứng ở mục 1 |
     | Trình tải lỗi thời do nền tảng thay đổi | *"Trình tải video cần được cập nhật — vui lòng cập nhật app / liên hệ người phụ trách"* |

     Given Tester giả lập từng tình huống trong bảng (ví dụ: ngắt mạng; link video riêng tư; bản app có trình tải bị làm lỗi thời có chủ đích), Then mỗi tình huống ra đúng thông báo của dòng đó và không ra thông báo của dòng khác.
   - **Hàng đợi khi đã phát hiện trình tải lỗi thời:** các mục còn chờ/đang tải trong hàng đợi chuyển **"tạm dừng — chờ cập nhật app"** (không lần lượt thất bại từng mục); app hiển thị **một** thông báo chung (không lặp một hộp thoại cho mỗi mục). Phần đã tải được giữ nếu còn dùng tiếp được.
   - **Log cho người bảo trì:** mỗi lần gặp lỗi loại này, app ghi một bản ghi **cục bộ** gồm: thời điểm, phiên bản app, phiên bản trình tải, hệ điều hành + phiên bản, loại thiết bị, link/mã video, bước bị lỗi (phân tích / lấy danh sách chất lượng / tải), mã lỗi và chi tiết kỹ thuật do trình tải trả về. Log giữ tối thiểu **30 ngày** hoặc **500 bản ghi** gần nhất (đề xuất BA). Từ thông báo lỗi, người dùng **sao chép** hoặc **xuất file** thông tin lỗi để gửi người phụ trách bằng ≤ **2 thao tác**. App **không** tự gửi log lên máy chủ (NFR-06); log không chứa media của người dùng.
   - **Cách sửa:** phát hành **bản app mới** có trình tải đã cập nhật qua kênh phân phối nội bộ (PRD NFR-09; DevOps chịu trách nhiệm thời gian đưa bản mới tới team). Nếu kênh phân phối nội bộ cho app biết có bản mới, app hiển thị thông báo kèm cách cập nhật (Should; trên điện thoại chỉ kiểm tra khi có Wi-Fi). Dev được phép cập nhật riêng trình tải trên desktop nếu chọn trong ADR, nhưng không bắt buộc.
   - **Không có máy chủ tải hộ:** app **không** chuyển việc tải sang bất kỳ máy chủ trung gian nào, kể cả khi trình tải trên thiết bị lỗi; dự phòng là tải bằng cách khác rồi import file (F-002) — thông báo lỗi có thể nhắc phương án này (Designer quyết).
   - Given cập nhật app xong, When mở lại, Then hàng đợi và lịch sử tải **còn nguyên**; các mục "tạm dừng — chờ cập nhật app" tiếp tục được bằng 1 thao tác (hoặc tự tiếp tục) từ phần đã tải nếu nguồn cho phép.
8. **Riêng tư & mạng**: chỉ gửi yêu cầu tới nền tảng nguồn và (nếu có) kênh phân phối nội bộ để kiểm tra bản app mới; không có máy chủ tải hộ; không gửi dữ liệu dự án/media/log của người dùng đi nơi khác.
9. **Chỉ Wi-Fi trên điện thoại** (iOS, Android — chủ dự án 2026-12-04)
   - Given điện thoại đang kết nối **mạng di động** (không có Wi-Fi), When bắt đầu tải một mục, Then **không tải**; hiển thị thông báo rõ ràng, ví dụ *"Chỉ tải video khi dùng Wi-Fi. Hãy kết nối Wi-Fi để tiếp tục."*; mục chuyển trạng thái **"chờ Wi-Fi"**. Không có tuỳ chọn cho phép tải qua mạng di động ở MVP.
   - Phân tích link (mục 1 — chỉ đọc thông tin video, ảnh đại diện) qua mạng di động: **cũng chặn** để đơn giản và tránh tốn dữ liệu, cùng thông báo trên. *(Đề xuất BA — nếu chủ dự án muốn cho phép xem thông tin qua mạng di động thì sửa.)*
   - Given đang tải qua Wi-Fi, When mất Wi-Fi và điện thoại chuyển sang mạng di động, Then các mục đang tải **tạm dừng** trong ≤ **5 giây**, chuyển "chờ Wi-Fi", báo cho người dùng; phần đã tải được giữ.
   - Given mục ở "chờ Wi-Fi", When có lại Wi-Fi, Then tự tiếp tục trong ≤ **30 giây** từ phần đã tải (như mục 5).
   - Điểm phát Wi-Fi từ điện thoại khác (hotspot) hệ điều hành báo là Wi-Fi: được coi là Wi-Fi (app không phân biệt được). Nếu hệ điều hành đánh dấu mạng là "có giới hạn dữ liệu", app vẫn theo loại kết nối (Wi-Fi) — Dev ghi chú hành vi thực tế.
   - Desktop (Windows, macOS): không giới hạn loại mạng.
   - Kiểm tra bản app mới (mục 7, nếu có) trên điện thoại cũng chỉ chạy khi có Wi-Fi.

**Làm rõ 2026-12-07 — trả lời báo cáo Tester** (`docs/04-test/bao-cao-ac-cho-ba-2026-12-05.md`; đề xuất BA)
- **m1 — dán hơn 20 link:** nhận **20 link hợp lệ đầu tiên** theo thứ tự dán, bỏ phần còn lại và báo "Mỗi lần tối đa 20 link — đã bỏ qua <n> link". Link trùng trong cùng lần dán chỉ tính một.
- **m4 — "1,5 lần công cụ tải phổ biến":** công cụ đối chứng = bản ổn định mới nhất của công cụ tải dòng lệnh mã nguồn mở phổ biến nhất cho nền tảng video (tại thời điểm đo — gợi ý yt-dlp), yêu cầu **cùng định dạng đầu ra** (H.264 + AAC, cùng độ phân giải ≤ 1080p), cùng máy, cùng mạng, đo xen kẽ, mỗi bên 3 lần, lấy **trung vị**. Tester ghi lệnh đối chứng cụ thể trong case.
- **m9 — chặn cả bước phân tích link qua mạng di động:** giữ như mục 9 (đề xuất BA) cho tới khi chủ dự án trả lời Q-F062-1; Tester kiểm theo hành vi chặn.
- **m7 — kiểm thông báo "trình tải cần cập nhật":** cần bản dựng kiểm thử có trình tải bị làm lỗi thời có chủ đích (Dev/DevOps cung cấp — PM đưa vào kế hoạch M3).

## Quy tắc nghiệp vụ & giới hạn
- Nguồn cam kết ở MVP: **YouTube** (video đơn, video ngắn dạng dọc, VOD livestream đã kết thúc). Nguồn khác mà thành phần tải hỗ trợ: có thể bật ở mức "thử nghiệm" (Could), không cam kết chất lượng.
- **Không** hỗ trợ ở MVP: livestream đang phát, danh sách phát/cả kênh (Q-20c chưa trả lời), nội dung có bảo vệ DRM.
- **Không hỗ trợ (chủ dự án chốt 2026-12-04):** video **không công khai** — riêng tư, cần đăng nhập, chỉ hội viên/thành viên kênh, giới hạn độ tuổi cần đăng nhập. App không có chức năng đăng nhập tài khoản nền tảng.
- Trạng thái mục tải bổ sung trên điện thoại: **"chờ Wi-Fi"** (mục 9). Trạng thái bổ sung mọi nền tảng: **"tạm dừng — chờ cập nhật app"** (mục 7).
- **Không** có máy chủ tải hộ/trung gian (chủ dự án chốt 2026-12-04); mọi việc tải chạy trên thiết bị người dùng.
- Không vượt qua/phá cơ chế bảo vệ nội dung (DRM) của nền tảng.
- Chỉ dùng nội bộ team; app không có chức năng chia sẻ/đăng lại video đã tải.
- Hỗ trợ cả 4 nền tảng (Windows, macOS, iOS, Android) — **chủ dự án chốt có trên cả desktop và mobile** (2026-12-04). Nếu nền tảng nào không khả thi do giới hạn hệ điều hành/kho phân phối, Dev báo lại để chủ dự án quyết (ghi nhận rủi ro, mục dưới).

## Trường hợp biên & lỗi
- Video đang công khai nhưng bị chủ kênh chuyển sang riêng tư/chỉ hội viên giữa lúc tải: mục lỗi "video không còn truy cập được"; phần dở dang bị xoá (không dùng được), báo rõ.
- Nguồn trả về chất lượng thấp hơn đã chọn (nền tảng giới hạn): tải chất lượng cao nhất có thể, báo chất lượng thực tế.
- Video có nhiều luồng âm thanh (đa ngôn ngữ): mặc định luồng gốc/mặc định của video.
- Tiêu đề video chứa ký tự đặc biệt/emoji: tên file bỏ ký tự không hợp lệ; tiêu đề đầy đủ vẫn giữ trong thông tin truy vết.
- Đường dẫn thư mục tải > 260 ký tự (Windows): vẫn lưu được (như F-002).
- Nhiều thiết bị trong team tải cùng video: mỗi máy tải riêng (không đồng bộ ở MVP).

## Rủi ro (ghi nhận cho PM/chủ dự án)
| Rủi ro | Ảnh hưởng | Hướng xử lý |
|---|---|---|
| **Điều khoản của YouTube hạn chế việc tải video** ngoài các cách nền tảng cho phép | Vi phạm điều khoản; tài khoản/kênh có thể bị ảnh hưởng | App là **công cụ nội bộ**, chỉ dùng cho video của kênh creator team đang edit hoặc team có quyền sử dụng; câu xác nhận bắt buộc trên UI (mục 2); lưu thông tin truy vết; không phát hành công khai. Trách nhiệm tuân thủ thuộc team sử dụng. |
| **Thành phần tải hỏng khi nền tảng thay đổi** (thường xuyên, không báo trước) | Tính năng ngừng hoạt động đột ngột cho tới khi có bản app mới | Thông báo riêng "Trình tải video cần được cập nhật…" + log cho người bảo trì (mục 7); sửa bằng bản phát hành mới qua kênh nội bộ (không máy chủ tải hộ — chủ dự án chốt); dự phòng: tải bằng cách khác rồi import file (F-002) |
| **Giới hạn phân phối trên iOS/Android** (kho ứng dụng không cho tính năng tải video; iOS hạn chế cập nhật mã riêng) | Không có tính năng trên mobile hoặc cập nhật chậm | App phân phối nội bộ (không qua kho công khai); DevOps chọn kênh phân phối; nếu không khả thi trên mobile → chủ dự án quyết chỉ hỗ trợ desktop |
| Nguồn giới hạn tốc độ/chặn khi tải nhiều | Tải chậm hoặc lỗi | Giới hạn tải đồng thời (mục 4), tự thử lại có khoảng chờ |

## Phụ thuộc
- F-002 (định dạng import, kho media), F-001 (tạo dự án), F-003 (tỉ lệ khi tạo dự án mới), F-036 (nhập phụ đề có sẵn), F-063 (dựng tự động).
- DevOps: kênh phân phối nội bộ và cơ chế cập nhật thành phần tải. Dev BE: khảo sát và chọn thành phần tải (gợi ý yt-dlp cho desktop, youtube_explode_dart cho mọi nền tảng — xem ghi chú đầu tài liệu), chốt bằng ADR kèm tiêu chí nhận biết lỗi "trình tải lỗi thời" và quy trình phát hành bản sửa.

## Câu hỏi mở
- *(Đã trả lời 2026-12-04)* Q-20b: chỉ video công khai. Q-20 nền tảng: có trên desktop và mobile; điện thoại chỉ tải qua Wi-Fi.
- *(Đã trả lời 2026-12-04)* Trình tải lỗi thời: báo "Trình tải video cần được cập nhật — vui lòng cập nhật app / liên hệ người phụ trách", ghi log cho người bảo trì, sửa bằng bản app mới, không có máy chủ tải hộ.
- Q-20a (còn mở): nâng F-062 từ **Should M3** lên **Must**? (Hiện giữ Should.)
- Q-20c (còn mở): có cần tải **cả danh sách phát/cả kênh** không? (Hiện không hỗ trợ.)
- Q-F062-1 (thấp): trên mạng di động có chặn cả bước phân tích link (đề xuất BA: có) hay chỉ chặn tải?
