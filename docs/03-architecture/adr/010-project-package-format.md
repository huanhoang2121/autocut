# ADR-010: Định dạng gói dự án `.acpkg` (F-073 Xuất/nhập gói dự án)

- Trạng thái: **Đề xuất**, các điểm ở mục 0 **Đã chốt 2026-12-07** ; loại "Đầy đủ" **đã cài đặt 2026-12-26** (thay đổi so với đề xuất: mục 14)
- Ngày: 2026-12-05 · Người viết: Dev BE
- Liên quan: F-073 (yêu cầu chính), F-001 (định dạng dự án, relink), F-002, F-051, F-056, F-062, F-063, F-066, F-071; overview §5 (file dự án), §7 (cache); `engine-api.md` §13 (API gói); ADR-002 (FFmpeg)

## 0. Đã chốt 2026-12-07 (chủ dự án)

| Điểm | Quyết định | Ảnh hưởng thiết kế / API (ABI 0.5) |
|---|---|---|
| Đuôi file | **`.acpkg`** (tên loại "Gói dự án Autocut") | Giữ nguyên mục 2 (UTI, MIME, liên kết đuôi file — DevOps) |
| Kiểm sau khi xuất | **Không đọc lại toàn bộ gói** (mặc định); có tuỳ chọn **"Kiểm kỹ"** | `verify:"structure"` mặc định; `verify:"full"` = "Kiểm kỹ" (đọc lại + so XXH3, chậm ~2×, `phase:"verify"`, sai lệch → `AC_ERR_CORRUPT_FILE` `"verify_mismatch"`, gói đổi tên `_HONG` — mục 14); kết quả có `verified` — `engine-api.md` §13.3 |
| Sau khi nhập trên điện thoại | **Gợi ý xoá file gói** để lấy lại dung lượng (FE lo UI) | Engine đảm bảo đã đóng mọi handle tới gói trước `TASK_COMPLETED` (cả `awaiting_confirmation`) và không đọc lại → kết quả `packageReleased:true`, `packageBytes`. Xoá do host/plugin (Inbox, security-scoped URL, SAF `deleteDocument`); **không thêm hàm xoá** trong engine — `engine-api.md` §13.4, mục 7 bước 9 |

## 1. Bối cảnh và ràng buộc

| Ràng buộc (F-073) | Hệ quả kỹ thuật |
|---|---|
| Gói là **một file**, không chia (Q-F073-3), không mã hoá (Q-F073-4) | Một container duy nhất, ghi/đọc tuần tự được |
| Gói ≥ **50 GB** (desktop) / **20 GB** (mobile); ≥ 500 media | Offset/kích thước 64-bit; bộ nhớ không phụ thuộc kích thước gói (luồng, khối cố định) |
| Xuất ≤ 1,5× thời gian HĐH chép cùng lượng dữ liệu; phần không phải media ≤ 5 s | **Không nén** media (video/nhạc đã nén); một lượt đọc + một lượt ghi; băm trong lúc chép |
| Kiểm tra gói ≤ 5 s, không tính kiểm toàn vẹn media | Có chỉ mục (manifest) đọc được mà không quét cả file |
| Mã kiểm tra toàn vẹn **từng phần**, báo phần hỏng; hỏng một số media vẫn "nhập phần còn lại" | Băm theo từng mục (entry); phát hiện cắt cụt |
| File chỉ mang tên cuối cùng khi đã ghi xong và kiểm đạt; huỷ ≤ 2 s xoá file dở | Ghi `*.part` → `fsync` → đổi tên; nhật ký dọn file dở |
| Loại "Chỉ đoạn được dùng": lệch **0 khung hình**, không giảm chất lượng, relink về gốc được | Cắt **không mã hoá lại** (stream copy) theo keyframe; dự án giữ thời gian theo **nguồn gốc** |
| Cảnh báo nơi lưu giới hạn 4 GB/file (FAT32) | Truy vấn hệ thống tệp; phát hiện lúc chạy khi không truy vấn được |
| iOS/macOS sandbox, Android SAF, share sheet, AirDrop | Đăng ký loại file riêng; đường đi file theo nền tảng (mục 9) |
| Mọi bản app sau phải đọc gói của mọi bản trước | `formatVersion` + `minReaderVersion`, bảng lịch sử, fixture test |

## 2. Phương án container

| | A. ZIP64, chỉ phương thức STORE (không nén), hồ sơ con có ràng buộc | B. tar (pax) | C. Định dạng riêng hoàn toàn | D. Thư mục gói (macOS package / `.bundle`) |
|---|---|---|---|---|
| Một file, ≥ 50 GB | Có (ZIP64) | Có (pax) | Có | **Không** — là thư mục; AirDrop/Drive/Android xử lý kém |
| Chỉ mục để kiểm tra nhanh | Central directory ở cuối + manifest | Không có chỉ mục → quét header toàn file | Tự thiết kế | — |
| Ghi luồng 1 lượt | Có | Có | Có | — |
| Công cụ gỡ lỗi/cứu dữ liệu | 7-Zip, `unzip -l`, Python `zipfile` mở được (đổi đuôi) | `tar` | Phải tự viết | Finder |
| Quen thuộc với hệ sinh thái | Như APK, EPUB, OOXML | | | |
| Rủi ro | HĐH coi `.zip` là "nén" (tự giải nén trên Files/Mail) → **phải dùng đuôi riêng** | Không có chỉ mục; đọc ngẫu nhiên chậm | Tốn công, không có công cụ | |

### Quyết định
**A — container ZIP64, mọi mục dùng phương thức 0 (STORE), đuôi riêng `.acpkg`.** Engine tự viết bộ đọc/ghi tối thiểu cho đúng hồ sơ con này (không dùng minizip/libzip) vì cần: căn lề dữ liệu 4 KiB, ghi đè header sau khi ghi xong mục, cho libavformat ghi thẳng vào một mục (mục 6.3), và bộ đọc phòng thủ (không tin tên mục). CRC-32 (bắt buộc theo ZIP) tính bằng `crc32` tăng tốc phần cứng của **zlib-ng** (Zlib license — ghi `third-party.md`).

- **Đuôi file:** `.acpkg` (cùng họ với `.acproj`). Tên mặc định `<tên dự án>_<yyyyMMdd-HHmm>.acpkg`, ký tự cấm trên bất kỳ nền tảng nào (`<>:"/\|?*`, ký tự điều khiển, dấu chấm/khoảng trắng cuối, tên dành riêng Windows `CON`, `NUL`…) → `_`; chuẩn hoá NFC; cắt ≤ 200 byte UTF-8.
- **Định danh loại file:** UTI `<bundle-id>.package` (ví dụ `vn.<team>.autocut.package` — DevOps chốt theo bundle id), **conforms to `public.data` + `public.content`, KHÔNG conforms `public.zip-archive`** (tránh Files/Mail tự giải nén hoặc xem trước như ZIP). MIME nội bộ `application/vnd.autocut.package`; trên Android dùng `application/octet-stream` khi tạo tài liệu SAF (MIME riêng không được hệ thống biết).

