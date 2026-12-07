# Test case — F-052 Danh sách từ cấm
Đặc tả: `docs/01-requirements/features/F-052-danh-sach-tu-cam.md` (Ready) · Mốc: M3 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Bảng mặc định 27 mục + bảng S/T/A trong đặc tả mục 3 là **dữ liệu kiểm thử chính thức**. Quy tắc khớp (mục 4, 8) là hàm thuần → đề xuất kiểm tự động bằng ctest dạng bảng (văn bản vào → chỗ khớp + trạng thái chọn sẵn/cần xem), file `engine/tests/unit/banned_words_match_test.cpp` (Tester viết khi có code).

### A. Quản lý mục
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-052-01 | P1 | AC 1 | Xoá mục "cứt" khỏi mặc định | Thêm "cứt"; quét F-053 clip có "cứt" | Mục hiện; lần quét kế tiếp bắt được. |
| TC-F-052-02 | P1 | AC 1 | — | Sửa nội dung, biến thể, cờ, từ báo nghĩa đen, điều kiện, khớp không dấu; khởi động lại app | Lưu ngay; còn sau khởi động lại. |
| TC-F-052-03 | P1 | AC 1 | — | Tắt mục "đụ"; quét clip có "đụ" | Không bắt; mục vẫn trong danh sách. |
| TC-F-052-04 | P1 | AC 1 | — | Xoá mục; bấm "hoàn tác" trong 5 s; xoá lại, chờ > 5 s | Hoàn tác được trong ≥ 5 s; không nằm trong undo của dự án (Ctrl+Z trong dự án không khôi phục). |
| TC-F-052-05 | P1 | AC 1 | — | Thêm "CỨT", "cứt " (khoảng trắng thừa), "địt  mẹ" (2 khoảng trắng), "cứt" dạng NFD | Báo trùng, không tạo mục. |
| TC-F-052-06 | P2 | AC 1 | Mục "đeo" (thường) và biến thể có điều kiện "đeo" của "đéo" | Thêm mục "đeo" với điều kiện khác | Không bị coi là trùng. |
| TC-F-052-07 | P1 | AC 2 | — | Thêm: 5 âm tiết; 6 âm tiết; 50 ký tự; 51 ký tự; "đm!"; "f*ck"; rỗng; số "123" | 5 âm tiết/50 ký tự/"123" nhận; 6 âm tiết, 51, ký tự đặc biệt, rỗng: lỗi cụ thể, không lưu. |
| TC-F-052-08 | P2 | AC 2 | Script 500 mục × 10 biến thể; bảng từ theo sau 50/51 từ; từ 2 âm tiết trong bảng | Thêm | 500 mục, 10 biến thể được; 51 từ và từ 2 âm tiết bị từ chối. |
| TC-F-052-09 | P1 | AC 3 | App mới cài | So danh sách với bảng 27 mục, bảng S (20), T (21), A (22), cụm gợi ý | Đúng **toàn bộ**: nội dung, biến thể, cờ, quy tắc ngữ cảnh, nguồn = "mặc định"; "mình" không có trong bảng A; "mày", "tao" đứng riêng không có. |
| TC-F-052-10 | P1 | AC 3 | Đã sửa danh sách (xoá 3 mục mặc định, thêm 2 mục) | Khôi phục mặc định → huỷ; → "thêm lại mục còn thiếu"; lặp → "thay toàn bộ" | Huỷ không đổi; thêm lại: 27 mục mặc định + 2 mục tự thêm; thay toàn bộ: đúng bộ mặc định gồm S/T/A và cụm gợi ý. |
| TC-F-052-11 | P2 | AC 3 | Đã sửa danh sách | Cài bản app có bộ mặc định mới | Danh sách người dùng không bị ghi đè. |

