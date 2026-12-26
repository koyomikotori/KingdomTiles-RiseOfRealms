# Kingdom And Tetris — GDD v0.2

Tên tạm của dự án. Tài liệu này ghi lại các quyết định đã chốt; mục "Câu hỏi mở" là những thứ chưa quyết.

## 1. Tóm tắt

Game chiến thuật xây dựng vương quốc theo lượt, 2D pixel art, chơi đơn, Windows PC, Godot 4.5 + GDScript.

Người chơi đặt các mảnh đất (polyomino kiểu Tetris) để mở rộng lãnh thổ. Hình dạng và cách sắp xếp lãnh thổ quyết định sản lượng tài nguyên và loại quân có thể tuyển. Định kỳ địch tấn công, trận đánh diễn ra tự động trên chiến trường nhìn ngang.

## 2. Vòng lặp một lượt

1. Nhận 3 mảnh đất.
2. Đặt mảnh để mở rộng hoặc cải tạo lãnh thổ.
3. Xây công trình, tuyển quân, ngoại giao (từ M6).
4. Kết thúc lượt: thu tài nguyên theo địa hình, trả tiền nuôi quân.
5. Nếu có cướp / quân xâm lược đến, hoặc mình đi đánh → auto-battle (§7).
6. Xử lý sự kiện (nếu có).

Không còn "đợt địch theo mốc lượt cố định": địch đến từ cướp ngẫu nhiên và từ các gia tộc láng giềng (§7, §9).

## 3. Bản đồ

| Thông số | Giá trị |
|---|---|
| Kích thước lưới | 12×12 (cấu hình được, có thể lên 15×15) |
| Kích thước ô | 32×32 px |
| Camera | Lăn chuột để zoom, kéo chuột phải/giữa để di chuyển |
| Thành chính | 2×2, đặt giữa bản đồ |
| Lãnh thổ khởi đầu | Vùng 4×4 cỏ quanh thành |
| Hệ tọa độ | `Vector2i(x, y)`, x sang phải, y xuống dưới, (0,0) là góc trên trái |

Mỗi ô lưu riêng: **địa hình**, **quyền sở hữu**, **công trình**, **ô quan trọng** (sẽ thêm ở M2). Không gộp vào một biến `type`.

Ô chưa sở hữu là đất hoang, chưa có địa hình. Địa hình chỉ xuất hiện khi người chơi đặt mảnh đất lên.

### Địa hình v0.1

| Địa hình | Tài nguyên chính |
|---|---|
| Cỏ | — (đất trống để xây) |
| Ruộng | Lương thực |
| Rừng | Gỗ |
| Đồi đá | Đá (sau này: quặng) |

("Mỏ" là công trình đặt trên đồi đá, không phải địa hình.)

## 4. Cơ chế đặt đất

- Mảnh đất là một nhóm ô có hình dạng, mỗi ô trong mảnh có địa hình riêng (ngẫu nhiên theo trọng số của địa hình).
- Hình dạng v0.1: ô đơn, thanh 2, thanh 3, vuông 2×2, **L trái** và **L phải** (hai hình khác nhau, là ảnh gương của nhau).
- **Người chơi không xoay được mảnh.** Thay vào đó, mỗi hướng xoay của một hình là một mảnh riêng có thể được rút ra: L trái có 4 hướng, L phải có 4 hướng, thanh có ngang/dọc, vuông và ô đơn chỉ có 1. Mỗi hình được chia đều trọng số cho các hướng của nó, để hình nhiều hướng không bị rút ra nhiều hơn. (Thử nghiệm, có thể đổi sang cho xoay sau.)
- **Kết nối:** mảnh phải chạm cạnh (không tính chéo) với lãnh thổ hiện có, hoặc đè lên lãnh thổ hiện có.
- **Đè / thay thế:** mảnh mới được đặt đè lên đất đã đặt trước đó. Ô bị đè **mất địa hình cũ** (và mất sản lượng của nó), lấy địa hình của mảnh mới. Đây là cách cải tạo lãnh thổ.
  - Không được đè lên thành chính.
  - Ô có công trình khác: v0.1 **không cho đè** (xem câu hỏi mở).
- **Ô quan trọng:** khoảng 20% số mảnh có một ô quan trọng (đánh dấu ◆). Đè lên ô quan trọng thì mất nó.
- Đặt không hợp lệ thì không được thay đổi bản đồ và không tiêu thụ mảnh.
- Mỗi lượt nhận 3 mảnh mới. Không bắt buộc đặt hết; mảnh chưa đặt **bị bỏ** khi kết thúc lượt.
- Vì được phép đè lên lãnh thổ của mình, gần như luôn có chỗ đặt, nên v0.1 chưa cần cơ chế đổi mảnh.

## 5. Sản lượng

> **Đã thay bằng Kinh tế v2 (§8, "Kinh tế v2"):** đất không còn tự cho tài nguyên; chỉ công trình khai thác cho tài nguyên. Bảng dưới đây là luật cũ (M3–M11e).

Mỗi lượt, mỗi ô thuộc lãnh thổ cho sản lượng theo địa hình của nó:

| Địa hình | Sản lượng mỗi lượt |
|---|---|
| Cỏ | không có (đất trống để xây) |
| Ruộng | 1 lương thực |
| Rừng | 1 gỗ |
| Đồi đá | 1 đá |

Ví dụ: có 4 ô ruộng thì được 4 lương thực mỗi lượt. Đặt một ô rừng đè lên 1 trong 4 ô ruộng đó thì còn 3 lương thực + 1 gỗ mỗi lượt.

**Ô quan trọng ◆ cho sản lượng ×2** trên ô đó (ô cỏ ◆ vẫn không cho gì).

Tài nguyên được cộng vào kho khi bấm **Kết thúc lượt**, tính theo lãnh thổ lúc đó. Thanh trên cùng hiển thị kho và thu nhập mỗi lượt, ví dụ "Lương thực: 10 (+5)". Khi rê mảnh lên bản đồ, game cho biết thu nhập sẽ thay đổi thế nào nếu đặt ở đó.

Loại tài nguyên nằm trong `data/resources/`, sản lượng của địa hình nằm trong trường `yields` của file địa hình.

Các quy tắc kề nhau (cụm ruộng, trại gỗ cạnh rừng, mỏ cạnh đồi…) **tạm gác lại**; chỉ thử thêm nếu sau khi chơi thử thấy việc xếp đất còn thiếu chiều sâu.

## 6. Liên kết bản đồ ↔ chiến trường

Bản đồ ảnh hưởng chiến đấu trực tiếp chứ không chỉ qua tài nguyên:

- ~~Có rừng (đủ số lượng) → mở khóa cung thủ.~~ (bỏ ở M13)
- Có đồng cỏ lớn liền mạch → mở khóa kỵ binh.
- Có đồi đá + mỏ → mở khóa lính khiên, sau này là quân trang bị nặng.
- Tướng có thể nhận buff theo địa hình lãnh thổ.

## 7. Chiến đấu — kiểu Ninja Village (Kairosoft)

### 7.1 Ba loại xung đột

| Loại | Xuất hiện khi | Thua thì | Thắng thì (đề xuất) |
|---|---|---|---|
| **Cướp** | Ngẫu nhiên mỗi lượt, hoặc do sự kiện | Mất một phần tài nguyên | Thu một ít chiến lợi phẩm |
| **Quân xâm lược** | Gia tộc láng giềng có quan hệ xấu tấn công | Mất đất ở phía biên giáp kẻ địch | Quan hệ / uy tín thay đổi, có thể đòi bồi thường |
| **Đi xâm lược** | Người chơi đem quân đánh vùng xung quanh | Mất **toàn bộ** quân + bồi thường tài nguyên | Chiếm vùng / tài nguyên |

**Toàn bộ quân tham chiến** trong mọi trận.

### 7.2 Cướp

- Từ lượt 6, mỗi lượt có **15%** khả năng cướp xuất hiện.
- **Không báo trước:** cướp đến ngay đầu lượt, trận đánh diễn ra luôn.
- Quân cướp đông dần theo số lượt (cấu hình trong `data/raids/bandits.tres`).
- **Thua:** mất 30% mỗi loại tài nguyên, và lính còn sống mất thêm 30% mỗi loại (tháo chạy). Lính chết trong trận thì vẫn mất như thường.
- **Thắng:** nhận một ít tài nguyên theo số cướp bị đánh bại. Sau này: kinh nghiệm cho tướng, mưu sĩ, lính.
- **Trạm lính canh:** mỗi trạm giảm 4% tỉ lệ cướp, tối đa 3 trạm (M14d: 1 trạm ở thành cấp 1, +1 mỗi cấp thành, tối đa 5 từ M21g), tốn phí duy trì mỗi lượt. Nếu không trả đủ phí duy trì thì lượt đó trạm không có tác dụng. Sau này có thể thêm tác dụng khác.

### 7.3 Quân xâm lược & mất đất

Bản đồ vương quốc có 4 cạnh tương ứng 4 hướng trên bản đồ thế giới. Thua trước quân xâm lược đến từ hướng nào thì mất các ô lãnh thổ sát cạnh đó: ô trở lại đất hoang, công trình trên đó bị phá. Thành chính không bao giờ mất. Cần có bản đồ thế giới (§9) để biết hướng.

### 7.4 Trận đánh theo pha (bản M5, sẽ thay bằng §7.6)

Mỗi loại lính có **hàng** (trước / giữa / sau) và **kiểu đánh** (cận chiến / cung / súng). Quân tính theo **số lượng**, không tính từng con.

1. **Súng** (nếu có): hai phe nổ súng cùng lúc, sát thương vào **hàng đầu** của đối phương.
2. **Cung**: tên bắn vòng lên rồi rơi xuống, sát thương **chia đều cho cả 3 hàng** của đối phương (dàn trải nên yếu hơn mỗi hàng).
3. **Xung phong**: bộ binh (sau này cả tướng, kỵ binh) lao vào nhau giữa chiến trường. Mỗi hiệp, toàn bộ lính cận chiến đánh vào hàng đầu còn sống của đối phương; cung thủ vẫn bắn yểm trợ với 50% sức.
4. Sau mỗi bước: phe nào chết hết, hoặc **còn dưới 40% quân** ban đầu thì tan vỡ và thua. Hết 8 hiệp mà chưa phân thắng bại thì phe còn tỉ lệ quân cao hơn thắng (bằng nhau thì phe phòng thủ thắng).

Sát thương của một nhóm = số lính còn sống × max(1, công − thủ của mục tiêu) × hệ số pha × ngẫu nhiên ±10%. Hai phe ra đòn cùng lúc trong mỗi bước.

Không có quân thì thua ngay.

### 7.5 Hiển thị (M6)

Màn hình ngang, chia theo bề ngang:

| 10% | 18% | 44% | 18% | 10% |
|---|---|---|---|---|
| Thông tin phe 1 (tên, số lính, sĩ khí từng đơn vị) | Xạ thủ phe 1 | Chiến trường cận chiến | Xạ thủ phe 2 | Thông tin phe 2 |

(Ban đầu là 5/20/50/20/5; tăng khung thông tin lên 10% để đủ chỗ hiện tên đơn vị, đọc được cả trên điện thoại.)

- Phe của người chơi luôn ở bên trái.
- Mỗi hình lính đại diện cho 4 lính.
- Luôn mở màn hình trận đánh khi có cướp; có nút **Bỏ qua** để mô phỏng nốt và xem kết quả ngay.
- Thông tin luôn hiện sẵn, không cần rê chuột (chuẩn bị cho bản điện thoại).

- Súng: loạt đạn li ti bay vụt qua chiến trường.
- Cung: tên bay lên khỏi khung hình, rồi rơi xuống từ phía trên.
- Xung phong: bộ binh + tướng (cưỡi ngựa) lao vào, va chạm ở giữa.
- Mỗi hình lính đại diện cho một nhóm lính; khi thiệt hại đủ số lượng thì hình bị thổi bay ra phía sau, ra khỏi khung hình.
- Nút điều khiển: **tạm dừng**, **tăng tốc**, **rút lui** (§7.6).
- Kết thúc: bảng thống kê thiệt hại của cả 2 phe và sát thương gây ra theo loại lính (đã có từ M5).

### 7.6 Chiến đấu v2 — chỉ số lính, sĩ khí, rút lui (đã chốt)

**Chỉ số của một đơn vị lính:**

| Chỉ số | Ý nghĩa |
|---|---|
| **HP / Number** | Số lính còn lại của đơn vị. Bị đánh thì số lính giảm. |
| **Melee Attack** | Sát thương khi đánh gần. |
| **Melee Defense** | Giảm sát thương nhận từ đánh gần. |
| **Armor** | Giảm sát thương nhận từ đạn và tên. |
| **Charge Attack** | Sát thương cộng thêm, chỉ ở **lần lao vào giao tranh đầu tiên**; sau đó không còn tác dụng. |
| **Morale** (sĩ khí) | Giảm khi tướng chết, và khi số lính giảm xuống dưới các mốc nhất định. Về 0 thì cả đơn vị **bị loại khỏi trận như bị tiêu diệt hoàn toàn**, dù vẫn còn lính. |
| **Range Attack** | Sát thương đánh xa. Chỉ đơn vị dùng súng hoặc cung mới có. |

**Đánh xa:**
- **Súng:** nã một loạt đạn duy nhất ở đầu trận, sau đó không tham gia trận đánh nữa.
- **Cung:** bắn nhiều loạt tên, cách nhau một khoảng thời gian. Cung càng tốt thì bắn càng nhanh (chỉ số thời gian nạp tên).

**Rút lui:** trong trận có nút **Rút lui**, dùng được bất cứ lúc nào. Rút lui thì trận đó tính là **thua**, nhưng toàn bộ quân chỉ thiệt hại **50%** thay vì bị đánh tan. Dùng khi tiền tuyến đã vỡ và muốn giữ lại hậu tuyến (súng, cung).

**Hệ quả kỹ thuật:** vì có rút lui giữa trận và cung bắn theo thời gian, trận đánh chuyển sang mô phỏng **theo thời gian** (tick), có thể chạy từng bước. Màn hình trận đánh điều khiển bộ mô phỏng: tạm dừng thì ngừng gọi, tăng tốc thì chạy nhiều tick mỗi khung hình, rút lui thì kết thúc ngay. Bộ mô phỏng vẫn thuần logic, có seed và test headless được (test có thể giả lập "rút lui ở giây thứ X").

**Đơn vị (squad):** mỗi lần tuyển được **một đơn vị gồm nhiều lính** (ví dụ kiếm sĩ: 20 lính). Trên màn hình trận đánh, mỗi đơn vị chỉ vẽ vài hình đại diện (ví dụ 5 hình cho 20 lính) để tránh lag, giống Ninja Village. Mỗi đơn vị là một quân riêng, có số lính và sĩ khí riêng (sau này: kinh nghiệm riêng). Giá tuyển và phí nuôi tính theo đơn vị.

**Quản lý đơn vị:**
- **Bổ sung quân:** cuối mỗi lượt, đơn vị thiếu quân tự hồi 10% quân số chuẩn (25% trước M13b; M14d: + cấp của mỗi doanh trại, tính theo %) (làm tròn lên, không vượt chuẩn), **miễn phí** (đã tốn lương thực nuôi quân). Cần có ít nhất 1 doanh trại.
- **Giới hạn số đơn vị:** thành chính cho 2, mỗi doanh trại thêm 4; tối đa 3 doanh trại (tổng 14). Sau này: nâng cấp / mở rộng thành để tăng giới hạn và mở rộng ra đất hoang mới.
- **Giải tán:** người chơi có thể giải tán một đơn vị (ví dụ còn quá ít quân, hoặc muốn thay bằng loại tốt hơn). Không hoàn tài nguyên.
- Không có gộp đơn vị.

**Sĩ khí:** mỗi loại lính có mức sĩ khí riêng; lính càng tốt sĩ khí càng cao (như Shogun 2). Sĩ khí giảm mỗi khi đơn vị mất thêm 25% quân, và khi tướng chết (khi có tướng). Về 0 thì đơn vị **vỡ**.

**Kết thúc trận:** phe có toàn bộ đơn vị bị vỡ hoặc chết hết thì thua. Hết giờ (120 giây) mà bên tấn công chưa thắng thì **bên tấn công thua** (như Total War): ta đánh gia tộc / thảo phạt mà hết giờ là thất bại; bị cướp / xâm lược mà cầm cự đủ 120 giây là thắng. Cả hai phe cùng vỡ một lúc thì phe còn tỉ lệ quân cao hơn thắng (bằng nhau thì phe phòng thủ thắng).

**Thiệt hại khi thua** (cả thua thường lẫn rút lui):
- Đơn vị **đã vỡ** (hết quân hoặc hết sĩ khí): **mất sạch**.
- Đơn vị **chưa vỡ** (rút lui, hoặc khi hết giờ): **giữ 50%** số lính còn lại.
- Tài nguyên vẫn bị mất như thua bình thường (cướp: 30%).
- Phe thắng: đơn vị bị vỡ vẫn giữ số lính sống sót (họ quay về sau trận).

## 8. Công trình & quân đội

- Prototype: 3 tài nguyên (lương thực, gỗ, đá). Quặng và vàng thêm khi có quân cao cấp / tướng.
- Tất cả chỉ số nằm trong file dữ liệu (`data/buildings/`, `data/units/`), không viết cứng trong code.

### Công trình (M4)

- Xây trong lãnh thổ, chọn ở tab **Xây dựng**, có bóng xem trước giống mảnh đất.
- Xây xong thì trừ tài nguyên. Không đủ tài nguyên hoặc chỗ không hợp lệ thì không xây và không trừ gì.
- Mảnh đất không được đè lên công trình.

| Công trình | Giá | Điều kiện | Tác dụng |
|---|---|---|---|
| Doanh trại | 6 gỗ, 2 đá | Ô cỏ, tối đa 1 | Cho phép tuyển quân |
| Trạm lính canh | 4 gỗ, 3 đá | Ô cỏ, tối đa 3 | −4% khả năng bị cướp mỗi trạm; duy trì 1 lương thực/lượt |

Công trình có thể có phí duy trì. Phí này được trả sau tiền nuôi quân; nếu không đủ thì lượt đó công trình tạm ngưng tác dụng.

### Quân lính (M4)

- Tuyển ở tab **Quân đội**. Mỗi lính tốn **1 lương thực mỗi lượt** để nuôi.
- Thanh tài nguyên hiển thị thu nhập ròng (sản lượng trừ nuôi quân).
- Cuối lượt: thu sản lượng trước, rồi trả tiền nuôi quân. Nếu không đủ lương thực, lính **bỏ đi** (nhóm đông nhất bỏ trước) cho đến khi đủ.

Mỗi lần tuyển được 1 đơn vị; giá và phí nuôi tính theo đơn vị.

| Lính | Số lính | Hàng / kiểu | Cận chiến | Phòng thủ | Giáp | Xung kích | Sĩ khí | Bắn xa / nạp | Giá | Điều kiện |
|---|---|---|---|---|---|---|---|---|---|---|
| Kiếm sĩ | 20 | Trước / cận chiến | 9 | 7 | 5 | 5 | 8 | — | 3 lương thực, 1 đá | Doanh trại |
| Thương binh | 20 | Giữa / cận chiến | 6 | 9 | 4 | 3 | 7 | — | 2 lương thực, 2 gỗ | Doanh trại |
| Cung thủ | 15 | Sau / cung | 3 | 2 | 2 | 1 | 5 | 6 / 5 giây | 2 lương thực, 3 gỗ | Doanh trại (M13: bỏ điều kiện rừng) |
| Cướp cầm dao | 16 | Trước / cận chiến | 6 | 3 | 1 | 4 | 4 | — | (địch) | |
| Cướp cung | 10 | Sau / cung | 2 | 1 | 0 | 0 | 3 | 4 / 6 giây | (địch) | |

Số đơn vị cướp = 1 + lượt × 0.15. Cân bằng hiện tại (mô phỏng 200 trận mỗi trường hợp): lượt 6 cần 1 đơn vị, lượt 12 khoảng 2, lượt 20–30 khoảng 4 đơn vị (2 kiếm sĩ + 1 thương binh + 1 cung thủ). Trận kéo dài khoảng 7–40 giây tùy chênh lệch lực lượng.

Sau này: lính khiên, kỵ binh, lính súng; tướng (1 tướng võ + 1 quân sư mẫu).

### Công trình khai thác, tài nguyên mới, cấp thành chính (M11c, đã chốt)

**Tài nguyên mới:** Khoáng sản (giá trị giao thương 3), Gỗ cứng (2), Ngựa (3). Dùng để nâng cấp thành và sau này tuyển tướng, kỵ binh, quân tinh nhuệ. Lương thực, gỗ, đá là **tài nguyên cơ bản**.

**Công trình khai thác** (1 ô, xây trên ô đúng địa hình trong lãnh thổ). Phần sinh ra cộng thêm vào sản lượng sẵn có của ô; đặt trên ô ◆ thì sản lượng của công trình ×2. Không trả nổi phí duy trì thì công trình ngừng khai thác lượt sau, giống các công trình khác.

| Công trình | Đặt trên | Cần thành | Mỗi lượt | Giá xây | Phí duy trì |
|---|---|---|---|---|---|
| Mỏ khai thác | Đồi | Cấp 2 | +2 Đá, +1 Khoáng sản | 8 Gỗ, 4 Đá | 1 Lương thực |
| Xưởng gỗ | Rừng | Cấp 2 | +2 Gỗ, +1 Gỗ cứng | 6 Gỗ, 4 Đá | 1 Lương thực |
| Trại ngựa | Ruộng | Cấp 3 | +1 Lương thực, +1 Ngựa | 8 Gỗ, 2 Đá | không |

Giới hạn: Mỏ khai thác 3, Xưởng gỗ 3, Trại ngựa 2.

**Thành chính 6 cấp** (nút "Nâng cấp thành chính" trong tab Xây dựng, có hiệu lực ngay). Mỗi cấp thêm **1 chỗ cho đơn vị lính**, mở khóa công trình, và sau này (M11d) cho tuyển **tướng tới N sao** ở cấp N.

| Lên cấp | Giá |
|---|---|
| 2 | 20 Gỗ, 20 Đá |
| 3 | 30 Gỗ, 30 Đá, 10 Khoáng sản |
| 4 | 40 Đá, 20 Khoáng sản, 15 Gỗ cứng |
| 5 | 60 Đá, 35 Khoáng sản, 30 Gỗ cứng |
| 6 | 80 Đá, 50 Khoáng sản, 45 Gỗ cứng, 20 Ngựa |

Các con số sẽ cân bằng lại sau. Chiến thắng Hòa bình thịnh vượng (§9b) chỉ tính thu nhập của 3 tài nguyên cơ bản.

### Kinh tế v2 (làm cùng M11f, đã chốt)

**Lý do:** tránh lạm phát tài nguyên, người chơi farm quá nhanh.

**Khởi đầu:** vào game có sẵn **80 Lương thực, 80 Gỗ, 80 Đá** và **10 Khoáng sản, 10 Gỗ cứng, 10 Ngựa**.

**Đất không tự cho tài nguyên nữa.** Mảnh đất chỉ mở rộng lãnh thổ và cho địa hình để xây. Tài nguyên chỉ đến từ **công trình khai thác**, và công trình cho nhiều hơn trước. Ô ◆ vẫn nhân đôi sản lượng của công trình đặt trên nó.

**Công trình khai thác** (đều xây được từ thành cấp 1; **Trại ngựa đổi thành Nông trại**):

| Công trình | Đặt trên | Cấp 1 | Cấp 2 | Cấp 3 | Cấp 4 | Cấp 5 | Cấp 6 |
|---|---|---|---|---|---|---|---|
| Nông trại | Ruộng | 5 LT | 8 LT | 11 LT, 1 Ngựa | 13 LT, 2 Ngựa | 15 LT, 3 Ngựa | 18 LT, 4 Ngựa |
| Xưởng gỗ | Rừng | 5 Gỗ | 8 Gỗ, 1 Gỗ cứng | 10 Gỗ, 2 Gỗ cứng | 12 Gỗ, 3 Gỗ cứng | 14 Gỗ, 4 Gỗ cứng | 17 Gỗ, 5 Gỗ cứng |
| Mỏ khai thác | Đồi | 5 Đá | 8 Đá, 1 Khoáng sản | 10 Đá, 2 Khoáng sản | 12 Đá, 3 Khoáng sản | 14 Đá, 4 Khoáng sản | 17 Đá, 5 Khoáng sản |

Sản lượng đã tăng nhẹ sau lần chơi thử đầu (trước là 4 / 6–7 / 8–9 … / 14–15).

**Nâng cấp công trình:** bấm vào công trình → tab Nâng cấp. Cấp công trình **không vượt cấp thành chính** (thành cấp 3 mới nâng công trình lên cấp 3). Giá lên cấp N = **N × giá xây**, từ cấp 3 thêm **(N − 2) × 2 Khoáng sản và 2 Gỗ cứng**. Phí duy trì tăng **1 Lương thực mỗi cấp** trên cấp 1. Di chuyển giữ nguyên cấp; phá hủy hoàn lại 50% giá xây.

**Giới hạn số công trình:** mỗi loại **3 cái ở thành cấp 1, +1 mỗi cấp thành** (cấp 6: 8 cái), áp dụng cho **mọi công trình**, kể cả Doanh trại (Trạm lính canh: từ M14d là 1, +1 mỗi cấp thành, tối đa 4).

**Thành chính không đổi kích thước** (2×2). Bản đầu cho thành lớn thêm 1 ô mỗi phía ở cấp 2, 4, 6, nhưng **đã bỏ sau khi chơi thử**: phải chờ có đủ ô cỏ quanh thành làm game khó quá.

**Mưu sĩ Nội chính:** "+% sản lượng" nay áp dụng cho toàn bộ sản lượng công trình khai thác (không còn sản lượng đất).

**Để sau:** Doanh trại nâng cấp khi có loại lính mới cần doanh trại cấp cao; Trạm lính canh cấp cao thành **Sở cảnh sát** (giảm cướp nhiều hơn và hạn chế các sự kiện xấu mới).

**Bảng công trình (kiểu Kairosoft, chốt sau khi chơi thử M11c):** tab Xây dựng chỉ để **xây mới** (mỗi công trình ghi số đang có / tối đa, khóa khi chưa đủ cấp thành hoặc đã đủ số). **Bấm vào công trình trên bản đồ** mở bảng của nó:
- Tab **Thông tin** (mô tả, vị trí, sản lượng, phí duy trì, số đang có) và **Nâng cấp** (hiện chỉ thành chính có nâng cấp).
- Thao tác bên dưới: **Nâng cấp** (thành chính) · **Di chuyển** · **Phá hủy**. Bấm thao tác thì bảng ghi rõ nó sẽ làm gì, rồi chờ **Xác nhận** / **Hủy**.
- **Di chuyển:** miễn phí, chọn ô mới trên bản đồ (cùng luật như xây: trong lãnh thổ, đúng địa hình, ô trống), Esc để hủy.
- **Phá hủy:** hoàn lại 50% giá xây, không hoàn tác được.
- Thành chính không phá hủy hay di chuyển được.

### Bố cục tab và thi công mất lượt (M12d, đã chốt)

**Thanh tab bên phải:** rộng 340 px (trước 300); 4 nút tab Đất / Xây dựng / Quân đội / Tướng sĩ rộng bằng nhau.

**Tab Xây dựng và Quân đội** chỉ còn thông tin những gì đang có:
- Trên cùng một nút dài **Xây dựng công trình** / **Tuyển lính** mở bảng ở giữa màn hình.
- Tab Xây dựng: cấp thành, **Đội thợ** đang dùng / tối đa, rồi mỗi loại công trình đang có một dòng: hình, số đang có / tối đa (kể cả đang thi công), tổng phí duy trì của loại đó.
- Tab Quân đội: số đơn vị / chỗ, tổng tướng, mưu sĩ Quân sự, mỗi loại lính đang có một dòng (hình, số đơn vị và lính, tổng phí nuôi), rồi danh sách đơn vị (cấp, kinh nghiệm, giải tán).

**Bảng Xây dựng (giữa màn hình, kiểu Kairosoft):**
- Danh mục trên đầu: **Tất cả / Sản xuất / Quân sự / Hành chính** (`BuildingData.category`). Hiện có: Sản xuất = Nông trại, Xưởng gỗ, Mỏ khai thác; Quân sự = Doanh trại; Hành chính = Trạm lính canh. Sau này: Trại tập bắn, Võ trường, Chuồng ngựa chiến, Học viện quân sự, Xưởng rèn khí giới (mở lính cao cấp); Sở cảnh sát, Chính viện, Quan phủ (chưa chốt tác dụng).
- Bên trái danh sách công trình (khóa khi chưa đủ cấp thành / đã đủ số), bên phải hình, công dụng tóm tắt, chi phí, số lượt xây và nút **Xây dựng**: bảng đóng lại, chọn chỗ đặt nền móng trên bản đồ.
- **Bảng Tuyển lính** làm cùng kiểu, danh mục theo hàng quân (Tất cả / Tiền tuyến / Hậu tuyến). Lính vẫn **tuyển ngay**, không mất lượt.

**Thi công mất lượt:**
- Xây mới mất `BuildingData.build_turns` lượt: Trạm lính canh 1, Nông trại / Xưởng gỗ / Mỏ / Doanh trại 2.
- Nâng cấp công trình mất số lượt bằng **cấp mới** (lên cấp 3: 3 lượt); thành chính mất **cấp mới + 1**.
- Trả tiền khi đặt nền móng / bắt đầu nâng cấp. Số lượt giảm 1 ở mỗi lần kết thúc lượt; về 0 thì xong.
- **Đang thi công thì ngừng hoạt động:** không sản xuất, không phí duy trì, không tính vào chỗ đơn vị, bổ sung quân, giảm cướp, điều kiện tuyển lính / đặc tính / sự kiện. Thành chính đang nâng cấp vẫn giữ mọi giới hạn của cấp cũ nhưng đóng Chiêu hiền tới khi xong.
- Trên bản đồ: giàn giáo + số lượt còn lại. Bấm vào chỉ hiện lượt hoàn thành và nút **Phá hủy** (hoàn 50% giá đã trả); với công trình / thành đang nâng cấp là **Hủy nâng cấp** (hoàn 50%, về cấp cũ). Không di chuyển được khi đang thi công.
- **Đội thợ:** số công trình thi công cùng lúc (kể cả thành) tối đa **1 + cấp thành**.
- Save cũ: công trình đã có coi như xong.
- Để sau: trả thêm để xây nhanh (cân bằng ở M14).

### Ruộng đất xung quanh, tháp canh, thành chứa quân (M14d, đã chốt)

Mục tiêu: ô đất trống bớt vô dụng; người chơi muốn đặt nhiều ô cùng loại quanh công trình khai thác, hoặc xây công trình ở chỗ có nhiều ô cùng loại.

- **Ô xung quanh:** Nông trại / Xưởng gỗ / Mỏ nhận thêm **2 tài nguyên cơ bản** (lương thực / gỗ / đá) từ **mỗi ô cùng loại đất kề bên** (8 ô xung quanh: ruộng / rừng / đồi), **ô ◆ cho 4**. Chỉ tính ô trong lãnh thổ và **chưa có công trình** đứng trên. Số này không đổi theo cấp công trình. Một ô nằm giữa hai công trình cùng loại thì **cho cả hai**.
- **Ô của chính công trình làm ra ít hơn 1** tài nguyên cơ bản ở mọi cấp (nông trại cấp 1: 5 → 4, cấp 6: 18 → 17; trên ô ◆ vẫn nhân đôi sau khi trừ). Tài nguyên phụ (ngựa, gỗ cứng, khoáng sản) giữ nguyên.
- Đang thi công hoặc thiếu phí duy trì thì cũng không nhận từ ô xung quanh. Mưu sĩ Nội chính cộng % trên cả phần này.
- Giao diện: bảng công trình ghi "Trong đó từ ô đất xung quanh"; bấm vào một ô đất thấy nó cho công trình bên cạnh bao nhiêu; khi đặt mảnh đất thì dòng sản lượng tính cả phần ô xung quanh thay đổi.
- **Trạm lính canh:** thành cấp 1 chỉ xây được **1 trạm**, **+1 mỗi cấp thành**, **tối đa 5** (M21g).
- **Thành chính chứa quân:** thành cấp 1 chứa **3** đơn vị, mỗi cấp +1 (cấp 6: **8**); mỗi doanh trại vẫn thêm 4 chỗ.
- **Ván mới có sẵn 3 đơn vị** đủ quân: Kiếm binh, Thương binh, Cung thủ nông dân.
- **Doanh trại cấp N tăng tốc hồi quân thêm N × 0.5%**, cộng thẳng vào mức gốc 5% (M16a, trước là 10% + N%; 6 doanh trại cấp 5: 5% + 15% = **20%** mỗi lượt). Vẫn cần ít nhất 1 doanh trại thì mới hồi quân; doanh trại đang thi công không tính.
- Tiếp theo: các công trình hành chính (M14e, bên dưới).

### Công trình hành chính (M14e, đã chốt)

Tất cả xây trên **ô cỏ**, mục **Hành chính** trong bảng Xây dựng. Như mọi công trình: thiếu phí duy trì hoặc đang thi công thì không có tác dụng.

| Công trình | Mở ở thành | Số lượng | Cấp | Tác dụng |
|---|---|---|---|---|
| **Chợ** | 2 | 1 ở thành cấp 2, +1 mỗi cấp thành (cấp 6: 5) | không | Mỗi chợ: +10 giá trị hàng đổi được với mỗi gia tộc mỗi lượt (40 → 90), giá lợi hơn 3% (tối đa 15%) |
| **Kho lương** | 2 | như Chợ | không | Mỗi kho: giữ lại 10% tài nguyên khỏi bị cướp (quân cướp và quân xâm lược; tối đa 50%), giảm 2% lương thực nuôi quân và tướng |
| **Học quán** | 2 | 1 | 6 (≤ cấp thành) | Mỗi lượt mọi tướng và mưu sĩ +5 × cấp kinh nghiệm |
| **Y quán** | 2 | 1 | 6 (≤ cấp thành) | Tướng / mưu sĩ bị thương hồi gấp đôi (−2 lượt mỗi lượt); tổng tướng gục ngã ít chết hơn 4% × cấp; thua trận thì quân còn sống giữ 50% + 4% × cấp |
| **Quan phủ** | 3 | 1 | 6 (≤ cấp thành) | +4% × cấp sản lượng công trình khai thác (tối đa 24%) |
| **Sở cảnh sát** | 3 | 1 | 4 (≤ cấp thành − 2) | Chiêu mộ và cử đặc vụ (bên dưới); duy trì 2 lương thực, 2 gỗ, 2 đá |

Giới hạn số lượng tính từ cấp thành mở khóa công trình: +1 mỗi cấp thành **trên** cấp đó.

**Đặc vụ (Sở cảnh sát):** *(đã bỏ ở M18f-a, xem §33c)*
- Bấm vào Sở cảnh sát: tab **Thông tin**, **Nâng cấp**, **Chiêu mộ đặc vụ**, **Đặc vụ**. Tab Tướng sĩ có nút **Đặc vụ** dưới danh sách tướng / mưu sĩ, mở thẳng tab Đặc vụ của Sở cảnh sát (chưa xây thì nút bị khóa và ghi lý do).
- Sở cảnh sát cấp N giữ được **N đặc vụ**. Ứng viên: 3 người, sao tới **cấp thành** (tỉ lệ như Chiêu hiền), đổi mới sau 5 lượt hoặc trả 20 lương thực để đổi ngay. Tuyển **trả một lần** 30 + 20 × sao lương thực và 10 × sao gỗ, **không có phí nuôi**. Đặc vụ không có trang bị, chỉ có tên, sao, cấp và kinh nghiệm. Có thể sa thải.
- **Cấp đặc vụ 1–10:** mỗi lượt làm nhiệm vụ +10 kinh nghiệm, lên cấp N cần 100 × N; cấp tối đa = 4 + số sao (1★ tới cấp 5, 6★ tới cấp 10).
- **Giao nhiệm vụ:** chọn đặc vụ đang rảnh → bản đồ chiến dịch mở ra → chọn một gia tộc bất kỳ chưa bị thôn tính (cả bản đồ, không cần gần) → bảng chọn nhiệm vụ. **Mỗi gia tộc chỉ nhận 1 đặc vụ** cùng lúc (nút Cử đặc vụ khóa với lý do "Đã có đặc vụ ở đây"). Trên bản đồ, bảng gia tộc cũng có nút **Cử đặc vụ**. Mỗi nhiệm vụ kéo dài **10 lượt**:
  - **Tăng quan hệ:** +cấp đặc vụ quan hệ mỗi lượt với gia tộc đó (cấp 1: +1 … cấp 10: +10), như quà tặng (mờ dần theo thời gian).
  - **Phá hoại:** quân gia tộc đó hồi chậm hơn: trừ thẳng vào mức hồi 10% của họ 1 / 1.5 / 2 / 2.5 / 3 / 3.5 / 4 / 4.5 / 5 / 6% theo cấp 1–10.
- **Bị lộ:** lượt đầu nhiệm vụ có **3%** bị lộ (Sở cảnh sát mỗi cấp trên 1 giảm 1%, thấp nhất 0.5%), **mỗi lượt ở lại thêm +1%** (lượt 10: 12%; sở cấp 4: 0.5% → 9.5%). Sống sót trọn 10 lượt: ~46% với sở cấp 1, ~60% với sở cấp 4. Không rút về sớm được. Bị lộ thì bị giết với tỉ lệ **40% − 5% × sao** (mất hẳn), không thì trốn về; nhiệm vụ dừng và quan hệ với gia tộc đó **−10**. Xong nhiệm vụ thì đặc vụ về, rảnh để giao việc mới. Gia tộc đặc vụ đang ở bị sáp nhập thì nhiệm vụ dừng ngay và đặc vụ về an toàn (không còn bị lộ, M14h).

### Tướng (M11d, đã chốt)

**Một tổng tướng cho cả đạo quân.** Vương quốc giữ tối đa **1 + cấp thành** tướng (2 ở thành cấp 1 … 7 ở cấp 6; M26a, trước đó là 3; giai đoạn Thiên hạ 12) (đều tốn phí nuôi): một người làm **tổng tướng**, những người khác dự bị (thay khi tổng tướng bị thương hoặc tử trận). Có thể sa thải tướng (có xác nhận).

**Sao (1–6) và chỉ số:** mỗi tướng có **Võ lực** và **Thống suất** (mỗi chỉ số 1–10). Số sao quyết định **tổng điểm** hai chỉ số; tổng điểm và cách chia đều ngẫu nhiên (sao càng cao tổng càng cao, nhưng vẫn có may rủi).
- **Võ lực:** mỗi điểm **+1,5% tấn công cận chiến và xung phong** cho cả đạo quân (M20e; trước là 3%), cận vệ +3%.
- **Thống suất:** mỗi điểm **+0,25 sĩ khí** và **+1% phòng thủ** (cận chiến và giáp) cho cả đạo quân (M20e; trước là 0,4 và 2%), cận vệ +3%.
- Chỉ cộng cho quân của vương quốc, không cộng cho quân đồng minh gửi đến.

| Sao | Tổng Võ + Thống | Cận vệ | Giá tuyển | Phí nuôi/lượt |
|---|---|---|---|---|
| 1★ | 6–7 | 6 kỵ binh | 30 Lương thực, 20 Gỗ | 2 Lương thực |
| 2★ | 7–8 | 7 | 40 Lương thực, 20 Gỗ, 5 Ngựa | 3 Lương thực |
| 3★ | 8–9 | 8 | 60 Lương thực, 10 Khoáng sản, 10 Ngựa | 4 Lương thực |
| 4★ | 9–10 | 8 | 80 Lương thực, 20 Khoáng sản, 10 Gỗ cứng, 15 Ngựa | 5 Lương thực, 1 Khoáng sản |
| 5★ | 10–11 | 9 | 100 Lương thực, 35 Khoáng sản, 20 Gỗ cứng, 20 Ngựa | 6 Lương thực, 2 Khoáng sản |
| 6★ | 11–12 | 10 | 140 Lương thực, 50 Khoáng sản, 30 Gỗ cứng, 30 Ngựa | 8 Lương thực, 3 Khoáng sản |

(Tổng chỉ số và cận vệ thu hẹp ở M20e, xem §46: sao chỉ mở trần.)

**Đặc tính** — *đã bỏ ở M20e, thay bằng nội tại (§46.3); bảng dưới chỉ còn để tham khảo, ván cũ đổi đặc tính sang nội tại cùng tên.* Trước đây tướng từ **2★** có 1 đặc tính, **chỉ kích hoạt khi lãnh thổ đạt điều kiện**:

| Đặc tính | Điều kiện | Hiệu ứng |
|---|---|---|
| Thợ săn rừng | Từ 12 ô rừng | Cung thủ +25% sát thương bắn |
| Thiết kỵ | Từ 3 nông trại | Xung phong +30% |
| Giữ thành | Khi phòng thủ (cướp, xâm lược) | +2 sĩ khí, +10% phòng thủ |
| Sinh ra trên núi | Từ 10 ô đồi | +15% phòng thủ |
| Tướng đồn điền | Từ 15 ô ruộng | +1,5 sĩ khí |
| Tiên phong | Từ 3 doanh trại | Hàng đầu +15% tấn công cận chiến |

**Chiêu hiền:** bấm vào thành chính → tab **Chiêu hiền**: 3 ứng viên (tên, sao, Võ lực, Thống suất, nội tại, giá). Số sao không vượt **cấp thành**; sao càng cao càng hiếm. Danh sách đổi sau mỗi **5 lượt**, hoặc trả **20 Lương thực** để đổi ngay. Tab **Tướng**: xem tướng, chọn tổng tướng, sa thải. Phí nuôi tướng trả cùng phí nuôi quân; thiếu lương thực thì quân đào ngũ trước.

**Trong trận:** tổng tướng ra trận cùng một **đơn vị cận vệ kỵ binh** riêng (cờ vàng), **đứng giữa, trước hàng đầu** của đội hình. Cận vệ mạnh như tướng trong Total War Three Kingdoms: chỉ số cao hơn hẳn lính thường, **mỗi cận vệ gây sát thương bằng 4 lính và cần 5 đòn mới ngã**, và còn mạnh thêm theo tướng (+5% tấn công mỗi điểm Võ lực, +5% phòng thủ mỗi điểm Thống suất, ngoài phần cộng cho cả quân). Loại lính có thêm 2 chỉ số chung cho việc này: sát thương mỗi lính và máu mỗi lính (lính thường = 1). Cận vệ **bị vỡ hoặc bị diệt → tướng ngã**: mọi đơn vị phe đó **−3 sĩ khí**. Sau trận: **30% tử trận, 70% bị thương nghỉ 3 lượt** (không ra trận; tướng dự bị không tự thay, người chơi chọn). Không có tổng tướng ra trận được thì quân đi đánh không tướng.

**Sự kiện tướng:**
- **Tướng lạc xin đầu quân:** tướng 1–3★, trả một ít lương thực để nhận (cần còn chỗ).
- **Hàng tướng xin quy thuận:** đầu lượt ngay sau khi sáp nhập một gia tộc, khả năng cao; tướng 3–5★.

### Kinh nghiệm và cấp (M11e, đã chốt)

**Đơn vị lính — 3 cấp:** **Tân binh** (0 XP) → **Cựu binh** (100 XP) → **Tinh nhuệ** (300 XP).

| Cấp | Cộng thêm |
|---|---|
| Tân binh | — |
| Cựu binh | +2 tấn công cận chiến (xạ thủ: +2 tấn công tầm xa), +2 phòng thủ cận chiến, +2 sĩ khí |
| Tinh nhuệ | +4 / +4 / +4 |

**Nhận XP:**
- **Trận đánh:** mỗi đơn vị còn sống sau trận (không vỡ) nhận **+20**, thêm **+2 mỗi lính địch nó hạ**, thêm **+20 nếu phe mình thắng**.
- **Huấn luyện:** có ít nhất 1 doanh trại thì mỗi lượt mọi đơn vị nhận **+10**, nhưng huấn luyện chỉ đưa tới **Cựu binh** (khoảng 10 lượt). **Tinh nhuệ** chỉ đạt được qua trận đánh. Miễn phí. *(Đổi ở M18f-a, xem §33c: thêm theo cấp doanh trại, doanh trại cấp 6 huấn luyện tới Tinh nhuệ.)*

**Lính bổ sung pha loãng kinh nghiệm:** XP là trung bình mỗi lính, lính mới có 0 XP, nên khi thêm lính (bổ sung cuối lượt, sự kiện): XP mới = XP cũ × lính cũ / tổng lính. Đơn vị mất một nửa quân rồi bổ sung đầy còn khoảng nửa XP và có thể tụt cấp.

**Tướng:** bắt đầu ở **cấp 1**, cấp tối đa = **2 + số sao** (1★: cấp 3, 6★: cấp 8). Lên cấp tiếp theo cần **100 × cấp hiện tại** XP.
- Chỉ **tổng tướng ra trận** nhận XP: **+30** mỗi trận, **+30 nếu thắng**, **+5 mỗi lính địch cận vệ hạ**. Tướng ngã trong trận vẫn nhận XP nếu sống sót (bị thương). Tướng dự bị không lên cấp.
- Mỗi cấp được **1 điểm**; người chơi tự cộng vào **Võ lực** hoặc **Thống suất** trong tab Tướng. Điểm chưa dùng được giữ lại.

**Hiển thị:** tab Quân đội (ký hiệu cấp + thanh XP mỗi đơn vị), màn hình trận (ký hiệu cấp cạnh tên đơn vị), tab Tướng (cấp, thanh XP, nút cộng điểm). Báo cáo sau trận chưa ghi lên cấp; bố cục các tab sẽ gọn lại ở M12.

**Để sau:** quân gia tộc có cấp; **Thảo phạt đạo tặc** — icon đỏ hiện ở góc màn hình, cử 1 tướng, 1 mưu sĩ và vài đơn vị đi như một chuyến commission (kiểu mini game thảo phạt trong Dungeon Village của Kairosoft): cutscene màn hình ngang, một hàng quân xếp theo loại tiến từ trái sang phải, đánh qua từng ải tới khi chinh phục hết hoặc thua hết; nhận tài nguyên, kinh nghiệm, trang bị. Cách này cho tướng dự bị có việc làm.

### Mưu sĩ (M11f, đã chốt)

**Mưu sĩ:** tối đa **3**, tách riêng với tướng. Mỗi người có tên, **sao 1–6** và **3 chỉ số (1–10)**: **Nội chính**, **Ngoại giao**, **Mưu lược**. Tổng 3 chỉ số theo sao, khoảng 1,5 lần tổng của tướng cùng sao (1★: 5–7 … 6★: 27–30). Giá tuyển và phí nuôi như tướng cùng sao. Mưu sĩ không có đặc tính; bản sắc là **bộ mưu kế**.

**Chức vụ:** 3 chức, mỗi chức giao cho 1 mưu sĩ. Mưu sĩ chỉ có tác dụng khi đang giữ chức và không bị thương; chức dùng đúng chỉ số của nó.

| Chức | Chỉ số | Mỗi điểm |
|---|---|---|
| **Nội chính** | Nội chính | +2% sản lượng công trình khai thác (Kinh tế v2); −2% giá xây công trình và nâng cấp thành; −2% phí nuôi quân và tướng |
| **Ngoại giao** | Ngoại giao | Trao đổi tài nguyên có lợi hơn 2%; +3% khả năng gia tộc nhận hợp đồng, liên minh, bất tương xâm, nghị hòa; −4% mức cảnh giác của gia tộc (M16a, trước là 2% / 3%); +3% quan hệ nhận được khi tặng quà |
| **Quân sự** | Mưu lược | Ra trận cùng quân: +0,3 sĩ khí và +2% tấn công tầm xa cho quân của vương quốc; dùng mưu kế đầu trận |

Phần cộng và phần giảm của Nội chính làm tròn tới số nguyên gần nhất (ví dụ giảm 16% của 6 Gỗ = 1 Gỗ).

**Mưu kế:** mưu sĩ N sao có **N mưu kế khác nhau**, rút ngẫu nhiên khi tạo từ kho 8 mưu kế (xem được trước khi tuyển). Chỉ mưu sĩ giữ chức Quân sự dùng mưu kế. **Đầu trận, trước khi giáp chiến**, mỗi mưu kế tung xúc xắc riêng: tỉ lệ **25% + 3% mỗi điểm Mưu lược** (Mưu lược 10 → 55%). Sức mạnh cũng tăng theo Mưu lược (ML):

| Mưu kế | Hiệu ứng |
|---|---|
| Hỏa công | Đơn vị địch đông nhất mất 4% + 0,45% × ML lính (giảm ở M14i) |
| Mưa tên | Mọi đơn vị địch mất 2% + 0,3% × ML lính |
| Trống trận | Toàn quân mình +1 + 0,2 × ML sĩ khí |
| Phục binh | Toàn quân địch −1 − 0,2 × ML sĩ khí |
| Ly gián | Đơn vị địch đông nhất −2 − 0,4 × ML sĩ khí |
| Bày trận | Hàng đầu quân mình +5% + 1% × ML phòng thủ cận chiến |
| Khích tướng | Toàn quân mình +5% + 1% × ML tấn công cận chiến |
| Nghi binh | Xạ thủ địch −10% − 2% × ML tấn công tầm xa |

Màn hình trận hiện dòng chữ cho mỗi mưu kế thành công (ví dụ "Mưu sĩ X dùng Hỏa công!").

**Rủi ro:** mưu sĩ Quân sự đứng sau, không có cận vệ. Chỉ khi **thua trận**: 50% bị thương nghỉ 3 lượt (mất tác dụng chức). Không tử trận.

**Kinh nghiệm và cấp** (như tướng): bắt đầu cấp 1, tối đa 2 + sao, lên cấp tiếp theo cần 100 × cấp hiện tại; mỗi cấp 1 điểm, người chơi tự cộng vào một trong 3 chỉ số.
- Mưu sĩ giữ chức **Nội chính / Ngoại giao**: **+10 XP mỗi lượt** (chậm).
- Mưu sĩ giữ chức **Quân sự**: không nhận XP theo lượt; mỗi trận ra trận **+30**, **+30 nếu thắng** (sau này thêm Thảo phạt).

**Chiêu hiền:** danh sách vẫn **3 ứng viên chung cho cả tướng và mưu sĩ** (mỗi ứng viên 50% là mưu sĩ), sao theo cấp thành, đổi sau mỗi 5 lượt hoặc trả 20 Lương thực. Tuyển mưu sĩ cần còn chỗ (số tối đa theo cấp thành, §46.5).

**Giao diện:** bảng thành chính thêm tab **Mưu sĩ**: mỗi mưu sĩ có chức đang giữ, 3 chỉ số, cấp và kinh nghiệm, bộ mưu kế, nút giao chức (Nội chính / Ngoại giao / Quân sự; giao chức đang có người thì hai người đổi chỗ), nút cộng điểm, sa thải. Tab Chiêu hiền ghi rõ ứng viên là tướng hay mưu sĩ.

**Để sau:** gia tộc có mưu sĩ dùng mưu kế; sự kiện mưu sĩ xin đầu quân; mưu sĩ đi Thảo phạt.

### Lính và công trình quân sự mới (M13, đã chốt)

**Doanh trại có cấp** (tối đa 6, không vượt cấp thành; vẫn được xây nhiều cái để có thêm chỗ đơn vị). Bậc lính theo **Doanh trại cấp cao nhất** đang có:
- Cấp 1: Kiếm binh nông dân, Thương binh nông dân, Cung thủ nông dân (ba loại hiện có, đổi tên). **Bỏ điều kiện 3 ô rừng của Cung thủ.**
- Cấp 3: Kiếm sĩ tinh nhuệ, Thương binh tinh nhuệ, Cung thủ tinh nhuệ.
- Cấp 6: Kiếm vệ hoàng gia, Trường thương vệ binh, Cung thủ thiện xạ.

**4 công trình Quân sự mới:** xây **trên ô cỏ**, cần **thành cấp 3**, mỗi loại **1 cái**, **3 cấp**, cấp tối đa = cấp thành − 2 (thành 3 → cấp 1, thành 4 → cấp 2, thành 5 → cấp 3), như Xưởng rèn.

| Công trình | Cấp 1 | Cấp 2 | Cấp 3 |
|---|---|---|---|
| Chuồng ngựa chiến | Kỵ binh nhẹ (+ Doanh trại 1) | Kỵ binh thương (+ Doanh trại 3) | Kỵ binh nặng (+ Doanh trại 6) |
| Trại bắn tên | Nỏ binh nông dân (+ Doanh trại 1) | Nỏ binh chuyên nghiệp (+ Doanh trại 3) | Nỏ binh tinh nhuệ (+ Doanh trại 6) |
| Võ trường | Đao thuẫn binh nông dân (+ Doanh trại 1) | Đao thuẫn binh kỳ cựu (+ Doanh trại 3) | Đao thuẫn vệ binh tinh nhuệ (+ Doanh trại 6) |
| Học viện quân sự | Pháo binh nhẹ (+ Doanh trại 3) | Pháo binh nặng (+ Doanh trại 6) | Lính hỏa mai tinh nhuệ (+ Doanh trại 6 + Võ trường 3) |

**Hàng quân và vai trò:**
- **Hàng trước:** Kiếm binh (mạnh giáp lá cà, yếu khi bị xung kích), Thương binh (cùng hàng với Kiếm binh; **chống xung kích**: giảm sát thương xung kích nhận vào và đánh mạnh hơn vào kỵ binh), Kỵ binh (xung kích rất mạnh, đứng cùng hàng với cận vệ tướng; tốn Ngựa).
- **Hàng giữa:** Đao thuẫn binh (phòng thủ cận chiến và giáp cao, đỡ tên tốt, giữ đội hình).
- **Hàng sau:** Cung thủ; Nỏ binh (bắn chậm hơn, **xuyên giáp**: bỏ qua một phần Giáp mục tiêu, Cung thủ không có); Pháo binh (chỉ khai hỏa **1 lần đầu trận**, sát thương cực lớn, trúng mọi hàng; pháo nặng mạnh hơn pháo nhẹ); Lính hỏa mai (nã 1 phát cực mạnh đầu trận rồi **tiến lên cận chiến** như bộ binh công thủ toàn diện, cảm hứng Samurai Flintlock của Shogun 2).
- Bảng Tuyển lính vẫn chia theo hàng quân (Tất cả / Tiền tuyến / Hàng giữa / Hậu tuyến); loại chưa mở ghi rõ cần công trình nào cấp mấy.
- **Không nâng bậc** đơn vị đã tuyển: muốn lính mạnh hơn thì tuyển đơn vị mới.

**Số liệu ban đầu** (cận chiến / phòng thủ / giáp / xung kích / sĩ khí, bắn xa; chỉnh khi chơi thử):

| Lính | Lính/đơn vị | Chỉ số | Giá | Nuôi/lượt |
|---|---|---|---|---|
| Kiếm binh nông dân | 20 | 9/7/5/5/8 | 3 Lương, 1 Đá | 1 Lương |
| Thương binh nông dân | 20 | 6/9/4/3/7, chống xung kích 40% | 2 Lương, 2 Gỗ | 1 Lương |
| Cung thủ nông dân | 15 | 3/2/2/1/5, bắn 6 | 2 Lương, 3 Gỗ | 1 Lương |
| Kiếm sĩ tinh nhuệ | 20 | 12/9/7/6/10 | 5 Lương, 2 Đá, 1 Khoáng | 2 Lương |
| Thương binh tinh nhuệ | 20 | 8/12/6/4/9, chống 50% | 4 Lương, 3 Gỗ, 1 Khoáng | 2 Lương |
| Cung thủ tinh nhuệ | 15 | 4/3/3/1/7, bắn 8 | 4 Lương, 4 Gỗ, 1 Gỗ cứng | 2 Lương |
| Kiếm vệ hoàng gia | 20 | 15/11/9/7/13 | 8 Lương, 3 Đá, 3 Khoáng | 3 Lương |
| Trường thương vệ binh | 20 | 10/15/8/5/12, chống 60% | 7 Lương, 4 Gỗ, 3 Khoáng | 3 Lương |
| Cung thủ thiện xạ | 15 | 5/4/4/1/9, bắn 11 | 6 Lương, 4 Gỗ, 3 Gỗ cứng | 3 Lương |
| Kỵ binh nhẹ | 12 | 7/5/3/10/9 | 3 Lương, 3 Ngựa | 2 Lương |
| Kỵ binh thương | 12 | 8/6/5/14/10 | 4 Lương, 4 Ngựa, 1 Khoáng | 2 Lương |
| Kỵ binh nặng | 12 | 10/9/8/16/12 | 6 Lương, 5 Ngựa, 3 Khoáng | 3 Lương |
| Nỏ binh nông dân | 15 | 3/3/3/1/5, bắn 7, xuyên giáp 30% | 3 Lương, 3 Gỗ | 1 Lương |
| Nỏ binh chuyên nghiệp | 15 | 4/4/4/1/7, bắn 9, xuyên 40% | 4 Lương, 3 Gỗ, 2 Gỗ cứng | 2 Lương |
| Nỏ binh tinh nhuệ | 15 | 5/5/5/1/9, bắn 11, xuyên 50% | 6 Lương, 4 Gỗ, 3 Gỗ cứng | 3 Lương |
| Đao thuẫn binh nông dân | 20 | 7/11/9/3/9 | 3 Lương, 2 Gỗ, 1 Đá | 1 Lương |
| Đao thuẫn binh kỳ cựu | 20 | 9/13/11/4/11 | 5 Lương, 2 Gỗ, 2 Khoáng | 2 Lương |
| Đao thuẫn vệ binh tinh nhuệ | 20 | 11/15/13/5/13 | 7 Lương, 3 Gỗ, 3 Khoáng | 3 Lương |
| Pháo binh nhẹ | 8 | 2/2/2/0/6, 1 phát 25 trúng mọi hàng | 4 Lương, 4 Gỗ cứng, 3 Khoáng | 2 Lương |
| Pháo binh nặng | 8 | 2/3/3/0/7, 1 phát 40 trúng mọi hàng | 6 Lương, 6 Gỗ cứng, 5 Khoáng | 3 Lương |

M14i giảm sát thương pháo ~15%: sát thương mỗi lính pháo nhẹ 5 → 4,25, pháo nặng 7 → 6.
| Lính hỏa mai tinh nhuệ | 15 | 10/9/6/4/11, 1 phát 14 rồi cận chiến | 6 Lương, 2 Gỗ cứng, 4 Khoáng | 3 Lương |

Save cũ: đơn vị Kiếm sĩ / Thương binh / Cung thủ trở thành bậc nông dân (giữ nguyên chỉ số); Doanh trại đã có là cấp 1.

**Đã làm (M13):** Doanh trại đang nâng cấp không tính khi tuyển (như mọi công trình đang thi công). Bốn công trình mới xây mất 3 lượt, phí duy trì 1 Lương (+1 mỗi cấp). Nỏ nạp 7 giây (cung 5, thiện xạ 4,5). Pháo: mỗi khẩu đánh như 5 (nhẹ) / 7 (nặng) người. Thương binh đánh kỵ binh mạnh hơn đúng bằng tỉ lệ chống xung kích. Quân các lang tộc vẫn chỉ dùng bậc nông dân (để cân bằng ở M14).

**Tiện lợi (M13b, đã chốt):** bảng Tuyển lính chia theo loại (Tất cả / Kiếm / Thương / Đao thuẫn / Kỵ binh / Cung / Nỏ / Hỏa khí, nút xuống 2 hàng); tên lính tô màu theo bậc (nông dân nâu, tinh nhuệ bạc, hoàng gia vàng) ở bảng tuyển và tab Quân đội; loại chưa đủ công trình hiện mờ. Tên tướng và mưu sĩ tô màu theo sao như độ hiếm trang bị (1–2★ xám, 3★ xanh lá, 4★ xanh lam, 5★ tím, 6★ vàng); trong bảng thông tin tướng sĩ, phím ← → (hoặc hai nút ← → dưới chân dung, kèm số thứ tự, M14g) chuyển sang người trước / sau. Tự bổ sung quân giảm từ 25% xuống 10% mỗi lượt; quân lang tộc vẫn hồi +2 lính mỗi lượt.

**Bản đồ sinh động (M13c, đã chốt):** ô bản đồ 48 px (ô đất vẽ 24×24), công trình giữ cỡ 32 px đứng giữa ô nên quanh nó có lối đi. Trên các mép ô (khe giữa các công trình) có dân làng đi giữa thành chính và ruộng / xưởng gỗ / mỏ rồi vác lúa, gỗ, đá về; xe bò chở hàng từ mỏ và xưởng gỗ; lính tuần tra (1 tốp cho 3 đơn vị) từ doanh trại và công trình quân sự ra biên giới, mặc màu của bạn; ngựa quanh chuồng ngựa chiến và trang trại cấp 3; hươu ở rừng ngoài lãnh thổ; chim bay ngang. Mỗi công trình có một vòng animation nhỏ 4 khung (khói, cờ bay, lưỡi cưa, quặng lấp lánh, đầu ngựa, mũi tên bay vào bia, lửa lò rèn…), công trình đang xây có thợ gõ búa. Menu có nút "Hiệu ứng bản đồ: Bật/Tắt", lưu theo máy.

**Để sau:** công trình sản xuất trên ô cỏ (×2 sản lượng) khi có tài nguyên mới; công trình Hành chính (Sở cảnh sát, Quan phủ, Chính viện).

### Trang bị (M12e, đã chốt)

**Ô trang bị:** mỗi người 3 ô, món của tướng và của mưu sĩ khác nhau.

| | Tướng | Mưu sĩ |
|---|---|---|
| Vũ khí | +Võ lực; 5 loại: **Đao** (+cận chiến cận vệ), **Thương** (+xung kích), **Kiếm** (+phòng thủ), **Kích** (+cận chiến và xung kích, ít hơn), **Chùy** (đòn cận chiến bỏ qua một phần **Phòng thủ** địch) | Quạt / Bút: +Mưu lược |
| Giáp | Cận vệ thêm Phòng thủ và Giáp (đỡ cả cận chiến lẫn tên đạn), giảm khả năng tử trận | Áo bào: +Nội chính |
| Phụ kiện | +Thống suất | Ấn / Ngọc bội: +Ngoại giao |

Trong trận chỉ cận vệ nhận phần thêm theo loại vũ khí; Võ lực / Thống suất vẫn có tác dụng như cũ (§8 Tướng).

**Độ hiếm** (màu viền ô và icon):

| Bậc | Màu | Chỉ số chính | Hiệu ứng |
|---|---|---|---|
| Thường | xám | +1 | — |
| Tốt | xanh lá | +2 | — |
| Hiếm | xanh dương, họa tiết nhỏ | +3 | 1 |
| Sử thi | tím, họa tiết vừa | +4 | 2 |
| Huyền thoại | vàng, họa tiết nhiều | +6 | 2 hiệu ứng mạnh |

- Hiệu ứng lấy ngẫu nhiên trong bộ của tướng (+2 sĩ khí toàn quân, +10% sát thương cận vệ, +3% cận chiến / phòng thủ toàn quân, −8% khả năng tử trận, +25% kinh nghiệm) hoặc của mưu sĩ (+5% tỉ lệ mưu kế khi giữ Quân sự; +3% sản lượng, −3% giá xây, −3% phí nuôi khi giữ Nội chính; +15% quan hệ khi tặng quà khi giữ Ngoại giao; +25% kinh nghiệm). Hiệu ứng của món Huyền thoại ×2. Giáp tướng: mỗi điểm +5% phòng thủ cận vệ và −3% khả năng tử trận (tối thiểu 5%). Vũ khí tướng, mỗi điểm: Đao +4% cận chiến cận vệ, Thương +6% xung kích, Kiếm +4% phòng thủ, Kích +2% cận chiến và +3% xung kích, Chùy bỏ qua 3% phòng thủ địch.
- **Huyền thoại** là món có tên, hiệu ứng cố định, **mỗi món chỉ có 1 trong một ván**: Thanh long đao, Đồ long đao, Trượng bát xà mâu, Phương thiên họa kích, Ỷ thiên kiếm, Bát qua chùy…, và vài món cho mưu sĩ (quạt lông, sách binh pháp, ấn ngọc).

**Nguồn trang bị:**
- **Xưởng rèn khí giới** (công trình Quân sự, cần thành **cấp 3**, tối đa **1 xưởng**, không tăng theo cấp thành). Nâng cấp xưởng tối đa bằng cấp thành − 2 (thành 3 → xưởng 1 … thành 6 → xưởng 4). Bấm vào xưởng: chọn loại món (vũ khí / giáp / phụ kiện, cho tướng hay mưu sĩ), trả Khoáng sản + Gỗ cứng, **2 lượt** sau ra 1 món. Mỗi lúc rèn 1 món; đang rèn thì không nâng cấp xưởng, mất xưởng thì mất món đang rèn. Giá 6 Khoáng sản + 6 Gỗ cứng, +2 mỗi cấp xưởng. Xưởng chỉ ra tới **Sử thi**; tỉ lệ Thường / Tốt / Hiếm / Sử thi: cấp 1 55/30/13/2, cấp 2 40/35/20/5, cấp 3 25/37/28/10, cấp 4 15/33/35/17.
- **Chiến lợi phẩm:** đi đánh thắng 35% rơi đồ (Thường 30, Tốt 30, Hiếm 22, Sử thi 13, Huyền thoại 5), phòng thủ thắng 12% (50/30/15/5/0); Huyền thoại chỉ có ở đây, ở sự kiện và sau này ở mini game Thảo phạt đạo tặc, tỉ lệ thấp.
- **Sự kiện:** vài sự kiện mới tặng đồ.

**Kho đồ:** chung, tối đa **20 món** (xem ở tab Trang bị). Món đang ở trên người khác cùng loại (tướng / mưu sĩ) cũng hiện trong danh sách, kèm mặt và tóm tắt người đó, nút **Đổi** (món người hiện tại đang đeo ở ô đó chuyển sang người kia). Bảng tướng sĩ giữ một kích thước cố định; nội dung dài thì cuộn. Mỗi lượt mới bảng bên phải quay về tab Đất. Sa thải thì đồ đang đeo về kho; **tử trận thì mất luôn đồ đang đeo**. Phân rã món không cần để lấy lại một ít Khoáng sản / Gỗ cứng. Tab Trang bị có nút **Đến xưởng rèn** (M14h): mở ngay tab Rèn của Xưởng rèn, chọn sẵn loại (tướng / mưu sĩ) và ô đang xem; chưa có xưởng thì nút khóa kèm lý do.

**Khung chân dung theo sao** (vẽ lại, hào nhoáng hơn; ô trang bị dùng cùng kiểu theo độ hiếm): 1–2★ đồng · 3★ xanh lá · 4★ xanh dương, họa tiết nhỏ · 5★ tím, họa tiết vừa · 6★ vàng, họa tiết nhiều.

**Hình ảnh:** mỗi món một icon pixel. Tổng tướng ra trận cầm đúng loại vũ khí đang đeo (chưa đeo: kiếm thường). Sửa luôn: cổ và đầu ngựa của tổng tướng quá to / dài; vũ khí của lính bị cắt mất đầu (mũi giáo…) ở frame đâm thứ 2.

## 9. Bản đồ thế giới & ngoại giao

- Thêm tab/nút **Ngoại giao**. Bấm vào thì mở một màn hình bản đồ lớn: vương quốc của mình ở một vị trí, các gia tộc / vương quốc xung quanh hiển thị quanh đó.
- Với mỗi gia tộc: xem quan hệ, giao thương (trao đổi tài nguyên), kết liên minh, tuyên chiến.
- Quan hệ xấu thì gia tộc đó có thể gửi quân xâm lược (§7.3). Người chơi cũng có thể đem quân đánh họ.
- Mỗi gia tộc nằm ở một hướng so với vương quốc của mình, quyết định cạnh nào của bản đồ vương quốc bị mất đất khi thua.

**Thế giới làm sẵn** (đã chốt) (khoảng 5–6 gia tộc, mỗi gia tộc một file dữ liệu: tên, vị trí, tính cách, sức mạnh, quan hệ ban đầu). Lý do:
- Dễ cân bằng và dễ viết sự kiện / cốt truyện cho từng gia tộc.
- Ít việc hơn nhiều so với một bộ sinh bản đồ ngẫu nhiên (sông, biển, địa lý…).
- Vì gia tộc là dữ liệu, sau này vẫn có thể thêm chế độ sinh ngẫu nhiên ra các file đó mà không phải viết lại hệ thống.

Biển, sông: chưa làm, để sau.

### 9.1 Bản đồ thế giới (M8)

- Nút **Ngoại giao** trên thanh trên cùng mở màn hình bản đồ thế giới (toàn màn hình).
- Bản đồ dạng **điểm vùng nối đường**: vương quốc ở giữa, mỗi gia tộc là một điểm, có đường nối giữa các vùng giáp nhau.
- Chạm vào một gia tộc → bảng bên phải: mô tả, tính cách, sức mạnh, hướng, quan hệ, tài nguyên dư/thiếu, và các hành động.
- **Bảng lệnh kiểu Shogun 2** (chốt sau M9b): thanh bên phải chỉ có phần tóm tắt và **mỗi lệnh một nút** (Trao đổi · Tặng quà · Hợp đồng giao thương · Liên minh · Bất tương xâm · Tuyên chiến; khi đang chiến tranh: Tấn công · Nghị hòa · Tặng quà, các lệnh hòa bình bị ẩn). Nút không dùng được thì mờ đi, lý do ghi ngay dưới.
- Bấm một nút → **bảng riêng giữa màn hình** (bản đồ mờ phía sau) để chỉnh chi tiết, xem trước kết quả / khả năng đồng ý rồi mới xác nhận. Bảng nào dùng tài nguyên (trao đổi, tặng quà, hợp đồng, nghị hòa) hiện luôn **kho tài nguyên hiện có**. Tuyên chiến liệt kê hết hậu quả; Tấn công cho xem trước quân hai bên (cả đồng minh và bạn của đối phương).

### 9.2 Gia tộc (tên tạm, sửa trong `data/clans/`)

| Gia tộc | Vị trí | Tính cách | Dư | Thiếu | Quan hệ đầu / gốc |
|---|---|---|---|---|---|
| Lang Tộc Phương Bắc | Bắc (giáp biên) | Hiếu chiến | Đá | Lương thực | −10 / −15 |
| Thương Hội Đông Hải | Đông (giáp biên) | Thương nhân | Lương thực | Gỗ | 10 / 20 |
| Điền Trang Nam Lâm | Nam (giáp biên) | Ôn hòa | Gỗ | Đá | 20 / 30 |
| Hắc Sơn Bảo | Tây (giáp biên) | Cô lập | Đá | Lương thực | −5 / 0 |
| Vương Quốc Kim Ưng | Xa, Đông Bắc | Hiếu chiến | Đá | Gỗ | 0 / −5 |
| Bộ Lạc Thảo Nguyên | Xa, Tây Nam | Ôn hòa | Lương thực | Đá | 0 / 10 |

Gia tộc giáp biên có hướng (Bắc/Đông/Nam/Tây) để M9 biết mất đất ở cạnh nào. Gia tộc ở xa chỉ giao thương (giá kém hơn).

### 9.3 Quan hệ

Thang −100 → +100:

| Mức | Khoảng |
|---|---|
| Thù địch | ≤ −60 |
| Căng thẳng | −59 → −20 |
| Trung lập | −19 → 19 |
| Thân thiện | 20 → 59 |
| Thân thiết | ≥ 60 |

**Quan hệ = tổng các yếu tố** (kiểu Total War, đã chốt sau khi chơi thử M9b). Người chơi luôn xem được từng yếu tố, và chúng cộng lại đúng bằng con số trên thanh:
- **Yếu tố lâu dài:**
  - Thiện cảm gốc (mức gốc trong file gia tộc).
  - E dè vương quốc lớn mạnh (trừ).
  - Đang có hợp đồng dài hạn +15.
  - Đang liên minh +30.
  - Đang có hiệp ước bất tương xâm +10.
- **Sự kiện gần đây**, ghi riêng theo nguồn: ấn tượng ban đầu (quan hệ đầu − mức gốc), quà tặng, giao thương, chuyện hợp đồng, chiến tranh với vương quốc, vương quốc gây chiến với gia tộc khác, trận đánh chung, bị hủy liên minh. Mỗi nguồn **mờ dần về 0** mỗi lượt (ôn hòa / thương nhân 2 điểm, hiếu chiến 3, cô lập 1).
- **E dè** = Uy hiếp × hệ số (hiếu chiến ×1.0, cô lập ×0.8, ôn hòa ×0.5, thương nhân ×0.4). Không áp ngay mà **tăng dần** tới mức đó, mỗi lượt cùng số điểm như trên (giảm dần khi Uy hiếp giảm).
- **Uy hiếp** của vương quốc = (số ô lãnh thổ − 16) / 4 + 15 × số gia tộc đã sáp nhập + số lính / 20. Vương quốc càng lớn mạnh, các gia tộc càng e dè.
- Tổng bị giới hạn −100 → 100. Mỗi thay đổi dịch đúng con số đang hiển thị (phần vượt giới hạn bị bỏ, không nằm ẩn).
- Bảng gia tộc hiện quan hệ, mức "về lâu dài" (khi mọi sự kiện đã mờ hết và e dè đã đủ), nút **Chi tiết quan hệ** (chạm để mở) liệt kê phần cộng và phần trừ; rê chuột vào thanh quan hệ cũng hiện bảng đó.
- **Tặng quà:** mỗi 5 giá trị tài nguyên = +1 quan hệ, nhân theo tính cách (ôn hòa ×1.5, thương nhân ×1, hiếu chiến ×0.6, cô lập ×0.5); tối đa +15 mỗi lượt cho mỗi gia tộc.
- Mỗi lần trao đổi: +1 quan hệ (tối đa +3 mỗi lượt).
- "Đồng minh" là hiệp ước riêng (§9.7), không phải một mức quan hệ.

### 9.4 Trao đổi tài nguyên

- Giá trị: lương thực 1, gỗ 1, đá 2.
- Đưa X, nhận Y: số nhận = số đưa × giá trị(X) / giá trị(Y) × hệ số giá.
- Hệ số giá = 0.6 + quan hệ/100 × 0.2, +0.15 nếu là thương nhân, ×1.4 nếu X là thứ họ **thiếu**, ×1.3 nếu Y là thứ họ **dư**, ×0.85 nếu ở xa.
- Mỗi gia tộc chỉ nhận tối đa 40 giá trị hàng mỗi lượt (chống mua đi bán lại vô hạn).
- Quan hệ Căng thẳng trở xuống: từ chối giao thương.

### 9.5 Hợp đồng giao thương dài hạn

- Người chơi đề nghị: **đưa** X mỗi lượt, **nhận** Y mỗi lượt, trong **N lượt** (5–30, người chơi chọn). Giá trị hàng đưa tối đa 30 mỗi lượt. Mỗi gia tộc tối đa 1 hợp đồng.
- **Thương thảo (kiểu Shogun 2):** trước khi gửi, hiện khả năng đồng ý.
  - Khả năng = 1.5 − (Y đòi / Y công bằng) + quan hệ/200 + tính cách (thương nhân +0.15, ôn hòa +0.05, hiếu chiến −0.1, cô lập −0.2), giới hạn 0 → 95%. "Y công bằng" là số họ sẽ trả cho X theo giá trao đổi một lần (§9.4).
  - Mức: Rất có thể (≥80%), Có thể (≥55%), Khó (≥30%), Rất khó (>0), Không thể.
  - Gia tộc từ chối khi quan hệ Căng thẳng trở xuống. Bị từ chối → phải đợi lượt sau mới đề nghị lại với gia tộc đó.
- **Ký:** quan hệ +8 ngay (sự kiện, mờ dần), và +15 suốt thời gian hợp đồng còn chạy (§9.3). Mỗi lượt (lúc kết thúc lượt): đưa X, nhận Y, quan hệ +1.
- **Thiếu hàng để giao:** lượt đó bỏ qua, quan hệ −3.
- **Hết hạn:** quan hệ +3 (và mất +15 của hợp đồng). **Người chơi hủy:** quan hệ −20. **Quan hệ xuống Thù địch:** gia tộc tự hủy.

### 9.6 Chiến tranh (M9)

**Trạng thái:** mỗi gia tộc ở **Hòa bình** hoặc **Chiến tranh** với vương quốc.

**Sức mạnh quân sự** = số lính của gia tộc (tối đa = giá trị trong file dữ liệu). Hồi 2 lính mỗi lượt tới mức tối đa. Quân của gia tộc dùng các loại lính như người chơi, theo tỉ lệ `army_units` trong file gia tộc.

**Bắt đầu chiến tranh:**
- Người chơi **tuyên chiến** (nút trên bản đồ thế giới, bấm 2 lần): quan hệ với họ xuống Thù địch, các gia tộc khác −5.
- Gia tộc tự tuyên chiến khi quan hệ **Thù địch**, mỗi lượt có khả năng: hiếu chiến 15%, cô lập 5%, thương nhân 5%, ôn hòa 2%. Gia tộc **hiếu chiến** còn có thể tuyên chiến từ mức **Căng thẳng** (5% mỗi lượt).
- Chỉ gia tộc **giáp biên** mới đánh nhau được. Chiến tranh nổ ra thì hợp đồng giao thương với họ tự hủy.

**Quân xâm lược (họ đánh mình):** khi đang chiến tranh, mỗi lượt 25% khả năng (cách lần trước ít nhất 3 lượt), họ đem **60% quân** tới. Trận đánh như đánh cướp (màn hình trận, có rút lui).
- Thua: luật thua chung (§7.6), **mất tối đa 6 ô lãnh thổ gần cạnh phía họ nhất** (ô thành đất hoang, công trình trên đó bị phá, thành chính không bao giờ mất) và **bị cướp phá 40%** mỗi loại tài nguyên (nặng hơn cướp: 30%).
- Thắng: họ mất số lính tử trận.

**Đi xâm lược (mình đánh họ):** nút **Tấn công** trên bản đồ thế giới, khi đang chiến tranh, 1 lần mỗi lượt. Toàn bộ quân tham chiến; họ phòng thủ bằng toàn bộ quân.
- Thắng: mỗi lính địch tử trận = +1 lương thực, +1 gỗ, +1 đá chiến lợi phẩm.
- Thua: **mất toàn bộ quân** (rút lui thì đơn vị chưa vỡ giữ 50%) và **bồi thường 25%** mỗi loại tài nguyên.

**Sáp nhập:** khi người chơi thắng và sức mạnh của họ còn dưới 15% tối đa, họ đầu hàng:
- Gia tộc bị sáp nhập (không còn giao thiệp).
- **Bản đồ vương quốc nới rộng thêm 2 hàng/cột đất hoang về phía họ** (ví dụ 12×12 → 12×14; trước là 4, giảm để đất không dư thừa). Đất hoang vẽ màu ô liu nhạt và bản đồ có viền mép để thấy rõ phần mới. Người chơi tự đặt mảnh đất để chiếm.
- Gia tộc ở xa có đường nối với họ trở thành **láng giềng mới cùng hướng** đó.

**Nghị hòa:** thương thảo như hợp đồng, hiện khả năng đồng ý:
- Khả năng = 0.1 + 0.8 × (tỉ lệ quân họ đã mất) + quan hệ/200 + giá trị bồi thường/100, tối đa 95%. Mỗi lượt đề nghị 1 lần.
- Hòa xong: quan hệ ít nhất −30 (Căng thẳng), **đình chiến 10 lượt** (không bên nào tuyên chiến lại).

### 9.7 Liên minh & bất tương xâm (M9b)

**Bạn bè giữa các gia tộc** (cố định trong dữ liệu, `friends` trong `data/clans/`, luôn hai chiều):

| Gia tộc | Bạn |
|---|---|
| Lang Tộc Phương Bắc | Vương Quốc Kim Ưng |
| Vương Quốc Kim Ưng | Lang Tộc Phương Bắc, Thương Hội Đông Hải |
| Thương Hội Đông Hải | Vương Quốc Kim Ưng |
| Hắc Sơn Bảo | Bộ Lạc Thảo Nguyên |
| Bộ Lạc Thảo Nguyên | Hắc Sơn Bảo, Điền Trang Nam Lâm |
| Điền Trang Nam Lâm | Bộ Lạc Thảo Nguyên |

**Liên minh:**
- Chỉ đề nghị được khi quan hệ **Thân thiết (≥ 60)** và không chiến tranh. Hiện khả năng đồng ý trước khi gửi:
  - Khả năng = 0.3 + (quan hệ − 60) / 80 + tính cách (như hợp đồng: thương nhân +0.15, ôn hòa +0.05, hiếu chiến −0.1, cô lập −0.2) − Uy hiếp / 200, giới hạn 0 → 95%.
  - Bị từ chối → **3 lượt** sau mới đề nghị lại được.
- Thời hạn **20 lượt**. Trong **5 lượt cuối** có thể **gia hạn** thêm 20 lượt (lại tính khả năng đồng ý). Hết hạn thì phải ký lại từ đầu.
- Khi đang liên minh, **quan hệ +30** ngay (yếu tố lâu dài, §9.3); hết liên minh thì mất +30 ngay. Uy hiếp vẫn tác động.
- Quan hệ tụt xuống dưới **Thân thiện (< 20)** → liên minh tự tan. Người chơi chủ động hủy → quan hệ **−30**.

**Đồng minh gửi quân:**
- Vào mọi trận của vương quốc: bị cướp, bị xâm lược, đi đánh. Mỗi đồng minh gửi **30% sức mạnh hiện có** (cùng loại lính theo `army_units`), đứng chung phe người chơi, vẽ màu cờ của họ.
- Không gửi nếu sức mạnh của họ dưới 30% tối đa, hoặc kẻ địch là **bạn** của họ.
- Lính đồng minh chết hay mất khi thua thì sức mạnh của đồng minh giảm thật (luật thua chung §7.6, không chịu luật "mất toàn bộ quân" khi đi đánh thua), rồi hồi dần như thường.
- Thắng trận chung: quan hệ **+5**. Thua: **−10**.

**Hiệp ước bất tương xâm:**
- Ký được khi quan hệ **Thân thiện (≥ 20)** trở lên và không chiến tranh, luôn được đồng ý. Kéo dài **10 lượt**, hết hạn thì ký lại.
- Đang có hiệp ước: **quan hệ +10** (yếu tố lâu dài, §9.3); hết hạn hoặc bị phá thì mất +10 ngay.
- Trong thời gian đó gia tộc **không tuyên chiến** với vương quốc, dù quan hệ có tụt. Có thể ký cùng lúc với liên minh (đồng minh vẫn gửi quân như thường).

**Khi bạn đánh một gia tộc:**
- Bạn của họ gửi **30% quân** sang giúp họ phòng thủ (cùng điều kiện ≥ 30% sức mạnh), trừ khi người bạn đó là đồng minh của bạn hoặc đang có bất tương xâm với bạn. Lính họ mất cũng trừ vào sức mạnh của họ.
- Người chơi tuyên chiến: bạn của mục tiêu **−15** quan hệ (thay cho −5 như các gia tộc khác).
- **Phá hiệp ước:** tuyên chiến với đồng minh → liên minh tan, mọi gia tộc khác thêm **−20**. Tuyên chiến khi đang bất tương xâm → hiệp ước mất, mọi gia tộc khác thêm **−10**.
- Chiến tranh nổ ra (bất kể bên nào tuyên chiến) thì liên minh và bất tương xâm với gia tộc đó mất.

### 9.8 Giao thương cân bằng, cống nạp, sứ giả (M18c, đã chốt)

Mục tiêu: người chơi không "vắt" được gia tộc AI (mua sạch một loại hàng, tặng quà mãi để mua quan hệ).

- **Kho hàng ẩn**: mỗi gia tộc chỉ có một lượng hàng mỗi loại để đổi cho ta; người chơi **không thấy con số**.
  - Đủ kho = 60 giá trị hàng (lương thực/gỗ 60, đá/gỗ cứng 30, khoáng/ngựa 20). Hàng họ dư ×2, hàng họ thiếu ×0.5, thương nhân ×1.5, gia tộc yếu/vừa/mạnh ×1/1.2/1.5.
  - Mỗi lượt hồi 25% kho đầy. Hàng ta đưa cho họ cũng vào kho họ (tối đa đầy).
  - Không đủ hàng thì nút Trao đổi khóa với câu "Họ không còn nhiều X để đổi lúc này"; còn dưới 30% thì gợi ý "Hàng X của họ sắp cạn". Hợp đồng giao thương không lấy từ kho này.
- **Giá theo cung cầu**: bán dồn một thứ cho cùng gia tộc thì giá họ trả giảm dần, tối đa −40% khi đã bán 120 giá trị gần đây; phần đã bán phai 30% mỗi lượt.
- **Cần gấp**: cứ 6 lượt mỗi gia tộc cần gấp một loại (không bao giờ là thứ họ dư), trả giá ×1.3 cho thứ đó. Hiện trong cửa sổ Trao đổi.
- **Quà nhàm**:
  - Quà là thứ họ thiếu hoặc đang cần gấp thì tính ×1.5.
  - Tặng liên tục thì quà kém tác dụng: hiệu quả nhân 1 − mức nhàm/60 (thấp nhất 25%). Mức nhàm tăng bằng số quan hệ vừa nhận, giảm 5 mỗi lượt.
  - Quan hệ nhớ từ quà không vượt +30 (vẫn phai dần như mọi ký ức); chạm trần thì nút Tặng quà khóa ("Họ đã nhận quá nhiều quà").
- **Gia tộc đòi ta cống nạp** (sự kiện "đòi cống nạp"):
  - Chỉ gia tộc giáp ranh, quân ≥ 1.5× quân ta, quan hệ ≤ Trung lập, không có bất tương xâm. Mỗi gia tộc tối đa 1 lần / 15 lượt.
  - Nộp: mất 12% lương thực, gỗ, đá đang có (ít nhất 10 mỗi thứ, chốt lúc sứ giả đến), quan hệ +5, họ không tuyên chiến 10 lượt.
  - Khước từ: quan hệ −10, 35% họ tuyên chiến ngay.
- **Ta đòi cống nạp** (lệnh "Đòi cống nạp" ở bảng gia tộc, `Tribute`):
  - Chỉ với gia tộc giáp ranh, không chiến tranh, không đồng minh, khi quân ta ≥ 2× quân họ.
  - Khả năng chịu nộp: 35% + 15% mỗi bậc tỉ lệ trên 2 (tối đa 90%), cộng theo tính cách (hiếu hòa +10%, hiếu chiến −15%, thương nhân +5%, biệt lập −5%).
  - Họ nộp **một lần** bằng hàng họ dư: 40 + 0.25 × quân họ (giá trị hàng).
  - Nộp: quan hệ −15 và mọi gia tộc khác −3. Từ chối: quan hệ −10. Đòi xong phải đợi 10 lượt.
- **Sứ giả xin viện trợ** (sự kiện ngẫu nhiên, từ gia tộc Thân thiện trở lên, mỗi gia tộc tối đa 1 lần / 12–15 lượt):
  - Nạn đói: 10% lương thực.
  - Xin vật liệu sửa thành: 8% gỗ và 8% đá.
  - Xin viện binh đánh đạo tặc: 3–5 đơn vị ở nhà ra trận. Thắng thì quan hệ +12, thua vẫn +4.
  - Giúp thì quan hệ +12, và 30% (40% với trận thắng) vài lượt sau họ gửi quà đáp lễ (sự kiện "đáp lễ": hàng hóa hoặc một món đồ hiếm). Từ chối thì quan hệ −3.
- Để sau: kết thông gia, mượn đường quân sự, hai gia tộc AI đánh nhau trên bản đồ.

## 9b. Thắng / thua (M11a, đã chốt)

Không giới hạn số lượt: chơi tới khi thắng hoặc thua.

**Hai đường chiến thắng** (đạt đường nào trước cũng được; chốt lại sau khi chơi thử, gộp ngoại giao với kinh tế):

| Đường | Điều kiện |
|---|---|
| **Chinh phục** | Sáp nhập mọi gia tộc. Thắng ngay khi gia tộc cuối cùng đầu hàng. |
| **Hòa bình thịnh vượng** | Cùng lúc: mọi gia tộc chưa bị sáp nhập đều đang là đồng minh (**ít nhất 1** đồng minh), **từ 120 ô lãnh thổ**, thu nhập ròng (sau nuôi quân, phí công trình, hợp đồng) **từ +50 mỗi loại tài nguyên cơ bản (lương thực, gỗ, đá) mỗi lượt**; giữ như vậy **10 lượt liền**. |

Các con số sẽ cân bằng lại sau.

- Bộ đếm "giữ liền" tăng ở cuối mỗi lượt khi điều kiện đang đúng, và về 0 ngay khi điều kiện sai.
- Thắng → **màn chiến thắng** với thống kê (số lượt, lãnh thổ, số lính, trận thắng/thua, gia tộc sáp nhập / đồng minh). Chọn **Chơi tiếp** (ván tiếp tục, không báo thắng lại) hoặc **Về menu chính**.

**Thất bại: thành chính thất thủ.** Thua một trận xâm lược khi vương quốc **không còn ô đất nào ngoài thành chính** thì thành chính bị chiếm và ván kết thúc. Màn thất bại có **Tải game** và **Về menu chính**. Khi chỉ còn từ 6 ô đất trở xuống ngoài thành chính, bảng Mục tiêu và thông báo cuối lượt cảnh báo.

**Theo dõi:** nút **Mục tiêu** trên thanh trên cùng mở bảng giữa màn hình (2 cột). Mỗi đường chiến thắng có thanh tiến độ, từng điều kiện kèm số hiện tại / số cần (ví dụ "Lãnh thổ 72/120"), và số lượt đã giữ ("Đã giữ 4/10 lượt"). Bảng có cả mục cảnh báo thành chính.

Thống kê trận thắng/thua và trạng thái thắng/thua được lưu cùng ván (§10.1).

**Để sau:** bản đồ sẽ có thêm nhiều gia tộc, và khi bắt đầu ván người chơi chọn một trong vài gia tộc để chơi. Điều kiện thắng sẽ được chỉnh lại cho khó hơn lúc đó (code đã tính theo số gia tộc thực tế, không cố định 6).

## 9c. Sự kiện ngẫu nhiên (M11b, đã chốt)

**Xuất hiện:** đầu mỗi lượt, từ lượt 3, sau trận đánh đầu lượt (nếu có). Số sự kiện mỗi lượt:

| Số sự kiện | Khả năng |
|---|---|
| 0 | 50% |
| 1 | 30% |
| 2 | 15% |
| 3 | 5% |

- Mỗi sự kiện có **trọng số** và **thời gian nghỉ** riêng (ví dụ được mùa không lặp lại trong 8 lượt). Một lượt không ra 2 lần cùng một sự kiện.
- Mỗi sự kiện có **điều kiện** ghi trong dữ liệu (`data/events/*.tres`): lượt tối thiểu, kho tài nguyên, có công trình, có quân, đang chiến tranh, có đồng minh, có gia tộc ở mức quan hệ phù hợp, vừa đánh thắng cướp ở lượt trước… Sự kiện ngoại giao tự chọn một gia tộc phù hợp. Thêm sự kiện mới chỉ cần thêm file.
- Sự kiện hiện lần lượt ở **bảng giữa màn hình**, phải chọn mới đi tiếp. Sự kiện chưa giải quyết được lưu cùng ván (tải lại vẫn còn).

**Lựa chọn, hậu quả ẩn một phần:** mỗi sự kiện có 1–4 lựa chọn.
- **Cái giá** (tài nguyên bỏ ra) luôn hiện rõ; không đủ thì lựa chọn bị khóa. Mọi khoản trừ cố định của một lựa chọn đều phải là cái giá (test kiểm tra), không để trong kết quả.
- **Kết quả** chỉ ghi gợi ý; có thể ngẫu nhiên giữa vài kết quả. Chọn xong mới hiện kết quả thật và danh sách thay đổi.
- Hậu quả có thể là: được/mất tài nguyên (số cố định hoặc phần trăm), quan hệ với một gia tộc hoặc mọi gia tộc (nguồn "Sự kiện" trong chi tiết quan hệ, mờ dần), thêm đơn vị lính, mất một phần lính, bổ sung quân, thêm mảnh đất vào tay, gia tộc mạnh/yếu đi, gia tộc tuyên chiến.

**Bộ sự kiện đầu tiên:**
- Kinh tế: được mùa, sâu bệnh mất mùa, thương nhân lạ, cháy kho gỗ, phát hiện mạch khoáng, rừng gỗ tốt, bầy ngựa hoang. Lượng tài nguyên của ba sự kiện tài nguyên được tung ngẫu nhiên, mỗi loại tung riêng (M16i):
  - **Mạch khoáng** (≥2 ô đồi, tốn 10 lương): đá 10 / 30 / 50 và khoáng sản 0 / 20 / 30, mỗi thứ 50 / 30 / 20%.
  - **Rừng gỗ tốt** (≥2 ô rừng, tốn 10 lương): gỗ 10 / 30 / 50 và gỗ cứng 0 / 20 / 30, mỗi thứ 50 / 30 / 20%.
  - **Bầy ngựa hoang** (≥3 ô cỏ): đổi 30 lương với dân làng → ngựa 10 / 15 / 20; cho lính tự bắt (miễn phí) → ngựa 0 / 10 / 15; mỗi mức 50 / 30 / 20%. Hoặc để chúng đi.
  - **Thương nhân lạ**: trả 20 lương, 20 gỗ hoặc 10 đá (cùng giá trị), hoặc đuổi đi. 40% được hàng xịn (khoáng sản 5 / 10 / 15, gỗ cứng 8 / 15 / 20 hoặc ngựa 5 / 10 / 15), 30% đổi ngang sang tài nguyên cơ bản khác, 20% lỗ một nửa, 10% bị lừa trắng tay.
  - Tung ra toàn số 0 thì báo "Không thu được gì.".
  - **Thú dữ quấy phá** (M16i, ≥3 ô rừng, có quân): cho lính đi săn → 3 đơn vị ngẫu nhiên (đang ở nhà) mỗi đơn vị mất 10% lính, được lương 10 / 20 / 30 (40 / 40 / 20%); mặc kệ → mất 15% lương.
  - **Mưa lũ** (M16i, từ lượt 5): đắp đê tốn 50 gỗ + 50 đá + 10 gỗ cứng, giữ nguyên kho; mặc kệ → 70% mất 20% lương và 15% gỗ, 30% nước rút sớm không sao.
- Ngoại giao: gia tộc gặp nạn đói xin viện trợ, sứ giả mang quà, gia tộc mạnh đòi cống nạp, đồng minh nhờ giúp.
  - **Hôn ước liên minh** (M16i, chỉ đồng minh, từ lượt 6): gửi sính lễ 15 khoáng sản + 15 gỗ cứng + 30 lương → quan hệ +20; từ chối khéo → −8.
  - **Thương đoàn {gia tộc}** (M16i, từ lượt 5): miễn thuế → quan hệ +10; thu thuế → lương, gỗ, đá mỗi thứ 5 / 10 / 15 (40 / 40 / 20%), quan hệ −5; tịch thu → lương và gỗ 15 / 25 / 35, đá 10 / 15 / 20, khoáng sản, gỗ cứng và ngựa 8 / 12 / 18 (mỗi thứ 40 / 40 / 20%), quan hệ với gia tộc đó −20 và mọi gia tộc −5.
- Quân sự: người tình nguyện đầu quân, lính đòi tăng lương, dịch bệnh trong doanh trại, bọn cướp bị bắt xin tha (chỉ khi lượt trước vừa đánh thắng cướp).
- Việc trong vương quốc: nông dân xin khai hoang, thầy thuốc ghé qua.
  - **Dân xin giảm sưu thuế** (M16i, từ lượt 10, ≥2 đơn vị): đồng ý → trả 20 lương, 10 gỗ, 10 đá, 5 khoáng sản, 5 gỗ cứng (không đủ thì không bấm được), thêm 1 mảnh đất vào tay; từ chối → mất 1–2 đơn vị lính ngẫu nhiên đang ở nhà, và 50% dân nổi loạn chiếm đất ngay cuối lượt (vùng đạo tặc như M14i, không cần chờ và không đổi bộ đếm xuất hiện; đã có vùng nổi loạn thì thôi).

**Để sau (cần tướng, quân sư):** chiêu mộ tướng / quân sư của gia tộc vừa bị đánh bại; nhặt được trang bị tốt (chỉ tướng và quân sư dùng được).

## 10. Quyết định kỹ thuật

| Vấn đề | Quyết định |
|---|---|
| Dữ liệu tĩnh (địa hình, mảnh, đơn vị, công trình) | `Resource` (`.tres`) trong `data/`, nạp theo thư mục |
| Trạng thái ván chơi | Lớp `RefCounted` thuần logic (`BoardData`, …), không phụ thuộc Node |
| Hiển thị | Node riêng (`BoardView`, …) chỉ đọc dữ liệu, không tự sửa |
| Lưu game | JSON có trường `save_version`; **không** dùng `ResourceSaver`/`.tres` cho file save |
| Kiểm thử | Script headless tự viết trong `tests/`, không dùng thư viện ngoài |
| Độ phân giải | Khung thiết kế 1280×720, cửa sổ mặc định 1920×1080 (phóng to tự động, chữ vẫn nét), `stretch = canvas_items`, `aspect = expand` để vừa mọi tỉ lệ màn hình |
| Nền tảng | Windows trước; **Android (APK)** sau. Renderer GL Compatibility hợp với Android. Giao diện mới không được chỉ dựa vào rê chuột hay phím tắt |
| Tên lớp | Tránh trùng lớp có sẵn của Godot (ví dụ dùng `CellData`, không dùng `TileData`) |

### 10.1 Lưu / tải (M10, đã chốt)

- **Ô lưu:** 1 ô **Tự động** + **3 ô lưu tay**. Mỗi ô hiện: lượt, số ô lãnh thổ, số lính, ngày giờ lưu.
- **Tự động lưu** mỗi khi sang lượt mới, sau khi trận đánh đầu lượt (nếu có) đã xong; và lúc bắt đầu ván mới.
- **Lưu tay bất cứ lúc nào ở màn vương quốc**, kể cả giữa lượt: giữ nguyên mảnh đất trên tay, tài nguyên, giới hạn quà / giao thương / đề nghị của lượt. Không lưu được khi đang xem trận đánh hay đang mở bản đồ thế giới. Ghi đè ô đã có phải bấm 2 lần.
- **Tải lại thì gieo lại ngẫu nhiên:** mảnh đất đang trên tay giữ nguyên, nhưng các mảnh sau, cướp, xâm lược, gia tộc đồng ý hay không đều ra kết quả mới.
- **Menu chính** khi mở game: Tiếp tục (bản lưu mới nhất) · Ván mới · Tải game · **Cách chơi** · **Giới thiệu** (M14c) · Cài đặt · Thoát; góc dưới phải ghi phiên bản ("v0.1 Early Access"). Phía sau là **cảnh nền chạy mờ** (M14j, kiểu Kairosoft): một trận đánh gia tộc và một ải thảo phạt chiếu luân phiên, do một vương quốc dựng tạm đánh (đạo quân, tướng, mưu sĩ ngẫu nhiên; không lưu gì). Cảnh rộng gấp 1,8 lần màn hình, camera **lia chậm qua lại** (18 giây mỗi chiều) để giao tranh lộ ra hai bên bảng menu; làm mờ, tối nhẹ, không có tiếng, không chữ; trận nền chạy x2; hết cảnh chờ 2 giây rồi mờ dần sang cảnh kia. Trong ván: nút **Menu** trên thanh trên cùng → Tiếp tục chơi · Lưu game · Tải game · Về menu chính.
- **Kỹ thuật:**
  - File JSON trong `user://saves/` (`auto.json`, `slot_1.json`…), ghi ra file tạm rồi mới đổi tên để không hỏng file cũ khi game tắt giữa chừng.
  - Mỗi file có `save_version`. Bản cũ hơn được nâng cấp từng bước (`v1 → v2 → …`) khi tải. Bản mới hơn phiên bản game thì báo lỗi, không tải.
  - Chỉ lưu trạng thái ván. Dữ liệu tĩnh (địa hình, lính, gia tộc…) đọc lại từ `data/`. Gia tộc hay loại lính không còn trong dữ liệu thì bỏ qua; gia tộc mới thêm vào dữ liệu thì dùng giá trị ban đầu.

### 10.2 Cảm ứng và Android (để cuối dự án, M15)

**Chốt sau khi chơi thử trên điện thoại:** hoàn thiện bản máy tính trước, bản điện thoại làm sau cùng. Bản máy tính chỉ lấy các phần dùng tốt với chuột (M12f):
- Bấm lên bản đồ là đặt / xây / chuyển ngay như cũ (rê chuột xem trước); kéo chuột trái (hoặc phải / giữa) để cuộn bản đồ, con lăn hoặc chụm trên touchpad để zoom.
- Bấm một ô trống thì khung thông tin giữ ô đó (viền vàng); bấm khung để thu gọn.
- Bấm một tài nguyên trên thanh gỗ mở bảng thu / chi (ngoài tooltip khi rê chuột).
- Kéo trên bất kỳ danh sách nào để cuộn, kể cả khi bắt đầu trên nút hay thẻ; kéo xong không bị tính là bấm. Dòng tướng sĩ mở khi thả chuột trên dòng.
- Cửa sổ và menu tự vừa khi cửa sổ game nhỏ; icon game là thành trì pixel.

Thiết kế bản điện thoại (chốt lại khi bắt đầu M15, viết lại từ đầu thay cho code M13 cũ):

**Chia nhỏ:** M15a cảm ứng cơ bản + xuất APK (chạy trên máy ảo) · M15b mọi cửa sổ và mini game dùng được bằng ngón tay · M15c chơi thử trên điện thoại thật, sửa lỗi, xuất APK v0.3.

**Máy tính giữ nguyên** cách chơi hiện tại (rê chuột xem trước, bấm là đặt). Cách mới chỉ bật khi chơi bằng màn cảm ứng.

- **Đặt mảnh đất / xây / di chuyển công trình:** chọn mảnh hoặc công trình, chạm một ô: bóng mờ dừng ở đó và hiện **thanh xác nhận** với nút **Đặt** (Xây / Chuyển tới) và **Hủy**, kèm sản lượng hoặc lý do chưa đặt được (nút Đặt khóa khi không hợp lệ). Chạm ô khác hoặc kéo bóng để dời.
- **Xem ô:** khi không cầm gì, chạm ô trống thì khung thông tin hiện ô đó; chạm công trình mở bảng công trình.
- **Bản đồ:** kéo một ngón để cuộn, chụm hai ngón để zoom.
- **Cuộn bằng ngón tay ở mọi nơi:** mọi danh sách, bảng và cửa sổ cuộn được bằng cách chạm kéo ở bất kỳ đâu trong vùng đó (kể cả khi bắt đầu trên nút hay thẻ), không cần chạm đúng thanh trượt; kéo xong không bị tính là bấm.
- **Chú thích (tooltip):** nhấn giữ khoảng nửa giây lên nút / biểu tượng để hiện khung chú thích; thả tay hoặc chạm chỗ khác để đóng.
- **Nút Back** của Android = Esc (đóng cửa sổ, bỏ chọn). Các phím tắt đều đã có nút tương ứng.
- **Tỉ thí:** chạm bất kỳ đâu khi kim vào vùng đỏ / vàng để đánh; vuốt lên / xuống / trái / phải để né.
- **Đấu trí:** chạm thẻ để lật (không có hiệu ứng rê chuột).
- **Chữ gợi ý phím** như "(Esc)", "(Enter)", "(Space)" bị ẩn khi chơi cảm ứng (M15b); Cách chơi có thêm dòng hướng dẫn cho điện thoại.

**Màn hình:** chỉ nằm ngang. Bố cục giữ như bản máy tính; chữ và nút tự phóng to cho vừa ngón tay (nút tối thiểu ~48 px theo kích thước thật của màn hình), cửa sổ chiếm gần hết màn hình. Cài đặt có thanh trượt **Cỡ giao diện**.
- **Chốt ở M15b:** "Tự động" phóng to tối đa **130%** (160% làm màn hình logic chỉ còn ~450 px chiều cao, cửa sổ quá chật). Cỡ nào cũng bị giới hạn sao cho màn hình logic còn ít nhất **960×500** (các cửa sổ được dàn cho cỡ đó), nên trên điện thoại 1080p thanh trượt thực tế dừng ở khoảng 144%. Chợ đen trên màn hẹp xếp hàng hóa 2 cột × 3 hàng.

**Xuất APK:** cấu hình xuất Android trong `export_presets.cfg` (tên "Kingdom Tiles: Rise of Realms", gói `com.koyomikotori.kingdomtiles`, màn ngang, icon thành trì pixel). Kiểm tra trước trên máy ảo `KingdomTiles_Phone`, rồi người chơi cài APK vào điện thoại Android thật.

## 11. Lộ trình

| Mốc | Nội dung | Trạng thái |
|---|---|---|
| M1 | Lưới 12×12, thành 2×2, zoom/pan, xem thông tin ô | Xong |
| M2 | Mảnh đất (hướng cố định), xem trước, kết nối, đè thay thế, ô quan trọng | Xong |
| ⏸ | **Chơi thử: xếp đất có vui không? Chỉnh trước khi đi tiếp** | Xong (ổn) |
| M3 | Sản lượng mỗi lượt, kết thúc lượt, nhận mảnh đầu lượt, ô ◆ ×2 | Xong |
| M4 | Công trình, dữ liệu đơn vị, doanh trại, tuyển quân, nuôi quân, mở khóa theo địa hình | Xong |
| M5 | Logic trận đánh theo pha + **cướp** (ngẫu nhiên, không báo trước) + trạm lính canh + bảng thống kê sau trận | Xong |
| M6 | **Chiến đấu v2** (logic): chỉ số mới, sĩ khí, charge, súng 1 loạt, cung theo thời gian nạp, mô phỏng theo tick, rút lui + **quản lý đơn vị** (bổ sung quân, giới hạn theo doanh trại, giải tán) | Xong |
| M7 | Màn hình trận đánh cinematic (10/18/44/18/10, hoạt ảnh, tạm dừng, tăng tốc, rút lui, bỏ qua) | Xong |
| M8 | Bản đồ thế giới làm sẵn + gia tộc + quan hệ + giao thương + hợp đồng dài hạn | Xong |
| M9 | Chiến tranh: tuyên chiến, quân xâm lược (mất đất theo hướng), đi xâm lược, nghị hòa, sáp nhập + mở rộng bản đồ | Xong |
| M9b | Liên minh: hiệp ước, đồng minh gửi quân vào trận, bất tương xâm | Xong |
| M10 | Lưu/tải (JSON có version), menu chính | Xong |
| M11a | Điều kiện thắng/thua, bảng Mục tiêu, màn kết thúc | Xong |
| M11b | Sự kiện ngẫu nhiên (dữ liệu .tres, có lựa chọn và hậu quả) | Xong |
| M11c | Kinh tế mới: cấp thành chính, công trình khai thác, Khoáng sản / Gỗ cứng / Ngựa | Xong |
| M11d | Tướng: sao 1–6, Võ lực / Thống suất / đặc tính theo lãnh thổ, một tổng tướng + cận vệ kỵ binh trong trận, tử trận / bị thương, sự kiện chiêu mộ | Xong |
| M11e | Kinh nghiệm và cấp: đơn vị 3 cấp (huấn luyện tới Cựu binh, pha loãng khi bổ sung), tướng lên cấp và tự cộng điểm | Xong |
| M11f | Mưu sĩ: 3 chức Nội chính / Ngoại giao / Quân sự, 3 chỉ số, bộ mưu kế đầu trận, chiêu hiền chung với tướng; **Kinh tế v2**: chỉ công trình cho tài nguyên, công trình 6 cấp, giới hạn theo cấp thành | Xong |
| M12a | **Đồ họa (1/3):** hệ thống ảnh pixel vẽ bằng script, bản đồ (địa hình, ô ◆, thành, công trình có cấp, mảnh đất trong tay), giao diện gỗ + giấy cuộn, icon tài nguyên (§13) | Xong |
| M12b | **Đồ họa (2/3):** trận đánh: lính từng loại, cận vệ tướng cưỡi ngựa, quân cướp / gia tộc, mũi tên, nền chiến trường, hiệu ứng mưu kế | Xong |
| M12c | **Tab Tướng sĩ** kiểu Ninja Village + chân dung pixel ghép bộ phận + bản đồ thế giới vẽ lại | Xong |
| M12d | **Bố cục tab + thi công mất lượt:** tab rộng và đều, bảng Xây dựng / Tuyển lính giữa màn hình có danh mục, xây và nâng cấp mất lượt, đội thợ (§8) | Xong |
| M12e | **Trang bị** cho tướng và mưu sĩ: 5 bậc độ hiếm, Xưởng rèn, chiến lợi phẩm, kho 20 món, vũ khí hiện trong trận, khung chân dung theo sao, sửa hình ngựa và vũ khí lính (§8 Trang bị) | Xong |
| M12f | Phần tiện cho chuột lấy từ M13: kéo chuột trái để cuộn bản đồ, kéo danh sách để cuộn, bấm ô / tài nguyên xem chi tiết, cửa sổ vừa màn hình, icon game (§10.2) | Xong |
| M13 | **Công trình và lính mới:** Doanh trại 6 cấp với 3 bậc lính, Chuồng ngựa chiến, Trại bắn tên, Võ trường, Học viện quân sự, 21 loại lính (kỵ binh, nỏ xuyên giáp, đao thuẫn, pháo, hỏa mai) (§8); M13b tiện ích, M13c bản đồ sinh động | Xong |
| M14 | M14a âm thanh (§14, xong); M14b chiến dịch (bản đồ 5×5, 24 gia tộc, chỉ thắng bằng thống nhất, bảng thông báo, §15, xong); M14d ruộng đất xung quanh, tháp canh, thành chứa quân, doanh trại hồi quân (§8, xong); **M14e công trình hành chính**: Chợ, Kho lương, Học quán, Y quán, Quan phủ, Sở cảnh sát với đặc vụ (§8); M14c build Windows, phát hành bản máy tính | Đang làm |
| M15 | **Bản điện thoại:** cảm ứng (chạm xem trước + thanh Đặt/Hủy, chụm để zoom, nút Back), giao diện cho màn nhỏ, xuất APK, giả lập (nhánh `m13/touch-apk`, §10.2) | Để cuối |

Đồ họa được đưa lên trước cảm ứng (chốt sau M11f) để lần sắp xếp lại bố cục dùng luôn giao diện mới. Bản điện thoại dời xuống cuối (chốt sau khi chơi thử M13 trên điện thoại): hoàn thiện bản máy tính trước.

Lưu/tải được đưa lên trước sự kiện và tướng, vì trạng thái game càng nhiều thì càng khó thêm lưu game về sau.

## 13. Đồ họa (M12, đã chốt)

**Nguồn ảnh:** pixel art **tự vẽ bằng script** (Python + Pillow, nằm trong `tools/art/`), xuất PNG vào `assets/`. Chạy lại script là vẽ lại toàn bộ, nên chỉnh màu / hình dễ và đồng bộ. Ảnh vẽ tay có thể thả vào thay file cùng tên.

**Phong cách:** **Đông Á cổ, tươi sáng kiểu Kairosoft**: thành mái ngói cong, tường đá, cờ hiệu; ruộng lúa, rừng tre / thông, đồi đá; lính đội nón, giáp vảy. Màu tươi, nét viền đậm, bảng màu chung cho cả game.

**Độ phân giải:** ô bản đồ **16×16** hiện ở **32×32** (phóng ×2, lọc nearest để giữ nét pixel); lính 16×16; chân dung 96×96 (bộ phận vẽ sẵn 48×48 phóng ×2).

**Giao diện:** **gỗ và giấy cuộn**: bảng nền giấy dó viền gỗ, nút gỗ nổi (thường / rê chuột / bấm / khóa), tab như thẻ treo, thanh trên cùng và cột bên phải nền gỗ. Dùng một `Theme` chung cho mọi bảng. **Font giữ nguyên** (đọc tiếng Việt rõ), chỉ đổi màu chữ và viền chữ cho hợp nền giấy; font pixel có thể thêm sau.

**M12a — bản đồ và giao diện:**
- Địa hình: cỏ, ruộng lúa, rừng, đồi đá, đất hoang ngoài lãnh thổ (tối, sương mờ), viền lãnh thổ; ô ◆ có dấu riêng.
- Thành chính (đổi theo cấp thành: tường, mái, cờ), doanh trại, trạm lính canh, nông trại, xưởng gỗ, mỏ; công trình khai thác có dấu cấp.
- Mảnh đất trong tay và bóng xem trước khi đặt dùng cùng ảnh ô.
- Icon 6 tài nguyên trên thanh trên cùng và trong các bảng.
- Menu chính và khung các cửa sổ (bảng công trình, ngoại giao, lưu / tải, báo cáo trận, sự kiện, mục tiêu).

**M12b — trận đánh (đã chốt):**
- Lính 16×16 hiện ×2. Hoạt ảnh **2 khung** cho mỗi trạng thái: **đứng, đi, đánh** (chém / đâm giáo / bắn cung), **ngã**, và **mừng chiến thắng** (phe thắng giơ vũ khí khi trận kết thúc). Thử 2 khung trước, thêm khung sau nếu cần.
- Mỗi loại lính một kiểu vẽ (vũ khí, mũ, giáp) khai báo theo loại lính, để sau này thêm loại lính mới chỉ cần thêm một mục.
- **Trang phục theo phe:** quân mình mang **màu chủ đạo của người chơi** (hiện là xanh lam; sau này người chơi tự chọn chủ tướng, cờ và màu khi bắt đầu ván mới); quân gia tộc mang màu cờ gia tộc; **quân cướp áo rách nâu, khăn bịt đầu**; đồng minh mang màu cờ của họ.
- **Tướng** to hơn lính và nổi bật: chiến mã giáp màu phe viền vàng, che mặt sắt, tua đỏ; giáp mạ vàng, mũ vàng cắm hai lông trĩ, áo choàng bay; vũ khí riêng to hơn hẳn lính (**Thanh long đao** lưỡi trăng lớn, cán sơn đỏ đai vàng, tua đỏ); cờ vàng. Tướng cưỡi ở đầu đội **cận vệ cưỡi ngựa** (giáp lá sắt trên áo màu phe, mũ sắt tua đỏ, thương có cờ đuôi nheo) cho tới khi ngã.
- **Tướng di chuyển tự do** (chỉ phần hình ảnh): xông thẳng vào quân địch trước mặt trên cùng hàng; nếu hàng đó không còn địch thì phi sang hàng gần nhất còn địch (kể cả cung thủ phía sau).
- **Mưu sĩ** (khi có mưu sĩ Quân sự) đứng phía sau quân mình, áo thụng màu phe, mũ văn quan, quạt lông; giơ quạt khi dùng mưu kế.
- Nhân vật pixel sẽ chi tiết dần, nhất là tướng và mưu sĩ (sau này có nhiều kiểu tướng đẹp để chiêu mộ).
- **Nền theo loại trận:** phòng thủ (cướp, xâm lược) có tường thành và mái nhà phía sau quân mình; đi đánh gia tộc có doanh trại và cờ gia tộc phía sau quân địch. Trời, mây, núi xa kiểu tranh, đồng cỏ.
- Mũi tên, đạn; hiệu ứng mưu kế (lửa, mưa tên, trống…).

**M12c — tab Tướng sĩ (kiểu Ninja Village, đã chốt):**
- Tab thứ 4 ở cột bên phải: Mảnh đất / Xây dựng / Quân đội / **Tướng sĩ**. Bảng thành chính chỉ còn **Thông tin / Nâng cấp / Chiêu hiền**; mọi việc quản lý chuyển sang tab Tướng sĩ.
- Danh sách: mỗi người một dòng với **hình pixel lúc ra trận** của chính người đó, tên, sao, chức vụ (Tổng tướng / Dự bị / Nội chính / Ngoại giao / Quân sự / chưa giữ chức), cấp, tình trạng (bị thương), dấu báo còn điểm cộng.
- Bấm vào một người → bảng chi tiết giữa màn hình: **chân dung pixel** bên trái, 2 tab **Chỉ số** (chỉ số có thanh, cấp và kinh nghiệm, đặc tính hoặc bộ mưu kế, chức vụ và tác dụng, phí nuôi) và **Trang bị** (3 ô vũ khí / giáp / phụ kiện còn trống, ghi "sắp có" cho tới M12d); các nút bên dưới: tướng — Làm tổng tướng, cộng điểm, Sa thải; mưu sĩ — Giao chức, cộng điểm, Sa thải.
- **Diện mạo** mỗi người (lưu trong bản lưu): giới tính (50% nam / 50% nữ, tên theo giới), màu da, kiểu tóc và màu tóc, kiểu mắt, lông mày, râu (nam), màu nhấn (mũ, lông trĩ, viền áo). Bản lưu cũ chưa có diện mạo thì tự tạo từ tên (luôn ra cùng một diện mạo).
- **Chân dung 96×96** ghép từ bộ phận vẽ sẵn (mặt, mắt, mày, miệng, tóc sau / tóc trước, râu, mũ / trâm, áo), tô màu theo diện mạo; tướng mặc giáp, mưu sĩ mặc áo văn quan; sao cao có khung viền vàng. Chân dung vẽ tay / vẽ bằng AI (96×96, nền trong suốt, không khung) đặt vào `assets/portraits/pool/` theo nhóm (`general_m_01.png`, `advisor_f_02.png`…): mỗi người tự nhận một ảnh trong nhóm đúng loại và giới tính, cố định và lưu lại; game tự vẽ nền và khung; nhóm chưa có ảnh thì dùng chân dung ghép. Hướng dẫn: `docs/portrait_ai_guide.md`.
- **Hình ra trận theo người:** tướng và mưu sĩ có bản nam và nữ, tóc và màu nhấn theo diện mạo; trận đánh và danh sách dùng cùng hình.
- **Bản đồ thế giới kiểu tranh cổ trên giấy:** nền giấy dó, núi, sông, rừng vẽ như bản đồ cổ; mỗi gia tộc là một tòa thành nhỏ cắm cờ màu của họ; đường nối là đường đất; biểu tượng chiến tranh / liên minh / bất tương xâm vẽ pixel.

**Để sau:** thêm gia tộc mới, mỗi gia tộc một nét riêng; tướng / mưu sĩ chiêu mộ từ gia tộc nào mang phong cách trang phục của gia tộc đó.

## 12. Câu hỏi mở

- Đè lên ô có công trình (ngoài thành): cấm hẳn, hay cho phép phá công trình và hoàn lại một phần tài nguyên?
- Sau khi chơi thử: có nên cho người chơi xoay mảnh không?
- Số mảnh mỗi lượt và tỉ lệ xuất hiện ô quan trọng.
- Bản đồ cố định 12×12, hay mở rộng biên khi nâng cấp thành?
- Bộ asset pixel art sẽ dùng (Kenney, itch.io…).

## 14. Âm thanh (M14a, đã chốt)

M14 chia 3 đợt: **M14a âm thanh**, M14b cân bằng, M14c bản phát hành Windows.

**Nguồn:** tất cả âm thanh **tự tạo bằng script** (`tools/audio/sound_gen.py`, Python + numpy, kiểu 8-bit Kairosoft), xuất WAV vào `assets/audio/sfx/` và `assets/audio/music/`. Người chơi bỏ file .ogg / .wav / .mp3 **trùng tên** vào `assets/audio/custom/` để thay bất kỳ âm thanh hay bản nhạc nào.

**Nhạc nền** (chiptune, âm giai ngũ cung Á Đông, lặp lại): menu chính, bản đồ vương quốc (thanh bình), trận đánh; đoạn ngắn thắng / thua khi trận kết thúc và ở màn hình kết thúc ván. Chuyển bản có fade.

**Hiệu ứng:** bấm nút (mọi nút), lỗi (thao tác không được), đặt đất, đặt nền móng / bắt đầu nâng cấp, xây xong, tuyển lính, phá hủy, kết thúc lượt (cồng), sự kiện, rèn, chiêu mộ tướng sĩ, buôn bán / tặng quà (tiếng xu). Trận đánh theo sự kiện: trống trận lúc bắt đầu, dây cung, nỏ, súng, pháo, kỵ binh xung phong, tiếng kim loại khi giáp lá cà (giới hạn số tiếng cùng lúc), tù và khi một đơn vị tan vỡ / rút lui, tướng ngã, mưu kế.

**Âm nền bản đồ (nhẹ):** thỉnh thoảng chim hót, tiếng búa khi đang có công trình thi công; tắt cùng "Hiệu ứng bản đồ" và im khi đang đánh trận.

**Cửa sổ Cài đặt** (nút "Cài đặt" ở Menu trong game và ở menu chính): thanh âm lượng Nhạc nền và Âm thanh hiệu ứng (0–100%), Hiệu ứng bản đồ Bật/Tắt, Toàn màn hình Bật/Tắt. Lưu theo máy (`user://settings.cfg`), không nằm trong file save.

## 15. Chiến dịch (M14b, đã chốt)

Mục tiêu: biến game thành chơi kiểu **chiến dịch**, mở rộng dần từ một góc bản đồ, mục tiêu rõ ràng, dễ tiếp cận hơn kiểu tự do. Thay cho phần bản đồ thế giới 6 gia tộc (§9.1–9.2), thắng hòa bình thịnh vượng (§9b) và hiệp ước bất tương xâm (§9.7).

**Bản đồ chiến dịch:** lưới **5×5**, vẽ trên một tấm bản đồ cổ lớn hơn màn hình, kéo chuột để di chuyển; các thành không xếp thẳng hàng mà lệch nhau tự nhiên, đường đất uốn lượn, có sông, hồ, dãy núi tuyết, rừng thông, đồi và xóm làng. Vương quốc của bạn ở ô góc trên-trái, **24 ô còn lại là 24 gia tộc**. Hai ô kề nhau (trên / dưới / trái / phải) là láng giềng. Lúc đầu chỉ có 2 láng giềng; đánh xong thì gặp thêm gia tộc mới, càng vào giữa bản đồ càng giáp nhiều mặt: mở rộng quá nhanh thì phải đối đầu nhiều gia tộc hiếu chiến cùng lúc, đánh quá chậm thì quân cướp ngày càng đông và mạnh.

**Khoảng cách** tính từ lãnh thổ hiện tại (ô gốc + mọi gia tộc đã thôn tính), theo số bước trên lưới:
- **Giáp ranh (1 bước):** tuyên chiến, tấn công được; chỉ những gia tộc này mới tuyên chiến và xâm lược bạn.
- **Trong 2 bước:** giao thương, tặng quà, hợp đồng giao thương, liên minh.
- **Xa hơn:** chỉ xem trên bản đồ, chưa qua lại được.

**Sức mạnh gia tộc** theo vành (số bước từ góc của bạn, 1–8) và tăng dần theo thời gian:
- Vành 1–2 dùng lính bậc nông dân; vành 3–4 có lính tinh nhuệ; vành 5 trở đi có cấm quân, kỵ binh nặng, hỏa khí. Quân số tối đa tăng theo vành. Góc đối diện là gia tộc mạnh nhất.
- Quân số tối đa của mọi gia tộc tăng 0,7% mỗi lượt (tối đa gấp đôi; trước M22a là 1%).
- Mọi gia tộc hồi **10% quân số tối đa mỗi lượt** (trước đây +2 lính).

**Thôn tính và mở đất:** cứ thôn tính **2 gia tộc** thì bản đồ vương quốc thêm 2 hàng / cột đất hoang (mở đất chậm, dễ kiểm soát), lần lượt theo chiều kim đồng hồ **trên → phải → dưới → trái**, không phụ thuộc gia tộc ở hướng nào. Tối đa 8 lần (2 vòng, sau 16 gia tộc): bản đồ từ 12×12 lên 20×20. Chỉ thôn tính mới mở đất: thắng trận phòng thủ, hay đánh thắng mà gia tộc chưa đầu hàng, thì không. Thua một trận bị xâm lược thì mất đất ở cạnh bản đồ hướng về phía gia tộc đó.

**Thành trì bị khóa theo chiến công:** muốn lên cấp thành phải đã thôn tính đủ số gia tộc: cấp 2 cần 1, cấp 3 cần 3, cấp 4 cần 6, cấp 5 cần 10, cấp 6 cần 15 (vẫn trả tài nguyên và mất lượt như trước). **Đồng minh tính như đã thôn tính** cho mốc thành; liên minh bị phá thì không tính nữa (thành đã lên cấp vẫn giữ).

**Sau lượt chơi thử đầu tiên:** mốc cấp 5 / 6 giảm từ 12 / 24 xuống 10 / 15 gia tộc. Trên chiến trường mỗi hình lính đại diện 7 lính (trước là 4) để đỡ giật khi quân đông. Bảng kết quả trận gộp theo **loại quân** cho cả hai phe (số đội, đầu trận, tử trận, còn lại, hạ được, số đội bị vỡ; quân đồng minh cho mượn tách riêng theo gia tộc), không liệt kê từng đội.

**Chiến thắng duy nhất: thống nhất** — mọi gia tộc trên bản đồ hoặc đã bị thôn tính, hoặc đang là đồng minh. Bỏ thắng hòa bình thịnh vượng, bỏ nút "Mục tiêu". Thua vẫn như cũ: thành chính thất thủ.

**Bỏ hiệp ước bất tương xâm** (không còn coi trọng hòa bình). *Có lại từ M16a, luật mới ở §17.*

**Quân cướp** nhiều và mạnh dần theo lượt: cứ mỗi 10 lượt tỉ lệ cướp tăng (có trần), số đội cướp tăng như trước, về sau có thêm kỵ binh cướp.

**Bảng thông báo** (cột bên trái, thu gọn được cả cột): thống kê mỗi lượt và những gì đang diễn ra, không ghi tài nguyên đã thu. Ba nhóm, mỗi dòng có tiêu đề với nút mũi tên bên phải để xổ ra / thu lại phần chi tiết, mặc định mở, người chơi tự ẩn dòng không quan tâm (nhớ theo máy):
- **Công trình:** đang thi công (còn mấy lượt), vừa xây / nâng cấp xong, xưởng rèn, thiếu phí duy trì.
- **Ngoại giao:** đang chiến tranh với…, vừa tuyên chiến, đình chiến, hợp đồng giao thương (đưa / nhận gì, còn mấy lượt), đang liên minh với… (còn mấy lượt), liên minh hết hạn / tan vỡ.
- **Quân đội & tướng sĩ:** bổ sung quân, lính bỏ trốn vì thiếu lương, tướng sĩ bị thương / vừa lành, ứng viên mới, thành chính nguy hiểm.
Bảng thông tin ô đất chuyển xuống đáy cột này.

**Bảng báo cáo quan trọng (M14g, đã chốt):** đầu lượt, sau trận cướp / xâm lược (và bảng kết quả trận), trước các sự kiện ngẫu nhiên, nếu có tin quan trọng thì hiện một bảng giữa màn hình, chỉ tắt bằng nút **OK** hoặc **Enter** (Esc cũng được). Gồm: bị tuyên chiến, đặc vụ bị lộ (trốn về / bị giết), tổng tướng bị thương / tử trận và mưu sĩ bị thương trong trận đầu lượt, lính đào ngũ vì thiếu lương, đồng minh rời bỏ, thành chính nguy hiểm; sau này thêm vùng đạo tặc xuất hiện (M14i). Không có tin nào thì không hiện. Trận người chơi tự đi đánh đã có bảng kết quả riêng nên không lặp lại.

**Ván mới, độ khó và tướng địch (M14h, đã chốt):**
- Bấm **Ván mới** mở bảng chọn: trên cùng là hình **thành trì cấp 6, tổng tướng và lính** của người chơi, đổi màu ngay theo màu đang chọn (mái và cờ thành trì cũng đổi màu trên bản đồ); rồi **tên gia tộc / vương quốc** (để trống = "Vương quốc của bạn"; hiện trên bản đồ thế giới và tên phe trong trận), **màu chủ đạo** (8 màu: áo quân, cờ, người đi tuần trên bản đồ, vương quốc trên bản đồ thế giới) và gần cuối bảng là **độ khó**; hai nút **Bắt đầu chơi** và **Về màn hình chính**. Cả ba lựa chọn lưu trong bản lưu; bản lưu cũ là Bình thường, tên và màu mặc định.
- **Độ khó** quyết định số lính mỗi đơn vị địch so với đơn vị tiêu chuẩn của người chơi: **Dễ 75%, Bình thường 100%, Khó 150%, Huyền thoại 200%**. Số đơn vị giữ nguyên, mỗi đơn vị to/nhỏ hơn; quân lực gia tộc trên bản đồ cũng nhân theo. Áp dụng cho quân gia tộc (đánh, xâm lược, gửi quân giúp nhau) và cướp (sau này cả thảo phạt). Bảng lưu game và màn kết thúc ghi độ khó.
- **Huyền thoại** mở cho các ván sau khi thắng (thống nhất) một ván Bình thường, Khó hoặc Huyền thoại (nhớ theo máy).
- **Tướng và mưu sĩ của gia tộc**, theo quân lực hiện tại của gia tộc (không tính hệ số độ khó): **yếu** (dưới 150 lính) không có ai ra trận; **trung bình** (150–399) có **một tướng hoặc một mưu sĩ** 1–2 sao (mỗi gia tộc luôn cùng một loại); **mạnh** (từ 400) có **cả tướng lẫn mưu sĩ 3 sao**. Huyền thoại: trung bình +1 sao, mạnh +2 sao. Không có trang bị, không có đặc tính. Gia tộc lớn lên thì được người mới sao cao hơn; bị đánh yếu đi thì tạm không cho họ ra trận.
- Họ ra trận như của ta: tướng có đội cận vệ và cộng chỉ số cho quân gia tộc (không cho quân được gửi sang giúp), đội cận vệ tan thì cả quân mất nhuệ khí; mưu sĩ dùng mưu kế đầu trận. Tướng địch ngã ngựa: **30% tử trận** (gia tộc có tướng mới sau 5 lượt), không thì bị thương 3 lượt; mưu sĩ địch thua trận có 50% bị thương 3 lượt. Người bị thương ở nhà. Bảng kết quả trận ghi số phận của họ; bảng gia tộc trên bản đồ ghi tên và sao của họ.

**Thảo phạt đạo tặc (M14i, đã chốt):**
- **Vùng nổi loạn:** từ lượt 8, khi chưa có vùng nào, mỗi lượt có **10%** xuất hiện một vùng **3×3** trên đất của vương quốc, chạm rìa lãnh thổ, không bao giờ trùng thành chính; chỉ một vùng cùng lúc, dẹp xong phải chờ ít nhất **5 lượt** mới có vùng mới. Báo trong bảng báo cáo quan trọng.
- Ô trong vùng **bị khóa hẳn**: công trình không sản xuất, không tính để mở lính / tác dụng; không đặt đất, không xây, không nâng cấp, không di chuyển công trình vào hay ra. Vùng nhấp nháy đỏ, có lính cướp đứng trong đó.
- Chưa có đội thảo phạt thì cứ **2 lượt** vùng lan thêm một ô về mọi phía còn lan được (chỉ trên đất của mình); dừng khi chạm thành chính. Đất mất đi thì ô đó rời vùng. Bỏ mặc chỉ khóa công trình, không mất gì thêm.
- **Bảng thảo phạt** (bấm vào vùng đỏ): tab **Quân địch** (số ô, số ải và trận phục kích, quân cướp mỗi trận, tỉ lệ gặp tướng nổi loạn, phần thưởng) và tab **Cử quân**: tối đa **1 tướng, 1 mưu sĩ, 10 đơn vị lính** (không tốn chi phí); bấm **Tiến hành thảo phạt** thì bảng đóng. Đang đi thì bấm vào vùng đỏ xem tiến trình và nút **Xem trận ải N**.
- **Số ải theo cấp thành** 1–6: 1/1/2/2/3/4 ải, mỗi ải 1/1/2/2/3/3 trận phục kích liền nhau. **Mỗi lượt đi một ải** (đánh vào cuối lượt). Mỗi trận 1–5 đơn vị cướp (theo ải, số vùng đã dẹp và độ lớn vùng; nhân theo độ khó), ải sau lính cướp có cấp cao hơn. **Cuối mỗi ải có thể gặp tướng nổi loạn** (15% + 20% mỗi ải sau + 5% mỗi vùng đã dẹp, tối đa 90%) dẫn thêm một đơn vị.
- Trận vẫn là giả lập như thường; đơn vị **bỏ chạy hoặc bị tiêu diệt là mất luôn** (khỏi quân đội); **hết ải cả đội hồi phục đủ quân**. Thua một trận là cả đội tan như thua trận thường: lính mất hết, tướng ngã ngựa 30% tử trận (không thì bị thương), mưu sĩ 50% bị thương; vùng đỏ vẫn còn, cử đội khác được.
- **Màn phát lại** (ải được đánh và tính xong ngay khi kết thúc lượt — kinh nghiệm, vật phẩm, lính về nhà — nên lính vừa về có thể phòng thủ trận đầu lượt sau; mỗi ải **tự phát đầu lượt sau, trước** trận xâm lược / cướp và bảng tin quan trọng; bấm vùng đỏ để xem lại bất kỳ ải nào đã đánh): màn hình ngang, đội đi từ trái sang phải, **mỗi đơn vị một nhân vật**, xếp **cột 3 hàng ngang** (tướng đứng đầu, rồi kỵ binh, cận chiến, đánh xa, mưu sĩ theo sau), thanh máu dưới chân; toán cướp xông ra từ bên phải, hai bên giáp nhau, ai hết quân / vỡ trận thì **văng xoay ra khỏi màn hình**; đánh liên tục các trận; nhạc riêng; x1/x2/x4, Bỏ qua; xong thì **bảng thống kê** ải (trận, tướng nổi loạn, mỗi đơn vị: lính, mất, hạ, kết cục).
- **Phần thưởng khi đội về** (thắng hay thua đều nhận phần đã kiếm được): mỗi trận thắng tướng / mưu sĩ +30, lính +20 kinh nghiệm; mỗi ải vượt qua **40 × số thứ tự ải × độ lớn vùng** mỗi loại lương thực / gỗ / đá và **một món trang bị** (ải sau dễ ra đồ hiếm, có cơ hội nhỏ ra Huyền thoại).
- **Khi đi vắng:** tướng / mưu sĩ không chỉ huy, không giữ tác dụng chức (vd. Ngoại giao) và không ra trận ở nhà, **không sa thải được**; tổng tướng đi vắng thì quân ở nhà đánh không có tướng. Lính đi vắng vẫn chiếm chỗ và tốn phí nuôi, không đánh trận ở nhà, không tự bổ sung, không giải tán được. Danh sách tướng sĩ và quân đội ghi "đang thảo phạt".

**Bản lưu cũ** (bản đồ 6 gia tộc) không tải được nữa: báo phiên bản cũ, bắt đầu ván mới.

**Sửa lỗi kèm theo:** khi chiêu mộ hoặc cộng điểm cho tướng sĩ, cửa sổ không còn co giãn làm khựng.

## 16. Bản phát hành Windows (M14c, đã chốt)

- **Bản 0.1 Early Access**, chỉ gửi bạn bè: file zip gồm `KingdomTiles.exe` (dữ liệu game gói luôn trong exe) và `Doc truoc.txt` (cách chạy, cảnh báo SmartScreen vì chưa ký số, chỗ để bản lưu và nhật ký).
- Phiên bản lấy từ `application/config/version` trong `project.godot`, hiện ở góc menu chính và bảng Giới thiệu.
- **Bản 0.2 Early Access (M17):** gồm mọi thứ của M16 (cân bằng ngoại giao, bất tương xâm, đặc vụ, sự kiện, chợ đen, Bí kíp và đột phá, chúa công đi bộ, cố vấn Linh Nhi / Tử Uyên, tỉ thí, đấu trí, tướng sĩ tự xin luyện tập). Bản lưu của 0.1 vẫn tải được (phiên bản lưu không đổi; trường mới lấy mặc định: chúa công mẫu 0 "Chúa công", cố vấn Linh Nhi, Bí kíp 0, chưa từng tỉ thí / đấu trí).
- **Cách chơi:** bảng 7 tab (Bắt đầu, Đất đai, Xây dựng, Quân đội, Tướng sĩ, Ngoại giao, Thảo phạt), mỗi tab vài đoạn ngắn. Từ 0.2: Bắt đầu thêm mục Ván mới (chúa công, cố vấn); tab Tướng sĩ mới (tướng và mưu sĩ, lò rèn, đột phá, tỉ thí, đấu trí, chợ đen); Ngoại giao thêm mưu sĩ Ngoại giao; Thảo phạt thêm Bí kíp, tướng nổi loạn và mục Sự kiện.
- **Giới thiệu:** tab Trò chơi (tác giả, công cụ, nguồn đồ họa / chân dung AI / âm thanh), tab Bản quyền (giấy phép MIT của Godot và mọi thành phần bên thứ ba lấy thẳng từ engine), tab Báo lỗi (đường dẫn thư mục nhật ký và bản lưu, nút mở thư mục).
- **Nhật ký:** game luôn ghi log vào `user://logs/godot.log` (giữ vài lần chơi gần nhất); lúc mở menu ghi một dòng phiên bản, Godot và hệ điều hành.
- Build lại: `python tools/release/build_windows.py` (export preset "Windows Desktop" trong `export_presets.cfg`, ra `build/KingdomTiles_v<phiên bản>_Windows.zip`). Exe chưa có icon riêng (cần rcedit), cửa sổ game vẫn dùng icon của game.
- Thư mục `assets/audio/custom/` chỉ có tác dụng khi chạy trong Godot editor; bản build dùng nhạc đã gói sẵn.
- **Nhạc bản đồ vương quốc làm lại** (người chơi thấy bản cũ tone quá cao): nhẹ và chill hơn, 76 BPM, thấp hơn một quãng tám, giai điệu gảy mềm kiểu đàn tranh thưa nốt trên pad hợp âm ấm, arpeggio khẽ, trống rất nhẹ, có tiếng vang; khoảng 2 phút rồi lặp lại liền mạch. Các bài khác giữ nguyên.

## 17. Cân bằng và ngoại giao (M16a, đã chốt)

Sau khi chơi bản 0.1: về late game mọi gia tộc đều Thù địch và tỉ lệ liên minh luôn 0%, dù tặng quà hay có mưu sĩ Ngoại giao giỏi.

**Nguyên nhân:** mức đe dọa của vương quốc tăng mãi theo đất, số gia tộc bị thôn tính (+15 mỗi gia tộc) và số lính. Ở save lượt 158 đe dọa là 267: cảnh giác trừ quan hệ từ 87 đến 211 điểm, và tỉ lệ liên minh bị trừ thêm 133%.

**Cảnh giác có giới hạn:**
- Cảnh giác trừ tối đa **40** điểm quan hệ (trước khi tính mưu sĩ Ngoại giao). Bản lưu cũ có cảnh giác cao hơn bị hạ ngay về 40 khi tải.
- Phần đe dọa trừ vào tỉ lệ liên minh tối đa **25%**.
- **Đồng minh không cảnh giác** với vương quốc.

**Mưu sĩ Ngoại giao mạnh hơn:** mỗi điểm giảm **4%** cảnh giác (trước 3%) và **+3%** khả năng gia tộc đồng ý hợp đồng / liên minh / bất tương xâm / nghị hòa (trước 2%).

**Hiệp định bất tương xâm trở lại:**
- Ký được từ quan hệ **Trung lập (≥ −19)**, không chiến tranh, trong tầm 2 vùng, chưa liên minh.
- Tỉ lệ đồng ý = 40% + 1% mỗi điểm quan hệ trên −19 + tính cách (như hợp đồng) + 3% mỗi điểm Ngoại giao, tối đa 95%. Từ chối thì chờ **3 lượt** mới đề nghị lại.
- Kéo dài **10 lượt**, quan hệ **+10** trong thời gian đó; hết hạn có thông báo, ký lại được.
- Gia tộc đang có hiệp định **không tuyên chiến** (kể cả qua sự kiện) và không gửi quân giúp bạn của họ khi vương quốc đánh bạn họ.
- Người chơi tuyên chiến khi đang có hiệp định: hiệp định mất, mọi gia tộc khác mất thêm **20** quan hệ. Ký liên minh thì hiệp định không cần nữa (liên minh đã bao gồm).

**Hồi quân doanh trại giảm một nửa:** 5% + 0.5% × cấp mỗi doanh trại (xem §8).

**Thảo phạt đạo tặc thành công:** mọi gia tộc chưa bị thôn tính **+5 quan hệ** (ký ức "Dẹp loạn đạo tặc", mờ dần như quà tặng). Thua thì không có.

## 18. Sự kiện chiến tranh và đạo tặc (M16b, đã chốt)

Thêm vào hệ sự kiện (§9c), cùng cách tung 0–3 sự kiện mỗi lượt. Sự kiện chiến tranh chỉ vào danh sách khi đang có chiến tranh; mỗi cái chờ 8–12 lượt mới lặp lại. Lựa chọn có tỉ lệ thì hiện "Khả năng thành công: X%" ngay dưới nút.

| Sự kiện | Khi nào | Lựa chọn |
|---|---|---|
| **Kho lương bị đánh úp** | Đang chiến tranh với gia tộc đó, kho ≥ 40 lương | Đánh trả: mất 10% lương. Mặc kệ: mất 35% lương |
| **Cơ hội ám sát** | Có đặc vụ đang làm nhiệm vụ ở một gia tộc có tướng hoặc mưu sĩ | Ám sát tướng / Ám sát mưu sĩ: thành công 50% + 5% × sao đặc vụ → mục tiêu bị thương nặng hoặc chết (mỗi bên một nửa; chết thì 5 lượt sau mới có người thay). Thất bại: đặc vụ bị lộ, quan hệ −10, có thể bị giết (như bị bắt), không thì phải trốn về. Chưa phải lúc: không có gì |
| **Tướng bất mãn** | Có tướng ở nhà, từ lượt 10 | Ban thưởng: 40 lương + 10 khoáng sản. Phớt lờ: 40% một tướng bỏ đi (trả lại trang bị) |
| **Dân chúng cầu cứu** | Đang chiến tranh, có công trình sản xuất | Cứu trợ: 30 lương + 15 gỗ + 15 đá. Bỏ qua: 60% có 1–3 công trình sản xuất (nông trại, xưởng gỗ, mỏ) bị bỏ hoang 5 lượt: không sản xuất, vẽ xám có số lượt còn lại |
| **Tù binh quan trọng** | Đang chiến tranh với gia tộc đó | Đòi tiền chuộc: 50% + 5% × sao mưu sĩ Ngoại giao → 60 lương, 40 gỗ, 40 đá, 15 khoáng sản. Chiêu hàng (cần còn chỗ tướng hoặc mưu sĩ): cùng tỉ lệ → một tướng hoặc mưu sĩ (một nửa mỗi loại) gia nhập; sao theo sức gia tộc: yếu 1–2, trung bình 2–3, mạnh 3–4 |
| **Nhóm người khả nghi** | Ván có đạo tặc | Điều tra: 40% + 10% × cấp Sở cảnh sát → dẹp ổ đạo tặc, nhận 30 lương, 30 gỗ, 20 đá, 10 khoáng sản; thất bại thì đạo tặc chắc chắn kéo đến lượt sau. Bỏ qua: 50% đạo tặc kéo đến lượt sau |
| **Đạo tặc cầu hòa** | Có vùng nổi loạn, hoặc vừa đánh thắng cướp trong 3 lượt | Chấp nhận: 30 lương, 20 gỗ, 20 đá và 1–3 đơn vị lính nông dân đủ quân (nếu còn chỗ). Từ chối: không có gì |
| **Địch dụ hàng** | Đang chiến tranh, có tướng hoặc mưu sĩ ở nhà | Tăng đãi ngộ: 50 lương + 10 khoáng sản + 10 gỗ cứng, giữ chân tất cả. Mặc kệ: một tướng hoặc mưu sĩ ngẫu nhiên bỏ theo địch với tỉ lệ 50% − 5% × sao của người đó |

"Đạo tặc kéo đến lượt sau" chỉ thay cho lần tung tỉ lệ cướp; nếu lượt đó có gia tộc xâm lược thì trận cướp dời sang lượt kế. Tướng hoặc mưu sĩ đang đi thảo phạt không bị các sự kiện này ảnh hưởng.

Để sang M16e (cần trận đánh hoặc nhuệ khí tối đa): Đạo tặc bắt quan chức, Mật thư bị đánh cắp, Đặc vụ báo tin khẩn cấp.

## 19. Đột phá giới hạn (M16c, đã chốt)

Tướng và mưu sĩ đã đạt cấp tối đa có thể đột phá để lên tiếp.

- **Mỗi lần đột phá:** trần mỗi chỉ số +2 (10 → 12 → 14 → 16) và cấp tối đa +2. Điểm mới phải kiếm lại bằng kinh nghiệm; điểm đang dư thì dùng ngay được.
- **Số lần theo sao:** 1–2★ được 1 lần, 3–4★ được 2 lần, 5–6★ được 3 lần.
- **Điều kiện:** đạt cấp tối đa hiện tại, không đang đi thảo phạt.
- **Chi phí lần N:** N × (100 lương, 100 gỗ, 100 đá, 20 khoáng sản, 20 gỗ cứng, 20 ngựa) và N cuốn Bí kíp đột phá.
- **Bí kíp đột phá:** chỉ có khi thảo phạt thắng (dẹp yên vùng nổi loạn): 1 cuốn mỗi 2 ải, tối thiểu 1 (1–2 ải: 1, 3–4 ải: 2). Thảo phạt thua không có. Chợ đen (M16d) sẽ bán thêm.
- **Giao diện:** tab Chỉ số của cửa sổ tướng sĩ có mục "Đột phá N/M" (lần tới được gì, cần gì, nút Đột phá bấm hai lần để xác nhận, hoặc lý do chưa được). Tab Tướng sĩ ghi số Bí kíp đang có, "Đột phá N" cạnh cấp và "Có thể đột phá" khi đủ điều kiện.

### Yêu cầu và chi phí bằng icon (M16c, sau góp ý của người chơi)

Mọi bảng thông tin / nâng cấp trình bày điều kiện bằng hình thay vì câu chữ (`RequirementView`):
- **YÊU CẦU:** mỗi điều kiện một dòng, dấu ✓ xanh khi đạt, ✗ đỏ khi chưa (thành chính cấp N, đội thợ rảnh, còn chỗ, công trình cần có, số gia tộc, cấp tối đa, Bí kíp…).
- **CHI PHÍ:** ô icon tài nguyên + số, xanh khi đủ, đỏ khi thiếu; rê chuột xem cần / đang có. Thời gian có icon đồng hồ cát.
- **NHẬN ĐƯỢC / TÁC DỤNG:** mũi tên vàng cho từng lợi ích; sản lượng và phí duy trì là ô icon.
- Áp dụng ở: tab Thông tin và Nâng cấp của mọi công trình và thành chính, cửa sổ Xây dựng, Tuyển lính, tab Rèn, Chiêu hiền, Chiêu mộ đặc vụ, mục Đột phá và phí nuôi trong cửa sổ tướng sĩ.
- **Gọn hơn (góp ý lần 2):** mô tả công trình chỉ còn công dụng (giới hạn, cấp thành, địa hình, phí duy trì đã có dòng riêng); mỗi tác dụng một dòng; tab Thông tin không liệt kê lính nữa (xem ở tab Quân đội); tab Nâng cấp chỉ hiện ô hình + tên các loại lính tuyển được ngay sau khi lên cấp, loại còn thiếu công trình khác gộp thành "+N loại lính khác…"; công trình không nâng cấp được thì không có tab Nâng cấp; hồi quân hiện "+1% → +1.5%".

## 20. Chợ đen (M16d, đã chốt)

- **Lịch ghé:** cố định mỗi 8 lượt (lượt 8, 16, 24…), gã đến lúc đầu lượt, sau báo cáo quan trọng và sự kiện, trước màn hình kết thúc. Chỉ ở lại lượt đó: đóng cửa sổ ("Rời đi") là gã đi; không đóng thì sang lượt sau gã cũng đi. Từ chối không có hậu quả. Lưu game giữ nguyên quầy hàng (tải lại sẽ thấy lại).
- **Hàng:** 6 ô, xếp 3 trên 3 dưới. Mỗi ô có 20% là Bí kíp đột phá (150 lương, 30 khoáng sản, 30 gỗ cứng), còn lại là một trang bị ngẫu nhiên của tướng hoặc mưu sĩ, độ hiếm theo tỉ lệ 35 / 32 / 22 / 9,5 / 1,5% (Thường / Tốt / Hiếm / Sử thi / Huyền thoại). Món Huyền thoại bày bán chỉ tính là "đã tìm thấy" khi mua (làm mới hay gã đi thì nó vẫn có thể rơi ra ở nơi khác); hết món Huyền thoại thì thành Sử thi.
- **Giá theo độ hiếm** (mỗi số dao động ±20%):
  - Thường: 15 lương, 15 gỗ, 10 đá.
  - Tốt: 30 lương, 30 gỗ, 20 đá, 5 khoáng sản.
  - Hiếm: 50 lương, 50 gỗ, 50 đá, 15 khoáng sản, 15 gỗ cứng.
  - Sử thi: 100 lương, 100 gỗ, 100 đá, 40 khoáng sản, 40 gỗ cứng.
  - Huyền thoại: 250 lương, 250 gỗ, 250 đá, 100 khoáng sản, 100 gỗ cứng.
- **Mua:** trang bị vào kho đồ (kho đầy thì không mua được; Bí kíp vẫn mua được). Món đã mua hiện "Đã bán".
- **Làm mới:** tối đa 3 lần mỗi lần ghé, mỗi lần 10 khoáng sản + 10 gỗ cứng, thay cả 6 ô.
- **Bán đồ (Hành trang):** nút dưới portrait chuyển sang trang hành trang: mọi món trong kho, rồi các món tướng / mưu sĩ đang mang (kèm mặt người mang, như tab Trang bị). Gã trả 1,5 lần giá phân rã (làm tròn lên, luôn hơn phân rã ít nhất 1). Bán món đang mang thì tháo ra luôn; người đang đi thảo phạt thì không bán được. Bấm Bán hai lần để chắc chắn.
- **Giao diện:** bố cục cố định (thẻ hàng cùng cỡ 270×250, tác dụng dài thì cuộn trong thẻ; trang Mua và Hành trang cùng kích thước). Cột trái: portrait gã chợ đen (áo choàng đen, nón lá che mắt, cười gian với chiếc răng vàng, đèn lồng trong đêm; `tools/art/portrait_art.py`, có thể thay bằng `assets/portraits/custom/black_market.png`) và một câu chào, nút Làm mới với giá, số đồ trong kho và nút Hành trang; mỗi ô có icon, tên theo màu độ hiếm, tác dụng (mũi tên vàng) và giá bằng ô icon (xanh đủ / đỏ thiếu).

## 21. Sự kiện có trận đánh và nhuệ khí tối đa (M16e, đã chốt)

- **Nhuệ khí tối đa:** một số lựa chọn đổi nhuệ khí ban đầu của quân ta hoặc quân địch (`MoraleEffects`). Có hai loại: "trận kế tiếp" với gia tộc của sự kiện (hết sau trận đó), hoặc "trong N lượt". Chỉ tác động lính của chính bên đó (không tác động quân đồng minh), nhuệ khí không xuống dưới 1. Các hiệu ứng đang có hiện ở mục "Nhuệ khí tối đa" trong cột thông báo.
- **Mỗi lượt tối đa 1 sự kiện dính tới tổng tướng hoặc trận đánh** (thách đấu, phục kích, tin tuồn ra, bắt quan chức). Trước khi hiện, sự kiện đó được kiểm tra lại: nếu trận đầu lượt hay một câu trả lời trước đó đã làm mất điều kiện (tổng tướng chết / bị thương, tướng địch không còn, gia tộc bị sáp nhập...) thì nó bị bỏ, không tính thời gian chờ, nên có thể ra lại ở lượt sau.
- **Trận do sự kiện:** chọn xong thì nút đổi thành "Vào trận" và màn hình trận mở ngay. Tiểu đội đi theo là 3–5 đơn vị ngẫu nhiên đang ở nhà.
- **Tướng địch thách đấu tay đôi** (gia tộc giáp ranh đang chiến tranh, có tướng; ta có tổng tướng ở nhà):
  - Ra nghênh chiến: chỉ hai vị tướng đấu với nhau, có may rủi ±20%, không rút lui được. Người thua chắc chắn chết.
    - Thắng: tướng địch chết, quân địch −2 ở trận kế tiếp với gia tộc đó, tổng tướng có thêm kinh nghiệm.
    - Thua: tổng tướng chết (mất trang bị), quân ta −2.
  - Đóng cổng không ra: quân ta −1 trong mọi trận suốt 5 lượt.
- **Tổng tướng bị phục kích:**
  - Mặc kệ: tổng tướng chết.
  - Phá vòng vây: tổng tướng dẫn tiểu đội phòng thủ trước quân địch bằng 120% quân số tiểu đội. Thua thì mất tiểu đội và tổng tướng ngã ngựa (chết hoặc bị thương như thường).
- **Tin tuồn ra** (gia tộc giáp ranh): cho quân đánh úp, 70% tin thật. Khi đó là một trận tấn công thường (cướp, mất sức mạnh, có thể sáp nhập), nhưng địch chỉ còn 50% quân và −2 nhuệ khí. Nếu là bẫy: tổng tướng bị thương và tiểu đội mất một nửa quân. Hoặc bỏ qua.
- **Đạo tặc bắt giữ quan chức** (khi có đạo tặc gần đây):
  - Cứu viện: tiểu đội (và tổng tướng nếu có) tấn công đạo tặc bằng 100% quân số tiểu đội, đạo tặc tối đa 6 đơn vị.
    - Thắng: được 60 lương, 60 gỗ, 60 đá, 10 khoáng sản, mọi gia tộc +3.
    - Thua: mọi gia tộc −5.
  - Chuộc người: 100 lương + 20 khoáng sản.
  - Bỏ mặc: mọi gia tộc −8.
- **Mật thư bị đánh cắp:**
  - Thay đổi kế hoạch: 60 lương, 40 gỗ, 15 khoáng sản.
  - Bỏ qua: 80% quân địch +2 ở trận kế tiếp với ta.
- **Đặc vụ báo tin khẩn** (có đặc vụ ở gia tộc giáp ranh đang chiến tranh):
  - Tin tưởng: 50% tin thật, gia tộc đó tấn công đầu lượt sau và quân ta +3. Nếu là tin giả: quân ta −3 ở trận kế tiếp với họ.
  - Mặc kệ: 50% không sao, 50% họ tấn công đầu lượt sau và quân ta −1.
- **Thủ lĩnh đạo tặc:** từ lượt 20 đạo tặc có một thủ lĩnh có tên, dẫn các trận cướp như tướng gia tộc. Từ lượt 20 thủ lĩnh yếu (1–2★), từ lượt 40 trung bình (3–4★), từ lượt 60 mạnh (5–6★); khi đến mốc mới thì thủ lĩnh mạnh hơn lên thay. Thủ lĩnh ngã ngựa có thể chết; chết thì 5 lượt sau mới có người mới. Cột thông báo chỉ hiện mục "Đạo tặc" khi tỉ lệ cướp đang bị tăng / giảm.
- **Thủ lĩnh đạo tặc thách đấu** (từ lượt 20, có thủ lĩnh, không cần chiến tranh):
  - Cử tướng ra đấu: người chơi chọn bất kỳ vị tướng nào ở nhà sẵn sàng ra trận (có ảnh, sao, Võ lực, Thống suất, và chỉ số của đối thủ). Người thua tử trận.
    - Thắng: thủ lĩnh chết; trong 10 lượt đạo tặc −2 nhuệ khí tối đa ở mọi trận với ta và tỉ lệ cướp ×0,5.
    - Thua: tướng được cử chết; trận kế tiếp với đạo tặc quân ta −2.
  - Đóng cổng: quân ta −1 nhuệ khí tối đa trong 5 lượt, tỉ lệ cướp ×2 trong 5 lượt (tối đa 90%).
  - Nhuệ khí "với đạo tặc" áp dụng cho trận cướp và trận cứu quan chức, không áp dụng cho trận với gia tộc hay thảo phạt.
- **Thách đấu khi thảo phạt và trong hầm ngục** (đổi 24/12/2026, bỏ ô chọn lúc cử quân): khi có tướng đi cùng, mỗi ải hoặc mỗi tầng có 25% một tướng địch chặn đường trước trận đầu. Đội đang đi thì gặp, bảng so hai tướng hiện ra (chân dung, sao, cấp, Võ lực, Thống suất, trang bị đang mang), chọn Ra đấu hoặc Từ chối. Hai sự kiện thách đấu trước cổng thành cũng có bảng so này.
  - Thắng: quân địch −2 nhuệ khí ngay trong ải (tầng) đó, ta lấy món trang bị tốt nhất của tướng địch. Thua: quân ta −2; đi thảo phạt thì tướng tử trận, trong hầm ngục chỉ bị thương. Từ chối: quân ta −1 trong ải (tầng) đó.
  - Tướng chặn đường có trang bị theo số sao (mỗi ô 25% + 10% mỗi sao, sao càng cao đồ càng hiếm). Tướng gia tộc và thủ lĩnh cướp không mang trang bị.
- **Trận tay đôi trông thế nào:** máu mỗi bên là tướng cộng cận vệ, gộp thành 10 người như nhau cho cả hai (nếu lấy đúng số cận vệ theo sao thì tướng nhiều sao thắng gần như chắc chắn), nên thanh máu tụt dần; trên sân chỉ vẽ hai vị tướng. Trận dài khoảng 20 giây; tỉ lệ thắng giữ như cũ (cùng sao ~50%, hơn 2 sao ~90%). Hai tướng vừa đánh vừa phi ngựa qua lại, lên xuống sân, lúc áp sát chém nhau, lúc dạt ra; cảnh xem lại khi thảo phạt cũng vậy.
- **Bảng thống kê ải:** chia hai cột. Bên trái là diễn biến (tự xuống dòng) và phần thưởng bằng icon; bên phải là bảng đơn vị gộp theo loại lính (Còn = số đội còn lại / số đội đã đi), nên bảng không còn dài đến mức bị thu nhỏ.

## 22. Lính mới, Chùa và chợ nâng cấp (M16f, đã chốt)

- **Kỵ cung** (loại "Kỵ cung", 3 cấp, 12 lính/đơn vị, hàng sau, là kỵ binh nên sợ thương binh):
  - Cần trại tập bắn + chuồng ngựa cấp 1/2/3 và doanh trại cấp 1/3/6.
  - Trong trận đứng ở cánh như cung thủ, bắn 3 loạt (yếu hơn cung thủ cùng cấp: tầm xa 5/7/9 so với 6/8/11), sau loạt thứ 3 thì thôi bắn, xông lên hàng trước và xung kích như kỵ binh nhẹ.
  - Nếu không còn quân nào đứng trước thì kỵ cung thành tiền tuyến và đánh cận chiến luôn (như cung thủ).
  - Kỵ cung nông dân / tinh nhuệ / hoàng gia: cận chiến 6/7/9, phòng thủ 4/5/7, giáp 2/3/5, xung kích 8/11/14, sĩ khí 8/10/12, nạp tên 4/4/3,5 giây; giá có ngựa (3/4/5).
- **Võ tăng** (loại "Võ tăng", 3 cấp, 20 lính/đơn vị, hàng trước): Tăng binh / Võ tăng tinh nhuệ / La Hán hộ quốc.
  - Cần võ trường cấp 1/2/3 và Chùa cấp 1/3/5 (không cần doanh trại).
  - Ít giáp (2/3/4), đánh mạnh (cận chiến 11/14/17), sĩ khí cao (11/13/16).
  - **Tĩnh tâm:** không mất nhuệ khí khi tướng ngã, và mưu kế của địch không làm giảm nhuệ khí (các tác dụng khác của mưu kế vẫn có). Trận hiện không có luật "đơn vị bên cạnh tan vỡ làm giảm nhuệ khí", nên phần đó chưa cần.
- **Chùa** (hành chính, từ thành cấp 2, chỉ 1 chùa, 5 cấp, xây 3 lượt, nuôi 2 lương thực + 1 mỗi cấp):
  - Nhuệ khí cho quân ta +1 / 1,5 / 2 / 2,5 / 3 (đơn vị của vương quốc, kể cả đạo thảo phạt và quân sự kiện; quân đồng minh và cận vệ tướng không được).
  - Hiệu quả công trình sản xuất +5 / 6 / 7 / 8 / 10%.
- **Chợ** nâng được 6 cấp (không quá cấp thành): mỗi chợ đổi thêm 10 / 12 / 14 / 16 / 18 / 20 giá trị hàng mỗi lượt; mỗi chợ cố định +1% hiệu quả công trình sản xuất ở mọi cấp (thành cấp 6 có 5 chợ → +5%). Giá lợi hơn giữ như cũ.
- **Giảm sức mưu sĩ (~25%):**
  - Nội chính: mỗi điểm +1,5% sản lượng, −1,5% giá xây, −1,5% phí nuôi (trước là 2%).
  - Ngoại giao: mỗi điểm giá lợi 1,5%, khả năng chấp nhận +2,25%, cảnh giác −3%, quà +2,25%.
  - Quân sư: mỗi điểm +2,5% tỉ lệ mưu kế (trước 3%), +0,25 sĩ khí (trước 0,3).
- **Gia hạn hợp đồng giao thương:** khi hợp đồng còn 5 lượt trở xuống, cửa sổ hợp đồng có ô "Gia hạn thêm N lượt" (5–30) giữ nguyên điều khoản; khả năng đồng ý tính như ký mới với điều khoản đó. Đồng ý thì số lượt cộng thêm vào số còn lại; mỗi lượt chỉ hỏi được một lần (dùng chung với đề nghị ký).

## 23. Hình tướng theo sao và sự kiện đấu tướng (M16g, đã chốt)

Cách đánh của trận đấu tay đôi nay theo mục 57.

- **Sự kiện đấu tướng xuất hiện nhiều hơn:** trọng số của "Thủ lĩnh cướp khiêu chiến" và "Tướng địch thách đấu" tăng từ 1,5 lên 4,5 (khoảng 2% lên khoảng 6% mỗi lượt cho mỗi sự kiện; thời gian chờ 12 lượt giữ nguyên). Tỉ lệ kết quả không đổi.
- **Hình tướng và mưu sĩ có 3 bậc theo sao** (nam / nữ, mọi loại vũ khí của tướng):
  - 1–2★: tướng áo da, mũ sắt chóp ngắn, ngựa yên trơn, không áo choàng; mưu sĩ đội mũ vải mềm, áo trơn.
  - 3–4★: tướng giáp vảy, mũ sắt có tua, ngựa phủ giáp vảy, che mặt ngựa bằng sắt, có áo choàng; mưu sĩ đội mũ cánh chuồn, viền áo bạc.
  - 5–6★: tướng giáp vàng, mũ vàng cắm lông trĩ, viền và che mặt ngựa bằng vàng, áo choàng dài; mưu sĩ viền và thêu vàng, mũ có trang sức vàng, quạt cán vàng.
- **4 khung hình mỗi tư thế** cho tướng và mưu sĩ (lính thường vẫn 2 khung); nhịp chuyển động giữ như cũ nên tướng trông mượt hơn. Đòn đánh của tướng có 4 nhịp: lấy đà, giơ cao, chém, theo đà.
- **Hào quang chỉ cho 5–6★:** 5★ có quầng sáng xanh nhạt dưới chân, nhấp nháy nhẹ; 6★ có quầng vàng và đốm sáng vàng bay lên quanh người. Thấy trong trận, trong màn thảo phạt và ở hình đứng trong cửa sổ tướng sĩ.
- **Tướng và mưu sĩ của gia tộc (thay luật M14h):** mọi gia tộc đều có một tướng và một mưu sĩ, sao theo sức mạnh hiện tại: gia tộc yếu 1–2★, vừa 3–4★, mạnh 5–6★; trong hai người chỉ một người được mức sao cao nhất của bậc (ví dụ gia tộc mạnh có tướng 6★ thì mưu sĩ 5★). Khi gia tộc đổi bậc, người không còn hợp bậc được thay bằng người mới. Huyền thoại: gia tộc yếu và vừa +1 sao (mạnh vẫn 5–6★).
- **Bảng đặt đất** không còn nhắc "đất tự nó không cho tài nguyên" (để dành cho phần hướng dẫn sau này).
- **Đấu tướng:** hai tướng bắt đầu ở hàng sau (chỗ của quân đánh xa), mặt hướng vào nhau, rồi lao vào giữa trận.

## 24. Chúa công và tướng đi bộ (M16h, đã chốt)

- **Chúa công** là nhân vật của người chơi: không có chỉ số, không ra trận thường. Chọn ở màn Ván mới (dòng "Chúa công" → nút "Thay đổi"), lưu cùng ván.
- **6 mẫu có sẵn** (3 nam, 3 nữ), chọn bằng ← / →, kèm ô đặt tên (bỏ trống thì gọi là "Chúa công"):
  - Thiên tử (Long bào, tóc đen): Thiên tử, Nữ hoàng.
  - Chiến binh (Chiến bào, tóc vàng): Bá vương, Nữ tướng quân.
  - Mưu sĩ (Nho phục, tóc bạc): Mưu chủ, Nữ mưu chủ.
- **Chỉ hiện chân dung** (ảnh vẽ bằng Gemini riêng cho từng mẫu, khung vàng; không lấy ảnh trong kho tướng): ở cửa sổ chọn chúa công và ở đầu tab Thông tin của Thành chính (to bằng chân dung trong Chiêu hiền). Chúa công không đứng trên tường thành trong trận. Prompt trong `docs/gemini_prompts.md`.
- **Sprite đi bộ** (4 khung mỗi tư thế, 5 tư thế) cho tướng nam / nữ theo 3 bậc sao × loại vũ khí, và cho các đối thủ giang hồ của mini game tỉ thí (M16j). Chúa công không có sprite đi bộ (sau M16j: đối thủ tỉ thí là NPC).
- **Sau này:** có thể thêm xuất thân ngẫu nhiên, người chơi trả lời vài lựa chọn để chúa công nhận một ít lợi thế nhỏ.

## 25. Cố vấn Linh Nhi và Tử Uyên (M16i, đã chốt)

M16i chia hai phần: **M16i-a** (hệ thoại, chân dung, các báo cáo) và **M16i-b** (thoại cho mọi sự kiện, cố vấn kể thay phần mô tả).

- **Chọn một trong hai cố vấn** ở màn Ván mới (lưu cùng ván); đều gọi người chơi là "Chúa công". **Chỉ cố vấn đã chọn nói**, mỗi chỗ một câu (sau playtest: hai người cùng nói làm các bảng dài ra không cần thiết).
  - **Linh Nhi** (nữ): vui tươi, nhiều năng lượng, bộc lộ cảm xúc, đôi khi hấp tấp, rất trung thành. Xưng "tiểu nữ" hoặc "Linh Nhi". Khen nhiệt tình (hơi quá đà) khi thành công; khi thất bại thì an ủi, không làm Chúa công thấy mình dại, rồi gợi ý nhẹ. Gặp chuyện hiếm thì tò mò, háo hức.
  - **Tử Uyên** (nam): điềm tĩnh, nghiêm túc, lý trí, nói thẳng và gọn, không phóng đại. Xưng "thuộc hạ". Khen ít lời khi thành công; khi thất bại thì chỉ ra chỗ sai, cứng rắn nhưng lễ độ. Gặp chuyện hiếm thì nghi ngờ, cảnh giác. Sự quan tâm thể hiện qua việc làm (pha trà, chuẩn bị sẵn) hơn là lời lẽ.
  - Hai người có giọng riêng: cùng một tình huống thì nói khác nhau, đôi khi đánh giá khác nhau.
- **Biểu cảm:** bình thường, vui, lo lắng, ngạc nhiên (4 ảnh mỗi người; Linh Nhi biểu cảm mạnh, Tử Uyên kiềm chế). Chưa có ảnh thì dùng chân dung ghép bằng script.
- **Cách hiện:** khung thoại ngay trong cửa sổ (chân dung, tên, câu nói), không thêm lần bấm.
- **Luật thoại:** chỉ nói điều người chơi đã biết (không biết trước kết quả bị giấu); thoại theo **kết quả thật**, không khen một quyết định có kết quả xấu; mỗi tình huống có vài câu khác nhau để ít lặp; thoại lưu thành dữ liệu theo tình huống, thêm tình huống mới không phải sửa code.
- **M16i-a nói ở:** lời mở đầu ván mới, báo cáo trận (bị cướp, bị xâm lược, tấn công, sáp nhập, trận của sự kiện; thắng / thua, tổng tướng tử trận), kết quả thảo phạt, báo cáo quan trọng, chợ đen, chiến thắng / thất bại cả ván.
- **M16i-b sự kiện (đã chốt):**
  - Bảng sự kiện: cố vấn **kể thay hẳn đoạn mô tả** (khung chân dung + câu kể ngay dưới tiêu đề). Mỗi sự kiện có 2 câu kể cho mỗi cố vấn, chỉ nói điều người chơi đã biết. Sự kiện chưa có thoại thì hiện mô tả cũ.
  - Bảng kết quả: kết quả và danh sách thay đổi vẫn như cũ, cố vấn thêm **một câu phản ứng theo kết quả thật**: được lợi / bị thiệt / được và mất / không gì thay đổi. Câu dùng chung cho mọi sự kiện. Kết quả dẫn vào trận thì không nói (báo cáo trận đã có thoại).
  - Cố vấn luôn gọi người chơi là "Chúa công", không bao giờ "bạn". Tên vương quốc mặc định ("Vương quốc của bạn") được nói thành "vương quốc ta".

## 26. Tỉ thí võ công (M16j, đã chốt)

Mini game cho tướng luyện võ, lấy kinh nghiệm. Người chơi điều khiển **tướng của ta**; đối thủ là **một võ nhân giang hồ ngẫu nhiên** (NPC), mỗi trận chọn lại. Chỉ là luyện công: không ai bị thương hay chết.

- **Đối thủ:** 5 kiểu, mỗi kiểu một sprite đi bộ riêng (màu áo cố định), chỉ gọi bằng danh xưng ngắn: Kiếm sĩ nón tre (kiếm), Võ sư cầm chùy (chùy), Lão võ sư (tay không), Nữ hiệp (kiếm), Thương Lãng Khách (thương). Từ M22b mỗi kiểu đánh một cách riêng (§48b).

- **Điều kiện:** tướng từ 3★, đang ở nhà (không đi thảo phạt), không bị thương, chưa đạt cấp tối đa, và đã qua **5 lượt** kể từ lần tỉ thí trước của chính tướng đó (lưu cùng ván). Nút "Tỉ thí" nằm dưới chân dung trong cửa sổ tướng; không đủ điều kiện thì nút bị khóa và ghi lý do.
- **Một trận:** tối đa **5 hiệp**, hai bên đều 100 máu. Mỗi hiệp:
  1. **Tấn công:** kim chạy qua lại trên thanh ngang; bấm **Space** hoặc **chuột trái**. Kim vào vùng giữa (chuẩn) gây 20 sát thương, vùng hai bên (khá) 12, ngoài ra trượt. Sát thương × (1 + 4% × Võ lực của tướng, tính cả trang bị).
  2. **Phòng thủ:** đối thủ ra đòn theo một hướng (mũi tên lên / trái / xuống / phải), một vòng tròn thu hẹp dần. Bấm đúng **W / A / S / D** (hoặc phím mũi tên) đúng lúc thì né hoặc đỡ được (luật mới ở §48b); bấm sai hướng, bấm quá sớm hoặc để vòng đóng thì trúng đòn.
- **Thắng / thua:** ai hết máu trước thì thua. Hết 5 hiệp mà chưa ai gục thì bên còn nhiều máu hơn thắng; bằng nhau thì tính tướng thua.
- **Độ khó theo sao của tướng** (3★ dễ → 6★ khó): kim chạy một lượt 1,4 / 1,15 / 0,95 / 0,8 giây; vùng chuẩn (đỏ) rộng ±5 / 4 / 3 / 2,5%, vùng khá (vàng) ±15 / 12 / 10 / 8%; vòng né kéo dài 1,2 / 1,05 / 0,9 / 0,8 giây, mỗi điểm Thống suất cho thêm 0,02 giây (tối đa +0,3). Thời gian né và đỡ: xem §48b.
- **Thưởng:** thắng nhận kinh nghiệm bằng **40%** số cần để lên cấp hiện tại, thua **15%** (làm tròn lên). Cố vấn nói một câu ở bảng kết quả.

## 27. Đấu trí lật thẻ với mưu sĩ (M16k, đã chốt)

Mini game cho mưu sĩ lấy kinh nghiệm, thay cho giải đố cờ tướng (quá khó). Người chơi là **Chúa công**, máy là **mưu sĩ**. Chỉ là đấu trí: không ai bị thương.

- **Điều kiện:** như tỉ thí: mưu sĩ từ 3★, đang ở nhà, không bị thương, chưa đạt cấp tối đa, đã qua **5 lượt** kể từ lần đấu trí trước của chính mưu sĩ đó (lưu cùng ván). Nút "Đấu trí" nằm dưới chân dung trong cửa sổ mưu sĩ, khóa kèm lý do khi chưa đủ điều kiện.
- **Bảng thẻ theo sao của mưu sĩ:** 3★ 4×4 (8 cặp), 4★ 5×4 (10 cặp), 5★ 6×5 (15 cặp), 6★ 6×6 (18 cặp). Thẻ úp, xáo ngẫu nhiên; mặt thẻ là icon có sẵn trong game (6 tài nguyên, 12 trang bị).
- **Luật:** Chúa công lật trước; mưu sĩ lật mỗi thẻ cách nhau 1 giây. Mỗi lượt lật 2 thẻ: trùng nhau thì giữ cặp và **được lật tiếp**; khác nhau thì úp lại và đến lượt bên kia. Lật hết thì bên nhiều cặp hơn thắng; bằng nhau tính Chúa công thua.
- **Máy nhớ thẻ theo sao:** mỗi thẻ được lật (bởi bất kỳ ai), mưu sĩ nhớ được với xác suất 30 / 40 / 50 / 60% (3★ → 6★). Đến lượt, mưu sĩ lật ngay cặp đã nhớ nếu có; không thì lật một thẻ chưa biết rồi tìm thẻ đôi trong trí nhớ.
- **Thưởng (cho mưu sĩ):** Chúa công thắng thì mưu sĩ nhận **40%** số kinh nghiệm cần để lên cấp hiện tại (học được nhiều), thua **15%** (làm tròn lên). Có nút "Bỏ cuộc" (tính là thua). Cố vấn nói một câu ở bảng kết quả.

## 28. Tướng / mưu sĩ xin tỉ thí, đấu trí (M16k-b, đã chốt)

Hai sự kiện ngẫu nhiên (nhóm "Trong vương quốc"), mỗi sự kiện là **tâm nguyện riêng** của một người:

- **"{tướng} xin tỉ thí võ công":** tướng mời được một cao thủ giang hồ về thành, xin được tỉ thí.
- **"{mưu sĩ} xin đấu trí":** mưu sĩ bày sẵn bộ thẻ, xin đấu trí lật thẻ với Chúa công.
- **Chỉ xảy ra khi có người làm được ngay:** từ 3★, đang ở nhà, không bị thương, chưa đạt cấp tối đa, đã hết thời gian nghỉ 5 lượt. Người xin được chọn ngẫu nhiên trong số đó. Nếu đến lúc hiện sự kiện mà người đó không còn đủ điều kiện (vừa bị thương, vừa đi thảo phạt...) thì sự kiện bị bỏ.
- **Tần suất:** trọng số như sự kiện thường; mỗi loại nghỉ 6 lượt sau khi xảy ra.
- **Cố vấn kể** rằng đây là yêu cầu riêng của tướng / mưu sĩ đó.
- **Đồng ý:** vào mini game ngay sau bảng sự kiện, kinh nghiệm nhận được **+50%** (thắng 60%, thua 22,5% số cần để lên cấp). Thời gian nghỉ 5 lượt bắt đầu như bình thường.
- **Để lúc khác:** không mất gì; người đó vẫn bấm nút tỉ thí / đấu trí được như thường.

## 29. Hướng dẫn chơi lần đầu (M18a, đã chốt)

- **Luôn bật ở mọi ván mới** (sau chơi thử: bỏ ô chọn ở màn Ván mới): người chơi đã quen thì bấm "Bỏ qua hướng dẫn" (bấm hai lần) ngay bước đầu. Bảng chào "Khởi nghiệp" được thay bằng bước đầu của hướng dẫn. Lớp phủ tự giải phóng cùng CanvasLayer của nó khi hướng dẫn kết thúc.
- **Từng bước, phải làm:** cố vấn đã chọn nói một câu (thoại riêng cho Linh Nhi / Tử Uyên trong `data/counsel/tutorial.json`), một khung vàng nhấp nháy và mũi tên chỉ vào đúng chỗ. Bước cần hành động chỉ qua khi người chơi làm xong; bước chỉ để đọc có nút **Tiếp**. Các nút khác vẫn dùng được, không bị khóa. **Bỏ qua hướng dẫn** (bấm 2 lần) lúc nào cũng được.
- *(M23d: còn 6 bước, ô chọn ở màn Ván mới trở lại, xem §49d.)* **19 bước lúc đầu:** chào và mục tiêu thống nhất · chọn mảnh đất · đặt mảnh · mở bảng xây dựng · xây nông trại trên ô Ruộng · kết thúc lượt · thanh tài nguyên · tuyển thêm một đơn vị · mở Thành chính · tab Chiêu hiền (tự qua nếu thành đang nâng cấp) · tab Tướng sĩ (chỉ số, trang bị, xưởng rèn, đột phá) · tỉ thí / đấu trí · mở Ngoại giao · chọn một gia tộc · chiến tranh, sáp nhập, cấp thành cần gia tộc thống nhất · cột Thông báo · nổi loạn và thảo phạt · đặc vụ, chợ đen, sự kiện · lời chúc (nút Hoàn tất).
- Bước "đếm" (nông trại, lượt, đơn vị) tính từ lúc bước bắt đầu, nên việc làm trước đó không làm bước tự qua.
- Hộp cố vấn ở góc dưới trái (trên cột Thông báo); nếu che chỗ đang chỉ thì chuyển xuống giữa hoặc lên dưới thanh trên cùng. Ẩn khi đang mở trận đánh, báo cáo, sự kiện, chợ đen…; vẫn hiện trong bảng xây dựng, tuyển lính, cửa sổ công trình, tướng sĩ và bản đồ thế giới.
- Tiến độ lưu theo ván (bản lưu cũ: không có hướng dẫn).

## 30. Thành tựu (M18b, đã chốt)

- **46 thành tựu** (44 sau khi bỏ đặc vụ ở M18f-a) trong `data/achievements/achievements.json`, chia 6 nhóm: Kinh tế, Quân sự, Ngoại giao, Tướng sĩ, Phiêu lưu (thảo phạt, tỉ thí, đấu trí, chợ đen, sự kiện), Chinh phục (hướng dẫn, chiến thắng theo độ khó, thắng trước lượt 150). 5 thành tựu **ẩn** (mất thành, tổng tướng tử trận, đặc vụ bị bắt, lính đào ngũ, thắng đấu tay đôi): hiện "Thành tựu ẩn" và huy chương dấu hỏi cho tới khi đạt.
- **Giữ qua mọi ván**, lưu ở file riêng `user://achievements.cfg` (không theo save, không theo cài đặt): ngày đạt và tiến độ cao nhất từng đạt của thành tựu chưa mở (thanh tiến độ).
- **Điều kiện** đọc từ ván đang chơi (lượt, cấp thành, số ô, công trình, đơn vị, đồng minh, gia tộc sáp nhập, tướng sĩ...) và từ các bộ đếm mới trong ván (`stats`: đồ đã rèn, lần thảo phạt trọn, tỉ thí / đấu trí thắng, mua ở chợ đen, sự kiện đã giải quyết, hướng dẫn hoàn tất, tổng tướng tử trận, đặc vụ bị bắt, lần đào ngũ, đấu tay đôi thắng). Bản lưu cũ bắt đầu các bộ đếm này từ 0. Kiểm tra mỗi khi trạng thái ván đổi; xem thử (preview) không ghi thành tựu.
- **Thông báo** "Đạt thành tựu!" trượt vào góc trên phải màn hình vương quốc (huy chương, tên, phần thưởng), 4 giây, nhiều cái thì lần lượt.
- **Xem ở menu chính** (nút "Thành tựu" cạnh "Cài đặt"): số đã đạt / tổng và %, rồi một danh sách duy nhất từ dễ tới khó, thành tựu ẩn ở cuối (chỉ một thanh cuộn của cửa sổ), mỗi dòng có huy chương (xám khi chưa đạt), mô tả, tiến độ, phần thưởng, ngày đạt.
- **Phần thưởng chỉ để trang trí** (không ảnh hưởng cân bằng), chọn ở màn Ván mới:
  - 6 **màu quân** mới (Đất son, Huyết dụ, Vàng kim, Ngọc lam, Tím than, Bạch kim): hiện mờ khi chưa mở, rê chuột xem cần thành tựu nào.
  - 8 **danh hiệu** (Trường Thọ, Chiến Thần, Minh Chủ, Khai Quốc, Minh Quân, Bá Chủ Thiên Hạ, Võ Thánh...): hiện sau tên chúa công (màn Ván mới, cửa sổ Thành chính).
  - 3 **khung chân dung** chúa công (Ngọc bích, Son đỏ, Bạch ngân), thay khung vàng mặc định.
  - Danh hiệu và khung chọn trong cửa sổ Chúa công (← / →); lưu theo ván cùng chúa công.
- Thống kê cuối ván: xem §41 (M18h).

## 31. Chơi lại đa dạng: xuất thân chúa công, xáo gia tộc (M18d, đã chốt)

### Xuất thân chúa công
- Xuất thân đi theo trang phục của kiểu chân dung (không chọn riêng):
  - long bào (Thiên tử, Nữ hoàng) → **Thiên tử**;
  - giáp trụ (Bá vương, Nữ tướng quân) → **Võ tướng**;
  - Nho phục (Mưu chủ, Nữ mưu chủ) → **Mưu sĩ**.
- Lợi thế nhỏ (số liệu trong `RulerOrigin`, chỉnh dễ):

| Xuất thân | Lợi thế |
|---|---|
| Thiên tử | Tướng sĩ (tướng, mưu sĩ) nhận kinh nghiệm +10%; cơ hội ngoại giao +10% (thỏa thuận, gia hạn, liên minh, bất tương xâm, nghị hòa, đòi cống nạp); giá trao đổi với gia tộc tốt hơn 10%; tài nguyên khởi đầu +50% |
| Võ tướng | Có sẵn 1 tướng 3★; đơn vị lính nhận kinh nghiệm +10% từ mọi nguồn (huấn luyện, trận đánh, thảo phạt); tuyển lính rẻ hơn 10% |
| Mưu sĩ | Có sẵn 1 mưu sĩ 3★; sản lượng công trình sản xuất +10%; lương thực nuôi quân (lính + tướng) −10% |

- Hiện ở cửa sổ Chúa công (đổi kiểu thì thấy ngay), dòng chúa công ở màn Ván mới và ở cửa sổ Thành chính.
- Áp dụng cho cả ván cũ (theo kiểu chân dung đã lưu); tướng / mưu sĩ và tài nguyên khởi đầu chỉ có ở ván mới.
- Nguồn thu có thêm dòng "Xuất thân Mưu sĩ (thêm sản lượng)" và "Xuất thân Mưu sĩ (giảm lương thực nuôi quân)".

### Xáo trộn gia tộc mỗi ván
- Ván mới nào cũng xáo (không có ô tắt); vào ván mới thấy bản đồ, không xem trước.
- **Vị trí:** 24 gia tộc đổi ô trên lưới 5×5. Mỗi ô giữ sức mạnh và loại lính của nó (ô gần nhà yếu, ô xa mạnh), gia tộc đứng ở ô nào nhận sức mạnh của ô đó, dao động ±20% (làm tròn 5).
- **Tính cách:** xáo lại, giữ đúng số lượng mỗi loại (5 Ôn hòa, 9 Hiếu chiến, 5 Thương nhân, 5 Cô lập); ít nhất một trong hai gia tộc giáp nhà là Ôn hòa. Quan hệ ban đầu / gốc theo tính cách: Ôn hòa 20 / 25, Hiếu chiến −10 / −15, Thương nhân 10 / 15, Cô lập −5 / 0.
- **Hàng dư / thiếu:** mỗi gia tộc 1 thứ dư, 1 thứ thiếu khác nhau, chọn ngẫu nhiên trong 6 loại hàng.
- **Bạn bè:** ghép lại các cặp trong số gia tộc giáp nhau (cùng số cặp như dữ liệu gốc, mỗi gia tộc tối đa 2 bạn), không ghép gia tộc Cô lập.
- Bố cục được lưu trong ván (`clan_layout`); ván cũ không có bố cục thì giữ bản đồ cố định.
- Đổi tên ba gia tộc có hướng: Lang Tộc Phương Bắc → **Lang Tộc Bạch Nha**, Điền Trang Nam Lâm → **Điền Trang Thanh Lâm**, Thương Hội Đông Hải → **Thương Hội Kim Hải**. Mã gia tộc giữ nguyên.
- 24 mô tả chỉ còn tả vùng đất và con người: không nói hướng, tính cách hay hàng dư / thiếu (bảng gia tộc đã có dòng riêng cho chúng).

## 32. Bản đồ gia tộc 6×6 (M18e, đã chốt)

- Bản đồ chiến dịch luôn là lưới **6×6**: 35 gia tộc (24 cũ + 11 mới), thay cho 5×5.
- 11 gia tộc mới: Bạch Hạc Sơn Trang, Kim Sa Bộ Lạc, Tử Trúc Am, Thiết Kỵ Doanh, Vân Vụ Cốc, Xích Viêm Trại, Lưu Ly Thành, Bích Hồ Đảo, Phong Hỏa Đài, Thanh Y Môn, Mặc Thủy Trấn. Tính cách cả bản đồ: 7 Ôn hòa, 13 Hiếu chiến, 8 Thương nhân, 7 Cô lập.
- **Thành của ta** đặt ngẫu nhiên trên một ô ở rìa bản đồ mỗi ván (20 ô rìa), không còn luôn ở góc. Gia tộc giáp nhà: 2 (ở góc) hoặc 3.
- Sức mạnh mỗi ô theo khoảng cách tới nhà (±20%, làm tròn 5): 1 bước 45, 2: 65, 3: 95, 4: 140, 5: 180, 6: 240, 7: 300, 8: 380, 9: 430, 10: 480 lính. Loại lính: 1–2 bước lính nông dân, 3–4 tinh binh, 5–6 cấm quân, 7+ cấm quân hạng nặng (kỵ binh nặng, pháo nặng).
- Ít nhất một gia tộc giáp nhà là Ôn hòa (như M18d).
- **Đất vương quốc** nở 2 hàng mỗi 2 lần thôn tính, xoay vòng trên → phải → dưới → trái, tối đa 12 lần: 12×12 → **24×24** sau 24 lần thôn tính; 11 gia tộc cuối không nở thêm.
- **Cấp thành** 2–6 cần thống nhất 1 / 4 / 8 / 14 / 21 gia tộc.
- Thắng ván vẫn là thôn tính hoặc liên minh hết mọi gia tộc (35).
- Bản lưu lên phiên bản 5; bản lưu cũ (bản đồ 5×5) không tải được nữa, phải bắt đầu ván mới.

## 33. Phân Chia Thiên Hạ: chiến tranh giữa các quốc gia (M18f, khung đã chốt)

Chi tiết từng phần bàn khi bắt đầu phần đó; dưới đây là khung đã chốt.

- **Mở màn:** sau khi thống nhất 35 gia tộc, màn chiến thắng có thêm lựa chọn "Chinh phạt thiên hạ". Dừng ở đó vẫn là chiến thắng như cũ. Khi chọn, mọi gia tộc đồng minh xin quy phục (thành thôn tính), rồi hiện **bảng thông báo lớn "Phân Chia Thiên Hạ"** mở giai đoạn mới.
- **Bản đồ thiên hạ:** ta và **5 quốc gia**, mỗi bên **5 trấn** (1 kinh đô), tổng **30 trấn**, nối với nhau bằng đường. 5 trấn của ta hình thành từ đất 35 gia tộc; kinh đô của ta là bàn cờ vương quốc (24×24, vẫn chơi như cũ). Trấn của ta không nổi loạn.
- **Trấn chiếm được** không có bàn cờ riêng: mỗi trấn tăng kinh tế, tốc độ bổ sung quân và số đội quân tối đa.
- ~~**Thái thú**~~ (bỏ ở M18g, xem §34a): trấn chiếm được nộp đủ sản lượng không cần người trấn giữ.
- **Nổi loạn:** trấn chiếm được hay nổi loạn cho tới khi quốc gia cũ của nó bị diệt. Dẹp loạn giống thảo phạt đạo tặc nhưng do một đạo quân (tối đa 20 đơn vị) đi; quân phản loạn mạnh hơn đạo tặc nhiều.
- **Chư hầu:** chiếm kinh đô một nước thì nước đó bị diệt, các trấn của nó về tay ta và nó thành chư hầu: buff mạnh hơn, có quân riêng giúp ta như đồng minh, trấn của nó thôi nổi loạn.
- **Thắng:** chiếm kinh đô của cả 5 nước; chúa công lên ngôi Hoàng đế.
- **Đạo quân:** mỗi đạo cần đúng 1 tướng, tối đa 20 đơn vị; đơn vị không thuộc đạo nào ở lại giữ kinh đô. Sau khi thống nhất gia tộc, số tướng tối đa tăng từ 3 lên 9 (nay 7 lên 12, §44, §52a).
- **Di chuyển:** đạo quân đứng ở một trấn, mỗi lượt đi sang một trấn kề theo đường; tiến vào trấn địch là một trận công thành (dùng hệ thống trận đánh hiện tại). Đạo quân địch cũng di chuyển và ta nhìn thấy được.
- **Chia phần:** M18f-a bản đồ thiên hạ, trấn, đạo quân, công thành; M18f-b các nước AI tấn công, ngoại giao giữa các nước; M18f-c chiến thắng Hoàng đế, cân bằng, hướng dẫn chơi.

### 33a. M18f-a (đã chốt)

- **Bản đồ:** một bản đồ vẽ sẵn 30 trấn và đường đi cân đối; ta luôn ở một góc, mỗi ván xáo nước nào nằm ở đâu.
- **Quân giữ trấn:** mỗi nước có độ mạnh riêng (nước gần ta yếu, xa mạnh), kinh đô mạnh gấp đôi trấn thường. Quân thủ bị đánh hao sẽ hồi dần mỗi lượt nếu ta chưa chiếm được.
- **Công thành:** vẫn hệ thống trận hiện tại, quân thủ trấn được cộng phòng thủ và sĩ khí (tường thành), kinh đô cộng nhiều hơn.
- **Bổ sung quân:** đội hao quân tự hồi mỗi lượt khi đạo quân đứng trên trấn của ta (kinh đô nhanh hơn, càng nhiều trấn càng nhanh); đứng ở trấn địch hoặc đang hành quân thì không hồi.
- **Thái thú và buff trấn** làm ngay trong M18f-a; nổi loạn và chư hầu để M18f-b.
- **Nước địch phản công đơn giản:** chưa có đạo quân đi lại tự do, nhưng nước bị mất trấn thỉnh thoảng điều quân từ các trấn lân cận của nó đánh chiếm lại trấn đó.
- **Bàn cờ vương quốc:** sự kiện như cũ, cướp phá đầu lượt đôi khi vẫn có; thảo phạt đạo tặc tắt, về sau thay bằng trấn nổi loạn.
- **5 nước:** tên nước, tên trấn, màu cờ và loại lính đặc trưng do Claude đề xuất, người chơi duyệt.
  - Xích Viêm Quốc (đỏ, bộ binh nặng), Bắc Mạc (xám, kỵ binh), Thương Lan Quốc (lam, cung nỏ), Hoàng Thổ Quốc (vàng, hỏa khí), Tử Vân Quốc (tím, võ tăng + trường thương). Màu nước nào trùng màu cờ của ta thì đổi sang màu phụ.

### 33b. M18f-a: số liệu đã làm

- **Bố cục:** 6 vùng xếp 3×2, vùng của ta ở góc trên trái; mỗi vùng 5 trấn. Từ M18g trấn đặt tay, vùng có hình dạng riêng, đường chỉ nối các trấn gần nhau (mỗi chặng dài gần bằng nhau, trấn xa phải đi nhiều lượt); kinh đô chỉ nối các trấn trong vùng của nó. Khoảng cách tới ta 1 / 2 / 3 vùng = láng giềng / xa hơn / tận cùng.
- **Quân giữ trấn:** 220 / 320 / 440 lính theo khoảng cách, kinh đô ×2, nhân hệ số độ khó; hồi 10% tối đa mỗi lượt. Lính là 50% loại lính gia tộc cùng tầng, 50% lính đặc trưng của nước.
- **Tường thành:** quân thủ +15% phòng thủ, +2 sĩ khí (kinh đô +30%, +4).
- **Đạo quân:** lập và điều chỉnh ở kinh đô của ta; 1 tướng, tối đa 20 đơn vị; mỗi lượt đi 1 chặng; giải tán ở kinh đô hoặc tự tan khi hết quân / mất tướng.
- **Bổ sung:** (M18f-b1b, §35b) đứng ở trấn của ta: một nửa tỉ lệ hồi quân ở nhà, tối đa 15% quân số mỗi đơn vị mỗi lượt; ở kinh đô ta hoặc kinh đô địch đã chiếm: đúng tỉ lệ ở nhà, tối đa 30%; mỗi trấn chiếm được +1% bổ sung quân của vương quốc.
- **Trấn chiếm được:** +1 chỗ đơn vị (kinh đô địch +2), nộp 15 lương / 10 gỗ / 10 đá / 3 khoáng / 3 gỗ cứng / 3 ngựa mỗi lượt (kinh đô ×2). Lúc chiếm cướp được 120 lương / gỗ / đá và 40 mỗi loại hiếm (kinh đô ×3).
- **Dân binh:** trấn chiếm được có 40 dân binh giữ khi bị phản công hoặc nổi loạn.
- **Phản công:** mỗi lượt, mỗi trấn ta chiếm (đã giữ ≥ 2 lượt) kề trấn của nước cũ có 25% bị đánh; quân đánh là 50% quân giữ của các trấn kề (ít nhất 40). Thua thì mất trấn, đạo quân đứng đó rút về trấn gần nhất của ta.
- **Chiếm kinh đô:** nước đó bị diệt, các trấn còn lại về tay ta (chư hầu để M18f-b).
- **Bàn cờ vương quốc:** khi đã vào giai đoạn thiên hạ thì không còn nổi loạn đạo tặc; tướng tối đa 9.

### 33c. Cân bằng cuối game (M18f-a, đã chốt)

- **Doanh trại huấn luyện theo cấp:** mỗi doanh trại đã xây xong cộng thêm **+1 kinh nghiệm/lượt cho mỗi cấp trên 1** (cộng dồn mọi doanh trại; 6 doanh trại cấp 6: 10 + 30 = 40/lượt). Có một doanh trại **cấp 6** thì huấn luyện được tới **Tinh nhuệ**, phần sau Cựu binh nhận một nửa.
- **Chỗ quân ở giai đoạn Thiên hạ:** **mọi trấn của ta +5 đơn vị tối đa**, kể cả 5 trấn nhà (vừa vào giai đoạn là +25), trấn chiếm thêm cũng +5.
- **Chỉ huy quân giữ nhà:** tổng tướng đi vắng (đạo quân, thảo phạt) hoặc bị thương thì tướng sẵn sàng có nhiều sao nhất ở nhà tạm chỉ huy trận cướp phá / xâm lược / tấn công; tổng tướng về thì trả lại. Sự kiện nhắc "tổng tướng" (đấu tướng, tổng tướng tử trận…) vẫn chỉ nói về tổng tướng thật.
- **Bỏ đặc vụ và Sở cảnh sát:** phức tạp mà ít tác dụng. Save cũ: Sở cảnh sát bị dỡ và hoàn đủ tài nguyên đã xây / nâng cấp, đặc vụ biến mất. Bỏ sự kiện "Cơ hội ám sát" và "Đặc vụ báo tin khẩn", 2 thành tựu đặc vụ, nút "Cử đặc vụ"; "Nhóm người khả nghi" giữ lại với 50% điều tra thành công.
- **Phím thử nghiệm:** Ctrl + Shift + M nạp mọi tài nguyên lên 999999 (để thử cuối game).

## 34. Tiện ích chơi (QoL, M18g, đã chốt)

- **Bảng xác nhận:** việc tốn tài nguyên hoặc khó đảo ngược mở một cửa sổ nhỏ trên nền tối (`ConfirmWindow`): câu hỏi, chi phí / thứ nhận được / số lượt bằng icon (`RequirementView`), "Hủy (Esc)" và nút làm (Enter). Áp dụng cho: nâng cấp thành và công trình (kèm icon lính mở tuyển ở cấp mới, như Shogun 2), hủy nâng cấp, phá dỡ, xây công trình bằng chuột (chế độ chạm đã có thanh Đặt / Hủy), chiêu mộ tướng / mưu sĩ, làm mới ứng viên, rèn đồ, phá đồ, đột phá, sa thải, giải tán đơn vị và đạo quân. Di chuyển công trình miễn phí nên không hỏi.
- **Lệnh hành quân:** bấm trấn kề trên bản đồ Thiên hạ chỉ ra lệnh, đạo quân chưa đi. Cờ đạo quân đổi viền theo màu lệnh, một đường gạch đứt chạy và nhấp nháy tới đích (xanh: hành quân, đỏ: công thành, vàng: về kinh đô). Hủy lệnh được tới lúc bấm Kết thúc lượt. Hành quân và "về kinh đô" (mỗi lượt một chặng, chỉ qua trấn của ta) diễn ra khi hết lượt; công thành diễn ra ở **đầu lượt sau**, sau trận cướp / thảo phạt / phản công của lượt đó. Nhiều đạo cùng được lệnh tới một trấn thì cùng tới lượt sau (M18g).
- **Danh sách đạo quân:** khung bên phải liệt kê mọi đạo quân (tướng, số lính, lệnh hoặc "chờ lệnh"); "Đạo kế tiếp (Tab)" chọn đạo quân chưa có lệnh tiếp theo.
- **Cờ đạo quân:** mỗi đạo một màu cờ riêng có số (9 màu, đạo mới lấy màu đầu tiên còn trống, lưu trong save). Trên bản đồ các cờ đứng trên một bảng sáng cạnh trấn (đạo đang chọn sáng nhấp nháy, đạo có lệnh viền màu lệnh); cùng cờ đó ở đầu dòng danh sách đạo quân và ở nhóm đạo quân trong tab Quân đội. Ra lệnh xong (hành quân, công thành, đánh chặn, về kinh đô) đạo quân tự bỏ chọn, lần bấm tiếp theo chọn thứ khác.
- **Làm đẹp phần nhìn (cùng đợt):** tên trấn vẽ sau cùng nên cờ không che tên; quân thủ trấn địch là một ô tròn màu chủ trấn, chữ kem (dễ đọc trên mọi nền); danh sách "Các nước" có ô màu của nước ở đầu dòng, chữ kem; tab Quân đội ghi nhóm đạo quân hai dòng (tên tướng + sao; trấn · số đơn vị · lính) nên không bị cắt; thanh tài nguyên tô (+N) xanh, (−N) đỏ; quanh bàn cờ vương quốc vẽ đất hoang / rừng / đồi mờ dần (chỉ là hình); cột thông báo tự thu gọn khi lượt không có tin (» vẫn mở xem được, luôn mở khi đang hướng dẫn).
- **So sánh lực lượng:** trước khi công thành và khi tấn công gia tộc, một thanh so số lính hai bên (tường thành cộng thêm cho địch) và nhận định Dễ thắng / Cân sức / Khó (`ForceCompare`: ta ÷ địch hiệu dụng ≥ 1.4 dễ, ≥ 0.85 cân sức). Chỉ đếm lính, không tính binh chủng, tướng, mưu kế.
- **Tuyển nhiều đơn vị:** cửa sổ Tuyển lính có thêm "Tuyển ×2" / "Tuyển ×5", chỉ bật khi đủ tiền và chỗ cho tất cả.
- **Nhắc việc trước khi hết lượt:** "Kết thúc lượt" liệt kê việc còn dở (mảnh đất chưa đặt, đội thợ rảnh, tướng sĩ còn điểm, còn chỗ và đủ tiền tuyển lính, đạo quân chờ lệnh), mỗi dòng có "Xem" để tới nơi xử lý; "Vẫn kết thúc (Enter)" / "Quay lại (Esc)"; một dòng gợi ý tắt nhắc việc trong Cài đặt. Không nhắc khi đang hướng dẫn.
- **Bấm thông báo để nhảy tới:** bấm tiêu đề một mục ở cột thông báo mở nơi liên quan (công trình đang xây / vừa xong, xưởng rèn, bản đồ ngoại giao, thảo phạt, Chiêu hiền, tab quân đội / tướng sĩ).
- **Nhớ tốc độ trận đánh:** tốc độ x1 / x2 / x4 chọn lần cuối được giữ cho trận đánh và màn thảo phạt sau (cả khi mở lại game).

### 34a. Thiên hạ gọn hơn (M18g phần 2, đã chốt)

- **Bảng bên phải bản đồ Thiên hạ:** rộng cố định (bản đồ không co giãn khi chọn / bỏ chọn). Trên: danh sách đạo quân (chân dung tướng, số lính, lệnh), "Đạo kế tiếp (Tab)", "Bỏ chọn". Dưới là **một** thẻ: đạo quân đang chọn (chân dung, sao, Võ / Thống, icon từng loại lính ×số đội, lệnh, "Xem chi tiết đạo quân", Hủy lệnh, Về kinh đô; ở kinh đô thêm Điều chỉnh / Giải tán), hoặc trấn đích vừa bấm (so sánh lực lượng, ra lệnh), hoặc trấn đang chọn (chủ, quân thủ, sản lượng, nguy cơ nổi loạn).
- **Chi tiết đạo quân:** cửa sổ liệt kê từng đơn vị: icon, cấp, thanh lính / quân số chuẩn, +N mỗi lượt và còn mấy lượt thì đầy.
- **Đánh chung một trấn:** mọi đạo được lệnh công thành cùng một trấn đánh **một trận chung** ở đầu lượt sau, tướng nhiều sao nhất (rồi đạo đông lính nhất) chỉ huy, mọi đơn vị cùng ra trận. Thắng thì tất cả vào trấn. Thanh so sánh cộng mọi đạo đã nhận lệnh đánh trấn đó; nút "Cả N đạo ở đây cùng đánh / cùng đi" ra lệnh cho mọi đạo rảnh đứng cùng chỗ.
- **Bổ sung quân:** mọi đạo đứng ở trấn của ta (có lệnh hay không) hồi theo % quân số (§35b).
- **Bỏ thái thú.** Trấn chiếm được nộp đủ sản lượng, dân binh 40. Save cũ: người đang làm thái thú được về.
- **Nổi loạn:** trấn chiếm được (sau 2 lượt) mỗi lượt có thể nổi loạn: **20%** nếu nước cũ còn và không có quân, **12%** nếu có đạo quân trấn giữ, **2%** nếu nước cũ đã bị diệt. Không có quân: mất trấn ngay, về tay nước cũ (hoặc "Quân nổi loạn" nếu nước đó đã diệt) với ít quân giữ (40% quân giữ thường, ít nhất 40). Có quân: đầu lượt sau đánh một trận với quân nổi loạn (nông dân + lính gia tộc yếu), thua thì mất trấn và lui quân như khi bị phản công. Trấn mất đều chiếm lại được. Bản đồ ghi "Loạn N%" dưới trấn chiếm được.
- **Bản đồ vẽ lại:** trấn đặt tay, đường theo khoảng cách (xem §33b); lãnh thổ mỗi bên tô theo trấn gần nhất, có viền đậm ở biên giới, nhạt dần ra ngoài (thay các vòng tròn hình dấu +).

## 35. Các nước AI ra quân (M18f-b1, đã chốt)

Chia M18f-b thành b1 (đạo quân AI, các nước đánh nhau) và b2 (chư hầu giữ trấn, ngoại giao đầy đủ với các nước, liên minh theo độ khó). Code không giả định đúng 5 nước để sau này thêm nước (tới khoảng 10).

- **Quân giữ trấn giảm một nửa:** 110 / 160 / 220 lính theo khoảng cách (kinh đô ×2, nhân hệ số độ khó). Sức chống cự chủ yếu đến từ đạo quân đứng trong trấn. Save cũ được giảm theo khi tải.
- **Ngân khố mỗi nước:** mỗi lượt thu 1 điểm mỗi trấn (kinh đô 3), nhân theo độ khó (Dễ ×0.5, Bình thường ×0.75, Khó ×1, Huyền thoại ×1.2; trước M22a là 0.7 / 1 / 1.3 / 1.6). Đủ 10 điểm thì lập một đạo quân ở kinh đô (ngân khố giữ tối đa 20), tối đa 1 + (số trấn đang giữ / 4) đạo, **không quá 4 đạo** (trước là / 3, không giới hạn: Khó / Huyền thoại quân quá đông gây lag). Mất trấn thì nghèo đi.
- **Đạo quân địch:** một tướng sinh ngẫu nhiên có chân dung (2 / 3 / 4 sao theo khoảng cách, Huyền thoại +1) và 200 / 280 / 380 lính (nhân hệ số độ khó), lính theo kiểu của nước đó. Đứng ở trấn của nước mình thì hồi 10% quân mỗi lượt.
- **AI ra lệnh (cuối lượt):** đạo quân không có lệnh chọn trấn kề không phải của nước mình mà nó đủ sức: sức các đạo cùng đứng đó ≥ 1.5 × sức thủ nếu là trấn ta, ≥ 2 × nếu là trấn nước khác (các nước dè chừng nhau). Sức thủ = (quân giữ + các đạo quân trong trấn, hoặc với trấn ta: các đạo quân ta + dân binh) × tường thành. Dân binh: trấn chiếm được 40, trấn đất nhà (các gia tộc đã thống nhất) 300. Trấn của ta được ưu tiên theo độ khó (Dễ ×0.5, Bình thường ×1, Khó / Huyền thoại ×2). Kinh đô của ta (bàn cờ vương quốc) không bị nhắm ở b1. Không có mục tiêu thì đạo quân thiếu quân ở lại hồi sức, còn lại đi một chặng về phía biên giới.
- **Báo trước một lượt:** lệnh đánh hiện bằng đường gạch đỏ từ đạo quân địch tới trấn bị nhắm. Lượt sau lệnh mới thực hiện, nên ta có một lượt để đưa quân tới giữ hoặc đánh chặn.
- **Địch đánh trấn ta:** trận giữ thành ở đầu lượt: mọi đạo quân ta trong trấn + dân binh, có tường thành. Thắng: đạo quân địch rút về với số lính còn lại (hết lính thì tan). Thua: trấn về tay nước đánh, đạo quân địch vào trấn, quân ta lui về trấn gần nhất. Thay cho "phản công" ngẫu nhiên của M18f-a.
- **Ta công trấn có đạo quân địch:** phải đánh cả quân giữ trấn lẫn mọi đạo quân trong đó cùng lúc (tướng mạnh nhất chỉ huy). Nên hợp nhiều đạo của ta để đánh. Thắng thì mọi đạo quân địch ở đó tan.
- **Đánh chặn:** đạo quân địch đã báo lệnh đánh đang đứng ở trấn kề đạo quân ta: bấm trấn đó, chọn "Đánh chặn". Đầu lượt sau đánh riêng đạo quân đó ngoài đồng (không tường thành, không quân giữ trấn); thắng thì nó tan và lệnh đánh của nó bị hủy. Đạo quân ta vẫn đứng chỗ cũ.
- **Các nước đánh nhau:** trận giữa hai nước AI tự tính ngầm bằng hệ trận đánh, chỉ báo kết quả ("Xích Viêm Quốc chiếm trấn X của Bắc Mạc"). Chiếm kinh đô thì nước kia bị diệt, các trấn còn lại về tay nước thắng, đạo quân của nước bị diệt tan.
- **Thứ tự đầu lượt:** cướp phá / thảo phạt → nổi loạn → các trận ta công thành / đánh chặn → các trận địch đánh trấn ta → báo cáo, sự kiện.

## 35b. Bố cục quân đội và hồi quân theo % (M18f-b1b, đã chốt)

- **Hồi quân đạo quân ngoài Thiên hạ:** theo tỉ lệ hồi quân ở nhà (5% + doanh trại + 1%/trấn chiếm). Ở trấn ta: **½ tỉ lệ đó, tối đa 15%**; ở kinh đô (ta hoặc đã chiếm): **đúng tỉ lệ đó, tối đa 30%**, làm tròn lên theo quân số đơn vị. Không có doanh trại thì không hồi. Số liệu đã xem: mới vào Thiên hạ (4 doanh trại cấp 4) ở nhà ~13% → trấn 7%, kinh đô 13%; giữa giai đoạn ~25% → 13% / 25%; cuối giai đoạn ~49% → 15% / 30% (chạm trần). Quân địch hồi 10%.
- **Tab Quân đội:** các nhóm gập / mở: "Ở nhà", mỗi đạo quân (tướng, sao, trấn đang đứng), "Đang thảo phạt"; mỗi nhóm ghi số đơn vị và lính / tối đa. Trong nhóm, đơn vị gộp theo loại lính: icon, tên (màu bậc), ×số đơn vị, lính / tối đa, thanh quân số; bấm để xổ từng đơn vị (cấp, XP, Giải tán khi ở nhà). Mặc định chỉ mở "Ở nhà"; trạng thái gập được nhớ trong lúc chơi.
- **Cửa sổ Lập / Điều chỉnh đạo quân:** thẻ tướng có chân dung, sao, Võ / Thống, huy hiệu "♛ Tổng tướng", lý do không đi được; dòng cho biết ai chỉ huy quân giữ nhà khi tướng được chọn rời đi. Đơn vị: tab "Tất cả", mỗi loại lính đang có ở nhà, "Đã chọn" (kèm số lượng); lưới ô (icon, tên, lính / tối đa, dấu cấp), bấm ô để chọn (viền vàng + ✓); "Chọn hết / Bỏ hết mục này"; dải icon các đơn vị đã chọn và tổng lính.

## 36. Chư hầu và bình định (M18f-b2a, đã chốt)

M18f-b2 chia thành b2a (chư hầu, phần này) và phần ngoại giao / liên minh theo độ khó làm sau.

- **Nổi loạn sau khi diệt nước:** trấn của nước đã bị diệt (kinh đô cũ đã mất) vẫn nổi loạn 2% mỗi lượt cho tới khi ta lập chư hầu cho vùng đó. Từ lượt sau khi phong vương, giảm 0,2% mỗi lượt trong 5 lượt (1,8 → 1,6 → 1,4 → 1,2 → 1%), rồi trừ thêm 0,05% mỗi điểm Thống suất gốc của vua (không âm).
- **Phong vương:** bấm kinh đô cũ (đang là của ta) của nước đã bị diệt, "Phong vương lập chư hầu", chọn một tướng ở nhà, sẵn sàng, không phải Tổng tướng. Có bảng xem trước (quân giữ trấn, mức nổi loạn cuối, cống nạp, sao tướng chư hầu) và hỏi xác nhận lần nữa. Tướng rời khỏi ta vĩnh viễn; trang bị được thu về kho (có thể vượt giới hạn kho). Mỗi vùng một vua. Các trấn vẫn là của ta (tài nguyên, chỗ quân, dân binh giữ nguyên).
- **Chỉ số vua:** chỉ tính chỉ số gốc (trang bị đã thu về). Chỉ số gốc tối đa 10, mỗi lần đột phá +2: tướng 6★ tối đa 16 → quân giữ tối đa 120 / trấn, nổi loạn giảm thêm tối đa 0,8%.
- **Quân chư hầu giữ thành:** mỗi trấn ta giữ trong vùng có thêm 40 + 5 × Võ lực của vua cùng giữ thành (hồi đầy mỗi lượt), cộng vào sức thủ mà AI tính khi chọn mục tiêu.
- **Đạo quân chư hầu:** ngân khố cố định như AI độ khó Trung bình (1 điểm / trấn ta giữ trong vùng, kinh đô 3, ×1); 10 điểm lập một đạo, tối đa 1 + số trấn / 4, không quá 4 đạo. Mỗi đạo 280 lính, tướng sinh ngẫu nhiên kém vua 1 sao; đạo đầu lập ngay khi phong vương. Đứng ở trấn ta thì hồi 10% mỗi lượt. Cờ đạo quân mang màu nước cũ.
- **Hành động (cuối lượt, trước các nước AI):** đánh chặn đạo quân địch đã báo lệnh đánh một trấn trong vùng khi các đạo chư hầu đứng kề nó mạnh ≥ 1,2 lần; đánh các trấn không phải của ta giáp ranh khi mạnh ≥ 2 lần sức thủ (báo trước một lượt bằng đường vàng); không có mục tiêu thì đi một chặng trong vùng về phía biên giới. Trấn chư hầu chiếm được về tay ta (chiếm kinh đô thì nước đó bị diệt). Các nước AI không nhắm đạo quân chư hầu, ta không đánh chặn được chúng.
- **Giữ trấn:** khi địch đánh một trấn trong vùng, quân chư hầu giữ thành và các đạo chư hầu trong trấn cùng ta giữ thành. Thắng thì đạo chư hầu mất phần thương vong theo tỉ lệ quân; thua thì các đạo đó tan.
- **Cống nạp mỗi lượt** (vào thu nhập vương quốc, dòng "Cống nạp của chư hầu"): 5 × sao vua mỗi loại lương thực, gỗ, đá; vua từ 4★ cống thêm khoáng sản, gỗ cứng, ngựa 2 × (sao − 3) mỗi loại (4★ 2, 5★ 4, 6★ 6).
- **Tàn quân khi diệt nước:** ta (hoặc chư hầu) chiếm kinh đô thì các trấn trống của nước đó về tay ta, còn trấn đang có đạo quân của nước đó thành trấn phiến quân, quân giữ = tổng lính các đạo ở đó (không hồi thêm); các đạo quân tan. Muốn lấy phải công thành. (Nước AI diệt nhau thì vẫn như §35.)
- **Mất chư hầu:** chỉ khi mất hết các trấn của vùng: vua mất, đạo quân chư hầu tan, ngân khố xóa; nổi loạn quay về 2% nếu chiếm lại.

## 37. Ngoại giao giữa các nước (M18f-b2b, đã chốt)

Phần còn lại của M18f-b2 chia đôi: **b2b** (phần này: quan hệ, hòa ước, bất tương xâm, liên minh, khối chống ta, đạo quân đồng minh, bảng ngoại giao) và **b2c** (ép quy phục thành chư hầu, ly gián hai nước). Code không giả định đúng 5 nước.

- **Trạng thái với ta:** mở Thiên hạ thì ta **chiến tranh với mọi nước**. Mỗi cặp (ta – nước, nước – nước) ở một trong: Chiến tranh / Hòa ước (N lượt) / Trung lập / Bất tương xâm (N lượt) / Liên minh (N lượt). Chỉ khi đang chiến tranh hai bên mới đánh nhau (công trấn, đánh chặn); các nước AI cũng chỉ đánh nước đang chiến tranh với mình.
- **Quan hệ** −100 → 100 cho mọi cặp, cùng các mức như gia tộc (Thù địch ≤ −60, Căng thẳng, Trung lập, Thân thiện ≥ 20, Thân thiết ≥ 60). Mỗi lượt dịch 3 điểm về **mức đích** = tổng các yếu tố (xem được từng yếu tố như bảng gia tộc):
  - Đang chiến tranh −40; hòa ước +10; bất tương xâm +20; liên minh / cùng khối +40.
  - Kẻ thù chung (cùng chiến tranh với một nước) +15 mỗi nước, tối đa +30.
  - **E dè kẻ mạnh:** nước kia giữ nhiều trấn / quân hơn hẳn: −10 mỗi trấn vượt trung bình các nước còn sống, tối đa −40 (với ta tính cả trấn chư hầu). Đây là lý do khối tự rã khi một nước trong khối lớn mạnh.
  - Sự kiện (cộng ngay, phai 2 điểm / lượt): đánh chung một trận / chặn giúp +5; mưu sĩ đi sứ thăm hỏi +5 + Ngoại giao / 2; ta đánh bạn / đồng minh của họ −15; phá ước: nước bị phá −30, mọi nước khác −10.
- **Cầu hòa** (nút ở nước đang chiến tranh với ta; với nước trong khối là cầu hòa cả khối, tính theo nước khó nhất):
  - Chọn một **mưu sĩ rảnh** đi sứ (vắng 1 lượt). Khả năng (hiện trước khi gửi, 0 → 90%): 10% + 15% mỗi trấn của họ ta đang giữ + 20% × (sức ta / sức họ − 1) (−20% … +40%) + 1% mỗi lượt chiến tranh (tối đa 20%) + 2% mỗi điểm Ngoại giao + (quan hệ / 4)%.
  - Tăng thêm: kèm hàng (+5% mỗi 100 giá trị, tối đa +30%) hoặc **trả lại một trấn** của họ ta đang giữ (+35%).
  - Đồng ý: **hòa ước 15 lượt**, không đánh nhau; mọi lệnh đánh / bao vây giữa hai bên bị hủy. Từ chối: 3 lượt sau mới xin lại, hàng kèm theo được trả lại.
- **Hết hòa ước:** thành Trung lập; quan hệ ≤ −20 thì họ tuyên chiến lại ngay. Đang Trung lập mà quan hệ ≤ −60, hoặc ta yếu hẳn (sức họ ≥ 2× sức ta, giáp ranh) và quan hệ < 0 → họ tuyên chiến (đạo quân của họ vẫn báo trước một lượt mới đánh). Sức = toàn bộ lính (ta: mọi đơn vị + đạo quân chư hầu; nước: đạo quân + quân giữ trấn).
- **Bất tương xâm:** cần Thân thiện (≥ 20), không chiến tranh, luôn đồng ý, 15 lượt, gia hạn trong 5 lượt cuối.
- **Liên minh với một nước:** cần Thân thiết (≥ 60), không chiến tranh, họ không ở khối chống ta. Khả năng 30% + (quan hệ − 60) / 80 + 2% mỗi điểm Ngoại giao của mưu sĩ đi sứ, tối đa 95%; từ chối 3 lượt sau mới xin lại. 20 lượt, gia hạn trong 5 lượt cuối. Quan hệ < 20 thì tự tan.
  - **Chung kẻ thù:** ký liên minh thì ta vào chiến tranh với mọi nước đang chiến tranh với đồng minh (và ngược lại họ với kẻ thù của ta); không liên minh được với kẻ thù của đồng minh. Sau đó ta vẫn có thể cầu hòa riêng với nước kia, để đồng minh tự đánh tiếp.
  - **Đạo quân đồng minh** (như chư hầu): ưu tiên đánh nước đang chiến tranh với ta, chặn đạo quân địch sắp đánh trấn ta kề đất họ khi mạnh ≥ 1,2×. Trấn họ chiếm là của họ.
  - Ta chủ động hủy liên minh hoặc tuyên chiến với nước có hòa ước / bất tương xâm = **phá ước**.
- **Khối chống ta theo độ khó:** khi mở Thiên hạ, nước mạnh nhất (hòa thì gần ta nhất) lập khối với các nước láng giềng gần nhất: Dễ không có khối, Trung bình 1 + 1, Khó 1 + 2, Huyền thoại cả 5.
  - Trong khối: liên minh với nhau (không đánh nhau), cùng chiến tranh với ta; cầu hòa phải hòa cả khối, một nước trong khối tuyên chiến với ta thì cả khối theo.
  - Hiện trên bảng ngoại giao và bản đồ (huy hiệu khối cạnh tên nước).
  - Nước trong khối bị diệt / quy phục thì khối nhỏ lại, không kéo thêm ai.
  - **Tự rã:** quan hệ giữa hai nước trong khối (vì e dè kẻ mạnh) xuống dưới 20 thì nước yếu hơn rời khối; dưới −20 mà giáp ranh thì có thể tuyên chiến nhau. Khối còn 1 nước là tan.
- **Các nước AI với nhau:** ngoài khối thì ban đầu chiến tranh với nhau (như b1). Hai nước chiến tranh ≥ 10 lượt mà không ai chiếm được trấn nào của bên kia thì 10% mỗi lượt ký hòa ước 15 lượt. Hai nước trung lập giáp ranh tuyên chiến khi quan hệ ≤ −20, hoặc < 20 mà nước mạnh hơn gấp 2 lần.
- **Bảng ngoại giao:** trên thẻ trấn của một nước (và danh sách "Các nước" dưới danh sách đạo quân, bấm để xem kinh đô; dưới tên kinh đô trên bản đồ ghi "Khối chống ta" / hòa ước / bất tương xâm / liên minh): trạng thái và số lượt còn lại, thanh quan hệ + chi tiết yếu tố, khối, các nước họ đang chiến tranh / liên minh, các nút Cầu hòa / Bất tương xâm / Liên minh / Thăm hỏi (mưu sĩ, 1 lần / 5 lượt mỗi nước) / Tuyên chiến / Hủy liên minh, có % và lý do khóa.

## 38. Quy phục và ly gián (M18f-b2c, đã chốt)

- **Tự xin quy phục (không có nút ép):** cuối mỗi lượt, một nước độc lập còn sống **giáp ranh đất ta**, chỉ còn **tối đa 2 trấn** (kinh đô + 1 trấn) **và** sức ≤ 1/2 sức ta (sức như §37) có khả năng **20% + 2% mỗi điểm Ngoại giao của mưu sĩ giữ chức Ngoại giao** tự xin làm chư hầu. Mỗi lượt nhiều nhất một nước xin. Nước xa (không giáp ranh) không xin.
- **Cửa sổ đầu lượt** (sau các trận của lượt, trước bảng tin quan trọng): sức, số trấn, vua của họ, cống nạp dự tính, lời cố vấn; nút **Chấp nhận** / **Từ chối**. Từ chối thì 5 lượt sau nước đó mới xin lại.
- **Chư hầu quy phục:** nước vẫn giữ các trấn của mình (màu cũ), có vua riêng (tướng sinh ngẫu nhiên, sao = sao tướng nước đó theo khoảng cách + 1, tối đa 6). Rời khối chống ta; mọi lệnh đánh giữa hai bên bị hủy. **Chiến tranh / hòa theo ta:** họ đánh đúng các nước đang chiến tranh với ta, không đánh các nước ta có hòa ước / bất tương xâm / liên minh. Các nước AI đang chiến tranh với ta cũng đánh trấn của họ.
  - Cống nạp mỗi lượt như chư hầu phong vương (§36, theo sao vua); có ngân khố và đạo quân như chư hầu phong vương (đạo 280 lính, tướng kém vua 1 sao, hồi 10% ở trấn của họ hoặc của ta), chặn đạo quân địch sắp đánh trấn của họ, đánh trấn kẻ thù của ta giáp ranh khi mạnh ≥ 2 lần.
  - **Trấn họ chiếm được là của họ** (họ lớn lên); chiếm kinh đô thì nước kia bị diệt, các trấn về tay họ.
  - Không nổi loạn, không có quân chư hầu giữ trấn của ta (họ giữ trấn của họ bằng quân thủ như trước).
  - Sức ta (khi các nước tính) không gồm quân của chư hầu quy phục.
- **Trung thành** (0–100, bắt đầu 50; từ M27d chư hầu phong vương cũng có, xem §53d):
  - Mỗi lượt sức họ ≥ sức ta: −5 (tới khi ta mạnh hơn trở lại).
  - Ta mất một trấn: −10; mất một kinh đô (bất kỳ vùng nào): −20.
  - Ta thắng trận lớn (công thành, giữ thành, đánh chặn): +3.
  - Thăm hỏi bằng mưu sĩ (vắng 1 lượt, 5 lượt một lần mỗi nước): +10.
  - **Về 0: ly khai**, tuyên chiến với ta; vua thành vua nước độc lập (đạo quân, ngân khố giữ nguyên, quan hệ với ta −30).
- **Ly gián** (nút trên bảng ngoại giao của một nước độc lập, chọn nước thứ hai): mưu sĩ giữ chức Ngoại giao đi (vắng 1 lượt), **chỉ 1 lần mỗi 5 lượt**. Khả năng 20% + 4% mỗi điểm Ngoại giao, tối đa 75%, hiện trước khi gửi.
  - Thành công: quan hệ giữa hai nước −50 ngay (phai dần như sự kiện), thêm −5 mỗi lượt trong 5 lượt. Có thể làm khối chống ta rã hoặc họ tuyên chiến nhau (theo luật §37).
  - Lộ (thất bại): cả hai nước −30 quan hệ với ta.
- **Chiến thắng (M18f-c):** nước bị diệt hoặc đã thành chư hầu (phong vương hay quy phục) đều tính là đã chinh phục; không còn nước độc lập nào thì Chúa công xưng Hoàng đế.

## 39. Chống lag khi quân AI đông (đã chốt)

- **Nguyên nhân:** trận đánh tính chậm theo bình phương số đơn vị. Đo: 700 lính mỗi phe (25 đơn vị) mất 1 giây một trận, 1500 lính 4 giây, 3000 lính 15 giây; các trận giữa các nước AI (cả liên minh) tính trọn lúc hết lượt nên máy đứng.
- **Gộp đơn vị:** mỗi phe AI trong một trận (gia tộc, nước, quân giữ trấn, quân phản loạn) **tối đa 12 đơn vị**; mỗi gia tộc cho mượn quân tối đa 6 đơn vị. Quân đông hơn thì mỗi đơn vị to hơn (mọi loại quân lớn đều nhau), tổng lính và sức mạnh giữ nguyên. Sau khi gộp, trận 3000 lính mỗi phe chỉ còn ~0,3 giây.
- **Hình người:** mỗi đơn vị vẽ tối đa 10 hình; đơn vị to thì mỗi hình đại diện nhiều lính hơn (ít nhất 7).
- **Số đạo quân mỗi nước:** 1 + 1 đạo mỗi 4 trấn, tối đa 4 đạo (cả chư hầu).
- Quân của người chơi không bị gộp (mỗi đội vẫn là một đơn vị).

## 40. Lên ngôi Hoàng đế (M18f-c, đã chốt)

- **Điều kiện:** trong giai đoạn Phân Chia Thiên Hạ, không còn nước độc lập nào: mỗi nước đều đã bị diệt (kể cả nước đã phong vương chư hầu) hoặc đã quy phục (mọi chư hầu quy phục đều tính, bất kể trung thành). Trấn trong tay quân phản loạn không tính. Kiểm tra ở cuối chuỗi đầu lượt (sau các trận, cửa sổ quy phục), nên nước cuối cùng quy phục hay bị diệt đều dẫn tới lễ đăng quang ngay lượt đó.
- **Lễ đăng quang, kết thúc ván:** màn hình "Lên ngôi Hoàng đế!" với lời quân sư (gọi "Bệ hạ"), thống kê cả ván (độ khó, số lượt, trận thắng / thua, trấn đang giữ, nước đã diệt, chư hầu, quân), những gì vừa mở khóa. Chỉ còn nút **Về menu chính**: ván kết thúc. Tải lại ván đã lên ngôi thì màn hình này hiện lại (như ván đã thua).
- **Danh hiệu Hoàng đế:** màn hình kết thúc ghi "Hoàng đế <tên chúa công>", dòng lưu (ô lưu và bảng tóm tắt) ghi "Hoàng đế".
- **Thành tựu (nhóm Chinh phục):**
  - "Thiên tử": lên ngôi Hoàng đế. Phần thưởng: **màu quân Hoàng kim** và **chân dung chúa công Hoàng đế** cho ván sau.
  - "Thiên cổ nhất đế": lên ngôi ở độ khó Huyền thoại. Phần thưởng: danh hiệu "Thiên Cổ Nhất Đế".
- **Chân dung Hoàng đế:** một kiểu chúa công thứ bảy (long bào, mũ miện; xuất thân như Long bào) chỉ chọn được khi đã mở "Thiên tử". Trong cửa sổ chọn chúa công, kiểu chưa mở bị bỏ qua.
- **Mất kinh đô = thua:** các nước AI được nhắm vào kinh đô của ta như mọi trấn khác (báo trước một lượt, cần mạnh ≥ 1,5 lần sức thủ). Kinh đô thủ bằng: các đạo quân đứng ở đó, **mọi đội không thuộc đạo quân nào** (đang ở nhà), dân binh, và **thành đài kinh đô rất mạnh** (phòng thủ +50%, tinh thần +6, thay cho +30% / +4 của kinh đô thường). Thua trận giữ kinh đô là thua ván (như thành chính thất thủ). Khi kinh đô bị nhắm, bảng tin quan trọng cảnh báo riêng.

## 41. Thống kê cuối ván (M18h, đã chốt)

- **Mở ở đâu:** màn kết thúc (thắng, lên ngôi, thua) có thêm nút **"Xem thống kê"**. Chỉ xem lúc kết thúc ván, không có nút giữa ván.
- **Cửa sổ "Thống kê ván chơi"** có 5 tab:
  - **Diễn biến:** 3 biểu đồ đường theo lượt: lãnh thổ (ô đất), quân số (lính), tổng tài nguyên trong kho. Mỗi cuối lượt ghi một điểm. Chưa đủ 2 điểm thì ghi "Chưa đủ dữ liệu".
  - **Quân sự:** trận thắng / thua và tỉ lệ thắng, lính địch hạ được, lính ta mất, trận lớn nhất (tổng lính hai bên lúc vào trận), đội lính đã tuyển, tổng tướng tử trận, số lần lính đào ngũ.
  - **Kinh tế:** mảnh đất đã đặt, công trình đã xây, cấp thành, rồi bảng từng loại tài nguyên: tổng thu vào và tổng chi ra (gồm cả bị cướp).
  - **Tướng sĩ:** tướng và mưu sĩ đã thu nạp, đồ đã rèn, tỉ thí và đấu trí thắng, rồi **Tướng xuất sắc nhất** (chân dung, tên, sao, số trận thắng khi cầm quân, số lính địch quân mình hạ). Tính cả tướng đã tử trận hoặc rời đi.
  - **Ngoại giao & Thiên hạ:** gia tộc sáp nhập / đồng minh, sự kiện đã giải quyết, lần mua ở chợ đen, thảo phạt trọn, đấu tay đôi thắng; ở giai đoạn Thiên hạ thêm trấn đang giữ, trấn đã chiếm, nước đã diệt, chư hầu.
- **Ghi số liệu:** mọi trận của người chơi (giữ thành, tấn công, thảo phạt, sự kiện, công thành, đánh chặn, giữ trấn) đều cộng vào thống kê quân sự và vào thành tích của tướng cầm quân. Tài nguyên được tính mỗi khi kho tăng hay giảm.
- **Bản lưu cũ:** các số liệu mới hiện "—" (không đoán từ 0). Các bộ đếm đã có từ thành tựu M18b vẫn hiện như trước. Biểu đồ có từ lượt tải bản lưu trở đi.

## 42. Gia tộc đánh nhau trên bản đồ 6×6 (M19a, đã chốt)

### Chiến tranh giữa các gia tộc
- Hai gia tộc AI **giáp ranh** nhau (chưa bị ta sáp nhập) có thể đánh nhau. Hai gia tộc là bạn bè (`friends`) không bao giờ đánh nhau.
- **Mức độ vừa phải:** trên bản đồ cùng lúc có tối đa **3 cuộc chiến**.
- **Tuyên chiến:** mỗi lượt, mỗi gia tộc có thể khởi chiến với một láng giềng yếu hơn (sức mạnh ≥ 1,2 lần). Tỉ lệ theo tính cách:

  | Tính cách | Tỉ lệ khởi chiến |
  |---|---|
  | Hiếu chiến | 4% |
  | Thương nhân | 1% |
  | Ôn hòa | 0,5% |
  | Cô lập | 0% |

  Láng giềng càng yếu, tỉ lệ càng tăng.
- **Mỗi lượt giao chiến** (tự tính, không có màn đánh, để không lag):
  - Mỗi bên mất khoảng 8% sức mạnh của bên kia, nhân ngẫu nhiên 0,5–1,5.
  - Gia tộc đang có chiến tranh chỉ hồi sức một nửa.
- **Kết thúc chiến tranh:**
  - Bên thua tụt dưới 15% sức mạnh tối đa thì **bị thôn tính**.
  - Sau 15 lượt, mỗi lượt có 10% hai bên tự đình chiến. Đình chiến kéo dài 10 lượt.

### Thôn tính
- Kẻ thắng **nuốt ô** của kẻ thua trên bản đồ 6×6. Một gia tộc nay có thể giữ **nhiều ô**: ô gốc cộng các ô đã nuốt.
- (Đổi ở M29c, §55c) Mỗi ô nuốt được làm kẻ thắng mạnh thêm **10%**: sức mạnh hiện tại +10% và sức mạnh tối đa ×1,1. Kẻ thua biến mất khỏi bản đồ, tướng và mưu sĩ của họ cũng mất theo.
- Mọi hiệp định của ta với kẻ thua (giao thương, bất tương xâm, liên minh, chiến tranh) chấm dứt.
- Láng giềng mới có thể xuất hiện ở biên giới của ta.
- Khoảng cách, giáp ranh, hướng xâm lược tính theo ô gần ta nhất của gia tộc đó.
- **Ta sáp nhập một gia tộc nhiều ô** thì nhận hết các ô của họ.
- **Cấp thành đếm theo ô lãnh thổ:** ngưỡng vẫn là 1 / 4 / 8 / 14 / 21 ô ngoài ô của ta. Lượt nới rộng bàn cờ cũng đếm theo ô.
- **Chiến thắng:** mọi gia tộc **còn tồn tại** đều đã bị ta sáp nhập hoặc là đồng minh.

### Người chơi can thiệp
- **Viện binh (sự kiện "Cầu viện"):**
  - Điều kiện: một gia tộc Thân thiện trở lên hoặc đồng minh của ta đang **bị đánh** trong một cuộc chiến giữa các gia tộc.
  - Họ xin viện binh. Đồng ý: chọn 3–5 đội và đánh một **trận thật** với một cánh quân của kẻ tấn công (30% sức mạnh của họ).
  - Thắng: kẻ tấn công mất 25% sức mạnh, quan hệ +15, có thể có quà cảm ơn về sau.
  - Thua: mất lính theo trận, quan hệ +4.
  - Từ chối: quan hệ −5.
- **Đứng ngoài hưởng lợi:**
  - Gia tộc đang đánh nhau yếu đi và hồi sức chậm, nên ta đánh họ dễ hơn.
  - Ta tấn công một gia tộc đang có chiến tranh thì kẻ thù của họ **không phạt** quan hệ ta mà còn +10 (kẻ thù chung).
  - Gia tộc đang có chiến tranh **cần lương thực, ngựa, khoáng sản** (mua đắt hơn 25%).
- **Đồng minh lớn mạnh thì kiêu:**
  - Yếu tố quan hệ lâu dài mới **"Tham vọng"**: −6 cho mỗi ô họ giữ ngoài ô gốc, tối đa −24.
  - Đồng minh nuốt nhiều đất thì quan hệ tụt dần. Dưới mức Thân thiện thì liên minh tự vỡ như luật cũ.
  - Ta không được chia chiến lợi phẩm.

### Hiển thị
- **Bản đồ Ngoại giao:**
  - Ô bị nuốt mang màu của kẻ thắng.
  - Có biểu tượng hai thanh kiếm chéo giữa hai gia tộc đang đánh nhau.
- **Bảng gia tộc:**
  - "Đang giao chiến với …", kèm sức mạnh hai bên.
  - "Đã thôn tính: …".
- **Tin tức:**
  - Cột thông báo có mục "Chiến sự các gia tộc": khởi chiến, đình chiến, thôn tính.
  - Bảng tin quan trọng báo khi một láng giềng hoặc đồng minh của ta bị thôn tính.
- **Bản lưu cũ:** bắt đầu không có cuộc chiến nào, mỗi gia tộc một ô.

### Ghi chú khi code (M19a)
- Không có chiến tranh gia tộc trước **lượt 10**. Mỗi gia tộc chỉ đánh một cuộc chiến một lúc; kẻ tấn công nhắm láng giềng yếu nhất mà nó được phép đánh. Tỉ lệ khởi chiến nhân thêm (tỉ lệ sức mạnh / 1,2), tối đa ×3.
- Đánh nhau tính sau khi hồi sức của lượt; bên thua là bên tụt dưới 15% sức mạnh tối đa (nếu cả hai thì bên thấp hơn).
- Sự kiện "Cầu viện" (`clan_war_aid`): cánh quân địch là 30% sức mạnh kẻ tấn công, có tướng của họ dẫn. Thắng có 40% được quà cảm ơn về sau (như `bandit_aid`).
- Cấp thành, thanh thống nhất và chiến thắng đếm **vùng** (ô): tổng số vùng không đổi khi gia tộc nuốt nhau, nên "mọi gia tộc còn tồn tại bị sáp nhập hoặc là đồng minh" = đủ mọi vùng.

## 43. Mượn đường và tham chiến cùng đồng minh (M19a-b, đã chốt thiết kế)

### Mượn đường qua đất đồng minh
- Ta được tuyên chiến với gia tộc **không giáp ranh** ta nếu họ **giáp một đồng minh** của ta.
- Bấm Tuyên chiến thì hiện bảng: "Gia tộc xxx giáp đồng minh yyy. Phải xin yyy cho dẫn quân qua lãnh thổ."
  - Chọn đồng minh để xin (nếu nhiều đồng minh cùng giáp xxx).
  - Chọn cống phẩm cho đồng minh; bảng hiện tỉ lệ đồng ý (cơ bản theo quan hệ, cộng cống phẩm, cộng mưu sĩ Ngoại giao và nguồn gốc Thiên tử).
  - Đồng ý: trả cống phẩm, được mượn đường **suốt cuộc chiến** với xxx (tới khi hòa hoặc thôn tính). Liên minh với yyy kết thúc thì mất đường.
  - Từ chối: không mất cống phẩm, quan hệ giữ nguyên, **3 lượt** sau mới xin lại được.
- Gia tộc xxx không giáp ta thì không xâm lược ta được (họ chỉ đánh trả khi ta tấn công).
- Thắng và thôn tính xxx qua đường mượn: xxx **về tay ta** như bình thường (vùng xa, đếm cấp thành, mở rộng bàn cờ, ta giáp ranh thêm gia tộc mới).

### Tham chiến cùng đồng minh
- Khi một đồng minh đang đánh một gia tộc khác (chiến tranh gia tộc, §42), ta có thể **tham chiến**: tuyên chiến với kẻ thù của họ **không cần giáp ranh, không cần mượn đường**.
- Đồng minh +10 quan hệ, không bị phạt "gây chiến" với đồng minh đó.
- **Đồng minh gửi quân theo:** mỗi trận ta đánh kẻ thù chung, đồng minh góp **45%** quân của họ (quân viện thường là 30%).
- Kẻ thua đầu hàng sau trận của ta thì **về tay đồng minh** (họ nuốt ô, mạnh lên, có thể sinh Tham vọng); ta chỉ lấy chiến lợi phẩm.
- Nếu kẻ thù vừa giáp ta vừa đang đánh đồng minh: được chọn **Tuyên chiến riêng** (đất về ta) hoặc **Tham chiến cùng đồng minh** (đất về đồng minh).
- Đồng minh đình chiến với kẻ thù thì cuộc tham chiến của ta cũng dừng theo, đình chiến 10 lượt.
- Đồng minh đang đánh xxx thì không cho mượn đường (hãy tham chiến); bạn bè của xxx cũng không cho.

### Ghét lây sang đồng minh
- Một gia tộc **không giáp ta**, quan hệ với ta Căng thẳng hoặc Thù địch, đứng **cạnh một đồng minh** của ta (và không phải bạn của đồng minh đó) sẽ ghét lây đồng minh ấy.
- Quan hệ giữa hai gia tộc giảm nhanh mỗi lượt: **−10** nếu Thù địch với ta, **−5** nếu Căng thẳng. Hết lý do thì hồi +5 mỗi lượt. Từ −20 thì báo ở cột thông báo và bảng gia tộc.
- Tới **−60** họ **tuyên chiến với đồng minh** của ta. Điều kiện: từ lượt 10, quân họ ít nhất bằng 80% quân đồng minh, hai bên không bận chiến tranh khác hay đang đình chiến. Mỗi lúc chỉ có một cuộc chiến loại này trên bản đồ, không tính vào giới hạn 3 cuộc chiến.
- **Lời cầu cứu:** đầu lượt hiện bảng không đóng được, buộc ta chọn:
  - **Tham chiến:** tuyên chiến cùng đồng minh như mục trên.
  - **Từ chối:** liên minh tan vỡ, quan hệ **−20** nữa.
- Nếu ta đã đánh gia tộc đó từ trước thì không có lời cầu cứu.

### Ghi chú khi code (M19a-b)
- Tỉ lệ cho mượn đường = 30% + (quan hệ − 40)/100 + giá trị cống phẩm/100 + mưu sĩ Ngoại giao + Thiên tử, tối đa 95%.
- Đồng minh cho mượn đường không trừ quan hệ vì ta gây chiến; các gia tộc khác vẫn trừ như cũ.
- Mất đường giữa cuộc chiến: chiến tranh vẫn còn nhưng không tấn công được; xin mượn đường lại qua một đồng minh khác (hoặc liên minh lại) hay nghị hòa.
- Sự kiện chiến tranh với gia tộc đang đánh ta chỉ xảy ra với gia tộc giáp ranh.

## 44. Thiên hạ rộng hơn: 8 nước, 45 trấn (M19b, đã chốt thiết kế)

### Bản đồ
- **9 vùng × 5 trấn = 45 trấn**, xếp **3×3**. Vùng của ta ở **góc trên-trái** như cũ; 8 vùng còn lại là 8 nước (xáo nước nào ở vùng nào mỗi ván).
- Vị trí trấn và đường đi **đặt tay, cố định** như bản đồ hiện nay: mỗi vùng một hình riêng, đường chỉ nối trấn gần nhau (một đường = một lượt hành quân), không chéo nhau; kinh đô mỗi nước chỉ nối với trấn trong vùng mình.
- **Hiển thị:** giữ cỡ trấn, cờ, chữ như cũ. Bản đồ lớn hơn màn hình: **kéo** (chuột / ngón tay) để di chuyển, **con lăn / chụm hai ngón** để thu phóng (có giới hạn nhỏ nhất là thấy cả bản đồ). Mở ra ở vùng của ta; chọn một trấn hay đạo quân ở xa thì bản đồ trượt tới đó.

### Các nước
- 5 nước cũ giữ nguyên. Thêm 3 nước, dùng lính sẵn có:
  - **Thanh Khâu Quốc** — đao thuẫn + nỏ (thủ vững).
  - **Hắc Phong Quốc** — kỵ cung + trường thương (cơ động).
  - **Bạch Ngọc Quốc** — quân tinh nhuệ trộn đủ loại.
- Mỗi nước mới có tên kinh đô, 4 trấn, màu cờ riêng (và màu thay thế khi trùng màu ta).
- **Sức mạnh theo khoảng cách:** vẫn 3 bậc. Nước cách 1 bước yếu nhất, cách 2 bước vừa, cách **3 và 4 bước** mạnh nhất (bậc 4 = bậc 3): ván cuối dài hơn chứ không khó hơn.

### Quân ta
- Số tướng tối đa ở giai đoạn Thiên hạ: **12** (cũ 9). Cờ đạo quân thêm 3 màu.

### Bản lưu
- Bản lưu **đang ở giai đoạn Thiên hạ** với bản đồ 5 nước **không tải được** nữa (báo rõ lý do ở ô lưu). Bản lưu trước giai đoạn Thiên hạ tải bình thường; khi vào Thiên hạ sẽ dùng bản đồ mới.

### Ghi chú khi code (M19b)
- Giữ giới hạn đạo quân mỗi nước và giới hạn đơn vị mỗi trận (§39); đo thời gian kết thúc lượt với 8 nước AI để không lag.
- Khối liên minh đầu giai đoạn, số nước khởi binh, chư hầu quy phục, ly gián: giữ luật cũ, chỉ chỉnh số theo 8 nước nếu chơi thử thấy cần.
- Màn "Phân Chia Thiên Hạ" vẽ lại cho 3×3.

## 45. Gameplay gốc: AI, khối, hàng quân (Đợt 4, M20, đã chốt khung)

Mục tiêu: làm sâu vòng chơi chính (đặt đất và trận đánh), không thêm hệ thống bên ngoài.

### 45a. M20a: AI hết bị "cheese" và giữ / xem trước mảnh
- **Vấn đề:** người chơi tuyên chiến rồi ngồi thủ; gia tộc đem 60% quân sang đánh, thua ở đất ta, mất số lính đó, sau đó ta đánh sang phần còn lại.
- **AI tính trước rồi mới đánh:** gia tộc chỉ xâm lược khi so lực (như ForceCompare, tính cả lợi thế phòng thủ của ta) thấy thắng được; không đủ thì ở nhà dưỡng quân.
- **Mang 100% quân** mỗi lần xâm lược (bỏ INVASION_SHARE 60%).
- **Đầu game nhẹ hơn:** trong số lượt chuẩn bị theo độ khó (Dễ 40, Bình thường 30, Khó 20, Huyền thoại 10), gia tộc chỉ đến khi mạnh hơn ta ít nhất 1,5 lần, và mang quân tối đa bằng 1,9 lần lực ta (lúc vừa vào ván, láng giềng mang hết quân thì mạnh 1,7–2,1 lần quân khởi đầu).
- ~~AI rút lui giữa trận~~: bỏ sau khi bàn lại (làm mất ý nghĩa của sĩ khí; quân AI vẫn vỡ theo sĩ khí như cũ).
- **Giữ mảnh:** 1 ô giữ; mảnh trong ô giữ không bị bỏ cuối lượt (giữ bao lâu cũng được), đổi qua lại với một mảnh trên tay.
- **Xem trước:** thấy trước mảnh của lượt sau, mở dần: 1 mảnh (2 mảnh kia là "?"), rồi 2, rồi 3.
- **Giữ mảnh và xem trước đều bị khóa lúc đầu, mở theo cấp thành:** thành cấp 2 xem trước 1 mảnh, cấp 3 xem 2 mảnh, cấp 4 xem cả 3 mảnh và có ô Giữ. Bảng nâng cấp thành ghi rõ các mức này.

### 45b. M20b: vùng đất, địa hình mới, mùa
*(đã chốt và code ở M20b)*
- **Vùng:** lấp kín một khối 3×3 ô của ta cùng loại (ruộng / rừng / đồi; ô có công trình vẫn tính) thành một Vùng có tên (ruộng: Đại điền, rừng: Cổ lâm, đồi: Mạch khoáng). Các khối chồng / chạm nhau gộp thành một vùng. Công trình khai thác cùng loại đất đứng trong vùng (nông trại / xưởng gỗ / mỏ) +25% toàn bộ sản lượng. Đè mất một ô là mất vùng. Bản đồ vẽ viền và tên vùng; bảng thông tin ô ghi vùng.
- **Sông hồ và núi có sẵn trên bản đồ thế giới:** lúc tạo ván, cả thế giới (bản đồ khi mở rộng hết cỡ: 24×24) được sinh một lần, cố định. Hồ và núi đi theo cụm: mỗi cụm ghép từ các khối 2×2 (hồ) / 3×3 (núi) chồng lên nhau, cụm hồ 6–24 ô, cụm núi 12–36 ô, các cụm cách nhau ít nhất 1 ô; tổng giới hạn 7% thế giới là hồ, 9% là núi; không có trong vòng 2 ô quanh thành chính. Ván mới từ 24/12/2026: bản đồ đầu 12×12 chỉ có đúng một hồ 2×2 và một núi 3×3 (13 ô, 9%), các cụm lớn nằm ngoài; ván cũ giữ nguyên bản đồ; mở rộng bản đồ thì phần đất mới lộ ra đúng những gì có sẵn ở đó, không sinh thêm. Ván cũ được sinh thế giới khi tải lại.
- **Hồ và núi thấy được trên bản đồ đều là đất đã khai hoang của ta** (lãnh thổ mở rộng tới đâu thì có hồ, núi tới đó): có viền lãnh thổ, nông trại / mỏ bên cạnh nhận ngay, xây Bến cá được, và mảnh đất đặt chạm vào chúng là hợp lệ. Chúng không tính là ô đất (số ô đất, thống kê), không bao giờ bị mất khi thua xâm lược và quân nổi loạn không chiếm. Mảnh đất vẫn đặt đè lên hồ / núi được nhưng phần đè lên không có tác dụng gì: ô vẫn là hồ / núi (2 ô đồi đè lên hồ thì mỏ bên cạnh không nhận, không xây mỏ ở đó được, không có ô ◆), và không công trình nào xây lên hồ / núi được ngoài Bến cá trên hồ.
- **Sông hồ:** chỉ xây Bến cá (lương thực 4 → 14 theo cấp, mỗi ô hồ trống kề bên +2 lương thực, tối đa 2). Nông trại: mỗi ô hồ kề bên +2 lương thực.
- **Núi:** không xây được; mỏ: mỗi ô núi kề bên +3 khoáng sản (như ô đồi cho đá, nhưng nhiều hơn).
- *(M23a bỏ thảo nguyên và Trại ngựa, xem §49a)* **Thảo nguyên:** địa hình thường trong mảnh (như cỏ, tỉ lệ 1). Trại ngựa (thành cấp 2, tối đa 2, duy trì 2 lương thực): ngựa 2 → 7 theo cấp, mỗi ô thảo nguyên trống kề bên +1 ngựa. Nông trại không ra ngựa nữa (bù lương thực: cấp 3–6 là 12 / 15 / 17 / 21).
- **Ô ◆ không bao giờ rơi vào ô Cỏ** (cỏ không sản xuất gì).
- **Mùa:** 4 mùa, mỗi mùa 3 lượt, bắt đầu từ Xuân. Xuân: mảnh nhiều ruộng (×2). Hạ: nhiều đồi đá và thảo nguyên (×2). Thu: nông trại +25% lương thực. Đông: mảnh nhiều rừng (×2), nông trại −25% lương thực. Thanh trên ghi "Lượt N · Mùa" kèm icon mùa (hoa anh đào / mặt trời / hoa dã quỳ / bông tuyết), rê chuột xem tác dụng và số lượt còn lại. Mảnh lượt sau rút theo mùa của lượt sau.
- **Hình ảnh mùa (chỉ để nhìn):** cả mùa, bản đồ phủ một lớp màu nhẹ (xuân hồng sáng, hạ nắng vàng có ánh nắng góc trên phải, thu cam, đông trắng lạnh) và có cánh hoa / tuyết rơi lác đác (anh đào, hoa phượng đỏ, dã quỳ vàng, bông tuyết; tắt cùng "Hiệu ứng bản đồ" trong Cài đặt). Khi sang mùa: chớp màu mùa mới, icon lớn và chữ "Mùa …" giữa màn hình vài giây, hoa / tuyết rơi dày một lúc. Mở ván đã lưu thì không chạy màn chuyển mùa.

### 45c. M20c: hàng quân, hoán đổi, Đánh vòng
- **Chỉ hàng đầu đánh cận chiến.** Hàng giữa / sau chờ (vẫn chịu tên); xung kích dùng khi đơn vị bước lên hàng đầu (cả khi lên giữa trận).
- **Xếp hàng trước trận:** người chơi đổi hàng của từng đơn vị trước khi đánh.
- **Hoán đổi hàng giữa trận:** lệnh đổi hàng đầu ↔ hàng giữa (ví dụ thương / kiếm đỡ kỵ địch, kỵ địch hết xung kích thì cho kỵ và đao thuẫn lên xung kích). Mất 2 giây di chuyển (hai hàng đánh kém đi), hồi 15 giây. AI cũng biết đổi hàng.
- **Đánh vòng (thay cánh quân):** kỵ binh ở hàng giữa / sau nhận lệnh, sau ~5 giây đánh thẳng hàng sau của địch kèm xung kích; AI cũng dùng; đặt thương ở hàng sau để chặn.

**Đã chốt khi làm (M20c):**
- Hàng Tiền (hàng thấp nhất còn quân) đánh hàng Tiền địch; hàng sau không đánh cận chiến, cung / nỏ / súng vẫn bắn như cũ. Không chỉnh lại sát thương cận chiến (trận dài hơn, cân bằng sau khi chơi thử).
- **Bước Xếp trận:** trận mở ra đang dừng với bảng Xếp trận (khi ta có từ 2 đơn vị). Có 3 cột Hậu / Trung / Tiền, mỗi đơn vị chỉ hiện một lần (sửa cùng đợt M30c, bỏ dãy biểu tượng phía trên). Trong cột, lính gom theo binh chủng có tiêu đề nhỏ (Kiếm · 6), bậc cao và đông quân đứng trước. Trận đông thì mọi biểu tượng cùng nhỏ lại (3 cỡ) để cột đông nhất hiện hết, quá đông mới cuộn. Giữ (hoặc kéo nhẹ) để kéo thả sang cột khác, khi kéo vẫn thấy biểu tượng đơn vị (kèm ×N nếu kéo nhiều); bấm đúp (hoặc nút "Chọn mọi …" ở khung thông số) để chọn cả loại binh, Ctrl / Shift + bấm để chọn thêm; bấm nhanh để xem thông số bên phải (quân hiện tại / tối đa, nhuệ khí, cận chiến, phòng thủ, giáp, xung kích, bắn xa, đặc tính). Hàng Tiền trống thì hàng Trung tự lên (hàng Hậu không lên). "Mặc định"; "Bắt đầu trận" (Space). Bảng có kích thước cố định (danh sách và các cột tự cuộn), không co giãn khi chuyển quân. Hàng đã xếp được nhớ theo từng đội (lưu cùng đội quân) và dùng cho trận sau, cả trận bỏ qua.
- **Hoán đổi:** hai lệnh Tiền ↔ Trung (Q) và Trung ↔ Hậu (W), chung hồi 15 giây; đang di chuyển 2 giây thì đánh còn 50%. Đơn vị bước lên hàng Tiền được xung kích lại.
- **Hồi nhuệ khí:** đơn vị không đánh cận chiến 3 giây (bị bắn vẫn hồi) hồi 0,5 nhuệ khí mỗi giây, tới mức đầu trận; đơn vị đã vỡ thì không.
- **Đánh vòng (E):** mọi kỵ binh cận chiến ở hàng Trung / Hậu chưa đánh vòng đi cùng lúc, mỗi đơn vị một lần mỗi trận; tới nơi sau 5 giây (tính từ lúc giáp trận nếu ra lệnh sớm), xung kích hàng sau cùng của địch rồi đánh ở đó tới cùng. Hàng đó đánh trả, cung / nỏ của hàng đó thôi bắn; `charge_resist` (thương) giảm xung kích. Kỵ đánh vòng không còn tính là hàng của ta.
- **AI** (mỗi giây): đổi hàng khi hàng Tiền còn dưới 50% (nhuệ khí hoặc quân) và hàng sau có quân cận chiến còn ≥ 80%; đánh vòng khi hàng sau cùng của địch không có thương (`charge_resist` trung bình < 0,3). Bên người chơi không có AI; bấm "Bỏ qua" thì AI chỉ huy nốt.
- **Chỉnh giao diện cùng đợt:** nút lệnh đội hình không còn chú thích dài khi rê chuột; màu trắng mùa đông dịu hơn; bản đồ gia tộc phóng to / thu nhỏ được (cuộn chuột, chụm hai ngón; nhỏ nhất là thấy cả bản đồ) và bảng gia tộc bên phải có bề rộng cố định.

### 45d. M20d: kỹ năng tướng
*(đã chốt và code ở M20d)*
- Mỗi tướng một kỹ năng theo loại vũ khí đang cầm, dùng **1 lần mỗi trận**, chỉ khi cận vệ của tướng còn đứng (tướng ngã thì mất). Nút "<tên kỹ năng> (phím R)" cạnh các lệnh đội hình; dùng rồi ghi "(đã dùng)". Khi dùng, giữa chiến trường hiện "Tướng X dùng …!".
- **Đao — Huyết chiến:** hàng Tiền (cận chiến) +20% + 2%/Võ lực sát thương trong 10 giây.
- **Thương — Đột kích:** cận vệ và mọi kỵ binh cận chiến được xung kích lại, lần xung kích đó mạnh thêm 30% + 4%/Võ lực.
- **Kiếm — Kiên thủ:** cả quân +20% + 2%/Thống suất phòng thủ trong 10 giây, thương vong lúc đó không làm giảm nhuệ khí.
- **Kích — Hoành tảo:** cận vệ chém mọi đơn vị hàng Tiền địch cùng lúc, mỗi đơn vị nhận trọn đòn, trong 6 + 0,4×Võ lực giây.
- **Chùy — Chấn nhiếp:** hàng Tiền địch mất ngay 2 + 0,2×Thống suất nhuệ khí (đơn vị Tĩnh tâm không bị).
- **Không vũ khí — Cổ vũ:** cả quân +1 + 0,2×Thống suất nhuệ khí.
- Võ lực / Thống suất tính cả trang bị. Bảng tướng (tab Chỉ số) ghi kỹ năng, vũ khí và mức hiện tại.
- **Tướng địch** (gia tộc, các nước, đạo tặc, phản quân) cũng có kỹ năng; không mang vũ khí thì vũ khí được chọn theo tên tướng (cố định cho mỗi tướng). AI dùng: Huyết chiến / Chấn nhiếp 1 giây sau khi giáp trận, Hoành tảo khi cận vệ ở hàng Tiền, Đột kích 6 giây sau giáp trận, Kiên thủ khi hàng Tiền còn dưới 55%, Cổ vũ khi nhuệ khí cả quân còn dưới 55%.
- **Bỏ qua trận:** AI chỉ huy tiếp phe ta (đổi hàng, đánh vòng) nhưng **không dùng kỹ năng tướng ta**. Trận tỉ thí (đấu tay đôi) không có kỹ năng.

### 45e. M20e trở đi: xem §46
Bản nháp nội tại / cây kỹ năng tướng đã gộp vào thiết kế tổng **§46 Tướng sĩ v2** (cả tướng lẫn mưu sĩ).

## 46. Tướng sĩ v2: bản sắc và xây dựng (đã duyệt; M20e–g đã merge)

### 46.1 Mục tiêu và nguyên tắc
- Tướng và mưu sĩ có giá trị nhờ **bản sắc** (nội tại riêng, không đổi) và **xây dựng** (chọn nâng gì), không phải nhờ số sao. (Đã bàn: không làm hệ "duyên / hợp kích".)
- **Sao chỉ mở trần:** sao cao = cấp tối đa cao hơn, nhiều điểm hơn về lâu dài, đột phá nhiều lần hơn; lúc mới chiêu mộ không áp đảo.
- **Mọi điểm đều là lựa chọn:** mỗi lần lên cấp được 1 điểm, cộng vào **chỉ số** HOẶC một bậc trên **cây kỹ năng**.
- **Không ai có mọi thứ:** mỗi cây có tầng Tối thượng chọn 1 trong 3.
- **Vai trò khác nhau:** cùng một người có thể đi nhiều hướng (tướng xung kích / tướng giữ trận; mưu sĩ làm quan / làm quân sư), nên đội hình tướng sĩ là bài toán phân vai.
- **Ít sao vẫn có chỗ:** rẻ, duy trì thấp, nội tại vẫn quý; với cây, tướng 3★ luyện kỹ vẫn hơn tướng 6★ mới về.

### 46.2 Phần chung cho tướng và mưu sĩ
- **Nội tại:** mỗi người 1 nội tại ngẫu nhiên lúc xuất hiện (ứng viên chiêu hiền ghi rõ), 3 bậc; bậc 1 có sẵn, bậc 2–3 nâng trên cây.
- **Điểm cấp:** 1 điểm / cấp, chọn chỉ số hoặc cây. Cấp tối đa vẫn là 2 + sao (+2 mỗi lần đột phá).
- **Tẩy tủy:** 1 Bí kíp trả lại mọi điểm đã cộng vào cây (chỉ số không trả lại).
- **Tối thượng:** cần 8 điểm trong cây, chọn 1 trong 3, đổi được bằng Tẩy tủy.
- **Tổng chỉ số lúc xuất hiện thu hẹp:** 1★ 6–7, 2★ 7–8, 3★ 8–9, 4★ 9–10, 5★ 10–11, 6★ 11–12 (cũ: 3–5 … 18–20).
- **Giao diện:** cửa sổ tướng sĩ thêm tab **"Kỹ năng"**: các nút có icon pixel art, vạch bậc, đường nối giữa các tầng, nút chưa đủ điều kiện mờ đi, bấm vào nút xem mô tả từng bậc và nút "Nâng (1 điểm)". Dòng trên cùng: nội tại (icon lớn + mô tả), số điểm còn lại, nút Tẩy tủy.

### 46.3 Tướng
- **Cận vệ:** 6 / 7 / 8 / 8 / 9 / 10 người theo sao (cũ: 4 … 12).
- **Giảm cộng thẳng từ chỉ số:** mỗi Võ lực +1,5% tấn công cả quân (cũ 3%), cận vệ +3% (cũ 5%); mỗi Thống suất +1% phòng thủ (cũ 2%), +0,25 nhuệ khí (cũ 0,4).
- **Cây tướng** (13 điểm là tối đa của tướng 6★ đột phá đủ, nên không thể lấy hết):
  - *Tầng 1 (mở sẵn):* **Kỹ năng vũ khí** (M20d; bậc 2–3 mạnh hơn và thêm hiệu ứng, ví dụ Huyết chiến bậc 3 còn +1 nhuệ khí hàng Tiền; không còn tăng theo chỉ số) · **Nội tại** (bậc 2–3).
  - *Tầng 2 (cần 2 điểm), 2 bậc mỗi nút:* Cận vệ tinh nhuệ (+2 người / bậc) · Kỷ luật (cả quân +0,5 nhuệ khí / bậc) · Điều binh (hồi đổi hàng −3 giây / bậc).
  - *Tầng 3 (cần 5 điểm), 1 bậc:* Dũng tướng (cận vệ và tay đôi +15% sát thương) · Trấn quân (tướng ngã chỉ làm quân mất nửa nhuệ khí) · Thần tốc (kỵ đánh vòng tới sớm 2 giây).
  - *Tối thượng (cần 8 điểm, chọn 1):* Vô song (kỹ năng vũ khí dùng 2 lần mỗi trận) · Bách chiến (nội tại mạnh gấp đôi) · Thống lĩnh thiên quân (mọi đơn vị +10% cận chiến và phòng thủ).
- **Nội tại tướng** (bậc 1 / 2 / 3; 6 Đặc tính cũ được gộp vào, Đặc tính bị bỏ):
  - Chiến thần tay đôi: đấu tay đôi +20 / 30 / 40% sát thương.
  - Không thể cản phá: xung kích của cận vệ ×1,5 / ×2 / ×2,5.
  - Thiết kỵ: kỵ binh xung kích +20 / 30 / 40%.
  - Tiên phong: hàng Tiền +10 / 15 / 20% tấn công cận chiến.
  - Giữ thành: khi phòng thủ +1 / 2 / 3 nhuệ khí, +5 / 10 / 15% phòng thủ.
  - Sinh ra trên núi: +10 / 15 / 20% phòng thủ khi lãnh thổ có đồi.
  - Thợ săn rừng: cung thủ +15 / 25 / 35% sát thương bắn.
  - Tướng đồn điền: quân no đủ +1 / 1,5 / 2 nhuệ khí.
  - Bách bộ xuyên dương: nỏ / hỏa khí xuyên giáp thêm 10 / 20 / 30%.
  - Bất khuất: cận vệ không vỡ vì nhuệ khí; bậc 2–3 thêm phòng thủ cận vệ +10 / 20%.
  - Uy chấn: địch −1 / 1,5 / 2 nhuệ khí lúc vào trận.
  - Phá trận: kỵ đánh vòng xung kích +25 / 50 / 75%.
  - Hồi khí: hồi nhuệ khí khi nghỉ ×1,5 / ×2 / ×2,5.
  - Thần hành: hồi đổi hàng −3 / 5 / 7 giây, đổi hàng mất 1,5 / 1 / 0,5 giây.
  - Phúc tướng: khả năng tử trận −30 / 50 / 70%, bị thương ít đi 1 / 1 / 2 lượt.
  - Danh tướng: kinh nghiệm +20 / 35 / 50%.
  - Hộ chủ: cận vệ +2 / 3 / 4 người.
  - Khích tướng: khi dùng kỹ năng vũ khí, cả quân +0,5 / 1 / 1,5 nhuệ khí.

- **Đã làm ở M20e (khác bản nháp):**
  - Nội tại không còn điều kiện lãnh thổ: Sinh ra trên núi = cả quân +10 / 15 / 20% phòng thủ; Thợ săn rừng = mọi quân bắn +15 / 25 / 35%; Tướng đồn điền = cả quân +1 / 1,5 / 2 nhuệ khí. Chỉ Giữ thành vẫn cần đang phòng thủ (bị cướp / xâm lược, giữ trấn ở Thiên hạ).
  - Bách bộ xuyên dương chỉ cho nỏ và hỏa khí; xuyên giáp cộng dồn tối đa 90%.
  - Kỹ năng vũ khí theo bậc (bậc 1 / 2 / 3): Huyết chiến +25 / 35 / 45% (10 giây), Đột kích +40 / 60 / 80%, Kiên thủ +25 / 35 / 45% (10 giây), Hoành tảo 7 / 9 / 11 giây, Chấn nhiếp −2,5 / 3,5 / 4,5, Cổ vũ +1,5 / 2 / 3. Không còn tăng theo chỉ số; chưa có hiệu ứng thêm ở bậc 3.
  - Vô song: lần 2 cách lần 1 ít nhất 10 giây. Điều binh / Thần hành không làm hồi đổi hàng dưới 3 giây; Thần tốc không làm đánh vòng dưới 1 giây.
  - **Cây theo nhánh (sau góp ý của người chơi, thay cho 4 tầng mở theo tổng điểm):** hai gốc trên cùng là chính chỉ số **Võ lực** và **Thống suất** (1 điểm = +1 chỉ số, tới trần sao / đột phá). Mọi điểm cấp đều tiêu trong tab Kỹ năng; tab Chỉ số chỉ còn để xem (thanh chỉ số, nội tại, kỹ năng, tóm tắt các nút đã nâng).
    - Nhánh Võ lực: Kỹ năng vũ khí (bậc 1 miễn phí, tối đa 3) · Cận vệ tinh nhuệ (2) → Dũng tướng (cần Kỹ năng vũ khí bậc 2) → Vô song (cần Kỹ năng vũ khí bậc 3 + Dũng tướng).
    - Nhánh Thống suất: Kỷ luật (2) · Điều binh (2) → Trấn quân (cần Kỷ luật) / Thần tốc (cần Điều binh) → Thống lĩnh thiên quân (cần Kỷ luật bậc 2 + Trấn quân).
    - Nội tại ở giữa (bậc 1 miễn phí): bậc 2–3 cần một nút tầng 2 ở **mỗi** bên (Kỹ năng vũ khí bậc 2 hoặc Cận vệ tinh nhuệ, và Kỷ luật hoặc Điều binh). Bách chiến cần Nội tại bậc 3 + một trong Dũng tướng / Trấn quân / Thần tốc.
    - Mỗi nút còn cần chỉ số gốc (tính cả trang bị): tầng 2 ≥ 5, tầng 3 ≥ 7, tối thượng ≥ 9 (Bách chiến: Võ lực hoặc Thống suất ≥ 9). Chỉ chọn 1 tối thượng.
  - Tẩy tủy tốn 1 Bí kíp, trả lại điểm ở các nút (chỉ số đã cộng giữ nguyên).
  - Tướng địch (gia tộc, đạo tặc, phản quân, các nước) tự xây cây một lần, lần đầu ra trận (`General.auto_built`): sao + 1 điểm theo thứ tự cố định (kỹ năng, cận vệ, kỷ luật, nội tại, …; tối thượng chọn theo tên); nút thiếu chỉ số thì cộng chỉ số trước.
  - Mưu sĩ giữ tổng chỉ số cũ tới M20f.
  - Giao diện: tab "Kỹ năng" giữa "Chỉ số" và "Trang bị": nội tại trên cùng, cây bên trái (2 gốc chỉ số ở trên, nhánh xuống dưới, nút chưa mở mờ đi), bên phải điểm còn lại, nút đang chọn (mô tả từng bậc, "Nâng (1 điểm)") và "Tẩy tủy". Icon pixel art vẽ bằng `tools/art/skill_art.py`.

### 46.4 Mưu sĩ (M20f — xong, chờ chơi thử)
- **Hai vai:** *Quan* (ở nhà, giữ chức Nội chính / Ngoại giao / Quân sự) hoặc *Quân sư* (theo một đạo quân ở Thiên hạ, M20g, xem 46.5).
- **Chỉ số:** Nội chính, Ngoại giao, Mưu lược. Tổng lúc xuất hiện = tổng của tướng cùng sao × 1,5 (sao chỉ mở trần). Hiệu ứng chức vụ theo mỗi điểm giảm một nửa: Nội chính 0,75% (sản lượng / giá xây / duy trì), Ngoại giao (giá 0,75%, cơ hội 1,125%, cảnh giác 1,5%, quà 1,125%), Quân sự +0,125 nhuệ khí và +1% tầm xa mỗi điểm Mưu lược.
- **Cây mưu sĩ giống tướng:** 3 gốc là chính 3 chỉ số (mỗi điểm cấp nâng một gốc hoặc một nút; tab Chỉ số chỉ xem). Mỗi nhánh 3 tầng; nút cần nút phía trên và chỉ số gốc ≥ 5 / 7 / 9 (tính cả trang bị).
  - *Nội chính:* Khai khẩn (+4% sản lượng mỗi bậc, 2 bậc) · Tiết kiệm (−3% duy trì quân và tướng mỗi bậc, 2 bậc) → Đốc công (xây / nâng cấp nhanh 1 lượt, còn ít nhất 1) → **Tể tướng** (chỉ số của chức vụ ×1,5).
  - *Ngoại giao:* Biện sĩ (+3% cơ hội mọi đề nghị mỗi bậc) · Thương thuyết (+3% giá mua bán mỗi bậc) → Uy danh (cảnh giác các gia tộc −25%) → **Thuyết khách** (+8 quan hệ lâu dài với mọi gia tộc).
  - *Mưu kế:* Học mưu kế (3 bậc, mỗi bậc học 1 mưu kế ngẫu nhiên chưa biết) · Tinh thông (+10% tỉ lệ mưu kế định kỳ mỗi bậc) → Thâm mưu (mưu kế định kỳ được dùng thêm 1 lần) → **Liên hoàn kế** (mỗi mưu kế được dùng có 30% kéo theo một mưu kế khác ngay).
  - Nội chính / Ngoại giao chỉ có tác dụng khi mưu sĩ giữ đúng chức đó; nhánh Mưu kế dùng cho mưu sĩ đi trận.
  - **Nội tại** (giữa cây) bậc 2–3 cần 1 nút tầng 2 ở 2 trong 3 nhánh; **tối thượng** chỉ chọn 1 trên cả cây.
  - Tẩy tủy: 1 Bí kíp, trả lại điểm ở các nút, quên các mưu kế đã học (giữ mưu kế bẩm sinh), chỉ số giữ nguyên.
- **Mưu kế:** mưu sĩ mới có sẵn **1 mưu kế bẩm sinh** (Hỏa công sư luôn biết Hỏa công), tối đa 4 khi học đủ. 12 mưu kế, tự dùng trong trận (không có nút bấm):
  - *Mở màn* (chắc chắn dùng lúc vào trận): Bày trận, Trống trận, Thủ thế (hàng đầu +phòng thủ, +nhuệ khí).
  - *Định kỳ* (thử mỗi 5 giây từ giây thứ 5, mỗi lần 25% + 1% mỗi điểm Mưu lược + Tinh thông + Thần toán + trang bị; mỗi mưu kế 1 lần, Thâm mưu 2): Mưa tên, Hỏa công, Nghi binh, Tập kích (hàng sau của địch mất quân).
  - *Theo tình huống* (dùng ngay khi xảy ra, 1 lần, Thần cơ 2): Khích tướng (một đơn vị ta vỡ), Phục binh (địch đổi hàng hoặc đánh vòng), Ly gián (đơn vị đông nhất của địch còn dưới nửa), Kế hoãn binh (hàng đầu ta còn dưới nửa quân → toàn quân hồi nhuệ khí), Khổ nhục kế (tướng ta ngã → toàn quân +nhuệ khí và +công).
- **Nội tại mưu sĩ** (bậc 1 / 2 / 3): Liêm chính (duy trì của chính mình −50%, duy trì quân −3 / 5 / 7%) · Thần toán (tỉ lệ mưu kế định kỳ +5 / 8 / 12%) · Hỏa công sư (Hỏa công mạnh +30 / 50 / 70%) · Biện tài (khi giữ Ngoại giao: cơ hội +3 / 5 / 7%) · Bác học (kinh nghiệm cả triều +10 / 15 / 20%) · Nhân đức (quân +0,5 / 1 / 1,5 nhuệ khí) · Thiên văn (phòng thủ +5 / 10 / 15% khi bị cướp / xâm lược) · Phú thương (chợ đen giảm giá 10 / 15 / 20%) · Trị thủy (khi giữ Nội chính: lương thực +5 / 8 / 12%) · Thần cơ (mưu kế theo tình huống dùng thêm 1 lần, mạnh thêm 20 / 35 / 50%).
- **Mưu sĩ địch** (gia tộc, đạo tặc, các nước) tự xây cây một lần (sao + 1 điểm), ưu tiên nhánh Mưu kế.
- **Ván cũ:** mưu sĩ nhận nội tại theo tên, giữ mọi mưu kế đã có (cái đầu tiên tính là bẩm sinh), cây trống.

### 46.5 Quân sư theo đạo quân (chiến tranh quốc gia) — M20g xong, chờ chơi thử
- Mỗi đạo quân ở Thiên hạ có ô **Quân sư** (`Realm.Force.advisor`, lưu theo số thứ tự mưu sĩ). Giao / đổi / gọi về chỉ khi đạo quân ở kinh đô (`check_strategist`, `set_strategist`, `recall_strategist`); giải tán đạo quân thì quân sư về.
- **Phải rời chức:** quân sư bỏ chức ở triều (không giữ chức nào) và vắng mặt như tướng đi đánh; đã vắng thì không giao chức được tới khi về.
- **Như chức Quân sự:** trận của đạo đó dùng mưu kế, nội tại, cây và Mưu lược (sĩ khí, tầm bắn) của quân sư (`Advisors.assist_officer`); hợp quân dùng quân sư của đạo dẫn đầu. Sau trận quân sư nhận kinh nghiệm và có thể bị thương (`Advisors.after_battle_of`); quân sư bị thương vẫn theo quân nhưng không giúp tới khi lành. Trận ở nhà vẫn dùng mưu sĩ giữ chức Quân sự.
- Số mưu sĩ tối đa: thành cấp 1–3 là 3, cấp 4 / 5 / 6 là 4 / 5 / 6, vào Thiên hạ lên 9 (`Advisors.cap_for`, `Advisors.max_advisors`, `Realm.MAX_ADVISORS`).

### 46.6 Bảng Phủ tướng sĩ (thay tab "Tướng sĩ" và cửa sổ từng người)
```
┌──────────────── Phủ tướng sĩ ─────────────────────────────────────────┐
│ [Tướng] [Mưu sĩ]   Lọc: Ở nhà · Theo quân · Bị thương      Điểm chưa dùng │
├───────────────┬──────────────────────────────────┬──────────────────┤
│ Danh sách      │ Chân dung · tên · sao · cấp      │ Vai trò hiện tại  │
│ (chân dung,    │ [Tổng quan] [Kỹ năng] [Trang bị] │ (Tổng tướng / đạo │
│  sao, cấp,     │                                  │  quân số 3 / giữ  │
│  icon nội tại, │   (tab Kỹ năng: cây nút + mô tả) │  chức Nội chính)  │
│  chấm đỏ khi   │                                  │ Giao việc:        │
│  còn điểm)     │                                  │ [Đạo quân ▾] …    │
└───────────────┴──────────────────────────────────┴──────────────────┘
```
- Danh sách bên trái luôn thấy; đổi người không đóng cửa sổ. Cột phải gom mọi việc giao (tổng tướng, chức vụ, đạo quân, quân sư), thay cho các nút rải rác hiện nay.
- **Đã làm (M20g):** `OfficerWindow` thành cửa sổ "Phủ tướng sĩ" 3 cột, một cỡ cố định (danh sách 220 px trái, tab giữa, cột Giao việc 210 px phải; cả ba cuộn riêng). Hàng danh sách: chân dung nhỏ, tên, sao, vai trò, chấm đỏ khi còn điểm hoặc đột phá được; người đang xem nằm trên nền gỗ. Cột phải: chân dung, vai trò, Tỉ thí / Đấu trí, Giao việc (Làm tổng tướng / chức trong triều, ở Thiên hạ thêm "Làm quân sư" cho từng đạo quân hoặc "Về triều"), Sa thải. Đột phá nằm ở tab Tổng quan, Tẩy tủy ở tab Kỹ năng. Bỏ bộ lọc (danh sách tối đa 21 người, cuộn được). Tab "Tướng sĩ" bên cạnh vẫn giữ danh sách ngắn để mở nhanh.

### 46.7 Tướng sĩ địch
- Có nội tại ngẫu nhiên và cây tự xây theo sao (số điểm như tướng ta cùng sao ở cấp vừa phải; AI ưu tiên nhánh hợp nội tại / vũ khí). Đạo tặc, phản quân, các nước giống vậy.

### 46.8 Ván cũ
- Đặc tính đổi sang nội tại cùng tên (bậc 1); mưu kế cũ của mưu sĩ giữ nguyên như đã học; điểm đã cộng chỉ số giữ nguyên. Tổng chỉ số / cận vệ mới chỉ áp cho người xuất hiện sau. Không ai mất sức mạnh khi tải ván cũ, chỉ có phần cộng thẳng theo chỉ số giảm.

### 46.9 Chia đợt
- **M20e — Tướng:** nội tại (thay Đặc tính), cây tướng, sao mở trần, giảm cộng thẳng, tab Kỹ năng (trong cửa sổ hiện có), tướng địch có nội tại + cây.
- **M20f — Mưu sĩ:** nội tại mưu sĩ, cây mưu sĩ, mưu kế học trên cây, mưu kế tự tung trong cả trận (mở màn / định kỳ / theo tình huống).
- **M20g — Phủ tướng sĩ + quân sư theo đạo quân:** bảng quản lý chung (46.6), ô quân sư ở đạo quân Thiên hạ, số mưu sĩ tối đa tăng.

### 46.10 Câu hỏi còn mở
- Số liệu từng nút (chốt khi làm từng đợt, cân bằng sau khi chơi thử).
- Icon: vẽ bằng script pixel art (như icon thành tựu) hay dùng SpriteCook.
- Ứng viên chiêu hiền có cho xem trước nội tại không (đề xuất: có, để chọn người theo build).

## 47. Đợt 5: Chiều sâu (M21a–g, 18/12/2026)

Người chơi chọn cả bốn mảng: nội chính, mục tiêu ngắn hạn, tướng sĩ có tình cảm, chiến trường. Thứ tự và phạm vi ở `docs/feature_ideas.md` (Đợt 5). Đã chốt chung:
- Dân số và lòng dân ở mức nhẹ: dân số tăng sản lượng và chỗ cho quân, lòng dân ảnh hưởng nổi loạn và sản lượng; công trình không cần nhân công.
- Trung thành thấp chỉ giảm sức (chỉ số / kinh nghiệm), không ai bỏ đi.
- Không làm máy công thành, phong tước tướng sĩ, tuổi / hậu duệ.

### 47a Trận đánh rõ ràng (M21a) — đã làm, chờ chơi thử
- **Nguyên tắc (góp ý người chơi):** không thêm gợi ý của quân sư hay lời khuyên; chỉ hiện số liệu thật của game, gọn. Về sau có thể bỏ bớt gợi ý và thông tin trùng để người chơi khỏi bội thực.
- **Hoạt ảnh:** trạng thái *đánh* lên 4 khung, riêng theo loại: kiếm chém vòng cung, thương / trường thương đâm dài, đao thuẫn đập khiên rồi chém, cung kéo dây – thả, nỏ ngắm – bắn – quay nạp, hỏa thương ngắm – khói, võ tăng xoay gậy, gậy đạo tặc giáng; kỵ binh phi nước đại, ngựa chồm khi đâm; pháo giật lùi. Thêm trạng thái **xung phong** (chạy nghiêng người, giơ vũ khí) dùng khi đơn vị lao vào giao chiến. Mọi bảng hình lính 4 khung × 6 trạng thái (đứng, đi, đánh, ngã, reo, xung phong); các trạng thái khác giữ 2 hình, mỗi hình hai khung. Hình tướng sĩ giữ nguyên.
- **Xung kích:** khi xung phong có vệt bụi phía sau (kỵ binh thêm vệt gió); lúc va chạm có vòng sóng chấn + bụi tung, lính địch trúng xung kích bị hất xa hơn thường. Chữ nổi "Xung kích! −N" (N = lính địch ngã vì cú xung kích); đâm vào đơn vị chống xung kích (thương binh) thì "Bị chặn!".
- **Thẻ lính khi tuyển:** thanh chỉ số so với loại mạnh nhất trong game (cận chiến, phòng thủ, giáp, xung kích, tầm bắn / sức bắn, sĩ khí), nhãn vai trò (Chống kỵ, Phá giáp, Xung kích, Bắn xa, Bắn mọi hàng, Kỵ binh, Tĩnh tâm…) và dòng "Mạnh với / Yếu với" tính từ luật thật (chống xung kích, xuyên giáp, kỵ binh đánh vòng…), không viết tay.
- **Báo cáo sau trận:** mỗi loại lính hai bên thêm lính địch hạ được chia theo cận chiến / bắn / xung kích / mưu kế; đánh dấu đơn vị hạ nhiều địch nhất. Không có dòng gợi ý.
- Không làm: xem trước trận, bảng khắc chế riêng, rung màn hình.
- **Đã làm:** chữ "Xung kích!" chỉ hiện cho kỵ binh (và kỵ binh đánh vòng); bộ binh xông vào chỉ tung bụi và vòng sóng nhỏ, để lúc hai hàng chạm nhau không ngập chữ. "Bị chặn!" hiện cho mọi cú xung kích vào đơn vị chống xung kích. Lính trúng xung kích bị hất xa ×1,9 trong 0,8 giây. Cung thủ bắn: khung 1 kéo căng, 2 vừa thả, 3 nghỉ. Tướng (bảng hình riêng) khi xung phong vẫn dùng dáng đi.
### 47b Địa hình và thời tiết trận (M21b) — đã làm, chờ chơi thử
- **Chốt với người chơi:** địa hình theo bối cảnh; 3 loại tối giản; thời tiết theo mùa, cố định cả trận; cảnh trận đổi theo + 2 biểu tượng (tên, không tooltip, không lời khuyên); áp dụng cả thảo phạt.
- **Địa hình** (`BattleField.Terrain`): Đồng bằng (không đổi); Rừng (xung kích của kỵ binh còn 60%, cung / nỏ còn 75%); Đồi (bên phòng thủ +15% phòng thủ cận chiến và +15% sức bắn).
- **Lấy từ đâu:** bị xâm lược → dải đất 3 ô ở mép bản đồ phía gia tộc tràn vào (≥ 35% rừng → Rừng, ≥ 35% đồi / núi → Đồi); đạo tặc → một mép ngẫu nhiên; đi đánh gia tộc (và đánh úp sự kiện) → cảnh vẽ trên ô của họ ở bản đồ thế giới (vùng núi → Đồi, vùng rừng → Rừng); trận thiên hạ → mỗi trấn một địa hình cố định (băm tên); trận sự kiện → ngẫu nhiên 50/25/25; thảo phạt → Rừng hoặc Đồi (cả ải).
- **Thời tiết** (`BattleField.Weather`, tỉ lệ theo mùa Xuân / Hạ / Thu / Đông): Nắng 50/60/45/40, Mưa 30/25/10/0 (hỏa khí còn 50%, cung 80%, Hỏa công 50%), Sương mù 20/0/15/10 (mọi đòn bắn còn 60% trong 20 giây đầu), Gió lớn 0/15/30/10 (cung 85%, Hỏa công ×1,5), Tuyết chỉ mùa đông 40% (xung kích kỵ binh 75%, hồi sĩ khí một nửa).
- **Hình:** trời xám khi mưa / sương / tuyết; rừng có hàng cây chân trời, nền rừng và vài cây phía trước; đồi có sườn đồi sau lưng bên phòng thủ và nửa sân sáng hơn; tuyết phủ trắng sân; mưa rơi chéo, tuyết bay, vệt gió và lá, sương dày tan dần lúc 20 giây.
- Trận AI với AI ở thiên hạ vẫn là đồng bằng, trời nắng.
### 47c Chiếu chỉ, Danh vọng, tước vị (M21c) — đã merge (PR #80)
- **Chốt với người chơi:** game tự giao từng chiếu chỉ một; hết hạn chỉ mất thưởng, không có nút bỏ; Danh vọng từ chiếu chỉ và việc lớn; tước vị chỉ cho danh hiệu và ô Quốc sách (M21d), không có lợi ích riêng; thẻ ở đầu cột thông báo; 6 bậc kiểu quan chức; giai đoạn Thiên hạ vẫn có, với mục tiêu riêng.
- **Chiếu chỉ** (`data/edicts/edicts.json`, 23 cái): từ lượt 3 (sau khi hết hướng dẫn), mỗi cái có hạn 3–7 lượt tùy độ khó; hoàn thành thì 10 lượt sau có cái mới, hết hạn thì 7 lượt; không lặp lại 5 cái gần nhất; chỉ giao việc làm được ngay (ví dụ: Thắng trận chỉ khi đang có chiến tranh, Dẹp loạn chỉ khi có vùng nổi loạn). Số lượng và thưởng theo bậc: thành cấp 1–2 ×1, 3–4 ×2, 5–6 ×4, Thiên hạ ×8. Dẹp loạn và Chiếm trấn thưởng thêm 1 Bí kíp.
- **Riêng Thiên hạ:** Chiếm trấn, Chặn giặc, Giữ đất (4 lượt liền không mất trấn), Bang giao. Riêng giai đoạn gia tộc: đặt đất, xây mới, giao thương, quà, hợp đồng, liên minh, dẹp loạn.
- **Danh vọng:** chiếu chỉ 4–12; thắng trận +2; lên cấp thành, dẹp xong vùng nổi loạn, chiếm trấn +10; gia tộc liên minh hoặc sáp nhập +10 mỗi ô (mỗi gia tộc một lần); một nước chịu làm chư hầu +20; diệt một nước +30. Không bao giờ giảm.
- **Tước vị:** Trấn chủ 0, Huyện lệnh 60, Thái thú 160, Thứ sử 320, Châu mục 560, Vương 900; lên ngôi thì là Hoàng đế. Hiện trước tên Chúa công ở cửa sổ thành chính, kèm số Danh vọng.
- Ván cũ: Danh vọng được tính lại từ số trận thắng, cấp thành, gia tộc và trấn đã có.
### 47d Quốc sách (M21d) — đã merge (PR #81), được thay bằng §56a (M30a)
- **Chốt với người chơi:** mỗi chính sách có một cái lợi và một cái hại **cố định** (bản đầu hại ngẫu nhiên, bỏ vì khó cân bằng); lợi khoảng gấp đôi hại; số ô theo tước vị 0 / 1 / 1 / 2 / 2 / 3; ban hành tốn tài nguyên, giữ ít nhất 10 lượt, và mỗi chính sách đang dùng tốn gỗ, đá, quặng, gỗ cứng mỗi lượt; 12 chính sách, 3 nhóm; tab Quốc sách trong thành chính.
- **Nội chính** (60 gỗ, 60 đá): Trọng nông (lương thực +20% / gỗ, đá, quặng, ngựa −10%), Khuyến công (gỗ, đá, quặng, ngựa +20% / lương thực −10%), Hưng công (xây và nâng cấp −20% / tuyển lính +15%), Cần kiệm (phí duy trì công trình −30% / xây và nâng cấp +10%).
- **Quân sự** (80 lương thực, 20 quặng): Trưng binh (tuyển lính −30% / kinh nghiệm −15%), Đồn điền (nuôi quân −20% / sĩ khí quân ta −4), Luyện binh (kinh nghiệm +30% / nuôi quân +10%), Thượng võ (sĩ khí quân ta +8 / quan hệ −6).
- **Ngoại giao** (60 lương thực, 20 gỗ cứng): Hòa hiếu (quan hệ +12 / địch hồi quân +30%), Thông thương (giao thương, chợ đen lợi 15% / đạo tặc, nổi loạn +30%), Khiêm nhường (e dè −40% / sĩ khí địch +4), Trọng sứ thần (đàm phán +10% / phí duy trì công trình +15%).
- **Chi phí ban hành** nhân theo bậc như chiếu chỉ: ×1 / ×2 / ×4 / ×8.
- **Duy trì mỗi chính sách mỗi lượt** (gỗ, đá / quặng, gỗ cứng): thành cấp 1–2: 3 / 1; cấp 3–4: 5 / 2; cấp 5–6: 8 / 3; Thiên hạ: 12 / 4. Thiếu bất kỳ loại nào thì không trừ gì, mọi chính sách tạm ngưng (cả lợi lẫn hại) tới khi trả đủ.
- Bảng nhắc cuối lượt báo khi còn ô trống và đủ tài nguyên. Thành chính đang nâng cấp thì tạm không đổi được (cái đang dùng vẫn có tác dụng).
- Giai đoạn Thiên hạ: quan hệ, e dè, đàm phán áp dụng với các nước; hồi quân áp dụng cho đạo quân và quân giữ trấn của họ; nổi loạn áp dụng cho trấn đã chiếm.
### 47e Nghiên cứu kỹ thuật và Kỳ quan (M21e) — đã merge (PR #82)
- **Chốt với người chơi:** nghiên cứu tốn tài nguyên và số lượt, mỗi lúc một kỹ thuật; cây 3 nhánh × 5 bậc, bậc sau cần bậc trước cùng nhánh (một số cần thêm kỹ thuật nhánh khác) và thành chính đủ cấp (bậc + 1); cuối ván học gần hết; làm trong tab Nghiên cứu của Học quán. Kỳ quan là công trình lớn, chỉ một cái.

| Bậc (thành) | Nông công | Quân bị | Học thuật |
|---|---|---|---|
| 1 (2) | Thủy lợi: lương thực +10% | Luyện thép: cận chiến +5% | Giáo hóa: kinh nghiệm +10% |
| 2 (3) | Khai khoáng: gỗ, đá, quặng, ngựa +10% | Giáp trụ: phòng thủ +5% | Y thuật: hồi quân +20% |
| 3 (4) | Kiến trúc: xây và nâng cấp −10% | Cung nỏ: sức bắn +8% (cần Khai khoáng) | Binh thư: sĩ khí +5 (cần Luyện thép) |
| 4 (5) | Kho vận: nuôi quân −10% (cần Giáp trụ) | Kỵ thuật: xung kích +15% | Sứ lược: đàm phán +8% (cần Kiến trúc) |
| 5 (6) | Bách công: mọi sản lượng +15% (cần Binh thư) | Hỏa dược: pháo, hỏa mai +20% (cần Kho vận, Sứ lược) | Trị quốc: duy trì Quốc sách −50% (cần Kho vận) |

- **Chi phí theo bậc** (gỗ, đá / quặng, gỗ cứng): 30 / 0, 50 / 8, 80 / 15, 120 / 25, 180 / 40. **Số lượt:** 3, 4, 5, 6, 8; Học quán cấp 3 bớt 1 lượt, cấp 5 bớt 2, ít nhất 2 lượt. Học quán đang nâng cấp vẫn học tiếp nhưng chưa chọn cái mới được; mất Học quán thì việc học dừng chờ.
- **Kỳ quan** (nhóm Kỳ quan trong cửa sổ xây dựng): thành cấp 6, 3×3 ô cỏ, 600 gỗ, 600 đá, 200 quặng, 200 gỗ cứng, 12 lượt và một đội thợ; duy trì 6 lương thực; cần hai kỹ thuật bậc 4. Xong được +30 Danh vọng. Chỉ một kỳ quan, kể cả đang xây; phá đi (hoàn một nửa) thì xây được cái khác. Quân xâm lược không chiếm ô có kỳ quan, nhưng ô đó không tính là đất còn lại khi xét thua.

| Kỳ quan | Cần | Lợi |
|---|---|---|
| Đại đê | Kho vận, Sứ lược | Lương thực +30% |
| Trường thành | Kho vận, Kỵ thuật | Khi bị tấn công, phòng thủ quân ta +20% |
| Thần binh các | Kho vận, Kỵ thuật | Tấn công của mọi quân +10% |
| Vạn Phật tự | Kỵ thuật, Sứ lược | Sĩ khí +10, hồi quân +30% |
| Vạn quốc lâu | Kho vận, Sứ lược | Quan hệ +15, giao thương và chợ đen lợi 15% |

- Hiệu ứng của Quốc sách, kỹ thuật và kỳ quan cộng dồn với nhau; bảng thu nhập có dòng riêng cho từng nguồn.
### 47f Trung thành và Tâm nguyện (M21f) — đã merge (PR #83)

Duyên phận đã bỏ (người chơi thấy rắc rối).

**Trung thành** 0–100 cho mỗi tướng và mưu sĩ, người mới bắt đầu ở 60. Không ai bỏ đi.

| Mức | Điểm | Tác dụng |
|---|---|---|
| Tận trung | 80+ | Chỉ số +10% |
| Bình thường | 50–79 | Không đổi |
| Bất mãn | 25–49 | Chỉ số −10%, kinh nghiệm −25% |
| Oán hận | dưới 25 | Chỉ số −20%, kinh nghiệm −50% |

- Chỉ số ở đây là sức của Võ lực, Thống suất (trong trận và khi tỉ thí) và chỉ số chức vụ, mưu kế, sứ giả của mưu sĩ. Điều kiện mở nút cây kỹ năng không đổi.
- Thắng trận +4, thua −5, bị thương −10 (mỗi ải thảo phạt tính một trận). Tỉ thí hoặc Đấu trí: thắng +4, thua +2.
- Giữ chức (Tổng tướng, ba chức ở triều, đi theo đạo quân hoặc thảo phạt) +1 mỗi 3 lượt.
- Ngồi không quá 10 lượt: −1 mỗi lượt, không xuống dưới 30. Người đang bị thương không tính.
- Mang món Hiếm trở lên: +5 một lần cho mỗi món, tối đa 10. Lấy lại đồ không bị trừ.
- **Ban thưởng** +10, chờ 8 lượt. Giá: 20 lương thực và 10 gỗ mỗi sao, từ 3★ thêm 5 quặng mỗi sao trên 2.

**Tâm nguyện**: mỗi người một điều cả đời, theo nội tại, thấy ngay từ danh sách Chiêu hiền. Hoàn thành thì trung thành luôn 100.

| Tướng | Nội tại |
|---|---|
| Thắng 5 lần tỉ thí (dưới 3★: dẫn quân thắng 10 trận) | Chiến thần tay đôi, Bất khuất, Thần hành |
| Đạo quân mình dẫn hạ 500 địch | Không thể cản phá, Thiết kỵ, Thợ săn rừng |
| Dẫn quân thắng 10 trận | Tiên phong, Phá trận, Uy chấn, Khích tướng |
| Làm Tổng tướng hoặc dẫn quân xa 25 lượt | Giữ thành, Sinh ra trên núi, Tướng đồn điền |
| Mang một món Sử thi trở lên | Bách bộ xuyên dương, Phúc tướng, Hộ chủ |
| Đạt cấp tối đa | Hồi khí, Danh tướng |

| Mưu sĩ | Nội tại |
|---|---|
| Theo quân thắng 8 trận | Thần toán, Hỏa công sư, Thần cơ |
| Giữ chức hoặc làm quân sư 30 lượt | Liêm chính, Nhân đức |
| Giữ chức Ngoại giao khi ta kết 3 liên minh hoặc hiệp ước | Biện tài, Phú thương |
| Giữ chức Nội chính khi ta xây hoặc nâng 12 công trình | Trị thủy |
| Mang một món Sử thi trở lên | Thiên văn |
| Đạt cấp tối đa | Bác học |
### 47g Dân số và lòng dân (M21g) — đã merge (PR #84)

- **Dân số:** thành chứa 100 dân, mỗi cấp thành thêm 60. Mỗi lượt dân tăng 10 người + 4% số dân tới mức tối đa; có Xóm nhà 2×2 đã xây xong thì 6%. Khi nhà cửa còn trống quá nửa, dân tăng nhanh gấp rưỡi; vượt mức thì 10% số dư bỏ đi mỗi lượt. Cứ 20 dân thì sản lượng +1%, tối đa +20%. Công trình không cần nhân công.
- **Tuyển lính trừ dân:** mỗi đơn vị lấy 20 dân, thiếu dân thì không tuyển được. Mỗi lính hồi lại (ở nhà và các đạo quân Thiên hạ) tốn 1 dân, hết dân thì quân không hồi. Giải tán thì lính còn lại về làm dân.
- **Nhà dân:** 1 ô cỏ, 3 cấp chứa 20 / 35 / 50 dân, xây 1 lượt, 10 gỗ + 4 đá, không tốn phí duy trì, tối đa 4 nhà mỗi cấp thành. Các nhà cùng cấp đã xây xong lấp kín 2×2 ô thì gộp thành Xóm nhà (+50% dân); bỏ Phường 3×3 từ M30f vì khó ghép và chiếm chỗ, bản lưu cũ tự tách thành một Xóm và 5 nhà. Khu đã gộp nâng cấp, di chuyển, phá cả khu một lần; chi phí bằng 4 nhà nhưng chỉ cần một đội thợ. Giới hạn vẫn đếm từng nhà.
- **Lòng dân 0–100**, mỗi lượt tiến 3 điểm tới mức đích = 50 + các nguyên nhân:
  - Thuế Rất nhẹ / Nhẹ / Vừa / Nặng / Rất nặng: lòng dân +25 / +12 / 0 / −15 / −35, sản lượng −30 / −15 / 0 / +10 / +20% (cả 6 loại tài nguyên của công trình khai thác), tốc độ tăng dân 0 / 0 / 0 / −25 / −50%.
  - Chùa, Y quán, Kho lương: +5 mỗi loại. Trạm lính canh: +2 mỗi trạm, tối đa +10 (xây được tối đa 5 trạm, trạm thứ 5 ở thành cấp 5). Thiếu phí duy trì công trình −15, quân đói bỏ trốn −15.
  - Thắng trận giữ nhà +5, hoàn thành chiếu chỉ +5 (cộng dồn tới 10), mất đất −10 (tới −20), bắt lính −1 mỗi đơn vị tuyển (tới −20); mỗi lượt phai 1 điểm. Tuyển từ từ mỗi lượt 1 đơn vị thì gần như không ảnh hưởng, tuyển ồ ạt mới nặng.
  - Chiến tranh −3 mỗi cuộc (tới −12).
  - Vùng đạo tặc nổi lên: −10 lòng dân ngay lập tức, rồi mỗi lượt chưa dẹp thêm −1 vào mức đích (tới −10); dẹp xong thì phần này về 0. Trấn nổi loạn ở giai đoạn Thiên hạ không tính.

| Mức | Từ | Sản lượng | Nổi loạn | Dân |
|---|---|---|---|---|
| An cư | 75 | +5% | −50% | tăng nhanh hơn 50% |
| Bình thường | 50 | 0 | 0 | |
| Bất bình | 25 | −5% | +50% | |
| Oán than | 0 | −15% | ×2 | mỗi lượt 3% bỏ đi |

- Oán than 3 lượt liền thì chắc chắn nổi dậy: một vùng đạo tặc, hoặc một trấn chiếm được ở giai đoạn Thiên hạ. Đếm ngược hiện ở cột thông báo và bảng Dân chúng.
- Nổi loạn tính cho cả vùng đạo tặc và các trấn ở giai đoạn Thiên hạ.
- Số dân trên thanh trên cùng đổi màu theo lòng dân; bấm vào mở bảng Dân chúng (dân số, lòng dân kèm nguyên nhân, chọn thuế).
- Ván lưu cũ vào game với dân đầy chỗ ở và lòng dân 50.

## 48. Đợt 6: Game sống động (M22a–d, 19/12/2026)

Hiệu ứng, hoạt ảnh, âm thanh và tỉ thí mới. Không đổi luật kinh tế hay trận đánh. Làm theo thứ tự a, b, c, d.

### 48a Ăn mừng và bản đồ sống động (M22a) — xong, chờ duyệt

- **Pháo hoa:** công trình xây xong, nâng cấp xong hoặc nhà vừa gộp khu thì nảy lên, bắn pháo hoa 6 giây ngay trên mái, kèm chữ "Hoàn thành!", "Cấp 3!" hoặc tên khu nhà. Nhiều công trình thì bắn cùng lúc, lệch nhau tối đa 1 giây, để người chơi kịp thu nhỏ bản đồ xem những chỗ nào vừa xong. Thành chính và khu nhà bắn to hơn.
- **Lúc bắn:** chỉ sau khi đóng hết trận đánh, báo cáo, sự kiện và chợ đen của đầu lượt. Bản đồ không tự kéo tới công trình.
- **Sản lượng bay lên:** cùng lúc đó, mỗi công trình sản xuất hiện "+12" kèm icon (đúng số ghi trong bảng công trình, chưa tính thưởng chung của cả nước).
- **Đặt đất:** mảnh đất rơi xuống và tung bụi.
- **Dân làng theo lòng dân:** An cư: trái tim. Bất bình: mặt buồn. Oán than: bỏ việc, tụ tập trước cổng thành với dấu giận đỏ. Bình thường: không hiện gì.
- Tắt "Hiệu ứng bản đồ" trong Cài đặt thì tất cả phần này tắt theo.

### 48b Tỉ thí mới (M22b) — đã làm

- Phòng thủ có ba kết quả khi bấm đúng hướng: vòng còn ngoài viền là quá sớm (trúng đòn), vòng nằm trong viền là **né** (không mất máu), vòng đã lọt vào trong viền là **đỡ** (giảm 30% sát thương). Sai hướng hoặc không bấm là trúng đòn. Viền mỏng dần theo sao của tướng.
- **Phản đòn:** né được thì đòn kế tiếp mạnh hơn 30%, không cộng dồn.
- **Đối thủ khác nhau.** Kiếm sĩ nón tre đánh 2 lần liên tiếp: phải né hoặc đỡ cả hai rồi mới được đánh lại; né cả hai vẫn chỉ được một lần phản đòn. Nữ hiệp ra đòn nhanh, Võ sư cầm chùy chậm nhưng đau.

| Đối thủ | Nét riêng | Trúng đòn | Đỡ |
|---|---|---|---|
| Kiếm sĩ nón tre | 2 đòn liên tiếp mỗi hiệp | 12 mỗi đòn | 8 mỗi đòn |
| Nữ hiệp | Vòng thu nhanh hơn 15% | 16 | 11 |
| Võ sư cầm chùy | Vòng thu chậm hơn 25% | 28 | 20 |
| Lão võ sư | 50% số đòn là hư chiêu: mũi tên đổi hướng sau 40% quãng thời gian trước viền. Mượn lực: ta đánh trượt thì đòn kế tiếp của lão ×1,5 | 16 (mượn lực 24) | 11 (17) |
| Thương Lãng Khách | Vùng đánh trúng đổi chỗ mỗi hiệp (trong 20–80% thanh, cách chỗ cũ ít nhất 20%). Thương đâm xuyên: đỡ không giảm sát thương | 18 | 18 |

- **Cửa sổ theo sao 3★ → 6★:** né 0,30 / 0,24 / 0,18 / 0,13 giây; đỡ 0,35 / 0,30 / 0,25 / 0,20 giây. Thống suất và nhịp của đối thủ kéo dài hoặc rút ngắn cả vòng, nên hai cửa sổ này co giãn theo.
- **Phản đòn** mất sau đòn đánh kế tiếp, kể cả khi đánh trượt. Thanh tấn công viền vàng khi đang có phản đòn.
- **Hiệu ứng:** khựng hình 0,09 giây và rung nhẹ khi chí mạng, bóng mờ khi né. Vùng trong của vòng màu xanh lam (đỡ được) hoặc đỏ (thương xuyên qua); chấm đỏ phía trên vòng đếm số đòn liên tiếp.

### 48c Trận đánh và bản đồ Thiên hạ (M22c)

**Phần 1: trận đánh — đã làm**
- **Vị trí chờ:** tướng đứng trước hàng đầu 45 px và luôn cách giữa sân ít nhất 80 px, nên hai tướng không còn lẫn sang quân địch lúc vào trận. Khi lao vào, tướng dừng ở giữa sân chờ địch tới.
- **Dùng kỹ năng:** dải màu của phe quét ngang sân, có chân dung, tên kỹ năng và tên tướng, trận đánh khựng lại 1 giây (x2: 0,8; x4: 0,6). Cả tướng địch cũng vậy.
- **Rung nhẹ** khi pháo nổ, kỵ binh xung kích, tướng ngã. Cài đặt "Rung màn hình" tắt được, tắt luôn phần rung ở tỉ thí.
- **Cờ:** đội vỡ trận vứt cờ bỏ chạy, cờ nằm lại trên sân. Hết trận, bên thua chạy hết, bên thắng giương cờ reo hò.
- **Đội Tinh nhuệ** mang cờ viền vàng suốt trận.
- **Nhạc dồn dập** khi một bên còn dưới 40% quân đang chiến đấu.
- **Sprite tướng cưỡi ngựa** cao 40×51 (trước 40×40), nên lông vũ trên mũ và vũ khí giơ cao không bị cắt; bỏ cờ hiệu vàng của tướng vì nó đè lên mặt.
- Bỏ qua trận thì mọi hiệu ứng này cũng được bỏ qua.

**Phần 2: bản đồ Thiên hạ — đã làm**
- **Một bản đồ:** khi sang giai đoạn Thiên hạ, mọi gia tộc đã về với ta hoặc không còn, nên nút "Ngoại giao" (bản đồ gia tộc) biến mất, chỉ còn bản đồ Thiên hạ.
- **Diễn lại khi mở bản đồ:** những gì đã đổi từ lần xem trước. Cờ các đạo quân đi dọc đường (1,2 giây, cùng lúc), rồi các trấn đổi chủ hạ cờ cũ, kéo cờ mới, màu lãnh thổ loang ra từ thành (1,4 giây). Góc nhìn tự dời để thấy những chỗ đó rồi trở về. Bấm chuột để bỏ qua. Vừa tải game thì chưa có gì để diễn lại.
- **Khói lửa:** khói xám mỏng = trấn sắp bị đánh hoặc dễ nổi loạn; lửa và khói đen = trấn vừa có trận đánh hoặc nổi loạn trong lượt này (được lưu cùng game).
- **Đoàn buôn** (xe bò mang cờ nước xuất phát) chỉ để ngắm: 1 xe cho mỗi 3 con đường an toàn, nhiều nhất 12. Đường an toàn là đường mà cả hai đầu không có khói lửa và không giáp nước đang đánh nhau với họ.
- **Mùa:** nền giấy nhuốm nhẹ, cây cối đổi màu (hoa xuân, lá vàng, tuyết phủ), vài cánh hoa / lá / bông tuyết bay. Mây trôi ngang bản đồ.
- Tắt "Hiệu ứng bản đồ" thì không diễn lại, không có xe, mây; khói lửa đứng yên.

### 48d Giao diện và âm thanh (M22d) — đã làm, chờ duyệt

- **Cửa sổ** hiện dần và lớn nhẹ lên trong 0,12 giây, bấm được ngay. **Số tài nguyên** chạy tới số mới trong 0,5 giây, xanh khi tăng, đỏ khi giảm.
- **Chuyển cảnh:** vào và ra trận đánh, thảo phạt, tỉ thí, đấu trí, bản đồ gia tộc, bản đồ Thiên hạ, menu chính thì màn hình tối đi rồi sáng lại (0,13 + 0,18 giây).
- **Màn ra mắt:** tướng hoặc mưu sĩ 5–6★ về với ta bằng bất cứ cách nào (chiêu hiền, sự kiện, đầu hàng): tia sáng theo màu cấp sao, chân dung lớn, sao hiện từng ngôi, tên và nội tại, 3,4 giây. Bấm để bỏ qua. 1–4★ không có.
- **Thăng tước vị:** dải lụa đỏ giữa màn hình với tên tước vị mới và số ô Quốc sách, 2,8 giây, thay cho thông báo nhỏ ở góc.
- **Âm thanh nền** có thanh âm lượng riêng trong Cài đặt (mặc định 60%), không phụ thuộc "Hiệu ứng bản đồ":
  - Theo mùa: xuân gió nhẹ và suối, chim hót nhiều; hạ ve kêu; thu gió và lá khô; đông gió lạnh, không có chim.
  - Công trình đang thấy trên màn hình: lò rèn và xưởng khí giới, xưởng gỗ, chợ, đền, trang trại và chuồng ngựa chiến, mỏ, bến cá. Phóng gần và ở giữa màn hình thì to, xa thì nhỏ. Mỗi 2–4,5 giây một tiếng, tiếng gõ và chuông thưa hơn (búa xây 12, mỏ 14, lò rèn 16, chuông đền 20 giây mới lặp lại). Công trình đang xây: một tiếng gõ gỗ trầm.
  - Tắt hẳn trong trận đánh và mini game; trên bản đồ gia tộc và Thiên hạ chỉ còn tiếng mùa.
- **Nhạc vương quốc theo mùa:** cùng một giai điệu. Xuân: sáo trúc, nhanh hơn. Hạ: bản cũ. Thu: thang âm buồn, chậm. Đông: chuông nhỏ, thưa, không trống. Ai đã thay `kingdom` bằng nhạc riêng thì vẫn nghe bản đó quanh năm.

## 49. Đợt 7: gameplay lõi

### 49a. Bỏ thảo nguyên, nông trại thành Trang trại (M23a) — đã duyệt

- Lý do: nhiều loại đất khó quản lý, về cuối ván cần nhiều ô cỏ (nhà dân, công trình) mà thảo nguyên giành chỗ trong mảnh.
- Bỏ địa hình Thảo nguyên và Trại ngựa. Phần tỉ lệ của thảo nguyên dồn cho Cỏ (1 → 2), tỉ lệ ruộng / rừng / đồi giữ nguyên. Mùa hạ chỉ còn tăng đồi đá.
- Nông trại lên cấp 3 thành **Trang trại** (tên và hình riêng). Cấp 1–6: 5 / 8 / 11 / 13 / 15 / 18 lương thực; ngựa từ cấp 3: 1 / 2 / 3 / 4 (ô ◆ gấp đôi).
- Ván cũ: ô thảo nguyên thành cỏ (ô ◆ thành ruộng), Trại ngựa thành nông trại cùng cấp trên ruộng.

### 49b. Thưởng khớp đất và đổi mảnh thừa (M23b) — đã duyệt

- **Khớp cạnh:** mỗi cạnh của mảnh vừa đặt chạm ô đất của ta cùng loại cho ngay 1 tài nguyên: ruộng → lương thực, rừng → gỗ, đồi → đá. Cỏ không cho gì. Các ô trong cùng một mảnh không tự khớp nhau. Đặt lại đúng loại đất đang có thì không tính.
- **Đủ vùng 3×3:** mỗi ô lần đầu nằm trong vùng cho thêm 2 (vùng mới 3×3 = 18). Mỗi ô chỉ trả một lần cả ván, phá đi lấp lại không được nữa.
- **Mảnh thừa:** hết lượt, mỗi ô ruộng / rừng / đồi trong mảnh chưa đặt đổi thành 1 tài nguyên. Mảnh đang giữ không đổi.
- Xem trước: cạnh khớp sáng vàng, ô sắp thành vùng được tô vàng, dòng trạng thái ghi "Nhận ngay". Đặt xong số thưởng bay lên từng ô với nốt nhạc cao dần, vùng mới có pháo hoa.
- Đo bằng máy (4 ván × 12 lượt): đặt đại được khoảng 1–3,5 mỗi lượt, chọn chỗ có thưởng cao nhất được khoảng 1–5 mỗi lượt. Máy không nhìn xa nên không lần nào lấp đủ vùng.

### 49c. Chuyện trên bản đồ (M23c) — đã duyệt
- **Hầm ngục chỉ có từ thành cấp 2** (24/12/2026): trước đó dấu mới không ra hầm ngục, hầm ngục giấu dưới đất hoang thành kho báu, hầm ngục có sẵn trong save cũ biến mất mà không tràn cướp.

- **Đất hoang có điểm khám phá, ẩn hoàn toàn** (1 điểm mỗi 16 ô hoang; phần đất thêm khi thôn tính cũng có): kho báu 45%, làng nhỏ 22%, miếu cổ 18%, hầm ngục 15%. Đặt đất trúng thì lộ ra: kho báu nhận ngay, làng và miếu mở sự kiện, hầm ngục nằm lại trên bản đồ.
- **Trên đất của ta** từ lượt 4, cứ 3–5 lượt hiện một dấu: dấu chấm than 45% (5 sự kiện nhỏ), rương báu 30%, hầm ngục 25% (dấu tự hiện không quá một hầm một lúc). Bấm vào để mở. Dấu chấm than và rương tự mất sau 4 lượt; 3 lượt cuối có số đếm. Mỗi loại dấu có tiếng báo riêng khi xuất hiện, kèm vòng sáng lan ra từ dấu; đầu mỗi lượt sau, dấu nào chưa xử lý thì báo lại một lần.
- **Rương báu:** 20–40 tài nguyên thường, 30% ra 8–15 tài nguyên hiếm, 15% ra trang bị; +30% mỗi cấp thành.
- **Hầm ngục:** một tướng (không bắt buộc) và tối đa 5 đơn vị, đi liền trong một lượt. Hết mỗi tầng chọn xuống sâu hơn hay mang đồ về.

| Thành cấp | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| Số tầng (thảo phạt có 1/1/2/2/3/4 ải) | 2 | 3 | 4 | 5 | 6 | 7 |
| Đợt cướp mỗi tầng (thảo phạt 1/1/2/2/3/3) | 2 | 2 | 3 | 3 | 4 | 4 |

- Qua một tầng mỗi đội chỉ hồi 25% quân số. Càng sâu cướp càng nhiều đơn vị, mỗi đơn vị đông thêm 7% mỗi tầng; tầng cuối có thủ lĩnh. Đồ các tầng cộng dồn, tầng sâu nhiều hơn; dọn tới đáy được 1 Bí kíp.
- Thua: mất đồ đã nhặt, mỗi đội còn một nửa quân, tướng bị thương; hầm vẫn còn đó.
- Bỏ mặc 6 lượt: cướp tràn ra thành vùng đạo tặc 3×3, kể cả ở giai đoạn Phân chia thiên hạ (lúc đó đạo tặc không tự nổi lên, chỉ ra từ hầm ngục). Vùng này **khó gấp đôi**: mỗi trận thảo phạt có gấp đôi số đơn vị cướp so với vùng thường cùng thời điểm (tối đa 10 thay vì 5), phần thưởng không đổi. Tràn vào vùng loạn đang có thì cả vùng thành khó; dẹp xong thì hết.
- Trận trong hầm có cảnh nền riêng (tường đá, đuốc, cột); càng sâu càng tối, tầng cuối ánh lửa đỏ. Không tính địa hình và thời tiết.
- Đo bằng máy (luôn đi tiếp): 3 đội nông dân không tướng ở thành 1 qua được tầng 1 và thua ở tầng 2; đội đủ 5 đơn vị có tướng ở thành 1–2 đa số dọn sạch; thành 3 khoảng một nửa; thành 4–6 thường dừng ở tầng cuối.

### 49d. Mở khóa dần (M23d) — đã duyệt

- Ván "Mở dần" bắt đầu chỉ với đất, xây dựng, quân đội. Mỗi phần mở theo lượt, hoặc sớm hơn khi đạt mốc:

| Phần | Lượt | Mở sớm khi |
|---|---|---|
| Tướng sĩ, Chiêu hiền | 3 | có 4 đơn vị lính |
| Sự kiện | 4 | thành cấp 2 |
| Ngoại giao | 5 | có 5 đơn vị lính hoặc thành cấp 2 |
| Dân số, lòng dân, thuế | 6 | có Nhà dân, hoặc dân sắp nổi dậy |
| Tỉ thí, Đấu trí | 7 | có 3 tướng sĩ |
| Quốc sách | 8 | lên tước vị đầu tiên |

- Chiếu chỉ (từ lượt 3), dấu trên bản đồ (từ lượt 4), đạo tặc nổi loạn (từ lượt 8), chợ đen (lượt 8) giữ mốc sẵn có; xưởng rèn, nghiên cứu, kỳ quan vẫn theo cấp thành.
- Phần chưa mở thì **ẩn hẳn** nút và tab. Việc liên quan cũng chưa xảy ra: không sự kiện gia tộc hay tâm nguyện tướng sĩ, không chiếu chỉ đòi việc chưa mở, gia tộc chưa tự tuyên chiến, bảng nhắc cuối lượt và cột thông báo không nói tới.
- Khi mở: nút mới nhấp nháy vài giây, cố vấn nói **một câu** kèm khung vàng chỉ chỗ, không tặng quà. Tự tới chỗ đó thì câu ấy coi như đã nghe. Chiếu chỉ và dấu trên bản đồ cũng có một câu ở lần đầu xuất hiện.
- **Ô "Mở dần cho người mới"** ở màn Ván mới (cạnh cố vấn): bật ở ván đầu; khi một ván đã mở hết thì ván sau mặc định tắt; người chơi đổi thì nhớ lựa chọn. Tắt ô này là không có cả hướng dẫn. Trong ván có nút "Mở hết tính năng" ở Menu.
- **Hướng dẫn còn 6 bước:** chào, đặt mảnh đất, xây nông trại, kết thúc lượt, tuyển lính, chúc lên đường.
- Bản lưu cũ: mở hết.

## 50. Đợt 8: Quản lý quân (M24a–c, 22/12/2026)

Người chơi thấy quản lý quân chưa đủ tầm, nhất là về cuối ván: vài chục đơn vị lẻ, chọn từng đơn vị khi đi thảo phạt, hầm ngục hay lập đạo quân Thiên hạ; tướng chỉ đi kèm. Tham khảo Sengoku Rance: quân gắn với tướng, mỗi tướng một việc mỗi lượt. Đã chốt (22/12): mỗi tướng một bộ, lính từ quân dự bị, mỗi tướng một việc mỗi lượt; tướng địch (bắt, chiêu hàng, tướng có tên) để sau.

### 50a. Bộ của tướng (M24a) — đã làm, chờ chơi thử

- **Mỗi tướng cầm một bộ** gồm các đơn vị lính. Cỡ bộ: 1–2★ 3 đơn vị, 3–4★ 4, 5★ 5, 6★ 6; cứ 5 điểm Thống suất (cả trang bị) thêm 1. Đột phá không đổi sao nên không đổi cỡ.
- **Quân trấn thủ:** đơn vị chưa giao cho tướng nào ở nhà giữ thành. Đầu ván chưa có tướng thì mọi quân là quân trấn thủ, chơi như bây giờ.
- **Giữ nhà** (cướp, xâm lược, sự kiện đánh ở nhà): mọi bộ đang ở nhà cùng quân trấn thủ ra trận như hiện nay, Tổng tướng (hoặc người thay) chỉ huy.
- **Đi đánh gia tộc:** chọn bao nhiêu bộ cũng được; tướng chọn đầu tiên là chủ tướng (dùng kỹ năng và hộ vệ như Tổng tướng hiện nay), các tướng sau là phó tướng: hộ vệ của họ cũng ra trận, nội tại của họ áp cho bộ của mình. Quân không đi ở nhà giữ thành. Thua thì chỉ các bộ đã đi chịu thiệt.
- **Thảo phạt, hầm ngục:** chọn một tướng, cả bộ đi (thay cho chọn từng đơn vị). Đạo quân Thiên hạ: một tướng với bộ của mình (mưu sĩ quân sư giữ nguyên); không còn bảng chọn từng đơn vị.
- **Giao quân:** ở tab Quân đội, mỗi bộ là một nhóm có chân dung tướng, kéo hoặc bấm để chuyển đơn vị giữa các bộ và quân trấn thủ. Tuyển lính chọn luôn bộ nhận (mặc định quân trấn thủ). Tướng chết, bị sa thải hay bỏ đi thì bộ thành quân trấn thủ.
- Tổng tướng vẫn có: người chỉ huy khi giữ nhà và đứng đầu danh sách chọn.
- Đã làm: không có tướng thì thảo phạt / hầm ngục chọn từng đơn vị quân trấn thủ như cũ (tối đa 10 / 5). Hầm ngục nhận cả bộ dù lớn hơn 5. Đi đánh chỉ với quân trấn thủ thì không có tướng chỉ huy. Đạo quân Thiên hạ: bảng lập đạo quân chọn bộ từ bộ cũ và quân trấn thủ, xác nhận thì bộ của tướng đổi theo. Phó tướng ngã (hộ vệ vỡ hoặc chết) thì có thể tử trận như chủ tướng. Sự kiện đánh úp gia tộc vẫn đem cả quân ở nhà.

### 50b. Quân dự bị (M24b) — đã làm, chờ chơi thử

- **Kho dự bị** (`KingdomState.reserve`, lưu): mỗi doanh trại đã xong luyện **4 + 2 × cấp** lính/lượt (× nghiên cứu/chính sách hồi quân), lấy từ dân (thiếu dân thì luyện ít đi). Trần kho = **20 × cấp thành + 10 × tổng cấp doanh trại**. Ván mới có sẵn 20 dự bị.
- **Bù quân** cuối lượt: mọi đơn vị ở nhà (bộ của tướng và quân trấn thủ) lấy dự bị bù đủ, đơn vị yếu nhất trước; không cần doanh trại, chỉ cần còn dự bị. Lính mới làm giảm kinh nghiệm trung bình như cũ. Sau đó doanh trại mới luyện thêm.
- **Thiên hạ:** đạo quân đứng ở trấn của ta vẫn hồi theo tỉ lệ cũ (kinh đô nhanh, trấn khác chậm) nhưng lấy lính từ kho dự bị, sau quân ở nhà.
- **Tuyển mới:** lấy dự bị trước, thiếu thì lấy dân (lòng dân giảm như cũ khi phải lấy dân). Giải tán: lính về kho dự bị (đầy thì về dân).
- **Nuôi:** ~~cứ 10 lính dự bị tốn 1 lương thực/lượt~~ không tốn lương thực (M29a, §55a).
- **Hiển thị:** ô dự bị trên thanh trên cùng cạnh dân số ("dự bị/trần", tooltip +N mỗi lượt).
- Code: `reserve_on` (tắt trong `run_tests.gd`, giữ cách hồi quân cũ cho test cũ), `reserve_cap`, `reserve_training`, `draw_reserve`, `_refill_from_reserve`, `_train_reserve`. Test `tests/test_m24b_reserves.gd`.

### 50c. Mỗi tướng một việc mỗi lượt (M24c) — đã làm, chờ chơi thử

- Việc nhà (giữ tới khi đổi; giao ở bảng Giao quân, mỗi cột tướng có 4 nút Nghỉ / Luyện / Mộ / Tuần):
  - **Luyện quân:** bộ của tướng +15 kinh nghiệm + 2 mỗi điểm Thống suất mỗi lượt, lên tới Tinh nhuệ.
  - **Mộ binh:** +5 + 1 mỗi điểm Thống suất lính dự bị (lấy dân, vượt trần kho được).
  - **Tuần thành:** lòng dân +2 mỗi tướng (tối đa +6), quân giữ nhà phòng thủ +10% mỗi tướng (tối đa 30%).
  - **Nghỉ** (mặc định): tướng bị thương lành thêm 1 lượt mỗi lượt. Tướng bị thương chỉ nghỉ được.
- **Ra trận:** mỗi tướng một trận mỗi lượt (đánh gia tộc, hầm ngục, thảo phạt); lượt đó bỏ việc nhà, lượt sau tự làm lại. Tỉ thí cũng tính là ra trận. Đạo quân Thiên hạ đi vắng nên không có việc nhà.
- Giữ nhà không tính là việc: bị đánh thì ai ở nhà cũng ra trận.
- Bảng nhắc cuối lượt nhắc tướng ở nhà đang nghỉ ("Xem" mở bảng Giao quân). Tab Quân đội ghi việc của từng bộ. Mưu sĩ không có việc.
- Code: `GeneralJobs` (`scripts/generals/general_jobs.gd`), `General.job` / `busy_turn` (lưu), `KingdomState.general_free` / `working_generals` / `set_job` / `_do_jobs` / `patrol_defense` / `patrol_order`, `Spar.Result.BUSY`, `EndTurnReminder.JOBS`. Test `tests/test_m24c_jobs.gd`.

## 51. Đợt 9: Quân có ý nghĩa trong trận (M25a–c, 22/12/2026)

Giữ cốt lõi Đợt 8 (bộ của tướng, quân dự bị, việc của tướng). Không thêm hệ thống mới phải học; chia quân phải có ý nghĩa trong trận, và người chơi có lý do để không bỏ qua mọi trận. Nâng bậc đơn vị, chiến công của bộ và tướng địch có tên để sau.

### 51a. Gộp và tự chia quân (M25a) — đã làm, chờ chơi thử

- **Gộp:** kéo một đơn vị thả lên đơn vị cùng loại đang thiếu quân (trong bảng Giao quân) thì lính chuyển sang cho đủ; đơn vị kia hết lính thì mất, còn thừa thì giữ lại. Kinh nghiệm tính trung bình theo số lính. Nút "Gộp đơn vị thiếu" gộp mọi đơn vị cùng loại trong từng cột (trấn thủ, từng bộ). Chỉ quân ở nhà.
- **Tự chia:** nút "Tự chia" đưa quân trấn thủ cho các tướng còn chỗ, lần lượt từng tướng (tổng tướng trước), mỗi lần lấy đơn vị thuộc hàng (tiền / trung / hậu) bộ đó đang ít nhất, mạnh nhất trước.

### 51b. Trận pháp của bộ (M25b) — đã làm, chờ chơi thử

- Bộ có ít nhất 3 đơn vị tự nhận **một** trận pháp theo thành phần lính (không cần chọn). Trận pháp chuyên được ưu tiên (nhiều đơn vị hơn thắng; hòa thì theo thứ tự dưới), không có mới xét Tam tài:
  - **Thiết kỵ:** ≥ ½ bộ là kỵ binh (không tính kỵ cung): xung kích +25%.
  - **Vạn tiễn:** ≥ ½ bộ bắn xa (cung, nỏ, hỏa khí, kỵ cung): bắn +15%.
  - **Thiết bích:** ≥ ½ bộ là thương / đao thuẫn: phòng thủ +15%.
  - **Tam tài:** đủ tiền, trung, hậu quân: nhuệ khí +2, công cận chiến +5%.
- Có tác dụng ở mọi trận của quân ta (giữ nhà, đánh gia tộc, thảo phạt, hầm ngục, trận sự kiện, Thiên hạ), cho từng đơn vị thuộc bộ có trận pháp. Quân trấn thủ và quân đồng minh không có.
- Cột tướng trong bảng Giao quân chỉ ghi trận pháp đang có (hoặc "Chưa có trận pháp."); không gợi ý còn thiếu gì, người chơi tự ghép theo điều kiện trong Cách chơi (ý người chơi).
- Code: `CorpsFormation` (`scripts/army/corps_formation.gd`), `KingdomState.corps_formation`, áp trong `bless_army`. Test `tests/test_m25b_formations.gd`.

### 51c. Quyết sách giữa trận (M25c) — đã làm, chờ chơi thử

- Chỉ trận lớn: đánh gia tộc, bị gia tộc xâm lược, trận Thiên hạ (công thành, đánh chặn, giữ trấn, trấn nổi loạn). Cướp, trận sự kiện, thảo phạt / hầm ngục và tỉ thí không dừng. Quân địch không có quyết sách.
- Khi đủ điều kiện, mỗi tình huống chỉ có 50% xuất hiện (tung một lần). Mỗi trận tối đa 2 lần, mỗi tình huống một lần. Từ 24/12/2026 trận **không dừng** mà chậm còn 1/4 tốc độ: tướng ta (mưu sĩ nếu tướng đã ngã) thò ra báo tin ở mép dưới chiến trường, bên cạnh là 2 thẻ lệnh có lính diễn lệnh đó (bấm thẻ hoặc phím 1 / 2). Không bấm gì trong 8 giây thì máy chọn, nên người chỉ muốn xem trận không phải làm gì:
  - **Tướng ta đã ngã:** Giữ vững hàng ngũ (toàn quân hồi 2 nhuệ khí) / Báo thù cho tướng (công +25% trong 10 giây, −1 nhuệ khí).
  - **Kỵ binh địch vòng ra sau:** Dựng trận chống kỵ (hàng sau phòng thủ +40% trong 15 giây) / Bắn tập trung (kỵ binh địch phía sau mất 6% lính cho mỗi đơn vị bắn xa của ta, tối đa 30%, và −2 nhuệ khí).
  - **Tiền quân lung lay** (tiền quân còn ≤ 40% nhuệ khí hoặc lính): Tử thủ (tiền quân không mất nhuệ khí 10 giây) / Hậu quân yểm trợ (bắn +30% trong 10 giây).
  - **Quân địch sắp vỡ** (địch còn ≤ 50% lính chiến đấu): Truy kích (công +20% trong 10 giây) / Ép hàng (địch −3 nhuệ khí ngay).
- Lệnh chưa chắc thành (ý người chơi): lựa chọn 1 (an toàn) 85%, lựa chọn 2 (liều) 60% nhưng mạnh hơn 1/3 so với số liệu dưới. Thất bại: không được gì, toàn quân ta −1 nhuệ khí. Tỉ lệ không hiện trên thẻ. Tướng đang cầm quân làm lệnh dễ thành hơn: mỗi điểm Thống suất +1% cho lựa chọn 1, mỗi điểm Võ lực +1% cho lựa chọn 2, tối đa +20%. Lệnh do người chơi chọn mà thành công thì toàn quân +1 nhuệ khí. Kết quả hiện trên một cuộn chiếu viền lụa mở ra phía trên chiến trường, đóng ấn chữ Nôm (đỏ 𢧚 "nên": thành công; đen 𥖖 "vỡ": thất bại). Kết quả trận và kết quả ải thảo phạt / hầm ngục cũng dùng cuộn chiếu này; máy chọn thì chỉ báo một dòng chữ. Cuộn chiếu còn dùng cho:
  - **Mưu sĩ hiến kế:** chân dung mưu sĩ trượt vào từ phía mình, cuộn chiếu màu phe mở ra bên cạnh ghi tên kế (cả ta lẫn địch, trận không dừng; nhiều kế thì lần lượt).
  - **Đấu tay đôi:** cuối trận ghi "<tên tướng> THẮNG" (thách đấu ở ải, hầm ngục và tay đôi trong sự kiện).
  - **Chiếu chỉ của ta:** tuyên chiến, nghị hòa (gia tộc và nước), phong vương chư hầu; đóng ấn đỏ 𤤰 "vua", bấm để bỏ qua.
- Bấm "Bỏ qua tới kết quả" hoặc rút lui: máy chọn thay (ý người chơi). Cài đặt "Luôn để máy chọn quyết sách trong trận" (mặc định tắt). Máy luôn chọn cách thứ nhất (an toàn) với sức 70%.
- Code: `BattleDecision` (`scripts/battle/battle_decision.gd`), `BattleSimulator.decision_side` / `auto_decide` / `pending_decision` / `decide` / `decide_automatically`, `DecisionPanel`, `OrderCard`, `DecreeScroll` (`scripts/ui/`), `kingdom._play_big_battle`. Test `tests/test_m25c_decisions.gd`.

### 51d. Hình ảnh lính trong trận (M27g) — đã làm, chờ chơi thử

Chỉ để đẹp, không đổi luật trận đấu.
- **Đẩy lùi:** khi giáp lá cà, đường giao tranh dịch dần về phía bên đang yếu hơn, theo từng đợt xô tới, xa nhất 120 px. Bên mạnh hơn tính theo quân và nhuệ khí tiền quân, cộng với bên nào mất ít lính hơn trong 4 giây gần nhất, nên thế trận có thể đổi chiều. Trận thảo phạt cũng vậy (tính theo quân còn lại, 70 px).
- Khung hình tướng và lính rộng hơn để vũ khí không bị cắt; vũ khí của lính dài hơn.
- Lính có bóng dưới chân, vệt chém (kiếm, đao thuẫn, sư) hoặc vệt đâm (thương, kỵ), tia lửa khi trúng đòn; súng có lửa và khói đầu nòng, tên có vệt bay và cắm lại trên đất 4 giây.
- Lính bị hạ bay ra khỏi sân (không nằm lại, để sân trống bớt khi hai phe quá đông), bụi tung lên chỗ bị đánh và có vệt khói theo sau.

## 52. Đợt 10: Tướng địch (M26a–b, 22/12/2026)

### 52a. Bắt sống và ngục giam (M26a) — đã merge (PR #99)

- Ta thắng trận mà tướng địch đã ngã: 25% bị bắt, 25% chết, còn lại chạy thoát với vết thương. Ta thua thì như cũ. Áp dụng cho tướng gia tộc, tướng các nước ở Thiên hạ, thủ lĩnh cướp và tướng phản loạn. Không bắt mưu sĩ.
- Số tướng tối đa = 1 + cấp thành (2 … 7 ở cấp 6), Thiên hạ vẫn 12. Bảng Giao quân vẽ lại: quân trấn thủ một cột bên trái, mỗi tướng một hàng bên phải (cuộn dọc) để chứa tới 7 tướng.
- Ngục giam tối đa 3 người; ngục đầy thì tướng bị bắt trốn thoát. Xem ở tab "Ngục" của thành (cạnh Chiêu hiền). Cột thông báo báo tướng mới bị bắt.
- Mỗi lượt thử chiêu hàng mỗi người 1 lần: 30% − 5% mỗi sao + 2% mỗi lượt đã giam + 3% mỗi bậc tước vị, trong khoảng 5–80%. Cần còn chỗ cho tướng. Mỗi lần thử tốn một nửa giá chuộc (làm tròn lên), thành hay không vẫn mất. Người theo ta có lòng trung 30 (Bất mãn).
- Tướng các nước bị bắt hoặc chết: đạo quân của họ có ngay tướng mới cùng số sao. Tướng gia tộc bị bắt: gia tộc trống tướng 5 lượt; thả hoặc chuộc về khi gia tộc chưa có tướng mới thì người đó làm tướng lại.
- Thả: quan hệ với gia tộc / nước đó +10. Chém: gia tộc / nước đó −20, các gia tộc khác −3, quân của họ mất nhuệ khí cho tới khi có tướng mới. Đòi chuộc: họ trả 20 × sao mỗi loại lương, gỗ, đá (từ 4★ thêm quặng, gỗ quý), tướng về nhà.
- Thủ lĩnh cướp và tướng phản loạn chỉ chiêu hàng hoặc chém. Chém thủ lĩnh cướp: cướp yếu đi như khi thắng tay đôi với thủ lĩnh.

### 52b. Tộc trưởng (M26b) — đã merge (PR #100)

- Mỗi gia tộc có tộc trưởng (tên ngẫu nhiên mỗi ván, chân dung lấy từ kho ảnh tướng / mưu sĩ). Hiện ở đầu bảng gia tộc trên bản đồ. Không ra trận.
- Họ nói một câu theo tính cách gia tộc (ôn hòa / hiếu chiến / thương nhân / cô lập; `data/counsel/leaders.json`, 2 câu mỗi loại) khi: ta tuyên chiến, họ tuyên chiến (trong tin quan trọng), nghị hòa / bất tương xâm / liên minh được nhận hoặc bị từ chối (trong hộp thoại), bị thôn tính. Không gọi người chơi là "bạn".
- Thôn tính gia tộc: tỉ lệ xin theo = 30% + quan hệ lúc bắt đầu chiến tranh / 2, trong khoảng 5–80%. Gia tộc hiếu chiến → tướng, các tính cách khác → mưu sĩ. Sao theo sức tối đa của gia tộc: yếu 2★, vừa 3–4★, mạnh 5★. Ta chọn Nhận / Từ chối; không còn chỗ thì không nhận được. Không xin thì tộc trưởng nói lời từ biệt rồi rời đi. Chỉ khi ta tự thôn tính (không áp dụng khi gia tộc về tay đồng minh hay lúc vào Thiên hạ).

## 53. Đợt 11: Con tin, quân công, trận và thiên hạ (M27a–g, 23/12/2026)

Thứ tự đã chốt (người chơi đưa con tin / cống nạp lên đầu):

| Milestone | Nội dung |
|---|---|
| M27a | Con tin và cống nạp hai chiều |
| M27b | Chiến công của bộ + đặc tính đơn vị lão luyện |
| M27c | Thời tiết đổi giữa trận + màn ăn mừng sau trận lớn |
| M27d | Hội đồng chư hầu ở Thiên hạ |
| M27e | Sự kiện thiên hạ lớn |
| M27f | Bộ trang bị |
| M27g | Ngày đêm + lễ hội |

Đã chốt cho M27b (chi tiết ở §53b): chiến công gắn với bộ của tướng (tên hiệu theo thành phần lính, +nhuệ khí cả bộ; mất khi tướng tử trận / rời đi hoặc bộ bị diệt sạch); đơn vị lên Tinh nhuệ chọn 1 trong 2 đặc tính theo loại lính (dấu chấm than ở tab quân); gộp hay bổ sung lính làm tụt cấp vẫn giữ đặc tính (gộp thì giữ đặc tính của đơn vị đông lính hơn).

### 53a. Con tin và cống nạp (M27a) — đã merge (PR #101)

Ta đòi gia tộc yếu cống nạp (M18c, `Tribute`):
- Họ chịu nộp thì hàng không đến ngay mà vào cuối lượt (`Hostages.promised`).
- Lúc đó họ có thể gửi tướng hoặc mưu sĩ của họ sang làm con tin thay hàng: 40%, ôn hòa / cô lập +10%, hiếu chiến / thương nhân −10%; gia tộc không có ai thì nộp hàng.
- Đầu lượt sau hiện cửa sổ: **Nhận con tin** (vào ngục, ngục đầy thì không nhận được) hoặc **Đòi hàng cống** (họ nộp hàng, quan hệ −10).
- Con tin trong ngục như tù binh thường (chiêu hàng, thả, đòi chuộc, chém); chừng nào còn giữ, gia tộc đó không tuyên chiến với ta. Ô tướng / mưu sĩ của họ bỏ trống như khi tử trận.
- Ngục giam được cả mưu sĩ (chiêu hàng thì thành mưu sĩ của ta). Thắng trận, mưu sĩ của gia tộc / đạo tặc thua trận bị bắt sống 12% (tướng 25%).
- Chém con tin: quan hệ với họ thêm −25, mọi gia tộc khác thêm −7.

Gia tộc mạnh đòi ta cống nạp (sự kiện `tribute_demand`), họ chỉ định người làm con tin: người nhiều sao nhất đang ở nhà, không phải Tổng tướng. Ba lựa chọn:

| Lựa chọn | Tài nguyên | Quan hệ | E dè của họ | Lòng dân | Hòa bình |
|---|---|---|---|---|---|
| Nộp cống | 20% lương thực, gỗ, đá (ít nhất 10 mỗi loại); 10% khoáng sản, gỗ cứng, ngựa | +10 | −5 | −5 | 10 lượt |
| Gửi con tin | Không | +10 | −15 | −12 | Chừng nào còn giữ con tin |
| Khước từ | Không | −20 | — | — | 40% họ tuyên chiến |

- Không còn người họ chỉ định ở nhà (đi đánh, làm Tổng tướng...) thì nút Gửi con tin bị khóa.
- Con tin của ta ở lại tới khi ta chuộc về (tab Ngục trong thành): chỉ chuộc được sau 10 lượt làm con tin, giá như tiền Đòi chuộc tù binh theo sao, về thì trung thành còn một nửa so với lúc đi. Còn giữ thì họ không động binh.
- Mỗi lần bấm kết thúc lượt có nhắc "X vẫn đang làm con tin ở Y" (bảng nhắc việc), hộp thoại tuyên chiến cảnh báo con tin sẽ bị giết.
- Ta tuyên chiến với gia tộc đang giữ con tin: con tin bị giết (báo trong tin quan trọng).
- Gia tộc đó bị thôn tính (bởi ta hay gia tộc khác): con tin về nhà ngay nếu còn chỗ, không thì được thả tự do, đón về miễn phí ở tab Ngục.

### 53b. Chiến công của bộ và đặc tính lão luyện (M27b) — đã merge (PR #102)

**Danh hiệu (đi theo tướng):**

| Bậc | Trận thắng cùng bộ | Thưởng cho cả bộ |
|---|---|---|
| 1 "… doanh" | 5 | +1 nhuệ khí |
| 2 "… quân" | 15 | +2 nhuệ khí, mở bước 2 đặc tính |
| 3 "… thiên quân" | 30 | +3 nhuệ khí, +1 công / thủ (và bắn), mở bước 3 |

- Một trận thắng tính cho mọi tướng có đơn vị của bộ mình trong trận. Ở Thiên hạ, đơn vị trong một đạo quân thuộc về tướng nắm đạo quân đó (danh hiệu, nhuệ khí và bước đặc tính đều theo tướng này); giải tán đạo quân thì về lại bộ cũ.
- Tên đặt lúc lên bậc 1 theo loại lính đông nhất (ít nhất nửa bộ): Thiết Kiếm, Trường Thương, Đằng Bài, Long Kỵ, Thần Tiễn, Cường Nỏ, Hỏa Lôi, Phi Kỵ, La Hán; còn lại là Hổ Báo.
- Mất hết khi tướng tử trận, bị sa thải, đi làm con tin, hoặc sau một trận bộ không còn đơn vị nào. Người chơi tự rút quân ra thì vẫn giữ.

**Đặc tính:** đơn vị lên Tinh nhuệ chọn 1 trong 2 hướng (dấu ! ở tab Quân đội, nhắc khi kết thúc lượt). Bước 1 có ngay; bước 2 / 3 khi tướng giữ bộ có danh hiệu bậc 2 / 3. Tụt cấp vẫn giữ; gộp thì giữ hướng của đơn vị đông hơn.

| Loại | Hướng A (bước 1 / 2 / 3) | Hướng B (bước 1 / 2 / 3) |
|---|---|---|
| Kiếm | Cuồng chiến: công +3 / công +3 / mỗi đơn vị địch vỡ trận +8 nhuệ khí | Kiên giáp: thủ +3 / thủ +3 / không mất nhuệ khí khi tướng ngã hay trúng mưu kế địch |
| Thương | Phá kỵ: giảm 30% xung kích địch / thêm 30% / +50% sát thương lên kỵ binh | Tiến thương: công +3 / thủ +2 / xung kích +6 |
| Đao thuẫn | Thuẫn tường: giảm 25% sát thương tên đạn / thêm 25% / không dính hỏa công | Đột trận: công +3 / phá 15% phòng thủ / mỗi đơn vị địch vỡ: cả hàng trước +5 nhuệ khí |
| Kỵ binh | Trọng kỵ: xung kích +25% / +25% / đơn vị trúng xung kích mất 8 nhuệ khí | Khinh kỵ: bọc hậu sớm 2 giây / thêm 2 giây / hàng bị bọc hậu mất 10 nhuệ khí |
| Cung | Bách bộ: bắn +3 / bắn +3 / mỗi loạt +25% sát thương | Tốc xạ: nạp nhanh 15% / thêm 15% / bắn ngay một loạt lúc vào trận |
| Nỏ | Xuyên giáp: phá 15% giáp / thêm 15% / trúng tên mất 2 nhuệ khí mỗi loạt | Liên nỏ: nạp nhanh 15% / thêm 15% / mưa, gió, sương không làm giảm sát thương |
| Hỏa khí | Pháo thủ: mỗi loạt +20% / thêm 20% / trúng đạn mất 5 nhuệ khí | Tinh binh: thủ +3 / công +3 / thêm một loạt bắn |
| Kỵ cung | Du kích: bắn +3 / bắn thêm 1 loạt trước khi xông vào / xung kích không bị chặn | Xạ kỵ: nạp nhanh 15% / bắn +3 / chỉ bắn, không xông vào |
| Võ tăng | Kim cương: thủ +3 / thủ +3 / không vỡ trận 15 giây đầu | La hán: công +3 / công +3 / mỗi đơn vị địch vỡ +10 nhuệ khí |


### 53c. Thời tiết đổi giữa trận và khải hoàn (M27c) — đã merge (PR #103)

**Thời tiết đổi giữa trận**
- 35% số trận có thời tiết đổi, tối đa một lần, vào giây 20–45, sang một thời tiết khác có trong mùa. Không báo trước; trận kết thúc sớm hơn thì thôi.
- Hiệu lực đổi ngay: bắn, xung kích, hỏa công, hồi nhuệ khí theo thời tiết mới (§47b). Sương mù tan sau 20 giây kể từ lúc kéo tới.
- Hình: bầu trời, mặt đất và hạt mưa / tuyết chuyển dần trong 3 giây; một dòng báo trên chiến trường, biểu tượng ở góc trên đổi theo.
- Áp dụng cho mọi trận của vương quốc và Thiên hạ, trừ các chặng viễn chinh (thời tiết cố định cả chặng).

**Khải hoàn** (chỉ là màn diễn, không thưởng, không lựa chọn)
- Khi: tự tay thôn tính một gia tộc; hạ kinh đô diệt một nước; thắng khi địch đông từ 1,5 lần quân ta và có ít nhất 100 lính.
- Đoàn quân vừa thắng (tướng, mưu sĩ, tối đa 4 đơn vị) diễu hành dưới pháo hoa khoảng 5 giây, bấm để bỏ qua, rồi tới báo cáo trận.

### 53d. Chư hầu sớm và hội đồng chư hầu (M27d) — đã merge (PR #104)

Mục tiêu: có chư hầu ngay từ đầu giai đoạn Thiên hạ và có lý do để giữ họ, thay vì chinh phục hết rồi mới phong vương.

**Hai đường có chư hầu sớm**
- **Xin bảo hộ:** một nước giáp ta (hoặc giáp nước đã quy phục ta), yếu hơn ta, ngoài khối chống ta, đang chiến tranh với một nước giáp ranh mạnh từ 1,5 lần, có 10% + 1% mỗi điểm Ngoại giao (chức Ngoại giao) mỗi lượt xin che chở. Nhận thì họ quy phục (§38) và ta chiến tranh với kẻ uy hiếp họ. Không xin khi ta đang có hiệp ước với kẻ đó. Mỗi lượt nhiều nhất một nước, chung cửa sổ với quy phục.
- **Đòi xưng thần:** nút ở bảng ngoại giao, mưu sĩ đi sứ (vắng 1 lượt), chỉ với nước giáp ta hoặc giáp nước quy phục. Khả năng (hiện từng yếu tố trước khi gửi, tối đa 80%): 25% × (sức ta / sức họ − 1), trong ±40%; +12% mỗi trấn họ đã mất (tối đa 36%); quan hệ × 0,2%; +2% mỗi điểm Ngoại giao của sứ giả; +10% khi đang bị uy hiếp; −20% khi ở trong khối; −8% mỗi nước đã quy phục ta. Bị từ chối: quan hệ −15, 5 lượt sau mới đòi lại.

**Tầm cai trị:** ta tự cai quản tốt tối đa 8 trấn chiếm được. Mỗi trấn vượt mức làm mọi trấn tự cai quản thu ít đi 5% (tối đa 50%) và nổi loạn thêm 0,3%. Trấn trong vùng có chư hầu phong vương không tính.

**Thâm niên:** phụng sự đủ 5 / 15 / 30 lượt thì lên bậc Phiên thần / Phên dậu / Trụ cột: cống nạp +25% / +50% / +100%, đạo quân +10% / +20% / +30% lính, trung thành +5 và cho vương quốc một lợi ích riêng:

| Nước | Lợi ích ở bậc 1 / 2 / 3 |
|---|---|
| Xích Viêm | tấn công cận chiến +2 / 4 / 6% |
| Bắc Mạc | xung kích +5 / 10 / 15% |
| Thương Lan | cung nỏ +3 / 6 / 10% |
| Hoàng Thổ | hỏa khí +4 / 8 / 12% |
| Tử Vân | nhuệ khí +1 / 2 / 3 |
| Thanh Khâu | phòng thủ +2 / 4 / 6% |
| Hắc Phong | tốc độ bổ sung quân +5 / 10 / 15% |
| Bạch Ngọc | mọi sát thương +1 / 2 / 4% |

**Trung thành cho mọi chư hầu** (thay luật "vua phong không bao giờ phản" ở §38): vua ta phong giữ nguyên trung thành họ có khi còn là tướng (hiện trên thẻ và phần xem trước lúc phong), nước xin bảo hộ, xưng thần hay quy phục đều bắt đầu 50; tăng giảm như §38, đều thăm hỏi được. Về 0 thì ly khai; vua ta phong ly khai thì nước cũ dựng lại với các trấn ta đang giữ trong vùng, đạo quân ta ở đó phải lui (nếu ta không còn giữ kinh đô cũ thì các trấn về tay phiến quân). **Kéo bè:** từ hai chư hầu dưới 25 trung thành, mỗi lượt 15% hai người thấp nhất cùng nổi dậy; các lượt trước đó có tin họ ngầm qua lại.

**Hội đồng:** lần đầu sau khi có chư hầu 3 lượt, rồi 8 lượt một kỳ. Một vua (hai vua khi có từ 3 chư hầu) dâng thỉnh cầu, ta phải chọn cách xử lý; mỗi lựa chọn ghi rõ giá và trung thành thay đổi. Mỗi vua có tính cách: Trung hậu (bị từ chối giảm một nửa), Tham tài (ơn +25%), Hiếu chiến, Đa nghi (từ chối ×1,5, ơn −25%); tính cách cũng quyết định họ hay xin gì.

| Thỉnh cầu | Lựa chọn (trung thành trước khi tính tính cách) |
|---|---|
| Xin tiền lương | Ban đủ +12 / ban một nửa +5 / khước từ −8 |
| Xin miễn cống | Miễn 8 lượt +14 / giảm nửa 8 lượt +6 / khước từ −6 |
| Xin cứu viện (đang bị đánh hoặc hao quân) | Gửi lương, binh khí: quân đầy lại và thêm một đạo, +12 / để tự lo −10 |
| Tranh chấp ranh giới (với chư hầu khác) | Xử cho một bên: +10 / −10 / bồi thường cả hai +4 |
| Xin cùng xuất chinh | 8 lượt mọi chư hầu dám đánh nước đó khi mạnh 1,4 lần (thường 2 lần), +8; ta tuyên chiến nếu chưa đánh / chưa phải lúc −4 |
| Dâng lễ vật (từ 70 trung thành) | Nhận sản vật (6 lượt cống) +2 / nhận một tướng hoặc mưu sĩ 3–4 sao +2 / trả về +8 |
| Tố giác (chư hầu dưới 40) | Khiển trách: −6, không kéo bè được 8 lượt, người tố +6 / vỗ về: tốn tài nguyên, +14, người tố −3 / bỏ ngoài tai −5 |

### 53e. Sự kiện thiên hạ (M27e) — đã merge (PR #107)
**Người chơi chốt:** đủ bốn loại; cách nhau 8–12 lượt, lần đầu sớm nhất 6 lượt sau khi vào Thiên hạ; chọn một lần trong bảng rồi hành động trên bản đồ. Việc quốc gia đại sự nào cũng có tỉ lệ thất bại, nhưng không hiện tỉ lệ cho người chơi. Mưu sĩ giúp tăng cơ hội ở vài lựa chọn.

**Thiên tai** (một vùng 5 trấn, kể cả đất ta):
- Đại hạn (Hạ, Thu, 4 lượt): không sản lượng, đồn trú không hồi. Lũ lớn (Xuân, Hạ, 3 lượt): đường trong vùng bị cắt, sản lượng còn nửa. Dịch bệnh (mọi mùa, 4 lượt): đồn trú và đạo quân ở đó mất 6% lính mỗi lượt.
- Đất ta: mở kho cứu tế (tốn lương, sớm hết 2 lượt, +lòng dân) hoặc để dân tự lo (−lòng dân, dễ nổi loạn hơn).
- Nước khác: gửi cứu trợ (quan hệ +15; 15% đoàn xe bị cướp), đón dân chạy nạn (+dân, tốn lương; 15% kèm mầm bệnh) hoặc bỏ qua. Không có lựa chọn thừa cơ đánh; muốn đánh thì tuyên chiến như thường.

**Tranh ngôi** (5 lượt): vua một nước AI còn từ 3 trấn, hoặc vua một chư hầu của ta, băng hà. Nước đó ngừng xuất quân, đồn trú −25%. Ủng hộ Thái tử 60%, Hoàng thúc 40% (thắng thì trả ơn thêm vật tư), gửi vật tư +15%, hoặc đứng ngoài. Chọn đúng: quan hệ +30 và bất tương xâm 15 lượt (chư hầu: trung thành +20). Chọn sai: quan hệ −20, chư hầu thì cả trung thành −20.

**Đại hội tỉ võ:** cử một tướng, 8 người đấu loại, người chơi tự đấu cả ba vòng, càng về sau càng khó. Vô địch: một món Huyền thoại, tướng +trung thành và EXP, quặng, gỗ cứng, ngựa mức vừa. Thua giữa chừng vẫn có EXP. Hai đại hội cách nhau ít nhất 25 lượt.

**Ngọc tỉ truyền quốc** (một lần một ván): lộ ra ở một trấn bất kỳ trên cả bản đồ. Ai chiếm trấn thì đếm lại từ đầu, giữ 10 lượt liền thì được (người chơi tăng từ 5: sự kiện dài hơi, như giữ Kyoto trong Shogun 2); có thể vào tay Man tộc.
- Ta được: mọi chư hầu +20 trung thành, nổi loạn −20%, khả năng chiêu hàng +10 điểm phần trăm. Trấn của chư hầu tính là của ta.
- AI được: chư hầu ta −20 trung thành, hồi dần còn −10; nổi loạn +20% trong 10 lượt, phai dần về 0.
- Man tộc được: các đạo man tộc mạnh thêm 10%.
- Mất trấn giữ ngọc tỉ thì mất tác dụng, người chiếm đếm lại 10 lượt.

**Giặc ngoài cõi** (đồng hồ riêng, chạy song song sự kiện khác):
- Từ lượt 15 của Thiên hạ, cứ 8 lượt xét một lần: 25%. Lúc xét còn từ 2 đạo trên bản đồ thì +20%, cộng dồn mỗi lần; sạch man tộc thì về 25%.
- Mỗi đợt 2–3 đạo, mỗi đạo mạnh hơn 20% đạo mạnh nhất của AI. Báo trước một lượt: mũi tên đỏ từ ngoài bản đồ vào trấn sắp bị đánh. Chiếm xong đóng lại 2 lượt rồi mới đánh trấn khác, cũng báo trước. Trên bản đồ tối đa 6 đạo.
- Kêu gọi chung sức: từng nước tự quyết, 30% + quan hệ + Ngoại giao của mưu sĩ; nhận lời thì đình chiến với ta và đánh man tộc trước. Thất bại thì hết đợt này mới gọi lại được.
- Mua chuộc: trả nhiều vật tư, 70% thành công, hỏng mất nửa. Thành công thì man tộc tránh đất ta 6 lượt; mọi nước khác −10 quan hệ, chư hầu −10 trung thành.
- Phá một đạo có chiến lợi phẩm. Giải phóng trấn của nước khác: trả lại (quan hệ +25) hoặc giữ.

**Mưu sĩ giúp sức:** chọn một mưu sĩ rảnh đi lo việc, vắng 2 lượt; bảng chỉ ghi chỉ số cần dùng và điểm của từng người. Mỗi điểm +2 điểm phần trăm (tối đa +30), tính cả trung thành và trang bị như các việc sứ giả khác. Không cử ai thì chỉ có tỉ lệ gốc.
- Ngoại giao: kêu gọi chung sức, mua chuộc Man tộc.
- Mưu lược: ủng hộ Thái tử / Hoàng thúc; ly gián Man tộc (lựa chọn thêm: gốc 25%, thành công thì các đạo đánh lẫn nhau, mỗi đạo mất 25% quân; thất bại thì chúng nhắm đất ta trước).
- Nội chính: gửi cứu trợ, đón dân chạy nạn (mỗi điểm bớt 1 điểm phần trăm rủi ro).
- Không dùng mưu sĩ: tỉ võ (tài của tướng và tay người chơi), ngọc tỉ (quân đội), mở kho cứu đất mình (luôn thành công).

**Chia việc:** M27e-a khung sự kiện, thiên tai, tranh ngôi, tỉ võ; M27e-b Man tộc và ngọc tỉ.

**Chi tiết khi làm phần a:**
- Mỗi lần chỉ một sự kiện, không trùng loại liền nhau. Người mang tin chạy vào điện báo (hoạt cảnh), rồi mới mở bảng chọn. Vùng đang có chuyện sáng trên bản đồ Thiên hạ tới khi hết.
- Vùng có một trấn của ta trở lên tính là đất ta. Mở kho: 100 lương mỗi trấn của ta trong vùng. Cứu trợ: 300 lương, 100 gỗ (chư hầu: trung thành +10 thay cho quan hệ). Đón dân: 200 lương, +80 dân; mầm bệnh gây dịch 2 lượt ở đất nhà.
- Đất nhà gặp thiên tai: hạn hán mất nửa lương nông trại, lũ mất một phần tư, dịch mất thêm 3% dân mỗi lượt. Hạn hán và dịch: quân đóng trong vùng không hồi.
- Để dân tự lo: trấn chiếm được trong vùng dễ nổi loạn gấp 1,5 lần tới khi hết thiên tai.
- Tranh ngôi: vật tư gửi thêm là 90 lương, 90 gỗ, 60 đá; Hoàng thúc trả 120 / 120 / 80 và 40 khoáng sản. Chư hầu chỉ đổi trung thành ±20. Cơ hội cao nhất 95%.
- Đánh nhau khi tranh ngôi: ủng hộ một bên thì ta (cả chư hầu) và nước đó đình chiến tới khi có vua mới, lệnh đánh nhau bị hủy; giúp sai người thì chiến tranh tiếp tục. Đứng ngoài thì vẫn đánh được. Nước AI khác đánh họ như thường. Nước đó mất giữa chừng: có tin báo, vật tư đã gửi coi như mất. Lúc ngôi bỏ trống, nước đó không tuyên chiến, không xin quy phục.
- Tỉ võ: ba vòng máu đối thủ 100 / 120 / 140, sát thương ×1 / ×1,1; chung kết đối thủ đánh hai đòn, có đòn giả. Độ khó theo vòng, không theo sao của tướng. Vô địch thêm 60 khoáng sản, 60 gỗ cứng, 60 ngựa, trung thành +15.

**Chi tiết khi làm phần b:**
- Man tộc đến từ mép bản đồ, mỗi đạo nhắm một trấn gần mép, không bao giờ nhắm thẳng kinh đô ta. Muốn đánh kinh đô, chúng phải đang giữ trấn kề bên. Man tộc không hồi quân. Đạo thua trận mà còn dưới 40% quân thì rút hẳn, tính là ta phá được đạo đó.
- Kinh đô một nước rơi vào tay Man tộc thì nước đó chưa mất, vẫn sống bằng các trấn còn lại; hết trấn mới mất nước.
- Bảng đối phó mở khi Man tộc xuất hiện, và mở lại được bằng nút "Đối phó Man tộc" trong màn hình Thiên hạ. Mỗi cách dùng một lần mỗi đợt; đợt mới tới thì dùng lại được.
- Kêu gọi: quan hệ cộng nửa điểm phần trăm mỗi điểm. Đình chiến kéo dài tới khi hết Man tộc trên bản đồ. Nước nhận lời còn chặn đánh Man tộc giúp trấn ta như đồng minh.
- Mua chuộc: 540 lương, 540 gỗ, 360 đá, 60 khoáng sản, 60 gỗ cứng, 60 ngựa. Mỗi đạo bị phá: 100 lương, 100 gỗ, 60 đá, 30 khoáng sản, 30 ngựa. Trả trấn cho chư hầu thì +15 trung thành thay cho quan hệ.
- Ngọc tỉ là một loại sự kiện trong đồng hồ chung, không lộ ra ở kinh đô ta. Nổi loạn ±20% là nhân với khả năng sẵn có. Trấn đổi chủ thì lượt đó không tính. Phiến quân không nắm được ngọc tỉ. Quân AI thèm trấn có ngọc tỉ hơn trấn thường.

### 53f. Bộ trang bị (M27f) — đã merge (PR #108)
Mỗi bộ 3 món, mỗi ô một món. 2 món có hiệu ứng nhỏ, 3 món thêm hiệu ứng riêng. Đồ Hiếm và Sử thi luôn thuộc một bộ thường (ngẫu nhiên khi rơi, rèn, ghép, chợ đen; người chơi chọn không có cách săn riêng). Bộ thường của tướng chỉ có 4 để dễ gom.

| Bộ | 2 món | 3 món |
|---|---|---|
| Thiết Kỵ (tướng) | Cận vệ xung kích +10% | Vòng sườn nhanh hơn 1,5 giây, đòn vòng sườn +25% |
| Trấn Thủ (tướng) | Phòng thủ toàn quân +3% | Giữ thành, giữ trấn: toàn quân hồi 1 sĩ khí mỗi 5 giây, không quá mức đầu trận |
| Hổ Uy (tướng) | Tấn công toàn quân +3% | Kỹ năng tướng mạnh hơn 30% |
| Thần Xạ (tướng) | Sát thương bắn +3% | Cung, nỏ nạp tên nhanh hơn 15% |
| Hiền Thần (Nội chính) | Sản lượng +3% | Xây và nâng cấp nhanh hơn 1 lượt, ít nhất 1 lượt |
| Thuyết Khách (Ngoại giao) | Quà tặng thêm 10% quan hệ | Giá mua bán tốt hơn 5%, đi giúp sự kiện thiên hạ về sớm 1 lượt |
| Quỷ Mưu (Quân sự) | Mưu kế dễ thành hơn 3% | Mưu kế đầu tiên thất bại trong trận được thử lại |
| Võ Thánh: Thanh long đao, Thiết lân giáp, Hổ phù Tín Lăng | Võ lực, Thống suất +2 | Không thể tử trận, sĩ khí toàn quân +5, kỹ năng mạnh hơn 50%, đấu solo +10% công và thủ |
| Ngọa Long: Quạt lông Ngọa Long, Bát quái đạo bào, Hòa thị bích | Cả ba chỉ số +2 | Giữ chức nào cũng được: dân tăng nhanh hơn 20%, lòng dân +5, ngoại giao +5%; mưu kế dùng 2 lần mỗi trận, trừ mưu kế mở trận |

- Ý của bộ huyền thoại: người mặc gần như toàn năng, việc gì cũng làm tốt.
- Võ Thánh cứu cả khi thua đơn đấu hay bị phục kích: chỉ bị thương. Trong tỉ thí và tỉ võ: gây thêm 10%, nhận ít hơn 10%.
- Ngọa Long chỉ cần mưu sĩ rảnh ở triều (không bị thương, không đi vắng). Không cộng quá 2 lần với Thâm mưu.
- Hiệu ứng quân đội tính theo tướng chỉ huy trận, không tính phó tướng (trừ phần cận vệ và không tử trận).
- Món huyền thoại "Ngọc tỷ truyền quốc" đổi tên thành Hòa thị bích để khỏi trùng sự kiện ngọc tỉ. Save cũ: đồ Hiếm, Sử thi được gán bộ theo số thứ tự món.

### 53g. Ngày đêm (M27g, phần 1) — đã merge (PR #109)
Một lượt là một ngày: làm việc ban ngày, bấm Kết thúc lượt thì đêm xuống, sáng ra là lượt mới. Chỉ để đẹp, không ảnh hưởng luật chơi.

- **Trong lượt**, trời đổi theo số mảnh đất còn trên tay: đủ 3 mảnh là sáng sớm, còn 2 là trưa, còn 1 là chiều, hết mảnh là hoàng hôn và nhà lên đèn. Không chạy theo đồng hồ để người chơi không bị giục. Công trình đang xây hoặc ngừng hoạt động không lên đèn.
- **Chuyển lượt** khoảng 2 giây: đêm xuống 0,7 giây (dân về nhà), nửa đêm 0,5 giây hiện trăng sao và "Lượt 13 · Mùa Xuân" (lượt mới tính ở đây), bình minh 0,8 giây quét từ trái sang phải, gà gáy. Bấm chuột hoặc phím bất kỳ để tới sáng ngay.
- **Sang mùa:** hoa, tuyết của mùa mới rơi cùng bình minh, không hiện thêm bảng tên mùa.
- **Có địch hoặc cướp đánh tới:** trời dừng ở lúc tờ mờ, tù và nổi lên, đuốc áp tới từ hướng của địch, rồi vào trận.
- Lễ thăng tước vị xảy ra trong đêm thì đợi tới sáng mới hiện.
- Chỉ có ở bản đồ vương quốc; bản đồ thiên hạ giữ màu bình thường.
- Cài đặt có ô "Ngày đêm" để tắt hẳn.

### 53h. Lễ hội (M27g, phần 2) — đã làm, chờ chơi thử
Mỗi năm (12 lượt) hai hội: **Tết Nguyên Đán** ở lượt đầu mùa xuân, từ năm thứ hai (lượt 13, 25, ...); **Trung Thu** ở lượt giữa mùa thu (lượt 8, 20, ...). Có chiến tranh vẫn mở hội. Sự kiện ngẫu nhiên "Lễ hội mùa" đã bỏ.

Đầu lượt chọn một trong ba, giá nhân theo cấp thành; hoặc "Để dân tự vui": miễn phí, +2 lòng dân.

| Hội | Lựa chọn | Giá × cấp thành | Tác dụng |
|---|---|---|---|
| Tết | Khao dân | 25 lương thực | +8 lòng dân, mỗi lượt phai 1 |
| | Khao quân | 20 lương thực, 10 gỗ | Quân ta +3 nhuệ khí trong 3 lượt |
| | Lì xì tướng sĩ | 20 lương thực, 20 gỗ | Mọi tướng và mưu sĩ +4 trung thành |
| Trung Thu | Rước đèn | 20 lương thực, 15 gỗ | Dân tăng gấp đôi trong 3 lượt |
| | Hội võ | 15 gỗ, 15 đá | Cử một tướng rảnh lên võ đài, thắng nhận một món Hiếm (thành từ cấp 5: Sử thi) |
| | Mời sứ giả | 25 lương thực, 10 gỗ | Quan hệ +4 với gia tộc giáp ranh (Thiên hạ: các nước) không đang đánh nhau với ta |

- **Hội võ:** tự tay đánh bằng màn tỉ thí, hoặc để tướng tự đấu, dễ thua hơn: 20% + 2% mỗi điểm Võ lực, tối đa 55% (không hiện cho người chơi). Thắng thua đều có kinh nghiệm như tỉ thí, không tính thời gian nghỉ tỉ thí, tướng hết việc trong lượt đó.
- **Hình ảnh:** ngày hội, thành và nhà treo đèn lồng, dân tụ trước thành; Tết có chậu đào, chậu mai; Trung Thu có đèn ông sao và trẻ con cầm đèn. Đêm hội dài thêm 2,4 giây: Tết bắn pháo hoa (không trăng), Trung Thu trăng tròn và đèn trời. Bấm để bỏ qua; tắt "Ngày đêm" thì không có đêm hội.

## 54. Đợt 12: Công trình có đất diễn

Lý do: gỗ và đá không có khoản chi đều nào. Đo trên save thật: lượt 27 dư khoảng 80 gỗ, 74 đá mỗi lượt; lượt 146 dư 337 gỗ, 374 đá mỗi lượt.

### 54a. Phí duy trì có vật liệu (M28a) — đã làm, đã chơi thử
- Mỗi cấp từ cấp 3 trở lên tốn thêm 3 gỗ, 3 đá mỗi lượt (cấp 6: 12 gỗ, 12 đá; trước M29c là 2). Nhà dân và thành chính không tốn.
- Công trình quân sự từ cấp 3 tốn thêm: Doanh trại 1 khoáng sản; Xưởng rèn, Võ trường 2 khoáng sản; Trại bắn tên 2 gỗ cứng; Chuồng ngựa chiến 2 ngựa; Học viện quân sự 2 khoáng sản, 1 gỗ cứng.
- Thiếu lương thực: mọi công trình ngừng như trước. Chỉ thiếu vật liệu: trả hết phần có, công trình từ cấp 3 còn một nửa sản lượng và tác dụng ở lượt sau, tới khi trả đủ (không ngừng hẳn, để không bị kẹt vì hết gỗ).

### 54b. Lò rèn nhiều cột (M28a) — đã làm, đã chơi thử
- Tab Rèn có 3 cột; xưởng cấp 1 / 2 / 3 mở 1 / 2 / 3 cột, cấp 4 vẫn 3 cột nhưng tỉ lệ cao nhất. Mỗi cột chọn món riêng; giá, tỉ lệ, 2 lượt như cũ.
- **Ghép 3 món:** bỏ 3 món cùng độ hiếm trong kho vào một cột, 2 lượt sau ra 1 món ngẫu nhiên cao hơn một bậc, tối đa Sử thi (3 món Sử thi ra 1 món Sử thi khác). Không tốn tài nguyên, mỗi lúc chỉ một lần ghép, không ghép Huyền thoại. Mất xưởng giữa chừng thì 3 món trở về kho.

### 54c. Kỳ quan kén đất (M28a) — đã làm, đã chơi thử
- Đại đê: 3×3 có ít nhất 5 ô sông hồ, còn lại là đất thường (chỗ 3×3 toàn sông hồ không có ở 8% bản đồ). Trường thành: đồi. Vạn Phật tự: rừng. Thần binh các, Vạn quốc lâu: cỏ. Kỳ quan đã xây trong save cũ giữ nguyên.
- Được xây hai kỳ quan khác nhau; cái thứ hai đắt gấp đôi. Phá đi hoàn một nửa số đã trả.

### 54d. Việc để giao và hướng phát triển (M28b) — đã làm, đã chơi thử
**Người chơi chốt:**
- Công trình chỉ xây một cái cả ván: có **việc để giao**, tốn tài nguyên và thời gian chờ, không cần cử tướng hay mưu sĩ.
- Công trình xây được nhiều: lên cấp 3 thì chọn **một trong hai hướng**, mỗi cái chọn riêng, giữ luôn không đổi.
- Công trình sản xuất chưa có hướng; Nông trại cấp 3 vẫn thành Trang trại.
- **Viền nhấp nháy nhẹ** trên bản đồ thay cho thông báo cuối lượt: công trình chờ chọn hướng (bấm vào mở bảng chọn), công trình có việc đang rảnh (gồm Xưởng rèn còn cột trống). Không thêm dòng nào vào bảng thông báo.

**Việc để giao:**

| Công trình | Việc | Giá | Tác dụng | Chờ |
|---|---|---|---|---|
| Y quán | Chữa gấp một người đang bị thương | 15 lương thực, 3 gỗ cứng × số lượt còn lại | Khỏi ngay | 5 lượt |
| Chùa | Cầu an hoặc cầu mùa | 40 lương thực, 20 gỗ | Cầu an: quân ta +3 nhuệ khí; cầu mùa: Nông trại, Bến cá +20%; 3 lượt | 8 lượt |
| Học quán | Giảng tập cho một tướng hoặc mưu sĩ | 30 lương thực, 10 gỗ | Học 3 lượt, không làm việc khác, xong nhận 60 + 15 × cấp kinh nghiệm | học xong là rảnh |
| Quan phủ | Xử án | 40 lương thực, 20 gỗ, 20 đá | +10 lòng dân, mỗi lượt phai 1 | 8 lượt |

Từ cấp 4 thời gian chờ của Y quán, Chùa và Quan phủ bớt 1 lượt.

**Hướng từ cấp 3 (cộng thêm vào tác dụng sẵn có):**

| Công trình | Hướng 1 | Hướng 2 |
|---|---|---|
| Chợ | Chợ phiên: đổi thêm 10 giá trị hàng, giá lợi hơn 3% | Chợ đêm: chợ đen ghé sớm 1 lượt (mọi chợ gộp lại tối đa 3, từ 8 còn 5 lượt), bán rẻ 5% (tối đa 15%) |
| Kho lương | Nghĩa thương: +3 lòng dân, dân sinh nhanh hơn 10% | Quân nhu: giảm thêm 3% lương nuôi quân, kho dự bị +20 |
| Trạm lính canh | Pháo đài: khi bị tấn công, phòng thủ quân ta +3% | Sở cảnh sát: +2 lòng dân, giảm thêm 1% khả năng bị cướp, quân cướp ít hơn 5% |
| Doanh trại | Trại tân binh: luyện thêm 3 quân dự bị mỗi lượt | Thao trường: huấn luyện lính nhanh hơn 25% |

- Kho lương và Trạm lính canh trước đây không nâng cấp được, nay nâng tới cấp 3: mỗi cấp thêm 1% giảm lương nuôi quân (Kho) hoặc 1% giảm khả năng bị cướp (Trạm).
- Mức lợi giá tối đa của các Chợ nâng từ 15% lên 50% để Chợ phiên có nghĩa khi đã đủ 5 chợ.
- Hai màu viền: vàng khi chờ chọn hướng, xanh lam nhạt khi có việc đang rảnh.
- Viền chỉ sáng khi làm được ngay: đủ tài nguyên, và có người bị thương (Y quán) hoặc có người học được / có kỹ thuật nghiên cứu được (Học quán).
- Người đi học không ra trận, không giữ chức; quân của tướng đó vẫn giữ thành.
- Save cũ: công trình đã từ cấp 3 trở lên sẽ nhấp nháy để chọn hướng.

### 54e. Cutscene kiểu Kairosoft (M28c) — đã merge (PR #106)
**Người chơi chốt:** ba cảnh (khánh thành kỳ quan, hội đồng chư hầu, thành chính lên cấp); kiểu sân khấu nhân vật nhỏ; 5–8 giây; lần nào cũng chạy đủ; có nút tắt trong Cài đặt.

**Khung chung:** dải ngang giữa màn hình, bản đồ tối lại phía sau. Nhân vật pixel sẵn có đi ra, cúi chào, nhảy mừng, nói trong bong bóng thoại. Bấm (hoặc Enter, Esc) giữa chừng thì tới ngay hình cuối, bấm nữa thì đóng; hình cuối luôn chờ bấm.

| Cảnh | Lúc nào | Diễn biến |
|---|---|---|
| Khánh thành kỳ quan (khoảng 7 giây) | Đầu lượt kỳ quan xây xong | Phông theo đất của kỳ quan (sông hồ, đồi, rừng, cỏ). Thợ gõ búa quanh giàn giáo, bụi bay, kỳ quan hiện ra. Dân và lính chạy vào nhảy mừng, Chúa công cùng tối đa hai tướng đứng trước. Pháo hoa, tên kỳ quan và tác dụng |
| Hội đồng chư hầu (khoảng 6 giây) | Trước bảng thỉnh cầu | Điện triều, Chúa công trên ngai. Từng vua mang màu cờ nước mình đi vào, cúi chào, về chỗ. Người có thỉnh cầu bước ra nói một câu theo tính cách, rồi mở bảng thỉnh cầu |
| Phong vua (khoảng 5 giây) | Sau khi lập chư hầu mới từ tướng của ta | Cùng điện triều: tướng quỳ nhận ấn, đứng dậy với cờ nước mới, bá quan chúc mừng |
| Thành chính lên cấp (khoảng 5 giây) | Đầu lượt thành nâng cấp xong | Thành cũ rung, bụi phủ kín rồi hiện thành mới. Dân reo hò, dòng "Thành chính cấp N" |

- Nhiều cảnh trong một lượt thì lần lượt: thành chính, kỳ quan, rồi trận đánh và hội đồng như thứ tự hiện nay.
- Thay cho hiệu ứng báo xong trên bản đồ của chính công trình đó, không báo hai lần.
- Trong điện (giai đoạn Thiên hạ), Chúa công ngồi giữa ngai nhìn thẳng, thỉnh thoảng chớp mắt: dáng chibi, mỗi Chúa công khởi đầu một hình riêng theo chân dung (tóc, mũ, mắt; hai người mặc Chiến bào có giáp vai), áo theo màu nước (`tools/art/throne_art.py`).
- Lên tước vị cùng lúc thì dải lụa tước vị chạy trước, cảnh chờ. Tắt ở Cài đặt, mục Hoạt cảnh: ván chơi đi thẳng như trước.
- Cảnh chỉ là hình ảnh: không đổi luật chơi, không lưu vào save.

## 55. Đợt 13: Cân bằng (M29a–c, 25/12/2026)

Bot chơi 14 ván dài bằng luật thật: không ván nào thống nhất được các gia tộc, 13 ván mất gần hết quân rồi không gượng lại được. Thứ tự sụp: dân cạn (lượt 14–19) → thua giữ nhà liên tiếp (lượt 32–82) → thiếu lương kéo dài (khoảng lượt 100).

### 55a. Gượng dậy sau thua trận (M29a) — đã làm, chờ chơi thử
Không giảm sức địch: thua vẫn đau, nhưng còn đường quay lại.

- **Chừa lại dân:** doanh trại và việc tự bù quân ngừng lấy người khi dân còn **30% chỗ ở**. Người chơi tự tuyển hoặc giao việc Mộ binh thì vẫn lấy được thấp hơn.
- **Nhà trống thì dân về nhanh:** khi dân dưới 50% chỗ ở, mỗi nhà cộng thêm **1% số dân** mỗi lượt (Xóm nhà tính 4 nhà; nhà mới đang xây chưa tính). Mức ×1,5 sẵn có không nhân lên phần này. Từ 50% trở lên thì thôi.
- **Mất gần hết quân khi giữ nhà** (cả nước còn từ 25% số lính trước trận trở xuống): cướp và gia tộc không đến đánh trong **8 / 6 / 4 / 2 lượt** (Dễ / Bình thường / Khó / Huyền thoại). Chiến tranh vẫn còn; ta chủ động đánh gia tộc thì hết ngay. Không báo cho người chơi biết. Đội vỡ trận vẫn mất hết, đội chưa vỡ giữ 50% như cũ; mất đất, mất tài nguyên như cũ.
- **Thiếu lương duy trì:** Nông trại và Bến cá vẫn làm **50%** lương thực, công trình khác ngừng như cũ.
- **Lương thực nuôi tướng và mưu sĩ** theo sao: 2 / 2 / 3 / 3 / 4 / 5 (trước là 2 / 3 / 4 / 5 / 6 / 8). Quặng từ 4★ giữ nguyên.
- **Quân dự bị** không tốn lương thực, nên thiếu lương cũng không giải tán nữa.
- Sửa lỗi: thu nhập mỗi lượt của từng tài nguyên không bao giờ dưới 0.

### 55b. Giữa ván: liên minh, điểm đất, bảng giao quân (M29b) — đã làm
Save lượt 86: đe dọa 329, trong đó 225 từ 15 gia tộc đã thôn tính; sự e dè chạm trần 40 ở mọi tính cách nên không ai chịu liên minh. Bot bỏ phí 24–55 / 60 mảnh đất mỗi 20 lượt cuối ván.

**Liên minh khả thi:**
- Trần e dè theo tính cách: thương nhân 16, hiếu hòa 20, khép kín 32, hiếu chiến 40 (đe dọa tối đa 40 × hệ số tính cách).
- Đe dọa chỉ tính gia tộc đã thôn tính và quân, không tính đất.
- Đe dọa trừ tối đa 10% khả năng nhận lời liên minh (trước 25%).
- Gia tộc kề một gia tộc đã nuốt từ 3 ô (không phải bạn bè): e dè ta một nửa, khả năng nhận lời liên minh +15%. Bảng quan hệ ghi "sợ … hơn".

**Điểm đất và ô đất sao** (thay cho hai ý Khai hoang và Tặng đất):
- Mảnh chưa đặt cuối lượt vẫn đổi ra tài nguyên như cũ, và mỗi ô (kể cả cỏ) thêm 1 điểm đất. Tab Đất hiện số điểm.
- Chợ đen có quầy **Ô đất sao**: 3 mảnh 1 ô sao, địa hình ngẫu nhiên (ruộng, rừng, đồi), 15 điểm mỗi mảnh; giảm giá chợ đen áp dụng cả ở đây. Làm mới chỉ đổi quầy đang xem, chung 3 lần với quầy Trang bị.
- Mảnh đã đổi nằm trên tay tới khi đặt: không mất khi hết lượt, không bị nhắc là chưa đặt, không đổi lại thành điểm.

**Bố cục:** tab Đất không còn đoạn hướng dẫn, mảnh xếp 2 cột, tài nguyên và điểm đất từ mảnh thừa nằm trên một hàng. Chợ đen có ba nút mục (Trang bị, Ô đất sao kèm số điểm, Bán đồ kèm sức chứa kho) trên quầy hàng; Làm mới ở hàng dưới cùng.

**Bảng Giao quân:** mỗi tướng một hàng gồm chỉ số, việc, nội tại, kỹ năng vũ khí (tên, bậc, tác dụng hiện tại), rồi trận pháp và các đơn vị. Không gợi ý đơn vị nào hợp.

### 55c. Sức gia tộc và tài nguyên (M29c) — đã làm, chờ chơi thử
Từ ván chơi thử tới lượt 86 (Bình thường): kho thừa 5000–7000 lương / gỗ / đá nhưng chỉ 33 quặng; một gia tộc 989 lính so với 537 của ta.

**Gia tộc lớn chậm hơn:**
- Quân tối đa tăng 0,5% quân gốc mỗi lượt, tối đa +60% (trước: 0,7%, +100%).
- Mỗi ô nuốt được: quân tối đa +6% quân gốc, tối đa +24 / 48 / 60 / 90% theo độ khó; cộng thẳng với mức trên. Không được quân ngay, phải hồi dần. (Thay luật ×1,1 mỗi ô ở §42.) Không giới hạn số ô.
- Thôn tính xong nghỉ 12 / 10 / 8 / 6 lượt theo độ khó: không khởi chiến với gia tộc khác, cũng không tuyên chiến với ta.
- Ngưỡng dám đánh: mạnh ≥ 1,2 lần thì đánh như cũ; từ 1,1 đến 1,2 lần thì tung xúc xắc 50/50 (xâm lược ta, và khởi chiến giữa các gia tộc: tỉ lệ khởi chiến còn một nửa). Đầu game vẫn cần 1,5 lần (§45a).

**Tài nguyên cơ bản có chỗ tiêu, quặng bớt bị rút:**
- Lương / gỗ / đá để tuyển lính tinh nhuệ và hoàng gia: ×3. Lính hoàng gia đang tốn 3 quặng: còn 2.
- Nâng công trình lên cấp 4 / 5 / 6: phần lương / gỗ / đá ×2 / ×3 / ×4. Quặng thêm từ cấp 3: 1 mỗi cấp (trước 2).
- Nâng thành lên cấp 2 / 3 / 4 / 5 / 6: 50 / 100 / 200 / 400 / 1000 gỗ và cũng ngần ấy đá; tài nguyên hiếm như cũ, riêng cấp 6 quặng 50 → 40.
- Gỗ, đá tu bổ từ cấp 3: 3 mỗi cấp (trước 2).
- Doanh trại, tướng và mưu sĩ không tốn quặng duy trì nữa.
- Giữ nguyên sản lượng.

Còn lại cho sau: đưa bot vào dự án, sức cướp, kiểm tra Phân chia thiên hạ.

## 56. Đợt 14: Hoàn thiện ván dài (M30a–d, 25/12/2026)

### 56a. Quốc sách làm lại (M30a) — đã làm
Đo trên save lượt 86: phí duy trì và cái hại ăn gần hết phần lợi, nên người chơi bỏ trống cả hai ô. Phần này thay §47d.

- **Trả một lần khi ban hành, không còn phí duy trì.** Mỗi loại tài nguyên chính 80 / 160 / 400 / 800 theo giai đoạn (thành cấp 1–2 / 3–4 / 5–6 / Thiên hạ); quân sự 100 lương + 25 quặng, ngoại giao 80 lương + 25 gỗ cứng, cùng hệ số ×1 / 2 / 5 / 10.
- **Ba bậc:** bậc I khi ban hành, bậc II sau 12 lượt (1 năm), bậc III thêm 24 lượt (2 năm) và mở đặc quyền. Cái hại không đổi. Bãi bỏ được sau 5 lượt; ban hành lại từ bậc I.
- Số ô theo tước vị giữ nguyên: 0 / 1 / 1 / 2 / 2 / 3.

| Quốc sách | Lợi bậc I / II / III | Đặc quyền bậc III | Hại |
|---|---|---|---|
| Trọng nông | Lương thực +20 / 30 / 40% | Dân số tăng nhanh gấp rưỡi | Gỗ, đá, quặng, ngựa −10% |
| Khuyến công | Gỗ, đá, quặng, ngựa +20 / 30 / 40% | Rèn rẻ hơn 25% | Lương thực −15% |
| Hưng công (gộp Cần kiệm) | Xây, nâng cấp −20 / 30 / 40%; duy trì công trình −10 / 20 / 30% | Xây, nâng cấp nhanh hơn 1 lượt | Tuyển lính +20% |
| Trưng binh (gộp Đồn điền) | Tuyển lính −30 / 40 / 50%; nuôi quân −10 / 15 / 20% | Luyện dự bị nhanh gấp đôi | Kinh nghiệm −15% |
| Luyện binh | Kinh nghiệm +30 / 50 / 70% | Bộ của mỗi tướng thêm 1 đơn vị | Nuôi quân +15% |
| Thượng võ | Sĩ khí +6 / 9 / 12 | Tấn công toàn quân +10% | Quan hệ −8 |
| Hòa hiếu (gộp Khiêm nhường) | Quan hệ +10 / 15 / 20; e dè −20 / 30 / 40% | Chỉ kẻ Thù địch mới tuyên chiến với ta | Địch hồi quân +30% |
| Thông thương | Giao thương, chợ đen lợi 15 / 20 / 25% | Chợ đen ghé sớm hơn 2 lượt | Đạo tặc, nổi loạn +30% |
| Trọng sứ thần | Đàm phán +10 / 15 / 20% | Quà và chuyến thăm tăng quan hệ gấp rưỡi | Duy trì công trình +15% |

- Kỹ thuật Trị quốc: quốc sách lên bậc nhanh hơn 1/3 (8 và 24 lượt).
- Save cũ: quốc sách bị gộp thành cái mới, trùng thì trả ô; số lượt đã giữ vẫn được tính.
- **Giao diện:** 9 thẻ tranh xếp 3×3, bấm thẻ mở bảng riêng (tranh lớn, ba bậc, cái hại, chi phí, nút). Ban hành và lên bậc III có cuộn chiếu kèm tranh; bậc II báo nhỏ.

### 56b. Cây nghiên cứu có hình (M30a) — đã làm
Mỗi nhánh một hàng, đi từ trái sang phải; 15 thẻ tranh nối bằng đường sáng dần theo kỹ thuật đã học. Bấm thẻ để nghiên cứu. Hiệu quả các kỹ thuật giữ nguyên (trừ Trị quốc).

### 56c. Thiên hạ thuần chinh phạt (M30b) — đã làm
Vẫn chia đất và đặt đất như trước; Thiên hạ chỉ bớt chuyện vặt về tài nguyên và cho quân hai bên theo cùng một luật.

- **Không còn sự kiện tài nguyên:** được mùa, sâu bệnh, mưa lũ, rừng gỗ tốt, mạch khoáng, cháy kho gỗ, thú dữ, bầy ngựa hoang, thương nhân lạ, xin khai hoang, xin giảm sưu thuế. Sự kiện về quân, tướng và chuyện gặp trên đất hoang vẫn có.
- **Đạo tặc thôi cướp phá,** kèm 5 sự kiện của chúng: thủ lĩnh thách đấu, bắt quan chức, nhóm khả nghi, cầu hòa, xin tha. Hầm ngục vẫn có.
- **Bộ của tướng lớn theo danh hiệu:** mỗi bậc (5 / 15 / 30 trận thắng) thêm 1 đơn vị, chỉ trong Thiên hạ. Trận thắng từ trước được tính. Đạo quân tối đa bằng cỡ bộ của tướng, thay cho mức 20 đơn vị.
- **Quân các nước theo cùng luật bộ:** mỗi đạo bằng cỡ bộ của tướng × 20 lính (100–200), thay cho 200 / 280 / 380 nhân theo độ khó.
  - Số đạo lúc đầu: 1 / 2 / 2 / 3 theo độ khó, thêm 1 đạo mỗi 3 trấn, tối đa 6.
  - Tướng 3 / 4 / 5★ theo gần / xa / rất xa (Huyền thoại +1). Lính Tân binh / Cựu binh / Tinh nhuệ theo khoảng cách; độ khó −1 / 0 / +1 / +2 cấp.
  - Các đạo dồn về một mặt trận, tối đa 3 đạo cùng đánh một trấn. Các nước đánh nhau khi mạnh gấp 1,7 lần (trước 2).
  - Quân giữ trấn chỉ chịu 30% mức tăng theo độ khó.
- **Tướng các nước cũng lập công:** thắng trận lên danh hiệu, thêm đơn vị, thêm nhuệ khí. Bị ta đánh bại thì mất danh hiệu. Danh hiệu hiện trong bảng trấn.
- **Chư hầu** cũng theo cỡ bộ của tướng, nhân theo bậc phụng sự. Mỗi đạo Man tộc mạnh gấp 1,8 lần đạo mạnh nhất của các nước.
- Save cũ: quân các nước rút về cỡ mới và được thêm đạo cho đủ số.

### 56d. Cân bằng Thiên hạ tới lúc lên ngôi (M30c) — đã làm
Đo bằng "người chơi máy" chơi từ save lượt 86 tới lên ngôi, 2 ván mỗi độ khó, tối đa 100 lượt. Mục tiêu: 60–80 lượt ở Trung bình.

- **Trấn vừa chiếm có quân giữ ngay:** một nước chiếm trấn thì có nửa quân thủ, đạo chiếm trấn nghỉ 2 lượt. Trấn nhà của ta rơi vào tay địch có 110 quân thủ (trước là 0).
- **Các nước không đóng băng:** chiến tranh 4 lượt không ai mất trấn thì tỉ lệ sức cần để đánh giảm 0,05 mỗi lượt (1,7 → 1,2). Hai nước giáp ranh, trung lập và không đánh nước nào có 6% mỗi lượt tranh chấp biên giới.
- **Đồng minh đánh ta chung:** đạo quân các nước cùng phe đánh một trấn của ta trong một trận, tối đa 4 đạo; nước góp đông nhất lấy trấn. Ly gián thì họ thôi đánh chung.
- **Kinh đô các nước:** quân thủ gấp 2,5 lần trấn thường (trước 2).
- **Dân binh trấn chiếm được:** 40, thêm 10 mỗi lượt giữ, tối đa 120.
- **Đi qua đất chư hầu:** đạo quân của ta đi qua và nghỉ được ở trấn chư hầu quy phục. Trước đây đất chư hầu bao kín ta thì không đánh tới được nước cuối cùng.
- **Đại thế:** ta và chư hầu giữ từ 23/45 trấn thì nước còn tối đa 5 trấn (thường là 2) và không mạnh hơn ta sẽ xin quy phục, khả năng thêm 20%. Nước giáp chư hầu quy phục cũng xin được. Chư hầu không còn thấy mình ngang ta.
- **Quốc sách Thông thương** trong Thiên hạ: lương thực nuôi quân +10%, thay cho đạo tặc, nổi loạn +30%.
- **Bớt lag:** các trận giữa các nước không chung đạo quân hay trấn được mô phỏng cùng lúc trên nhiều nhân.
- **Kết quả đo:** Dễ lên ngôi ở lượt 28 và 46; Trung bình 56 và 94; Khó và Huyền thoại chưa xong sau 100 lượt.

### 56e. Bớt thao tác (M30d) — đã làm
- **Hành quân xa:** chọn đạo quân rồi bấm một trấn bất kỳ tới được qua đất ta và chư hầu. Quân tự đi mỗi lượt một chặng, bản đồ vẽ đường đi và số lượt. Đích là trấn địch thì dừng ở trấn sát bên rồi chờ lệnh, không tự đánh. Đường bị chặn thì dừng lại và báo.
- **Giữ trấn:** đạo quân ở yên tới khi có lệnh mới, không bị nhắc "đang chờ lệnh", phím Tab bỏ qua.
- **Giao việc cho mọi tướng đang nghỉ:** nút Luyện quân / Mộ binh / Tuần thành ở đầu bảng Giao quân. Tướng đang có việc, đi xa hoặc bị thương giữ nguyên.
- **Phím tắt:** Q W E R chuyển tab bên phải, N Ngoại giao, T Thiên hạ, C về thành chính. Phím hiện nhỏ ở góc nút, ẩn khi chơi cảm ứng.
- **Tìm công trình:** bấm một dòng trong tab Xây dựng thì bản đồ chạy tới công trình đó và khoanh sáng, bấm tiếp thì sang cái kế.
- **Bảng Thiên hạ:** đạo quân hoặc trấn đang chọn nằm trên danh sách các nước, khỏi phải cuộn để ra lệnh.
- Cheat Ctrl+Shift+M chỉ chạy trong Godot, bản phát hành không có.

### 56f. Giao diện và đồ họa (M30f) — đã làm
- **Khung thông tin ô** góc trái dưới chỉ hiện khi rê chuột vào một ô hoặc bấm chọn ô. Bấm lại ô đó hoặc Esc thì ẩn.
- **Chữ không bị cắt:** tên tướng, đạo quân, loại lính tự thu nhỏ vừa chỗ. Tab Quân đội bỏ số đơn vị "×n" ở từng loại lính (chú thích vẫn có).
- **Tên vùng đất** nằm trên biển nhỏ giữa cạnh trên của vùng, cỡ chữ trên màn hình không đổi khi thu phóng.
- **Ô sao** mờ khi không cần, sáng rõ khi đang cầm đất / công trình hoặc rê vào.
- **Núi** trên bản đồ gia tộc và Thiên hạ vẽ lại thành dãy núi đá có nếp gấp, chân tan vào sương. Bỏ dòng hướng dẫn kéo chuột trên bản đồ gia tộc.
- **Ô núi** của vương quốc cũng là núi đá, ba dáng khác nhau nên dãy núi không lặp lại.
- **Hình không bị cắt ở mép:** công trình nhỏ và thành chính có khoảng trống quanh hình (`BuildingCanvas`), nên nóc, cờ và viền vẽ đủ; sửa cả dân làng, lính tuần, nai, xe bò, trại địch, chữ Nôm trong đấu tướng.
- **Bản đồ Thiên hạ:** quân đi có vệt đường màu cờ, mũi tên chỉ đích và bụi phía sau; lệnh hành quân xa có mũi tên từng chặng. Trấn có hơn 3 đạo quân thì cờ xếp nhiều hàng bên phải thành, không che trấn bên cạnh.

### 56g. Bản Windows v0.3 (M30g) — đã làm
- Số phiên bản 0.3 ở menu, bảng Giới thiệu và phần thông tin của file .exe. File .exe mang biểu tượng của game.
- File "Doc truoc.txt" đi kèm viết lại có dấu, thêm bảng phím tắt.
- Bản lưu của v0.1 và v0.2 không mở được (bản đồ gia tộc đã đổi từ M18e); game từ chối, không hỏng file.
- Đóng gói: `python tools/release/build_windows.py` → `build/KingdomTiles_v0.3_Windows.zip`.

### 56h. Bố cục đứng yên (M30h) — đã merge
- **Thanh trên:** số từ 10.000 rút gọn (12,7k; 127k; 1,2tr), số đủ nằm ở bảng chi tiết khi rê chuột. Cột số có bề rộng cố định; nếu vẫn thiếu chỗ thì tự thu khoảng cách rồi cỡ chữ, không đè lên bảng bên phải.
- **Thẻ chọn người (PickCard):** tấn công gia tộc, thảo phạt, hầm ngục, sự kiện thách đấu dùng chung thẻ cùng kích thước; chọn ai thì phần dưới cũng không xê dịch.
- **Cửa sổ sự kiện:** sang trang khác (chọn tướng, kết quả) thì cửa sổ canh lại giữa màn hình.
- **Quốc sách:** 9 thẻ cao bằng nhau, 9 cửa sổ cùng kích thước dù đã ban hành hay chưa.
- **Sửa lỗi:** bấm bỏ qua cảnh đêm khi lượt đó chưa đặt mảnh nào thì sáng hôm sau trời vẫn tối.

### 56i. Rà lại mọi bảng (M30i) — đã merge (PR #121)
- **Luật chung:** cửa sổ đã cao hoặc rộng tới đâu thì giữ nguyên tới đó cho đến khi đóng (đổi thẻ thì tính lại). Bảng sự kiện, thiên tai, tranh ngôi, hội đồng chư hầu không co lại sau khi chọn.
- **Ván mới, Chúa công, Cài đặt:** xếp lại để vừa màn hình 720p, không phải cuộn mới thấy độ khó; đổi độ khó hay nhân vật thì nút không xê dịch.
- **Chừa chỗ sẵn:** ô lưu trống, Phong vương, Cầu hòa, Hội võ, dòng thuế ở Dân chúng, hàng giao việc cho tướng nghỉ ở Giao quân.
- **Ngoại giao:** tộc trưởng hiện sẵn từ đầu, câu trả lời thay vào đúng chỗ đó.
- **Phủ tướng sĩ:** nút Tháo ra và Đến xưởng rèn nằm ngay dưới ba ô trang bị, đổi ô không dời nút. Danh sách bên trái ghi đủ tên, số sao xuống dòng dưới.
- **Lập đạo quân:** rộng hơn, 4 tướng và 7 đơn vị mỗi hàng.
- **Số lớn:** mọi chỗ ghi tài nguyên (kho, giá, thu nhập, chiến lợi phẩm) rút gọn như thanh trên cùng: 12,7k, 127k, 1,2tr; rê chuột vào ô tài nguyên thì thấy số đủ. Dòng "Kho" ở Ngoại giao và Sự kiện là một hàng biểu tượng. Lựa chọn dài trong sự kiện xuống dòng, không nới bảng.
- **Trận đánh:** nút lệnh giữ bề rộng khi đếm giây hay hỏi lại, sân trận không bị đẩy. Cột hai bên rộng hơn một chút, tên đơn vị dài thì chữ nhỏ lại, không bị cắt.
- **Bản đồ thiên hạ:** cột phải giữ bề rộng, chừa sẵn chỗ thanh cuộn; tên đạo quân và tên nước không bị cắt.
- Hai bản đồ, trận đánh và màn vương quốc đo bằng `tools/ui/screen_audit.gd`.
- Kiểm tra lại bằng `tools/ui/window_audit.gd`: mở từng bảng, bấm từng nút, báo bảng nào xê dịch.

## 57. Đấu tay đôi làm lại (M30e, 25/12/2026)
Thay cảnh hai tướng lướt qua lướt lại mà vẫn mất máu. Dùng cho cả bốn chỗ: tướng địch thách đấu, thủ lĩnh cướp khiêu chiến, tướng nổi loạn trong thảo phạt, thủ lĩnh trong hầm ngục. Phần thưởng và hậu quả giữ nguyên. Tỉ thí giữ luật riêng (mục 48b).

1. **Thủ thế.** Hai tướng trên ngựa, có 3 giây chọn một chiêu: **Công** thắng Nhử, **Nhử** thắng Thủ, **Thủ** thắng Công. Hết giờ thì tướng tự chọn. Dáng của địch hé lộ chiêu định ra; tướng nhiều sao hay đánh lừa.
2. **Lướt qua nhau** một đòn rồi quay đầu. Bên thắng gây 8% máu và được 45 nộ, bên thua được 25 nộ. Trùng chiêu: mỗi bên mất 4% máu, được 35 nộ. Đây chỉ là lợi thế: ngang sức thì thắng khoảng 60%.
3. **Giao chiến.** Không chọn nữa. Hai tướng áp sát, từng đòn trúng, bị đỡ hoặc bị né; chỉ mất máu khi vũ khí chạm người.
4. **Đầy nộ thì tung chiêu.** Người chơi bấm nút (hoặc phím cách); sau 3 giây tướng tự tung. Địch luôn tự tung. Chân dung quét ngang màn hình, rồi tới chiêu theo vũ khí: đao Thanh Long Trảm, kiếm Phi Yến Liên Hoàn, thương Bạch Xà Xuất Động, kích Cuồng Phong Tảo Diệp, chùy Khai Sơn Liệt Địa, tay không Phá Không Trảm.
5. **Ngã ngựa.** Dưới 1/3 máu mà trúng đòn nặng thì văng khỏi ngựa; bên kia cũng xuống ngựa và đánh bộ tới cùng. Không ai chết trên yên.
6. **Kết liễu.** Nền giấy trắng, hai bóng mực lao qua nhau, bên thua gục xuống. Quân hai bên reo hò, chữ Nôm hiện từng chữ: 戰 勝 (Chiến Thắng, đỏ son) hoặc 敗 陣 (Bại Trận, xám).

- Nút Bỏ qua cho kết quả ngay. Một trận dài khoảng 40–55 giây.
- Tỉ lệ thắng (đo bằng mô phỏng): 3★ gặp 3★ 50%, 5★ gặp 3★ 59%, 3★ gặp 5★ 41%. Không hiện cho người chơi.
- Trong thảo phạt và hầm ngục, trận đấu diễn ra ngay khi nhận lời, trước khi vào ải, cùng địa hình với ải.

## 58. Đợt 15: Công thành (M31a–d), bản 0.4

Bốn mốc: M31a hình thành của các nước, M31b công thành, M31c tình nghĩa giữa các tướng, M31d cân bằng và đóng gói v0.4. Mỗi mốc chốt chi tiết trước khi làm.

### 58a. Thành riêng cho từng nước (M31a) — đã merge (PR #122)
Chỉ đổi hình, không đổi luật chơi và file lưu.
- Mỗi nước có kiểu thành riêng, gồm một hình trấn thường và một hình kinh đô lớn hơn: Xích Viêm tường gạch đỏ có chảo lửa; Bắc Mạc rào gỗ và lều; Thương Lan thành trên nước với tháp canh; Hoàng Thổ thành đất có pháo; Tử Vân chùa tháp trên núi; Thanh Khâu thành đá rêu tựa vách núi; Hắc Phong pháo đài đá đen; Bạch Ngọc tường trắng mái ngọc viền vàng.
- Thành đổi chủ vẫn giữ kiểu của nước đã xây, chỉ đổi màu cờ (kể cả khi Man tộc hay quân nổi loạn chiếm).
- Kinh đô của ta hiện đúng thành chính theo cấp, mái và cờ theo màu vương quốc. Trấn quê nhà và bản đồ gia tộc giữ thành cũ.
- Thẻ Thông tin của thành chính có tranh lâu đài theo 6 cấp và 4 mùa; phố xá đông dần theo cấp.
- Phông nền trận công thành theo từng nước làm ở M31b, khi đã chốt vị trí cổng và tường.

### 58b. Công thành hai ải (M31b)
Chỉ có ở Thiên hạ, không có vây thành. Trận của các gia tộc, dẹp loạn, đánh chặn giữ nguyên; các nước đánh nhau vẫn tính nhanh. Chia hai phần: **M31b-1** ta công thành (đã làm), **M31b-2** ta giữ thành: bảng xếp quân trên tường, chọn mở cổng ra đánh, nâng cấp thành trì.

**Địch chọn khi ta tới**, theo tỉ lệ quân ta : địch: từ 7:3 luôn cố thủ; 6:4–7:3 cố thủ 70%; 5:5–6:4 cố thủ 50%; địch đông hơn 25%. Mở cổng nghênh chiến = trận dã chiến thường, địch không được cộng gì từ tường. Người chơi chỉ thấy cảnh cổng mở hoặc đóng, không thấy tỉ lệ.

**Cấp thành trì 1–6** thay cho phần trăm phòng thủ của tường: cổng trụ 12/16/20/25/30/36 giây trước đạo quân ngang sức, tường chứa 3/4/5/6/7/8 đội. Trấn địch cấp 1–3 theo khoảng cách, kinh đô +2; trấn bị chiếm giữ nguyên cấp.

**Ải 1, tường thành** (tối đa 120 giây):
- Hàng Tiền đẩy cổng. Hàng Trung leo thang (6 giây) rồi đánh đội giữ tường. Hàng Hậu bắn lên, sát thương giảm 25%; khi địch không còn đội bắn nào trên tường thì ngừng. Kỵ binh và tướng chờ ngoài. Hết người phá cổng và leo thang thì quân phía sau lên thay.
- Pháo của ta bắn đúng một lượt mở đầu, trúng cả cổng lẫn quân trên tường; vào thành thì đã nạp lại đạn, bắn như trận thường.
- Lính trên thành nạp đạn, lắp tên nhanh hơn 25%, sát thương mỗi loạt như thường, riêng quân đang trên thang chịu thêm 25%. Quân leo thang hút phần lớn tên, nên hàng phá cổng và hàng Hậu đỡ bị bắn.
- Đội giữ tường mất nửa quân hoặc nửa nhuệ khí thì rút, đội ta chiếm chỗ rồi đánh sang chỗ bên cạnh. Quân leo thang đánh tới khi cạn nhuệ khí hoặc hết quân.
- Qua ải khi cổng vỡ hoặc chiếm hết tường; hết giờ hoặc không còn ai đánh được là thua.
- Trên tường chỉ vẽ 2 lính mỗi đội địch, 1–2 lính mỗi đội ta; cờ trên từng chỗ cho biết đang thuộc bên nào. Thang dựng một lần, đứng yên tới hết ải.

**Ải 2, trong thành**: hò reo, tràn vào khoảng 3 giây rồi chuyển cảnh. Đánh như trận thường trên phố của nước đó. Thương vong giữ nguyên, nhuệ khí đã mất hồi một nửa, kỵ binh lên hàng Tiền, không xếp lại quân. Kỹ năng tướng, mưu kế và lệnh đổi hàng chỉ dùng ở ải 2.

Đo với quân ta đông gấp 1,5: tỉ lệ thắng và thương vong gần bằng luật cũ (quân hỗn hợp mất khoảng 45–53%, có 20% pháo khoảng 17%, luật cũ 26%).
