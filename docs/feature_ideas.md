# Ý tưởng phát triển tiếp (chưa xếp thứ tự)

Ghi lại từ người chơi sau M14c. Mỗi mục sẽ được bàn chi tiết (câu hỏi lựa chọn) trước khi làm.

## Thứ tự làm (dễ trước, khó sau)

Bản mobile (M15) vẫn để cuối cùng. Các milestone dưới đây đặt số M16 để khỏi lẫn.

| Milestone | Nội dung | Mục | Độ khó | Lý do |
|---|---|---|---|---|
| M16a (xong, chờ chơi thử) | Cân bằng và ngoại giao: nerf hồi quân doanh trại, thảo phạt thành công cộng quan hệ, tìm lỗi liên minh 0% về late, cho lại hiệp định bất tương xâm, buff mưu sĩ Ngoại giao | C1, C2, C3 | Dễ | Chủ yếu sửa số và luật có sẵn; hiệp định từng có code ở M9b |
| M16b (xong, chờ chơi thử) | Event không cần trận đánh: kho lương bị tấn công, cơ hội ám sát, tướng bất mãn, dân chúng cầu cứu, tù binh quan trọng, nhóm người khả nghi, đạo tặc cầu hòa, địch dụ hàng | B2, B5, B7 | Dễ | Dùng hệ event (M11b), đặc vụ (M14e) và tướng địch (M14h) đã có |
| M16c (xong, chờ chơi thử) | Limit break cho tướng / mưu sĩ (GDD §19) | A2 | Dễ–vừa | Chỉ thêm luật và nút trong cửa sổ tướng sĩ |
| M16d (xong, chờ chơi thử) | Chợ đen (GDD §20) | B6 | Vừa | Cửa sổ mới (6 ô, làm mới), dùng lại hệ trang bị; portrait vẽ bằng script |
| M16e (xong, chờ chơi thử) | Event có trận đánh (GDD §21) / nhuệ khí tối đa: tướng bị phục kích, tin tuồn ra, tướng địch thách đấu tay đôi, đạo tặc bắt quan chức, mật thư bị đánh cắp, đặc vụ báo tin khẩn cấp | B1, B3, B4, B8 | Vừa | Cần trận đánh với quân rút gọn, địch còn 50%, trừ nhuệ khí tối đa, trận chỉ có 2 tướng |
| M16f (xong, chờ chơi thử) | Thêm loại lính mới (GDD §22): Kỵ cung, Võ tăng, Chùa, chợ nâng cấp, giảm sức mưu sĩ, gia hạn hợp đồng giao thương | C4 | Vừa | Dữ liệu `.tres` + sprite vẽ bằng script |
| M16g (xong, chờ chơi thử) | Hình tướng 3 bậc theo sao, 4 khung hình, hào quang 5–6★; sự kiện đấu tướng ×3 trọng số (GDD §23) | A1 | Vừa–khó | Nhiều hình vẽ (mỗi mức sao, mỗi loại vũ khí, nam / nữ) |
| M16h (xong, chờ chơi thử) | Chúa công: 6 mẫu + tên ở màn Ván mới, chân dung ở Thành chính; sprite tướng và chúa công đi bộ cho M16j; prompt Gemini (GDD §24) | A4, A5 | Vừa–khó | Vẽ sprite mới; là nền cho mini game tỉ thí |
| M16i (xong, chờ chơi thử) | Cố vấn Linh Nhi / Tử Uyên: chọn ở Ván mới, portrait 4 biểu cảm, thoại riêng ở báo cáo / sự kiện / thắng thua | A3 | Khó | M16i-a xong (hệ thống, portrait dự phòng, thoại báo cáo / tin / chợ đen / thảo phạt / thắng thua); M16i-b xong: cố vấn kể thay mô tả cho cả 42 sự kiện, thêm câu phản ứng theo kết quả |
| M16j (xong, chờ chơi thử) | Mini game tỉ thí võ công (tướng) với Chúa công (GDD §26) | D2 | Khó | Màn chơi mới theo thời điểm bấm; cần sprite đi bộ từ M16h |
| M16k (xong, chờ chơi thử) | Mini game cho mưu sĩ: đấu trí lật thẻ với Chúa công (GDD §27), thay cho giải đố cờ tướng | D1 | Vừa | Luật lật thẻ + máy nhớ thẻ theo sao |
| M16k-b (xong, chờ chơi thử) | Sự kiện tướng / mưu sĩ tự xin tỉ thí / đấu trí, đồng ý thì +50% KN (GDD §28) | D | Dễ | Hai sự kiện mới + mở mini game sau bảng sự kiện |

