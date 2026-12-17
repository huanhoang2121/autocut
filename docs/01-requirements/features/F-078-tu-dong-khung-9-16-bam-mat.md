# F-078 Tự đóng khung 9:16 bám theo mặt người nói (nguồn quay ngang)
Ưu tiên: Should | Giai đoạn: **v2** — **Đã chốt 2026-12-17** (Q-F078-1, Q-41c) | Nền tảng: Windows, macOS, iOS; Android khi kịp | Trạng thái: Ready *(phần một người nói; nhiều người nói — Draft, phụ thuộc F-060)*

> **Nguồn (2026-12-17):** **tham khảo tính năng** từ một dự án mã nguồn mở cùng loại (không ghi tên). AI chạy **offline trên thiết bị** (quyết định 2026-12-04), mô hình đóng gói sẵn trong app.
>
> **Lý do v2:** highlight livestream hiện dùng khung 16:9 nằm giữa 9:16 (F-074 mục 4a) hoặc bố cục vùng cố định F-064 (facecam đứng yên) — không cần bám mặt. Nhu cầu chính là **video tự quay ngang** (vlog, phỏng vấn, đi đường) chuyển sang 9:16 mà người nói di chuyển. Khác F-045 motion tracking (v3, bám đối tượng bất kỳ): F-078 chỉ bám **mặt người**.

## Bối cảnh
- Chuyển video ngang 16:9 sang dọc 9:16 bằng crop cố định (F-013) làm mất người khi họ đi lại; làm tay phải đặt keyframe vị trí (F-030, v2) rất lâu.

## User stories
- Là editor vlog, tôi muốn chọn "khung dọc bám mặt" để app tự dời vùng cắt 9:16 theo người nói, chuyển động mượt, để không phải đặt keyframe tay.
- Là editor, tôi muốn sửa chỗ app bám sai.

## Acceptance criteria (Given/When/Then)
1. **Áp dụng**
   - Given dự án 9:16 (hoặc 4:5, 1:1) có clip nguồn ngang, When chọn clip → "Khung bám mặt", Then app phân tích mặt người (offline, có tiến độ, huỷ được) và tạo đường đi của vùng cắt sao cho mặt nằm trong vùng cắt; vùng cắt luôn phủ kín khung (không lộ nền).
   - Thời gian (đề xuất BA): phân tích ≤ **0,5 × thời lượng clip** trên desktop tham chiếu, ≤ **1 ×** trên iPhone 15 Pro Max; kết quả lưu đệm theo nguồn (chạy lại không phân tích lại).
2. **Chuyển động mượt**
   - Vùng cắt **đứng yên** khi mặt di chuyển nhỏ (vùng chết ≈ 10% bề rộng vùng cắt — đề xuất BA); khi mặt ra gần mép thì trượt mượt (không giật, không rung). Tester đo: trong đoạn người nói ngồi yên 30 s, vùng cắt dịch ≤ **2 px** (ở khung 1080×1920).
   - Mặt ở vị trí theo quy tắc bố cục: tâm mặt cách mép trên ≈ 1/3 chiều cao (đề xuất BA; Designer chốt).
   - Tại điểm cắt cảnh trong nguồn (đổi cảnh) → vùng cắt nhảy ngay sang vị trí mới, không trượt qua.
3. **Nhiều mặt / không có mặt**
   - Một mặt: bám mặt đó.
   - Nhiều mặt (bản đầu): bám **mặt lớn nhất** hoặc mặt người dùng chọn ở khung đầu (giữ theo nhận dạng mặt qua thời gian). Bám **người đang nói** — Draft, cần F-060/nhận biết người nói (Q-F078-2).
   - Không thấy mặt ≥ 1 s → giữ vị trí cuối cùng; không thấy mặt cả clip → căn giữa và báo.
4. **Sửa**
   - Kết quả hiển thị được trên timeline (đoạn bám / đoạn giữ); người dùng đặt **điểm khoá vị trí** tại thời điểm bất kỳ (kéo vùng cắt trên preview) → đường đi tính lại quanh điểm đó; tắt bám cho một khoảng.
   - Mọi thao tác undo được; cả lần áp = 1 bước undo.
5. **Hiển thị & xuất:** preview và file xuất khớp (vị trí vùng cắt lệch ≤ 2 px ở 1080p); preview phát mượt đạt NFR-02.

## Quy tắc nghiệp vụ & giới hạn
- Chỉ phân tích trên thiết bị; không lưu ảnh mặt ra ngoài dự án; dữ liệu mặt không dùng để nhận diện danh tính (chỉ vị trí).
- Không kèm điểm số hiển thị.

## Trường hợp biên & lỗi
- Mặt bị che/quay nghiêng: giữ vị trí, không nhảy lung tung.
- Nguồn đã là 9:16: tính năng không cần, báo.
- Nguồn có đổi tốc độ (F-009): đường đi theo thời gian nguồn.

## Phụ thuộc
- F-003, F-013 (crop/vị trí), F-030 (keyframe — dùng chung cách lưu nếu có), F-064 (khác: vùng cố định), F-077 (tâm zoom), F-060 (người đang nói — phần Draft), F-045 (v3, bám đối tượng bất kỳ).

## Câu hỏi mở
- ~~**Q-F078-1:** Giai đoạn v2?~~ **Đã chốt 2026-12-17 (theo đề xuất):** **v2**.
- **Q-F078-2** *(còn mở phần "bám người đang nói / chia đôi khung"; bản đầu theo mục 3: mặt lớn nhất hoặc mặt người dùng chọn)*: Video nhiều người (2 người ngồi nói chuyện): cần bám người đang nói, hay chia đôi khung (dùng F-064)?
