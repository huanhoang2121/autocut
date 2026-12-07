# Test case — F-073 Xuất/nhập gói dự án
Đặc tả: `docs/01-requirements/features/F-073-xuat-nhap-goi-du-an.md` (Ready) · Mốc: M3 · Nền tảng: cả 4 (iOS, macOS, Windows chính; Android phụ)
Trạng thái mọi case: **Chưa chạy**. *(Cập nhật 2026-12-05: thêm TC-47 cho mục 2 (f2) — clip con F-074.)* Dự án mẫu **DA-FULL**: 20 clip (MR-01, MR-02, MR-07, ảnh, nhạc từ "Nhạc của tôi", video tải F-062), phụ đề F-036, 30 vùng tắt tiếng (đủ kiểu/phạm vi, có âm "còi" tự import), 3 vùng nhạc F-055, bố cục F-064 + preset creator "PewPew" (có preset từ tục, từ điển tên riêng), keyframe F-071, thumbnail F-066, dữ liệu F-063. Đường khứ hồi chính: **Windows → iPhone → macOS**.

### A. Xuất gói
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-073-01 | P1 | AC 1 | DA-FULL (từ danh sách và khi đang mở) | Chọn "xuất gói dự án" | Hiện tên, số media, dung lượng ước tính (so thực tế ≤ 10%), chọn nơi lưu. |
| TC-F-073-02 | P1 | AC 1 | Desktop: thư mục thường, ổ USB, ổ mạng; mobile | Lưu | Desktop lưu được mọi nơi; mobile lưu qua trình chọn file **và** mở chia sẻ hệ điều hành. |
| TC-F-073-03 | P1 | AC 1 | Dự án tên `Tâm sự: đêm/khuya?*` | Xem tên mặc định; lưu 3 lần cùng chỗ | `<tên>_<yyyyMMdd-HHmm>` với `: / ? *` (ký tự cấm trên bất kỳ nền tảng nào) thay `_`; đổi được; lần 2, 3 thêm ` (2)`, ` (3)` và báo, không ghi đè. |
| TC-F-073-04 | P1 | AC 1 | Dự án đang mở vừa có thay đổi (< 5 s) | Xuất gói; nhập ở máy khác | Gói chứa thay đổi vừa làm. |
| TC-F-073-05 | P1 | AC 2 | DA-FULL | Xuất; liệt kê nội dung gói (công cụ debug của Dev hoặc giải nén nếu định dạng cho phép) | Có đủ (a)–(g): dữ liệu dự án, mọi media gốc (SHA-256 trùng file gốc), âm "còi" (âm có sẵn chỉ ghi mã), hồ sơ creator + preset từ tục + preset bố cục + từ điển + mẫu thumbnail, truy vết F-062/F-063, thumbnail, thông tin gói (formatVersion, phiên bản app/nền tảng, thời điểm, mã toàn vẹn từng phần). |
| TC-F-073-06 | P1 | AC 2 / NFR-06 | DA-FULL trên máy có bộ đệm nhận dạng, dữ liệu tự học, mẫu phát âm, danh sách từ cấm, danh sách nhạc cấm | Xuất; tìm trong gói | **Không** có: bộ đệm nhận dạng, dữ liệu tự học/mẫu phát âm, hồ sơ giọng, danh sách từ cấm, danh sách nhạc cấm/nhật ký, cài đặt ứng dụng, ảnh thu nhỏ/sóng âm, mô hình AI. |
| TC-F-073-07 | P1 | AC 3 | DA-FULL | Xuất; trong lúc xuất mở/dựng dự án khác (desktop) | % + thời gian còn lại cập nhật ≥ 1 lần/s; dựng dự án khác được. |
| TC-F-073-08 | P1 | AC 3 | Mobile đang xuất | Chuyển nền 1 phút | Tiếp tục, hoặc báo gián đoạn và xoá file dở; không để gói hỏng. |
| TC-F-073-09 | P1 | AC 3 | Đang xuất 50% | Huỷ; bấm giờ; kiểm nơi lưu | Dừng ≤ 2 s; không còn file dở; dự án không đổi. |
| TC-F-073-10 | P1 | AC 3 | Đang xuất | Theo dõi thư mục đích trong lúc ghi; kill app giữa chừng | Không có file mang tên cuối cùng trước khi ghi xong + kiểm toàn vẹn; kill giữa chừng không để lại file trông như hoàn chỉnh. |
| TC-F-073-11 | P1 | AC 3 / NFR-07 | — | Xuất | SHA-256 media gốc và file dự án nguồn không đổi. |
| TC-F-073-12 | P2 | AC 3 | Desktop: dự án 20 clip, 10 GB, SSD; S20 FE: gói 5 GB | Xuất; so với thời gian HĐH chép cùng file trên cùng ổ | ≤ 1,5 lần; phần không phải media ≤ 5 s. |
| TC-F-073-13 | P1 | AC 4 | Dự án có 2 clip thiếu file | Xuất: Huỷ; rồi Tiếp tục; nhập ở máy đích, relink | Báo 2 clip + tên file; Huỷ không xuất; Tiếp tục: gói ghi "thiếu file"; máy đích relink được. |
| TC-F-073-14 | P1 | AC 4 | Ổ đích trống < ước tính + 5% | Xuất | Báo cần/còn bao nhiêu trước khi ghi; không ghi gì. |
| TC-F-073-15 | P1 | AC 4 | USB FAT32, gói > 4 GB | Xuất | Báo trước (nếu phát hiện được), nêu lý do, gợi ý nơi khác hoặc "Chỉ đoạn được dùng"; không tự chia nhiều file. |

