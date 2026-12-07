# ADR-009: Chính sách giấy phép thư viện/mô hình bên thứ ba

- Trạng thái: **Đề xuất**
- Ngày: 2026-12-04 · Người viết: Dev BE
- Liên quan: `third-party.md` (danh mục sống), ADR-002, ADR-004, ADR-005, ADR-007
- Sửa đổi r2 (2026-12-04): chủ dự án **chấp nhận GPL cho x264/x265** (tuỳ chọn export) vì app chỉ dùng nội bộ; mô hình AI **đóng gói sẵn trong app** → giấy phép trọng số phải cho phép **phân phối lại** trong gói app.

> Đây là chính sách kỹ thuật của đội, **không phải ý kiến pháp lý**. App dùng nội bộ, không phát hành công khai — nhưng vẫn phân phối binary tới nhiều máy của team nên vẫn tuân thủ điều kiện giấy phép như khi phân phối.

## Bối cảnh
- Quy tắc dự án: FFmpeg cấu hình LGPL, không `--enable-gpl/--enable-nonfree` trừ khi chủ dự án đồng ý; mọi thư viện ghi vào `third-party.md`.
- Ngoài mã nguồn còn **trọng số mô hình AI** (giấy phép riêng, nhiều mô hình phi thương mại), **âm thanh** (bộ âm "piu" F-051 phải có quyền sử dụng), **font** (Be Vietnam Pro — OFL, do Designer/FE chọn).
- Một số tính năng có **bằng sáng chế** (H.264, HEVC, AAC) — khác với giấy phép mã nguồn.

## Phương án
| | A. Chỉ giấy phép dễ dãi (MIT/BSD/Apache/zlib/MIT-0/Unlicense) + LGPL liên kết động | B. Cho phép GPL (x264, Rubber Band…) vì app nội bộ | C. Mua giấy phép thương mại khi cần |
|---|---|---|---|
| Nghĩa vụ | Ghi chú giấy phép; LGPL: liên kết động, cung cấp mã nguồn/cách relink | Phải cung cấp mã nguồn **toàn bộ app** cho người nhận binary (team) — nội bộ thì ít vướng, nhưng hạn chế đường thương mại hoá sau này | Chi phí |
| Chất lượng export | Encoder phần cứng | x264 tốt hơn ở cùng bitrate | |

## Quyết định đề xuất
**Phương án A, kèm ngoại lệ B có giới hạn**: chủ dự án đã đồng ý (2026-12-04) dùng **libx264/libx265** (GPL-2.0-or-later) cho tuỳ chọn export chất lượng cao, qua flavor FFmpeg `gpl` (ADR-002 §1.4). Ngoại lệ **chỉ áp cho x264/x265**; thư viện GPL khác vẫn cần đồng ý riêng. Phân loại:

| Nhóm | Ví dụ | Chính sách |
|---|---|---|
| ✅ Được dùng | MIT, MIT-0, BSD-2/3, Apache-2.0, zlib, BSL-1.0, ISC, Unlicense, FTL (FreeType), libpng, IJG, OFL (font), PSF | Ghi vào `third-party.md`, gộp thông báo vào màn "Giấy phép" |
| ⚠️ Được dùng có điều kiện | LGPL-2.1+ (FFmpeg, SoundTouch nếu chọn) | **Chỉ liên kết động**; kèm mã nguồn/cờ build/hướng dẫn relink; không sửa mã LGPL mà không công bố bản sửa |
| ⚠️ Cần duyệt riêng | LGPL-3.0, MPL-2.0, CC-BY (trọng số, âm thanh) | Dev BE ghi ADR bổ sung, PM duyệt |
| ⚠️ GPL đã được đồng ý (2026-12-04) | **Chỉ** libx264, libx265 (GPL-2.0-or-later), qua FFmpeg flavor `gpl` | Áp **ràng buộc "chỉ nội bộ"** (mục dưới); kèm mã nguồn x264/x265/FFmpeg đúng phiên bản + script build; giữ flavor `lgpl` luôn build/test được |
| ⛔ Không dùng (trừ khi chủ dự án đồng ý bằng văn bản) | GPL-2/3 khác (Rubber Band, libvidstab…), AGPL, `nonfree` của FFmpeg (libfdk-aac), CC-BY-NC/NC-SA/ND (trọng số mô hình "phi thương mại"), trọng số **không ghi giấy phép** hoặc **không cho phân phối lại** | Chặn bằng review + test giấy phép FFmpeg theo flavor (ADR-002) |

