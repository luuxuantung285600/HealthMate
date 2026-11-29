# Bổ sung vi chất có nguồn - 29/11/2026

Phạm vi Giai đoạn 4: mở rộng danh mục dinh dưỡng, phần đọc/lưu snapshot và
bảng chi tiết món trên app/admin. Tích hợp trên codex/nutrition, commit nền
e69f4e35055b8682a9445a91bb5a0bd2017bc28b. Giữ nguyên Journal, Quick-Add và
các sửa lỗi audit trong commit của người dùng.

## Kết quả dữ liệu

- Đã đối chiếu toàn bộ 11.732 ID trong kho tham khảo đóng gói; bổ sung
  210.128 giá trị cho 11.147 mục. Đây là số mục offline, **không phải số
  món đang hiển thị online**, cũng không có nghĩa mỗi mục đủ mọi vi chất.
- Hỗ trợ 32 trường ngoài kcal/macros/chất xơ, từ 8 trường cũ. Schema tại
  data/food_catalog/micronutrient-schema.json giữ rõ nhãn, đơn vị và mã USDA.
- Vitamin D có số liệu ở 8.202 mục (3.141 giá trị dương), B12 ở 10.216,
  canxi ở 11.197, iod ở 42. Biotin và iod vẫn thiếu nhiều, không suy từ tên món.
- 20 sản phẩm được bổ sung từ trang hãng: 18 sản phẩm Acecook có béo bão hòa,
  hai loại sữa chua TH có thêm đường/natri/canxi theo phần nguồn công bố.
  Hai bản ghi Vinamilk được đối chiếu thêm với trang hãng; không tính là
  giá trị mới khi số liệu đã tồn tại.
- Không suy vitamin của mì từ bột mì chung, không lấy số của hương vị khác,
  không đổi 100 ml thành 100 g khi chưa có khối lượng riêng.
- Không tự dự đoán hoặc gán xác suất “đúng trên 80%”. Không có tập kiểm
  chứng để bảo đảm xác suất đó. Lời ghi “không thấp hơn 80% giá trị trên nhãn”
  trên trang hãng là quy ước hàm lượng, không phải độ tin cậy của AI.

Báo cáo máy đọc: data/food_catalog/micronutrients-2026-11-29-report.json.
coverageAfter tính cả số 0 được nguồn công bố; positiveCoverageAfter chỉ
đếm số dương. Không coi thiếu dữ liệu là 0.

## Nguồn và kiểm soát chất lượng

1. USDA SR Legacy 2018, Foundation 04/2026 và FNDDS 2021-2023 (bản phát hành
   31/10/2024). Đối chiếu đúng FDC ID, bốn macro, trạng thái thực phẩm và đơn vị.
   Ba archive có SHA256 ghim từ các manifest nguồn sẵn có; không dùng fuzzy
   matching theo tên hoặc coi năm phát hành là năm phân tích mẫu.
2. Bảng thành phần thực phẩm Việt Nam 2007 do FAO lưu. Đọc đúng mã thực phẩm,
   trang PDF, cột Value và Unit; không lấy cột Source cạnh đó. Kiểm tra macro
   trước khi bổ sung. Đồng từ nguồn microgram được đổi sang mg bằng /1000.
   Retinol không bị đổi thành vitamin A RAE; folat tổng và axit folic tách riêng.
3. Các trang hãng:
   - https://acecookvietnam.vn/product/mi-hao-hao/
   - https://acecookvietnam.vn/product/pho-de-nhat/
   - https://acecookvietnam.vn/product/hu-tieu-nhip-song/
   - https://acecookvietnam.vn/product/pho-tron-de-nhat/
   - https://www.thmilk.vn/products/sua-chua-an-co-duong/
   - https://thmilk.vn/products/sua-chua-an-khong-duong/
   - https://www.vinamilk.com.vn/products/sua-chua-an-vinamilk-khong-duong
   - https://www.vinamilk.com.vn/products/pho-mai-vinamilk