### B. Nhập gói
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-073-16 | P1 | AC 5 | Gói DA-FULL trên 4 nền tảng | Nhập qua trình chọn file | Hoạt động trên cả 4. |
| TC-F-073-17 | P2 | AC 5 | — | iOS: AirDrop/mở từ Tệp/Drive "Mở bằng"; Android: chia sẻ tới app; desktop: kéo thả, nhấp đúp file | Nhận gói (Should). |
| TC-F-073-18 | P1 | AC 5 / NFR-05 | Chế độ máy bay; giám sát mạng | Nhập | Hoạt động; không có kết nối ra ngoài. |
| TC-F-073-19 | P1 | AC 6 | Gói 10 GB | Chọn file, bấm giờ đến khi hiện thông tin | ≤ 5 s: hợp lệ, formatVersion, phiên bản app, tên, số media, dung lượng cần. |
| TC-F-073-20 | P1 | AC 6 | Máy đích trống < cần + 1 GB | Nhập | Không bắt đầu, báo "Cần X GB, máy còn Y GB" + gợi ý; không ghi gì (dung lượng trống không đổi). |
| TC-F-073-21 | P1 | AC 6 | Gói có formatVersion lớn hơn app (từ build mới) | Nhập ở bản app cũ | Từ chối, câu báo đúng + phiên bản app đã xuất. |
| TC-F-073-22 | P1 | AC 6 | Gói từ mọi phiên bản app trước (lưu lại gói mẫu mỗi bản phát hành) | Nhập bằng bản mới | Nhập được, dự án nâng định dạng; file gói không bị sửa (SHA-256). |
| TC-F-073-23 | P1 | AC 6 | File MP4 đổi đuôi gói; file gói cắt cụt; gói sửa 1 byte trong media | Nhập | Không phải gói/hỏng: "File không phải gói dự án hợp lệ" hoặc báo lỗi toàn vẹn; không tạo dự án. (Ghi hành vi với gói hỏng 1 byte media — AC chưa nói rõ, xem báo cáo BA.) |
| TC-F-073-24 | P1 | AC 8 | Đang nhập 50% | Huỷ; bấm giờ | Dừng ≤ 2 s; xoá mọi thứ đã ghi; không có dự án dở. |
| TC-F-073-25 | P1 | AC 8 | Gói DA-FULL | Nhập, mở; so với nguồn (JSON dự án + trích 20 khung + danh sách vùng) | Dự án **mới**, tên như gói; timeline, clip, điểm cắt, chữ, phụ đề, vùng tắt tiếng (kiểu, âm, phạm vi), vùng nhạc, bố cục, keyframe, tỉ lệ, fps, playhead giống hệt; mở dự án 100 clip ≤ 3 s. |
| TC-F-073-26 | P1 | AC 8 | Dự án đã nhập trên iPhone (và S20 FE) | Cắt/trim, chữ, bố cục, vùng F-051/F-054, quét F-053, export | Hoạt động như dự án tạo trên máy đó. |
| TC-F-073-27 | P1 | AC 8 / NFR-08 | DA-FULL | Export cùng cài đặt trên Windows (nguồn) và iPhone, Mac (đích); ffprobe + so khung + so âm | Thời lượng ±1 khung; nội dung hình/tiếng giống (VMAF chéo tham khảo ≥ 95; vùng "piu" cùng vị trí ≤ 5 ms). |
| TC-F-073-28 | P2 | AC 8 | Gói 5 GB trên S20 FE; 10 GB desktop | Nhập, so thời gian chép file | ≤ 1,5 lần. |
| TC-F-073-29 | P1 | AC 9 | Máy đích chưa có âm "còi"; máy khác đã có "còi" cùng nội dung tên khác | Nhập | Máy 1: "còi" được thêm. Máy 2: dùng lại, không tạo bản trùng. |
| TC-F-073-30 | P1 | AC 9 | Máy đích có creator "PewPew" preset khác gói | Nhập; mở; chọn lần lượt 2 lựa chọn | Không ghi đè preset máy đích; dự án vừa nhập dùng preset trong gói (export giống nguồn); báo đúng câu; "thay bằng preset trong gói" / "lưu thành bản riêng `PewPew (nhập <ngày>)`" hoạt động. Máy chưa có creator: thêm vào. |
| TC-F-073-31 | P2 | AC 9 | Dự án dùng font tự import (nếu có) / font không có ở máy đích | Nhập, mở | Font đóng gói và cài (Should); thiếu: font thay thế + cảnh báo một lần liệt kê tên font. |