## 3. Cấu trúc bên trong (formatVersion 1)

```
<tên>.acpkg   (ZIP64, mọi mục STORE, cờ UTF-8 bit 11, tên mục chỉ ASCII)
  autocut-package                  Mục 0 — "magic": nội dung đúng 16 byte "autocut.package\n"
  header.json                      Mục 1 — thông tin tóm tắt ghi TRƯỚC media (đọc được cả khi file bị cắt cụt / luồng không seek được)
  project/project.acproj           Tài liệu dự án (locator media đã viết lại thành "pkg:media/…")
  project/summary.json
  project/thumbnail.jpg
  project/thumbnails/…             Thiết kế thumbnail F-066 của dự án + ảnh dùng trong đó
  resources/sounds/<xxh3>.<ext>    Âm thay thế tự import (F-051 4a) đang được dùng
  resources/creators/<id>.json     Hồ sơ/preset creator liên quan (F-051 4c, F-064, F-036 §14, mẫu F-066)
  resources/fonts/<xxh3>.<ext>     Font tự import mà dự án dùng (Should)
  stems/<fingerprint>/<model>/<range>.flac   (tuỳ chọn) kết quả tách nguồn cho vùng "Chỉ giọng" (F-073 mục 10)
  media/<mediaId>/source.<ext>     Loại "Đầy đủ": bản gốc nguyên vẹn
  media/<mediaId>/seg-000.<ext>    Loại "Chỉ đoạn được dùng": mỗi khoảng đã gộp một file
  media/<mediaId>/seg-001.<ext>
  manifest.json                    Mục CUỐI — danh sách đầy đủ + kích thước + offset + mã băm từng mục
  [ZIP64 central directory][ZIP64 EOCD][ZIP64 EOCD locator][EOCD]
```

Quy tắc:
1. **Tên mục là định danh nội bộ ASCII** (`media/m_01/source.mkv`), **không** dùng tên file gốc → không lỗi với tiếng Việt/emoji/khoảng trắng, không trùng khi hai file cùng tên ở hai thư mục (F-073 quy tắc). Tên gốc (UTF-8, NFC) nằm trong `manifest.json`.
2. **Thứ tự:** dữ liệu nhỏ (dự án, tài nguyên) trước, media sau, `manifest.json` cuối. Gói bị cắt cụt vẫn thường còn nguyên phần dự án → báo đúng "media nào hỏng".
3. **Căn lề 4096 byte** cho dữ liệu của mọi mục media/stem (đệm bằng extra field `0xD935` như zipalign của Android). Chi phí ≤ 4 KiB/mục; cho phép sau này đọc media trực tiếp trong gói bằng `mmap`/`pread` (mục 11) và I/O không đệm trên Windows.
4. **Không nén mục nào** ở formatVersion 1 (JSON dự án nhỏ so với media). Bộ đọc v1 từ chối phương thức khác 0 → `AC_ERR_CORRUPT_FILE`. Nếu sau này cần nén JSON → tăng `formatVersion`/`minReaderVersion`.
5. **Header cục bộ chứa kích thước + CRC thật** (không dùng data descriptor bit 3): engine ghi header tạm, ghi dữ liệu, rồi **ghi đè** header (một `pwrite` ~80 byte) khi biết kích thước/CRC. Nhờ vậy bộ đọc **tuần tự** (không seek) vẫn biết ranh giới mỗi mục — điều mà ZIP STORE + data descriptor không đảm bảo.
6. Mục media luôn có extra ZIP64 (kích thước có thể > 4 GiB); central directory/EOCD dùng ZIP64 khi offset > 4 GiB.

### 3.1 `header.json` (ghi đầu, ước tính)

```json
{
  "format": "autocut.package",
  "formatVersion": 1,
  "minReaderVersion": 1,
  "kind": "full",
  "partialMedia": false,
  "createdAt": "2026-12-05T10:30:00+07:00",
  "writer": { "app": "0.3.0", "engine": "0.3.0", "platform": "windows" },
  "project": { "id": "p_6c1e…", "lineageId": "l_91ab…", "name": "Talkshow 01-12", "formatVersion": 1 },
  "counts": { "media": 3, "clips": 42, "missingMedia": 0 },
  "estimate": { "packageBytes": 10737418240, "requiredBytesAfterImport": 10737418240 },
  "features": ["f063", "f051", "f071"]
}
```
`estimate.*` chỉ là ước tính lúc bắt đầu ghi (loại "Chỉ đoạn được dùng" chưa biết kích thước thật) — giá trị đúng ở `manifest.json`.

### 3.2 `manifest.json` (ghi cuối, nguồn sự thật)

```json
{
  "format": "autocut.package.manifest",
  "formatVersion": 1,
  "minReaderVersion": 1,
  "kind": "used_ranges",
  "partialMedia": true,
  "hash": "xxh3-128",
  "entries": [
    { "name": "project/project.acproj", "role": "project", "required": true,
      "offset": 4096, "size": 183220, "xxh3": "5f1c…", "crc32": "8a1b2c3d" },
    { "name": "media/m_01/seg-000.mp4", "role": "media", "required": true, "mediaId": "m_01",
      "offset": 1048576, "size": 734003200, "xxh3": "a0b1…", "crc32": "…" }
  ],
  "media": [
    { "id": "m_01", "originalName": "Live 01-12 phần 1.mp4", "originalFingerprint": "xxh3:9f2c…",
      "originalBytes": 8589934592, "originalDurationFl": 7620480000000,
      "storage": "segments",
      "segments": [
        { "entry": "media/m_01/seg-000.mp4", "srcStartFl": 1234567890, "srcEndFl": 98765432100,
          "timeBase": { "num": 1, "den": 90000 }, "srcStartTs": 157500, "copyMode": "stream_copy" }
      ] },
    { "id": "m_02", "originalName": "nhạc nền.m4a", "storage": "whole", "entry": "media/m_02/source.m4a" }
  ],
  "missingMedia": [ { "id": "m_03", "originalName": "cam2.mov", "clipCount": 2 } ],
  "excluded": ["asr_cache", "voice_profiles", "app_wordlist", "banned_music", "app_settings", "derived_cache", "ai_models"]
}
```

