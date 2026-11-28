# Bổ sung 500 thực phẩm có ảnh — 19/11/2026

Phạm vi: mở rộng Food Catalog thuộc Giai đoạn 4 theo yêu cầu người dùng. Ưu tiên đa dạng món Việt, nguyên liệu, trái cây, đồ uống và sản phẩm đóng gói. Chỉ chọn mục có ảnh phù hợp và đủ kcal/protein/carb/fat có nguồn; bỏ qua mục không đạt. Không triển khai giai đoạn mới.

## Dữ liệu và ảnh

- Đúng **500 mục mới cho danh mục chung**: 351 sản phẩm Open Food Facts, 129 bản ghi USDA và 20 công thức tham khảo HealthMate. Trong 20 công thức có 19 món ăn Việt và sữa bắp ở nhóm đồ uống.
- Có rau củ/nấm, hạt/đậu/ngũ cốc, thịt/hải sản, sữa/phô mai, trái cây, đồ uống, bánh/tráng miệng, gia vị và món chế biến. Sản phẩm đóng gói chiếm phần lớn nguồn đáp ứng đồng thời ảnh và nhãn dinh dưỡng; không coi đây là 500 món Việt.
- Mỗi mục có một ảnh WebP 512×512 cục bộ, tên/ID khớp, nguồn/tác giả/giấy phép và SHA-256 riêng. Giữ tỷ lệ ảnh trên nền trắng, không phóng lớn ảnh nguồn. 500 ảnh mới + 379 ảnh cũ = **879 ảnh**; giữ nguyên 121 mục cũ bị ẩn vì thiếu ảnh đạt yêu cầu.
- Duyệt ảnh qua contact sheets và đối chiếu tiêu đề nguồn/trạng thái thực phẩm. Bỏ ảnh sai món, khác biến thể, tay che bao bì, lọ đựng lại thực phẩm khác và trường hợp dinh dưỡng/khối lượng không rõ. Quyết định lựa chọn và loại trừ được lưu trong `data/food_catalog/additions-photo-selection.json` và `additions-photo-rejections.json`.
- USDA giữ nguyên giá trị nguồn và FDC ID; bổ sung tên hiển thị tiếng Việt/ảnh và nhãn `dataSource: usda`. Các ID này đã có trong kho tham khảo offline nên được hợp nhất theo ID, không tạo bản trùng.
- Kho offline sau hợp nhất: **11.732 ID riêng biệt**, tăng 371 so với 11.361. Việc tạo 500 mục mới trong Firestore không đồng nghĩa thêm 500 ID mới vào kho tham khảo offline.

## Nguồn dinh dưỡng và giới hạn

- OFF: bản ghi từ API production chính thức, nhãn cơ sở `100g`, đủ bốn chỉ số chính, không lỗi chất lượng nguồn, kiểm cân bằng khối lượng/năng lượng. Loại mục khai báo theo ml/cl/l; không đổi ml thành g. Giá trị cộng đồng có thể sai hoặc thay đổi theo bao bì; giữ nhãn tham khảo/ước tính, barcode và đường dẫn đối chiếu. Không thêm vi chất bị thiếu. Natri/khoáng chất nguồn g được đổi sang mg theo model ứng dụng.
- USDA: dùng bộ SR Legacy/current đã được lưu và kiểm tra nguồn trong repository; không suy dinh dưỡng từ ảnh.
- Công thức món Việt: công bố lượng nguyên liệu VDD 2007 và khối lượng thành phẩm giả định; kcal/macro được tính lại từ các tham chiếu. Nước bổ sung/bay hơi phản ánh qua yield giả định. Dừa già được giả định xay nguyên thịt với nước, không lọc bã; không đánh đồng khối lượng dừa già với nước cốt dừa. Không khẳng định đây là kết quả phân tích món ăn chụp trong ảnh hoặc công thức do VDD/tác giả ảnh công bố.
- Công thức dùng sai nguyên liệu (ví dụ miến dong thay bột năng), ảnh trái trạng thái và món không có ảnh phù hợp bị loại.

## Giấy phép

- OFF database ODbL 1.0 / contents DbCL 1.0: xuất riêng bản dẫn xuất machine-readable `assets/nutrition/catalog-additions-off-2026-11-19.json`, đồng thời đóng gói trong Flutter. Bản collective chứa USDA, công thức HealthMate và phần OFF này.
- Ảnh OFF CC BY-SA 3.0; ảnh Flickr chỉ dùng giấy phép tái sử dụng CC BY/CC BY-SA/CC0/public domain được ghi trên từng bản ghi. Mỗi ảnh giữ tác giả, URL gốc, phiên bản giấy phép và mô tả chuyển đổi; không dùng NC/ND.
- Chi tiết: `assets/nutrition/CATALOG-ADDITIONS-NOTICES.md`, `assets/food_photos/ATTRIBUTION.md` và manifest. Giấy phép ảnh không được áp dụng sang code.

## Tích hợp

- Loader Flutter đọc bộ bổ sung độc lập; kiểm tra toàn bộ trước khi hợp nhất. Tệp thiếu/hỏng, ID trùng hoặc dinh dưỡng không hợp lệ không cài một phần bản bổ sung. Các nguồn gốc còn lại vẫn hoạt động.
- Giữ cùng ảnh/credit trong registry Flutter và admin local. Bộ phân loại hiển thị hải sản/nấm đúng nhóm hiện có; sữa bắp ở đồ uống. Không thêm listener, SDK, database hay dependency.
- Publisher `tool/publish_food_additions.cjs` chỉ tạo document mới với precondition `exists:false`; mỗi món đi kèm audit trong cùng commit. Phát hiện trùng ID/tên/barcode; chụp baseline, kiểm tra lại giữa các batch và đọc lại món/audit. Không sửa/xóa dữ liệu người dùng, ảnh hoặc trạng thái các món cũ.
- Review cuối trước ghi: project `healthmate-app-20261013`, 500 document hiện có, 500 dự kiến tạo, 0 skip, 0 conflict. Baseline trùng nguyên vẹn với snapshot ban đầu.

## Kiểm tra và trạng thái phát hành

- Đã tạo thành công **500 document món + 500 audit** trên project đã review; readback khớp nội dung và timestamp. Đối chiếu toàn bộ 500 document cũ với snapshot ban đầu: không thay đổi.
- Snapshot độc lập sau ghi: **1.000 mục**, trong đó **879 mục có ảnh đủ điều kiện hiển thị**, 121 mục cũ có `isActive:false`. 378 mục legacy chưa có field `isActive` tiếp tục dùng mặc định hiển thị của repository; không ghi lại các mục cũ để chuẩn hóa field.
- Kiểm thử cuối: Flutter **1.436 qua/1 skip tùy chọn** (5 phút 40 giây), admin **177/177**, tool **68/68**; analyze không có lỗi (51,4s), format và diff-check qua. SHA-256/bản sao admin đủ 879 ảnh, metadata 379 ảnh cũ giữ nguyên.
- Lệnh/kết quả chi tiết và hai lỗi lượt đầu đã sửa được ghi ở phần đầu `docs/test-report.md` và `docs/implementation-progress.md`. Bằng chứng nghiên cứu, contact sheets, logs và readback được lưu ở `build/catalog-additions-*` (ignored, không đưa token/credential vào source).

Ảnh mới cần bản Flutter được rebuild/chạy lại; admin local cần tải lại. Không triển khai Hosting, Functions, Rules, push Git hoặc phát hành APK trong phạm vi này. Hosting/bản app đã cài trước đây không tự nhận các asset mới.
