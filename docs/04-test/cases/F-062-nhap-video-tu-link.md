# Test case — F-062 Nhập video từ link YouTube/URL
Đặc tả: `docs/01-requirements/features/F-062-nhap-video-tu-link.md` (Ready) · Mốc: M3 (Should) · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu: danh sách link test do team chuẩn bị (chỉ video team có quyền dùng): video công khai ngắn (< 2 phút), VOD livestream PewPew 3,5 giờ, video riêng tư, không công khai cần đăng nhập, chỉ hội viên, giới hạn độ tuổi, video đã xoá, giới hạn khu vực, livestream đang phát, playlist, link video trong playlist, link sai, video chỉ có VP9/AV1 ≤ 1080p (nếu tìm được), video có phụ đề tiếng Việt. Mạng: Wi-Fi ≥ 10 Mbps; công cụ giới hạn băng thông/ngắt mạng (Clumsy/Network Link Conditioner). Công cụ đối chứng tốc độ: một trình tải dòng lệnh phổ biến cùng mạng.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-062-01 | P1 | AC 1 | Màn hình chính và kho media dự án | Dán link công khai; bấm giờ | ≤ 5 s hiện ảnh đại diện, tiêu đề, kênh, thời lượng, ngày đăng, danh sách chất lượng. |
| TC-F-062-02 | P1 | AC 1 | 22 dòng link (2 dòng trùng, 1 link sai) | Dán | Nhận tối đa 20; trùng giữ 1; link sai báo lỗi riêng, link khác vẫn xử lý. (Ghi hành vi với link thứ 21–22.) |
| TC-F-062-03 | P1 | AC 1, 7 | Link: đã xoá, giới hạn khu vực (VPN), livestream đang phát, link sai | Dán | Mỗi loại đúng thông báo riêng của đặc tả. |
| TC-F-062-04 | P1 | AC 1 | Link riêng tư, không công khai cần đăng nhập, chỉ hội viên, giới hạn độ tuổi | Dán | Lỗi nêu đúng loại + "Autocut chỉ tải được video công khai"; không xác định được loại → câu chung; không có lối đăng nhập. |
| TC-F-062-05 | P2 | AC 1 | Link video trong playlist; link chỉ playlist | Dán | Chỉ tải video chỉ ra; link playlist báo "chưa hỗ trợ danh sách phát". |
| TC-F-062-06 | P1 | AC 2 | Kênh chưa đánh dấu | Tải không tick xác nhận; tick + "đánh dấu kênh của team"; tải video khác cùng kênh; xoá kênh trong cài đặt | Không tick không tải được; câu chữ đúng; lần sau không hỏi; xoá kênh thì hỏi lại. |
| TC-F-062-07 | P1 | AC 2 | Đã tải | Xem thông tin truy vết | Link, tiêu đề, kênh, ngày giờ tải, chất lượng, xác nhận quyền (thời điểm hoặc "kênh của team"). |
| TC-F-062-08 | P1 | AC 3 | Nguồn có tới 2160p60 | Xem danh sách chất lượng | Đủ mức kèm fps, dung lượng ước tính (nếu có); mặc định cao nhất ≤ 1080p; đổi mặc định được (mức ứng dụng). |
| TC-F-062-09 | P1 | AC 3 | Nguồn có H.264 1080p và VP9 1080p | Tải mặc định; ffprobe | MP4, video `h264` ≤ 1080p, audio `aac`. |
| TC-F-062-10 | P2 | AC 3 | Nguồn chỉ có VP9/AV1 | Tải | Chuyển đổi hoặc chọn luồng tương thích, có báo; file import được F-002. |
| TC-F-062-11 | P1 | AC 3 | — | Tải "chỉ âm thanh"; tải kèm phụ đề tiếng Việt | Có file âm thanh import được; phụ đề nhập được như SRT (F-036 mục 8). |
| TC-F-062-12 | P1 | AC 3 | Giả lập kết quả không có luồng âm (luồng hình-only; hoặc âm ngắn hơn hình 3 s — Dev cung cấp cờ debug hoặc nguồn thật) | Tải | Không chuyển "hoàn tất"; báo "File tải về không có âm thanh / thiếu âm thanh" + tải lại; không đưa vào dự án/F-063. Âm ngắn hơn 1,5 s: hoàn tất bình thường. |
| TC-F-062-13 | P1 | AC 4 | 3 mục đang tải | Quan sát | Mỗi mục: %, đã tải/tổng, tốc độ, còn lại; cập nhật ≥ 1 lần/s. |
| TC-F-062-14 | P1 | AC 4 | 5 mục | Mặc định; cài đặt 1, 3, 4; sắp xếp lại thứ tự chờ | Đồng thời 2 (1–3 theo cài đặt; 4 bị chặn); sắp xếp được. |
| TC-F-062-15 | P1 | AC 4 | Đang tải | Dựng dự án khác, phát preview 60 s | Rớt khung vẫn đạt F-007 (≤ 5%). |
| TC-F-062-16 | P2 | AC 4 | Video 1080p 60 phút | Tải bằng app và công cụ đối chứng, cùng mạng, 3 lần | Thời gian app ≤ 1,5 × đối chứng. |
| TC-F-062-17 | P1 | AC 4 | VOD 3,5–4 giờ | Tải trọn, ffprobe | Không lỗi; file > 4 GB hợp lệ; import F-002 được. |
| TC-F-062-18 | P1 | AC 4 | Dung lượng trống < ước tính × 1,2; rồi đầy giữa chừng | Tải | Cảnh báo trước; đầy giữa chừng: tạm dừng, báo rõ, không file hỏng. |
| TC-F-062-19 | P1 | AC 5 | Đang tải 40% | Tạm dừng, tiếp tục | Tiếp từ 40% (không về 0) nếu nguồn cho phép; không thì báo và tải lại. |
| TC-F-062-20 | P1 | AC 5 | Đang tải | Huỷ (huỷ ở xác nhận; rồi xác nhận) | Dừng ≤ 2 s; xoá phần dở; "đã huỷ". |
| TC-F-062-21 | P1 | AC 5 | Đang tải | Ngắt mạng 2 phút rồi bật lại; ghi log thời điểm thử lại | ≥ 3 lần thử lại, khoảng chờ tăng dần; rồi "chờ mạng"; có mạng lại tự tiếp tục ≤ 30 s từ phần đã tải. |
| TC-F-062-22 | P1 | AC 5 | Đang tải | Kill app / rút nguồn desktop; mở lại | Mục hiện "tạm dừng", tiếp tục được từ phần đã tải; kho media không có file hỏng. |
| TC-F-062-23 | P2 | AC 5 | Mobile | Chuyển nền 5 phút | Tiếp tục nền hoặc tạm dừng; quay lại tiếp tục; trạng thái rõ. |
| TC-F-062-24 | P1 | AC 6 | Tải xong | Thử từng lựa chọn: thêm kho media dự án đang mở / tạo dự án mới / dựng tự động (desktop) / làm thumbnail / chỉ lưu; tải lần sau | Mỗi lựa chọn đúng; lần sau nhớ lựa chọn. |
| TC-F-062-25 | P1 | AC 6 | Link đã tải cùng chất lượng, file còn | Dán lại | Hỏi dùng lại (mặc định) / tải lại. |
| TC-F-062-26 | P1 | AC 6 | Desktop | Tải 2 video cùng tiêu đề; đổi thư mục mặc định | Không ghi đè; nhớ thư mục. Mobile: có thao tác lưu ra thư viện/thư mục thiết bị. |
| TC-F-062-27 | P1 | AC 6 | Mẫu tên "Theo tiêu đề"; tiêu đề có `/:?` và dấu tiếng Việt | Tải | Tên = tiêu đề (bỏ ký tự cấm, giữ dấu) + mã video. |
| TC-F-062-28 | P1 | AC 6 | Mẫu "Theo ngày live"; livestream bắt đầu 2026-11-28 20:30 UTC (hoặc VOD thật có giờ bắt đầu đã biết) | Tải | Thư mục + tên `11292026` (giờ VN), không dùng ngày đăng. Hai video cùng ngày live → hậu tố `_HHMMSS` giờ VN. Video không phải livestream → ngày đăng giờ VN + ghi "ngày đăng" trong truy vết. |
| TC-F-062-29 | P2 | AC 6 | — | Mở lịch sử tải | Danh sách, truy vết, mở thư mục (desktop), xoá file. Ngày live truyền sang F-063 (tên dự án `<MMDDYYYY>Talkshow`). |
| TC-F-062-30 | P1 | AC 7 | Bản app có trình tải bị làm lỗi thời có chủ đích (Dev/DevOps cung cấp build test) | Dán link công khai | Đúng nguyên văn "Trình tải video cần được cập nhật — vui lòng cập nhật app / liên hệ người phụ trách"; kiểm lại tối đa 1 lần, không thử lại nhiều lần. |
| TC-F-062-31 | P1 | AC 7 | Lần lượt từng tình huống bảng mục 7 (ngắt mạng; mobile chỉ 4G; video riêng tư; video đã xoá; trình tải lỗi thời) | Dán/tải | Mỗi tình huống đúng thông báo dòng của nó, không lẫn. |
| TC-F-062-32 | P1 | AC 7 | Hàng đợi 5 mục; trình tải lỗi thời | Tải | Các mục còn lại "tạm dừng — chờ cập nhật app"; **một** thông báo chung; phần đã tải giữ. |
| TC-F-062-33 | P1 | AC 7 | Đã gặp lỗi trình tải | Xem log cục bộ; sao chép/xuất thông tin lỗi | Log đủ trường (thời điểm, phiên bản app/trình tải, OS, thiết bị, link, bước, mã lỗi, chi tiết); sao chép/xuất ≤ 2 thao tác; không tự gửi lên máy chủ. Log giữ ≥ 30 ngày / 500 bản ghi. |
| TC-F-062-34 | P1 | AC 7 | Mục "chờ cập nhật app" | Cài bản app mới (trình tải đã sửa), mở lại | Hàng đợi + lịch sử còn nguyên; tiếp tục bằng 1 thao tác từ phần đã tải. |
| TC-F-062-35 | P1 | AC 8 / NFR-06 | Giám sát mạng (proxy/Wireshark) suốt luồng tải | Tải 1 video | Chỉ có kết nối tới nền tảng nguồn (và kênh phân phối nội bộ nếu có); không máy chủ trung gian; không gửi dữ liệu dự án/log. |
| TC-F-062-36 | P1 | AC 9 | iPhone/S20 FE chỉ có 4G | Dán link; bắt đầu tải | Không phân tích, không tải; thông báo "Chỉ tải video khi dùng Wi-Fi…"; mục "chờ Wi-Fi"; không có tuỳ chọn cho phép 4G. |
| TC-F-062-37 | P1 | AC 9 | Đang tải qua Wi-Fi | Tắt Wi-Fi (máy chuyển 4G); bấm giờ; bật lại Wi-Fi | Tạm dừng ≤ 5 s, "chờ Wi-Fi", báo; có Wi-Fi tự tiếp tục ≤ 30 s từ phần đã tải. |
| TC-F-062-38 | P2 | AC 9 | Hotspot từ điện thoại khác; Wi-Fi đánh dấu "có giới hạn dữ liệu" | Tải | Được tải (coi là Wi-Fi); ghi hành vi thực tế. |
| TC-F-062-39 | P2 | AC 9 | Desktop dùng USB tethering 4G | Tải | Không bị giới hạn. |
| TC-F-062-40 | P1 | F-002 | File tải về (mọi chất lượng mặc định) | Import F-002 | Luôn import được (TC-F-002-16). |