## Đợt 2 (sau M15b, 08/11/2026): chọn sau khi làm hết danh sách trên

Bản Android (M15c: điện thoại thật, APK v0.3) để sau đợt này. Thứ tự dễ trước, khó sau:

| Milestone | Nội dung | Độ khó | Ghi chú |
|---|---|---|---|
| M18a (xong, chờ chơi thử) | Hướng dẫn chơi lần đầu: cố vấn dẫn từng bước ở ván mới, bỏ qua được | Vừa | Dùng CounselBox / chân dung cố vấn (M16i) |
| M18b (xong, chờ chơi thử) | Thành tựu kiểu Steam: danh sách thành tựu giữ qua mọi ván, thông báo khi mở khóa, phần thưởng trang trí (thống kê cuối ván để sau) | Vừa | Lưu ở file riêng (như cài đặt), không theo save |
| M18c (xong, chờ chơi thử) | Ngoại giao cân bằng: kho hàng ẩn của gia tộc, giá theo cung cầu, quà nhàm, gia tộc mạnh đòi cống nạp (và ta đòi lại), sứ giả xin viện trợ (gia tộc đánh nhau trên bản đồ để sau) | Vừa–khó | GDD §9.8 |
| M18d (xong, chờ chơi thử) | Chơi lại đa dạng: xuất thân chúa công theo trang phục (Thiên tử / Võ tướng / Mưu sĩ), xáo trộn gia tộc mỗi ván (vị trí, tính cách, hàng dư / thiếu, sức mạnh ±20%, bạn bè) | Vừa–khó | GDD §31 |
| M18e (xong, chờ chơi thử) | Bản đồ gia tộc 6×6 với 35 gia tộc, thành ta ngẫu nhiên trên rìa, đất tối đa 24×24, cấp thành 1 / 4 / 8 / 14 / 21 | Khó | GDD §32 |
| M18f-a (xong, chờ chơi thử) | Phân Chia Thiên Hạ: bản đồ 30 trấn, 5 nước, đạo quân, công thành, thái thú, phản công đơn giản | Rất khó | GDD §33a–b |
| M18g (xong, chờ chơi thử) | Tiện ích chơi: bảng xác nhận, lệnh hành quân có thể hủy, danh sách đạo quân, so sánh lực lượng, tuyển ×2/×5, nhắc việc cuối lượt, bấm thông báo, nhớ tốc độ trận; phần 2: bảng Thiên hạ gọn, đánh chung một trấn, hồi quân +1/+3, bỏ thái thú, nổi loạn, vẽ lại bản đồ | Vừa | GDD §34, §34a |
| M18f-b1 (xong, chờ chơi thử) | Đạo quân AI có tướng, ngân khố theo trấn và độ khó, báo trước lệnh đánh, trận giữ trấn, đánh chặn, các nước đánh nhau, quân giữ trấn giảm một nửa | Rất khó | GDD §35 |
| M18f-b1b (xong, chờ chơi thử) | Hồi quân đạo quân theo % (½ tỉ lệ nhà, trần 15% / kinh đô 30%), tab Quân đội gập theo nhóm, cửa sổ lập đạo quân có thẻ tướng + tab loại lính | Vừa | GDD §35b |
| M18f-b2a (xong, chờ chơi thử) | Chư hầu: phong vương 1 tướng cho nước đã diệt, nổi loạn giảm dần 2% → 1% − Thống suất, quân giữ trấn 40 + 5 × Võ lực, đạo quân chư hầu tự giữ vùng / đánh chặn / đánh trấn giáp ranh, cống nạp theo sao | Khó | GDD §36 |
| M18f-b2b (xong, chờ chơi thử) | Ngoại giao với các nước: chiến tranh lúc đầu, cầu hòa qua mưu sĩ (cống phẩm / trả trấn), quan hệ trôi về các yếu tố (e dè kẻ mạnh), bất tương xâm, liên minh chung kẻ thù + đạo quân đồng minh, khối chống ta theo độ khó tự rã, các nước AI tuyên chiến / hòa nhau | Rất khó | GDD §37 |
| M18f-b2c (xong, chờ chơi thử) | Nước yếu tự xin quy phục (trung thành, ly khai), ly gián hai nước; chống lag quân AI (tối đa 12 đơn vị một phe) | Khó | GDD §38, §39 |
| M18f-c (xong, chờ chơi thử) | Lên ngôi Hoàng đế (kết thúc ván), mất kinh đô là thua, thành tựu Thiên tử (màu Hoàng kim, chân dung Hoàng đế), hướng dẫn chơi | Khó | GDD §40 |
| M18h (xong, chờ chơi thử) | Thống kê cuối ván: cửa sổ 5 tab (biểu đồ diễn biến, quân sự, kinh tế, tướng sĩ, ngoại giao & thiên hạ), tướng xuất sắc nhất | Vừa | GDD §41 |

