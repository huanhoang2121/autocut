# Test case — F-008 Split/trim/xoá/nhân bản clip
Đặc tả: `docs/01-requirements/features/F-008-split-trim-xoa-nhan-ban.md` (Ready) · Mốc: M1 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Kiểm đúng khung bằng MS-01 (số khung in trên hình) — cách đo `test-plan.md` 7.5.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-008-01 | P1 | AC 1 | Clip MS-01 0–10 s trên track chính, đã đặt âm lượng 70%, scale 120%, xoay 10° | Chọn clip, playhead tại khung 150 (5,0 s), split; export | 2 clip liền nhau; clip 1 kết thúc ở khung 149, clip 2 bắt đầu khung 150 (không mất/lặp — kiểm trong file export); cả 2 giữ 70%, 120%, 10°. |
| TC-F-008-02 | P1 | AC 1 | Clip text có style; clip audio | Split mỗi loại | Split được, 2 phần giữ style/âm lượng. |
| TC-F-008-03 | P1 | AC 1 | Không chọn clip; playhead nằm trong clip track chính và cũng nằm trên 1 text | Split | Chỉ clip track chính bị split. |
| TC-F-008-04 | P1 | AC 1 | Playhead cách mép đầu 0,09 s (2 khung ở 30fps); rồi đúng 0,1 s (3 khung) | Split | 0,09 s: không thực hiện, báo "đoạn quá ngắn", không tạo bước undo. 0,1 s: thực hiện. (Ghi lại cách làm tròn 0,1 s ở 25fps = 2,5 khung — xem báo cáo BA.) |
| TC-F-008-05 | P1 | AC 1 | Clip MS-01 tốc độ 2x (khi có F-009; ở M1 dùng dữ liệu tốc độ qua engine API nếu có) | Split tại 5,0 s tính từ đầu clip | Điểm cắt nguồn = điểm bắt đầu nguồn + 10,0 s (khung 300 hiện ở đầu clip 2). |
| TC-F-008-06 | P1 | AC 2 | Track chính A(MS-01 0–10 s), B | Kéo mép đầu A sang phải 2,0 s | A bắt đầu ở khung 60 của nguồn, dài 8,0 s; B dồn lên 2,0 s. |
| TC-F-008-07 | P1 | AC 2 | A đã trim | Kéo mép ra ngoài quá đầu/cuối nguồn | Dừng tại đầu/cuối nguồn, không vượt. |
| TC-F-008-08 | P1 | AC 2 | Clip ảnh, clip text | Trim xuống tối thiểu, kéo dài tối đa | Chặn tại 0,1 s; kéo dài được tới 4 giờ (không giới hạn bởi nguồn). |
| TC-F-008-09 | P1 | AC 2 | — | Trong khi trim, quan sát | Preview hiện khung tại mép đang kéo; hiển thị thời lượng mới. |
| TC-F-008-10 | P1 | AC 2 | Snap bật/tắt | Trim từng khung; trim hút playhead | Độ chính xác 1 khung; snap theo F-005 (0 khung sai số). |
| TC-F-008-11 | P1 | AC 3 | Track chính A, B, C | Xoá B | C dồn lên ngay sau A, không khoảng trống. |
| TC-F-008-12 | P1 | AC 3 | Track text: T1, T2, T3 | Xoá T2 | Để lại khoảng trống, T3 không di chuyển. |
| TC-F-008-13 | P1 | AC 3 | Chọn 5 clip ở nhiều track | Xoá, rồi undo 1 lần | Xoá hết; 1 undo khôi phục cả 5. |
| TC-F-008-14 | P2 | AC 3 | Clip có transition 2 đầu (khi có F-024, M3) | Xoá clip | Transition liên quan bị bỏ. *(Chạy lại ở M3.)* |
| TC-F-008-15 | P1 | AC 4 | Track chính A, B; track text T1 (ngay sau T1 trống), T2 (ngay sau T2 có T3) | Nhân bản A; T1; T2 | A': chèn ngay sau A, B dồn ra sau. T1': ngay sau T1 cùng track. T2': sang track mới. Mọi thuộc tính giữ nguyên. |
| TC-F-008-16 | P1 | AC 5 | Dự án 200 clip | Split/trim/xoá/nhân bản, bấm giờ (quay màn hình hoặc log engine) | Timeline + preview cập nhật ≤ 300 ms mỗi thao tác, trên từng thiết bị. |
| TC-F-008-17 | P1 | AC 6 | — | Mỗi thao tác rồi undo | Mỗi thao tác = 1 bước undo. |
| TC-F-008-18 | P1 | Quy tắc | Clip video có audio chưa tách | Split; export | Audio split cùng tại cùng khung (không lệch tiếng sau điểm cắt — bíp MS-01 vẫn trùng khung trắng). |
| TC-F-008-19 | P2 | Quy tắc | Clip đã trim 3 s | Kéo mép ra lại | Khôi phục phần đã trim (phi phá huỷ); file nguồn SHA-256 không đổi. |
| TC-F-008-20 | P2 | Biên | Playhead đúng ranh giới A|B | Split | Không làm gì, không tạo bước undo. |
| TC-F-008-21 | P2 | Biên | Clip "thiếu file" | Split, trim | Thực hiện được theo thời lượng đã biết. |
| TC-F-008-22 | P2 | Biên | Track chính 1 clip | Xoá clip | Thời lượng 0, preview đen, export vô hiệu cho đến khi thêm clip. |
| TC-F-008-23 | P1 | Kết hợp | Nguồn MS-01, 20 lần split + xoá xen kẽ (mô phỏng cắt talkshow) | Export, trích khung đầu/cuối mỗi đoạn | Mỗi đoạn bắt đầu/kết thúc đúng khung kỳ vọng; tổng thời lượng = tổng đoạn (±1 khung); đồng bộ ≤ 1 khung tại mỗi đoạn. |
| TC-F-008-24 | P2 | Kết hợp | Nguồn 25fps (MS-03) trong dự án 30fps | Split tại 3 điểm, export | Điểm cắt nhất quán preview ↔ export (khung nguồn hiển thị tại điểm cắt trùng nhau). |

Tự động hoá đề xuất: ctest lệnh split/trim/delete/duplicate trên model (dồn clip, 0,1 s, tốc độ 2x → thời gian nguồn), so JSON; golden test export MS-01 đọc số khung.
