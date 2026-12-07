# F-068 Gợi ý câu chữ thumbnail từ phụ đề / lời nói
Ưu tiên: Should | Giai đoạn: v2 *(sớm nhất M3 — phụ thuộc F-036)* | Trạng thái: Ready

> **Cập nhật 2026-12-04 (từ skill talkshow của chủ dự án):** chữ thumbnail của chủ dự án là **chủ đề của khoảnh khắc** viết bằng **vài từ, in hoa, 2 dòng** (dòng 1 rất ngắn, dòng 2 dài hơn), ví dụ "LINH VẬT / BAY LÊN BẦU TRỜI", "TỰ THƠM / CÓ BIẾN THÁI KHÔNG?", "MÔN ĐĂNG / HỘ ĐỐI" — **được viết lại**, không trích nguyên văn câu nói. Nguồn chủ đề tốt nhất là **chữ câu hỏi của highlight** chứa khoảnh khắc (F-063 mục 10). Mục 2, 3, 6 cập nhật; app vẫn chỉ đề xuất bằng cách **bỏ bớt từ** (không tự sinh câu mới) — việc tự viết lại cần quyết định của chủ dự án (Q-29).
>
> **Cập nhật 2026-12-05 (chủ dự án chốt Q-29):** app **chỉ trích** câu hỏi/câu nói (và rút gọn bằng cách bỏ bớt từ) để **người dùng tự viết lại** chủ đề. **Không** dùng mô hình ngôn ngữ để tự viết lại/tóm tắt câu (tránh làm app nặng — NFR-10). Việc tự viết lại là **ngoài phạm vi** (mục "Ngoài phạm vi"). Quy tắc an toàn mục 3 trở thành quy tắc bắt buộc, không còn là đề xuất chờ chốt.

> Ghi chú: một phần yêu cầu "tự tạo thumbnail" của chủ dự án (2026-12-04) — *chọn 1 câu hỏi vui*. App đề xuất vài câu hỏi/câu nói ngắn lấy từ lời nói trong video; người dùng chọn, rút gọn, sửa.
> - Phụ thuộc nhận dạng giọng nói/phụ đề **F-036 (M3)** → không thể sớm hơn M3; xếp **v2** vì tiêu chí "câu vui" chờ skill. Nếu skill tới sớm, có thể kéo bản cơ bản (lọc câu hỏi + rút gọn bằng cách bỏ từ) lên M3.
> - Phần **lấy câu, lọc độ dài, rút gọn, xử lý từ cấm** đặc tả và kiểm thử được; phần **xếp hạng "vui"** đánh dấu **[CHỜ SKILL]**.
> - Mọi số liệu là **đề xuất của BA**.

## Bối cảnh
- Chữ trên thumbnail talkshow thường là một câu hỏi gây tò mò hoặc câu nói hài lấy từ chính tập đó, ngắn (vài từ) để đọc được ở cỡ nhỏ. Hiện editor phải nghe lại hoặc đọc phụ đề để tìm.

## Thuật ngữ
- **Văn bản nguồn:** kết quả nhận dạng/phụ đề của F-036 (gồm phụ đề nhập từ SRT hoặc tải kèm từ F-062).
- **Câu ứng viên:** một câu (hoặc vế câu) lấy từ văn bản nguồn, kèm thời điểm, điểm, lý do.
- **Bản rút gọn:** phiên bản ngắn của câu ứng viên cho vừa thumbnail.

## User stories
- Là editor talkshow, tôi muốn app liệt kê vài câu hỏi vui trong tập để chọn làm chữ thumbnail.
- Là editor, tôi muốn câu dài được rút gọn sẵn cho vừa thumbnail, và tôi sửa lại được.
- Là editor, tôi muốn câu có từ tục không lọt lên thumbnail khi tôi không để ý.