Cần chuẩn bị trước:
- Portrait gã chợ đen (M16d) và hai cố vấn với 4+ biểu cảm (M16i): bạn làm bằng AI như pool portrait, hoặc mình vẽ bằng script.
- M16i nên làm sau M16b và M16e để cố vấn đọc luôn các event mới.

## A. Nhân vật và hình ảnh

### A1. Sprite theo độ hiếm của tướng / mưu sĩ
- Mỗi mức sao có sprite riêng (giáp, mũ, vũ khí, áo bào khác nhau), kèm hiệu ứng (hào quang, lấp lánh…) cho các mức cao.
- Tăng số khung hình của tướng lên 4 khung trở lên (hiện là 2) cho chuyển động mượt hơn.

### A2. Limit break (đột phá giới hạn)
- Khi tướng / mưu sĩ đã max mọi chỉ số, cho phép đột phá để nâng tiếp chỉ số.
- Đã chốt ở M16c (GDD §19): +2 trần chỉ số và +2 cấp mỗi lần; 1/2/3 lần theo sao; tài nguyên × N và N Bí kíp (chỉ từ thảo phạt thắng; chợ đen M16d sẽ bán).

### A3. Cố vấn (nhân vật dẫn truyện)
- Hai cố vấn để chọn ngay ở màn Ván mới: một nam, một nữ. Cố vấn gọi người chơi là "Chúa công".
- Cố vấn là người đưa thông báo sự kiện và báo cáo (báo cáo trận, tin quan trọng, sự kiện…).
- **Nam:** lạnh lùng, nghiêm túc, trung thành, giọng trang trọng. Thắng / thành công: chúc mừng lễ nghĩa. Thua / thất bại: khuyên nên cẩn thận.
- **Nữ:** năng động, vui tính, trung thành, giọng hoạt bát. Thắng / thành công: chúc mừng hơi quá đà. Thua / thất bại: đổ cho xui xẻo, khuyên chúa công cẩn thận hơn nhưng đừng quá áp lực.
- Portrait mỗi người có từ 4 biểu cảm trở lên (ví dụ: bình thường, vui, lo lắng, nghiêm / buồn).
- Thoại của hai người khác nhau ở mọi chỗ cố vấn nói.

### A4. Chúa công (chủ tướng của người chơi)
- Màn Ván mới (chọn tên vương quốc, màu lính) có thêm hình chúa công đứng cạnh.
- Nút "Thay đổi" mở menu chi tiết: đổi đầu / thân, giới tính, tên gọi (tên ít quan trọng vì cố vấn gọi là "Chúa công").
- Chúa công có sprite riêng, dùng cả trong mini game tỉ thí (D2).
- Cần chốt: chúa công có ra trận / có chỉ số không, hay chỉ là hình đại diện.

### A5. Sprite tướng đi bộ
- Tướng có sprite không cưỡi ngựa, dùng cho mini game tỉ thí võ công (D2) và event đấu tay đôi (B1).

## B. Sự kiện

Thêm nhiều event hơn, đặc biệt là event chỉ xuất hiện khi **đang có chiến tranh** hoặc **đang thảo phạt đạo tặc**.