### C. Phần không hỗ trợ, khứ hồi, nhập lại, xoá, loại gói
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-073-32 | P1 | AC 10 | Dự án dựng bằng F-063 trên Windows | Nhập vào iPhone, mở | Mở được; dữ liệu F-063 giữ nguyên; clip/chữ câu hỏi/vùng sửa được; thao tác F-063 không hiện hoặc kèm thông báo; khi mở lần đầu có **một** thông báo liệt kê phần không hỗ trợ; xem lại được. |
| TC-F-073-33 | P1 | AC 10 | Vùng "Chỉ giọng" trên máy nguồn có F-056; máy đích không có F-056 (hoặc tắt) | Nhập, export | Nếu gói kèm kết quả tách: export giống nguồn. Nếu không: dùng dự phòng toàn bộ âm và **báo rõ** số vùng dự phòng. Không im lặng ra kết quả khác. |
| TC-F-073-34 | P1 | AC 10 | Windows → iPhone (sửa: thêm 2 vùng, đổi 1 chữ) → xuất gói → macOS | Mở trên Mac, chạy lại thao tác F-063 | Dữ liệu F-063 còn và dùng tiếp được; thay đổi trên iPhone còn. |
| TC-F-073-35 | P1 | AC 11 | Máy đã có dự án X (cùng mã) | Nhập gói X; lần 2 khứ hồi về chính máy gốc | Báo và tạo dự án mới `X (nhập dd-MM-yyyy HH:mm)`; X cũ không đổi; không có lựa chọn ghi đè. |
| TC-F-073-36 | P2 | AC 11 | 2 dự án nhập cùng media | Xoá 1 dự án (xoá media) | Dự án kia vẫn phát được. |
| TC-F-073-37 | P1 | AC 12 | Dự án từ gói | Xoá dự án | Hỏi xoá kèm media (mặc định có), hiện dung lượng giải phóng; media còn dự án khác dùng không bị xoá; xoá xong dung lượng trống tăng tương ứng. |
| TC-F-073-38 | P1 | AC 7a | — | Mở hộp xuất | "Đầy đủ" chọn sẵn; không có loại "Bản nhẹ (proxy)" ở MVP. |
| TC-F-073-39 | P1 | AC 7b | Buổi live 3 giờ dựng 15 highlight ~2 phút | Mở hộp xuất | Hai loại kèm dung lượng ước tính (mỗi loại ≤ 10% sai lệch); kiểm dung lượng/4 GB theo loại đang chọn. Ghi tỉ lệ kích thước so Đầy đủ (mục tiêu đề xuất ≤ 20%). |
| TC-F-073-40 | P1 | AC 7b | Như trên, MS-01 làm nguồn để đọc số khung | Xuất "Chỉ đoạn được dùng"; kiểm media trong gói | Chỉ các khoảng nguồn được dùng + đệm 2 s mỗi bên (không vượt đầu/cuối file), khoảng chạm/chồng gộp; ảnh/âm thay thế nguyên vẹn; media không dùng không đóng gói. |
| TC-F-073-41 | P1 | AC 7b | Gói trên | Nhập; so điểm cắt, chữ, phụ đề, vùng, keyframe | Lệch 0 khung so nguồn. Độ phân giải, fps, kênh, sample rate giữ nguyên (ffprobe đoạn media); export đạt NFR-08 như gói Đầy đủ. |
| TC-F-073-42 | P1 | AC 7b | Dự án từ gói một phần | Trim rộng trong 2 s đệm; trim vượt; chạy lại F-063; thêm clip từ phần nguồn không có | Trong đệm được; vượt: dừng ở giới hạn + câu báo đúng; thao tác cần toàn nguồn báo rõ, không lỗi im lặng. Dự án hiện trạng thái "media một phần". |
| TC-F-073-43 | P1 | AC 7b | Dự án một phần về lại máy có media gốc | Relink từng media | Chỉnh sửa giữ nguyên, lệch 0 khung, hết giới hạn trim. |
| TC-F-073-44 | P2 | AC 7b | Dự án một phần | Xuất gói lại | Báo trước; gói chỉ chứa phần có trên máy, ghi loại "media một phần". |
| TC-F-073-45 | P3 | AC 7b | Cùng dự án | So thời gian xuất 2 loại | "Chỉ đoạn" không lâu hơn "Đầy đủ" (đề xuất). |
| TC-F-073-46 | P2 | Biên | Gói 30 GB (MR-03 4 giờ × 3) chuyển qua Drive/AirDrop | Nhập trên iPhone | Không crash; báo dung lượng đúng; nhập được nếu đủ chỗ. |
| TC-F-073-47 | P1 | AC 2 (f2) — bổ sung 2026-12-05 (F-074) | Windows: dự án 12 clip con — 5 "Đã xuất" (HL khoá, có thời điểm + tên file), 2 "Đã sửa sau khi xuất", 1 "Lỗi lần trước", 4 "Chưa xuất"; có cờ; mẫu tên file riêng; file đã xuất nằm cạnh dự án | Xuất gói; liệt kê nội dung gói; nhập trên iPhone rồi macOS; mở danh sách "Xuất các clip con" | Gói có đủ ranh giới, HL (kể cả cờ khoá), title, cờ, trạng thái xuất (thời điểm, tên file), mẫu tên file; **không** chứa file MP4 đã xuất (chỉ tên — kiểm dung lượng gói và danh sách nội dung). Máy đích: mọi trường trên giữ nguyên (so JSON), ranh giới lệch 0 khung; thêm clip con mới nhận HL > mọi mã khoá. Chi tiết xuất ở TC-F-074-82. |
