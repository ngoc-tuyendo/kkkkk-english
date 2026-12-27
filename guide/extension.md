Hãy thêm một tab mới mang tên **Nuance Axes** vào ứng dụng hiện tại. Tab này chỉ tập trung vào một mục tiêu duy nhất: giúp tôi phân biệt trực quan các cụm từ có sắc thái nghĩa gần giống nhau và dễ nhầm lẫn giữa các động từ lõi.

### Ý tưởng cốt lõi & Giao diện
1. **Mô hình hóa theo Trục Thời Gian / Trục Nối Tiếp (nằm ngang):**
   - Thay vì liệt kê dạng bảng khô khan, mỗi cụm va chạm được thiết kế như một **thanh hành trình từ trái sang phải** theo đúng logic tự nhiên: tăng dần mức độ, nối tiếp theo trình tự thời gian, hoặc chuyển dịch từ bị động/có sẵn sang chủ động/tốn công.
   - Ở đầu và cuối mỗi trục có **2 mốc neo** rõ ràng (VD: *Lướt nhanh ➔ Đi sâu*, *Có sẵn ➔ Tự tạo ra*, *Chớm xảy ra ➔ Kết thúc*).
   - Các cụm từ nằm lần lượt trên trục và nối với nhau bằng mũi tên `➔` để nhìn lướt 1 giây là thấy ngay ranh giới khác biệt.

2. **Thẻ cụm từ (Card) tối giản, dễ nhớ bằng màu & hình:**
   - Mỗi động từ lõi mang **1 mã màu cố định** xuyên suốt toàn tab để liếc mắt nhận diện ngay.
   - Mỗi thẻ trên trục chỉ hiển thị thông tin gọn nhất: **icon trực quan**, **cụm tiếng Anh**, **nghĩa tiếng Việt ngắn** và **nhãn sắc thái 2–3 chữ**.

3. **Tương tác khi bấm vào từng thẻ:**
   - Mở khung chi tiết gọn (panel bên phải hoặc modal) gồm 3 phần:
     - **Ranh giới & Bẫy hay nhầm:** Giải thích ngắn gọn vì sao không thể thay thế bằng các cụm bên cạnh trên cùng trục.
     - **Ví dụ đời thường 2 vế (Ôn chéo):** Một câu giao tiếp tự nhiên có cấu trúc logic (Nguyên nhân → Hệ quả / Vấn đề → Giải pháp), trong đó vế chính dùng cụm đang xem và vế còn lại nối với một cụm động từ lõi khác để tiện ôn chéo, có tô màu phân biệt cả 2 cụm.
     - **Nút loa phát âm (Web Speech API, `en-US`)** đọc câu ví dụ.

4. **Lọc nhanh & Mở rộng về sau:**
   - Phía trên có thanh lọc theo từng động từ lõi (`Tất cả`, `GET`, `TAKE`, `MAKE`, `GO`, `HAVE`, `COME`...) và ô tìm kiếm nhanh.
   - Cấu trúc dữ liệu gọn nhẹ, cho phép dễ dàng import/bổ sung thêm cụm va chạm mới khi tôi học thêm các động từ khác sau này.