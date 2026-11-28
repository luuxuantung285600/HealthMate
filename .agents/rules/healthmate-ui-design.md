---
trigger: always_on
description: HealthMate UX/UI design principles — scannable health metrics, uncluttered main screens, minimal-tap interactions, and modern health app aesthetics.
---

# HealthMate UX/UI Design Principles

When designing or editing any UI in HealthMate, always follow these 4 core principles:

1. **Dễ nhận diện trong 1 giây (Instant Scannability):**
   - Số liệu sức khỏe (calo, đạm, tinh bột, chất béo, nước, bước chân, giấc ngủ) luôn có **màu sắc + icon riêng đồng nhất**, cỡ số rõ ràng (tabular figures), nhìn lướt là hiểu ngay tình trạng trong ngày.
   - Không dùng toàn màu xám đơn điệu cho các chỉ số dinh dưỡng hoặc thanh tiến độ.

2. **Màn hình chính thoáng, ít chữ (Uncluttered Primary Screens):**
   - Chỉ giữ những chỉ số cốt lõi và thao tác hay dùng nhất trên màn hình chính.
   - Các giải thích dài, ghi chú chi tiết hoặc thông số phụ phải đặt sau thao tác mở chi tiết (progressive disclosure: nút info, bottom sheet, hoặc mục mở rộng), không nhồi nhét chữ lên màn hình chính.

3. **Thao tác tối giản 1–2 chạm (Minimal-Tap Workflows):**
   - Mọi tác vụ hằng ngày (ghi bữa ăn, uống nước, quét mã vạch, chụp món ăn, ghi hoạt động, tập luyện) đều truy cập nhanh trong 1–2 chạm.
   - Nút bấm rõ ràng, vùng chạm đạt chuẩn (`>= 48dp`), không ẩn thao tác chính sâu trong nhiều lớp menu.

4. **Chuẩn thẩm mỹ app sức khỏe hiện đại (Modern Health App Craft):**
   - Tham khảo bố cục tinh gọn, khoảng trắng hợp lý, phân cấp thị giác rõ ràng và thẻ bo góc sạch sẽ từ các ứng dụng sức khỏe hàng đầu cùng chủ đề (Apple Health, Yazio, Lifesum, Nike Training Club).
   - Luôn hỗ trợ tốt cả Light mode & Dark mode và không bị tràn bố cục ở màn hình nhỏ hoặc cỡ chữ lớn.

5. **Luôn gửi ảnh kết quả giao diện sau khi chỉnh UI (Always Show Visual Preview):**
   - Mỗi khi hoàn thành bất kỳ yêu cầu chỉnh sửa giao diện nào, **bắt buộc** chụp/render ảnh màn hình kết quả giao diện thực tế (Light & Dark nếu phù hợp) và đính kèm/hiển thị cho người dùng xem ngay trong báo cáo kết quả.
   - Không để lại file test chụp ảnh tạm trong repo sau khi chụp xong.
