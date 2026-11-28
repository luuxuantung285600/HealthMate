'use strict';
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const root = path.resolve(__dirname, '..');
const version = 'vietnam-api-20261128-v1';
const normalize = s => String(s ?? '').normalize('NFD').replace(/\p{M}/gu,'').replace(/đ/g,'d').toLowerCase().replace(/\s+/g,' ').trim();
function convertProduct(p, selection, retrievedAt) {
  const fail = reason => { throw Error(`${p?.code || 'unknown'}: ${reason}`); };
  if (!/^\d{8}$|^\d{12,14}$/.test(p?.code ?? '') || p.code !== selection.code) fail('invalid identity');
  if (!p.countries_tags?.includes('en:vietnam')) fail('Vietnam market not documented');
  if (!Number.isFinite(p.last_modified_t) || !Number.isFinite(Date.parse(retrievedAt)) || p.last_modified_t < Date.parse('2023-01-01')/1000 || p.last_modified_t*1000 > Date.parse(retrievedAt)) fail('source date outside review window');
  if (p.nutrition_data_per !== '100g' || /\d\s*(?:ml|cl|l)\b/i.test(`${p.quantity || ''} ${p.serving_size || ''}`)) fail('mass basis not established');
  if (p.data_quality_errors_tags?.length || p.obsolete || p.no_nutrition_data) fail('source quality error');
  const name = selection.name.trim();
  if (!name || name.length > 100) fail('invalid display name');
  const url = p.image_front_url;
  if (!/^https:\/\/images\.openfoodfacts\.org\/images\/products\/[\w./-]+$/.test(url || '')) fail('missing official front image');
  const review = selection.visualReview;
  if (!review?.whiteBackground || !review.noPeople || !review.noObstruction || !review.noWatermark || !review.realProductPhoto || review.sourceUrl !== url || !/^[a-f0-9]{64}$/.test(review.sha256 || '')) fail('photo not reviewed');
  const n = p.nutriments || {};
  const food = {id:`off-${p.code}`,name,
    alternateNames:[...new Set([p.product_name_vi,p.product_name,p.product_name_en,p.brands].filter(v=>typeof v==='string'&&v.trim()&&v.length<=100))].slice(0,8),
    category:selection.category || 'Thực phẩm đóng gói',servingBasis:'per_100g',unit:'g',
    sourceLabel:'Open Food Facts · © người đóng góp · dữ liệu nhãn tham khảo',sourceUrl:`https://world.openfoodfacts.org/product/${p.code}`,
    isEstimated:true,isActive:true,barcode:p.code,
    photo:{mode:'custom',url,title:`${name} · ảnh sản phẩm từ Open Food Facts`,author:'Open Food Facts contributors',sourceUrl:`https://world.openfoodfacts.org/product/${p.code}`,license:'CC BY-SA 3.0',licenseUrl:'https://creativecommons.org/licenses/by-sa/3.0/'},
    nutritionEvidence:{method:'barcode',basis:'100 g sản phẩm ở trạng thái bán; không quy đổi ml sang g',
      note:`Nguồn: Open Food Facts API; cập nhật bản ghi ${new Date(p.last_modified_t*1000).toISOString().slice(0,10)}; tải ${retrievedAt.slice(0,10)}. Có thẻ thị trường Việt Nam tại lúc tải. Đây là ngày cập nhật dữ liệu, không phải năm ra mắt sản phẩm. Dinh dưỡng do cộng đồng chép từ nhãn, chưa được HealthMate kiểm nghiệm độc lập. Database ODbL 1.0 / contents DbCL 1.0. Bản dẫn xuất: https://healthmate-admin-vn.web.app/data/api-vietnam-2026-11-28.json. Admin quản lý bản sao này; không tự ghi đè từ API.`},
  };
  for (const [source,target,max] of [['energy-kcal','kcalPer100g',1000],['proteins','proteinGPer100g',100],['carbohydrates','carbsGPer100g',100],['fat','fatGPer100g',100]]) {
    const value=n[source+'_100g'];if(typeof value!=='number'||!Number.isFinite(value)||value<0||value>max)fail('missing/invalid '+source);food[target]=value;
  }
  if(food.proteinGPer100g+food.carbsGPer100g+food.fatGPer100g>101)fail('macros exceed mass');
  if(food.kcalPer100g===0&&(food.proteinGPer100g>1||food.fatGPer100g>1))fail('inconsistent energy');
  if(typeof n.fiber_100g==='number'&&n.fiber_100g>=0&&n.fiber_100g<=100)food.fiberGPer100g=n.fiber_100g;
  const extras={};
  for(const [source,key,factor,max] of [['sugars','sugar',1,100],['saturated-fat','saturatedFat',1,100],['sodium','sodium',1000,100000]]){
    const value=n[source+'_100g'];if(typeof value==='number'&&Number.isFinite(value)&&value>=0&&value*factor<=max)extras[key]=Math.round(value*factor*1000)/1000;
  }
  if(Object.keys(extras).length)food.extraNutrientsPer100g=extras;
  const serving=String(p.serving_size||'').match(/^(\d+(?:\.\d+)?)\s*g$/i);
  if(serving&&Number(serving[1])>0&&Number(serving[1])<=2000){food.servingLabel='khẩu phần ghi trên nhãn';food.servingGrams=Number(serving[1]);}
  return food;
}
function build(selection, existing, sourceDirectory) {
  const ids=new Set(existing.map(f=>f.id)),codes=new Set(existing.map(f=>f.barcode || (f.id.startsWith('off-')?f.id.slice(4):null)).filter(Boolean));
  const names=new Set(existing.flatMap(f=>[f.name,...(f.alternateNames||[])]).map(normalize));
  const foods=[],rejected=[],evidence=[];
  for(const row of selection){try{
    const raw=JSON.parse(fs.readFileSync(path.join(sourceDirectory,row.code+'.json')));
    const imagePath=path.resolve(sourceDirectory,'../live-images',row.code+'.jpg');
    if(crypto.createHash('sha256').update(fs.readFileSync(imagePath)).digest('hex')!==row.visualReview?.sha256)throw Error('reviewed image changed');
    const food=convertProduct(raw.product,row,raw.retrievedAt);
    if(ids.has(food.id)||codes.has(food.barcode)||names.has(normalize(food.name)))throw Error('existing identity/name/barcode');
    foods.push(food);ids.add(food.id);codes.add(food.barcode);names.add(normalize(food.name));
    evidence.push({code:row.code,createdAt:raw.product.created_t,updatedAt:raw.product.last_modified_t,retrievedAt:raw.retrievedAt,countries:raw.product.countries_tags,nutritionDataPer:raw.product.nutrition_data_per,nutriments:raw.product.nutriments,sourceUrl:food.sourceUrl,imageUrl:food.photo.url,visualReview:row.visualReview});
  }catch(error){rejected.push({code:row.code,reason:error.message});}}
  return {version,license:'ODbL-1.0 / DbCL-1.0',attribution:'© Open Food Facts contributors',licenseUrl:'https://world.openfoodfacts.org/terms-of-use',photoLicense:'CC BY-SA 3.0',foods,evidence,rejected};
}
function main(){
  const selection=JSON.parse(fs.readFileSync(path.join(root,'data/food_catalog/api-vietnam-selection-2026-11-28.json'))).selections;
  const existing=JSON.parse(fs.readFileSync(path.join(root,'build/catalog-api-20261128/existing-foods.json')));
  const result=build(selection,existing,path.join(root,'build/catalog-api-20261128/live-products'));
  const text=JSON.stringify(result,null,2)+'\n';fs.mkdirSync(path.join(root,'admin-web/dist/data'),{recursive:true});
  fs.writeFileSync(path.join(root,'data/food_catalog/api-vietnam-2026-11-28.json'),text);
  fs.writeFileSync(path.join(root,'admin-web/dist/data/api-vietnam-2026-11-28.json'),text);
  console.log(JSON.stringify({foods:result.foods.length,rejected:result.rejected,sha256:crypto.createHash('sha256').update(text).digest('hex')}));
}
module.exports={convertProduct,build,normalize,version};
if(require.main===module)main();
