# F-052 Danh sách từ cấm (cấu hình từ/cụm từ cần tắt tiếng)
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> Ghi chú: tính năng bổ sung theo yêu cầu chủ dự án (2026-12-04). Danh sách này là đầu vào cho F-053 (tự động tắt tiếng từ cấm). Tài liệu buộc phải nêu nguyên văn từ tục vì đó là **dữ liệu cấu hình nghiệp vụ**. Số liệu không ghi nguồn là **đề xuất của BA**.
>
> Cập nhật 2026-12-04 (lần 2): bổ sung **nguồn mục** và **mẫu phát âm** để hỗ trợ tự học từ nhạy cảm (F-065) — mục 7.
>
> **Cập nhật 2026-12-04 (lần 3 — đã nhận bộ skill quy trình edit của chủ dự án):** đóng **Q-F052-1**. Bộ mặc định (mục 3) lấy nguyên từ quy trình tắt tiếng talkshow của chủ dự án: cụm nhiều từ, từ đơn, **biến thể do bộ nhận dạng nghe nhầm** ("đeo/điếu" + từ theo sau = "đéo"; "mẹ mình" = "mẹ mày" trong đoạn chửi), quy tắc **"mẹ/má" dùng làm từ đệm chửi** và **danh sách từ báo nghĩa đen** (mục 8). Thêm **biến thể có điều kiện** và **cụm gợi ý nhận dạng** (mục 9) phục vụ lượt "quét kỹ" của F-053.
>
> **Cập nhật 2026-12-05 (chủ dự án chốt Q-32):** "đái", "ỉa" **giữ** trong bộ mặc định, gắn cờ "dễ bắt nhầm" (chỉ vào mục "cần xem", không tự tắt). Bỏ trạng thái "chờ Q-32".

## Bối cảnh
Editor highlight cần app tự tìm và tắt các từ tục. Mỗi creator/nền tảng có mức chấp nhận khác nhau, nên danh sách phải do người dùng cấu hình. Tiếng Việt có nhiều điểm khó:
- **Cụm từ** chứa từ đơn: "địt mẹ mày" chứa "địt", "mẹ", "mẹ mày".
- **Từ đa nghĩa:** "mẹ", "má" vừa là từ gọi mẹ, vừa là **từ đệm chửi** ("kinh mẹ", "múc mẹ", "mẹ nó"). Theo quy trình của chủ dự án, "mẹ/má" làm từ đệm **phải tắt**; nghĩa đen ("mẹ ơi", "bố mẹ") thì **không**.
- **Bộ nhận dạng "nói sạch" hộ:** thường viết "đéo" thành "đeo/điếu/liên/có", "mẹ mày" thành "mẹ mình", bỏ hẳn "fuck". Vì vậy danh sách cần biến thể theo **cách bộ nhận dạng viết sai**, không chỉ theo chính tả.
- **Viết tắt:** "đm", "đcm", "vcl", "vl".
- "mày", "tao" đứng riêng **không** phải từ cấm (chủ dự án xác nhận trong skill).

## Thuật ngữ
- **Mục:** một dòng trong danh sách = một từ hoặc cụm từ chính + 0..n **biến thể**.
- **Biến thể:** cách viết/cách nhận dạng khác được coi là khớp cùng mục (ví dụ mục "đéo" có biến thể "điếu").
- **Biến thể có điều kiện:** biến thể chỉ khớp khi **từ ngay sau** nó thuộc một danh sách cho trước (ví dụ "đeo" chỉ được coi là "đéo" khi theo sau là "gì", "biết"…; "đeo tai nghe" không khớp).
- **Cờ "dễ bắt nhầm":** gắn cho mục hoặc cho từng biến thể; chỗ khớp mang cờ **không tự được chọn** ở bước duyệt (F-053), hiển thị "cần xem".
- **Từ báo nghĩa đen:** danh sách từ **đứng trước** và **đứng sau** gắn với mục; khi chỗ khớp có từ báo nghĩa đen liền kề, chỗ khớp chuyển "cần xem — có thể nghĩa đen" (mục 8).
- **Khớp không dấu:** tuỳ chọn theo mục — so khớp sau khi bỏ dấu tiếng Việt.
- **Cụm gợi ý nhận dạng:** danh sách câu/cụm từ tục đưa cho bộ nhận dạng làm "gợi ý từ vựng" ở lượt quét kỹ của F-053, để bộ nhận dạng viết đúng từ tục thay vì "nói sạch" hộ (mục 9).

