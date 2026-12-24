# Danh mục test case — Autocut MVP

> Cập nhật: 2026-12-05 (lần 2 — F-023 mục 8a sửa lần 2, F-074 mới, F-063 mục 19, F-073 mục 2 f2) · Tester · Nguồn: `backlog.md` lần 13 (37 tính năng Ready, gồm F-074). Kế hoạch chung: `../test-plan.md`.
> Trạng thái: case làm tay của M2, M3 **chưa chạy**; M1 trên Windows xem `../reports/m1-windows-2026-12-10.md`. F-009, F-036, F-051–F-054, F-064 có cột "Tự động" ghi test đã phủ (2026-12-24). Ưu tiên P1 = từ AC chính, chặn phát hành nếu fail.

## Đã viết (28 tính năng — toàn bộ Ready thuộc MVP)

| Mốc | Mã | Tính năng | File | Số case | P1 |
|---|---|---|---|---|---|
| M1 | F-001 | Quản lý dự án | `F-001-quan-ly-du-an.md` | 26 | 16 |
| M1 | F-002 | Import media | `F-002-import-media.md` | 31 | 19 |
| M1 | F-003 | Tỉ lệ khung hình | `F-003-ti-le-khung-hinh.md` | 13 | 8 |
| M1 | F-005 | Timeline nhiều track + sóng âm | `F-005-timeline-nhieu-track.md` | 35 | 25 |
| M1 | F-006 | Undo/redo | `F-006-undo-redo.md` | 19 | 13 |
| M1 | F-007 | Preview & tua | `F-007-preview.md` | 19 | 13 |
| M1 | F-008 | Split/trim/xoá/nhân bản | `F-008-split-trim-xoa-nhan-ban.md` | 24 | 18 |
| M1 | F-013 | Biến đổi khung hình | `F-013-bien-doi-khung-hinh.md` | 23 | 17 |
| M1 | F-014 | Âm thanh clip | `F-014-am-thanh-clip.md` | 19 | 14 |
| M1 | F-023 | Export MP4 (TC-46…69 mục 8a rời app khi xuất: nghiệm thu ở **M3**) | `F-023-export-mp4.md` | 69 | 48 |
| | | **Cộng M1** | | **278** | **191** |
| M2 | F-009 | Tốc độ clip | `F-009-toc-do-clip.md` | 28 | 17 |
| M2 | F-015 | Text | `F-015-text.md` | 22 | 16 |
| M2 | F-051 | Vùng tắt tiếng | `F-051-vung-tat-tieng.md` | 76 | 56 |
| M2 | F-054 | Tắt tiếng thủ công bằng click | `F-054-tat-tieng-thu-cong-bang-click.md` | 36 | 23 |
| M2 | F-055 | Tắt/giảm/thay nhạc theo vùng | `F-055-tat-tieng-nhac-theo-vung.md` | 40 | 28 |
| M2 | F-058 | Nhạc của tôi + nhạc cấm dùng chung | `F-058-nhac-cua-toi-trich-xuat-tu-clip.md` | 52 | 35 |
| M2 | F-064 | Bố cục nhiều vùng | `F-064-bo-cuc-nhieu-vung-tu-mot-clip.md` | 53 | 36 |
| | | **Cộng M2** | | **307** | **211** |
| M3 | F-036 | Phụ đề tự động tiếng Việt | `F-036-phu-de-tu-dong-tieng-viet.md` | 68 | 51 |
| M3 | F-052 | Danh sách từ cấm | `F-052-danh-sach-tu-cam.md` | 40 | 29 |
| M3 | F-053 | Tự động tắt tiếng từ cấm | `F-053-tu-dong-tat-tieng-tu-cam.md` | 48 | 36 |
| M3 | F-056 | Tách nhạc khỏi giọng nói | `F-056-tach-nhac-khoi-giong-noi.md` | 35 | 24 |
| M3 | F-062 | Nhập video từ link | `F-062-nhap-video-tu-link.md` | 40 | 33 |
| M3 | F-063 | Tự dựng talkshow hỏi–đáp (desktop) | `F-063-tu-dong-dung-highlight-talkshow.md` | 40 | 35 |
| M3 | F-065 | Tự học từ nhạy cảm | `F-065-tu-hoc-tu-nhay-cam.md` | 27 | 21 |
| M3 | F-066 | Trình sửa thumbnail | `F-066-trinh-sua-thumbnail.md` | 41 | 33 |
| M3 | F-071 | Âm lượng nhạc theo cảnh | `F-071-tu-dieu-chinh-am-luong-nhac-theo-canh.md` | 19 | 17 |
| M3 | F-073 | Xuất/nhập gói dự án | `F-073-xuat-nhap-goi-du-an.md` | 47 | 39 |
| M3 | F-074 | Clip con, Autocut highlight, xuất chọn lọc theo title | `F-074-clip-con-autocut-highlight-xuat-chon-loc.md` | 83 | 65 |
| | | **Cộng M3** | | **488** | **383** |
| | | **Tổng** | | **1073** | **785** |

## Chưa viết
- **Ready nhưng ở v2** (9): F-057, F-059, F-060, F-061, F-067, F-068, F-069, F-070, F-072 — viết khi đưa vào kế hoạch.
- **F-063 mục 18 Highlight game** (Draft, v2).
- **MVP còn Draft, chưa có AC** (10): M2 — F-004, F-016, F-018, F-020, F-021, F-031; M3 — F-024, F-025, F-026, F-037 (cắt khoảng lặng). Một số case đã chừa chỗ chạy lại khi có (ví dụ TC-F-008-14, TC-F-009-18 với F-024).

## Dữ liệu cần chủ dự án/team cung cấp trước khi chạy
- Bộ mẫu **Q-14**: vùng tắt tay của chủ dự án, phụ đề chuẩn gõ tay, ≥ 3 buổi live có bản dựng cuối (F-053, F-054, F-036, F-063).
- Bộ mẫu **Q-16**: ≥ 20 clip highlight có nhạc bản quyền (F-056).
- Clip "đoạn chửi" buổi 11272026 (64 từ) — mốc 55% của F-053.
- Link test F-062 (công khai, riêng tư, hội viên, giới hạn tuổi…) thuộc kênh team có quyền.
- Build test có trình tải bị làm lỗi thời có chủ đích (F-062 mục 7) và cờ debug giả lập lỗi encoder phần cứng (F-023, F-074).
- Build debug iOS cho phép kill tiến trình giữa lúc xuất và log engine có mốc `paused`/`resumed` + vị trí khung tiếp tục (F-023 mục 8a, F-074 mục 11).

## Lịch sử thay đổi
- 2026-12-24: thêm cột "Tự động" và 37 case mới cho F-009 (+6), F-036 (+12), F-052 (+1), F-053 (+3), F-054 (+3), F-064 (+12); sửa TC-F-009-02, TC-F-051-18, TC-F-051-39 theo đặc tả và thiết kế mới. BUG-001 đóng; mở BUG-002…BUG-006.
- 2026-12-05 lần 2: F-023 +24 case (TC-46…69, mục 8a: iPhone tạm dừng an toàn/tự tiếp tục/tắt tự khoá/so file với bản liền mạch/kill giữa đoạn; Android xuất ngầm; desktop), sửa TC-22 (chỉ M1–M2). F-074 mới 83 case. F-063 sửa TC-30, 31, 35, thêm TC-39, 40. F-073 thêm TC-47.