## Acceptance criteria (Given/When/Then)
1. **Đầu vào**
   - Given dự án/nguồn đã có văn bản nguồn (F-036), When chọn "gợi ý câu chữ" trong F-066, Then dùng ngay văn bản có sẵn, không nhận dạng lại; danh sách hiện ≤ **5 giây** cho nguồn 60 phút (desktop tham chiếu i5-1135G7).
   - Given chưa có văn bản nguồn, Then hỏi chạy nhận dạng (F-036, theo chỉ tiêu thời gian của F-036) cho phạm vi: phần đang dùng trên timeline (mặc định) / toàn bộ nguồn.
   - Offline trên thiết bị.
2. **Câu ứng viên**
   - Số câu mặc định **8** (chỉnh **3–20**); mỗi câu hiển thị: văn bản gốc, bản rút gọn, thời điểm, lý do (ví dụ "câu hỏi", "có tiếng cười ngay sau"), nút **nghe lại** đoạn đó.
   - Lọc loại câu: **câu hỏi** (mặc định bật) / câu nói thường / tất cả. Nhận biết câu hỏi dựa trên dấu "?" và danh sách dấu hiệu câu hỏi cấu hình được — mặc định dùng chung danh sách của F-063 mục 4 ("anh ơi", "được không", "thế nào", "có nên", "làm sao", "không ạ"…).
   - **Nguồn ưu tiên:** Given dự án là bản talkshow có highlight đã duyệt (F-063), Then chữ câu hỏi của các highlight **trong phần đang làm thumbnail** được xếp đầu danh sách, lý do "câu hỏi của highlight"; câu gắn với khoảnh khắc đang chọn ở F-067 (cùng highlight) đứng đầu.
   - Tên riêng trong câu ứng viên được sửa theo từ điển tên riêng (F-036 mục 14).
   - Câu ứng viên không trùng nhau; các câu cách nhau ≥ **5 giây** (chỉnh được).
3. **Rút gọn**
   - Giới hạn độ dài mặc định (rút từ các ví dụ của chủ dự án): tổng **≤ 7 từ** và **≤ 32 ký tự**; bản rút gọn được **chia sẵn 2 dòng**: dòng 1 **1–2 từ, ≤ 12 ký tự**; dòng 2 **2–5 từ, ≤ 20 ký tự**; viết **IN HOA** (cấu hình được 2–15 từ / 10–80 ký tự; tắt in hoa được).
   - **Quy tắc an toàn (bắt buộc — chủ dự án chốt Q-29 ngày 2026-12-05):** bản rút gọn **chỉ được bỏ bớt từ** và đổi dấu câu/chữ hoa; **không thêm từ mới, không thay từ, không diễn đạt lại** (tránh làm sai lời người nói và không cần mô hình ngôn ngữ). Tester kiểm: mọi từ trong bản rút gọn có trong câu gốc theo đúng thứ tự (so sánh sau khi bỏ dấu câu, không phân biệt hoa thường).
   - **Người dùng tự viết lại:** sau khi chọn câu, chữ được đưa vào lớp chữ F-066 ở trạng thái sửa được ngay (con trỏ trong ô chữ hoặc tương đương — Designer quyết); app **không** đưa ra bản viết lại nào khác ngoài bản gốc và bản rút gọn.
   - Câu đã ngắn hơn giới hạn: bản rút gọn = câu gốc.
   - Người dùng chọn dùng bản gốc hoặc bản rút gọn, rồi **sửa tự do** trong lớp chữ (F-066 mục 5).
4. **Từ cấm** (theo quy tắc từ cấm đã chốt)
   - Câu chứa từ khớp danh sách từ cấm (F-052) hoặc nằm trong vùng tắt tiếng "từ cấm" (F-051/F-053/F-054): mặc định **xếp sau** các câu sạch và gắn nhãn "có từ cấm".
   - Given chọn dùng câu có từ cấm, Then văn bản đưa vào thumbnail **đã che** theo F-036 mục 7 (mỗi âm tiết thay bằng chữ thay thế, mặc định "piu"); người dùng có thể bỏ che từng từ (giống F-036).
   - Tuỳ chọn mức ứng dụng "ẩn hẳn câu có từ cấm khỏi gợi ý" (mặc định tắt).