### B1. Tướng địch thách đấu tay đôi trước cổng thành
- Tướng địch rủ tổng tướng của ta ra solo 1 đấu 1.
- **Chấp nhận:** mở ngay màn chiến đấu chỉ có tướng của mỗi phe (không lính, không mưu sĩ).
  - Ta thắng: tướng địch tử trận; trận kế tiếp với phe đó, quân địch bị trừ cố định 1–2 nhuệ khí tối đa ngay khi vào trận.
  - Ta thua: áp dụng tương tự cho phe ta (tướng ta tử trận, quân ta bị trừ 1–2 nhuệ khí tối đa).
- **Từ chối:** toàn bộ quân ta bị trừ cố định 1–2 nhuệ khí tối đa trong 5 lượt.

### B2. Kho lương bị tấn công
- Đánh trả: mất ít lương thực.
- Mặc kệ: mất nhiều lương thực.
- Cần chốt: "đánh trả" có mở trận đánh không, hay chỉ tính kết quả.

### B3. Tướng bị phục kích
- **Mặc kệ:** tướng chắc chắn chết, nhưng không mất thêm lính.
- **Phá vòng vây:** tướng chỉ mang theo 3–5 unit ngẫu nhiên vào trận.
  - Thắng: tướng thoát.
  - Thua: tướng chết hoặc bị thương như luật cũ, và mất luôn 3–5 unit đó.

### B4. Thông tin bị tuồn ra (doanh trại địch phòng vệ hở)
- **Cho quân đi đánh:**
  - 30% là bẫy: quân và tướng bị phục kích, tướng bị thương, 3–5 unit ngẫu nhiên mất 50% quân.
  - 70% thành công: mở trận với quân địch chỉ còn 50% quân, địch bị −2 nhuệ khí tối đa trong trận đó vì bị đánh bất ngờ.
- Từ chối: không có gì xảy ra (cần chốt).

### B5. Đặc vụ ám sát
- Đặc vụ đang nằm vùng ở gia tộc khác có lựa chọn ám sát tướng hoặc mưu sĩ của gia tộc đó.
- Tỉ lệ thành công: 50% + 5% × số sao của đặc vụ.
  - Thành công: mục tiêu 50% bị thương, 50% chết luôn.
  - Thất bại: đặc vụ bị lộ ngay; có tỉ lệ chết, nếu không chết thì buộc phải quay về.
- Gắn với `ClanOfficers` (M14h: tướng / mưu sĩ của gia tộc, chỗ trống `VACANCY_TURNS`).

### B6. Chợ đen
- Thỉnh thoảng xuất hiện. Người chơi chọn giao thương: đổi tài nguyên lấy trang bị của tướng / mưu sĩ, độ hiếm đến Sử thi.
- Bảng tối đa 6 món, xếp 3 trên 3 dưới.
- Làm mới (refresh) tối đa 3 lần, mỗi lần 10 khoáng sản + 10 gỗ cứng.
- Portrait riêng: gã mặc áo choàng đen, mũ che nửa trên đầu, miệng cười gian.
- Từ chối: không có chuyện gì xảy ra.
- Đã chốt ở M16d (GDD §20): cố định mỗi 8 lượt, chỉ ở lại lượt đó; giá theo độ hiếm, có bán Bí kíp đột phá và Huyền thoại (~1,5%); bán lại trang bị trong kho hoặc đang mang với giá 1,5 lần phân rã; portrait vẽ bằng script.

## C. Ngoại giao và cân bằng

### C1. Hiệp định bất tương xâm trở lại
- Cho ký lại hiệp định bất tương xâm (đã bỏ ở M14b).
- Buff mưu sĩ Ngoại giao.
- Vấn đề người chơi gặp: về late game, dù quan hệ 100, tỉ lệ liên minh với mọi gia tộc là 0%. Cần điều tra nguyên nhân (có thể do độ cảnh giác / `threat` khi vương quốc quá mạnh) trước khi sửa.

### C2. Thảo phạt đạo tặc thành công
- Cộng điểm quan hệ với toàn bộ gia tộc.

### C3. Nerf tốc độ hồi quân của doanh trại
- Hiện tại: `REPLENISH_FRACTION` 10% + 1% × cấp mỗi doanh trại (6 doanh trại cấp 5 = 40%/lượt).

### C4. Thêm nhiều loại unit hơn

## D. Mini game (cho kinh nghiệm)

Chung: chỉ cho tướng / mưu sĩ từ 3 sao trở lên, mỗi người 1 lần mỗi 5 lượt, nút mini game nằm dưới portrait trong cửa sổ tướng sĩ. Thắng hay thua đều có kinh nghiệm, chỉ khác ít hay nhiều.