- **Mã toàn vẹn từng phần:** mỗi mục có **XXH3-128** (nguồn sự thật, cũng dùng làm khoá khử trùng media khi nhập) và **CRC-32** (bắt buộc theo ZIP, công cụ ngoài kiểm được). Cả hai tính **trong lúc chép** trên cùng bộ đệm → không đọc lại file. Tốc độ tham khảo: XXH3 > 20 GB/s/nhân, CRC-32 zlib-ng (PCLMUL / ARMv8 CRC) > 10 GB/s — đều nhanh hơn SSD (cần xác nhận ở S6). SHA-256 bị loại: không có nhu cầu chống giả mạo (gói không ký, không mã hoá — Q-F073-4) mà chậm hơn nhiều trên mobile.
- Bản thân `manifest.json` được bảo vệ bằng CRC-32 trong central directory; `header.json` và manifest có cùng `formatVersion`, lệch nhau → coi là hỏng.

## 4. Phiên bản định dạng

| formatVersion | App | Thay đổi | minReaderVersion |
|---|---|---|---|
| 1 | MVP (M3) | Bản đầu: ZIP64 STORE, `header.json` + `manifest.json`, loại `full` / `used_ranges`, XXH3-128 + CRC-32 | 1 |

- Gói ghi **cả hai** số: `formatVersion` của gói và `project.formatVersion` của F-001.
- Nhập: `minReaderVersion` (gói) > bản hỗ trợ **hoặc** `project.minReaderVersion` > bản hỗ trợ → `AC_ERR_VERSION_TOO_NEW` (kèm `writer.app` để FE hiện "cần cập nhật app"). Gói cũ hơn → nhập rồi migrate dự án như F-001 (overview §5.4); file gói không bị sửa.
- Mục có `"required": false` mà bộ đọc không biết `role` → bỏ qua (vd. dữ liệu tối ưu thêm ở bản sau). `"required": true` không biết → `AC_ERR_VERSION_TOO_NEW`.
- **Cùng formatVersion nhưng dự án chứa loại dữ liệu chưa biết** (F-073 trường hợp biên): theo F-001/overview §5.4 — trường không biết được **giữ nguyên khi ghi lại** (round-trip); chỉ chặn khi `minReaderVersion` yêu cầu. Xuất lại gói → giữ nguyên các trường đó.
- Test bắt buộc: `engine/tests/fixtures/packages/v1/…` (gói nhỏ vài MB, gồm loại `full`, `used_ranges`, gói cắt cụt, gói hỏng một media, gói `formatVersion` 99) — mọi bản sau phải đọc được fixture của mọi formatVersion cũ.

## 5. Đọc/ghi luồng cho gói lớn (≥ 50 GB)

### 5.1 Ghi (xuất)
- **Đầu ra phải seek được** (`pwrite`) để ghi đè header cục bộ — đúng với file trên ổ máy tính, container iOS, file SAF của bộ nhớ trong/thẻ nhớ Android. Đầu ra không seek được (một số nhà cung cấp đám mây qua SAF) → engine trả `AC_ERR_UNSUPPORTED_ON_DEVICE` `"output_not_seekable"` khi kiểm tra; FE gợi ý lưu vào bộ nhớ máy rồi chia sẻ.
- Chép bằng **2–3 bộ đệm 8 MiB** luân phiên (đọc nguồn ↔ băm ↔ ghi đích song song); bộ nhớ cố định ~24 MiB bất kể kích thước gói.
- Windows: `FILE_FLAG_SEQUENTIAL_SCAN` cho đọc; thử `FILE_FLAG_NO_BUFFERING` + căn lề 4 KiB cho ghi (tránh đẩy cache hệ thống, so ở S6). macOS/iOS: `F_NOCACHE` cho file lớn. Android/Linux: `posix_fadvise(SEQUENTIAL|DONTNEED)`.
- Ghi vào `<tên>.acpkg.part` cùng thư mục đích → `fsync` → đọc lại central directory + manifest (kiểm cấu trúc) → đổi tên thành `<tên>.acpkg`. Trùng tên → engine tự thêm ` (2)`, ` (3)`… (tuỳ chọn `uniqueName`) **nguyên tử** (tạo file bằng `O_EXCL` / `CREATE_NEW`), trả đường dẫn cuối trong kết quả.
- **Không đọc lại toàn bộ gói để kiểm** mặc định: mã băm được tính trên chính dữ liệu đã ghi, đọc lại 50 GB sẽ vượt chỉ tiêu 1,5×. Tuỳ chọn `"verify":"full"` (đọc lại và so băm) = **"Kiểm kỹ"** trong UI, cho Tester/khi người dùng muốn. **Đã chốt 2026-12-07** (mục 0).
- Huỷ: kiểm token sau mỗi khối 8 MiB / mỗi gói tin khi remux → dừng ≤ 2 s, đóng file, xoá `.part`.
- **Nhật ký dọn dẹp** `app_data/jobs/package-jobs.json`: ghi đường dẫn `.part` trước khi tạo; xoá mục khi xong. Lần khởi động sau, engine xoá các `.part` còn trong nhật ký (app bị kill/tắt máy). Với đích là `fd:` (Android SAF) hoặc thư mục ngoài container iOS, **plugin native** chịu trách nhiệm xoá tài liệu dở (engine chỉ `ftruncate(0)` khi huỷ) — xem mục 9.

### 5.2 Đọc (kiểm tra + nhập)
- **Kiểm tra nhanh (≤ 5 s):** đọc 64 KiB cuối → EOCD/ZIP64 EOCD → central directory → mục `manifest.json` (kiểm CRC) → parse; đọc thêm `header.json` và `project/project.acproj` (để lấy tên, đếm clip, tính dung lượng cần). Chỉ vài MB I/O.
- **Phát hiện cắt cụt/chép thiếu:** không thấy EOCD hoặc offset/kích thước trong central directory vượt cỡ file → "gói bị hỏng hoặc chưa chép xong". Khi đó quét tuần tự header cục bộ từ đầu (có kích thước thật — mục 3 quy tắc 5) để biết mục nào còn nguyên; `header.json` (ở đầu) vẫn cho tên dự án. Dự án nguyên nhưng thiếu media → cho "Nhập phần còn lại" như hỏng media.
- **Đầu vào không seek được** (luồng): đọc tuần tự `autocut-package` → `header.json` → các mục; băm khi chép vào vùng tạm; so với `manifest.json` ở cuối rồi mới hoàn tất. Dung lượng cần lấy từ `header.json.estimate` + 5% dự phòng.
- **Nhập** (mục 7) đọc tuần tự theo offset tăng dần, cùng cơ chế bộ đệm/băm như ghi.
- **Phòng thủ:** không bao giờ dùng tên mục làm đường dẫn ghi (chỉ tra theo manifest → đường dẫn do engine sinh); kiểm `offset + size ≤ cỡ file`, không chồng lấn; giới hạn kích thước JSON (manifest ≤ 64 MiB, project ≤ 256 MiB); fuzz test bộ đọc (libFuzzer trên CI Linux/macOS — DevOps).

