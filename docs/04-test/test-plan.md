# Test plan — Autocut MVP (M1/M2/M3)

> Phiên bản: 0.1 · Ngày: 2026-12-05 · Người viết: Tester (QA)
> Nguồn: `CLAUDE.md` (quyết định 2026-12-04, 2026-12-05), `docs/01-requirements/backlog.md` (lần 11), `PRD.md` 0.12, các đặc tả `features/F-xxx` trạng thái Ready, `docs/03-architecture/engine-api.md`, `m1-plan.md`.
> Trạng thái (2026-12-24): M1 đã kiểm trên Windows (`reports/m1-windows-2026-12-10.md`); phần M2/M3 đã có code xem cột "Tự động" trong `cases/`. macOS, iOS, Android chưa kiểm. Mọi kết quả sẽ ghi ở `report-<ngày>.md`.

## 1. Mục tiêu
1. Xác nhận mỗi tính năng MVP đạt **acceptance criteria (AC)** của BA trên các nền tảng mục tiêu, có số liệu đo thật (không ước lượng).
2. Bảo đảm file export đúng kỹ thuật (độ phân giải, fps hằng số, codec, thời lượng, đồng bộ hình–tiếng) — kiểm bằng `ffprobe`/`ffmpeg`, không chỉ bằng mắt.
3. Bảo đảm xử lý từ tục ("piu" / tắt hẳn / giảm) **chỉ bỏ giọng, giữ nhạc nền/tiếng game** khi phạm vi "chỉ giọng" bật; đúng số "piu" theo âm tiết; phụ đề che bằng "piu".
4. Không mất dữ liệu (tự lưu, file dự án hỏng, gói dự án), không phá huỷ file gốc (NFR-07), chạy offline (NFR-05).
5. Đo hiệu năng trên đúng thiết bị tham chiếu (PRD 6.1), ghi riêng từng máy.

## 2. Phạm vi theo mốc

Quy ước mã test case: `TC-F-xxx-NN` (NN tăng dần trong một tính năng). File: `cases/F-xxx-<ten>.md`. Bug: `bugs/BUG-NNN-<ten>.md`.

### 2.1 M1 — Vòng tối thiểu (10 tính năng, đã viết test case)
| Mã | Tính năng | File case |
|---|---|---|
| F-001 | Quản lý dự án | `cases/F-001-quan-ly-du-an.md` |
| F-002 | Import media (gồm MKV/FLV) | `cases/F-002-import-media.md` |
| F-003 | Tỉ lệ khung hình | `cases/F-003-ti-le-khung-hinh.md` |
| F-005 | Timeline nhiều track (gồm sóng âm) | `cases/F-005-timeline-nhieu-track.md` |
| F-006 | Undo/redo | `cases/F-006-undo-redo.md` |
| F-007 | Preview & tua | `cases/F-007-preview.md` |
| F-008 | Split/trim/xoá/nhân bản | `cases/F-008-split-trim-xoa-nhan-ban.md` |
| F-013 | Biến đổi khung hình | `cases/F-013-bien-doi-khung-hinh.md` |
| F-014 | Âm thanh clip | `cases/F-014-am-thanh-clip.md` |
| F-023 | Export MP4 | `cases/F-023-export-mp4.md` |

### 2.2 M2 — Nội dung & bố cục highlight (Ready: 7/13)
Ready có test case: F-009, F-015, F-051, F-054, F-055, F-058, F-064.
Còn **Draft** (chưa có AC → chưa viết case, chờ BA): F-004, F-016, F-018, F-020, F-021, F-031.

### 2.3 M3 — AI offline & tăng tốc (Ready: 11/15)
Ready có test case: F-036, F-052, F-053, F-056, F-062, F-063 (bộ quy tắc Talkshow, chỉ desktop), F-065, F-066, F-071, F-073, **F-074** (clip con, Autocut highlight, xuất chọn lọc — cả desktop và iPhone). Cũng ở M3: **F-023 mục 8a** (rời app khi xuất trên điện thoại — TC-F-023-46…69; M1–M2 vẫn nghiệm thu theo TC-F-023-22). Danh mục và số case: `cases/README.md`. AC mơ hồ đã gửi BA: `bao-cao-ac-cho-ba-2026-12-05.md`.
Còn **Draft**: F-024, F-025, F-026, F-037 (cắt khoảng lặng — trong MVP nhưng chưa có đặc tả).

### 2.4 v2 (Ready nhưng ngoài MVP) — chưa viết case lần này
F-057, F-059, F-060, F-061, F-067, F-068, F-069, F-070, F-072. Viết khi được đưa vào kế hoạch phát triển.

