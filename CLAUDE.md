# Autocut — App chỉnh sửa video đa nền tảng

App edit video kiểu "timeline + hiệu ứng" (tương tự về tính năng với các app edit video phổ biến), chạy trên **Windows, macOS, iOS, Android** từ một codebase.
Không dùng tên, logo, giao diện hay tài nguyên của sản phẩm khác — chỉ học tính năng.

## Ngôn ngữ làm việc
- Trao đổi và viết tài liệu bằng **tiếng Việt**. Code, tên biến, commit message bằng tiếng Anh.
- Người dùng (chủ dự án) xưng "anh", Claude xưng "em".

## Kiến trúc đã chốt
| Tầng | Công nghệ | Agent phụ trách |
|---|---|---|
| UI / App (FE) | Flutter (Dart), state: Riverpod | `dev-fe` |
| Video engine (BE) | C++17 + FFmpeg, render GPU (OpenGL ES / Metal / Vulkan), gọi từ Dart qua `dart:ffi` | `dev-be` |
| AI trên thiết bị (BE) | Nhận diện giọng nói tiếng Việt, tách nhạc/giọng, hồ sơ giọng — chạy offline trong engine | `dev-be` |
| Dịch vụ nội bộ (BE, giai đoạn sau) | Kho tài nguyên nội bộ (nhạc, font, sticker), đồng bộ dự án | `dev-be` |
| Build / CI / phát hành | GitHub Actions, build FFmpeg cho từng nền tảng, ký app | `devops` |

Ranh giới FE ↔ BE: **chỉ qua API C (`engine/include/autocut_engine.h`)**. FE không gọi FFmpeg trực tiếp; BE không biết gì về Flutter.

## Cấu trúc thư mục (dự kiến)
```
app/            Flutter app (FE)
engine/         C++ video engine (BE)
  include/      API C công khai cho FFI
services/       Dịch vụ nội bộ (giai đoạn sau)
docs/
  01-requirements/   BA: PRD, user story, acceptance criteria
  02-design/         Designer: design system, màn hình, luồng
  03-architecture/   Dev BE/FE: ADR, đặc tả API engine
  04-test/           Tester: test plan, test case, báo cáo bug
  05-devops/         DevOps: hướng dẫn build, CI, release
.github/workflows/   CI
```

## Quy trình đội (Claude chính là PM/điều phối)
1. **BA** viết yêu cầu → `docs/01-requirements/`
2. **Designer** thiết kế dựa trên yêu cầu → `docs/02-design/`
3. **Dev BE** và **Dev FE** thống nhất API engine → `docs/03-architecture/`, rồi code song song
4. **Tester** viết test case từ acceptance criteria, chạy test, báo bug → `docs/04-test/`
5. **DevOps** lo build đa nền tảng, CI, release

Mỗi agent chỉ sửa file trong phạm vi của mình; cần thay đổi ngoài phạm vi thì ghi vào báo cáo cho PM.
Mỗi tính năng có mã `F-xxx` (ví dụ `F-001 Cắt clip`) dùng xuyên suốt yêu cầu → thiết kế → code → test.