## 6. Loại gói "Chỉ đoạn được dùng" (F-073 mục 7b)

> **Mục 6.2–6.5 đã được thay (2026-12-26):** không cắt thành file con, không mã hoá lại. Cách đang chạy ở §14.2.

### 6.1 Tính khoảng cần giữ (hàm thuần, có unit test)
Với mỗi media có thời gian (video/âm thanh):
1. Thu thập mọi khoảng **thời gian nguồn** `[srcIn, srcOut)` của clip trên **mọi track** dùng media đó (đã tính tốc độ F-009 — `srcIn/srcOut` vốn ở miền nguồn).
2. Cộng các tham chiếu khác tới thời gian nguồn của media: thời điểm khung dùng cho thumbnail F-066 nếu thiết kế tham chiếu khung nguồn (± 1 khung); vùng stem được đóng gói. Dữ liệu F-063 tham chiếu ngoài các khoảng này (đề xuất đã bỏ…) **không** kéo theo media — thao tác đó báo "cần media gốc" (F-073 mục 7b).
3. Mở rộng mỗi khoảng **± 2 s** (`paddingFl`, mặc định 2 s), kẹp `[0, duration]`, gộp các khoảng chạm/chồng nhau.

### 6.2 Cắt không mã hoá lại — xử lý keyframe/GOP
Mặc định **stream copy** (`copyMode: "stream_copy"`): giữ nguyên từng gói tin nén → bit-exact, không giảm chất lượng, không tốn GPU.

- **Điểm đầu:** lùi về **điểm truy cập ngẫu nhiên** (RAP: IDR H.264, IRAP IDR/CRA/BLA HEVC — cờ `AV_PKT_FLAG_KEY` của FFmpeg, có kiểm thêm loại NAL) có `pts ≤ rangeStart`. Gói tin "leading" sau RAP theo thứ tự giải mã nhưng có `pts < pts(RAP)` (RASL của HEVC / B-frame mở của GOP mở H.264) tham chiếu GOP trước → **bỏ** (chúng nằm trước `rangeStart` nên không ảnh hưởng).
- **Điểm cuối:** tìm RAP đầu tiên `K` có `pts > rangeEnd`; giữ mọi gói tin trước `K` theo thứ tự giải mã. Nếu luồng có **GOP mở** (phát hiện: sau `K` có gói tin `pts < pts(K)`), giữ thêm `K` và các gói tin leading của nó để mọi khung `≤ rangeEnd` giải mã được.
- **Phần dư:** mỗi khoảng dư tối đa ~1 GOP mỗi đầu — đều nằm ngoài phần đệm 2 s nên vô hại (trim trong phần dư cũng được, xem 6.4). Nguồn tham chiếu: OBS/livestream thường keyint 2 s, video tải từ YouTube (F-062) ~2–5 s, điện thoại ~1 s → phần dư thường < 5% kích thước giữ lại.
- **Âm thanh:** mọi khung là điểm truy cập; cắt tại biên khung. Khung AAC đầu tiên sau điểm cắt có ~21 ms giải mã không chuẩn (thiếu chồng lấp MDCT) — nằm trong phần đệm. MP3 bit reservoir: tương tự. PCM/FLAC: cắt theo khung FLAC/mẫu.
- **Container đầu ra:** MP4/MOV nguồn → **MP4/MOV** (giữ timescale gốc, ma trận xoay, tag `hvc1`); MKV/FLV/WebM/TS → **Matroska** (chứa được mọi codec F-002; dấu thời gian 1 ms như nguồn MKV/FLV). Audio-only: m4a → m4a, mp3 → mp3, wav/flac → flac (lossless, nhỏ hơn wav). Chỉ giữ luồng video + luồng audio dự án dùng (F-002: luồng audio đầu tiên); bỏ phụ đề/data.
- **Ghi thẳng vào gói:** libavformat ghi qua `AVIOContext` tuỳ biến trỏ vào vùng của mục trong file gói (seek được trong phạm vi mục — muxer MP4 cần quay lại ghi `moov`/kích thước `mdat`, Matroska ghi Cues/SeekHead). **Không** tạo file tạm → không cần gấp đôi dung lượng. Không dùng `faststart` (phải ghi lại cả file).
- **Dấu thời gian và lệch 0 khung hình:** giữ nguyên `pts` theo `time_base` của nguồn trong phạm vi container cho phép; manifest ghi cho mỗi đoạn `srcStartTs` (đơn vị `time_base` nguồn) + `timeBase` → ánh xạ đoạn ↔ nguồn **chính xác bằng số nguyên**, không làm tròn qua flick. Test: giải mã khung tại N thời điểm từ nguồn gốc và từ đoạn → so băm khung giải mã phải **giống hệt** (stream copy cho phép so bit-exact).
- **VFR:** giữ nguyên `pts` từng khung → không đổi nhịp.

### 6.3 Khi nào phải mã hoá lại (dự phòng, `copyMode: "reencode"`)
Chỉ cho media không stream copy được: không có RAP định kỳ (intra-refresh, một số app quay màn hình), dấu thời gian hỏng/không đơn điệu, codec không đưa vào container đích được, hoặc khoảng giữa hai RAP > 60 s làm phần dư quá lớn (ngưỡng chỉnh được). Khi đó:
- Video: x264 CRF 16 `slow` (flavor `gpl`) hoặc encoder hệ thống ở bitrate "Cao" ×1,5; **giữ nguyên độ phân giải, fps, dấu thời gian từng khung** (`fps_mode passthrough`); audio: FLAC (lossless). Đáp ứng "không phân biệt bằng mắt/tai" (F-073 7b) — xác nhận bằng VMAF ≥ 95 ở S6.
- Ước tính và kết quả liệt kê media phải mã hoá lại (`reencodeMedia`), vì chậm hơn nhiều.

### 6.4 Dữ liệu dự án khi dùng media một phần
- Clip **giữ nguyên** `srcInFl/srcOutFl` theo **thời gian nguồn gốc**; media giữ `fingerprint`, thời lượng gốc và thêm:
  ```json
  "storage": { "mode": "segments", "segments": [ { "locator": "…/seg-000.mp4", "srcStartFl": …, "srcEndFl": …, "timeBase": {…}, "srcStartTs": … } ] }
  ```
  Bộ giải mã dùng "nguồn phân đoạn" ánh xạ thời gian nguồn → (đoạn, thời gian trong đoạn).