## User stories
- Là editor highlight, tôi muốn tự cấu hình danh sách từ cần tắt để phù hợp creator tôi đang làm.
- Là editor, tôi muốn có sẵn danh sách theo đúng quy trình team đang dùng để dùng ngay, không phải gõ từ đầu.
- Là editor, tôi muốn "mẹ"/"má" dùng làm từ đệm chửi được tắt tự động, còn "mẹ ơi", "bố mẹ" thì app chỉ hỏi lại, để không tắt nhầm lời bình thường.
- Là editor, tôi muốn app hiểu các chữ bộ nhận dạng hay viết sai (như "cái đeo gì") là từ tục, để không bỏ sót.
- Là editor, tôi muốn xuất danh sách ra file và nhập vào máy khác (máy tính ↔ điện thoại) hoặc chia sẻ cho đồng nghiệp.

## Acceptance criteria (Given/When/Then)
1. **Thêm / sửa / xoá / bật-tắt**
   - Given màn hình danh sách, When thêm mục "cứt", Then mục xuất hiện trong danh sách và được dùng ở lần quét kế tiếp (F-053).
   - Given một mục, When sửa nội dung, biến thể, cờ "dễ bắt nhầm", từ báo nghĩa đen, điều kiện của biến thể hoặc tuỳ chọn khớp không dấu, Then thay đổi được lưu ngay (Designer quyết cách lưu) và còn sau khi khởi động lại app.
   - Given một mục, When tắt (không xoá), Then mục không được dùng khi quét nhưng vẫn còn trong danh sách.
   - Given xoá mục, Then có thể hoàn tác ngay trong màn hình danh sách (ví dụ thông báo kèm "hoàn tác" trong ≥ 5 giây) — danh sách không thuộc lịch sử undo của dự án.
   - Given nhập mục trùng với mục/biến thể đã có (so sánh không phân biệt hoa thường, sau chuẩn hoá Unicode NFC và gộp khoảng trắng), Then báo trùng và không tạo mục mới. Ngoại lệ: một biến thể có điều kiện trùng chữ với mục khác **không** bị coi là trùng nếu điều kiện khác nhau.
2. **Ràng buộc nội dung mục**
   - Mỗi mục/biến thể: 1–5 âm tiết (từ cách nhau bởi khoảng trắng), tối đa 50 ký tự; chỉ chữ cái (gồm chữ có dấu tiếng Việt), chữ số và khoảng trắng; khoảng trắng thừa đầu/cuối/giữa bị gộp.
   - Danh sách hỗ trợ tối thiểu **500 mục**, mỗi mục tối đa **10 biến thể**.
   - Danh sách "từ theo sau" của một biến thể có điều kiện và mỗi danh sách từ báo nghĩa đen: mỗi danh sách tối đa **50 từ**, mỗi từ 1 âm tiết.
   - Given nhập nội dung vi phạm, Then báo lỗi cụ thể (quá dài, ký tự không hợp lệ, rỗng) và không lưu.