## Quyết định đã chốt (2026-12-04)
- **App nội bộ** cho team edit, không phát hành công khai, không thu phí → không làm watermark, gói trả phí; phân phối nội bộ.
- ~~Phát hành **cả 4 nền tảng cùng lúc**~~ (đổi 2026-12-05: iOS, macOS, Windows chính; Android phụ). Tối thiểu: Windows 10 64-bit, macOS 12+, iOS 15+, Android 9+, máy tính RAM ≥ 8 GB.
- **AI chạy offline trên thiết bị** (nhận diện giọng nói, tách nhạc, hồ sơ giọng); app tự học từ nhạy cảm người dùng tắt tay và tự học giọng người trong clip.
- Từ tục: phụ đề thay bằng "piu" (mỗi âm tiết một "piu"), âm thanh thay bằng tiếng "piu" đổi được; ưu tiên chỉ bỏ giọng nói, giữ nhạc nền/tiếng game.
- MVP chia 3 mốc M1/M2/M3; phụ đề tự động tiếng Việt và cắt khoảng lặng nằm trong MVP.
- Dán link YouTube → tải → tự cắt highlight/talkshow theo bộ skill của chủ dự án (chỉ với video team có quyền sử dụng).
- Thiết bị tham chiếu: MacBook Pro M1 16 GB, laptop i5-1135G7 16 GB, iPhone 15 Pro Max, Samsung S20 FE **Exynos 990**.
- Mô hình AI **đóng gói sẵn trong app** (không cần máy chủ tải mô hình).
- Export có tuỳ chọn bộ mã hoá: phần cứng của hệ điều hành (mặc định) hoặc x264/x265 (GPL — chấp nhận được vì app chỉ dùng nội bộ).
- Tải video trên mobile hỏng khi nền tảng thay đổi → báo lỗi rõ "cần cập nhật app", sửa bằng bản phát hành mới (không dựng máy chủ tải hộ).
- Quy trình edit thực tế và danh sách từ tục nằm trong bộ skill của chủ dự án (đã đồng bộ sang Windows `~/.claude/skills/`: `talkshow-pewpew`, `huan-vlog-capcut`).

## Quyết định đã chốt (2026-12-05)
- Bộ từ cấm mặc định giữ cả "đái", "ỉa" (gắn cờ "dễ bắt nhầm").
- Kiểu xử lý từ tục (piu / tắt hẳn / giảm âm) đặt riêng được theo từng creator; mặc định chung là "piu".
- Thumbnail: app chỉ trích câu hỏi để người dùng tự viết lại, không kèm mô hình ngôn ngữ.
- Tự dựng talkshow (F-063) và âm lượng nhạc theo cảnh (F-071) vào M3; tự dựng vlog theo beat (F-070) và chuẩn hoá độ to (F-072) để bản 2.
- Danh sách nhạc bị cấm và nhật ký nguồn nhạc dùng chung cả team (trước khi có dịch vụ nội bộ thì xuất/nhập file). Người dùng nào cũng gỡ cấm được ngay trong app; khi gộp, thay đổi mới nhất thắng.
- Tự dựng talkshow (F-063) ở bản đầu chỉ chạy trên máy tính (Windows, macOS); trên điện thoại lối vào hiện nhưng vô hiệu.
- **Ưu tiên nền tảng: iOS, macOS, Windows là chính; Android là phụ** (thay cho "phát hành cả 4 cùng lúc" — Android làm sau/được phép chậm hơn, không chặn phát hành).
- Phân phối iOS: trước mắt dùng tài khoản Apple miễn phí (cài từ Xcode qua Mac, hết hạn sau 7 ngày, tối đa 3 app/máy); khi cần cả team dùng thì chuyển tài khoản Apple Developer + TestFlight chỉ mời người trong team. Android: gửi APK. Chưa cần GitHub repo.
- **Không làm xuất chạy ngầm trên iPhone** (tránh phải viết thêm đường render CPU): rời app khi đang xuất thì tạm dừng an toàn, mở lại app tự xuất tiếp từ chỗ dở. Android vẫn xuất ngầm (foreground service); máy tính không bị hạn chế.
- F-074: clip con highlight có nút "Autocut highlight" (tự chèn chữ tiêu đề + format), xuất từng clip con theo title, chọn clip nào được xuất.
- Thiết kế: ô Creator nhớ lựa chọn lần trước; preset từ tục theo creator mang kèm tham số (âm thay thế, mức %); tên người dùng (cấm/gỡ cấm nhạc) điền sẵn tên tài khoản hệ điều hành, sửa được.
- MVP có xuất/nhập gói dự án kèm media để chuyển dự án giữa máy tính và điện thoại sửa tiếp (người dùng tự chuyển file, không cần máy chủ) — F-073: mặc định gói đầy đủ, có thêm "chỉ đoạn được dùng"; nhập luôn tạo dự án mới; không chia file, không mã hoá ở MVP.