- **Giới hạn trim** = hợp các `[srcStartFl, srcEndFl]` thực có (gồm cả phần dư GOP) thay cho `[0, duration]`; kéo vượt → lệnh trả `AC_ERR_MEDIA_OFFLINE` + `"partial_media_range"` → FE hiện câu của F-073 7b.
- **Relink về gốc** (F-001 mục 6): so `fingerprint` + thời lượng gốc → bỏ `storage.segments`, mọi điểm cắt giữ nguyên (đã ở thời gian nguồn gốc) — lệch 0 khung hình.
- Cache ASR/stem/waveform khoá theo **vân tay gốc + khoảng nguồn** (overview §7) → dùng tiếp được khi quay về máy có media gốc.
- Xuất lại gói từ dự án "media một phần": loại `full` đóng gói các đoạn đang có; loại `used_ranges` cắt tiếp các đoạn theo khoảng đang dùng. Gói vẫn ghi `partialMedia: true`.

### 6.5 Ước tính dung lượng (sai số ≤ 10%)
- Đầy đủ: tổng kích thước file + dự án/tài nguyên + overhead ZIP (~(100 + 4096) byte/mục) → gần như chính xác.
- Chỉ đoạn được dùng: dùng **chỉ mục gói tin** (vị trí byte + kích thước của RAP): MP4/MOV từ bảng mẫu `moov` (không đọc dữ liệu); MKV từ Cues hoặc chỉ mục keyframe cache (`media/<fingerprint>/index.bin`, S1); FLV không chỉ mục → quét header gói tin (đọc tuần tự, đã có ở S1 cho tua). Kích thước đoạn ≈ hiệu offset byte giữa RAP đầu và RAP cuối + overhead container ~1%. Chưa có chỉ mục → task ước tính tự dựng (tiến độ báo qua sự kiện); kết quả kèm `confidence`.

## 7. Nhập gói

1. **Kiểm tra** (`ac_package_inspect_start`, mục 5.2): hợp lệ?, phiên bản, tên, số media, `requiredBytes` = tổng kích thước media **chưa có** trên máy (khử trùng theo XXH3-128) + dữ liệu dự án/tài nguyên; `freeBytes` của volume chứa `app_data`; `fits = freeBytes ≥ requiredBytes + reserveBytes` (FE truyền `reserveBytes` = 1 GB theo đề xuất BA). Dự án cùng `lineageId` đã có → liệt kê để FE báo (F-073 mục 11).
2. **Giải gói vào vùng tạm** `app_data/staging/<uuid>/` (**cùng volume** với dự án/media để bước cuối chỉ là đổi tên): chép từng mục, băm trong lúc chép, so manifest.
3. **Kho media do app quản lý** `app_data/media-store/<xxh3-128>/<tên gốc đã làm sạch>`: định địa chỉ theo nội dung → hai lần nhập cùng media dùng chung một bản (F-073 mục 11 cho phép); không có chỉ mục tham chiếu (mục 14). Desktop cho chọn thư mục kho khác (tuỳ chọn `mediaStoreDir`).
4. **Viết lại dự án:** **luôn** sinh `id` dự án mới (Q-F073-2), giữ `lineageId` để nhận ra "cùng dự án", ghi `importedFrom {packageCreatedAt, writerPlatform, kind}`; locator `pkg:media/…` → đường dẫn trong kho; tên dự án lấy từ tuỳ chọn `name` (FE ghép `<tên> (nhập <dd-MM-yyyy HH:mm>)` khi trùng lineage).
5. **Tài nguyên:** âm thay thế → thư viện âm F-051 (khử trùng theo nội dung); preset creator → **không ghi đè** bản trên máy; dự án giữ **bản nhúng** preset của gói để kết quả giống máy nguồn; kết quả task liệt kê `creatorConflicts` để FE hỏi "thay bằng preset trong gói" / "lưu thành bản riêng" (API hồ sơ creator thuộc F-063 — chưa có, xem `engine-api.md` §13).
6. **Hoàn tất nguyên tử:** chuyển media vào kho → chuyển thư mục dự án vào `projects/` (bước **cuối cùng** — trước bước này danh sách dự án không thấy gì). Huỷ/lỗi/kill app → xoá `staging/<uuid>` (lúc huỷ, hoặc lần khởi động sau) → "không có dự án dở".
7. **Media hỏng:** tuỳ chọn `onDamagedMedia`: `"fail"`, `"import_rest"`, hoặc `"ask"` (mặc định) → task kết thúc với `state:"awaiting_confirmation"` + danh sách media hỏng + số clip bị ảnh hưởng, giữ vùng tạm; FE gọi `ac_package_import_finish(staging_id, accept)` (nhanh — chỉ đổi tên/dọn) → không phải chép lại. Hỏng phần dự án → luôn thất bại `AC_ERR_CORRUPT_FILE`, dọn sạch. Hỏng âm thay thế → dùng "piu" mặc định + cảnh báo.
8. **Xoá dự án đã nhập** (F-073 mục 12): `ac_project_query_owned_media` tính media trong kho **chỉ** dự án này dùng (và dung lượng sẽ giải phóng); `ac_project_delete(..., delete_owned_media)`.
9. **Nhả file gói, gợi ý xoá (Đã chốt 2026-12-07):** trước khi phát `TASK_COMPLETED` engine đóng mọi handle/fd tới gói (bước 7 `ask` cũng vậy — `finish` chỉ dùng `staging`), trả `packageReleased:true` + `packageBytes`. Trên điện thoại FE gợi ý "Xoá file gói" (Designer trình bày); plugin xoá (iOS: bản trong `Documents/Inbox` hoặc URL tại chỗ qua `NSFileCoordinator`; Android: `DocumentsContract.deleteDocument` nếu có quyền, không có thì hướng dẫn người dùng xoá trong app quản lý file). Desktop không gợi ý mặc định.

## 8. Giới hạn hệ thống tệp (FAT32 4 GB) và dung lượng trống

- Engine trả thông tin nơi lưu trong kết quả ước tính (`destination`): `freeBytes`, `fsType`, `maxFileBytes`:
  - Windows: `GetVolumeInformationW` (`FAT32`/`FAT` → `maxFileBytes = 4 294 967 295`; `exFAT`/`NTFS`/`ReFS` → không giới hạn thực tế), `GetDiskFreeSpaceExW`. Ổ mạng: `fsType` có thể là `NTFS` của máy chủ hoặc không rõ.
  - macOS/iOS: `statfs` → `f_fstypename` (`msdos` = FAT, `exfat`, `apfs`, `hfs`, `smbfs`…). iOS: dung lượng trống thực tế nên dùng `volumeAvailableCapacityForImportantUsage` (plugin native đọc, FE ưu tiên giá trị này) vì `statfs` không tính dung lượng HĐH có thể giải phóng.
  - Android: đích SAF thường đi qua FUSE → **không biết** hệ thống tệp thật (USB OTG FAT32 cũng vậy) → `fsType: "unknown"`, `maxFileBytes: null`.