3. **Danh sách mặc định** (nguồn: skill tắt tiếng talkshow của chủ dự án — Q-F052-1 đã đóng)
   - Given cài app lần đầu, Then danh sách có sẵn **đúng** các mục ở bảng dưới (nguồn mục = "mặc định"). Thứ tự hiển thị không quan trọng.

     | # | Mục chính | Biến thể | Cờ "dễ bắt nhầm" | Quy tắc ngữ cảnh (mục 8) | Ghi chú nguồn |
     |---|---|---|---|---|---|
     | 1 | địt mẹ mày | — | Không | — | Ví dụ chủ dự án nêu (phụ đề "piu piu piu") |
     | 2 | địt mẹ | — | Không | — | Skill |
     | 3 | đụ má | đù má | Không | — | Skill |
     | 4 | mẹ mày | **mẹ mình** (biến thể nghe nhầm — có cờ riêng, xem mục 8) | Không (riêng biến thể "mẹ mình": Có) | Từ báo nghĩa đen **đứng trước** (bảng T) | Skill: "bố mẹ mày", "ý mẹ mày" là nghĩa đen; whisper hay nghe "mẹ mày" thành "mẹ mình" trong đoạn chửi |
     | 5 | má mày | — | Không | Từ báo nghĩa đen đứng trước (bảng T) | Skill |
     | 6 | mẹ tao | — | Không | Từ báo nghĩa đen đứng trước (bảng T) | Lượt tắt tay của chủ dự án ngày 11282026 ("mẹ mày / mẹ tao" trong đoạn chửi); "bố mẹ tao đi chợ" là nghĩa đen |
     | 7 | what the fuck | — | Không | — | Skill |
     | 8 | địt | đit | Không | — | Skill |
     | 9 | đụ | — | Không | — | Skill |
     | 10 | đéo | **đeo, điếu, đéu, déo** — biến thể có điều kiện: chỉ khớp khi từ ngay sau thuộc bảng S; có cờ "dễ bắt nhầm" | Không (biến thể: Có) | — | Skill: whisper viết "đéo" thành "đeo/điếu" ("cái đeo gì", "mày điếu ngủ"); "đeo" cũng là từ thật ("đeo tai nghe") |
     | 11 | đếch | — | Không | — | Skill |
     | 12 | cứt | — | Không | — | Skill (tắt không điều kiện) |
     | 13 | lồn | — | Không | — | Skill |
     | 14 | buồi | — | Không | — | Skill |
     | 15 | cặc | — | Không | — | Skill |
     | 16 | đm | — | Không | — | Skill |
     | 17 | đcm | — | Không | — | Skill |
     | 18 | vcl | — | Không | — | Skill |
     | 19 | vl | — | Không | — | Skill (danh sách từ đơn của script) |
     | 20 | fuck | fucking, fucked | Không | — | Skill |
     | 21 | shit | — | Không | — | Skill |
     | 22 | phắc | phắk, fắc, phấc | Không | — | Skill (cách bộ nhận dạng viết "fuck") |
     | 23 | mẹ *(đứng riêng — từ đệm chửi)* | — | Không | Từ báo nghĩa đen **đứng trước** (bảng T) **và đứng sau** (bảng A) | Skill: "kinh mẹ", "múc mẹ", "đúng mẹ", "mẹ luôn", "mẹ nó", "mẹ mà…" phải tắt |
     | 24 | má *(đứng riêng — từ đệm chửi)* | — | Không | Bảng T và bảng A | Skill: "má nó" phải tắt |
     | 25 | đái | — | **Có** | — | Chủ dự án nêu trước đây, **không có trong skill** — **giữ trong bộ mặc định với cờ "dễ bắt nhầm"** (chủ dự án chốt 2026-12-05, Q-32) |
     | 26 | ỉa | — | **Có** | — | Như trên (Q-32 đã chốt 2026-12-05) |
     | 27 | chó | — | **Có** | — | Skill: nhóm từ cần rà khi nghe lại, "báo cho người dùng thay vì tự tắt" |

   - **Bảng S — từ theo sau làm biến thể "đeo/điếu/đéu/déo" khớp thành "đéo"** (20 từ): gì, nào, biết, có, được, ngủ, đi, phải, hiểu, care, quan, ra, thể, cần, thèm, sao, làm, nói, ai, đâu.
   - **Bảng T — từ đứng trước báo nghĩa đen** (21 từ, áp cho mục 4, 5, 6, 23, 24): bố, ba, ý, của, cho, với, nhà, và, là, thương, gọi, hỏi, bảo, cha, con, cháu, bà, ông, làm, nhớ, đưa.
   - **Bảng A — từ đứng sau báo nghĩa đen** (23 từ, áp cho mục 23, 24): người (thêm 2026-12-26, "mẹ người yêu"), nào, em, anh, con, cháu, ơi, tôi, bạn, già, vợ, chồng, đẻ, ruột, của, ấy, đấy, cô, chú, bé, bỉm, và, với. **"mình" cố ý không có trong bảng A** (skill: trong đoạn chửi "mẹ mình" thường là "mẹ mày" bị nghe nhầm).
   - **Cụm gợi ý nhận dạng mặc định** (mục 9): "Địt mẹ, đéo biết, đéo quan tâm, mẹ mày, đụ má, vãi lồn, fuck, shit, cứt."
   - "mày", "tao" đứng riêng **không** có trong bộ mặc định.
   - Tester dùng bảng trên làm dữ liệu kiểm thử chính thức.
   - Given người dùng đã sửa danh sách, When chọn "khôi phục mặc định", Then hỏi xác nhận, sau đó có 2 lựa chọn: **thêm lại các mục mặc định còn thiếu** (giữ mục tự thêm) hoặc **thay toàn bộ** bằng bộ mặc định (gồm bảng S, T, A và cụm gợi ý).
   - Cập nhật app có bộ mặc định mới **không** tự ghi đè danh sách người dùng đã sửa.
