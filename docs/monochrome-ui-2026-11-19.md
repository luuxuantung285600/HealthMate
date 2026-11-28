# Đồng bộ giao diện đen trắng — 19/11/2026

## Giai đoạn và phạm vi

Đợt polish giao diện theo yêu cầu của người dùng (phạm vi UI của giai đoạn tùy
chọn 11). Đồng bộ các luồng hiện có theo giao diện chính, hỗ trợ cả sáng/tối.
Không triển khai thêm nghiệp vụ hoặc thông báo trong đợt này.

## Kết quả

- Các luồng dùng chung `AppTheme`: nền, chữ, nút, trường nhập, hộp thoại,
  bottom sheet, trạng thái chọn, thông báo và lỗi đều sử dụng màu trung tính.
- Bổ sung đầy đủ nhóm màu lỗi và inversePrimary đen trắng, tránh màu đỏ mặc định
  của Material trong biểu mẫu, xác nhận xóa, thông báo và hành động trên snackbar.
  Nội dung lỗi, viền trường nhập và biểu tượng cảnh báo hiện có vẫn được giữ.
- Biểu tượng bữa ăn dùng màu chính, phân biệt sáng/trưa/tối/phụ bằng tên và icon.
- Biểu đồ và chú giải đạm/bột/béo dùng cùng ba sắc xám, tự đổi theo chế độ
  sáng/tối. Áp dụng cho trang chủ, nhật ký, chọn món, chi tiết dinh dưỡng,
  sản phẩm quét mã và báo cáo. Tỷ lệ và phép tính dinh dưỡng không thay đổi.
- Nhãn phần trăm trong bảng dinh dưỡng dùng màu chữ có tương phản cao.
- Ảnh món ăn, GIF bài tập và nhận diện Google giữ màu tự nhiên.

Các token màu legacy không còn được UI tham chiếu trong `design_tokens.dart`
được giữ để tránh refactor ngoài phạm vi. Audit các literal RGB trong `lib/`
chỉ còn màu ngoài thang xám trong nhóm token legacy không dùng này.

## File chính

- `lib/core/theme/{app_theme,reference_palette,home_palette,app_meal_visuals}.dart`
- `lib/features/dashboard/presentation/widgets/{calorie_macro_ring,home_macro_panel,home_nutrient_panels,mfp_calories_card,mfp_macros_card}.dart`
- `lib/features/journal/presentation/{hourly_meal_timeline,journal_nutrition_overview}.dart`
- `lib/features/nutrition/presentation/{food_nutrition_panel,food_selection_card,macro_distribution}.dart`
- `lib/features/food_scanner/presentation/barcode_product_detail_sheet.dart`
- `lib/features/reports/presentation/macro_energy_card.dart`
- `lib/features/premium/presentation/premium_screen.dart`
- `test/monochrome_theme_test.dart`

## Kiểm chứng

- Format các file thay đổi bằng Dart formatter.
- Targeted theme/ring/navigation: **19/19 qua**.
- `flutter analyze --no-pub`: **không có issue** (lượt cuối 19,8 giây).
- `flutter test --no-pub --concurrency=2 --reporter expanded`: **1.444 qua**,
  một ca chụp GIF tùy chọn skip theo mặc định. Đã bật `WORKOUT_CAPTURE=true`
  chạy riêng chính ca đó: **1/1 qua**, cập nhật ảnh library/session/detail/player
  ở cả sáng và tối. Không có ca thất bại.
- `flutter build apk --debug --no-pub --dart-define-from-file=config/release-candidate.json`:
  **thành công** (Gradle 39,1 giây). APK bàn giao:
  `build/releases/healthmate-monochrome-20261119-debug.apk`, **238.761.013 byte**.
  SHA-256: `b48b48cc61af96224a5910e3854fb915a831b0f328dfbe528978c0ea7388100e`.
- `git diff --check`: không có lỗi whitespace; chỉ có cảnh báo LF/CRLF của Git.
- Kiểm thử mới xác nhận các cặp màu chữ/nền chính tối thiểu 4,5:1; các dấu hiệu
  dinh dưỡng tối thiểu 3:1 trên surface và ba sắc xám khác nhau ở cả sáng/tối.
- Bảng dinh dưỡng giữ nhãn/số liệu khi đổi sáng/tối, màn hình 320px, chữ gấp đôi.
- Đã xem ảnh chụp thật từ Flutter widget renderer: home dark, profile dark,
  nhật ký light và vòng dinh dưỡng light; không phải mockup. Bảng tổng hợp
  sáng/tối ở `build/monochrome-ui-20261119/preview.png`.
  Dữ liệu trong ảnh là fixture kiểm thử.
- Ảnh tập luyện có trạng thái lỗi tải của một GIF do bộ media fixture cục bộ
  không chứa ID đó. Ca chụp dùng nguồn media kiểm thử, không gọi mạng; ảnh này
  kiểm chứng cả giao diện lỗi, không xác nhận khả năng tải GIF production.
- Log và kết quả full suite/build: `build/monochrome-ui-20261119/` (ignored).

## Giới hạn và cấu hình

Không cần thêm cấu hình Firebase, package hoặc migration dữ liệu. Bản Android
cần cài lại để nhận UI mới. Chưa nghiệm thu trực tiếp trên điện thoại thật.
APK debug không thay thế bản phát hành ký release; cấu hình signing release
và các giới hạn AI/App Check đã ghi ở đợt trước vẫn áp dụng.
Build vẫn có cảnh báo tương thích KGP của các plugin Firebase/mobile_scanner
với phiên bản Flutter tương lai; không chặn APK hiện tại.

Đề xuất tiếp theo: nghiệm thu trên thiết bị Android thật; không tự triển khai
thêm giai đoạn hoặc thay đổi tính năng.