5. **Dùng câu**
   - "Dùng câu này" → điền vào ô chữ của mẫu (F-066 mục 7) hoặc tạo lớp chữ mới với style mặc định của mẫu/creator; 1 bước undo.
   - Chọn câu và khoảnh khắc cùng lúc → F-069 ghép thành phương án.
6. **Xếp hạng**
   - Thứ tự: (1) câu hỏi của highlight chứa khoảnh khắc đang chọn; (2) câu hỏi của các highlight khác trong phần; (3) câu hỏi khác trong phần có tiếng cười/phấn khích ngay sau (F-067); (4) câu còn lại. Trọng số chi tiết cấu hình được.
   - Chỉ tiêu (đề xuất BA): trên ≥ 10 phần talkshow thật, **chủ đề** chữ thumbnail chủ dự án dùng (so khớp ý, do người chấm) nằm trong 8 câu đầu ở ≥ **50%** phần.
   - Vì chữ của chủ dự án là chủ đề được viết lại, chỉ tiêu "đúng nguyên văn" **không** áp dụng; người dùng sửa chữ trong F-066 là bước bình thường.

## Quy tắc nghiệp vụ & giới hạn
- App không tự quyết câu cuối cùng; người dùng luôn chọn.
- Văn bản ở Unicode NFC, đúng dấu; lỗi nhận dạng trong câu gốc giữ nguyên để người dùng sửa (không tự "sửa chính tả" bằng AI ở bản này).
- Quy tắc nhận biết câu hỏi, độ dài, từ khoá cấu hình được để cập nhật theo skill.
- Không gửi văn bản ra ngoài thiết bị (NFR-06).
- Không đóng gói và không dùng mô hình ngôn ngữ (sinh văn bản) cho tính năng này (Q-29 đã chốt 2026-12-05). Nhận biết câu hỏi, rút gọn, xếp hạng chỉ dùng quy tắc + tín hiệu đã có (F-036, F-063, F-067).

## Ngoài phạm vi
- **Tự viết lại / tóm tắt chủ đề** thành câu mới (cần mô hình ngôn ngữ) — chủ dự án chốt 2026-12-05 (Q-29): người dùng tự viết lại.
- Tự sửa chính tả câu gốc bằng AI.

## Trường hợp biên & lỗi
- Không có lời nói/không có câu hỏi: báo rõ, gợi ý chuyển lọc "tất cả" hoặc tự nhập chữ.
- Phụ đề nhập từ SRT không có mốc từng từ: vẫn dùng được; "nghe lại" theo mốc đoạn.
- Câu gốc nhiều người nói chồng: chấp nhận, người dùng sửa.
- Văn bản nguồn bị sửa sau khi gợi ý: lần mở gợi ý sau dùng bản mới.

## Phụ thuộc
- F-036 (văn bản nguồn, che "piu"), F-052/F-051/F-053/F-054 (từ cấm), F-066 (trình sửa), F-062 (phụ đề tải kèm), F-067 (tín hiệu cười), F-069.
- F-063 (chữ câu hỏi của highlight, chia phần), F-036 mục 14 (từ điển tên riêng).

## Câu hỏi mở
- *(Đã trả lời qua skill 2026-12-04)* Q-04 phần thumbnail: chữ = chủ đề vài từ, 2 dòng, in hoa, được viết lại.
- *(Đã chốt 2026-12-05)* Q-29: app **chỉ trích** câu hỏi/bỏ bớt từ, người dùng tự viết lại; **không** dùng mô hình ngôn ngữ để tự viết lại (ngoài phạm vi).
- Q-25 (chung): gợi ý AI có cần trên mobile không.
