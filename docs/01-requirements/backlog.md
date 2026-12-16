# Backlog — Autocut

> Cập nhật: 2026-12-16 (lần 17 — **Đã chốt 2026-12-16 từ clip highlight mẫu của chủ dự án:** preset "Highlight mặc định" của F-074/F-063 = canvas 1080×1920 30 fps nền đen, khung 16:9 vừa ngang căn giữa dọc, chữ tiêu đề đứng yên trên khung nguồn (cách ≈ 42 px), chữ trắng viền đen + bóng, mỗi dòng một dải nền vàng #F9D308 mép nét cọ — F-074 mục 4a; F-015 thêm nền theo từng dòng + mép nét cọ. Chữ tiêu đề luôn tối đa 2 dòng, cỡ cố định 78 px, quá dài chỉ gắn cờ (Đã chốt 2026-12-16, Q-F074-6); preset xuất highlight H.264 ~6 Mbps (thay ~12 Mbps). Giai đoạn/ưu tiên/thống kê **không đổi**) · Người viết: BA
> Lần 16 (2026-12-09 — **Đã chốt 2026-12-09 (chủ dự án chốt theo đề xuất, Q-F075-1 … 6 + ADR-012):** F-075 **M2**, Windows/macOS; chỉ IPC cục bộ, không HTTP; AI tự xuất không hỏi (không ghi đè); xoá ≥ 10 clip hoặc > 30% thời lượng, đổi khung hình/fps, mở dự án khác cần xác nhận; AI chỉ undo bước của AI; nhiều bước = nhóm lệnh nguyên tử 1 bước undo, không khoá thao tác người dùng; không cần bấm "Cho phép" khi kết nối; AI đọc được transcript + từ tục đã gắn cờ; có lệnh nhập media ngay đợt đầu; không điều khiển từ máy khác, không chế độ không giao diện ở MVP. Thống kê **không đổi**) · Người viết: BA
> Lần 15 (2026-12-09 — **yêu cầu mới của chủ dự án 2026-12-09:** "chức năng terminal cho các AI truy cập để chỉnh sửa timeline, không cần đóng app, chỉnh sửa và hiển thị realtime" → **mới F-075** Kênh điều khiển cho trợ lý AI và script (máy chủ MCP cục bộ + CLI `autocut`, dùng chung giao thức — đề xuất BA, Dev chốt bằng ADR), **Should**, **MVP (M2) — đề xuất BA, chờ chốt Q-F075-1**, chỉ Windows/macOS, Ready. MVP 38 → **39**, Should 15 → **16**, tổng 74 → **75**, Ready 37 → **38**, M2 13 → **14**) · Người viết: BA
> Lần 14 (2026-12-07 — **Đã chốt 2026-12-07 (chủ dự án chốt theo đề xuất):** F-074 tên file `{ngày live}_{HL}_{title}` (bỏ ký tự không hợp lệ đầu/cuối title, title tạm `HLxx` tính là rỗng), `_v2` khi xuất lại, mã HL khoá sau lần xuất đầu, Autocut ở dự án không phải 9:16 tạo dự án highlight mới, Autocut trên đoạn chưa là clip con tự tạo clip con (1 bước undo), phím tắt Ctrl/⌘+Shift+H/N/E; F-023 iPhone bị hệ điều hành tắt khi đang tạm dừng → hỏi Tiếp tục/Huỷ, encoder phần cứng lỗi → tự chuyển phần mềm + báo rõ; F-073 đuôi `.acpkg`, không đọc lại toàn gói (tuỳ chọn "Kiểm kỹ"), gợi ý xoá gói sau nhập trên điện thoại; F-063 không điểm số, chạy lại giữ chỗ sửa tay, chặn nguồn > 4 giờ, mở lại buổi → dự án mới " (2)"; **bản Android tối thiểu** = M1 + M2 + F-073, bắt đầu sau khi MVP 3 nền tảng chính xong; nhắc cài lại iPhone trước 2 ngày (PRD NFR-09a). Trả lời báo cáo AC của Tester 2026-12-05 (làm rõ trong từng đặc tả + PRD NFR-12, mục 6.3). Giai đoạn/ưu tiên/thống kê **không đổi**) · Người viết: BA
> Lần 13 (2026-12-05 — **Đã chốt 2026-12-05 (yêu cầu mới của chủ dự án):** clip tự thêm có nút **"Autocut highlight"** (tự chèn chữ, áp format), dự án có nhiều **clip con** có title, **xuất chọn lọc** theo danh sách, tên file theo title, **xuất chạy nền trên điện thoại** → **mới F-074** (Should, **MVP M3**, Windows/macOS/iOS, Ready); F-023 thêm **mục 8a chạy nền** (chờ xác minh kỹ thuật iOS); F-063 mục 10, 13, 15, 19 cập nhật; đóng DQ-33. MVP 37 → **38**, Should 14 → **15**, tổng 73 → **74**, Ready 36 → **37**, M3 14 → **15**) · Người viết: BA
> Lần 12 (2026-12-05 — **Đã chốt 2026-12-05:** **ưu tiên nền tảng đổi** — iOS, macOS, Windows là nền tảng chính; **Android là nền tảng phụ** (không chặn phát hành MVP/mốc, được phép chậm hơn và thiếu tính năng nặng), thay "phát hành cùng lúc 4 nền tảng"; Galaxy S20 FE là thiết bị tham chiếu phụ, chỉ tiêu Android là mục tiêu mềm (PRD mục 6.1). Phân phối iOS: tài khoản Apple miễn phí trước, sau Apple Developer + TestFlight nội bộ (PRD mục 6.2). DQ-20: preset từ tục theo creator mang kèm tham số (F-051 mục 4c). DQ-24: tên người dùng điền sẵn tên tài khoản hệ điều hành (F-058 mục 7a). Giai đoạn/ưu tiên/thống kê **không đổi**) · Người viết: BA
> Lần 11 (2026-12-05 — **Đã chốt 2026-12-05: Q-F073-1 … Q-F073-4** theo đề xuất BA: F-073 gói "Đầy đủ" mặc định (Must), **"Chỉ đoạn được dùng" Should MVP M3** (có acceptance criteria), "Bản nhẹ (proxy)" **v2** (phần v2 của F-073, không tách mã); nhập luôn tạo dự án mới, không ghi đè; không chia gói nhiều file; không mật khẩu/mã hoá. Số liệu hiệu năng F-073 vẫn là đề xuất (Q-F073-5). Giai đoạn/ưu tiên/thống kê **không đổi**) · Người viết: BA
> Lần 10 (2026-12-05 — **Đã chốt 2026-12-05: Q-F063-2, Q-F001-2**: cần sửa tiếp trên điện thoại dự án dựng trên máy tính ngay MVP → **mới F-073 Xuất/nhập gói dự án** (Must, **MVP M3**, cả 4 nền tảng, không máy chủ, Ready). MVP 36 → 37, Must 22 → 23, tổng 72 → 73, Ready 35 → 36, M3 13 → 14) · Người viết: BA
> Lần 9 (2026-12-05 — **Đã chốt 2026-12-05: Q-20e, Q-F058-1**: F-063 tự dựng talkshow ở MVP **chỉ trên máy tính (Windows, macOS)**, điện thoại không có; danh sách nhạc cấm dùng chung — **mọi người dùng gỡ cấm được** trong app, hợp nhất theo **thay đổi mới nhất thắng**, có lịch sử. Giai đoạn/ưu tiên/thống kê không đổi) · Người viết: BA
> Lần 8 (2026-12-05 — **chủ dự án chốt Q-27, Q-29, Q-30 (một phần), Q-31, Q-32**: F-063 bộ quy tắc Talkshow → **MVP M3**; F-071 → **MVP M3**; F-070, F-072 giữ **v2**; kiểu xử lý từ tục theo **preset creator** (mặc định chung "piu"); thumbnail **chỉ trích câu**, không tự viết lại bằng mô hình ngôn ngữ; danh sách nhạc cấm + nhật ký nguồn **dùng chung cả team**; "đái"/"ỉa" giữ với cờ "dễ bắt nhầm". Còn mở trong Q-30: nâng F-022 lên Should, gộp F-040 vào F-070) · Người viết: BA
> Lần 7 (2026-12-05 — **đã nhận 2 skill quy trình edit của chủ dự án**: talkshow livestream (gồm highlight, tắt tiếng, thumbnail) và vlog. F-052 có bộ mặc định; F-051/F-053/F-054 tắt sát âm tiết + quét kỹ + "đoạn chửi nhiều"; F-063 đặc tả đầy đủ bộ quy tắc Talkshow hỏi–đáp (Ready, đề xuất M3); F-066–F-069 thay [CHỜ SKILL] (F-067–F-069 Ready); F-062 tải H.264+AAC ≤ 1080p, kiểm tra âm thanh, tên theo ngày live; F-036 lọc câu ảo giác + từ điển tên riêng; F-009 tốc độ tới 100x; F-014 âm lượng tới +12 dB; F-058 nhật ký nguồn + danh sách nhạc bị cấm; **mới F-070, F-071, F-072** cho vlog) · Người viết: BA
> Lần 6: S20 FE bản Exynos 990; mô hình AI đóng gói sẵn; F-023 bộ mã hoá Nhanh/Chất lượng cao; F-062 trình tải lỗi thời; F-036 bộ đệm nhận dạng.
> Chỉ tiêu hiệu năng đo trên **thiết bị tham chiếu** (PRD mục 6.1): MacBook Pro M1 16 GB, laptop i5-1135G7 RAM 16 GB, iPhone 15 Pro Max, Galaxy S20 FE **bản Exynos 990**. *(Đã chốt 2026-12-05: 3 máy đầu là thiết bị chính — chỉ tiêu bắt buộc; S20 FE là thiết bị phụ — mục tiêu mềm.)*
> **Nền tảng (Đã chốt 2026-12-05):** chính = **iOS, macOS, Windows**; phụ = **Android**. Cột "Giai đoạn" và mốc M1/M2/M3 tính theo 3 nền tảng chính; bản Android theo sau, được phép thiếu tính năng nặng (~~danh sách tối thiểu — Q-33~~ **Đã chốt 2026-12-07:** tối thiểu M1 + M2 + F-073; bắt đầu sau khi MVP trên 3 nền tảng chính xong — mục 4).
> Ưu tiên MoSCoW: **Must** (thiếu thì không phát hành được giai đoạn đó) · **Should** (quan trọng, nên có) · **Could** (có thì tốt) · **Won't** (không làm — không còn ý nghĩa hoặc ngoài phạm vi).
> Giai đoạn: **MVP** (chia mốc M1/M2/M3 — chủ dự án đã đồng ý) → **v2** → **v3**. Trạng thái: **Draft** (mới có mô tả ngắn) · **Ready** (đã có đặc tả đầy đủ, sẵn sàng cho Designer).
> Persona: P1 vlog · P2 highlight · P3 talkshow (xem `PRD.md`). Người dùng là **thành viên team** (app nội bộ, không phát hành công khai, không thu phí).

## 1. Nguyên tắc xếp hạng
1. **Nền móng trước:** những gì mọi loại video đều cần (dự án, import, timeline, cắt, preview, export) là Must MVP.
2. **Giá trị cho 3 loại video chủ lực:** tính năng phục vụ cùng lúc nhiều persona, hoặc là "nút thắt thời gian" lớn nhất của một persona, được kéo lên sớm.
   - **Xuất 9:16 + nền mờ + PiP + bố cục nhiều vùng (F-064)** → MVP vì là đầu ra chính của P2. F-064 **Must M2** (yêu cầu chủ dự án 2026-12-04: khoanh nhiều vùng trên clip gốc, sắp vào khung mới, preset theo creator; diễn giải đã xác nhận, tối đa **5 vùng**/clip; facecam tròn và bố cục thay đổi theo thời gian → v2 qua F-033/F-030).
   - **Phụ đề tự động tiếng Việt (F-036)** → **Must MVP (M3)** — chủ dự án đã chốt (Q-01). Từ tục trong phụ đề mặc định thay bằng "piu" (mỗi âm tiết một "piu").
   - **Cắt khoảng lặng (F-037)** → **Should MVP (M3)** — chủ dự án đã chốt (Q-01).
   - **AI chạy offline trên thiết bị** (Q-02, Q-13): nhận dạng giọng nói, tách nhạc, hồ sơ giọng. Không có nhánh cloud cho AI.
   - **Tắt tiếng từ cấm (F-051–F-054)** → **Must MVP**. F-051/F-054 không cần AI (M2); F-052/F-053 cần nhận dạng giọng nói (M3, cùng F-036). Cập nhật 2026-12-04: âm thay thế mặc định tiếng **"piu"** (kèn/còi vui), số tiếng theo số âm tiết, đổi/import được; **ưu tiên chỉ bỏ giọng** tại vùng, giữ nhạc/tiếng game (cần tách nguồn F-056; không có thì tắt toàn bộ âm clip).
   - **Tự học từ nhạy cảm (F-065)** → **Should MVP (M3)**: học từ thao tác tắt tay F-054 → gợi ý thêm vào F-052 → F-053 bắt được lần sau. Phần học theo phát âm có điều kiện (spike không đạt → v2).
   - **Xử lý nhạc bản quyền (F-055–F-061):**
     - **F-055** tắt/giảm/thay nhạc theo vùng → **Must MVP (M2)**.
     - **F-058** nhạc của tôi + trích nhạc từ clip → **Should MVP (M2)**.
     - **F-056** tách nhạc khỏi giọng nói (AI, offline) → **Should MVP (M3), có điều kiện** — chủ dự án đồng ý: spike → **vòng tối ưu** → vẫn không đạt mới lùi đầu v2 (Q-15a). Còn mở: chỉ desktop nếu mobile chậm (Q-15b), ưu tiên sạch nhạc/giọng tự nhiên (Q-16). Nay còn là nền tảng cho phạm vi "chỉ bỏ giọng" của F-051.
     - **F-057** phát hiện đoạn nhạc → **Should v2**.
     - **F-059** thư viện nhạc online → **Should v2**; có thể là **kho nhạc nội bộ do team tự quản lý** (Q-18).
     - **F-060** hồ sơ giọng (thêm **tự học giọng từ clip**) + **F-061** giữ người nói bỏ ca sĩ → **Should v2**.
   - **Nhập video từ link YouTube (F-062)** → **Should MVP (M3)**: yêu cầu chủ dự án 2026-12-04; không cần AI, làm song song được; rủi ro điều khoản nền tảng và thành phần tải hay hỏng (xem F-062). Chủ dự án chốt (2026-12-04): **chỉ video công khai**, có trên **desktop và mobile**, điện thoại **chỉ tải qua Wi-Fi**; Dev BE khảo sát thư viện mã nguồn mở (gợi ý yt-dlp, youtube_explode_dart) và chốt bằng ADR. Chưa Must vì vẫn import file được (Q-20a chưa trả lời).
   - **Tự động dựng highlight/talkshow (F-063)** → **Should MVP (M3), Ready** cho bộ quy tắc Talkshow hỏi–đáp — **chủ dự án chốt 2026-12-05 (Q-30, đồng thời trả lời Q-20d)**; cần F-036, F-037, F-052, F-053, F-062, F-066 cùng M3. **Highlight game** (F-063 mục 18) vẫn **v2, Draft** (chưa có skill). Hồ sơ creator có thêm preset xử lý từ tục (Q-27). **Nền tảng (Đã chốt 2026-12-05 — Q-20e):** ở MVP **chỉ Windows, macOS**; iOS/Android không có chức năng này, chỉ mở/sửa tiếp dự án đã dựng bằng tính năng thường nếu dự án có trên máy (F-063 mục 19; ~~chuyển dự án sang điện thoại còn mở — Q-F063-2, Q-F001-2~~ → **Đã chốt 2026-12-05:** chuyển bằng gói dự án **F-073**, M3).
   - **Clip con + "Autocut highlight" + xuất chọn lọc (F-074)** → **Should MVP (M3)** — Đã chốt 2026-12-05 (yêu cầu chủ dự án): đoạn người dùng tự thêm/khoanh có nút "Autocut highlight" tự lấy câu hỏi từ nhận dạng, chèn chữ tiêu đề, áp format theo hồ sơ creator (không bắt buộc gõ tay — đóng DQ-33); mỗi dự án nhiều clip con có mã HL + title; xuất mỗi clip con thành file riêng tên theo title, **danh sách chọn** với trạng thái Chưa xuất/Đã xuất/Đã sửa sau khi xuất/Lỗi; xuất **chạy nền trên điện thoại** (F-023 mục 8a — chờ xác minh kỹ thuật iOS). **Tách mã riêng** vì F-063 chỉ có trên máy tính, còn F-074 dùng cho mọi dự án và có trên iOS (Android khi có bản Android). Phần clip con + xuất không cần AI, làm sớm được; phần Autocut cần F-036 + hồ sơ creator (M3).
   - **Gói dự án (F-073)** → **Must MVP (M3)** — Đã chốt 2026-12-05 (Q-F063-2, Q-F001-2): xuất dự án + media đã dùng + phụ đề, vùng tắt tiếng, âm "piu" tự import, preset creator thành **một file**; nhập trên cả 4 nền tảng, sửa tiếp bằng tính năng thường; người dùng tự chuyển file (cáp, AirDrop, Drive, chia sẻ hệ thống), **không máy chủ**; kiểm tra dung lượng trống, formatVersion; phần thiết bị đích không hỗ trợ (F-063 trên điện thoại) giữ nguyên, chỉ đọc/báo rõ. Xếp M3 cùng F-063 (lý do nghiệp vụ chính); Dev làm sớm hơn được vì chỉ phụ thuộc F-001/F-002. ~~Tuỳ chọn giảm kích thước (chỉ đoạn được dùng / bản nhẹ) là đề xuất (Q-F073-1).~~ **Đã chốt 2026-12-05 (Q-F073-1 … 4):** loại gói "Đầy đủ" mặc định (Must); **"Chỉ đoạn được dùng"** (đệm 2 s mỗi bên) **Should, M3**; **"Bản nhẹ (proxy)" để v2** (phần v2 của F-073, không tách mã — tương tự phần highlight game của F-063); nhập dự án đã có trên máy **luôn tạo dự án mới**, không ghi đè; **không** chia gói nhiều file; **không** mật khẩu/mã hoá ở MVP. F-050 đồng bộ qua máy chủ vẫn v3.
   - **Tự tạo thumbnail (F-066–F-069)** — quy tắc lấy từ phần thumbnail trong skill talkshow (không có skill thumbnail riêng): mẫu "Tâm sự đêm khuya" mỗi phần talkshow + mẫu thumbnail cả buổi live, người rất to, chữ 2 dòng cùng bề rộng, không che mặt, lật ảnh, xoá nền người, PNG 1280×720. **F-066** Should M3 (Q-23); **F-067/F-068/F-069** Should v2, **Ready**. Xoá nền ảnh tĩnh: F-066 mục 13, đề xuất v2 (Q-24). **Chữ thumbnail (Q-29 chốt 2026-12-05):** app **chỉ trích** câu hỏi/bỏ bớt từ, người dùng tự viết lại; **không** dùng mô hình ngôn ngữ để tự viết lại (ngoài phạm vi, tránh làm app nặng).
   - **Vlog (P1) — từ skill vlog:** **F-071** tự điều chỉnh âm lượng nhạc theo cảnh (ducking, keyframe mượt) → **Should MVP (M3)** — chủ dự án chốt 2026-12-05 (Q-30); ở M3 tự nhận loại cảnh, tự có keyframe âm lượng trên clip nhạc (F-071 mục 8). **F-070** tự dựng vlog theo nhịp nhạc và **F-072** chuẩn hoá loudness → **Should v2** (chốt 2026-12-05). **Còn mở (Q-30, chưa chốt):** nâng **F-022** beat marker Could → Should (đầu vào của F-070); **gộp F-040** vào F-070 — bảng giữ nguyên tới khi chủ dự án trả lời.
   - **Từ tục theo creator (Q-27 chốt 2026-12-05):** kiểu xử lý (piu / tắt hẳn / giảm) đặt được riêng cho từng creator (F-051 mục 4c); mặc định chung vẫn "piu". **"đái", "ỉa"** giữ trong bộ mặc định F-052 với cờ "dễ bắt nhầm" (Q-32).
   - **Nhạc bị cấm dùng chung (Q-31 chốt 2026-12-05):** danh sách nhạc bị cấm + nhật ký nguồn nhạc **dùng chung toàn team**; MVP (M2) chia sẻ bằng xuất/nhập file; đồng bộ tự động khi có dịch vụ nội bộ (cùng hạ tầng F-059, giai đoạn sau) — F-058 mục 7. **Gỡ cấm (Đã chốt 2026-12-05 — Q-F058-1):** mọi người dùng gỡ cấm được trong app; mỗi bản ghi có trạng thái cấm/đã gỡ cấm + thời điểm + người thay đổi; hợp nhất theo **thay đổi mới nhất thắng** (thay "cấm luôn thắng"), giữ lịch sử — F-058 mục 7a–7c.
   - **Kênh điều khiển cho trợ lý AI/script (F-075)** → **Should MVP (M2)** — **Đã chốt 2026-12-09** (Q-F075-1 … 6 theo đề xuất; kỹ thuật ở ADR-012: server trong app, chỉ IPC cục bộ, không HTTP). Yêu cầu chủ dự án 2026-12-09: trợ lý AI chạy trong terminal (và script) đọc/sửa timeline của **app đang mở**, giao diện cập nhật ngay. Lý do M2: cần engine thật + danh mục lệnh M1 (cắt, trim, di chuyển, âm lượng…) và lệnh M2 (vùng tắt tiếng, chữ) mới đủ thay phần lớn việc skill talkshow đang làm bằng cách sửa file dự án của app khác khi app đó đóng; lệnh M3 (phụ đề, keyframe nhạc, clip con) tự có trên kênh khi engine thêm. Should vì mọi việc vẫn làm tay được. Mặc định **tắt**, chỉ IPC cục bộ + token (không cần bấm "Cho phép"), chỉ báo "AI đang điều khiển" + nhật ký, mỗi lệnh/nhóm lệnh nguyên tử = 1 bước undo, AI chỉ undo bước của AI, không khoá thao tác người dùng; AI tự xuất (không ghi đè); xoá ≥ 10 clip hoặc > 30% thời lượng, đổi khung hình/fps, mở dự án khác cần xác nhận; xoá dự án/xoá-ghi đè file bị chặn. **Chỉ Windows/macOS** ở MVP; không điều khiển từ máy khác, không chế độ không giao diện.
   - **Text template/lower-third (F-017), khử ồn (F-038)** → **v2** sớm.
3. **Rủi ro kỹ thuật cao, ít persona cần** (tách nền, motion tracking, upscale, stabilize, đổi giọng) → v3.
4. **Phụ thuộc dịch vụ máy chủ** (thư viện tài nguyên/kho nội bộ, đồng bộ) → v2/v3.
5. **App nội bộ, không thương mại** (chủ dự án 2026-12-04): bỏ watermark của app, gói trả phí, giới hạn bản miễn phí; tính năng chia sẻ/marketing không còn ý nghĩa → **Won't**. Logo/watermark **của creator** (F-046) vẫn giữ vì là nhu cầu dựng.

## 2. Danh sách tính năng

### A. Cốt lõi
| Mã | Tính năng | Ưu tiên | Giai đoạn | Trạng thái | Persona | Lý do xếp hạng |
|---|---|---|---|---|---|---|
| F-001 | Quản lý dự án (tạo, lưu, tự lưu nháp, mở lại) | Must | MVP (M1) | Ready | Tất cả | Nền móng; không mất công sức |
| F-002 | Import video/ảnh/nhạc (gồm **MKV/FLV** file ghi livestream) | Must | MVP (M1) | Ready | Tất cả | Nền móng; P2 cần file nguồn dài; MKV/FLV đã chốt (Q-F002-1) |
| F-003 | Tỉ lệ khung hình 9:16/16:9/1:1/4:5 | Must | MVP (M1) | Ready | Tất cả | 9:16 là đầu ra chính của P2 |
| F-004 | Nền canvas (màu, blur, ảnh) | Should | MVP (M2) | Draft | P2 | Nền mờ khi đưa video 16:9 vào khung 9:16; dùng bởi F-064 |
| F-005 | Timeline nhiều track + kéo thả, zoom, snap (gồm sóng âm) | Must | MVP (M1) | Ready | Tất cả | Nền móng |
| F-006 | Undo/redo | Must | MVP (M1) | Ready | Tất cả | Nền móng |
| F-007 | Xem trước (preview) & tua | Must | MVP (M1) | Ready | Tất cả | Bắt buộc để dựng |
| F-008 | Split/trim/xoá/nhân bản clip | Must | MVP (M1) | Ready | Tất cả | Thao tác dùng nhiều nhất |
| F-009 | Tốc độ clip (hằng số) **0,1x–100x**, "vừa với thời lượng" | Must | MVP (M2) | Ready | P1, P2 | Tua nhanh/slow-motion; timelapse 30–55x của vlog (skill) |
| F-010 | Tốc độ curve (biến thiên) | Could | v2 | Draft | P1 | Hiệu ứng nâng cao |
| F-011 | Reverse (phát ngược) | Could | v2 | Draft | P1 | Ít dùng |
| F-012 | Freeze frame (dừng hình) | Should | v2 | Draft | P2 | Nhấn mạnh khoảnh khắc |
| F-013 | Crop/xoay/lật/scale/vị trí | Must | MVP (M1) | Ready | Tất cả | Bắt buộc để chuyển 16:9 → 9:16 |
| F-014 | Âm thanh clip: âm lượng **0–400% (tới +12 dB)**, tắt tiếng, tách audio | Must | MVP (M1) | Ready | Tất cả | Cân giọng nói/nhạc; giọng vlog đẩy +12 dB (skill) |
| F-015 | Text: font, màu, viền, bóng, nền | Must | MVP (M2) | Ready | Tất cả | Tiêu đề, phụ đề thủ công; nền cho style F-036 |
| F-016 | Text animation in/out | Should | MVP (M2) | Draft | P1, P2 | Tăng hấp dẫn |
| F-017 | Text template & lower-third (tên người nói) | Should | v2 | Draft | P3, P2 | MVP làm thủ công bằng F-015 |
| F-018 | Nhạc nền | Must | MVP (M2) | Draft | P1, P2 | Dựa trên F-002, F-005, F-014. Skill vlog: nhạc chạy suốt video, nhiều bài nối tiếp theo phần, chuyển bài tại điểm cắt (chi tiết tự động ở F-070) |
| F-019 | Hiệu ứng âm thanh (SFX) | Should | v2 | Draft | P2 | Cần thư viện tài nguyên (F-048); MVP import file SFX tự có |
| F-020 | Voiceover (thu âm trong app) | Must | MVP (M2) | Draft | P1 | Trong phạm vi MVP đã chốt |
| F-021 | Fade in/out âm thanh | Should | MVP (M2) | Draft | P1, P3 | Chi phí thấp. Skill vlog: nhạc vào 0,6 s đầu, ra 3–4 s cuối |
| F-022 | Beat marker (tự phát hiện nhịp bài nhạc, tempo > 150 BPM tính nửa) | Could *(đề xuất Should — Q-30, **chưa chốt**)* | v2 | Draft | P1 | Đầu vào bắt buộc của F-070 (skill vlog cắt theo beat) |
| F-023 | Export MP4 720p–4K, 24–60fps, có tiến độ (không watermark app); bộ mã hoá Nhanh (phần cứng, mặc định) / Chất lượng cao (x264/x265 — GPL, chỉ hợp lệ vì app nội bộ); **rời app khi đang xuất trên điện thoại** (mục 8a — Đã chốt 2026-12-05, **sửa 2026-12-05: iPhone tạm dừng an toàn + thông báo nhắc + tự tiếp tục, không xuất ngầm; Android xuất ngầm**, đạt từ M3; **Đã chốt 2026-12-07:** app bị tắt khi đang tạm dừng → hỏi Tiếp tục/Huỷ; encoder phần cứng lỗi → tự chuyển mã hoá phần mềm, báo rõ) | Must | MVP (M1) | Ready | Tất cả | Nền móng |

### B. Nâng cao
| Mã | Tính năng | Ưu tiên | Giai đoạn | Trạng thái | Persona | Lý do xếp hạng |
|---|---|---|---|---|---|---|
| F-024 | Transition giữa clip | Must | MVP (M3) | Draft | P1 | Trong phạm vi MVP đã chốt |
| F-025 | Filter (LUT) | Should | MVP (M3) | Draft | P1 | Đồng bộ màu vlog |
| F-026 | Chỉnh màu cơ bản | Should | MVP (M3) | Draft | P1 | Trong phạm vi MVP đã chốt |
| F-027 | Chỉnh màu HSL | Could | v2 | Draft | P1 | Chuyên sâu |
| F-028 | Hiệu ứng video (rung, glitch, zoom…) | Could | v2 | Draft | P2 | Cần bộ tài nguyên |
| F-029 | Animation clip (in/out/combo) | Could | v2 | Draft | P2 | Tạm thay bằng transition |
| F-030 | Keyframe + easing | Should | v2 | Draft | P2, P1 | Zoom khuôn mặt; bố cục F-064 thay đổi theo thời gian (chủ dự án: không cần ở MVP) |
| F-031 | Picture-in-picture (clip khác chồng trên track overlay) | Should | MVP (M2) | Draft | P2, P3 | Logo, clip phụ; facecam cùng nguồn nay dùng F-064 |
| F-032 | Blend mode | Could | v3 | Draft | P1 | Ít dùng |
| F-033 | Mask | Should | v2 | Draft | P2 | Facecam hình tròn (chủ dự án: không cần ở MVP) |
| F-034 | Chroma key (phông xanh) | Could | v2 | Draft | P2 | Một số nguồn có phông xanh |
| F-035 | Sticker/GIF | Could | v2 | Draft | P2 | Cần thư viện tài nguyên |

### C. AI (mọi tính năng AI chạy offline trên thiết bị)
| Mã | Tính năng | Ưu tiên | Giai đoạn | Trạng thái | Persona | Lý do xếp hạng |
|---|---|---|---|---|---|---|
| F-036 | Phụ đề tự động tiếng Việt (tạo, sửa, style, che từ tục bằng "piu", nhập/xuất SRT, bộ đệm nhận dạng cục bộ dùng chung giữa dự án) | Must | MVP (M3) | Ready | P2, P3 | Chủ dự án chốt (Q-01); nút thắt lớn nhất của P2/P3 |
| F-037 | Cắt khoảng lặng tự động | Should | MVP (M3) | Draft | P3 | Chủ dự án chốt (Q-01); thao tác lặp nhiều nhất của P3 |
| F-038 | Khử ồn giọng nói | Should | v2 | Draft | P3, P1 | Thu âm ngoài trời |
| F-039 | Chuyển văn bản thành giọng nói (TTS) | Could | v2 | Draft | P2 | Cần giọng Việt chất lượng, chạy trên thiết bị |
| F-040 | Auto cut theo nhạc | Could | v3 | Draft | P1 | Phụ thuộc F-022. **Đề xuất gộp vào F-070** (Q-30, **chưa chốt**) |
| F-041 | Tách nền người | Could | v3 | Draft | P2, P3 | Rủi ro cao; phần **ảnh tĩnh** cho thumbnail (F-066/F-069) có thể tách làm sớm hơn (Q-24) |
| F-042 | Chống rung (stabilize) | Could | v3 | Draft | P1 | Rủi ro hiệu năng |
| F-043 | Đổi giọng | Could | v3 | Draft | P2 | Ít liên quan quy trình chính |
| F-044 | Upscale | Could | v3 | Draft | P2 | Rủi ro hiệu năng |
| F-045 | Motion tracking | Could | v3 | Draft | P2 | Phức tạp nhất |

### D. Khác
| Mã | Tính năng | Ưu tiên | Giai đoạn | Trạng thái | Persona | Lý do xếp hạng |
|---|---|---|---|---|---|---|
| F-046 | Logo/watermark **của creator** (preset dùng lại cho nhiều dự án) | Should | v2 | Draft | P2, P3 | Nhu cầu dựng (không phải watermark của app); MVP chèn logo bằng ảnh overlay (F-031) |
| F-047 | Chia sẻ trực tiếp lên mạng xã hội | **Won't** | — | — | — | **App nội bộ** (2026-12-04): chia sẻ/marketing không còn ý nghĩa; lưu file + chia sẻ qua hệ điều hành (F-023) là đủ |
| F-048 | Thư viện tài nguyên (SFX, font, sticker) — có thể là **kho nội bộ team** | Should | v2 | Draft | Tất cả | Cần máy chủ; phần nhạc ở F-059 |
| F-049 | Template dự án | Could | v3 | Draft | P2, P3 | Một phần nhu cầu đã có ở preset F-064; xem gộp với "hồ sơ creator" của F-063 (Q-F063-1) |
| F-050 | Đồng bộ dự án qua máy chủ | Could | v3 | Draft | P1, P3 | Làm trên máy tính rồi sửa trên điện thoại — MVP đã có cách chuyển thủ công bằng F-073 |
| F-073 | **Xuất/nhập gói dự án** (một file: dự án + media đã dùng + phụ đề, vùng tắt tiếng, âm "piu" tự import, preset creator; nhập trên ~~cả 4 nền tảng~~ iOS/macOS/Windows (Android khi có bản Android — Đã chốt 2026-12-05); không máy chủ; kiểm tra dung lượng trống; formatVersion; phần không hỗ trợ giữ nguyên, chỉ đọc/báo rõ; ~~giảm kích thước — đề xuất~~ loại gói "Chỉ đoạn được dùng" Should M3, "Bản nhẹ" v2 — Đã chốt 2026-12-05, Q-F073-1; nhập luôn tạo dự án mới, không chia gói, không mã hoá — Q-F073-2/3/4) | Must | **MVP (M3)** *(Đã chốt 2026-12-05 — Q-F063-2, Q-F001-2)* | Ready | P3, P2, P1 | Chủ dự án cần sửa tiếp trên điện thoại dự án dựng trên máy tính (F-063 chỉ có trên máy tính) |

### E. Kiểm duyệt âm thanh (tắt tiếng từ cấm)
| Mã | Tính năng | Ưu tiên | Giai đoạn | Trạng thái | Persona | Lý do xếp hạng |
|---|---|---|---|---|---|---|
| F-051 | Vùng tắt tiếng (tắt hẳn / **âm thay thế "piu"** theo số âm tiết / giảm; phạm vi **chỉ giọng** hoặc toàn bộ âm clip; fade mép, đi theo clip, undo, export; vùng 0,15–0,45 s/âm tiết; mức ≤ 0,1% coi như tắt) | Must | MVP (M2) | Ready | P2, P3, P1 | Nền tảng chung; phần "chỉ giọng" phụ thuộc F-056. Kiểu xử lý đặt được **theo creator** (preset), mặc định chung "piu" (Q-27 chốt 2026-12-05); preset **mang kèm tham số** âm thay thế + mức % (DQ-20 — Đã chốt 2026-12-05) |
| F-052 | Danh sách từ cấm (**bộ mặc định 27 mục từ skill**, biến thể nghe nhầm có điều kiện, quy tắc "mẹ/má" từ đệm vs nghĩa đen, cờ "dễ bắt nhầm", cụm gợi ý nhận dạng, nhập/xuất, nguồn "học được", mẫu phát âm) | Must | MVP (M3) | Ready | P2 | Đầu vào bắt buộc của F-053, F-036; Q-F052-1 đã đóng; "đái"/"ỉa" giữ với cờ "dễ bắt nhầm" (Q-32 chốt 2026-12-05) |
| F-053 | Tự động tắt tiếng từ cấm (nhận dạng offline có mốc từng từ → **tắt sát âm tiết, bám điểm trũng năng lượng** → duyệt → áp dụng; **quét kỹ có gợi ý**; đánh dấu **clip "đoạn chửi nhiều"**; dùng dữ liệu tự học) | Must | MVP (M3) | Ready | P2, P3 | Nhu cầu cốt lõi của P2; thực tế nhận dạng chỉ bắt ~55% (35/64) trong đoạn chửi |
| F-054 | Tắt tiếng thủ công bằng click trên sóng âm (một click = một bướu âm tiết, trũng ≥ 3 dB) | Must | MVP (M2) | Ready | P2, P3, P1 | Bước bắt buộc song song F-053; không cần AI; nguồn dữ liệu cho F-065 |
| F-065 | **Tự học từ nhạy cảm** từ thao tác tắt tay (văn bản + mẫu phát âm → gợi ý → duyệt → quét lần sau bắt được; xem/xoá dữ liệu) | Should | MVP (M3) *(phần phát âm có điều kiện)* | Ready | P2 | **Mới 2026-12-04**; giảm dần việc tắt tay |

### F. Xử lý nhạc bản quyền
| Mã | Tính năng | Ưu tiên | Giai đoạn | Trạng thái | Persona | Lý do xếp hạng |
|---|---|---|---|---|---|---|
| F-055 | Tắt/giảm/thay nhạc theo vùng chọn | Must | MVP (M2) | Ready | P2, P1 | Không cần AI; dự phòng nếu F-056 trễ |
| F-056 | Tách nhạc khỏi giọng nói (AI offline; giọng / nhạc / còn lại; A-B) | Should | MVP (M3) *(có điều kiện)* | Ready | P2, P1, P3 | Nền tảng cho phạm vi "chỉ giọng" của F-051; spike → vòng tối ưu → vẫn không đạt mới lùi đầu v2 (chủ dự án đồng ý) |
| F-057 | Tự động phát hiện đoạn nhạc / giọng hát → duyệt → áp dụng hàng loạt | Should | v2 | Ready | P2, P3 | MVP làm tay được |
| F-058 | Nhạc của tôi + trích xuất nhạc từ clip + **nhật ký nguồn nhạc, danh sách nhạc bị cấm sau khiếu nại — dùng chung toàn team** (MVP: xuất/nhập file; đồng bộ tự động khi có dịch vụ nội bộ; **mọi người dùng gỡ cấm được, thay đổi mới nhất thắng, có lịch sử**) | Should | MVP (M2) | Ready | P2, P1 | Nguồn nhạc thay thế không cần mạng; quy tắc nhạc an toàn bản quyền từ skill vlog; dùng chung cả team (Q-31 chốt 2026-12-05); gỡ cấm (Q-F058-1 chốt 2026-12-05); tên người dùng điền sẵn tên tài khoản hệ điều hành (DQ-24 — Đã chốt 2026-12-05) |
| F-059 | Thư viện nhạc online / **kho nhạc nội bộ team** (thông tin giấy phép, ghi công) | Should | v2 | Ready *(phụ thuộc Q-18)* | Tất cả | Giữ vì video vẫn đăng công khai; kho nội bộ là phương án đơn giản |
| F-060 | Hồ sơ giọng người nói (mẫu tay + **tự học giọng từ clip**, lưu cục bộ, xoá được) | Should | v2 | Ready | P2, P3 | Đầu vào của F-061; dữ liệu sinh trắc học (Q-22) |
| F-061 | Giữ giọng người nói, bỏ giọng ca sĩ | Should | v2 | Ready | P2 | Rủi ro kỹ thuật rất cao, phụ thuộc F-056 |

### G. Bố cục & tự động hoá highlight/talkshow — bổ sung 2026-12-04
| Mã | Tính năng | Ưu tiên | Giai đoạn | Trạng thái | Persona | Lý do xếp hạng |
|---|---|---|---|---|---|---|
| F-062 | Nhập video từ link YouTube/URL (**chỉ video công khai**; mặc định **H.264 + AAC ≤ 1080p**, **kiểm tra có âm thanh**, **tên theo ngày live giờ VN**; tiến độ, hàng đợi, tạm dừng/huỷ, tiếp tục khi mất mạng, **điện thoại chỉ qua Wi-Fi**, xác nhận quyền, báo lỗi "trình tải cần cập nhật" + log, không máy chủ tải hộ; desktop + mobile) | Should | MVP (M3) | Ready | P2, P3 | Yêu cầu chủ dự án; không cần AI; nâng Must chưa trả lời (Q-20a) |
| F-063 | Tự động dựng highlight / talkshow — bộ quy tắc **Talkshow hỏi–đáp** (mỗi clip 1 câu hỏi + trả lời, 30 s–3 phút, không cắt chữ, bỏ chen ngang, giữ màn trả lời bằng bài hát, danh sách loại bỏ, chữ câu hỏi 1–2 dòng, mỗi dòng ≤ 972 px ở 78 px (~26–28 ký tự — sửa 2026-12-16), phân biệt nói chuyện/game theo độ sáng; 2 đầu ra: highlight 9:16 + talkshow dài 16:9; xuất hàng loạt `<MMDDYYYY>_HLxx`; **MVP chỉ Windows/macOS**) | Should | **MVP (M3)** — bộ quy tắc Talkshow *(chốt 2026-12-05, Q-30)*; highlight game: v2 | Ready *(highlight game: Draft)* | P2, P3 | Quy tắc đã có từ skill talkshow; hồ sơ creator gồm preset xử lý từ tục (Q-27); chỉ máy tính ở MVP (Q-20e chốt 2026-12-05) |
| F-074 | **Clip con highlight: nút "Autocut highlight" & xuất chọn lọc theo title** (đoạn tự thêm → tự chèn chữ câu hỏi từ nhận dạng, áp format hồ sơ creator, nắn mép không cắt chữ; clip con có mã HL + title; xuất mỗi clip con một file tên theo title; danh sách chọn + trạng thái đã xuất/đã sửa; xuất lô khi rời app: iPhone tạm dừng–tự tiếp tục, Android chạy ngầm — F-023 mục 8a) | Should | **MVP (M3)** *(Đã chốt 2026-12-05)* | Ready | P2, P3 | Yêu cầu chủ dự án; dùng cho mọi dự án, có trên iOS (F-063 chỉ máy tính); thay "bắt buộc nhập chữ" (DQ-33) |
| F-064 | Bố cục nhiều vùng từ một clip gốc (khoanh **tối đa 5 vùng** trên preview, gán vào canvas, bo góc/viền, mẫu bố cục, preset theo creator, áp nhiều clip) | Must | MVP (M2) | Ready | P2 | Đầu ra 9:16 chính của P2; thay cách nhân bản clip + crop; diễn giải đã xác nhận (Q-19). Facecam tròn (F-033) và bố cục thay đổi theo thời gian (F-030) → v2 |

### H. Thumbnail — bổ sung 2026-12-04
| Mã | Tính năng | Ưu tiên | Giai đoạn | Trạng thái | Persona | Lý do xếp hạng |
|---|---|---|---|---|---|---|
| F-066 | Trình sửa thumbnail (lấy khung hình, canvas 1280×720 + 9:16/1:1, lớp ảnh/chữ/logo, **mẫu "Tâm sự đêm khuya" + mẫu cả buổi live**, chữ nhiều màu/gradient, **2 dòng cùng bề rộng**, quy tắc người rất to/không che mặt/lật ảnh, xoá nền ảnh tĩnh (Should, đề xuất v2), nhiều phương án, xuất PNG/JPG, tên theo ngày live) | Should | MVP (M3) | Ready | P3, P2 | Không cần AI; quy tắc từ skill talkshow (Q-23, Q-24) |
| F-067 | Gợi ý khoảnh khắc (trong đúng phần talkshow, ưu tiên khung thuộc highlight, chọn khung ít nhòe nhất bước 0,1 s; lọc mặt nhòe/nhắm mắt) | Should | v2 | Ready | P3, P2 | AI hình + âm; dùng chung phân tích F-063 |
| F-068 | Gợi ý chữ thumbnail (từ câu hỏi highlight, 2 dòng in hoa, dòng 1 ≤ 12 ký tự, dòng 2 ≤ 20; chỉ bỏ từ; che từ cấm) | Should | v2 *(sớm nhất M3)* | Ready | P3, P2 | Phụ thuộc F-036, F-063; **chỉ trích câu**, người dùng tự viết lại — tự viết lại bằng mô hình ngôn ngữ là ngoài phạm vi (Q-29 chốt 2026-12-05) |
| F-069 | Tự tạo phương án thumbnail (bộ thumbnail buổi live: mỗi phần 1 + cả buổi 1; ảnh to, mặt 35–40% bề rộng, chữ đè mặt ≤ 5%, lật ảnh, xoá nền) | Should | v2 | Ready | P3, P2 | Phụ thuộc F-066, F-067, F-068 |

### I. Vlog tự động (P1) — bổ sung 2026-12-05 từ skill vlog
| Mã | Tính năng | Ưu tiên | Giai đoạn | Trạng thái | Persona | Lý do xếp hạng |
|---|---|---|---|---|---|---|
| F-070 | Tự dựng vlog theo nhịp nhạc (teaser 10–17 s, montage 2–3 nhịp/cảnh, cắt nói chuyện ở khoảng nghỉ, timelapse 8 nhịp, magic jump cut 3 nhịp/bước, hàng nhạc theo phần, **chỉnh nhạc lại sau khi người dùng sửa**) | Should | v2 *(chốt 2026-12-05 — Q-30)* | Ready | P1 | Quy trình vlog thật của chủ dự án; gộp F-040 (đề xuất, **chưa chốt**) |
| F-071 | Tự điều chỉnh âm lượng nhạc theo cảnh (bảng mức đã duyệt: 1,0 / 0,7 / 0,2; xuống 1 s trước lời nói, lên 0,7–1,5 s sau; keyframe sửa được; ở M3 tự nhận loại cảnh + keyframe âm lượng riêng cho clip nhạc) | Should | **MVP (M3)** *(chốt 2026-12-05 — Q-30)* | Ready | P1, P3 | Trả lời Q-F014-3; nỗi đau "nhạc đè giọng" |
| F-072 | Chuẩn hoá loudness (giọng ≈ −18 LUFS, tối đa +12 dB; nhạc ≈ −12 LUFS) | Should | v2 *(chốt 2026-12-05 — Q-30)* | Ready | P1, P3 | Trả lời Q-F014-2 |

### J. Tự động hoá & tích hợp — bổ sung 2026-12-09
| Mã | Tính năng | Ưu tiên | Giai đoạn | Trạng thái | Persona | Lý do xếp hạng |
|---|---|---|---|---|---|---|
| F-075 | **Kênh điều khiển cho trợ lý AI và script** (app đang mở nhận lệnh cục bộ: đọc trạng thái dự án — timeline, clip, phụ đề, vùng tắt tiếng, playhead; chạy **cùng bộ lệnh sửa** như thao tác tay; giao diện cập nhật ≤ 300 ms; mỗi lệnh/nhóm lệnh = 1 bước undo; tua, **chụp khung hình preview**, xuất video; danh sách lệnh tự mô tả, kết quả JSON; truy cập qua **MCP** và **CLI `autocut`** chung giao thức, chỉ IPC cục bộ, không HTTP — Đã chốt 2026-12-09, ADR-012; mặc định tắt, chỉ cục bộ + token, chỉ báo "AI đang điều khiển" + nhật ký; thao tác tay ưu tiên; xoá dự án/xoá-ghi đè file bị chặn; xoá ≥ 10 clip hoặc > 30% thời lượng, đổi khung hình/fps, mở dự án khác, tải link, sửa dữ liệu dùng chung cần xác nhận; AI tự xuất không hỏi; AI đọc được transcript + từ tục đã gắn cờ) | Should | **MVP (M2)** *(Đã chốt 2026-12-09 — Q-F075-1)* | Ready | P2, P3, P1 | Yêu cầu chủ dự án 2026-12-09; cho skill talkshow/vlog điều khiển Autocut trực tiếp khi app đang mở thay vì sửa file dự án khi app đóng. **Chỉ Windows/macOS** ở MVP |

### Ngoài phạm vi (không cấp mã)
- **Che/làm mờ miệng** tại vùng tắt tiếng — chủ dự án: không cần (Q-F051-2). Phụ đề che bằng "piu" (F-036).
- Watermark của app, gói trả phí, giới hạn bản miễn phí, tính năng marketing — app nội bộ.
- Nhận diện bài hát/kiểm tra bản quyền với cơ sở dữ liệu nhạc — xem xét v3 (Q-17a).
- **Tự viết lại/tóm tắt chữ thumbnail bằng mô hình ngôn ngữ** — chủ dự án chốt 2026-12-05 (Q-29): app chỉ trích câu, người dùng tự viết lại (tránh làm app nặng).

## 3. Thống kê theo giai đoạn
| Giai đoạn | Số tính năng | Must | Should | Could | Won't |
|---|---|---|---|---|---|
| MVP | 39 | 23 | 16 | 0 | — |
| v2 | 26 | 0 | 17 | 9 | — |
| v3 | 9 | 0 | 0 | 9 | — |
| Won't | 1 | — | — | — | 1 (F-047) |
| **Tổng** | **75** | 23 | 33 | 18 | 1 |

Ready: 38 tính năng (F-001, F-002, F-003, F-005, F-006, F-007, F-008, F-009, F-013, F-014, F-015, F-023, F-036, F-051, F-052, F-053, F-054, F-055, F-056, F-057, F-058, F-059, F-060, F-061, F-062, F-063 *(bộ quy tắc Talkshow)*, F-064, F-065, F-066, F-067, F-068, F-069, F-070, F-071, F-072, F-073, F-074, **F-075**).

Thay đổi lần 15–16 (2026-12-09 — yêu cầu chủ dự án; giai đoạn M2 **Đã chốt 2026-12-09**, Q-F075-1): thêm **F-075** Kênh điều khiển cho trợ lý AI và script, **Should MVP (M2)**, Ready → MVP 38 → **39** (Should 15 → **16**), tổng 74 → **75**, Ready 37 → **38**, M2 13 → **14**.
Thay đổi lần 13 (Đã chốt 2026-12-05 — yêu cầu chủ dự án): thêm **F-074** Clip con highlight / Autocut highlight / xuất chọn lọc, **Should MVP (M3)**, Ready → MVP 37 → **38** (Should 14 → **15**), tổng 73 → **74**, Ready 36 → **37**, M3 14 → **15**. Yêu cầu chạy nền khi xuất nằm trong F-023 (mục 8a), không tách mã.

Thay đổi lần 11 (Đã chốt 2026-12-05 — Q-F073-1 … Q-F073-4): **không đổi thống kê**. F-073 vẫn tính một dòng Must MVP (M3); "Chỉ đoạn được dùng" là phần Should bên trong F-073 ở M3; "Bản nhẹ (proxy)" là phần v2 của F-073 (không tách mã, không cộng vào cột v2).

Thay đổi lần 10 (Đã chốt 2026-12-05 — Q-F063-2, Q-F001-2): thêm **F-073** Xuất/nhập gói dự án, **Must MVP (M3)**, Ready → MVP 36 → **37** (Must 22 → **23**), tổng 72 → **73**, Ready 35 → **36**, M3 13 → **14**. Bảng lần 9 (MVP 36, Must 22, tổng 72, Ready 35) giữ ở lịch sử dưới đây.

Thay đổi lần 8 (chủ dự án chốt 2026-12-05 — Q-30): **F-063** (bộ quy tắc Talkshow) và **F-071** chuyển v2 → **MVP M3** → MVP từ 34 lên **36** tính năng (Should 12 → 14), v2 từ 28 xuống **26** (Should 19 → 17). F-063 được tính ở MVP; phần highlight game của F-063 vẫn làm ở v2 (không tách mã riêng). Số Ready không đổi (**35**).

Đề xuất còn chờ chủ dự án chốt (chưa tính vào bảng — phần còn mở của Q-30): F-022 Could → **Should**; F-040 **gộp vào F-070**.

Lịch sử: lần 7 đề xuất kéo F-063 lên M3 và F-071 có thể M3 — đã chốt ở lần 8.

## 4. Mốc nội bộ trong MVP (chủ dự án đã đồng ý chia M1/M2/M3 — 2026-12-04)
~~Phát hành MVP **cùng lúc 4 nền tảng** (Windows, macOS, iOS, Android) — mỗi mốc phải chạy trên cả 4 nền tảng.~~ **Đã chốt 2026-12-05:** mỗi mốc phải chạy trên **3 nền tảng chính (iOS, macOS, Windows)**; **Android là nền tảng phụ** — không chặn mốc/phát hành, được phép ra sau và thiếu tính năng nặng (AI, xử lý nguồn dài); tính năng thiếu phải báo rõ "chưa hỗ trợ trên Android" (PRD NFR-01). Phân phối: iOS tài khoản Apple miễn phí → Apple Developer + TestFlight nội bộ; Android APK (PRD mục 6.2). **Ngoại lệ (Đã chốt 2026-12-05 — Q-20e):** F-063 (M3) chỉ có trên Windows/macOS; dự án F-063 chuyển sang điện thoại bằng **F-073** (M3, ~~cả 4 nền tảng~~ bắt buộc iOS/macOS/Windows, Android khi có bản Android — Đã chốt 2026-12-05, Q-F063-2).
- **Bản Android (Đã chốt 2026-12-07 — Q-33, Q-34):** **bắt đầu sau khi MVP (M1–M3) trên 3 nền tảng chính xong**; chưa có hạn. Tối thiểu: toàn bộ **M1 + M2** và **F-073** (gói dự án). Chưa có: F-036 phụ đề tự động, F-053 tự quét từ tục, F-065/F-060 tự học, F-062 tải link, F-066–F-069 thumbnail. Phần M3 khác (đề xuất BA, không bắt buộc ở bản Android đầu): F-074 phần không AI; F-037, F-056, F-071, F-024–F-026, export "Chất lượng cao" khi kịp. Tính năng thiếu báo "chưa hỗ trợ trên Android" (PRD NFR-01).
- **M1 – Vòng tối thiểu (10):** F-001, F-002 (gồm MKV/FLV), F-003, F-005 (gồm sóng âm), F-006, F-007, F-008, F-013, F-014, F-023 → tạo được clip 9:16/16:9 và xuất MP4.
- **M2 – Nội dung & bố cục highlight (14):** F-004, F-009, F-015, F-016, F-018, F-020, F-021, F-031, **F-064** (bố cục nhiều vùng + preset creator), **F-051, F-054** (tắt tiếng thủ công, âm "piu"; phạm vi "chỉ giọng" bật khi có F-056, trước đó dùng dự phòng), **F-055, F-058** (nhạc bản quyền thủ công), **F-075** (kênh điều khiển cho trợ lý AI/script — Đã chốt 2026-12-09; **chỉ Windows/macOS**; làm được ngay khi engine thật của M1 chạy, phủ lệnh M1 trước rồi tự có thêm lệnh M2/M3 khi engine thêm). *(Lần 14 là 13 tính năng, nay 14.)*
- **M3 – AI offline & tăng tốc (15 — lần 12 là 14):** **F-074** (clip con + Autocut highlight + xuất chọn lọc — Đã chốt 2026-12-05; phần clip con/xuất không AI làm được từ M2; phần Autocut cần F-036 + hồ sơ creator F-063; kèm **F-023 mục 8a** rời app khi xuất — Đã chốt 2026-12-05: iPhone tạm dừng + tự tiếp tục, Android chạy ngầm), **F-073** (gói dự án — Đã chốt 2026-12-05; không AI, chỉ phụ thuộc F-001/F-002 nên làm song song được từ M2; phải xong cùng F-063 để sửa tiếp trên điện thoại; loại gói "Đầy đủ" Must + "Chỉ đoạn được dùng" Should — Q-F073-1), F-024, F-025, F-026, **F-036, F-037, F-052, F-053, F-065** (cùng nền tảng nhận dạng giọng nói offline), **F-056** (tách nhạc — có điều kiện; spike nên bắt đầu từ M1/M2 vì F-051 "chỉ giọng" phụ thuộc), **F-062** (nhập từ link — độc lập, có thể làm song song từ M2), **F-066** (trình sửa thumbnail thủ công — không AI, làm song song được; dựa F-015/F-013), **F-063** (tự dựng talkshow hỏi–đáp — chốt 2026-12-05; làm sau khi F-036, F-053, F-062 chạy được; highlight game để v2), **F-071** (âm lượng nhạc theo cảnh — chốt 2026-12-05; cần F-018, F-036; tự có keyframe âm lượng clip nhạc vì F-030 ở v2).
- **Đầu v2 (đề xuất thứ tự):** F-073 phần "Bản nhẹ (proxy)" (Đã chốt 2026-12-05 — Q-F073-1; thứ tự trong v2 chưa chốt); F-067, F-068, F-069 + xoá nền ảnh tĩnh (F-066 mục 13) → F-072, F-022, F-070 (vlog) → F-063 phần highlight game (khi có skill) → F-057 → F-060 (gồm tự học giọng) → F-061; F-059 khi chốt nguồn/kho nội bộ (Q-18) — cùng dịch vụ nội bộ để **đồng bộ danh sách nhạc cấm + nhật ký nguồn** dùng chung (F-058 mục 7).

## 5. Việc BA cần làm tiếp
- ~~Chốt số liệu chạy nền iOS (F-023 mục 8a) sau khi Dev BE báo kết quả xác minh~~ *(Đã chốt 2026-12-05: bỏ xuất ngầm trên iPhone — Q-F074-5 đã trả lời)*; ~~trả lời Q-F074-1 … Q-F074-4~~ *(Đã chốt 2026-12-07)*.
- Sau lần đo đầu của Tester: hiệu chỉnh các ngưỡng "đề xuất BA" (PRD NFR-12, các chỉ tiêu trong đặc tả) và trình chủ dự án chốt (open-questions Q-39).
- Viết đặc tả đầy đủ cho các tính năng MVP còn Draft: **F-037**, F-004, F-031, F-018, F-020, F-021, F-016, F-024, F-025, F-026. F-031 cần làm rõ ranh giới với F-064.
- **Đã nhận bộ skill (2026-12-05):** talkshow livestream (highlight + tắt tiếng + thumbnail) và vlog — đã ánh xạ vào F-009, F-014, F-036, F-051–F-054, F-058, F-062, F-063, F-066–F-069, F-070–F-072. Chưa có: skill highlight **game** (F-063 mục 18), font/file mẫu thumbnail gốc, skill talkshow/podcast thu sẵn nhiều người nói (P3 ngoài livestream).
- F-071 nay ở M3: đặc tả F-018 (nhạc nền, M2) phải để chỗ cho keyframe âm lượng trên clip nhạc (F-071 mục 8).
- Khi viết đặc tả F-018, F-021, F-024: dùng quy tắc vlog đã ghi ở F-070/F-071 (nhạc nối nhiều bài, fade 0,6 s đầu / 3–4 s cuối, transition ghép 0,47 s cho review).
- F-075 (Q-F075-1 … 6 đã chốt 2026-12-09): khi viết đặc tả mỗi tính năng có lệnh mới (F-018, F-021, F-037…) ghi rõ mức quyền trên kênh F-075 (được phép / cần xác nhận / không cho phép) nếu khác mặc định.
