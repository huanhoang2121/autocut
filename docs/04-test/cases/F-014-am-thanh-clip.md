# Test case — F-014 Âm thanh clip: âm lượng, tắt tiếng, tách audio
Đặc tả: `docs/01-requirements/features/F-014-am-thanh-clip.md` (Ready) · Mốc: M1 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Đo mức âm bằng `astats`/`ebur128` (test-plan 7.7) trên file export. Dữ liệu chính: MS-06 (sine −20 dBFS).

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-014-01 | P1 | AC 1 | Clip sine 1 kHz −20 dBFS | Đặt âm lượng 0%, 1%, 50%, 100%, 200%, 400%; export từng bản, đo RMS | Mức đổi đúng: 50% ≈ −26,0 dBFS; 200% ≈ −14,0; 400% ≈ −8,0 (±0,5 dB, giả định % là biên độ tuyến tính — xem báo cáo BA); 0% im (≤ −90 dBFS). |
| TC-F-014-02 | P1 | AC 1 | — | Nhập dB: −∞, −6,0, +0,1, +12,0, +12,1; xem cả 2 đơn vị | Nhận tới +12,0, chặn +12,1; bước 0,1 dB; hiển thị cả % và dB, quy đổi nhất quán. Nhập 401% bị chặn. |
| TC-F-014-03 | P1 | AC 1 | Đang phát | Thả tay thanh âm lượng | Preview phát mức mới ≤ 300 ms. |
| TC-F-014-04 | P1 | AC 1 | Clip giọng nói thật đỉnh −3 dBFS (MR-16) | Âm lượng 400%, export; `ebur128=peak=true` | To hơn ≈ +12 dB về cảm nhận (LUFS tăng ≈ 12 dB khi chưa chạm trần); true peak ≤ 0 dBTP; không có méo cắt cứng (xem dạng sóng: không đỉnh phẳng kéo dài). |
| TC-F-014-05 | P1 | AC 1 | Chọn 4 clip | Đặt 60%; undo | Cả 4 thành 60%; 1 undo về giá trị cũ của từng clip. |
| TC-F-014-06 | P1 | AC 1 | — | Đổi âm lượng | Sóng âm đổi theo (F-005). |
| TC-F-014-07 | P1 | AC 2 | Clip âm lượng 70% | Bật tắt tiếng → phát, export; bỏ tắt tiếng | Im lặng khi phát/export (≤ −90 dBFS); bỏ tắt thì trở về 70%. |
| TC-F-014-08 | P1 | AC 2 | Track chính 5 clip có tiếng + nhạc trên track audio | "Tắt tiếng toàn bộ track chính", export | Mọi clip track chính im; nhạc vẫn còn đúng mức. |
| TC-F-014-09 | P1 | AC 3 | Clip MS-01 trên track chính (và một clip trên overlay), âm lượng 80% | Tách audio; export | Clip audio mới trên track audio: cùng vị trí bắt đầu, thời lượng, âm lượng 80%; clip video im; lệch hình–tiếng 0 khung (bíp trùng khung trắng). |
| TC-F-014-10 | P1 | AC 3 | Đã tách | Split/trim/xoá/dịch clip audio riêng | Thực hiện được độc lập, clip video không đổi. |
| TC-F-014-11 | P1 | AC 3 | Clip video không audio (MR-13) | Xem thao tác tách audio | Không khả dụng. |
| TC-F-014-12 | P1 | AC 3 | Đã tách | Undo | Clip audio biến mất; clip video có lại tiếng gốc. |
| TC-F-014-13 | P1 | AC 4 | Clip tắt tiếng; clip 150%; clip 100% | Xem timeline | 2 clip đầu có chỉ báo; clip 100% không. |
| TC-F-014-14 | P1 | AC 5 | Clip giọng 100% + nhạc 30% chồng thời gian | Export; so với trộn tham chiếu bằng ffmpeg (`amix` với cùng hệ số, không chuẩn hoá) | Mức trộn đúng từng clip (phần dư đảo pha ≤ −40 dB, hoặc RMS lệch ≤ 0,5 dB); khớp preview khi nghe. |
| TC-F-014-15 | P2 | Biên | Clip tốc độ 2x (khi có F-009) | Tách audio | Clip audio giữ 2x và tuỳ chọn giữ cao độ. *(Chạy lại ở M2.)* |
| TC-F-014-16 | P2 | Biên | Clip audio đã tách | Tìm thao tác tách audio trên chính nó | Không khả dụng. |
| TC-F-014-17 | P2 | Biên | 6 clip âm lượng 400% chồng nhau (nhạc đỉnh −1 dBFS) | Export, đo true peak | Ghi lại có clipping hay không (Q-F014-1 về cảnh báo còn mở); file không hỏng. |
| TC-F-014-18 | P2 | Quy tắc | — | Tách audio rồi kiểm thư mục dự án/thiết bị | Không tạo file audio mới hiển thị cho người dùng (phi phá huỷ). |
| TC-F-014-19 | P2 | Quy tắc | Clip có vùng tắt tiếng (khi có F-051) | Tách audio | Vùng tắt tiếng chuyển sang clip audio mới. *(Chạy ở M2.)* |
