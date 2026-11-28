# Quản trị nội dung và trợ lý nhập thực phẩm — 19/11/2026

Phạm vi: cập nhật Hosting, quản trị nội dung nghiệp vụ và hỗ trợ nhập món bằng
mã/ảnh. Không làm CMS bố cục, theme, giới thiệu/chính sách.

## Luồng admin mới

- **Quét / tra cứu món:** nhập EAN/UPC/GTIN có checksum, đọc mã từ ảnh nếu
  trình duyệt hỗ trợ BarcodeDetector, hoặc mở món theo ID HealthMate.
- Tra Open Food Facts bằng API công khai, giữ nguồn và bản quyền ảnh. Admin
  phải đối chiếu đúng sản phẩm/biến thể vì đây là dữ liệu cộng đồng.
- Chụp/chọn JPEG/PNG/WebP tối đa 8 MB, giảm còn tối đa 1.600 px. Đọc nhãn/nhận
  diện qua Firebase AI Logic GoogleAIBackend, gemini-3.5-flash-lite. Đã đối
  chiếu tài liệu Firebase AI Logic hiện hành cho Web SDK 13.
- Chỉ gửi ảnh sau đồng ý; không lưu ảnh gốc vào Firestore/localStorage. Không
  thêm Storage upload. Ảnh minh họa catalog vẫn chọn bằng URL HTTPS hoặc registry;
  ảnh phân tích không tự trở thành ảnh minh họa.
- Đối chiếu kết quả và tích xác nhận mới mở form. Lưu là thao tác riêng, có lý
  do, audit nguyên tử, kiểm tra xung đột và đọc lại server. Cùng ID mở bản đã có.
- Quy đổi khi rõ 100 g hoặc gram/khẩu phần; 100 ml cần khối lượng riêng cùng
  căn cứ nguồn. Thiếu kcal/đạm/carb/béo từ chối draft; xơ/đường/natri thiếu vẫn
  chưa biết. OCR không phải phép đo. Ảnh món ăn chỉ cho ước tính, không xác định
  chính xác công thức/khối lượng/dầu/đường.
- Form thêm vi chất được model hỗ trợ, barcode, phân loại thành phần, tối đa
  60 thành phần và xác nhận đã biết thành phần. Metadata FDC/nguồn gốc được giữ.

## Buổi tập và Quest

- Thêm/sửa/ẩn buổi tập và động tác hướng dẫn, xếp thứ tự/lặp động tác, chỉnh
  tập/nghỉ/số vòng. Defaults xuất trực tiếp từ nội dung Flutter hiện có.
- Chỉnh title/description/reason và bước gợi ý meal/water/activity/reflection.
  Giữ giới hạn meal/reflection 1, nước 250 ml, vận động 10 phút; không tắt
  reflection dự phòng. Không chỉnh thuật toán sức khỏe tùy ý.
- Flutter đọc bản server xác nhận khi bật admin runtime. Ẩn động tác làm ẩn
  buổi phụ thuộc. Override ẩn không khôi phục defaults. Buổi đang chạy giữ
  snapshot; Quest đã lưu không tái tạo. Có tải lại sau lỗi nguồn.
- APK cũ cần cài bản mới để đọc các collection này; deploy web không cập nhật
  mã Flutter đã cài trên điện thoại.

## Quyền và phần còn lại

Chỉ admin xác minh email, không bị khóa, được ghi kèm audit. Người dùng đã xác
minh chỉ đọc nội dung chung. Không mở quyền nhật ký sức khỏe riêng, Auth, role,
giao dịch xác minh hoặc audit cũ.

Giá Google Play, hoàn tiền, membership, hạn mức AI tin cậy và provider/IAM vẫn
thuộc Play Console/backend hiện có. Không thêm form giả để tự cấp Premium.
Không bật billing, tạo secret hoặc thêm backend. Biên tập recipe định lượng và
toàn bộ kho offline rộng hơn catalog Firestore chưa được bổ sung trong đợt này.

## AI production chưa được nghiệm thu đầu cuối

Đọc project: billingEnabled=false; Firebase AI Logic, Gemini Developer API và
App Check API đã bật; getConfig trả 200. generateContent bằng CLI OAuth trả
403 PERMISSION_DENIED. Đây không phải luồng Firebase admin + App Check trên
trình duyệt, nên chưa chứng nhận AI/OCR online hoạt động đầu cuối. Không giảm
bảo vệ để vượt lỗi. Cần nghiệm thu bằng admin trên web; nếu vẫn 403, kiểm tra
Firebase Console > AI Logic provider, App Check và quota. Barcode/nhập tay độc lập.

Bằng chứng build/admin-online-update-20261119/ (ignored). Báo cáo kiểm thử/phát
hành cuối ở docs/test-report.md và docs/implementation-progress.md.


Xác nhận cuối: Hosting cuối **946/946** tệp khớp byte; Rules production khớp
hash source. Thử thêm request theo header SDK (API key công khai của app) trả
**401: Firebase App Check token is invalid**, đúng với request ngoài phiên
trình duyệt có attestation. Kết quả OAuth 403 trước đó không đủ để kết luận
provider bị tắt. Chưa nghiệm thu AI/OCR qua phiên admin đã đăng nhập + App Check;
không bỏ attestation để thử. Không thay đổi cấu hình bảo vệ hoặc billing.
