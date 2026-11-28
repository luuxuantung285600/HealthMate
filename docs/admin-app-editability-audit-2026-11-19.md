# Kiểm tra khả năng quản trị các tính năng app — 19/11/2026

Kết luận: **web admin chưa chỉnh sửa được toàn bộ nội dung/chức năng của app**.
Danh mục dùng chung, hỗ trợ và một số cờ vận hành có quản trị từ xa; nhiều nội
dung vẫn nằm trong mã nguồn. Dữ liệu sức khỏe cá nhân được bảo vệ theo UID,
không phải phần admin được phép tùy ý chỉnh sửa.

Phạm vi lượt này: đọc code app/web/Rules, snapshot chỉ đọc danh mục production,
đọc HTTPS bản Hosting, kiểm thử local/demo. Không sửa code sản phẩm, ghi dữ liệu
production, deploy hoặc tự bổ sung các tính năng còn thiếu.

## Đối chiếu chức năng trong mã nguồn hiện tại

| Phần trên app | Web admin làm được | Giới hạn hiện tại |
| --- | --- | --- |
| Danh mục món dùng chung | Thêm/sửa tên, tên khác, nhóm, kcal, đạm, carb, béo, xơ, đường, natri, khẩu phần, nguồn, ảnh; ẩn/khôi phục | Không có form chỉnh mọi metadata như công thức nguyên liệu, phân loại chế độ ăn, FDC/barcode và mọi vi chất. Món ẩn không bị xóa vĩnh viễn; snapshot nhật ký cũ giữ nguyên. |
| Kho tham khảo offline | Bản Firestore cùng ID ghi đè bản đóng gói và cập nhật qua listener | Kho offline 11.732 ID rộng hơn 1.000 document Firestore; web không tự liệt kê mọi mục offline để sửa. Có thể tạo bản quản trị cùng ID nếu phù hợp. |
| Ảnh món | Đổi sang URL HTTPS công khai, dùng ảnh đóng gói, gỡ ảnh | Chưa có tải tệp ảnh lên Storage trong form. Ảnh mặc định đối chiếu cả ID/tên; đổi tên có thể cần chọn lại ảnh phù hợp. |
| Thư viện động tác | Thêm/sửa tên, nhóm cơ, dụng cụ, cơ tác động, hướng dẫn, biến thể dễ, mã ExerciseDB; ẩn/khôi phục; đồng bộ app | Mã nguồn local có picker ExerciseDB. GIF miễn phí chỉ bật cho môi trường thử nghiệm local phù hợp, không tự bật trên Hosting. |
| Buổi tập theo đồng hồ | Một số minh họa liên kết tới thư viện động tác | Ba buổi tập, thứ tự động tác, nhịp tập/nghỉ và video hướng dẫn vẫn là nội dung trong code; chưa có trình biên tập buổi tập trên admin. |
| AI Chatbot và quét món | Bật/tắt tính năng | Không chỉnh prompt, model/provider, API secret, hạn mức, chính sách AI hay thuật toán từ web này. |
| Vận hành app | Bật/tắt bảo trì và sửa thông báo | App phải được build bật HEALTHMATE_ENABLE_ADMIN_CONTROLS; config/admin-runtime.json và script Android hiện có bật cờ này. Build thô mặc định chưa bật. |
| Khách hàng | Xem danh bạ đã đồng bộ, trạng thái/vai trò; khóa/mở truy cập dữ liệu HealthMate theo quyền | Không đổi mật khẩu/email Auth, xóa Auth, cấp/thu hồi admin role hoặc tùy ý sửa hồ sơ sức khỏe. Khóa HealthMate không tương đương vô hiệu hóa Firebase Auth. |
| Hỗ trợ | Đọc cuộc trao đổi hỗ trợ, trả lời, đổi trạng thái | Không chỉnh/xóa tùy ý tin nhắn đã gửi hoặc đọc toàn bộ hội thoại AI riêng tư. |
| Premium/doanh thu | Xem, lọc, tổng hợp và xuất báo cáo; tách Google Play thật/thử nghiệm/demo | Không tự sửa giao dịch đã xác minh, cấp Premium thủ công, đổi giá Google Play, hoàn tiền hoặc đổi hạn mức qua form admin. |
| Mục tiêu, Daily Quest, công thức kcal | Theo dõi số liệu tổng hợp ở phạm vi được cấp quyền | Không có trình sửa rules engine, nội dung Quest hay công thức tính mục tiêu. |
| Nhật ký ăn/nước/vận động, cân nặng, món riêng, công thức riêng, bữa mẫu, yêu thích | Chủ tài khoản thao tác trên app | Admin không được mặc nhiên đọc/sửa dữ liệu riêng dưới users/{uid}. Đây là giới hạn quyền hiện có. |
| Dashboard, báo cáo, wellness, cá nhân hóa, giao diện và chính sách | Có dashboard/báo cáo vận hành riêng cho admin | Không có CMS để sửa bố cục app, biểu đồ, nhãn, theme, bảng câu hỏi, nội dung giới thiệu/quyền riêng tư; cần sửa code và phát hành app. |
| Nhật ký quản trị | Xem/lọc/xuất các thao tác | Không sửa/xóa audit đã ghi. |

