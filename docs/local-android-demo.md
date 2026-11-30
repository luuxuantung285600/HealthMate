# HealthMate Demo Android — Firebase cục bộ, miễn phí

Bản debug dùng Firebase Authentication và Firestore Emulator trên máy tính.
Không cần bật thanh toán, không dùng hạn mức Firestore online. Giữ máy tính
và Emulator hoạt động, điện thoại nối USB và cho phép gỡ lỗi USB.

## Chạy

Tại thư mục repository, chạy PowerShell:

```powershell
./tool/start_local_demo.ps1
```

Script khởi động Auth `127.0.0.1:9098` và Firestore `127.0.0.1:8092`, tạo
tài khoản thử nghiệm nếu thiếu, nối hai cổng qua `adb reverse`, rồi chạy
`lib/main_local_demo.dart` trên điện thoại. Cần Node.js, Firebase CLI, Java 21,
Flutter và Android SDK đã có trên máy. Không cài package mới.

Chỉ chuẩn bị server: `./tool/start_local_demo.ps1 -PrepareOnly`.

Nếu cài APK có sẵn, nối lại các cổng sau khi rút/cắm USB hoặc khởi động máy:

```powershell
adb reverse tcp:9098 tcp:9098
adb reverse tcp:8092 tcp:8092
```

Sau đó mở **HealthMate Demo** trên điện thoại. Đây là package riêng
`com.example.healthmate.localdemo`, không cập nhật hoặc xóa dữ liệu của
`com.example.healthmate`. Bản demo tự đăng nhập tài khoản local đã xác minh
`member@healthmate.local` / `LocalHealthMate!2026`.

## Web quản trị dùng chung với app demo

Sau khi Emulator đã chạy:

```powershell
node tool/seed_local_demo.mjs
./tool/start_admin_local.ps1
```

Mở http://127.0.0.1:4173 và đăng nhập `admin@healthmate.local` /
`LocalHealthMate!2026`. Đây là tài khoản local đã xác minh và có document
`admin_roles/{uid}.enabled=true` trong project demo. Script chỉ bổ sung
document nếu thiếu, không đặt lại nhật ký hoặc hồ sơ đã sửa. Cấu hình web
local có sẵn trỏ đúng Auth 9098, Firestore 8092 và cùng project với điện thoại.

Web hiển thị nhãn môi trường thử nghiệm. Danh mục local ban đầu trống; không
tự sao chép món ăn hoặc tài khoản online. App vẫn có danh mục thực phẩm đi
kèm riêng. Cloud Functions chưa chạy trong demo nên một số thống kê tổng
hợp có thể hiển thị chưa có số liệu; không seed số thống kê giả.

## Dữ liệu và giới hạn

- Firebase project cố định: `demo-healthmate-admin`. Không nhập cấu hình hoặc
  thông tin đăng nhập Firebase production. Endpoint emulator chỉ là loopback.
- Hồ sơ ban đầu có tên **Tài khoản demo**, chiều cao 170 cm, sinh năm 2000:
  đây là dữ liệu minh họa, không phải dữ liệu người dùng thật. Có nhãn
  **DEMO LOCAL** luôn hiển thị trên app.
- Không tạo nhật ký sức khỏe giả. Người thử tự thêm/sửa/xóa dữ liệu qua app;
  các thao tác dùng SDK/repository và Firestore Rules hiện tại.
- Danh mục thực phẩm đi kèm ứng dụng vẫn dùng các nguồn đã có. Danh mục
  Firestore local ban đầu trống, không sao chép dữ liệu online.
- Gemini/chatbot, phân tích ảnh AI và thanh toán Play tạm tắt trong bản demo.
  Không thay AI bằng câu trả lời giả. Emulator không mô phỏng Gemini.
- Khi rút USB hoặc dừng máy tính, app không truy cập được server local.
  Không có cơ chế tự chuyển sang Firebase production khi kết nối lỗi.
- Khi Emulator tắt có kiểm soát, Firebase CLI xuất dữ liệu vào
  `.firebase/local-demo`; lần chạy sau nhập lại nếu có. Tắt tiến trình đột
  ngột hoặc mất điện có thể làm mất các thay đổi chưa xuất. Thư mục này và
  các log được Git bỏ qua.
- Muốn chạy bản online: dùng `lib/main.dart` và cấu hình cũ. Không dùng
  entry point demo để phát hành; Gradle và Dart đều chặn release demo.

## Kiểm tra

Log build/phân tích: `build/startup-profile-20261130/local-demo-*.log`.
Log Emulator và smoke test SDK: `build/local-demo/`.
APK: `build/releases/healthmate-local-demo-20261130-debug.apk`.