### 2.5 Ngoài phạm vi test
Watermark app, gói trả phí, chia sẻ mạng xã hội trực tiếp (F-047 Won't), che miệng tại vùng tắt tiếng, nhận diện bài hát bản quyền, tự viết lại chữ thumbnail bằng mô hình ngôn ngữ. Đồng bộ qua máy chủ (F-050) và kho nội bộ (F-048/F-059) — giai đoạn sau.

## 3. Loại test

| Loại | Công cụ | Nơi để | Ai chạy / khi nào |
|---|---|---|---|
| Unit Dart | `flutter test` | `app/test/` | CI mỗi PR + Tester khi nghiệm thu |
| Widget test (màn hình, trạng thái nút, chuỗi tiếng Việt) | `flutter test` + `fake_engine.dart` | `app/test/` | CI mỗi PR |
| Integration test (luồng thật trên thiết bị) | `integration_test` | `app/integration_test/` | Tester, mỗi bản build nghiệm thu |
| Unit engine (model, lệnh, undo, thời gian flicks, waveform, biên từ, migrate JSON) | GoogleTest + `ctest` | `engine/tests/` | CI (Ubuntu + Windows, + ASan/UBSan) |
| Kiểm hợp đồng API C (`autocut_engine.h`) | GoogleTest gọi API C | `engine/tests/api/` | CI |
| Golden frame (so khung render với ảnh chuẩn) | ffmpeg `ssim`/`psnr` | `engine/tests/golden/` | CI + Tester |
| Kiểm file export | `ffprobe`, `ffmpeg` (mục 7) | script trong `engine/tests/tools/` (đề xuất) | Tester |
| Chất lượng AI | WER (phụ đề), precision/recall (từ tục), SDR/đo năng lượng (tách nhạc) | bộ dữ liệu chuẩn mục 6.4 | Tester + Dev BE |
| Hiệu năng | bộ đếm hiệu năng của engine (overview A8), đồng hồ, công cụ OS (Task Manager/Instruments/Android Studio Profiler) | — | Tester trên 4 máy tham chiếu |
| Tương thích media | bộ media mẫu mục 6 | — | Tester |
| Phục hồi & độ bền | kill process, rút nguồn, đầy bộ nhớ, mất mạng, chuyển nền | — | Tester |
| Offline | chế độ máy bay / rút mạng từ lúc cài | — | Tester (NFR-05) |
| Nghe thử (đánh giá chủ quan) | 2 người nghe độc lập, nghe mù A/B | — | Tester + 1 editor P2 |
| Kịch bản người dùng (PRD mục 9) | bấm giờ | — | Editor thật + Tester, cuối mỗi mốc |
| Hồi quy | chạy lại toàn bộ case Must của mốc trước | — | Mỗi bản ứng viên phát hành |
| Giấy phép | kiểm tra cờ build flavor `lgpl`/`gpl`, danh sách third-party | — | DevOps + Tester trước phát hành |

## 4. Ma trận nền tảng

Quyết định 2026-12-05: **iOS, macOS, Windows là chính; Android là phụ** (Android không chặn phát hành).

| Mức | Thiết bị | Hệ điều hành dự kiến | Vai trò trong test |
|---|---|---|---|
| **Chính** | iPhone 15 Pro Max | iOS hiện hành trên máy (≥ 17) | Toàn bộ case + đo hiệu năng mobile |
| **Chính** | MacBook Pro M1, 16 GB | macOS hiện hành | Toàn bộ case + đo hiệu năng desktop |
| **Chính** | Laptop i5-1135G7, Iris Xe, 16 GB | Windows 11 (và Windows 10 64-bit nếu có máy/VM) | Toàn bộ case; **máy yếu nhất desktop — số liệu nghiệm thu desktop đo ở đây** |
| Phụ | Samsung Galaxy S20 FE **Exynos 990** | Android hiện hành trên máy | Smoke + case Must + đo hiệu năng; **chỉ tiêu "mobile tham chiếu" của BA đặt theo máy này** (xem rủi ro R1) |
| Bổ sung (cấu hình tối thiểu NFR-01) | Máy Windows 10 64-bit RAM 8 GB; Mac chạy macOS 12; iPhone chạy iOS 15; Android 9 | — | Smoke test (mở app, import, export 1080p, 1 tính năng AI). **Hiện chưa có thiết bị** — xem rủi ro R2 |

Mức chạy theo nền tảng:
- **Đầy đủ (Full):** mọi case của tính năng trên nền tảng đó.
- **Must:** case đánh dấu ưu tiên P1 (chính) trong file case.
- **Smoke:** luồng tạo dự án → import → cắt → export, kiểm file bằng ffprobe.

| Mốc | iPhone 15 Pro Max | MacBook M1 | Laptop i5 | S20 FE |
|---|---|---|---|---|
| M1 | Full | Full | Full | Must + hiệu năng |
| M2 | Full | Full | Full | Must |
| M3 | Full (trừ F-063: chỉ kiểm lối vào bị vô hiệu + mở dự án; **F-074 và F-023 mục 8a Full** — tạm dừng/tự tiếp tục) | Full | Full | Must (AI: đo thời gian, chấp nhận "không hỗ trợ" nếu Dev công bố cấu hình; F-023 8a/F-074 mục 11: xuất ngầm) |

Ghi kết quả đo **riêng từng máy** (PRD 6.1). Không dùng S20 FE bản Snapdragon để nghiệm thu.

## 5. Ưu tiên test case
- **P1** — từ AC chính (đường đi chính, Must); chặn phát hành nếu fail.
- **P2** — case biên/lỗi quan trọng, hiệu năng.
- **P3** — case biên ít gặp, thẩm mỹ.

Mức độ bug (dùng trong `bugs/`):
- **Critical:** crash, mất/hỏng dữ liệu dự án, phá huỷ file gốc, file export hỏng/không phát được, từ tục lọt ra file export khi vùng đã áp dụng, lộ dữ liệu ra mạng (vi phạm NFR-06), chặn hoàn toàn một luồng Must.
- **Major:** AC Must không đạt (sai kết quả, sai số vượt ngưỡng, hiệu năng vượt chỉ tiêu > 20%), có cách vòng nhưng tốn công.
- **Minor:** sai lệch nhỏ về hiển thị/chữ, hiệu năng vượt chỉ tiêu ≤ 20%, case P3.

## 6. Bộ media mẫu cần chuẩn bị

Nguyên tắc:
- Không commit file lớn vào repo. Lưu ở ổ dùng chung của team (đường dẫn do DevOps chốt), trong repo chỉ có `engine/tests/media/manifest.json` (tên, mã, SHA-256, ffprobe tóm tắt) và script sinh file tổng hợp.
- File thật của creator (PewPew, livestream game) **chỉ dùng nội bộ**, chỉ nguồn team có quyền sử dụng; không đưa lên dịch vụ ngoài.
- Mỗi file "thật" cần một file **ground truth** (`*.truth.json`) do người chú thích tay: mốc từ tục từng âm tiết, đoạn nhạc, đoạn nói, câu hỏi/trả lời.

### 6.1 Video tổng hợp (sinh bằng ffmpeg — kiểm chính xác khung/đồng bộ)
| Mã | Nội dung | Cách tạo |
|---|---|---|
| MS-01 | **Mẫu đồng bộ** 16:9 1920×1080 30fps CFR 10 phút: số khung + timecode in trên hình, mỗi giây một khung trắng toàn màn hình + tiếng bíp 1 kHz dài 1 khung đúng tại khung đó | `testsrc2` + `drawtext=text='%{n} %{pts\:hms}'` + `sine` gated |
| MS-02 | Như MS-01 nhưng 9:16 1080×1920 | như trên |
| MS-03 | Như MS-01 ở 24 / 25 / 29,97 / 50 / 60 fps (5 file) | như trên |
| MS-04 | Như MS-01 nhưng **VFR** (khoảng khung ngẫu nhiên 25–35 ms), 60 phút | `setpts` ngẫu nhiên + `-fps_mode vfr` |
| MS-05 | Lưới định vị (lưới 10 px, chữ thập tâm, 4 góc màu khác nhau) 1920×1080 + 1080×1920 — kiểm crop/xoay/lật/vị trí ±2 px | `drawgrid` + `drawbox` |
| MS-06 | Thang âm: sine 1 kHz ở −20, −6, 0 dBFS; đoạn im −60 dBFS; 2 "từ" cách nhau 50 ms im ≤ −40 dBFS | `sine`, `volume`, `aevalsrc` |
| MS-07 | Clip rất ngắn: 1 khung, 0,1 s, 0,5 s (H.264 30fps) | `-frames:v` |
| MS-08 | Ảnh tĩnh: JPG EXIF orientation 6, PNG trong suốt, HEIC (từ iPhone), WebP tĩnh, 8000×8000 JPG, 50×50 PNG, GIF động (để kiểm báo lỗi/xử lý) | |

### 6.2 Video thật (thiết bị/nguồn thực tế)
| Mã | Nội dung | Mục đích |
|---|---|---|
| MR-01 | **Talkshow PewPew livestream có chửi**: bản 2–3 giờ (1080p, MP4 H.264/AAC từ VOD) + bản cắt 10 phút **dày từ tục** + ground truth mốc từng âm tiết tục (gồm "mẹ/má" từ đệm vs nghĩa đen, "đái"/"ỉa", từ dễ nghe nhầm), câu hỏi–trả lời, đoạn hát | F-036, F-052, F-053, F-054, F-063, F-065, F-066 |
| MR-02 | **Livestream game có nhạc nền**: FLV/MKV từ OBS 1080p60, 30–60 phút, giọng streamer + tiếng game + nhạc nền liên tục + vài đoạn chửi; ground truth đoạn nhạc/đoạn chửi | "chỉ giọng" (F-051, F-056), F-055, F-058 |
| MR-03 | Livestream rất dài **3 giờ** 1080p30 MP4 và **4 giờ** MKV H.264 1080p60 (OBS) | F-002 tốc độ import, F-007 tua, F-023 export > 4 GB, F-073 gói lớn |
| MR-04 | FLV H.264 1080p60 2 giờ **không có chỉ mục keyframe** | F-002 tua |
| MR-05 | MKV HEVC 1440p30 và MKV 1440p60 | F-002 |
| MR-06 | MKV OBS **2 luồng audio** (giọng / game riêng) | F-002 (dùng luồng đầu, cảnh báo) |
| MR-07 | iPhone quay **dọc** 1080×1920 HEVC MOV (rotation metadata 90°) và một file rotation 270°/180° | F-002, F-003, F-013 |
| MR-08 | iPhone **4K60 HEVC 10-bit HDR** (HLG / Dolby Vision) MOV | F-002 (Q-F002-2 còn mở), F-007, F-023 |
| MR-09 | **HEVC 10-bit SDR (Main10)** 4K30 MP4 | giải mã phần cứng/phần mềm |
| MR-10 | Máy ảnh **4K60 H.264** 100–150 Mbps MP4 | hiệu năng preview/export |
| MR-11 | Điện thoại Android **VFR** 60 phút (S20 FE) | F-002 VFR sync ≤ 40 ms sau 60 phút |
| MR-12 | **VP9** WebM 1080p và AV1 MP4 1080p | định dạng ngoài danh sách tối thiểu (phải import được hoặc báo lỗi rõ) |
| MR-13 | Video không có audio; video audio 5.1; audio mono 44,1 kHz | F-002, F-014 |
| MR-14 | Video > 4K (5,7K hoặc 8K) và 120/240 fps (slow-motion iPhone) | F-002 mục 5 |
| MR-15 | Vlog 20 clip ngắn 1080p30/60 lẫn lộn (iPhone + máy ảnh) | Kịch bản PRD 9.1, F-001 100 clip |
| MR-16 | Talkshow 30 phút 2 người nói, thu âm riêng WAV | F-014 tách audio, F-036 |

### 6.3 File lỗi / đặc biệt
| Mã | Nội dung |
|---|---|
| ME-01 | MP4 bị cắt cụt (thiếu `moov`), MP4 cắt cụt ở giữa `mdat` (có `moov` đầu) |
| ME-02 | File 0 byte `.mp4`; file văn bản đổi đuôi `.mp4`; ảnh JPG hỏng nửa dưới |
| ME-03 | File có DRM (mẫu CENC/Widevine thử nghiệm công khai, hoặc file mua từ kho nội dung có bảo vệ) |
| ME-04 | Tên file tiếng Việt có dấu + khoảng trắng + emoji (`Clip Tâm sự đêm khuya 😂.mp4`); đường dẫn > 260 ký tự (Windows) |
| ME-05 | File trên ổ ngoài USB (để rút ra giữa chừng); file trên ổ mạng |
| ME-06 | Ổ/phân vùng gần đầy (dùng VHD/ổ USB nhỏ trên desktop; trên mobile lấp đầy bộ nhớ bằng file rác) |

### 6.4 Âm thanh & bộ dữ liệu AI (ground truth)
| Mã | Nội dung | Mục đích |
|---|---|---|
| MA-01 | MP3 44,1 kHz mono, M4A 48 kHz stereo, WAV 48 kHz 24-bit, MP3 dài 4 giờ | F-002 |
| MA-02 | **Bộ trộn có stem tách sẵn**: giọng sạch (có từ tục, ghi âm tại team) + nhạc nền (bài miễn phí bản quyền) + tiếng game (SFX) — mỗi stem riêng + file trộn; lệch pha 0. Ít nhất 10 đoạn × 30 s, mức nhạc so với giọng: −6, −12, −18 dB | Đo khách quan "chỉ bỏ giọng, giữ nhạc" (mục 8) |
| MA-03 | Giọng tiếng Việt 30 phút có transcript chuẩn (Bắc, Nam, nói nhanh, nói chồng, có nhạc nền) | WER phụ đề F-036 |
| MA-04 | Âm "piu" mặc định của app (lấy từ bản build) + 1 file "piu" tự import (WAV 0,2 s) + 1 file không hợp lệ (MP3 hỏng, file 30 s) | F-051 |
| MA-05 | Nhạc có beat rõ (100 BPM, 160 BPM) | F-071 (và F-022/F-070 v2) |

Script sinh file tổng hợp và tính SHA-256: Tester viết ở `engine/tests/tools/make_media.*` khi có code (chỉ thêm file test).

## 7. Kiểm tra file export bằng ffprobe/ffmpeg

Áp dụng cho mọi case có export. Kết quả lệnh dán vào phần "Kết quả thực tế" của báo cáo.

### 7.1 Thông số luồng
```sh
ffprobe -v error -show_entries format=duration,bit_rate,size,format_name \
  -show_entries stream=index,codec_type,codec_name,profile,pix_fmt,width,height,r_frame_rate,avg_frame_rate,nb_frames,sample_rate,channels,channel_layout,bit_rate \
  -show_entries stream_side_data=rotation -of json out.mp4
```
Kỳ vọng (F-023 mục 2): `format_name` chứa `mp4`; video `h264`, `pix_fmt=yuv420p` (8-bit), `width×height` đúng bảng F-023; `r_frame_rate == avg_frame_rate == fps chọn`; audio `aac`, `sample_rate=48000`, `channels=2`; không có rotation (hoặc 0). Dự án không có âm thanh: vẫn kiểm tra có/không luồng audio theo quyết định của Dev (ghi lại, hiện AC chưa nói — xem báo cáo cho BA).

### 7.2 Fps hằng số (CFR)
```sh
ffprobe -v error -select_streams v:0 -show_entries packet=pts_time,duration_time -of csv=p=0 out.mp4 > pts.csv
```
Mọi khoảng `pts` liên tiếp = 1/fps (sai lệch ≤ 1 tick timebase). Hoặc `ffmpeg -i out.mp4 -vf vfrdet -an -f null -` → `VFR:0.000000`.

### 7.3 Thời lượng
`|format.duration − thời lượng dự án| ≤ 1/fps` và `nb_frames == round(thời lượng × fps)` (±1). Thời lượng audio: `stream.duration` của luồng audio lệch video ≤ 1 khung.

### 7.4 Đồng bộ hình–tiếng (dùng MS-01/MS-02 làm nguồn)
1. Mốc hình: `ffmpeg -i out.mp4 -vf "signalstats,metadata=print:key=lavfi.signalstats.YAVG:file=y.txt" -an -f null -` → các khung có YAVG > 200 là khung trắng.
2. Mốc tiếng: `ffmpeg -i out.mp4 -af "silencedetect=n=-30dB:d=0.01" -vn -f null -` → `silence_end` = lúc bíp bắt đầu.
3. Lệch = |t(khung trắng) − t(bíp)| tại **giây đầu, giữa, giây cuối**; đạt khi ≤ 1 khung (33,3 ms ở 30fps). Với F-002 VFR: ≤ 40 ms sau 60 phút.

### 7.5 Đúng khung tại điểm cắt / transition
- Nguồn MS-01 có số khung in trên hình. Trích khung: `ffmpeg -ss <t> -i out.mp4 -frames:v 1 -f image2 f_<t>.png` (đặt `-ss` sau `-i` khi cần chính xác tuyệt đối).
- Đọc số khung (OCR `tesseract` hoặc so với khung chuẩn sinh lại bằng ffmpeg từ nguồn tại khung kỳ vọng: `-lavfi ssim` ≥ 0,98).
- Điểm cắt đúng khi: khung cuối của đoạn A = khung kỳ vọng, khung đầu đoạn B = khung kế tiếp (không mất/không lặp).
- Transition (F-024, khi có đặc tả): kiểm vị trí bắt đầu/kết thúc hiệu ứng ±1 khung.

### 7.6 Bitrate & chất lượng
- Bitrate: `format.bit_rate`, so mức Thấp/Khuyến nghị/Cao; F-023 mục 9: chênh lệch bitrate trung bình giữa "Nhanh" và "Chất lượng cao" cùng mức ≤ 10%.
- VMAF (F-023 mục 9): render bản tham chiếu không nén/ProRes từ engine (hoặc export lossless `-crf 0` nếu Dev cung cấp), rồi `ffmpeg -i out.mp4 -i ref.mov -lavfi "[0:v][1:v]libvmaf=log_fmt=json:log_path=vmaf.json" -f null -`. Bộ ≥ 5 dự án mẫu 1080p (gameplay MR-02, talkshow MR-01, vlog MR-15, MS-05, MR-10).
- Khối nén (F-023 mục 7): xem bằng mắt cảnh tĩnh 4K ở 100% zoom + VMAF.

### 7.7 Âm thanh
- Độ to/đỉnh: `ffmpeg -i out.mp4 -af ebur128=peak=true -f null -` (LUFS, true peak; true peak > 0 dBTP = clipping).
- Mức trong một khoảng: `ffmpeg -i out.mp4 -af "atrim=start=S:end=E,astats=metadata=1:reset=0" -f null -` → RMS level dB.
- Vùng "Tắt hẳn" (F-051 mục 4): phần âm thuộc phạm vi tắt trong vùng **≤ −90 dBFS** (im lặng số).
- "Mức coi như tắt" (F-051 quy tắc nghiệp vụ, dùng cho đoạn người dùng hạ âm lượng tay): ≤ 0,1% ≈ **−60 dB** so với gốc.
- Clip thiếu file / đoạn im lặng khác: ≤ −90 dBFS.
- Hai file có cùng nội dung: `ffmpeg -i a.wav -i b.wav -filter_complex "[0][1]amix=inputs=2:weights='1 -1',astats" -f null -` (đảo pha, đo phần dư).

### 7.8 Phát trên trình phát mặc định
Mở file trên: Windows Media Player/Ảnh (Windows), QuickTime (macOS), Ảnh (iOS), Thư viện/Video (Android). Ghi: mở được, có tiếng, tua được, đúng hướng.

### 7.9 So khớp preview ↔ export
Chụp preview tại mốc (engine API trả khung hoặc chụp màn hình toàn màn hình preview), so với khung export cùng mốc: bố cục, vị trí lệch ≤ 2 px ở 1080p (F-013), SSIM tham khảo ≥ 0,95 (sau khi đưa về cùng độ phân giải).

### 7.10 So file xuất có gián đoạn với file xuất liền mạch (F-023 mục 8a, F-074 mục 11)
Bộ mã hoá (đặc biệt phần cứng) không bảo đảm ra **bit trùng nhau** giữa hai lần xuất, kể cả không gián đoạn → không so hash file. So như sau, A = file liền mạch, B = file có tạm dừng–tiếp tục; xuất A **hai lần** (A1, A2) để biết mức khác nhau tự nhiên:
1. Thông số: chạy 7.1 cho A và B — mọi trường giống nhau (trừ `bit_rate`, `size` lệch ≤ 5%).
2. Số khung & CFR: `nb_frames` bằng nhau (đếm thật: `ffprobe -count_frames -select_streams v:0 -show_entries stream=nb_read_frames`); 7.2 đạt cho B.
3. Dãy khung (nguồn MS-01): OCR số khung mọi khung của B (hoặc so SSIM với khung chuẩn — 7.5) → dãy liên tục 0…N−1, không lặp, không thiếu, đặc biệt ±2 s quanh mỗi điểm tiếp tục (lấy từ log engine `resumed`).
4. Hash khung đã giải mã: `ffmpeg -i X.mp4 -map 0:v -f framemd5 X.v.md5` cho A1, A2, B. Ghi số khung trùng hash A1↔B và A1↔A2. Trùng toàn bộ = đạt chắc chắn; không trùng thì dùng bước 5 (thông tin cho Dev, không tự là fail).
5. SSIM/PSNR từng khung: `ffmpeg -i B.mp4 -i A1.mp4 -lavfi "[0:v][1:v]ssim=stats_file=ssim.txt" -f null -` → min SSIM ≥ 0,98 và min SSIM của B↔A1 không thấp hơn min A2↔A1 quá 0,01; không có khung lệch cục bộ tại điểm tiếp tục.
6. Âm: 7.4 tại đầu, mỗi điểm tiếp tục, cuối (≤ 1 khung); đảo pha A1↔B (7.7) trong cửa sổ ±1 s quanh điểm tiếp tục ≤ −40 dB, không có click (bước nhảy > 6 dB giữa 2 mẫu) và không có khoảng lặng thừa (`silencedetect` d=0.02 ngoài chỗ nguồn im).
7. Nhiều điểm tiếp tục: lặp bước 3, 5, 6 tại từng điểm.
Script đề xuất: `engine/tests/tools/compare_exports.py A1 B [--a2 A2] [--resume-log log.json]` (chỉ thêm file test).

## 8. Kiểm tra tắt tiếng "piu" (chỉ bỏ giọng, giữ nhạc)

Phạm vi liên quan: F-036 (phụ đề "piu"), F-051 (vùng tắt tiếng), F-052/F-053 (tự động), F-054 (thủ công), F-056 (tách nhạc), F-065 (tự học). Mức cụ thể lấy theo đặc tả F-051/F-056; ngưỡng nào chưa có trong AC thì ghi "đề xuất Tester" và đưa vào báo cáo cho BA.

### 8.1 Đo khách quan bằng bộ trộn có stem (MA-02)
1. Import file **trộn** (giọng + nhạc + game) vào dự án; đặt vùng tắt tiếng trên các âm tiết tục đã biết mốc (từ ground truth).
2. Chạy 3 cấu hình: (a) phạm vi **chỉ giọng** + kiểu "piu"; (b) chỉ giọng + "tắt hẳn"; (c) **toàn bộ âm clip** + "tắt hẳn" (đối chứng).
3. Export, trích audio từng vùng (`atrim`), đo:
   - **Giọng bị bỏ (F-051 mục 4b):** phần dư của giọng = file export − (stem nhạc + stem game) căn cùng mốc (đảo pha). Đạt khi năng lượng giọng còn lại trong vùng giảm **≥ 20 dB** so với giọng gốc trong **≥ 90% mẫu**. Nghe kiểm: không nhận ra từ.
   - **Nhạc/game được giữ (F-051 mục 4b):** mức nhạc/tiếng game trong vùng lệch **≤ ±2 dB** so với 0,5 s ngay ngoài vùng; không có "lỗ hổng" im lặng ở cấu hình (a)(b). Cấu hình (c) phải im (≤ −90 dBFS) — chứng minh khác biệt.
   - **Mép vùng (F-051 mục 5):** không có bước nhảy biên độ tức thời > 6 dB giữa 2 mẫu liền kề do xử lý; nghe không có click; fade mép mặc định 10 ms, với Chỉ giọng chỉ áp lên giọng.
   - **Ngoài vùng:** export ngoài vùng giống bản không xử lý (phần dư đảo pha ≤ −50 dB) — không ảnh hưởng chỗ khác.
4. Khi F-056 chưa có/không đạt (dự phòng theo backlog): ghi rõ app dùng cách dự phòng nào, kiểm app **báo rõ** cho người dùng rằng "chỉ giọng" chưa khả dụng/đang dùng dự phòng — không âm thầm tắt cả nhạc.

### 8.2 Đếm "piu" theo âm tiết
- Âm "piu" mặc định có phổ đặc trưng; tách bằng `bandpass` quanh tần số chính của "piu" + `silencedetect` → đếm số lần bắt đầu trong vùng.
- Kỳ vọng (F-051 mục 4a): số "piu" = N (số âm tiết, 1–10; ví dụ khớp 3 âm tiết → "piu piu piu"); có mốc âm tiết thì tiếng i bắt đầu tại mốc âm tiết i, không có thì chia N khe đều; tiếng dài hơn khe bị cắt + fade 10 ms; không chồng, không ra ngoài vùng; đỉnh mặc định −18 dBFS; "piu" không đổi cao độ theo tốc độ clip.
- Đổi âm "piu" (MA-04): file tự import được dùng đúng; file không hợp lệ bị từ chối có lý do.
- Kiểu xử lý theo **preset creator** (Q-27): creator A = piu, creator B = tắt hẳn, creator C = giảm X% → export đúng kiểu từng creator; mặc định chung = piu.

### 8.3 Phụ đề che "piu"
- Từ tục trong phụ đề tự động hiện "piu" (mỗi âm tiết một "piu"), cả trong preview, file export (chữ in hình) và SRT xuất ra.
- Từ "dễ bắt nhầm" ("đái", "ỉa", "mẹ/má" từ đệm vs nghĩa đen): kiểm theo quy tắc F-052 — đúng thì che, nghĩa đen thì giữ/hoặc đưa vào duyệt.

### 8.4 Nghe chủ quan
- 2 người nghe độc lập (1 Tester + 1 editor P2), tai nghe, nghe mù 20 vùng trộn lẫn (có xử lý/không xử lý). Ghi: có nghe ra từ tục không; nhạc có bị hụt không; "piu" có đúng nhịp không. Đạt khi 0 vùng nghe ra từ tục và ≥ 90% vùng đánh giá "nhạc liền mạch".

### 8.5 Chỉ số tự động (F-053)
Trên MR-01 bản 10 phút có ground truth: precision, recall theo âm tiết; độ lệch mép vùng so với ground truth (ms). Ngưỡng theo F-053; nếu đặc tả chưa có ngưỡng số, ghi số đo và chuyển BA chốt.

## 9. Tiêu chí vào / ra

### 9.1 Tiêu chí vào (bắt đầu nghiệm thu một mốc)
- Bản build cài được trên 3 nền tảng chính (Android khi có) qua kênh nội bộ; có ghi chú phát hành (phiên bản, flavor `lgpl`/`gpl`, dung lượng cài — NFR-10).
- CI xanh: `flutter analyze` 0 lỗi, `flutter test` pass, `ctest` pass (gồm ASan/UBSan).
- Dev xác nhận tính năng của mốc "xong code" và đã tự kiểm smoke.
- Bộ media mẫu của mốc sẵn sàng, có manifest + SHA-256.
- Engine có bộ đếm hiệu năng đọc được (overview A8) — bắt buộc để đo hiệu năng.

### 9.2 Tiêu chí ra (đạt mốc)
- 100% case **P1** đã chạy trên 3 nền tảng chính; ≥ 95% pass; **0 bug Critical**, **0 bug Major** mở trên tính năng Must (Major của Should được phép nếu PM chấp nhận bằng văn bản).
- Case P2/P3: ≥ 90% đã chạy; fail còn lại có bug được PM phân loại.
- Hiệu năng: mọi chỉ tiêu số trong AC có số đo thật trên từng thiết bị tham chiếu; chỉ tiêu không đạt có bug.
- File export của mọi case export đạt mục 7.1–7.4.
- Hồi quy: case P1 của mốc trước pass lại.
- Android: không chặn ra mốc (quyết định 2026-12-05), nhưng phải có danh sách case chưa chạy/fail trên S20 FE trong báo cáo.

### 9.3 Tạm dừng / tiếp tục
Tạm dừng khi: build không cài được, crash ở bước tạo dự án/import, hoặc > 30% case P1 bị chặn. Tiếp tục khi có bản sửa.

## 10. Môi trường & dữ liệu
- Công cụ: FFmpeg/ffprobe ≥ 6.1 bản có `libvmaf` (máy Tester Windows/macOS), Python 3 (script phân tích), tesseract (OCR số khung, tuỳ chọn), Audacity (xem phổ), công cụ đo RAM/CPU theo OS.
- Thư mục kết quả: `docs/04-test/report-<yyyy-MM-dd>.md`; log và ảnh đính kèm để ở ổ dùng chung, link trong báo cáo/bug.
- Đồng hồ đo thời gian: ưu tiên bộ đếm của engine; khi đo bằng tay, đo 3 lần lấy trung vị, ghi cả 3.
- Trước mỗi lần đo hiệu năng: máy cắm sạc, tắt app khác, nhiệt độ bình thường (mobile nghỉ 5 phút), chế độ năng lượng mặc định; ghi phiên bản OS.

## 11. Rủi ro & giả định

| # | Rủi ro | Ảnh hưởng | Hướng xử lý |
|---|---|---|---|
| R1 | Chỉ tiêu "mobile tham chiếu" đặt theo S20 FE nhưng Android nay là nền tảng **phụ** | Không rõ fail trên S20 FE có chặn phát hành không | Hỏi BA/PM: chỉ tiêu mobile có đặt lại theo iPhone 15 Pro Max không (đã ghi vào báo cáo cho BA) |
| R2 | Không có thiết bị cấu hình tối thiểu (Win10 8 GB, macOS 12, iOS 15, Android 9) | NFR-01 chưa kiểm được; iPhone 15 Pro Max không hạ được xuống iOS 15 | Mượn máy cũ/VM Windows 10 8 GB; iOS 15 cần máy đời cũ (iPhone 8–X) — chưa có |
| R3 | Chưa có code; số liệu nhiều AC là "đề xuất BA" | Ngưỡng có thể đổi | Ghi phiên bản đặc tả trong mỗi lần chạy |
| R4 | Ground truth từ tục/nhạc phải chú thích tay, tốn công | Chậm M3 | Chuẩn bị từ M2; 2 người chú thích, đối chiếu |
| R5 | Media thật của creator nhạy cảm (chưa phát hành, có từ tục) | Rò rỉ | Chỉ lưu ổ nội bộ; không đưa lên dịch vụ ngoài |
| R6 | Engine-api §7.2 mặc định `allowFallback: true` (tự chuyển x264/OpenH264 khi encoder hệ thống lỗi) mâu thuẫn F-023 mục 9 "app **không tự chuyển** chế độ mà không báo" | Có thể fail TC-F-023 | Đã viết case TC-F-023-30; báo PM để Dev FE/BE thống nhất |
| R7 | iOS phân phối bằng Apple ID miễn phí (hết hạn 7 ngày) | Bản test hết hạn giữa chu kỳ test | Cài lại trước mỗi đợt; ghi ngày cài trong báo cáo |
| R8 | F-063 chỉ desktop; mobile "lối vào hiện nhưng vô hiệu" | Cần case kiểm vô hiệu trên mobile | Có trong case F-063 |
| R9 | F-023 mục 8a trên iPhone cần thiết bị thật (không kiểm được trên Simulator: khoá màn hình, cuộc gọi đến, khởi động lại, Auto-Lock) và build debug kill được tiến trình + log `paused/resumed` | Case 8a/F-074 mục 11 bị chặn nếu thiếu | Xin Dev BE/DevOps build debug + log trước M3; cần SIM/số điện thoại thứ hai để gọi đến |
| R10 | Không có iPhone chạy iOS 15/16 — 8a ghi "mọi iOS 15+" | Chỉ nghiệm thu trên iOS hiện hành của iPhone 15 Pro Max | Như R2; ghi rõ phiên bản iOS đã kiểm trong báo cáo |
| R11 | File xuất tạm dừng–tiếp tục không bit-trùng file liền mạch (bộ mã hoá phần cứng) | Tiêu chí "nội dung khớp" phải dựa trên so khung giải mã | Quy trình 7.10; ngưỡng SSIM đề xuất đã gửi BA (A3) |
