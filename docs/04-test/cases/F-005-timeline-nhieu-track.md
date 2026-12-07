# Test case — F-005 Timeline nhiều track + kéo thả, zoom, snap (gồm sóng âm)
Đặc tả: `docs/01-requirements/features/F-005-timeline-nhieu-track.md` (Ready) · Mốc: M1 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-005-01 | P1 | AC 1 | Dự án mới | Xem timeline; thêm 1 text, 1 nhạc, 1 overlay | Ban đầu chỉ 1 track chính; track text/audio/overlay tự tạo khi thêm phần tử. |
| TC-F-005-02 | P1 | AC 1 | Dự án | Thêm 10 overlay, 10 audio, 20 text chồng cùng thời điểm (tự tạo track mới) | Tạo được đủ 1 chính + 10 overlay + 10 audio + 20 text; preview/phát vẫn hoạt động. |
| TC-F-005-03 | P2 | Biên | Tiếp TC-02 | Thêm overlay thứ 11 chồng cùng thời điểm (cũng thử audio 11, text 21) | Nếu đó là giới hạn của app: thông báo không thể thêm track; không crash, không ghi đè clip cũ. |
| TC-F-005-04 | P1 | AC 1 | 2 overlay chồng thời gian trên track 1 và 2 (màu đỏ/xanh) | Xem preview, export | Clip track cao hơn hiển thị trên, trùng giữa preview và export. |
| TC-F-005-05 | P1 | AC 2 | Clip video, audio, text | Xem timeline | Video: dải ảnh thu nhỏ; audio: sóng âm; text: nội dung chữ (dài thì rút gọn). |
| TC-F-005-06 | P1 | AC 2 | Dự án 1:05:00 | Zoom các mức; đọc thước, playhead, tổng thời lượng | Thước mm:ss hoặc h:mm:ss theo mức zoom; mức tối đa hiển thị số khung; playhead/tổng dạng h:mm:ss:ff chính xác đến khung (so số khung in trên MS-01). |
| TC-F-005-07 | P1 | AC 2 sóng âm | Clip video có audio; clip video không audio (MR-13); clip nhạc | Xem timeline | Video có audio: có sóng âm cùng ảnh thu nhỏ; video không audio: không có sóng âm; clip audio luôn có. |
| TC-F-005-08 | P1 | AC 2 sóng âm | MS-06 (2 "từ" cách 50 ms im ≤ −40 dBFS) | Zoom tối đa tại chỗ khoảng lặng | Khoảng lặng 50 ms nhìn thấy được bằng mắt; chiều cao sóng tỉ lệ biên độ (−20/−6/0 dBFS cao dần). |
| TC-F-005-09 | P1 | AC 2 sóng âm | MS-06 | 1) Zoom từ thấp lên tối đa, bấm giờ từ lúc ngừng zoom tới lúc sóng nét. 2) Đo: số ms âm thanh/cột điểm ảnh ở zoom tối đa (đo bằng đoạn sine dài đã biết / số px). | Sóng tính lại ≤ 500 ms (không phải ảnh cũ bị nhoè); ≤ 5 ms/cột điểm ảnh. |
| TC-F-005-10 | P1 | AC 2 sóng âm | MS-01 10 phút | Import, bấm giờ đến khi sóng âm đầy đủ | Desktop ≤ 10 s (i5-1135G7 và M1); mobile ≤ 20 s (S20 FE và iPhone 15 Pro Max). Ghi riêng từng máy. |
| TC-F-005-11 | P1 | AC 2 sóng âm | MR-03 4 giờ | Import; quan sát phần đang hiển thị; cuộn tới cuối khi đang tạo | Phần đang hiển thị có sóng ≤ 3 s; phần chưa có hiện chỉ báo "đang tạo"; thao tác không bị chặn. |
| TC-F-005-12 | P2 | AC 2 sóng âm | Dự án đã có sóng âm | 1) Đóng/mở lại (bấm giờ, không có chỉ báo "đang tạo"). 2) Xoá bộ nhớ đệm, mở lại. | (1) Sóng âm hiện ngay, không tạo lại. (2) Tự tạo lại. |
| TC-F-005-13 | P1 | AC 2 sóng âm | Clip nhạc | Lần lượt: âm lượng 50%, 200%; tắt tiếng; tốc độ 2x (khi có F-009); trim đầu 2 s; vùng tắt tiếng (khi có F-051) | Sóng âm phản ánh đúng: thấp/cao hơn, mờ/phẳng khi tắt tiếng, co theo tốc độ, chỉ hiện phần dùng, vùng tắt tiếng hiển thị khác và ở mức sau xử lý. |
| TC-F-005-14 | P2 | AC 2 sóng âm | Audio stereo lệch kênh (trái có tiếng, phải im) | Xem sóng âm | 1 sóng âm gộp, vẫn thấy phần tiếng kênh trái. |
| TC-F-005-15 | P1 | AC 2 + AC 4 | Dự án 200 clip đều có sóng âm | Zoom/cuộn liên tục 30 s, đo fps giao diện | ≥ 30 fps trên cả 4 thiết bị. |
| TC-F-005-16 | P2 | AC 2 sóng âm | — | Tìm cách tăng chiều cao track/clip | Có cách tăng chiều cao để sóng âm rõ hơn (theo thiết kế). |
| TC-F-005-17 | P1 | AC 3 | Track chính A(5 s), B(3 s), C(4 s) | Kéo C đặt trước A | Thứ tự C, A, B; không khoảng trống; tổng 12 s không đổi. |
| TC-F-005-18 | P1 | AC 3 | Clip text trên track text 1 | Kéo sang thời điểm khác và sang track text 2 | Di chuyển đúng; thời lượng, điểm cắt giữ nguyên. |
| TC-F-005-19 | P1 | AC 3 | 2 clip overlay trên cùng track | Kéo clip 1 chồng lên clip 2 | Không ghi đè; clip 1 sang track mới/track trống gần nhất. |
| TC-F-005-20 | P1 | AC 3 | Clip video trên overlay; track chính có 2 clip | Kéo overlay xuống track chính giữa 2 clip; kéo ngược lên | Chèn vào giữa 2 clip gần nhất (các clip sau dồn); kéo lên overlay được. |
| TC-F-005-21 | P1 | AC 3 | 3 clip text cách nhau 1 s, 2 s | Chọn nhiều (desktop: Ctrl/Cmd/Shift + click; mobile: chế độ chọn nhiều), kéo | Cả nhóm di chuyển, giữ khoảng cách tương đối. |
| TC-F-005-22 | P1 | AC 4 | Dự án 4 giờ | Thu nhỏ tối đa | Toàn bộ dự án vừa vùng timeline. |
| TC-F-005-23 | P1 | AC 4 | Dự án 30fps và 60fps | Phóng to tối đa | Mỗi khung có độ rộng đủ để chọn riêng (chọn được khung n và n+1 bằng chuột/ngón tay). |
| TC-F-005-24 | P1 | AC 4 | — | Zoom bằng chụm 2 ngón (mobile, trackpad Mac), Ctrl+con lăn/tổ hợp phím (Windows, Mac) | Đều zoom được; tâm zoom giữ quanh playhead hoặc con trỏ. |
| TC-F-005-25 | P1 | AC 5 | Snap bật (mặc định) | Kéo clip/mép trim gần: playhead, mép clip track khác, điểm 0 | Hút đúng điểm (sai số 0 khung, kiểm bằng toạ độ khung), có phản hồi (mobile có rung nhẹ nếu thiết kế có). |
| TC-F-005-26 | P1 | AC 5 | Tắt snap | Kéo clip | Di chuyển tự do theo bước 1 khung; không hút. |
| TC-F-005-27 | P1 | AC 6 | — | Chạm clip video, audio, text; chạm vùng trống | Clip được chọn, hiện thao tác phù hợp loại clip; chạm trống bỏ chọn. |
| TC-F-005-28 | P1 | AC 6 | — | Kéo playhead trên thước; cuộn timeline | Preview cập nhật khung tương ứng (đúng số khung MS-01). |
| TC-F-005-29 | P1 | AC 7 | Clip video có audio, đã tách audio (F-014) | Kéo clip video sang vị trí khác trên track chính | Trước tách: audio đi cùng clip. Sau tách: clip audio không tự di chuyển. |
| TC-F-005-30 | P2 | Quy tắc | Dự án 30fps | Đặt clip có thời lượng 0,1 s (3 khung) | Cho phép; nhỏ hơn bị chặn (xem F-008). |
| TC-F-005-31 | P2 | Biên | Track chính rỗng, có text/overlay | Kiểm thời lượng, nút export | Thời lượng 0; export không khả dụng; có gợi ý thêm clip vào track chính. |
| TC-F-005-32 | P2 | Biên | Clip ở 00:00:01 | Kéo về trước 0 | Dừng tại 0. |
| TC-F-005-33 | P2 | Biên | Mobile | Đang kéo clip thì có cuộc gọi đến / vuốt thông báo (mất focus) | Clip quay về vị trí trước khi kéo. Desktop: Alt+Tab khi đang kéo — cùng kỳ vọng. |
| TC-F-005-34 | P2 | Quy tắc | — | Thực hiện mỗi loại thao tác timeline (kéo, đổi track, chèn) rồi undo | Mỗi thao tác hoàn tác được (F-006). |
| TC-F-005-35 | P2 | Mở (Q-F005-2) | Text vượt quá cuối track chính 3 s | Xem timeline, export | Ghi hành vi thực tế (đề xuất BA: không xuất phần vượt, hiển thị khác) — chờ chốt. |

Tự động hoá đề xuất: ctest cho quy tắc track chính không khoảng trống, chặn tại 0, snap 0 khung, chồng → track mới; ctest waveform (độ phân giải ≤ 5 ms/cột, phát hiện khoảng lặng 50 ms).