- Nếu `kind` đang chọn có ước tính > `maxFileBytes` → `destination.fileTooLarge[kind] = true` → FE cảnh báo trước khi ghi, gợi ý nơi khác hoặc "Chỉ đoạn được dùng" (F-073 mục 4).
- **Phát hiện lúc chạy** (khi không biết trước): lỗi ghi `EFBIG` / `ERROR_FILE_TOO_LARGE` / tương đương khi vượt 4 GiB → task thất bại **`AC_ERR_FILE_TOO_LARGE`** (mã mới, ABI 0.3), xoá `.part`, kết quả kèm `bytesWritten`. Mã lỗi cụ thể của từng HĐH khi FAT32 đầy giới hạn cần kiểm thực tế ở S6 (có thể HĐH trả "đĩa đầy" — engine phân biệt bằng cách so `bytesWritten` với 4 GiB và dung lượng trống).
- Kiểm dung lượng trước khi ghi: `freeBytes ≥ ước tính × 1,05` (F-073 mục 4). Hết chỗ giữa chừng → `AC_ERR_DISK_FULL`, xoá `.part`.

## 9. Đường đi file theo nền tảng (sandbox)

| Nền tảng | Xuất gói | Nhập gói |
|---|---|---|
| **Windows** | Hộp "Lưu" chọn thư mục bất kỳ (gồm ổ ngoài/ổ mạng) → engine ghi thẳng (đường dẫn dài: API `W` + tiền tố `\\?\`) | Hộp "Mở", kéo thả vào danh sách dự án, mở file `.acpkg` từ Explorer (đăng ký liên kết đuôi file — DevOps, bộ cài) |
| **macOS** | `NSSavePanel` → ghi thẳng. Nếu app bật App Sandbox: entitlement `com.apple.security.files.user-selected.read-write` (đủ cho file người dùng chọn/kéo thả); ghi nhớ thư mục media gốc cần `com.apple.security.files.bookmarks.app-scope` | `NSOpenPanel`, kéo thả, mở từ Finder (`CFBundleDocumentTypes` + UTI) |
| **iOS** | **Cách 1 (mặc định):** ghi vào `Application Support/Autocut/outbox/` (cùng container, đánh dấu `isExcludedFromBackup`) → hiện **share sheet** (`UIActivityViewController` — AirDrop, Lưu vào Tệp, app khác) hoặc `UIDocumentPickerViewController(forExporting:asCopy:false)` (HĐH **di chuyển** file → không tốn gấp đôi nếu cùng volume); xoá bản ở `outbox/` sau khi chia sẻ xong. **Cách 2:** người dùng chọn **thư mục** (document picker chọn folder, URL security-scoped, `NSFileCoordinator`) → engine ghi thẳng (ví dụ ổ USB-C gắn iPhone 15 Pro Max — có thể là FAT32/exFAT, mục 8). Thư mục `Documents/` hiện trong app Tệp (`UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace` = YES) để người dùng lấy gói trực tiếp | Document picker `forOpeningContentTypes: [UTType acpkg]`, `asCopy: false` → đọc **tại chỗ** (security-scoped, không sao chép); "Mở bằng"/share/AirDrop tới app → `scene(_:openURLContexts:)`; với `LSSupportsOpeningDocumentsInPlace` nhận URL tại chỗ, nếu HĐH đã chép vào `Documents/Inbox` thì xoá bản đó sau khi nhập xong (hỏi người dùng). File trên iCloud chưa tải: `NSFileCoordinator` tải về trước (không có tiến độ chính xác — FE hiện "đang tải từ iCloud") |
| **Android** | SAF `ACTION_CREATE_DOCUMENT` (MIME `application/octet-stream`, tên `.acpkg`) → plugin mở `ParcelFileDescriptor` chế độ `"rw"` → truyền `fd:<n>` cho engine (engine `dup`, kiểm seek được). Đặt tên tạm khi tạo (`<tên>.acpkg.part`), xong thì `DocumentsContract.renameDocument`; huỷ/lỗi → `DocumentsContract.deleteDocument` (plugin). Chia sẻ: `ACTION_SEND` với `FileProvider` URI. Tác vụ dài: **foreground service** (`dataSync`) để không bị dừng khi ra nền | SAF `ACTION_OPEN_DOCUMENT` → `fd:` (seek được với bộ nhớ trong/thẻ nhớ; nhà cung cấp đám mây thường tải về cache rồi trả fd seek được — không được thì engine đọc tuần tự, mục 5.2). Intent filter `VIEW`/`SEND` cho `application/octet-stream` + đuôi `.acpkg` (không ổn định giữa các app quản lý file — Should theo F-073 mục 5) |

**Chạy nền trên mobile** (F-073 mục 3): tác vụ gói chỉ là I/O (không GPU) nên **không** bị `ac_engine_set_app_state(BACKGROUND)` tạm dừng.
- Android: foreground service giữ tác vụ chạy tiếp.
- iOS: plugin gọi `beginBackgroundTask` (thường chỉ ~30 s); ~~trên iOS 26+ dùng `BGContinuedProcessingTask`~~ — **2026-12-05: không dùng** (chủ dự án bỏ xuất chạy ngầm trên iPhone, ADR-011; tác vụ gói theo cùng hành vi: tạm dừng/báo gián đoạn khi vào nền). Nếu sau này cần, khảo sát `BGContinuedProcessingTask` ở ADR-011 §2 vẫn dùng được (tác vụ gói chỉ I/O, không vướng GPU nền). Bị HĐH treo/kill → lần mở sau dọn `.part`/`staging` (mục 5.1, 7) và FE báo "bị gián đoạn" — thoả "hoặc tiếp tục, hoặc báo bị gián đoạn và xoá file dở".
- Những thứ trên là **khoá Info.plist/Manifest**, không phải capability cần tài khoản trả phí — trừ ghi chú App Groups/iCloud ở `spikes.md` §"Tài khoản Apple miễn phí" (gói **không** cần App Groups/iCloud).

## 10. Nội dung loại trừ (NFR-06, F-073 mục 2)
Engine **không** đóng gói: cache ASR mức ứng dụng, dữ liệu tự học/mẫu phát âm (F-065), hồ sơ giọng (F-060), danh sách từ cấm mức ứng dụng (F-052), danh sách nhạc cấm + nhật ký (F-058), cài đặt mức ứng dụng, waveform/thumbnail/proxy/chỉ mục (tạo lại được), mô hình AI. Danh sách này nằm trong `manifest.excluded` để Tester kiểm. Stem chỉ đóng gói khi `includeStems: true` và chỉ cho đoạn có vùng "Chỉ giọng" (F-073 mục 10, Should).

## 11. Hệ quả

**Tốt**
- Một lượt đọc + một lượt ghi, băm trong lúc chép, bộ nhớ cố định → đạt mục tiêu ≤ 1,5× thời gian chép HĐH là khả thi (chờ đo S6).
- Mở được bằng công cụ ZIP phổ biến (đổi đuôi) để gỡ lỗi/cứu media.
- "Chỉ đoạn được dùng" bằng stream copy: nhanh (I/O thuần), không giảm chất lượng, lệch 0 khung hình kiểm được bằng so băm khung.
- Căn lề 4 KiB mở đường cho tối ưu sau này: **nhập không giải gói** (dự án đọc media trực tiếp trong `.acpkg` đã chuyển vào kho bằng đổi tên — tiết kiệm gấp đôi dung lượng trên điện thoại). Không làm ở MVP.

**Chưa tốt / rủi ro**
- Nhập cần **gấp đôi dung lượng tạm thời** (gói + bản giải) trừ khi người dùng xoá gói sau khi nhập; trên điện thoại 20 GB gói cần ~40 GB trống. FE gợi ý xoá gói sau khi nhập thành công trên điện thoại (**Đã chốt 2026-12-07**, mục 7 bước 9). Tối ưu "nhập không giải gói" ở trên giải quyết triệt để — đề xuất v2.
- Không đọc lại toàn bộ để kiểm sau khi ghi (mặc định, **Đã chốt 2026-12-07**; muốn chắc thì bật "Kiểm kỹ") → lỗi phần cứng đĩa đích lúc ghi không bị phát hiện ở máy nguồn (sẽ bị phát hiện khi nhập nhờ băm).
- Stream copy phụ thuộc chất lượng chỉ mục/dấu thời gian của nguồn (FLV livestream, VFR) → cần bộ file mẫu S1 cho S6.
- Ghi thêm một bộ ZIP tự viết → cần fuzz test và fixture.

## 12. Spike S6 — Gói dự án (đề xuất, ~5–6 ngày công, làm được từ M2)
Đo trên MacBook M1, i5-1135G7, iPhone 15 Pro Max (Exynos 990 phụ): (1) xuất/nhập gói 10 GB (desktop) / 5 GB (mobile) so với thời gian chép file của HĐH; (2) băm XXH3 + CRC-32 có làm chậm không; (3) `NO_BUFFERING`/`F_NOCACHE` có lợi không; (4) stream copy 15 khoảng từ MKV 4 giờ OBS, FLV 2 giờ, MP4 F-062, MOV iPhone HEVC quay dọc → so băm khung tại 200 thời điểm (phải 0 khác biệt), sai số ước tính ≤ 10%, tỉ lệ kích thước so với Đầy đủ (mục tiêu ≤ 20%); (5) gói 50 GB trên exFAT/NTFS và cảnh báo FAT32 trên USB thật (Windows, macOS, iPhone USB-C, Android OTG); (6) iOS: share sheet/AirDrop gói 5 GB, document picker di chuyển, ra nền giữa chừng; (7) mở gói bằng 7-Zip đổi đuôi `.zip`.

## 13. Câu hỏi cho PM — đã trả lời
1. ~~Chấp nhận **không đọc lại toàn bộ gói để kiểm** sau khi xuất?~~ → **Đã chốt 2026-12-07:** có; tuỳ chọn "Kiểm kỹ" (`verify:"full"`).
2. ~~Trên điện thoại có **đề xuất xoá file gói** sau khi nhập?~~ → **Đã chốt 2026-12-07:** có, FE lo UI; engine nhả file và trả `packageReleased`/`packageBytes`.
3. ~~Đuôi `.acpkg` và tên loại "Gói dự án Autocut"?~~ → **Đã chốt 2026-12-07:** `.acpkg`.

## 14. Thay đổi khi cài đặt loại "Đầy đủ" (2026-12-26)

Hành vi chính thức: `engine-api.md` §13.

1. **Bỏ `refs.json`.** Chỉ mục riêng có thể lệch với dự án thật (khôi phục `.prev`, chép tay thư mục dự án, bị tắt giữa chừng) và lệch thì mất media. Thay vào đó, lúc cần xoá engine đọc mọi dự án (kể cả `.tmp`, `.prev`) và gom mọi băm có dạng đường dẫn kho; có một dự án không đọc được thì không xoá media nào.
2. **Một khoá chung** `<app_data>/jobs/package.lock` cho các bước ngắn: chọn media dùng lại, chuyển vào kho, xoá media, nhân bản dự án. Vùng tạm ghi trước (`state.json`) các băm nó cần, nên xoá dự án trong lúc đang nhập không lấy mất media đó. Việc chép media không giữ khoá.
3. **Khoá sống:** mỗi vùng tạm và mỗi `.part` có khoá do tiến trình giữ. Lần dọn sau chỉ xoá cái không còn ai giữ, và chỉ `.part` có trong nhật ký.
4. **"Kiểm kỹ":** đọc lại khi file còn là `.part`, bỏ bộ đệm của hệ điều hành trước khi đọc để thật sự đọc từ đĩa. Huỷ lúc này giữ gói; sai lệch thì giữ file với tên `_HONG` để xem lại, không xoá. Trên macOS/iOS việc bỏ bộ đệm chưa được kiểm trên máy thật.
5. **Locator trong gói:** `{"relative":null,"absolute":"pkg:media/<id>/source.<đuôi>","platformRef":null,"name":"<tên gốc>"}`; media thiếu chỉ còn tên file. Đường dẫn trên máy nguồn (cả `probe.locator` và đường dẫn font) không vào gói.
6. **Locator sau khi nhập** có cả đường tương đối tới kho và đường tuyệt đối: thư mục dữ liệu app trên iOS đổi chỗ sau khi cập nhật vẫn tìm được media.
7. `projectsDir`, kho và vùng tạm phải cùng ổ đĩa; kiểm ngay lúc bắt đầu nhập.
8. **Chưa làm:** `fd:`, stem, chọn thư mục kho, bộ fixture gói `v1` (test hiện tự dựng gói).

**Số đo** (Windows 11, SSD của máy phát triển, bản release, một tệp media 600 MB, trung vị 5 vòng xen kẽ, máy đang chạy việc khác):

| Việc | Thời gian | So với chép tệp |
|---|---|---|
| Chép tệp + đẩy xuống đĩa | 1,13 s | 1,00 |
| Xuất | 1,22 s | 1,08 |
| Xuất + "Kiểm kỹ" | 1,72 s | 1,51 |
| Kiểm tra gói | 0,02 s | |
| Nhập | 0,92 s | 0,81 |
| Nhập lại, media có sẵn trong kho | 0,05 s | |
| Huỷ xuất | 0,05 s | |

Bộ nhớ của cả tiến trình test cao nhất 21 MB, với tệp 600 MB cũng như 1,9 GB. **Tệp 1,9 GB chưa kết luận được** (3 lần đo): xuất 12–40 s, nhập 50–80 s, trong khi chính phép chép thường dao động 3–79 s (ổ đầy khoảng 94%, tụt tốc độ khi ghi liên tục nhiều GB). Cần đo lại trên ổ còn trống nhiều trước khi coi chỉ tiêu 1,5× là đạt. Đo lại: `AUTOCUT_PACKAGE_BENCH=<MB>,<số vòng>` với test `ProjectPackage.BenchSpeed`.

### 14.2 Loại "Chỉ đoạn được dùng" (2026-12-26, ABI 0.13)

Thay §6.2–6.5. Mã: `engine/src/media/partial_file.*` (định dạng), `partial_plan.*` (chọn byte), `engine/src/model/source_ranges.*` (giới hạn của clip).

**Ý chính.** Giữ đúng các byte cần thiết của file gốc, ở đúng vị trí cũ. Engine đọc tệp đó như file gốc có lỗ trống, nên chỉ mục, dấu thời gian, edit list, hướng xoay đều là của file gốc: không lệch khung, không giảm chất lượng, không cần ghép đoạn.

**Tệp `<tên gốc>.acpart`** (số nguyên little endian):

| Phần | Byte | Nội dung |
|---|---|---|
| Mã nhận dạng | 8 | `ACPART\r\n` |
| Phiên bản, cỡ phần đầu | 4 + 4 | Phiên bản 1; bản mới hơn → `AC_ERR_VERSION_TOO_NEW` |
| Cỡ file gốc, thời lượng | 8 + 8 | Thời lượng tính bằng flick |
| Số đoạn, số khoảng | 4 + 4 | Tối đa 2^20 đoạn, 2^16 khoảng |
| Đuôi file gốc, vân tay gốc | 8 + 40 | ASCII, đệm 0 |
| Bảng đoạn | 16 × n | `{vị trí trong file gốc, độ dài}` |
| Bảng khoảng có sẵn | 16 × n | `{đầu, cuối}` tính bằng flick |
| Băm | 16 | XXH3-128 của mọi thứ phía trên |
| Dữ liệu | | Các đoạn nối liền |

Mọi giá trị trong bảng được kiểm (tràn số, thứ tự, chồng nhau, tổng độ dài đúng bằng cỡ tệp). Băm chỉ phát hiện hỏng, không phải chữ ký.

**Chọn byte.**
1. Mọi byte FFmpeg đọc lúc mở file gốc đều được giữ, nên mở tệp một phần cho ra đúng kết quả của file gốc.
2. MP4/MOV: hình từ điểm bộ giải mã thật sự nhảy tới (hỏi thẳng demuxer), lùi thêm một GOP khi GOP mở; tiếng lùi 0,5 s để bộ giải mã chạy đà. Bản ghi hở tiếng thì giữ thêm phần sau, vì bộ đọc tiếng phát các gói nối tiếp nhau.
3. MKV: cả cụm giữa hai Cues, cộng 1 s phía sau. Thoáng hơn MP4 nên gói to hơn.
4. WAV: tính thẳng theo thời gian.
5. Lỗ trống dưới 256 KB được giữ luôn: FFmpeg đọc xuyên qua khoảng nhỏ thay vì nhảy.
6. Luôn giữ luồng hình tốt nhất và luồng tiếng tốt nhất của file, kể cả khi dự án chỉ dùng một trong hai; các luồng khác bỏ.

**Đọc.** Đọc vào lỗ trống = hết dữ liệu; gói tin bị lỗ trống cắt ngang thì bỏ. Bộ đọc tiếng trả im lặng ngoài khoảng có sẵn và nhảy tới khoảng kế. Khoá bộ đệm (sóng âm, thumbnail) của tệp một phần khác khoá của file gốc, dù cùng vân tay. Riêng lời nhận dạng dùng chung, vì vị trí theo giờ gốc.

**Khác với kế hoạch ban đầu.** Tua trong MKV và FLV nay luôn theo chỉ mục của luồng hình, cả với file đủ: trước đây tua theo luồng tiếng có thể phải đọc từ đầu file.

**Giới hạn.** MKV có tiếng bị hở hơn 1 s trong một khoảng: vài giây tiếng cuối khoảng có thể im lặng (bộ đọc với file gốc phát sớm tiếng sau chỗ hở). MKV có hai Cues cách nhau quá 20 s được coi là không có chỉ mục.

**Số đo** (Windows 11, bản release, bản ghi tổng hợp 3 giờ 720p khoảng 1,3 Mbps dài 1,8 GB, 15 clip × 2 phút, 3 vòng, máy đang chạy việc khác):

| | MP4 | MKV |
|---|---|---|
| Gói "Chỉ đoạn được dùng" so với "Đầy đủ" | 323 MB / 1.796 MB = 18,0% | 318 MB / 1.791 MB = 17,8% |
| Ước tính lệch so với gói thật | < 0,01% | < 0,01% |
| Ước tính | 0,4–0,7 s | 0,03–0,08 s |
| Xuất "Chỉ đoạn được dùng" | 1,4 / 12,9 / 11,2 s | 19,2 / 1,3 / 1,3 s |
| Xuất "Đầy đủ" | 13,5 / 21,3 / 30,3 s | 7,4 / 10,7 / 11,4 s |

Thời gian xuất dao động mạnh vì ổ thử gần đầy. Trung vị của loại mới nhanh hơn "Đầy đủ" ở cả hai định dạng, nhưng một vòng MKV chậm hơn (19,2 so với 7,4 s). Bộ nhớ cả tiến trình cao nhất 126 MB (MP4) và 61 MB (MKV): việc chép dùng bộ đệm cố định, còn chỉ mục MP4 do FFmpeg nạp hết vào bộ nhớ nên tăng theo số khung hình, không theo cỡ file. Đo lại: `AUTOCUT_USED_BENCH=<file>|<số vòng>` với test `UsedRanges.BenchLongRecording`.