### Ràng buộc "chỉ nội bộ" (hệ quả của việc dùng GPL)
- Khi app chứa x264/x265, **tổng thể bản phát hành** (engine + app Flutter + thư viện liên kết) chịu điều kiện GPL khi được **phân phối** (chuyển binary cho người khác). Hiện app chỉ cài cho thành viên team trong tổ chức, dùng cho công việc của tổ chức → nghĩa vụ thực tế tối thiểu. Mặc dù vậy đội vẫn giữ sẵn: mã nguồn FFmpeg/x264/x265 đúng phiên bản + cờ build + script, và thông báo giấy phép trong màn "Giấy phép".
- Tương thích: x264/x265 là GPL-2.0-**or-later**; một số thành phần là Apache-2.0 (sherpa-onnx, có thể mô hình) — Apache-2.0 tương thích GPL-3.0 nhưng không tương thích GPL-2.0-only → tổng thể nên được coi là phân phối theo **GPL-3.0**. Không thêm thư viện "GPL-2.0-only".
- **Là ràng buộc, không phải giả định**: nếu sau này app được phát hành **ra ngoài tổ chức** (cho đối tác, cộng tác viên ngoài, công khai, cửa hàng ứng dụng) → **bắt buộc xem lại** trước khi phát hành: hoặc chuyển sang flavor `lgpl` (mất tuỳ chọn x264/x265), hoặc tuân thủ GPL đầy đủ (công bố mã nguồn toàn bộ app cho người nhận), hoặc mua giấy phép thương mại x264/x265. Mục này phải nằm trong checklist phát hành của DevOps.
- Kênh phân phối iOS qua **TestFlight/App Store** có điều khoản xung đột đã biết với GPL → iOS qua TestFlight dùng flavor `lgpl` (ADR-002 §1.4).
- Bằng sáng chế H.264/HEVC: x264/x265 không kèm giấy phép bằng sáng chế; app nội bộ → rủi ro thấp; **không phải ý kiến pháp lý**.

### Mô hình AI đóng gói sẵn
Vì trọng số nằm trong gói cài đặt (ADR-004/005), giấy phép trọng số phải cho phép **phân phối lại** (không chỉ "sử dụng"); ghi bản sao giấy phép trọng số vào màn "Giấy phép" và vào gói app.

Quy trình:
1. Thêm thư viện/mô hình mới → cập nhật `third-party.md` **cùng PR** (tên, phiên bản, giấy phép, link, cách liên kết, nơi dùng).
2. Mô hình AI: ghi **giấy phép mã** và **giấy phép trọng số** riêng; nguồn dữ liệu huấn luyện nếu giấy phép trọng số phụ thuộc vào đó.
3. CI (DevOps): bước kiểm tra cấu hình FFmpeg theo flavor (`lgpl`: không GPL/nonfree; `gpl`: chỉ x264/x265, không nonfree); tuỳ chọn quét giấy phép phụ thuộc Dart/pub.
4. Âm thay thế mặc định ("piu" và bộ ≥ 5 âm — F-051 4a): **tự tạo** (tổng hợp bằng code/DAW của team) hoặc CC0 — ghi nguồn.

## Hệ quả
- Export mặc định bằng encoder phần cứng; x264/x265 là tuỳ chọn trong flavor `gpl` (ADR-002). Rubber Band, libfdk-aac vẫn không dùng → co giãn audio bằng Signalsmith Stretch (MIT) hoặc SoundTouch (LGPL).
- Bản phát hành nội bộ chịu điều kiện GPL; phát hành ra ngoài tổ chức là **điểm phải ra quyết định lại**.
- Một số mô hình AI tốt nhưng phi thương mại bị loại → có thể ảnh hưởng chất lượng ASR/tách nguồn.

## Rủi ro
- Trọng số mô hình đổi giấy phép giữa các phiên bản → ghim phiên bản + lưu bản sao giấy phép lúc tải.
- Bằng sáng chế codec: nêu trong ADR-002 §Rủi ro; chủ dự án cần biết.
