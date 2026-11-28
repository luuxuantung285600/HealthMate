# Giai đoạn 4 — Món API Việt Nam và phân trang admin, 28/11/2026

## Kết quả thực tế

- Đã xuất bản trên https://healthmate-admin-vn.web.app/.
- Thêm 4 món có ảnh đã duyệt vào Firebase, kèm 4 audit. Đọc lại khớp payload và timestamp; toàn bộ 1.000 document cũ giữ nguyên, kể cả 121 mục đang ẩn.
- Danh mục chung hiện **1.004 mục: 883 hiển thị, 121 ẩn**. Còn thiếu **1.117 mục hiển thị** so với mục tiêu 2.000. Không cộng kho tham khảo offline để nói đã đạt mục tiêu.
- Người dùng đã chọn giữ điều kiện liên quan Việt Nam, chỉ nhập phần xác minh được và báo số thiếu. Đồng thời yêu cầu ảnh thật, không người/bộ phận người, không vật che hoặc nội dung chèn; ưu tiên nền trắng.

| Mã nguồn | Tên trong app/admin | Ngày cập nhật bản ghi nguồn |
| --- | --- | --- |
| 3073781110685 | Phô mai viên Belcube vị truyền thống | 2026-03-05 |
| 8886467100086 | Snack khoai tây Pringles vị kem chua và hành | 2026-11-18 |
| 8934563185152 | Mì Hảo Hảo vị kimchi | 2026-01-18 |
| 8936221041763 | Mì Omachi vị sườn hầm ngũ quả | 2026-11-01 |

## Nguồn và lựa chọn

- Open Food Facts: tải bản xuất CSV cho thẻ thị trường Việt Nam ngày 28/11, có 1.739 mục trước lọc. Sau đối chiếu ID đã có và nguồn nghiên cứu trước, chọn ứng viên có đủ bốn chỉ số trên cơ sở 100 g; không suy ml thành g.
- Đối chiếu 152 bản ghi qua API product chính thức, dưới 15 lượt/phút: 120 không có ảnh mặt trước, 2 có lỗi chất lượng nguồn, 30 còn lại được duyệt ảnh. Chọn 4 ảnh gốc có nền trắng và sản phẩm rõ, không tay/chân/mặt người, vật che hoặc watermark. Không dùng ImageGen hoặc chỉnh ảnh bằng AI; file ảnh phục vụ vẫn là URL ảnh gốc của nguồn.
- Đây là một đợt ứng viên được kiểm tra, không phải khảo sát hết mọi thực phẩm ở Việt Nam. Các nguồn ảnh nhận diện món thường không có dinh dưỡng theo khẩu phần; bộ ViFoodLabel 2026 có điều kiện phi thương mại nên chưa đưa vào bản này. Không thêm dữ liệu nước ngoài thiếu căn cứ liên quan Việt Nam để tăng số lượng.
- Ngày nêu trong bảng là `last_modified_t` của bản ghi, không phải năm ra mắt sản phẩm hoặc năm phân tích dinh dưỡng. Dữ liệu chép từ nhãn bởi cộng đồng vẫn được gắn tham khảo/ước tính; vi chất chưa có được để thiếu, không điền số 0.
- Database ODbL 1.0 / contents DbCL 1.0; ảnh CC BY-SA 3.0 và credit nguồn được giữ theo bản ghi. Bản dẫn xuất machine-readable được công bố tại https://healthmate-admin-vn.web.app/data/api-vietnam-2026-11-28.json.
- Hướng dẫn chính thức: https://openfoodfacts.github.io/openfoodfacts-server/api/ và https://openfoodfacts.github.io/openfoodfacts-server/api/tutorials/license-be-on-the-legal-side/.

## Luồng ứng dụng và admin

