import test from 'node:test';
import assert from 'node:assert/strict';
import {barcodeValue,offDraft,imageDraft,lookupBarcode} from '../dist/food-assistant-model.mjs';
import {parseHTML} from 'linkedom';
import {foodAssistantPage} from '../dist/food-assistant-page.mjs';
const code='8938505974194';
const label=()=>({kind:'label',name:'Bánh mẫu',category:'Đóng gói',basis:'per_100g',kcalPer100g:200,proteinGPer100g:5,carbsGPer100g:30,fatGPer100g:7,evidence:'Nhãn ghi trên 100 g: 200 kcal; đạm 5 g; carb 30 g; béo 7 g.'});
const product=()=>({code,product_name:'Bánh mẫu',nutrition_data_per:'100g',nutriments:{'energy-kcal_100g':200,proteins_100g:5,carbohydrates_100g:30,fat_100g:7,sodium_100g:0.1},image_front_url:'https://images.openfoodfacts.org/images/products/893/x.jpg'});
test('barcode checks all supported lengths, separators and bad checksum',()=>{
  for(const raw of ['96385074','036000291452','4006381333931','10012345000017'])assert.equal(barcodeValue(raw),raw);
  assert.equal(barcodeValue('4006 3813-33931'),'4006381333931');
  for(const raw of ['4006381333932','abc','1234567','12345678901'])assert.throws(()=>barcodeValue(raw));
});
test('barcode draft preserves source, attribution and unknown fiber; converts sodium g to mg',()=>{
  const draft=offDraft(product(),code);assert.equal(draft.data.extraNutrientsPer100g.sodium,100);assert.equal(draft.data.fiberGPer100g,undefined);assert.equal(draft.data.photo.license,'CC BY-SA 3.0');assert.equal(draft.data.nutritionEvidence.method,'barcode');
  const p=product();p.image_front_url='https://untrusted.example/image.jpg';assert.equal(offDraft(p,code).data.photo.mode,'default');
});
test('barcode rejects incomplete macros, volume, source quality and mismatched product',()=>{
  for(const patch of [{code:'other'},{nutrition_data_per:'serving'},{product_quantity_unit:'ml'},{quantity:'1 l'},{data_quality_errors_tags:['bad']},{nutriments:{}}])assert.throws(()=>offDraft({...product(),...patch},code));
});
test('label conversion preserves unknowns, evidence and real zero values',()=>{
  const d=imageDraft({...label(),basis:'per_serving_g',servingGrams:50,sugarGPer100g:0});assert.equal(d.data.kcalPer100g,400);assert.equal(d.data.extraNutrientsPer100g.sugar,0);assert.equal(d.data.extraNutrientsPer100g.sodium,undefined);assert.equal(d.data.servingGrams,50);
  for(const patch of [{fatGPer100g:null},{proteinGPer100g:'5'},{evidence:''},{basis:'unknown'},{proteinGPer100g:90},{kcalPer100g:NaN}])assert.throws(()=>imageDraft({...label(),...patch}));
});
test('100 ml needs density AND provenance; evidence records the actual conversion',()=>{
  const raw={...label(),basis:'per_100ml'};
  assert.throws(()=>imageDraft(raw));assert.throws(()=>imageDraft(raw,{density:1.1}));
  const draft=imageDraft(raw,{density:1.25,densitySource:'Bao bì ghi 250 g trong 200 ml.'});assert.equal(draft.data.kcalPer100g,160);assert.match(draft.data.nutritionEvidence.note,/250 g trong 200 ml/);
  const long=imageDraft({...raw,evidence:'x'.repeat(2000)},{density:1.25,densitySource:'Bao bì ghi 250 g trong 200 ml.'});assert.ok(long.data.nutritionEvidence.note.length<=2000);assert.match(long.data.nutritionEvidence.note,/250 g trong 200 ml/);
});
test('dish output remains explicitly estimated and cannot fabricate unknown image',()=>{
  const d=imageDraft({...label(),kind:'dish'});assert.equal(d.data.isEstimated,true);assert.match(d.data.sourceLabel,/Ước tính/);assert.match(d.warnings.join(' '),/không xác định chính xác/);assert.throws(()=>imageDraft({...label(),kind:'unknown'}));
});
test('lookup reports missing and throttled products without producing a draft',async()=>{
  await assert.rejects(lookupBarcode(code,{fetcher:async()=>({status:429})}),/giới hạn/);
  await assert.rejects(lookupBarcode(code,{fetcher:async()=>({ok:true,json:async()=>({status:0})})}),/Chưa tìm thấy/);
  let called=false;await assert.rejects(lookupBarcode('invalid',{fetcher:async()=>{called=true;}}));assert.equal(called,false);
});

test('assistant keeps common inputs visible and advanced inputs in labelled disclosure sections',()=>{
  const {document}=parseHTML('<html><body><main></main></body></html>');
  const h=(tag,attrs={},...children)=>{const node=document.createElement(tag);for(const [key,value] of Object.entries(attrs))node.setAttribute(key,value);for(const child of children)node.append(child);return node;};
  const button=(text,handler)=>{const node=h('button',{class:'button secondary'},text);node.addEventListener('click',handler);return node;};
  const host=document.querySelector('main');
  foodAssistantPage({host,api:{},h,button,onDraft:()=>{},isCurrent:()=>true});
  for(const input of host.querySelectorAll('input:not([type=checkbox]):not([type=file]),textarea'))assert.ok(input.closest('label.field'));
  const image=host.querySelector('input[type=file]');
  assert.equal(host.querySelector('label[for="assistant-image"]').getAttribute('for'),image.id);
  assert.ok(image.classList.contains('visually-hidden'));
  assert.match(host.querySelector('.assistant-file').textContent,/Chọn ảnh \/ chụp ảnh.*Chưa chọn ảnh/);
  let opened=0;image.click=()=>opened++;
  host.querySelector('.assistant-file button').click();assert.equal(opened,1);
  Object.defineProperty(image,'files',{value:[]});image.dispatchEvent(new document.defaultView.Event('change'));
  assert.match(host.querySelector('.assistant-file').textContent,/Chưa chọn ảnh/);
  for(const title of ['Tra cứu mã vạch','Phân tích ảnh bằng AI'])assert.equal([...host.querySelectorAll('button')].find(n=>n.textContent===title).classList.contains('secondary'),false);
  assert.equal(host.querySelector('[aria-label="Mã vạch"]').closest('details'),null);
  assert.equal(host.querySelector('input[type=file]').closest('details'),null);
  for(const label of ['Mã món HealthMate','Khối lượng riêng có nguồn','Căn cứ khối lượng riêng']){
    const disclosure=host.querySelector(`[aria-label="${label}"]`).closest('details');
    assert.ok(disclosure);assert.equal(disclosure.hasAttribute('open'),false);
  }
  assert.match(host.querySelector('.check-field').textContent,/đồng ý gửi ảnh này cho Gemini/);
  assert.equal(host.querySelector('input[type=checkbox]').hasAttribute('checked'),false);
  assert.equal(host.querySelectorAll('.assistant-grid > section').length,2);
});
