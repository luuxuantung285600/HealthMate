# Kiểm tra luồng luyện tập — 28/11/2026

Phạm vi: bảo trì nhật ký hoạt động (Giai đoạn 6), nối hiển thị với ngân sách dinh dưỡng hiện có. Người dùng chọn cách tính nạp ròng, không giảm mục tiêu ăn do đã tập.

## Hành vi đã sửa

- Trước đây bộ chọn MET/kcal chỉ có ở tổng kết. Nay màn hình đang tập cũng cho chọn cách tập phù hợp và xem kcal ước tính sau ít nhất 60 giây vận động. Lựa chọn được giữ khi chuyển sang tổng kết.
- Tổng quan trước đây mất toàn bộ kcal tập khi bất kỳ nhật ký nào chưa có ước tính. Nay hiện tổng phần đã biết với dấu ≥ và lời giải thích, giữ số phút nếu chưa có ước tính nào.
- Hiện phép tính nạp ròng bằng lượng ăn trừ điều chỉnh vận động đã được xác nhận. Mục tiêu gốc 1.800 kcal, ăn 1.200, vận động được tính 200 → nạp ròng 1.000, còn 800. Repository vẫn biểu diễn tương đương bằng ngân sách 1.800 + 200 − 1.200; không sửa dữ liệu bữa ăn.
- Chỉ cho vận động được xác nhận ngoài mức thường ngày tác động đến ngân sách, theo quy tắc chống tính trùng có sẵn. Số kcal tập hiển thị có thể lớn hơn phần được tính vào ngân sách; không phải mọi buổi được ghi đều tự động được khấu trừ.

Giữ nguyên nguồn MET, công thức, giới hạn tuổi 19–59, cân nặng phải được ghi trước lúc tập và nhãn ước tính. Thời gian nghỉ/tạm dừng không được tính. Không thay schema, Security Rules, dependency hoặc ghi dữ liệu production. Không sử dụng cảm biến để đo calo.

## File trong phạm vi

- `lib/features/activity/presentation/activity_energy_editor.dart`
- `lib/features/activity/presentation/workout_session_screen.dart`
- `lib/features/dashboard/presentation/dashboard_screen.dart`
- `lib/features/dashboard/presentation/widgets/mfp_calories_card.dart`
- `test/workout_energy_flow_test.dart` (mới)
- `docs/implementation-progress.md`, `docs/test-report.md`, tài liệu này.

Working tree đã có nhiều thay đổi từ các tác vụ trước. Không reset hoặc tính toàn bộ diff đó là thay đổi của lần sửa này.

## Kiểm chứng thực tế

Chạy bằng SDK `D:/Flutter/flutter/bin`, tại gốc repository:

```powershell
flutter test --no-pub --concurrency=2 --reporter expanded test/workout_energy_flow_test.dart test/activity_energy_ui_test.dart test/activity_energy_test.dart test/workout_session_test.dart test/workout_flow_design_test.dart test/workout_ux_test.dart test/mfp_ui_test.dart test/dashboard_test.dart
flutter test --no-pub --concurrency=2 --reporter expanded test/workout_experience_test.dart test/workout_tutorial_test.dart
flutter analyze --no-pub
```

- Lượt cuối: **58 qua, 1 skip**; lượt phiên tập/bố cục bổ sung: **30 qua**, cả hai exit 0. Skip là screenshot tùy chọn đã có trước.
- Test tích hợp mới kiểm thời gian vận động thực 64 giây trong 89 giây chạy phiên, lựa chọn MET còn nguyên sau kết thúc, chưa lưu thì chưa ghi nhật ký, lưu một lần rồi cập nhật ngân sách, nhật ký chỉ có phút không che kcal đã biết.
- Test thẻ tổng quan kiểm 1.200 − 200 = 1.000 kcal; còn 800 so với mục tiêu gốc 1.800; lượng ăn vẫn 1.200.
- Analyze: **No issues found, 23,9 giây**, exit 0. Format các Dart file sửa và diff-check qua.
- Trong quá trình viết test mới đã sửa lỗi cú pháp test và vòng đời provider autoDispose của fixture (cần mở tổng quan để đăng ký provider trước khi đọc). Không bỏ assertion để che lỗi.
- Không chạy lại toàn bộ Flutter suite, không test Rules vì không thay dữ liệu/quyền, chưa nghiệm thu trên thiết bị Android.

Logs cục bộ:

- `build/workout-energy-20261128-tests-final.log`
- `build/workout-energy-20261128-session-regression.log`
- `build/workout-energy-20261128-analyze.log`
- `build/workout-energy-20261128-build.log`

## Build Android và việc còn lại

`./tool/build_android.ps1` dừng trước biên dịch: thiếu `%LOCALAPPDATA%/HealthMate/app-check-debug-token.txt`. File debug VS Code cục bộ được README nhắc đến cũng không tồn tại. Không tạo APK mới, không dùng APK cũ làm kết quả lần này và không thay cấu hình bảo vệ để vượt lỗi.

Cần khôi phục token debug đã đăng ký cho môi trường phát triển vào đường dẫn trên, ngoài repository, rồi chạy lại script build chuẩn. Không đưa token vào mã nguồn hoặc log. Chưa yêu cầu tạo/đăng ký credential mới trong lần sửa này.

Nghiệm thu sau khi có build: hồ sơ có ngày sinh phù hợp và cân nặng đã ghi → mở buổi tập → chọn cách tập → vận động đủ ít nhất 1 phút → kiểm kcal khi tập → kết thúc → chọn “Trừ calo tập khi tính lượng nạp ròng” nếu đúng điều kiện → lưu → xem tổng quan của đúng ngày. Kiểm tra thêm bỏ chọn xác nhận, thiếu cân nặng/ngày sinh, nghỉ/tạm dừng và nhật ký cũ chỉ có phút.

Đề xuất tiếp: nghiệm thu Android cho chính luồng này; không triển khai giai đoạn khác.