## Bản web online đang chậm hơn mã nguồn

Đọc trực tiếp https://healthmate-admin-vn.web.app trong lượt này:

- Cùng Firebase project healthmate-app-20261013, không bật emulator.
- Registry ảnh online **379**, local **879**. Ảnh mới
  food-photos/off-8076809573252.webp trả **404**.
- Thư viện động tác đóng gói online **50**, local **60**. Đây là số bản đóng
  gói, không phải tổng sau khi hợp nhất mọi override Firestore.
- workouts-page.mjs online đã có lưu exercise_library, nhưng chưa có nút
  “Thêm từ ExerciseDB”; module exercise-source-thumbnail.mjs trả **404**.
- app.mjs, workouts-page.mjs và hai registry online khác byte local;
  firebase.mjs khớp. config.js khác là bình thường vì cấu hình triển khai.
- 500 món mới đã có trong Firestore từ lượt trước; việc này không tự đưa
  500 tệp ảnh/registry mới lên Hosting hoặc vào APK đã cài.

Do đó không thể coi bản online hiện tại đã bao gồm toàn bộ công việc local.
Không deploy trong lượt kiểm tra này.

## Kiểm tra đã thực hiện

- Snapshot production chỉ đọc: **1.000 food_catalog**. Mô phỏng đúng dữ liệu
  form hiện tại qua foodPayload: **1.000/1.000 qua**, 0 lỗi. Đây là kiểm tra
  validator local, không phải 1.000 lần lưu production hoặc kiểm tải ảnh thật.
- Web unit/DOM/model: **177/177 qua**.
- Flutter admin runtime, đồng bộ thư viện, catalog và ảnh: **24/24 qua**.
  Lượt đầu ép cờ admin cho cả các fixture ảnh vốn không giả lập runtime nên
  5 ca ảnh không tìm thấy nút nhập nhanh; 19 ca còn lại qua. Chạy lại theo
  cấu hình chuẩn của suite đạt 24/24; runtime suite tự override cả bật/tắt.
  Không sửa fixture/code hoặc bỏ assertion trong lượt kiểm tra này.
- Firebase Auth/Firestore Emulator demo: production admin SDK **9/9** và
  realtime SDK **16/16**. Kiểm tra tạo/sửa/ẩn/khôi phục món kèm audit,
  xung đột phiên bản, ảnh, cấu hình AI/bảo trì, khóa/mở và hỗ trợ.
  Emulator tự dừng khi xong; không có cloud fallback. Đây không phải lượt
  chạy lại toàn bộ Rules suite hoặc nghiệm thu Android vật lý.
- Chưa thao tác đăng nhập/bấm lưu trên web production hoặc app đang cài.
  Những kết luận về UI mới dựa trên code và kiểm thử local; trạng thái bản
  Hosting dựa trên HTTP/registry đã đọc trực tiếp.

Bằng chứng ở build/admin-coverage-audit-20261119/ (ignored):
hosting-readback.json, hosting-counts.json, catalog-snapshot/before.json,
food-editor-preflight.json, admin-tests.log, flutter-targeted-final.log,
sdk-emulator.log. Log thất bại ban đầu được giữ để truy vết.

## Hướng xử lý tiếp theo

Ưu tiên đồng bộ bản admin Hosting và bản app với nguồn mới đã kiểm thử, sau
đó nghiệm thu bằng tài khoản/thiết bị thật. Các phần quản trị còn thiếu cần
được chọn phạm vi riêng, ví dụ trình biên tập buổi tập, nội dung Quest hoặc
nội dung thông tin chung. Chưa triển khai các phần này và không đề xuất mở
quyền sửa toàn bộ dữ liệu sức khỏe cá nhân để coi là “đủ quản trị”.