## Quyết định đã chốt (2026-12-07)
- F-074: tên file mặc định `{ngày live}_{HLxx}_{title}` (bỏ ký tự không hợp lệ đầu/cuối title); xuất lại clip đã sửa lưu `_v2`, không ghi đè; mã HL khoá sau lần xuất đầu; Autocut trong dự án không phải 9:16 thì tạo dự án highlight mới. Phím tắt: Ctrl/⌘+Shift+H (Autocut), +N (tạo clip con), +E (xuất clip con).
- iPhone bị hệ điều hành tắt khi đang tạm dừng xuất → lần mở sau hỏi "Tiếp tục / Huỷ".
- Android tối thiểu: M1 + M2 + gói dự án F-073; các phần AI nặng (phụ đề tự động, tự quét từ tục, tự học, tải link, thumbnail) chưa có; bắt đầu sau khi MVP trên 3 nền tảng chính xong.
- Gói dự án đuôi `.acpkg`; xuất xong không đọc lại toàn bộ gói (có tuỳ chọn "kiểm kỹ"); nhập xong trên điện thoại gợi ý xoá file gói.
- Tự dựng talkshow: không hiện điểm số đề xuất; chạy lại quy tắc mặc định giữ chỗ đã sửa tay; nguồn > 4 giờ thì chặn.
- App nhắc cài lại trên iPhone trước 2 ngày khi sắp hết hạn 7 ngày.
- Encoder phần cứng lỗi khi xuất → tự chuyển sang encoder phần mềm nhưng phải báo rõ cho người dùng.

## Quyết định đã chốt (2026-12-09) — F-075 kênh điều khiển cho trợ lý AI
- App đang mở có kênh điều khiển cục bộ (MCP + CLI `autocut`) để AI/script đọc và sửa timeline realtime; mốc **M2**, chỉ Windows + macOS.
- Server trong app Flutter (qua EngineApi, cùng đường thao tác tay); chỉ IPC cục bộ (named pipe / unix socket), **không mở HTTP** ở bản đầu; mặc định tắt, có token.
- AI được tự xuất video không hỏi (không ghi đè); xoá ≥ 10 clip hoặc > 30% thời lượng, đổi khung hình/fps, mở dự án khác → người dùng xác nhận trong app.
- AI chỉ undo bước do AI tạo; nhiều bước = một batch nguyên tử (1 bước undo), không khoá thao tác của người dùng.
- Kết nối mới không cần bấm "Cho phép" (token là đủ; có tuỳ chọn bật). AI được đọc phụ đề/transcript và từ tục đã gắn cờ; có lệnh nhập media ngay đợt đầu.
- Không làm điều khiển từ máy khác và chế độ không giao diện ở MVP.

## Quyết định đã chốt (2026-12-16) — format highlight
- Preset "Highlight mặc định" theo clip mẫu của chủ dự án: 9:16 1080×1920 30 fps nền đen, khung 16:9 vừa ngang căn giữa dọc; tiêu đề trắng viền đen + bóng, mỗi dòng có dải cọ vàng #F9D308, nằm ngay trên khung (F-074 mục 4a).
- Tiêu đề tối đa 2 dòng, cỡ cố định; dài quá thì gắn cờ để người dùng tự rút gọn (không tự co chữ, không cắt chữ).
- Xuất highlight mặc định H.264 ~6 Mbps.
- Font chữ tiêu đề: không lấy file font từ app khác; dùng font gốc có giấy phép hợp lệ hoặc font OFL tương tự.

## Quyết định đã chốt (2026-12-17) — font, phụ đề highlight, tính năng tham khảo
- Đổi được font chữ/tiêu đề: bộ 16 họ font OFL kèm app (`engine/assets/fonts/`, đủ dấu tiếng Việt) + font cài trên máy; font thiếu dấu gắn cờ nhưng vẫn chọn được; máy thiếu font → dùng font mặc định của mẫu và báo; không làm đậm giả; không nhắc kiểm giấy phép font máy.
- Gói `.acpkg` không kèm file font máy (chỉ ghi tên). Đổi font tiêu đề chỉ áp clip con đang sửa, có lệnh "áp cho mọi tiêu đề".
- Font phụ đề highlight: **Texturina** 700 (OFL, kèm app; bộ kèm app thành 16 họ).
- Mẫu highlight (và hồ sơ talkshow mẫu) bật sẵn phụ đề karaoke `hl_sub_karaoke_v1` (M3): 1 dòng dưới khung nguồn, chữ trắng, chỉ từ đang nói vàng #FAFF0B; mặc định 3 từ/câu (chỉnh 1–5); câu quá rộng thì chia câu ngắn hơn, không xuống dòng, không co chữ.
- Tính năng tham khảo: F-076…F-079 ở v2, F-080 Could v2 (chỉ ghi thư mục đồng bộ trên máy, không đăng nhập đám mây); F-071 tự giảm nhạc khi có giọng, F-036 nhận dạng theo khối, F-063 giới hạn N clip (mặc định tắt) ở M3; F-072 −14 LUFS khi xuất ở v2, mẫu highlight không bật. B-roll không lấy nguồn ngoài. F-039 TTS chuyển Won't.