### D1. Giải đố cờ tướng (mưu sĩ)
- Bàn cờ đã đi sẵn nhiều nước; người chơi tìm số nước tối thiểu để chiếu hết.
- Cần chốt: nguồn thế cờ (soạn tay một bộ thế cờ), độ khó theo sao.

### D2. Tỉ thí võ công (tướng)
- Tấn công: thanh trượt ngang, bấm chuột trái hoặc Space đúng thời điểm để gây sát thương.
- Phòng thủ: bấm W / A / S / D đúng thời điểm để né đòn tướng đối phương tung ra.
- Dùng sprite tướng đi bộ (A5) và sprite chúa công (A4).
- Có thể dùng lại cho event đấu tay đôi (B1) nếu muốn trận solo do người chơi điều khiển.

## B7–B8. Event bổ sung (người chơi gửi thêm sau M16a)

- **B7 (làm ở M16b):** Tướng bất mãn, Dân chúng cầu cứu, Tù binh quan trọng, Nhóm người khả nghi, Đạo tặc cầu hòa, Tướng ta được địch chiêu hàng. Luật chi tiết ở GDD §18.
- **B8 (để M16e, cần trận đánh hoặc nhuệ khí tối đa):**
  - Đạo tặc bắt giữ quan chức: Cứu viện (mở trận, có thưởng) / Chuộc người (mất tài nguyên) / Bỏ mặc (trừ quan hệ với mọi gia tộc).
  - Mật thư bị đánh cắp: Thay đổi kế hoạch (mất thêm tài nguyên) / Bỏ qua (80% trận tiếp theo địch +2 nhuệ khí tối đa).
  - Đặc vụ báo tin khẩn cấp (cần có đặc vụ): Tin tưởng (50% tin thật: địch tấn công lượt sau, ta +3 nhuệ khí tối đa; tin giả: ta giao tranh với −3) / Mặc kệ (50% không sao, 50% địch tấn công lượt sau, ta −1).
  - Đã làm ở M16e (GDD §21). Thêm sau khi chơi thử: thủ lĩnh đạo tặc theo lượt, event thủ lĩnh thách đấu (cử tướng bất kỳ), thách đấu khi thảo phạt.

## Đợt 3 (sau M18h, 08/12/2026): Thế giới sống động hơn

| Milestone | Nội dung | Độ khó | Ghi chú |
|---|---|---|---|
| M19a | Gia tộc đánh nhau trên bản đồ 6×6: thôn tính (gia tộc giữ nhiều ô), sự kiện cầu viện có trận thật, hưởng lợi khi họ đánh nhau, đồng minh lớn mạnh thì kiêu ("Tham vọng"), cấp thành đếm theo ô | Khó | GDD §42 (đã chốt) |
| M19a-b | Mượn đường qua đất đồng minh để đánh gia tộc ở xa, tham chiến cùng đồng minh, gia tộc ghét ta ghét lây đồng minh và gọi ta cầu cứu | Vừa | GDD §43 (đã chốt) |
| M19b | Giai đoạn Thiên hạ 8 nước, 45 trấn (3×3), kéo + thu phóng bản đồ, 12 tướng | Khó | GDD §44 (đã chốt) |

## Đợt 4 (15/12/2026): Gameplay gốc

