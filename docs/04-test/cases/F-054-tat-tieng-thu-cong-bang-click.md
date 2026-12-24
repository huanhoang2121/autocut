# Test case — F-054 Tắt tiếng thủ công bằng click trên sóng âm
Đặc tả: `docs/01-requirements/features/F-054-tat-tieng-thu-cong-bang-click.md` (Ready) · Mốc: M2 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**.
Dữ liệu: **bộ mẫu biên từ** = MR-01 bản 10 phút + MA-02 có ground truth mốc từng từ/âm tiết đánh dấu tay; **bộ mẫu Q-14** = các vùng chủ dự án đã tắt tay (cần chủ dự án cung cấp). Công cụ đo: script tính RMS khung 10 ms, làm mượt 3 khung (đặc tả mục 3) — Tester viết ở `engine/tests/tools/`.

**Cột "Tự động"** (rà 2026-12-24): **TĐ** = test tự động phủ đủ phần kiểm được bằng máy · **MP** = test phủ một phần, phần còn lại làm tay · **Tay** = phải làm tay · **CCĐ** = chưa cài đặt, chưa chạy được. Các test engine nêu tên đã pass trên bản dựng debug + FFmpeg 2026-12-24 (Windows); test app chỉ đối chiếu nội dung, đợt này không chạy.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-054-01 | P1 | AC 1 | Bật công cụ tắt tiếng thủ công | Click giữa một từ trên sóng âm | Tạo vùng F-051, nguồn tạo "thủ công", ở trạng thái chọn. | **CCĐ** · công cụ bấm lên sóng âm chưa có |
| TC-F-054-02 | P1 | AC 1 | Playhead trên clip có âm | "Tắt tiếng tại playhead" (desktop: phím tắt) | Như click tại playhead. | **MP** · app `profanity_ui_test.dart`: "M mutes at the playhead; extend, restyle, remove" |
| TC-F-054-03 | P1 | AC 1 | Playhead trên: clip track chính (có âm) + 2 clip audio; (a) có chọn clip audio 2, (b) không chọn gì, (c) track chính không âm | Tắt tiếng tại playhead | (a) clip audio 2; (b) clip track chính; (c) track audio trên cùng. | **Tay** |
| TC-F-054-04 | P1 | AC 1 | Công cụ **tắt** | Click vào sóng âm | Chỉ chọn clip/di chuyển playhead, không tạo vùng. | **CCĐ** · công cụ bấm lên sóng âm chưa có |
| TC-F-054-05 | P1 | AC 1 | Vùng đã có | Click trong vùng | Chọn vùng đó, không tạo vùng mới. | **CCĐ** · công cụ bấm lên sóng âm chưa có |
| TC-F-054-06 | P1 | AC 2 | Clip 4 giờ (MR-03), clip 10 phút | Click ở phút 3:59:00; đo thời gian (quay 240 fps hoặc log) | Vùng hiện ≤ 300 ms trên từng thiết bị. | **Tay** · dùng phím M |
| TC-F-054-07 | P1 | AC 2 | Cài đặt mặc định | Click tạo vùng | Tự phát nghe thử 1,0 s trước → 1,0 s sau, đã xử lý. Tắt trong cài đặt → không tự phát. | **Tay** |
| TC-F-054-08 | P1 | AC 3 | Từ đơn trước/sau là khoảng lặng; bướu > 0,6 s (nguyên âm kéo dài) | Click | Vùng = bướu + đệm trước 30 ms/sau 50 ms. Bướu > 0,6 s: giữ 0,45 s quanh click, đánh dấu "ước lượng". | **MP** · engine `Syllables.ClickFindsTheBumpUnderIt` |
| TC-F-054-09 | P1 | AC 3 | Tín hiệu tổng hợp: 2 bướu 200 ms trũng giữa sâu 2 dB; và 4 dB | Click bướu 1 | 2 dB: không tách → vùng bao cả 2 bướu (tới giới hạn); 4 dB: vùng chỉ bướu 1. | **MP** · engine `Syllables.ClickFindsTheBumpUnderIt` |
| TC-F-054-10 | P2 | AC 3 | Bướu 50 ms kề bướu 200 ms | Click bướu 200 ms | Bướu 50 ms gộp vào. | **Tay** |
| TC-F-054-11 | P2 | AC 3 | Không có biên (âm đều, clipping liên tục) | Click | Vùng ước lượng 300 ms căn giữa click, đánh dấu "ước lượng"; sát mép clip thì cắt theo mép. | **MP** · engine `Syllables.ClickFindsTheBumpUnderIt` |
| TC-F-054-12 | P2 | AC 3 | Cài đặt đệm 0 và 100 ms mỗi bên; thử 101 | Click | Đệm áp đúng; 101 bị chặn. | **Tay** |
| TC-F-054-13 | P2 | AC 3 | Âm tiết rất ngắn | Click | Vùng tối thiểu 80 ms. | **Tay** |
| TC-F-054-14 | P1 | AC 4 | Bộ mẫu: ≥ 100 từ có khoảng lặng ≥ 50 ms hai bên; click tại giữa từ ±30% (script ngẫu nhiên vị trí) | Đo mép so ground truth | Bao trọn từ (mép đầu ≤ +20 ms sau đầu từ, mép cuối ≥ −20 ms trước cuối từ) và mỗi mép ±50 ms trong ≥ 90% trường hợp. | **Tay** · dùng phím M |
| TC-F-054-15 | P1 | AC 4 | ≥ 100 âm tiết nói liền | Như trên | Mỗi mép ±80 ms trong ≥ 70%; số còn lại có cờ "ước lượng" hoặc sửa được bằng ≤ 2 lần kéo mép (Tester đếm). | **Tay** · dùng phím M |
| TC-F-054-16 | P1 | AC 4 | Bộ mẫu Q-14 (vùng chủ dự án tắt) | Click giữa bướu từ tục | Khớp vùng tay ±100 ms mỗi mép trong ≥ 80%. | **Tay** · chờ Q-14 |
| TC-F-054-17 | P1 | AC 4 | "mẹ mày" | 1 click + 1 "mở rộng phải"; hoặc 2 click liền kề | Ra đúng 1 vùng liền, N = 2. | **MP** · engine `Syllables.ClickFindsTheBumpUnderIt` |
| TC-F-054-18 | P1 | AC 4 | MA-02 nền nhạc thấp hơn giọng 10 dB và 12 dB | Lặp TC-14, TC-15 | Tỉ lệ đạt giảm tối đa 10 điểm % (≥ 80% và ≥ 60%). | **Tay** |
| TC-F-054-19 | P1 | AC 5 | Vùng vừa tạo | "Mở rộng trái"/"phải" nhiều lần; undo | Mép dời tới biên âm tiết kề; tổng ≤ 1,5 s; N +1 mỗi lần; mỗi lần 1 undo. | **MP** · app `profanity_ui_test.dart`: "M mutes at the playhead; extend, restyle, remove"; engine `Syllables.ClickFindsTheBumpUnderIt` |
| TC-F-054-20 | P1 | AC 5 | Vùng vừa tạo | Click âm tiết kề sát | Gộp 1 vùng (F-051 AC 3); N cộng. | **CCĐ** · công cụ bấm lên sóng âm chưa có |
| TC-F-054-21 | P1 | AC 6 | Click giữa khoảng lặng; click trên đoạn toàn < −50 dBFS | Click | Không tạo vùng; thông báo "không có âm tại vị trí này" + gợi ý. | **MP** · app `profanity_ui_test.dart`: "M mutes at the playhead; extend, restyle, remove"; engine `Syllables.ClickFindsTheBumpUnderIt` |
| TC-F-054-22 | P1 | AC 7 | — | Mỗi click (cả khi gộp); undo | 1 bước undo/click. | **MP** · app `profanity_ui_test.dart`: "dragging the edge of a muted place resizes it in one step" |
| TC-F-054-23 | P1 | AC 7 | 10 vùng thủ công | Di chuyển clip, export | Vùng đi theo clip; export áp dụng như F-051 (mép ≤ 5 ms). | **Tay** |
| TC-F-054-24 | P2 | AC 8 | Mobile, zoom thấp (1 chạm > 100 ms) | Chạm tạo vùng | Vẫn tạo; có gợi ý phóng to; không chặn. | **CCĐ** · công cụ bấm lên sóng âm chưa có |
| TC-F-054-25 | P1 | AC 9 | App mặc định; dự án gắn creator preset Giảm 20% | Click tạo vùng ở 2 dự án | Dự án thường: "piu", Chỉ giọng, N = 1. Dự án creator: Giảm 20%. | **CCĐ** · preset theo creator chưa có |
| TC-F-054-26 | P1 | AC 9 | Clip đã quét F-053 (M3) | Click tại chỗ không trùng chỗ khớp F-053 | Ghi ứng viên tự học F-065 (kiểm trong danh sách F-065); không có hộp thoại; vẫn ≤ 300 ms. Click trùng chỗ khớp: không ghi ứng viên. *(Chạy ở M3.)* | **CCĐ** · chờ F-065 |
| TC-F-054-27 | P2 | Quy tắc | Clip âm lượng 10% và clip tắt tiếng | Click | Biên giống như ở 100% (phân tích mức gốc). Clip tắt tiếng: vẫn tạo vùng + thông báo clip đang tắt tiếng. | **Tay** |
| TC-F-054-28 | P2 | Quy tắc | Clip 2x | Click | Vùng đúng âm nguồn; độ dài/đệm hiển thị quy đổi theo tốc độ. | **CCĐ** · chờ F-009 |
| TC-F-054-29 | P2 | Quy tắc | Stereo: giọng chỉ ở kênh trái | Click | Tìm được biên (phân tích tổng 2 kênh). | **Tay** |
| TC-F-054-30 | P1 | Quy tắc / NFR-05 | Chế độ máy bay | Click tạo vùng | Hoạt động, không cần mạng. | **Tay** |
| TC-F-054-31 | P2 | Biên | Click cách mép clip 0,2 s | Click | Vùng không vượt mép clip. | **Tay** |
| TC-F-054-32 | P2 | Biên | Đang phát | Click | Không lệch vị trí so với điểm click (theo hành vi thiết kế). | **CCĐ** · công cụ bấm lên sóng âm chưa có |
| TC-F-054-33 | P2 | Biên | Clip thiếu file | Click | Không tạo vùng, báo thiếu file. | **Tay** |

### Thêm 2026-12-24
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi | Tự động |
|---|---|---|---|---|---|---|
| TC-F-054-34 | P1 | AC 5 / F-051 AC 2 | Hai vùng 1,0–2,0 s và 3,0–3,5 s | Kéo mép cuối vùng 1 tới 2,4 s, undo, rồi kéo tới 4 s; kéo mép đầu vùng 2 qua mép cuối | 2,4 s trong 1 undo; dừng trước vùng 2, không gộp; ngắn nhất 20 ms; clip không dời. | **TĐ** · app `profanity_ui_test.dart`: "dragging the edge of a muted place resizes it in one step" |
| TC-F-054-35 | P2 | AC 1 | Playhead trong vùng đã che | Bấm M lần nữa | Báo "Chỗ này đã che rồi.", không thêm vùng. | **TĐ** · app `profanity_ui_test.dart`: "M mutes at the playhead; extend, restyle, remove" |
| TC-F-054-36 | P2 | Tình trạng cài đặt | Vùng hẹp trên màn hình; màn cảm ứng chưa chọn clip | Kéo mép | Vùng hẹp: phải phóng to trước; cảm ứng: phải chọn clip trước; không kéo nhầm clip. | **Tay** |
