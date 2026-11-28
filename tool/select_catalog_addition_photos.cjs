// Explicit visual-review decisions. Indices refer to cached, ordered research.
const fs = require('node:fs');
const base = 'build/catalog-additions-20261119/';
const file = 'data/food_catalog/additions-photo-selection.json';
const read = f => JSON.parse(fs.readFileSync(f, 'utf8'));
const selection = read(file);
const candidates = read(base + 'off-candidates.json');
const rows = `
1|Sữa chua nguyên vị Dalat Milk|Sữa và chế phẩm
2|Snack cua Kinh Đô|Đồ ăn nhẹ
3|Cà phê rang xay Trung Nguyên Sáng Tạo 1 (bột)|Đồ uống
4|Sữa chua có đường Dalat Milk|Sữa và chế phẩm
5|Bánh xốp kem phô mai Nabati Richeese|Bánh
6|Bơ đậu phộng mịn Golden Farm|Hạt và đậu
7|Bánh bắp phô mai Masita|Đồ ăn nhẹ
8|Khoai tây Lay’s Wavy thăn bò nướng Texas|Đồ ăn nhẹ
12|Sốt mayonnaise Simply|Gia vị
15|Sữa chua ít đường TH true Yogurt|Sữa và chế phẩm
19|Granola ngũ cốc giòn Pete’s|Ngũ cốc
20|Mì Indomie Mi Goreng Iga Penyet|Ngũ cốc
21|Bánh hoa cúc ngàn lớp Fe’sta|Bánh
22|Sữa chua không đường Vinamilk|Sữa và chế phẩm
23|Bánh bắp muối biển Änglamark|Đồ ăn nhẹ
24|Bánh baguette bơ tỏi C’est Bon|Bánh
26|Bánh quy kẹp kem chanh YBC Levain|Bánh
28|Bơ hạt phỉ cacao Golden Farm|Hạt và đậu
30|Đậu phộng da cá vị phô mai Poca|Đồ ăn nhẹ
31|Phô mai chế biến Vinamilk|Sữa và chế phẩm
34|Mì Omachi sốt bò bằm|Ngũ cốc
35|Bánh Orion Choco Pie|Bánh
36|Bánh quy AFC vị rau|Bánh
41|Snack bắp Karamucho phô mai cay|Đồ ăn nhẹ
43|Kẹo marshmallow Haribo Chamallows Party|Đồ ăn nhẹ
46|Mì 3 Miền chay lá đa|Ngũ cốc
47|Khoai tây O’Star vị tự nhiên|Đồ ăn nhẹ
51|Snack Poca mực lăn muối ớt|Đồ ăn nhẹ
58|Snack tôm Oishi cay đặc biệt|Đồ ăn nhẹ
59|Bánh mì sandwich Staff|Bánh
60|Khoai tây Swing gà Teriyaki Osaka|Đồ ăn nhẹ
61|Kẹo Mallow Bombs Chocolate Explosion|Đồ ăn nhẹ
62|Bắp rang Cinema caramel và bơ|Đồ ăn nhẹ
63|Kẹo mềm Sugus hương trái cây|Đồ ăn nhẹ
64|Bánh quy kẹp kem dâu Imperial|Bánh
65|Mì xào Koreno Volcano gà cay|Ngũ cốc
66|Khoai tây Lay’s Wavy phô mai Cheddar|Đồ ăn nhẹ
67|Kẹo Mallow Bombs Mango Explosion|Đồ ăn nhẹ
68|Thịt nguội Montesano Jamón Serrano|Thịt chế biến
69|Snack cà chua Oishi Tomati|Đồ ăn nhẹ
70|Kẹo bạc hà chanh Himalaya Salt|Đồ ăn nhẹ
71|Sô cô la Lindt Lindor Assorted|Đồ ăn nhẹ
72|Bánh đậu xanh Nguyên Hương|Bánh
73|Khoai tây Slide barbecue|Đồ ăn nhẹ
74|Yến mạch ăn liền Quaker|Ngũ cốc
76|Sô cô la đen cam The Belgian|Đồ ăn nhẹ
78|Snack Poca bò lúc lắc|Đồ ăn nhẹ
79|Bánh quy hạt sô cô la Goody Chips|Bánh
82|Khoai tây Lay’s sườn nướng BBQ Brazil|Đồ ăn nhẹ
84|Bánh tráng Mr. Rice|Ngũ cốc
87|Mì Koreno Jumbo bò cay|Ngũ cốc
88|Đậu lăng đóng hộp Fiamma Vesuviana|Hạt và đậu
89|Thanh hạt Nut Butter Bru roasted peanut caramel|Đồ ăn nhẹ
90|Ngũ cốc Uncle Tobys Oat Crisp mật ong mắc ca|Ngũ cốc
91|Bánh mì sandwich lạt Le Pain Doré|Bánh
92|Mứt xoài khế Le Fruit|Trái cây
93|Thanh protein sô cô la đen Marou Ironbar|Đồ ăn nhẹ
94|Bánh brownie hạt sô cô la Eurocake|Bánh
98|Muesli sô cô la và hạt Yogood|Ngũ cốc
99|Mì udon Tanoshi|Ngũ cốc
100|Cốt bò kho Quốc Việt|Gia vị
101|Snack mì trẻ em Vifon|Đồ ăn nhẹ
102|Bánh mì tươi sandwich chà bông Kinh Đô|Bánh
104|Snack bắp Cornae vị bắp|Đồ ăn nhẹ
105|Bánh quy thuần chay Dileo Vivisano hạt sô cô la|Bánh
107|Bánh Oreo Thins kem Vanilla Mousse|Bánh
108|Phi lê cá tra đông lạnh Basa|Cá và hải sản
109|Kim chi chay Wimchi|Rau củ
114|Kẹo trái cây Welch’s Fruit Snacks|Đồ ăn nhẹ
115|Thanh hạt Thunderbird pecan kỷ tử dẻ cười|Đồ ăn nhẹ
117|Ngũ cốc Kellogg’s Coco Loops|Ngũ cốc
118|Cà phê đen hòa tan Việt Nam (bột)|Đồ uống
119|Phô mai feta Pâturages|Sữa và chế phẩm
121|Bánh tráng L’Asie Idéal|Ngũ cốc
125|Sô cô la sữa Hạt Ngọc Ca mắc ca|Đồ ăn nhẹ
127|Mì Samyang Buldak Cream Carbonara|Ngũ cốc
128|Mì Samyang Buldak Rosé|Ngũ cốc
129|Kem phết cacao Hershey’s|Đồ ăn nhẹ
130|Xúc xích heo Vissan|Thịt chế biến
131|Khoai tây Lay’s Stax tôm hùm cay|Đồ ăn nhẹ
133|Mì Vifon Ramen nước tương|Ngũ cốc
134|Sốt basil pesto Saclà Free From|Gia vị
135|Bánh chà bông sốt Singapore D’Art|Bánh
136|Phô mai mozzarella Organic Valley|Sữa và chế phẩm
141|Bắp rang Candy Pop M&M’s|Đồ ăn nhẹ
142|Bánh tráng cuốn Spring Home|Ngũ cốc
143|Sốt mè rang Hellmann’s|Gia vị
147|Lát thịt chay An Nhiên|Thực phẩm chay
148|Sốt pesto đỏ Colavita|Gia vị
149|Bánh quy Tipo Chocochip|Bánh
150|Khoai tây Slide gà nướng Hàn Quốc|Đồ ăn nhẹ
151|Bơ hạnh nhân trắng biona|Hạt và đậu
152|Sốt spaghetti Golden Farm vị truyền thống|Gia vị
153|Gnocchi khoai tây Ciao Italia|Ngũ cốc
155|Khoai tây Swing vị bít tết|Đồ ăn nhẹ
156|Cơm gà cà ri dừa Weight Watchers|Món quốc tế
157|Bánh mì sandwich Otto nhân bơ sữa|Bánh
158|Thanh protein Nature’s Tribe đậu phộng toffee|Đồ ăn nhẹ
159|Bánh quy hạt Orion Gouté|Bánh
161|Bột sương sáo đen 3K|Gia vị
163|Mứt dâu Golden Farm|Trái cây
164|Kem đặc có đường Ngôi Sao Phương Nam|Sữa và chế phẩm
167|Đậu lăng xanh hữu cơ Lotus|Hạt và đậu
168|Bánh biscotti sô cô la Pan Ducale|Bánh
171|Phở sợi vuông Mr. Rice (khô)|Ngũ cốc
172|Thịt nguội Ranou Le Paris giảm muối|Thịt chế biến
173|Bánh đậu xanh trái cây Rồng Vàng Hoàng Gia|Bánh
180|Thanh sô cô la Nature’s Tribe Paleo Mix|Đồ ăn nhẹ
181|Hạnh nhân phủ sô cô la đen Beryl’s|Đồ ăn nhẹ
182|Bánh mì lúa mạch đen nguyên cám Pema hạt hướng dương|Bánh
183|Khoai tây Pommes Duchesses Casino|Rau củ
184|Mì ly Koreno vị nguyên bản|Ngũ cốc
185|Mì xào Koreno Volcano gà|Ngũ cốc
186|Sô cô la sữa Morinaga Dars|Đồ ăn nhẹ
187|Thịt heo hầm Vissan|Thịt chế biến
189|Bột cỏ lúa mì Amazing Grass|Rau củ
190|Bánh quy Pepperidge Farm Milano sô cô la đen|Bánh
191|Trái cây nghiền táo chuối Andros Fruit Me Up|Trái cây
192|Bánh quy bơ LU La Collection Française|Bánh
193|Sữa chua men sống TH true Yogurt trái cây tự nhiên|Sữa và chế phẩm
194|Bánh Choo Choo Cake Bites phô mai sữa|Bánh
195|Xoài sấy dẻo Lương Huy|Trái cây
196|Bánh English muffin Woolworths|Bánh
197|Dâu táo sấy thăng hoa DJ&A|Trái cây
198|Khoai tây que Saint Eloi nướng lò|Rau củ
199|Sữa chua Hy Lạp Kolios Vital|Sữa và chế phẩm
200|Mận khô Cora Pruneaux d’Agen|Trái cây
202|Salami thuần chay Vegh’s|Thực phẩm chay
206|Thanh protein NatureZen vị sô cô la|Đồ ăn nhẹ
207|Sô cô la đen Poulain Noir Extra|Đồ ăn nhẹ
210|Bánh quy Ritz lúa mì|Bánh
211|Kẹo vòng cổ Look-O-Look|Đồ ăn nhẹ
212|Kẹo mút Look-O-Look Sucettes Messages|Đồ ăn nhẹ
213|Sốt satay Thai Choice|Gia vị
214|Ngũ cốc Kellogg’s Corn Flakes|Ngũ cốc
215|Cà phê hòa tan G7 3 trong 1 (bột)|Đồ uống
216|Muesli Monster Free & Lo|Ngũ cốc
219|Snack rong biển Jayy’s Crunch truyền thống|Đồ ăn nhẹ
220|Dầu hào Maggi|Gia vị
222|Kim chi cải thảo cắt lát Bibigo|Rau củ
223|Bánh Karo trứng tươi chà bông|Bánh
224|Mì cải bó xôi hữu cơ MM Bio|Ngũ cốc
225|Sốt salsa ngọt Absolute Organic|Gia vị
227|Đậu lăng xanh nguyên hạt McKenzie’s|Hạt và đậu
228|Gạo hạt dài Swang (khô)|Ngũ cốc
229|Lạp xưởng Vissan Mai Quế Lộ|Thịt chế biến
230|Mì khoai tây Cung Đình tôm chua cay|Ngũ cốc
231|Snack khoai tây Nongshim Postick|Đồ ăn nhẹ
232|Mì Vifon vị gà|Ngũ cốc
233|Mì Vifon vị tôm|Ngũ cốc
240|Bò nướng chay An Nhiên|Thực phẩm chay
242|Bánh Ritz Toasted Chips Cheddar|Bánh
243|Hạt điều nguyên hạt Simply|Hạt và đậu
245|Bánh giòn hạt Mary’s Gone Crackers Cheeze-pleaze tỏi|Bánh
246|Tôm tẩm bột Torpedo đông lạnh|Cá và hải sản
249|Hạt điều rang không muối Tâm Hi|Hạt và đậu
250|Mì Acecook Ippin Tokyo Shoyu Ramen|Ngũ cốc
251|Hạnh nhân rang Tâm Hi|Hạt và đậu
252|Thạch rau câu New Choice hương trái cây tổng hợp|Tráng miệng
253|Snack rong biển Sen Soy Nori Chips Classic|Đồ ăn nhẹ
255|Thịt nguội Coppa Itinéraire des Saveurs|Thịt chế biến
256|Bánh tráng gỏi cuốn Sen Foods|Ngũ cốc
257|Bắp rang Eatâblé Cheesy Kettle Corn|Đồ ăn nhẹ
258|Muối ớt chanh xanh Dh Food Nha Trang|Gia vị
259|Mì chay Safoco thượng hạng|Ngũ cốc
263|Gratin súp lơ trắng và bông cải xanh Bio|Rau củ
268|Tương ớt Bibigo Hot Jang Original|Gia vị
272|Bò lát chay số 2 An Nhiên|Thực phẩm chay
274|Gạo lứt Jasmine hữu cơ Ecoba (khô)|Ngũ cốc
275|Thịt nguội Navidul Jamón de Cebo Ibérico|Thịt chế biến
276|Há cảo Bibigo Mandu tôm hẹ|Món quốc tế
277|Bánh quy Renata Cream Cracker|Bánh
281|Mì Hảo Hảo Chilli Crispy Onion|Ngũ cốc
284|Bánh gạo nướng An vị tự nhiên|Đồ ăn nhẹ
285|Bánh tráng mè nướng Phương Nguyên|Đồ ăn nhẹ
290|Xúc xích que Tarczyński Kabanos Exclusive chilli|Thịt chế biến
291|Bánh Oreo kem việt quất|Bánh
293|Đậu hạt và trái cây sấy Torto|Hạt và đậu
294|Kẹo cà phê Kopiko Cappuccino|Đồ ăn nhẹ
298|Snack Oishi Pillows nhân sô cô la|Đồ ăn nhẹ
299|Mì gạo xoắn Lucka|Ngũ cốc
234|Hạt điều rang muối Vinaca|Hạt và đậu
235|Phở tươi khô Viet San|Ngũ cốc
236|Kem Jungle King What The French Bio|Tráng miệng
237|Bánh Lotte Koala’s March nhân sữa chua|Bánh
238|Bún gạo lứt Bích Chi (khô)|Ngũ cốc
239|Dừa non bào sợi Viet Lotus|Trái cây
301|Kem que sầu riêng Coconut Golden|Tráng miệng
302|Bánh quy hạt Cosy sô cô la yến mạch|Bánh
305|Gạo đen Lotus Rice (khô)|Ngũ cốc
306|Ngũ cốc Kellogg’s Rice Krispies|Ngũ cốc
307|Ngũ cốc Kellogg’s Coco Pops|Ngũ cốc
308|Pudding gạo vani La Laitière|Tráng miệng
309|Bún gạo Suzi Wan (khô)|Ngũ cốc
310|Bánh gạo lứt hữu cơ Sondey|Đồ ăn nhẹ
312|Ngũ cốc Merchant Gourmet Spanish Style Grains|Ngũ cốc
313|Cơm nấm Ben’s Original|Ngũ cốc
314|Ngũ cốc Merchant Gourmet 5 Glorious Grains|Ngũ cốc
317|Gạo Basmati Tilda Pure (khô)|Ngũ cốc
318|Bánh gạo Nature Addicts Rice Crackers paprika|Đồ ăn nhẹ
319|Pudding gạo Ambrosia|Tráng miệng
320|Cá hồi tandoori cơm đen rau củ Picard|Món quốc tế
322|Gạo lứt Golden Sun (khô)|Ngũ cốc
`.trim().split('\n').map(r=>r.split('|'));
rows.push(...fs.readFileSync('data/food_catalog/additions-off-extra-selection.txt','utf8').trim().split(/\r?\n/).map(r=>r.split('|')));
for (const [index, name, category] of rows) {
  const c = candidates[Number(index)];
  if (!c) throw Error('Missing reviewed OFF candidate ' + index);
  if (selection.selections.some(s=>s.key===c.key)) continue;
  selection.selections.push({key:c.key, name, category, kind:'off', barcode:c.code, cropNormalized:[0,0,1,1],fit:'contain',visualReview:'Front package identifies the selected product and flavor; readable, unobstructed package; no people/hands in final frame.'});
}
// These visually plausible search hits fail the source-title/state check.
const rejected = new Set(['usda-sr-168839','usda-sr-168884','usda-sr-169726','usda-sr-170682','usda-sr-170591','usda-sr-170848','usda-sr-170932','usda-sr-172231','usda-sr-172688']);
selection.selections = selection.selections.filter(s=>!rejected.has(s.key));
const flickr = read(base + 'flickr-candidates.json');
for (const i of [420,424,435,451,457,468,480,487,495,499,509,530,538,547,549,566,567,602,606,624,640,703,706,709,713,719,721,725,729,730,733,736,746,749,751,755,761,763,768,769,771,774,777,780,784,788,791,794,797,798,801,804,807,817,819,822,825,828,831,835,838,840,843,846,851,852,871,878,883,885,892,899,900,909,919,921,924,927,945,948,965,970,973,974,977,985,994,997,1004,1006,1012,1016,1026,1032,1034,1048,1060,1065,1066,1070,1076,1086]) {
  const c = flickr[i];
  if (!c || selection.selections.some(s=>s.key===c.key)) continue;
  selection.selections.push({key:c.key,name:c.name,kind:'flickr',photoId:c.row.id,cropNormalized:[0,0,1,1],fit:'contain',visualReview:'Named food and cooking state checked against image and source title; no people or hands in final frame.'});
}
const finalRejected = new Set(read('data/food_catalog/additions-photo-rejections.json').rejectedKeys);
selection.selections = selection.selections.filter(s=>!finalRejected.has(s.key));
fs.writeFileSync(file, JSON.stringify(selection,null,2)+'\n');
console.log('Explicit selections', selection.selections.length);