4. **Quy tắc khớp** (áp dụng khi F-053 so với văn bản nhận dạng)
   - **Khớp nguyên âm tiết:** mục chỉ khớp chuỗi âm tiết liền nhau giống hệt, không khớp một phần âm tiết. Ví dụ mục "má" không khớp "mát", "máy".
   - **Không phân biệt hoa thường**, so sánh sau chuẩn hoá Unicode NFC, bỏ dấu câu dính vào từ (ví dụ "mẹ," vẫn là "mẹ").
   - **Có dấu là mặc định:** mục "má" không khớp "mà", "ma", "mả". Given bật "khớp không dấu" cho mục "dit", Then khớp cả "địt", "dít", "dịt"…; khi bật tuỳ chọn này app hiển thị cảnh báo tăng nguy cơ bắt nhầm.
   - Given mục nhập không dấu (ví dụ "dit me") và chưa bật khớp không dấu, Then app gợi ý người dùng thêm dạng có dấu hoặc bật khớp không dấu.
   - **Cụm dài ưu tiên:** tại mỗi vị trí chọn mục khớp **dài nhất** (nhiều âm tiết nhất), duyệt từ trái sang phải, không chồng lấp. Ví dụ: danh sách mặc định và câu "địt mẹ mày" → **1** chỗ khớp (mục 1), không tạo 3 chỗ chồng nhau.
   - **Cờ theo cụm/biến thể:** chỗ khớp dùng cờ của mục hoặc biến thể thực sự khớp. Ví dụ "mẹ mày" (không cờ) → chọn sẵn; "mẹ mình" (biến thể có cờ) → "cần xem" (trừ ngoại lệ đoạn chửi ở mục 8).
   - **Biến thể có điều kiện:** Given "cái đeo gì" → khớp mục "đéo" qua biến thể "đeo" (vì "gì" thuộc bảng S), trạng thái "cần xem". Given "đeo tai nghe" → **không** khớp ("tai" không thuộc bảng S). Given "đeo" là từ cuối cùng của văn bản → không khớp.
   - **Biến thể:** chỗ khớp với biến thể được báo cáo kèm tên mục chính (ví dụ "điếu → đéo").
   - **Liền khối:** các chỗ khớp liền nhau (không có từ nào xen giữa) được F-053 gộp thành **một** vùng tắt tiếng liên tục (ví dụ "mẹ mẹ mẹ" do bộ nhận dạng lặp, hoặc "đm … đm" liền nhau).
5. **Nhập / xuất file**
   - Given danh sách, When xuất, Then tạo 1 file văn bản UTF-8, mỗi mục một dòng, chứa đủ: nội dung, biến thể (kèm điều kiện và cờ của từng biến thể), cờ "dễ bắt nhầm", từ báo nghĩa đen, tuỳ chọn khớp không dấu, trạng thái bật/tắt; kèm bảng S/T/A dùng chung và cụm gợi ý nhận dạng. Cú pháp cụ thể do Dev chốt và ghi trong tài liệu kiến trúc; phải đọc/sửa được bằng trình soạn thảo văn bản thông thường.
   - Given file danh sách hợp lệ, When nhập, Then hỏi chọn **gộp** (thêm mục mới, bỏ qua trùng) hoặc **thay thế**; sau khi nhập hiển thị tổng kết: số mục thêm, số trùng bỏ qua, số dòng lỗi (kèm số dòng).
   - Given file văn bản thuần chỉ có mỗi dòng một từ (không có cú pháp mở rộng), Then vẫn nhập được, mỗi dòng thành một mục với thuộc tính mặc định (không cờ, không ngữ cảnh).
   - Given file không phải UTF-8 hoặc không đọc được, Then báo lỗi, danh sách không thay đổi.
   - Nhập/xuất 500 mục hoàn tất trong ≤ 2 giây.
   - Mobile: xuất qua chức năng chia sẻ/lưu file của hệ điều hành; nhập từ trình chọn file.