URL, hash snapshot/archive, FDC ID hoặc mã/trang/cell PDF được lưu trong overlay
và manifest hãng. Các PDF/HTML thô chỉ ở build/ hoặc cache nguồn, không đưa
credential hay dữ liệu sức khỏe cá nhân vào Git.

Loại 12 giá trị đường mới mâu thuẫn với carb của cùng bản ghi. Ví dụ dưa bở:
nguồn ghi đường 7,89 g nhưng carb 3,6 g; giữ trường đường chưa biết, không
đổi macro để ép số liệu khớp. Bộ lọc cũng chặn béo bão hòa vượt tổng béo.
Giữ nguyên tất cả số đã tồn tại; không sửa lịch sử bữa ăn.

Không thêm số mới khi trang hãng đổi ảnh bao bì hoặc bốn macro không còn khớp.
Đã ghi nhận Miến Phú Hương, sữa chua TH sầu riêng và bản ít đường có khác biệt.
Công thức món Việt chưa có đủ bằng chứng về nguyên liệu/gia vị và hao hụt khi
chế biến vẫn giữ vi chất chưa biết, không giả định giữ lại 100%.

## App và admin

- Bảng chi tiết chia nhóm Thành phần khác / Vitamin / Khoáng chất / Carotenoid.
  Thiếu số liệu hoặc nguồn công bố 0 hiện “—” như yêu cầu; 0 thật vẫn được
  giữ trong dữ liệu để tính tổng. Không gộp các dạng vitamin A/folat.
- Số nhỏ được hiển thị tối đa 6 chữ số thập phân để tránh 0,0001 mcg thành 0.
- Khẩu phần, nhật ký mới, công thức và mẫu bữa giữ các trường mới. Snapshot
  lịch sử tiếp tục dùng số của thời điểm ghi, không được làm giàu hồi tố.
- Admin có thể xem/sửa/gỡ các trường mới, giữ vi chất khác và audit hiện có.
  Trường để trống không tự đổi thành 0.
- Overlay chỉ áp dụng khi ID, tên, nguồn, basis/unit và bốn macro khớp. Hỏng
  overlay không làm mất catalog gốc. Giá trị gốc luôn thắng khi đã tồn tại.

## Hợp đồng lưu trữ

Map extraNutrientsPer100g giữ các key đã khai báo. Vector nutrientVectorV1
giữ nguyên 8 vị trí đầu theo thứ tự cũ; nếu có vi chất mới thì nối đủ 24 vị trí,
thành 32. Không nhận vector độ dài trung gian hoặc key lạ. Các công thức/mẫu
bữa được phép ghép các vector 8/32 đúng số nguyên liệu.

Đọc dữ liệu cũ không thay đổi. App cũ chưa hiểu vector 32 sẽ không có vi chất
của snapshot mới; cần phát hành app mới cùng đợt. Rules mới phải có trước khi
client bắt đầu ghi vector 32. Không nới quyền sở hữu UID, quyền admin hoặc audit.

## Kiểm thử và phát hành

Kết quả trên commit nền e69f4e3:

| Kiểm tra | Kết quả thực tế |
| --- | --- |
| Flutter analyze --no-pub | No issues found |
| Flutter nguồn/vi chất/chi tiết món/fruit-drink | 25/25 qua |
| Admin DOM + dinh dưỡng + validation | 74/74 qua |
| Auth/Firestore Emulator, Rules thực với 5 dòng/6 nguyên liệu | 46/46 qua |
| Tool Node, gồm precondition/audit publisher | 74/74 qua |
| Python kiểm tra dữ liệu mâu thuẫn | 2/2 qua; chặn --write khi thiếu bất kỳ nguồn ghim hash nào |
| Debug APK | Build thành công; asset vi chất trong APK có SHA256 khớp source |
| Model app đọc lại dữ liệu đã phát hành | 1.004 mục đọc được, 9.674 số liệu mới khớp, 538 snapshot khẩu phần 250 g round-trip đúng |