| Milestone | Nội dung | Độ khó | Ghi chú |
|---|---|---|---|
| M20a | AI tính trước mới xâm lược, mang 100% quân (đầu game nhẹ hơn); giữ mảnh (thành cấp 4) + xem trước mảnh (thành cấp 2 / 3 / 4), 30 lượt chuẩn bị theo độ khó | Vừa | GDD §45a (đã chốt) |
| M20b | Vùng 3×3 (+25%), hồ (2×2) và núi (3×3) có sẵn trên bản đồ, thảo nguyên + Trại ngựa, Bến cá, 4 mùa | Vừa–khó | GDD §45b (đã chốt) |
| M20c | Chỉ hàng đầu đánh, xếp hàng trước trận, hoán đổi hàng giữa trận, lệnh Đánh vòng | Khó | GDD §45c — đã làm (nhánh m20c/rows-and-flanking) |
| M20d | Kỹ năng tướng theo vũ khí | Vừa | GDD §45d, đã làm (nhánh m20d/general-skills) |
| M20e | Tướng sĩ v2 — tướng: nội tại, cây kỹ năng, sao chỉ mở trần | Lớn | GDD §46 — đã merge (PR #75) |
| M20f | Tướng sĩ v2 — mưu sĩ: nội tại, cây, mưu kế tự tung cả trận | Lớn | GDD §46 — đã merge (PR #76) |
| M20g | Phủ tướng sĩ + quân sư theo đạo quân Thiên hạ | Lớn | GDD §46 — đã merge (PR #77) |

## Đợt 5 (18/12/2026): Chiều sâu — trận đánh, nội chính, tướng sĩ

Thứ tự đã chốt (dễ trước, khó sau; cái trước mở đường cho cái sau). Chi tiết ở GDD §47.

| Milestone | Nội dung | Độ khó | Ghi chú |
|---|---|---|---|
| M21a | Trận đánh rõ ràng: hoạt ảnh riêng từng loại lính, hiệu ứng xung kích, số liệu và khắc chế hiện rõ để biết nên xây quân theo hướng nào | Vừa | GDD §47a |
| M21b | Địa hình trận (đồng bằng, rừng, đồi, sông) + thời tiết theo mùa (mưa, tuyết, sương mù) | Vừa–khó | GDD §47b |
| M21c | Chiếu chỉ theo lượt + Danh vọng và tước vị của Chúa công | Vừa | GDD §47c — đã merge (PR #80) |
| M21d | Quốc sách (số ô theo tước vị) | Vừa | GDD §47d, đã merge (PR #81) |
| M21e | Nghiên cứu kỹ thuật + Kỳ quan | Khó | GDD §47e, đã merge (PR #82) |
| M21f | Trung thành (thấp chỉ giảm sức, không ai bỏ đi) + Tâm nguyện tướng sĩ (bỏ Duyên phận) | Lớn | GDD §47f, đã merge (PR #83) |
| M21g | Dân số (nhà dân gộp khu, tuyển lính trừ dân), lòng dân và 5 mức thuế; không cần nhân công | Khó | GDD §47g, đã merge (PR #84) |

Ý tưởng để dành (chưa biết dùng vào đâu): chọn một cái lợi kèm một cái hại ngẫu nhiên thấy trước, kiểu bullet hell. Từng thử ở Quốc sách, bỏ vì khó cân bằng.

Không làm trong đợt này: máy công thành, phong tước tướng sĩ, tuổi và hậu duệ.

## Đợt 6 (19/12/2026): Game sống động

Chi tiết ở GDD §48.

| Milestone | Nội dung | Ghi chú |
|---|---|---|
| M22a | Pháo hoa khi xây xong, sản lượng bay lên, đặt đất nảy, dân làng theo lòng dân | xong (PR #85) |
| M22b | Tỉ thí: né / đỡ / phản đòn, đối thủ khác nhau | xong (PR #86) |
| M22c | Trận đánh (kỹ năng tướng, rung, cờ, nhạc dồn dập) và bản đồ Thiên hạ (cờ đi dần, chiếm thành, đoàn buôn, mùa) | xong (PR #87, #88) |
| M22d | Giao diện mượt, chuyển cảnh, màn ra mắt 5–6★, thăng tước vị, âm thanh nền và nhạc theo mùa | xong (PR #89) |

## Đợt 7 (21/12/2026): giữ chân người chơi ở đầu ván

Ưu tiên của người chơi: đầu ván trước, quân đội cuối ván và Phân chia thiên hạ để sau.

Đo bằng máy chơi thử (6 ván × 15 lượt, đặt mọi mảnh lên đất trống, xây công trình sản xuất ngay khi đủ, không tuyển quân, không tính kết quả trận): lượt 12–14 bản đồ 12×12 gần kín, 9 công trình sản xuất đủ giới hạn ở lượt 10, tài nguyên cơ bản dư 130–380. Sau đó phải chờ thôn tính gia tộc đầu tiên.

| Milestone | Nội dung | Ghi chú |
|---|---|---|
| M23a | Bỏ thảo nguyên, nông trại cấp 3 thành Trang trại | xong, đã duyệt (GDD §49a) |
| M23b | Đặt đất vui hơn: mỗi cạnh chạm đất cùng loại +1 tài nguyên ngay, đủ vùng 3×3 thưởng lớn; mảnh thừa đổi ra tài nguyên | xong, đã duyệt (GDD §49b) |
| M23c | Chuyện trên bản đồ: đất hoang có điểm khám phá; đất của ta sau vài lượt có thể hiện dấu chấm than sự kiện, ô kho báu, hầm ngục (ý của người chơi) | xong (GDD §49c) |
| M23d | Mở khóa dần cho người mới, hướng dẫn còn khoảng 6 bước, có nút mở hết | đã merge (PR #92, GDD §49d) |

## Đợt 8 (22/12/2026): Quản lý quân

Tham khảo Sengoku Rance. Đã chốt: quân gắn với tướng, lính từ quân dự bị, mỗi tướng một việc mỗi lượt (GDD §50).

| Milestone | Nội dung | Ghi chú |
|---|---|---|
| M24a | Bộ của tướng: mỗi tướng cầm 3–6 đơn vị (sao, Thống suất), quân trấn thủ, đi đánh chọn nhiều bộ, thảo phạt / hầm ngục / đạo quân chọn theo tướng | đã merge (PR #93, GDD §50a) |
| M24b | Quân dự bị: doanh trại luyện dân thành lính, bù quân và tuyển từ dự bị | đã merge (PR #94, GDD §50b) |
| M24c | Mỗi tướng một việc mỗi lượt: ra trận, luyện quân, mộ binh, tuần thành, tỉ thí, nghỉ | đã merge (PR #95, GDD §50c) |

## Đợt 9 (22/12/2026): Quân có ý nghĩa trong trận

Giữ cốt lõi Đợt 8, không thêm hệ thống mới phải học. Mục tiêu: chia quân có ý nghĩa trong trận, và có lý do để không bỏ qua mọi trận (GDD §51).

| Milestone | Nội dung | Ghi chú |
|---|---|---|
| M25a | Gộp đơn vị thiếu quân cùng loại, nút Tự chia quân trấn thủ cho các tướng | đã merge (PR #96, GDD §51a) |
| M25b | Trận pháp của bộ: 4 trận pháp tự nhận theo thành phần lính, gợi ý còn thiếu gì | đã merge (PR #97, GDD §51b) |
| M25c | Quyết sách giữa trận lớn: tối đa 2 lần dừng với 2 lựa chọn; bỏ qua trận thì máy chọn | đã merge (PR #98, GDD §51c) |

## Đợt 10 (22/12/2026): Tướng địch

Tham khảo Nobunaga's Ambition, Sengoku Rance: tướng địch bắt được, chiêu hàng được; gia tộc có tộc trưởng có tên (GDD §52).

| Milestone | Nội dung | Ghi chú |
|---|---|---|
| M26a | Bắt sống tướng địch (gia tộc, Thiên hạ, cướp, phản loạn), ngục giam 3 người trong thành: chiêu hàng, thả, chém, đòi chuộc | đã merge (PR #99) |
| M26b | Tộc trưởng có tên, chân dung, thoại theo tính cách; xin quy thuận khi bị thôn tính | đã merge (PR #100) |

### Để dành

- Tướng địch: bắt và chiêu hàng; mỗi gia tộc / nước có tướng có tên, chân dung, thoại riêng.
- Chư hầu và ngoại giao ở Phân chia thiên hạ có việc để làm mỗi lượt, có hậu quả thấy rõ.

## Đợt 11 (23/12/2026): Con tin, quân công, trận và thiên hạ

Chi tiết ở GDD §53.

| Milestone | Nội dung | Ghi chú |
|---|---|---|
| M27a | Con tin và cống nạp hai chiều: gia tộc yếu có thể gửi tướng làm con tin thay hàng cống; gia tộc mạnh đòi ta nộp cống, gửi con tin họ chỉ định, hoặc khước từ | đã merge (PR #101) |
| M27b | Chiến công của bộ + đặc tính đơn vị lão luyện | đã merge (PR #102) |
| M27c | Thời tiết đổi giữa trận + màn ăn mừng sau trận lớn | đã merge (PR #103) |
| M27d | Hội đồng chư hầu ở Thiên hạ, có chư hầu sớm | đã merge (PR #104) |
| M27e | Sự kiện thiên hạ lớn (GDD §53e): a thiên tai, tranh ngôi, tỉ võ; b Man tộc, ngọc tỉ | đã làm |
| M27f | Bộ trang bị (GDD §53f) | đã làm |
| M27g | Ngày đêm (GDD §53g) + lễ hội | đã merge (PR #109, #110) |

## Đợt 12 (23/12/2026): Công trình có đất diễn

Chi tiết ở GDD §54. Làm trước M27e.

| Milestone | Nội dung | Ghi chú |
|---|---|---|
| M28a | Duy trì tốn gỗ, đá từ cấp 3; lò rèn 3 cột và ghép 3 món; kỳ quan kén đất, xây được hai | đã làm (GDD §54a–c) |
| M28b | Việc để giao (Y quán, Chùa, Học quán, Quan phủ); hướng từ cấp 3 (Chợ, Kho lương, Trạm lính canh, Doanh trại); viền nhấp nháy báo công trình rảnh | đã làm (GDD §54d) |
| M28c | Cutscene sân khấu nhỏ: khánh thành kỳ quan, hội đồng chư hầu và phong vua, thành chính lên cấp | xong (GDD §54e) |

## Đợt 13 (25/12/2026): Cân bằng

Từ kết quả bot chơi nhiều ván. Chi tiết ở GDD §55.

| Milestone | Nội dung | Ghi chú |
|---|---|---|
| M29a | Gượng dậy sau thua trận: chừa dân, nhà trống hồi nhanh, địch tạm ngưng, nông trại chạy một nửa khi thiếu lương, tướng ăn ít hơn | đã làm |
| M29b | Liên minh khả thi cuối ván, điểm đất đổi ô sao ở chợ đen, bảng Giao quân hiện nội tại và kỹ năng | đã làm |
| M29c | Gia tộc lớn chậm hơn và nghỉ sau thôn tính, tài nguyên cơ bản có chỗ tiêu, quặng bớt bị rút | đã làm |

## Đợt 14: Hoàn thiện ván dài (GDD §56)
| Milestone | Nội dung | Ghi chú |
|---|---|---|
| M30a | Quốc sách làm lại (9 cái, 3 bậc, đặc quyền), tranh cho quốc sách và cây nghiên cứu | đã làm |
| M30e | Đấu tay đôi làm lại: màn riêng, Công / Nhử / Thủ, tuyệt chiêu, ngã ngựa, cảnh kết mực tàu | đã làm |
| M30b | Thiên hạ thuần chinh phạt: bỏ sự kiện tài nguyên và cướp phá, bộ lớn theo chiến công, AI theo cùng luật | đã làm |
| M30c | Đo và cân bằng Thiên hạ tới lúc lên ngôi | đã merge (PR #116) |
| M30d | Bớt thao tác: hành quân xa, giữ trấn, giao việc cho mọi tướng, phím tắt, tìm công trình | đã merge (PR #117) |
| M30f | Giao diện và đồ họa: khung hướng dẫn, chữ bị cắt, núi trên hai bản đồ, ô sao dịu lại, đạo quân di chuyển | đã merge (PR #118) |
| M30g | Đóng gói Windows v0.3 | đã merge (PR #119) |
| M30h | Bố cục đứng yên (thanh trên, thẻ chọn người, sự kiện, quốc sách), sửa trời tối sau đêm | đã merge (PR #120) |
| M30i | Rà lại mọi bảng: khung không co giãn sau khi bấm, Ván mới / Chúa công / Cài đặt vừa màn hình | đã merge (PR #121) |

## Đợt 15 (26/12/2026): Công thành, bản 0.4
Mỗi mốc bàn kỹ trước khi làm.

| Milestone | Nội dung | Ghi chú |
|---|---|---|
| M31a | Thành riêng cho từng nước trên bản đồ Thiên hạ; tranh lâu đài ở thẻ Thông tin của thành chính | đã merge (PR #122) |
| M31b-1 | Ta công thành hai ải (tường thành, trong thành), địch tự chọn cố thủ hay mở cổng, cấp thành trì | đã làm, chờ chơi thử |
| M31b-2 | Ta giữ thành theo cùng luật: xếp quân trên tường, mở cổng ra đánh, nâng cấp thành trì | |
| M31c | Tình nghĩa giữa các tướng: kết nghĩa, kình địch | |
| M31d | Đo lại thời gian lên ngôi, đóng gói v0.4 | |