6. **Phạm vi lưu**: danh sách lưu ở **mức ứng dụng** (dùng chung mọi dự án), không mất khi cập nhật app.
7. **Nguồn mục & mẫu phát âm (phục vụ F-065)**
   - Mỗi mục có thuộc tính **nguồn**: "mặc định" (bộ mặc định), "người dùng" (tự thêm/nhập file), "học được" (thêm qua bước duyệt của F-065). Danh sách lọc được theo nguồn; mục "học được" có chỉ báo riêng (Designer quyết).
   - Mục có thể gắn **0–20 mẫu phát âm** (đoạn âm thanh ngắn 0,1–2,0 giây do F-065 ghi nhận). Màn hình chi tiết mục hiển thị số mẫu, nghe từng mẫu, xoá từng mẫu hoặc xoá tất cả mẫu của mục.
   - Xoá mục thì mọi mẫu phát âm của mục bị xoá hẳn khỏi thiết bị (sau khi hết thời gian "hoàn tác" ở mục 1).
   - Mục chỉ có mẫu phát âm mà không có văn bản là **không hợp lệ**: mục luôn phải có nội dung văn bản theo ràng buộc mục 2 (người dùng nhập/sửa khi duyệt ở F-065).
   - **Xuất file (mục 5)** chỉ gồm văn bản và thuộc tính, **không** kèm mẫu phát âm ở MVP (xem Q-21).
8. **Quy tắc ngữ cảnh "mẹ/má" và biến thể nghe nhầm**
   - **Từ đệm chửi được chọn sẵn:** Given chỗ khớp mục 23/24 ("mẹ"/"má" đứng riêng) mà từ ngay trước **không** thuộc bảng T và từ ngay sau **không** thuộc bảng A, Then chỗ khớp **được chọn sẵn**. Ví dụ phải chọn sẵn: "kinh mẹ", "múc mẹ", "đúng mẹ", "mẹ luôn", "mẹ nó", "mẹ mà", "má nó".
   - **Có thể nghĩa đen → cần xem (không ẩn):** Given chỗ khớp mục 4/5/6/23/24 có từ ngay trước thuộc bảng T, hoặc (riêng mục 23/24) từ ngay sau thuộc bảng A, Then chỗ khớp **vẫn được liệt kê** ở bước duyệt nhưng **không chọn sẵn**, nhãn "cần xem — có thể nghĩa đen", kèm ngữ cảnh 3 từ mỗi bên. Ví dụ: "mẹ ơi", "mẹ anh", "má ơi", "bố mẹ mày", "ý mẹ mày", "bố mẹ tao đi chợ".
     - *Lý do không ẩn hẳn (khác script của skill, vốn bỏ qua im lặng):* chủ dự án đã phải tắt tay các câu bị bỏ sót vì bị coi là nghĩa đen: "kệ con mẹ nó", "vất mẹ đấy đi", "bơm cho mẹ căng", "ông mẹ mình". Những câu này phải xuất hiện trong danh sách "cần xem" để người dùng quyết.
   - **Biến thể "mẹ mình":** mặc định "cần xem". Given clip được F-053 đánh dấu **"đoạn chửi nhiều"**, Then chỗ khớp "mẹ mình" trong clip đó **được chọn sẵn** (skill: "không tự bỏ 'mẹ mình' trong đoạn chửi").
   - **Biến thể có điều kiện "đeo/điếu/đéu/déo" + bảng S:** luôn "cần xem" (có cờ).
   - Bảng S, T, A sửa được (thêm/xoá từ) ở mức ứng dụng; người dùng gắn được bảng T/A cho mục tự thêm.
9. **Cụm gợi ý nhận dạng (phục vụ "quét kỹ" F-053)**
   - Danh sách có một trường **cụm gợi ý nhận dạng**: văn bản 0–300 ký tự, mặc định như mục 3; sửa và khôi phục mặc định được.
   - Given người dùng sửa cụm gợi ý, When chạy "quét kỹ" ở F-053, Then lượt quét dùng cụm mới; kết quả quét thường không bị ảnh hưởng.
   - Cụm gợi ý không phải mục từ cấm: chữ chỉ có trong cụm gợi ý (ví dụ "vãi", "quan tâm") **không** tạo chỗ khớp.