Lượt full Flutter ghi nhận 1.405 qua, 1 bỏ qua, 53 lỗi. Nhiều test còn giả định
nút + mở thẳng MealFormDialog trong khi e69f4e3 đã mở Quick-Add sheet, hoặc
kiểm tra bố cục/điều hướng cũ. Test chi tiết món liên quan được cập nhật thao
tác chọn quick-add-meal và chạy lại qua cùng nhóm 25 test. Không sửa các test
ngoài phần vi chất để tuyên bố toàn ứng dụng đã xanh. Lượt full admin trước
case DOM mới là 194 qua/1 lỗi hash license Lucide đã có từ trước; không đổi
license hoặc hash ghim trong đợt này. Không tuyên bố nghiệm thu toàn bộ app.

Log tại build/micronutrients/e69-*; ảnh QA trong build/food-detail/ là dữ liệu
tham khảo có nguồn, không phải nhật ký của tài khoản production.

Đã có công cụ lập kế hoạch offline tool/plan_micronutrient_release.cjs:
chỉ đề xuất từng trường thiếu khi định danh/nguồn/macro khớp, ghi updateTime
để bước phát hành thiết lập precondition chống ghi đè sửa đổi đồng thời của
admin; tôn trọng map bị gỡ rõ ràng
({} hoặc null). Công cụ không có chế độ ghi cloud hoặc credential.

Sau khi người dùng xác nhận “Triển khai Firebase và cập nhật dữ liệu”, đã
đọc snapshot production mới và thực hiện đợt micro-20261129-v2:

- Project healthmate-app-20261013: 538 mục được bổ sung 9.674 trường số liệu,
  gồm 434 mục hiện và 104 mục ẩn. Giữ nguyên trạng thái ẩn/hiện, macro, tên,
  dữ liệu đã có và bốn mục không khớp nguồn. Có 538 audit create-only.
- Đọc lại xác minh đủ 538 thay đổi, 466 document còn lại nguyên vẹn. Catalog
  vẫn 1.004 mục: 883 hiện, 121 ẩn. Không đọc/ghi users/* hoặc snapshot lịch sử.
- Rules production ban đầu khớp Git nền; đã sao lưu, compile/deploy Rules
  mới và đọc lại source khớp bản kiểm thử. Không deploy indexes/Functions hoặc
  thay gói dịch vụ. Cảnh báo knownNumber không dùng không chặn compilation.
- Hosting healthmate-admin-vn chỉ đổi /app.mjs, /nutrition-values.mjs và
  /validation.mjs; giữ 946 file khác và cấu hình/CSP. Version phát hành:
  sites/healthmate-admin-vn/versions/a4337c2c9734d685. Đã kiểm manifest/config
  và hash nội dung từ ba URL công khai.
- Bản app cũ không tự có giao diện 32 trường; cần cài APK mới hoặc build từ
  source mới. Web admin tải lại Ctrl+F5. Chưa cài/nghiệm thu điện thoại thật.
- Mã nguồn được đưa lên nhánh codex/nutrition theo yêu cầu tiếp theo của
  người dùng. Không sửa các số liệu/thực phẩm còn thiếu căn cứ chỉ để
  đủ bảng. Tỷ lệ 11.147/11.732 là mục có ít nhất một giá trị bổ sung trong kho
  tham khảo, không phải tỷ lệ món online có đủ mọi vitamin/khoáng chất.

Công cụ phát hành tool/publish_micronutrients.cjs ràng buộc source/Rules hash,
baseline Hosting, precondition updateTime theo từng document và audit exists:false.
Chia ba commit nhỏ, có receipt, không tự retry ghi khi trạng thái không rõ.
Backup, manifest, writes, receipts và kết quả readback tại
build/micronutrients/e69-release/ (ignored, không chứa credential).
Asset trong APK: SHA256 b235f8c6acef0c9f027619c4f9564e43a7ce3ae3bf6b975f74dc56a6991c7fff.
Nguồn dữ liệu và UI mới đã triển khai; những chất chưa đủ nguồn giữ “—”.