### B. Quy tắc khớp (ctest dạng bảng + kiểm trong app qua F-053)
| Mã | Ưu tiên | Nguồn | Văn bản nhận dạng | Kỳ vọng |
|---|---|---|---|---|
| TC-F-052-12 | P1 | AC 4 | "mát", "máy", "mà", "ma", "mả" (danh sách mặc định) | Không khớp mục "má". |
| TC-F-052-13 | P1 | AC 4 | "MẸ NÓ", "mẹ, nó", "Mẹ." | Khớp (không phân biệt hoa thường, bỏ dấu câu dính từ). |
| TC-F-052-14 | P1 | AC 4 | Mục "dit" bật khớp không dấu; văn bản "địt", "dít", "dịt" | Khớp cả ba; khi bật có cảnh báo tăng bắt nhầm. |
| TC-F-052-15 | P2 | AC 4 | Thêm "dit me" chưa bật khớp không dấu | App gợi ý thêm dạng có dấu hoặc bật khớp không dấu. |
| TC-F-052-16 | P1 | AC 4 | "địt mẹ mày" | **1** chỗ khớp (mục 1), không 3 chỗ chồng. |
| TC-F-052-17 | P1 | AC 4 | "mẹ mày" / "mẹ mình" (clip thường) | "mẹ mày" chọn sẵn; "mẹ mình" cần xem. |
| TC-F-052-18 | P1 | AC 4, 8 | "cái đeo gì"; "mày điếu ngủ"; "đeo tai nghe"; "… đeo" (cuối văn bản) | Khớp "đéo" qua biến thể (cần xem, báo "đeo → đéo"/"điếu → đéo"); "đeo tai nghe" không khớp; cuối văn bản không khớp. |
| TC-F-052-19 | P1 | AC 4 | "mẹ mẹ mẹ"; "đm đm" | Liền khối → F-053 gộp thành 1 vùng liên tục. |
| TC-F-052-20 | P1 | AC 8 | "kinh mẹ", "múc mẹ", "đúng mẹ", "mẹ luôn", "mẹ nó", "mẹ mà", "má nó" | Tất cả chọn sẵn. |
| TC-F-052-21 | P1 | AC 8 | "mẹ ơi", "mẹ anh", "má ơi", "bố mẹ mày", "ý mẹ mày", "bố mẹ tao đi chợ" | Liệt kê, không chọn sẵn, nhãn "cần xem — có thể nghĩa đen", ngữ cảnh 3 từ mỗi bên. |
| TC-F-052-22 | P1 | AC 8 | "kệ con mẹ nó", "vất mẹ đấy đi", "bơm cho mẹ căng", "ông mẹ mình" | Phải xuất hiện trong danh sách (chọn sẵn hoặc cần xem) — không bị ẩn. |
| TC-F-052-23 | P1 | AC 8 | "mẹ mình" trong clip có nhãn "đoạn chửi nhiều" | Chọn sẵn. |
| TC-F-052-24 | P1 | AC 3 | "đái", "ỉa", "chó" | Khớp, trạng thái cần xem (cờ "dễ bắt nhầm"). |
| TC-F-052-25 | P2 | AC 8 | Thêm từ "dì" vào bảng T; văn bản "dì mẹ mày" (trước và sau khi thêm); mục tự thêm "bà nội mày" gắn bảng T | Trước khi thêm: chọn sẵn. Sau khi thêm: "cần xem — có thể nghĩa đen". Gắn bảng T/A cho mục tự thêm hoạt động. |
| TC-F-052-26 | P1 | AC 9 | Văn bản "vãi", "quan tâm" | Không khớp (chỉ có trong cụm gợi ý). |

### C. Nhập/xuất, lưu, nguồn mục, mẫu phát âm, cụm gợi ý
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-052-27 | P1 | AC 5 | Danh sách mặc định + 5 mục tự thêm | Xuất; mở bằng Notepad/TextEdit | UTF-8, mỗi mục 1 dòng, đủ thuộc tính + bảng S/T/A + cụm gợi ý; sửa được bằng tay. |
| TC-F-052-28 | P1 | AC 5 | File xuất từ máy A | Nhập ở máy B: gộp; lặp: thay thế | Gộp thêm mới, bỏ trùng; thay thế đúng; tổng kết số thêm/trùng/dòng lỗi (kèm số dòng). |
| TC-F-052-29 | P1 | AC 5 | File thuần mỗi dòng một từ (10 dòng) | Nhập | 10 mục thuộc tính mặc định. |
| TC-F-052-30 | P1 | AC 5 | File UTF-16 / Windows-1258 / nhị phân | Nhập | Báo lỗi, danh sách không đổi. |
| TC-F-052-31 | P2 | AC 5 | 500 mục | Xuất, nhập; bấm giờ | ≤ 2 s mỗi chiều. |
| TC-F-052-32 | P2 | AC 5 | iOS/Android | Xuất qua chia sẻ; nhập qua trình chọn file | Hoạt động. |
| TC-F-052-33 | P1 | AC 6 | 2 dự án | Sửa danh sách ở dự án 1, quét ở dự án 2; cập nhật app | Dùng chung; không mất khi cập nhật. |
| TC-F-052-34 | P1 | AC 7 | Mục mặc định, mục tự thêm, mục học được (F-065) | Lọc theo nguồn | Đúng nguồn; mục "học được" có chỉ báo. |
| TC-F-052-35 | P2 | AC 7 | Mục có 20 mẫu phát âm; thử thêm mẫu 21 | Xem số mẫu, nghe, xoá 1, xoá tất cả | Đúng; tối đa 20. |
| TC-F-052-36 | P1 | AC 7 / NFR-06 | Mục có 5 mẫu | Xoá mục; chờ hết thời gian hoàn tác; kiểm thư mục dữ liệu app | File mẫu bị xoá hẳn. |
| TC-F-052-37 | P2 | AC 7 | Mục có mẫu | Xuất danh sách | File không chứa mẫu phát âm. |
| TC-F-052-38 | P2 | AC 7 | — | Cố lưu mục chỉ có mẫu, không văn bản | Không cho. |
| TC-F-052-39 | P1 | AC 9 | — | Sửa cụm gợi ý (300/301 ký tự); quét kỹ; quét thường; khôi phục mặc định | 0–300 nhận; quét kỹ dùng cụm mới; quét thường không đổi (so kết quả trước/sau); khôi phục đúng. |