## Quyết định đã chốt (2026-12-23) — font tiêu đề highlight
- Tiêu đề highlight `hl_yellow_v1` dùng **Texturina 700, cỡ 68 px** (thay đề xuất Baloo 2 cỡ 78, vì câu mẫu bị tràn); cùng font với phụ đề. Vẫn cỡ cố định, tối đa 2 dòng, người dùng đổi được font.

## Quyết định đã chốt (2026-12-24) — GitHub
- Code để ở repo **công khai** github.com/huanhoang2121/autocut; commit bằng tài khoản `huanhoang2121` với email ẩn danh của GitHub. Không đưa email, đường dẫn máy cá nhân hay clip của team vào repo.

## Quyết định đã chốt (2026-12-24) — mặc định M2, thumbnail và Mac Intel
- Nền canvas hai cấp: nền dự án (mặc định đen) + nền riêng từng clip khi cần.
- Phần nhạc/hình vượt quá cuối video chính: không xuất.
- Thêm nhạc: âm lượng 100%, tự cắt theo cuối video, fade vào 0,6 s, ra 3,5 s; nhắc giảm xuống 20% khi có giọng.
- Thu âm: tắt tiếng dự án khi thu, đếm ngược 3 s; trợ lý AI không được tự bật micro.
- Hình chồng: rộng 35% khung, góc phải trên. Chữ động: mờ dần, trượt, phóng to, gõ chữ; mặc định tắt.
- Phím tắt: Shift+T tốc độ, Shift+M nhạc, Shift+V thu âm, Shift+P hình chồng.
- Thumbnail (F-066) có 3 mẫu theo ảnh chủ dự án gửi: "Tâm sự đêm khuya", "Live hằng ngày", "Đi cùng Pew"; tiêu đề Francois One, nhãn talkshow Roboto đậm (F-066 mục 7). Bộ font kèm app thành 17 họ (thêm Francois One).
- Bản macOS hỗ trợ **cả Mac chip Apple và chip Intel** (macOS 12+): build riêng từng kiến trúc rồi ghép thành một app.

## Quyết định đã chốt (2026-12-26) — tiêu đề talkshow
- Tự dựng talkshow (F-063): tiêu đề clip tự rút câu hỏi còn vừa đủ ý, tối đa 2 dòng, không chép cả câu (thay cho "dài quá thì gắn cờ để người dùng tự rút gọn" ở riêng phần này). Vẫn không co chữ, không cắt giữa vế câu; người dùng sửa được.

## Quyết định đã chốt (2026-12-30) — tạo nhạc nền
- F-081: người dùng mô tả, app tự tạo nhạc nền **không lời, đúng vibe vlog**; độ dài chọn sẵn 30 giây / 1 / 2 / 3 phút; chạy trên máy, máy nào đủ sức thì mở. Dùng cả hai: ACE-Step 1.5 (Windows, Mac) và YuE2 (Mac). Không đóng gói mô hình YuE2 trong app vì giấy phép.

## Quyết định đã chốt (2026-12-31) — sandbox macOS
- Tắt App Sandbox cho bản macOS, để app ghi được file xuất ra và chạy được chương trình ngoài (YuE2, yt-dlp). Bản iOS không đổi.

## Phạm vi
Nguồn sự thật về tính năng là `docs/01-requirements/backlog.md`.