- Giữ dữ liệu/ảnh cũ. Món mới chỉ lưu tại `food_catalog`; app gộp bằng repository hiện có và nhận URL ảnh từ Firestore. Không thêm JSON hoặc ảnh mới vào Flutter assets, không tạo backend hoặc dependency mới.
- Admin có đủ tên, tên tương đương, nhóm, cơ sở khẩu phần, kcal/macros, chất xơ/đường/natri nếu nguồn có, barcode, nguồn, ảnh/credit và căn cứ dữ liệu. Có thể sửa thông tin, đổi URL ảnh, ẩn/khôi phục như món khác; thay đổi được xác nhận bằng transaction/audit.
- Bản sao đã nhập thuộc quyền quản lý của admin; không tự đồng bộ đè giá trị admin đã sửa từ Open Food Facts. Nhật ký người dùng tiếp tục giữ snapshot, không bị sửa theo danh mục.
- Bổ sung số trang, khoảng trang có dấu …, nút cuối và ô nhảy trang (hỗ trợ Enter). Tìm/lọc toàn bộ kết quả trước khi chia 25 mục/trang; lọc mới về trang 1, dữ liệu realtime thu hẹp tự kẹp về trang hợp lệ. Chuyển trang không tạo listener hoặc query mới.
- Số lượng dữ liệu thực phẩm tải đầy đủ vẫn bị chặn ở 5.000 mục theo hợp đồng sẵn có. Chưa triển khai lại hệ thống tìm kiếm server cho danh mục lớn hơn.

## Kiểm tra đã chạy

| Kiểm tra | Kết quả |
| --- | --- |
| `node --test admin-web/test/*.test.mjs` | 192/192 qua |
| `npm run check --prefix admin-web` | Qua |
| `node --test tool/api_foods.test.cjs` | 4/4 qua |
| Admin SDK + Auth/Firestore Emulator, project demo cố định | 12/12 qua, có tạo/sửa qua payload form/ẩn/khôi phục món API và giữ credit/căn cứ |
| `node admin-web/test/food-pagination.browser.cjs` | 8 cấu hình Chrome qua: 1440/1024/390/320 px, sáng/tối; fixture 2.000 mục, nhảy bằng số/Enter, lỗi nhập, realtime và tìm kiếm |
| Flutter API catalog, visibility, realtime suites | 15/15 qua |
| `flutter analyze --no-pub` | No issues found, 130,4 giây |
| `dart format test/api_catalog_test.dart` | Đã định dạng; kiểm tra cuối không còn thay đổi |
| `git diff --check` trên file sửa | Qua |

Lượt Emulator đầu thất bại do bản ghi chứa nhiều field tùy chọn rỗng cùng metadata ảnh/nguồn làm vượt giới hạn đánh giá Rules. Builder đã bỏ các field chưa có dữ liệu; các giá trị 0 xác nhận từ nguồn vẫn giữ. Chạy lại full SDK 12/12 qua, không bỏ assertion hoặc nới Rules. SHA-256 Rules production sau chuẩn hóa khớp source đang test: `6a38143409b6911a32c90c05af5bda7cbf677749050c4ac5eacd227fbad2dccb`.

Smoke browser tổng quát cũ `browser-identity.cjs` không qua do fixture kỳ vọng 9 mục menu/50 bài tập trong khi source đã có 11 mục/60 bài; không thay đổi assertion cuối cùng của file này. Bộ browser tập trung thực phẩm mới kiểm tra chức năng và layout thật, không truy cập production.

## Phát hành và bằng chứng

- Hosting chỉ thay `app.mjs`, `list-model.mjs`, `appearance.css` và thêm JSON dẫn xuất; giữ nguyên 945 file khác cùng cấu hình/CSP đang chạy. Version: `sites/healthmate-admin-vn/versions/a1613df3da0a05dd`. Đọc lại file manifest/config và bốn URL công khai khớp nội dung đã review.
- Firestore: importer chỉ `create` món và audit với `exists:false`; kiểm baseline trước ghi, không tự retry ghi khi kết quả không rõ. Đọc lại 4 món + 4 audit và kiểm mọi document cũ không thay đổi.
- Bằng chứng tại `build/catalog-api-20261128/`: API snapshots, ảnh review/contact sheets, logs, `catalog-release-final/verified.json`, `hosting-review/verified.json`, `food-browser/results.json`.
- Không deploy Rules/Functions, đổi gói dịch vụ hoặc đụng dữ liệu cá nhân. Chưa nghiệm thu Android vật lý; test parsing/snapshot và luồng đồng bộ hiện có đã qua.
- Người dùng tải lại trang admin (Ctrl+F5). Bản app hỗ trợ danh mục Firestore/ảnh URL hiện có chỉ cần kết nối và tải lại danh mục; chưa build APK mới.
- Đề xuất tiếp: tiếp tục bổ sung Giai đoạn 4 khi có thêm nguồn Việt Nam và ảnh đạt yêu cầu; chưa chuyển giai đoạn khác.