## Quy tắc nghiệp vụ & giới hạn
- Danh sách và mẫu phát âm chỉ lưu trên thiết bị; không gửi lên máy chủ (NFR-06). Nhận dạng chạy offline trên thiết bị (chủ dự án 2026-12-04), so khớp làm trên thiết bị.
- Thay đổi danh sách **không** tự thay đổi vùng tắt tiếng đã áp dụng trong dự án; chỉ ảnh hưởng lần quét sau (F-053 có thao tác "so khớp lại" nhanh).
- MVP: một danh sách duy nhất. Nhiều bộ danh sách (theo creator/nền tảng): xem Q-F052-2.
- Bộ mặc định phản ánh quy trình talkshow của một creator (giọng streamer miền Nam/Bắc lẫn lộn, nhiều từ đệm "mẹ/má"). Team làm creator khác chỉnh danh sách theo creator đó.

## Trường hợp biên & lỗi
- Danh sách rỗng hoặc mọi mục bị tắt: F-053 không chạy, báo "danh sách từ cấm đang trống" và dẫn tới màn hình danh sách.
- Mục chứa số ("số 18"): cho phép; khớp phụ thuộc cách hệ nhận dạng viết số (chữ hay số) — ghi chú cho Tester.
- Mục tiếng Anh ("fuck", "shit"): có trong bộ mặc định; khả năng khớp phụ thuộc chất lượng nhận dạng (F-053), biến thể "phắc/fắc…" bù cho cách viết phiên âm.
- Hai biến thể của hai mục khác nhau trùng nhau (cùng điều kiện): báo trùng khi nhập, không lưu.
- Bộ nhận dạng lặp một từ nhiều lần tại cùng mốc ("mẹ mẹ mẹ…" ×60): các chỗ khớp liền nhau gộp thành một vùng (mục 4 "Liền khối"); không tạo hàng chục vùng chồng nhau.
- Chữ "piu" (chữ thay thế khi che phụ đề, F-036) **không bao giờ** là chỗ khớp từ cấm.

## Phụ thuộc
- F-053 (sử dụng danh sách, đánh dấu "đoạn chửi nhiều", quét kỹ). F-036 (phụ đề che chữ "piu" dùng chung danh sách và quy tắc khớp mục 4). F-065 (thêm mục "học được" và mẫu phát âm sau khi người dùng duyệt).

## Câu hỏi mở
- *(Đã đóng 2026-12-04)* Q-F052-1: danh sách mặc định lấy từ skill tắt tiếng talkshow của chủ dự án — mục 3.
- *(Đã chốt 2026-12-05)* Q-32: **giữ** "đái" và "ỉa" trong bộ mặc định với cờ "dễ bắt nhầm" — chỗ khớp **không tự được chọn**, chỉ hiện ở mục "cần xem" (F-053 mục 4), không tự tắt. Bảng mục 3 giữ nguyên 27 mục.
- Q-F052-2 liên quan Q-27 (đã chốt): kiểu xử lý từ tục theo creator đã có ở F-051 mục 4c; **danh sách từ cấm** theo creator vẫn là câu hỏi riêng (Q-F052-2, còn mở).
- Q-F052-2: Cần **nhiều bộ danh sách** (theo creator hoặc theo nền tảng đăng) và chọn bộ khi quét không? Đề xuất: Should v2; MVP một danh sách.
- Q-21 (chung): App dùng nội bộ team — có cần **chia sẻ danh sách từ cấm kèm dữ liệu đã học (mẫu phát âm)** giữa các thành viên/máy không? (MVP: chỉ xuất/nhập văn bản.)
- *(Đã trả lời một phần qua skill)* Q-F052-3: từ tiếng Anh ("fuck", "shit", "what the fuck") và viết tắt ("vl", "vcl", "đm", "đcm") **có** trong bộ mặc định. Còn mở: cách đọc thành tiếng của viết tắt ("vê lờ", "đê mờ") có cần thêm làm biến thể không — skill không có.

## Tình trạng cài đặt (2026-12-24, Windows)
**Đã có:** danh sách mặc định 27 mục cùng quy tắc "mẹ/má" theo ngữ cảnh; thêm, xoá, tắt/bật, cờ "dễ bắt nhầm", về mặc định; lưu trên máy, dùng cho mọi dự án.

Thêm biến thể nghe nhầm của "cứt" ngay sau "như" ("như cất/cắt/cứ"), không tự chọn.

**Chưa có:** sửa biến thể trong app, nhập/xuất danh sách, tự học (F-065).
