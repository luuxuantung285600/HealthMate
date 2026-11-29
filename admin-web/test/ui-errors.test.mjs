import test from 'node:test';
import assert from 'node:assert/strict';
import {parseHTML} from 'linkedom';
import {text,number,foodPayload,nutritionEvidence,validFoodId} from '../dist/validation.mjs';
import {photoUrl,photoPayload} from '../dist/food-photos.mjs';
import {userFacingError,errorPanel} from '../dist/ui-errors.mjs';
const {document}=parseHTML('<html><body></body></html>');
const h=(tag,attrs,...children)=>{const node=document.createElement(tag);for(const [key,value] of Object.entries(attrs))node.setAttribute(key,value);for(const child of children.flat())if(child!=null)node.append(child);return node;};
test('query index failures hide URLs and keep a closed, copyable diagnostic code',()=>{
 const e={code:'failed-precondition',message:'The query requires an index https://console.firebase.google.com/?create_composite=private-payload'};
 const panel=errorPanel(h,e);
 assert.match(panel.textContent,/kiểm tra cấu hình truy vấn/);
 assert.doesNotMatch(panel.textContent,/https:|private-payload|create_composite/);
 assert.equal(panel.querySelector('details').hasAttribute('open'),false);
 assert.equal(panel.querySelector('code').textContent,'failed-precondition');
});
test('unknown SDK payloads and arbitrary codes never leak into diagnostics',()=>{
 const panel=errorPanel(h,{code:'private-secret',message:'secret token=private-payload'});
 assert.doesNotMatch(panel.textContent,/private-secret|private-payload/);
 assert.equal(panel.querySelector('details'),null);
 assert.match(userFacingError({code:'unavailable'}),/Kết nối/);
 assert.match(userFacingError({code:'permission-denied'}),/quyền/);
 assert.equal(userFacingError(Error('Chọn kỳ từ 1 đến 366 ngày.')),'Chọn kỳ từ 1 đến 366 ngày.');
});

const thrown=action=>{try{action();assert.fail('Expected validation failure');}catch(error){return error;}};
test('application nutrition source, food code and photo validation remain actionable',()=>{
 const cases=[
  ()=>text('', 'Tên nguồn',160),
  ()=>number('', 'Carbohydrate',100),
  ()=>nutritionEvidence({method:'label',basis:'',note:''}),
  ()=>foodPayload({sourceUrl:'http://example.com'}),
  ()=>validFoodId('BAD CODE'),
  ()=>photoUrl('not a URL'),
  ()=>photoUrl('https://user:pass@example.com/a.png'),
  ()=>photoPayload({photoMode:'unexpected'}),
 ];
 for(const action of cases){const error=thrown(action);assert.equal(userFacingError(error),error.message);}
 for(const message of [
  'Dữ liệu đã được thay đổi. Đóng form, tải lại rồi kiểm tra bản mới trước khi lưu.',
  'Thông tin ảnh vừa thay đổi. Hãy kiểm tra và lưu lại.',
  'Ảnh tải quá lâu. Kiểm tra đường dẫn rồi thử lưu lại.',
  'Không tải được ảnh. Kiểm tra liên kết ảnh trực tiếp trước khi lưu.'
 ])assert.equal(userFacingError(Error(message)),message);
});
test('Vietnamese wording never bypasses SDK code, URL or credential protection',()=>{
 const fallback='Không thể tải dữ liệu. Vui lòng thử lại.';
 for(const message of [
  'Lỗi truy vấn: https://console.firebase.google.com/private',
  'Không thể tải: token=private-value',
  'Không thể tải: Bearer private-value',
  'Không thể tải: api_key=private-value',
  'Không thể tải: '+ 'a'.repeat(80),
  'Lỗi chi tiết: {"document":"private"}',
  'Lỗi chi tiết\n    at Firestore.query (private.js:1)',
  'FirebaseError: Không thể xử lý dữ liệu',
  'The query payload contains private data'
 ])assert.equal(userFacingError(Error(message)),fallback);
 assert.equal(userFacingError({code:'sdk/unknown',message:'Nội dung riêng tư từ SDK'}),fallback);
});
