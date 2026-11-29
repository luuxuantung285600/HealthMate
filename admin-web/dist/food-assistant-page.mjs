import {lookupBarcode,imageDraft,barcodeValue} from './food-assistant-model.mjs';
export function foodAssistantPage({host,api,h,button,onDraft,isCurrent,onDispose}){
  let request=0,busy=false,controller,selected=null,previewUrl;
  const status=h('p',{'aria-live':'polite'}),preview=h('div'),result=h('div'),controls=[];
  const current=turn=>isCurrent()&&turn===request;
  const field=(label,control,hint)=>h('label',{class:'field'},h('span',{},label),control,...(hint?[h('small',{},hint)]:[]));
  const code=h('input',{type:'text',inputMode:'numeric',placeholder:'Ví dụ: 8938505974194',maxLength:20,'aria-label':'Mã vạch'});
  const foodId=h('input',{type:'text',placeholder:'Mã món HealthMate, ví dụ vn-pho-bo',maxLength:100,'aria-label':'Mã món HealthMate'});
  const image=h('input',{id:'assistant-image',class:'visually-hidden',tabIndex:-1,type:'file',accept:'image/jpeg,image/png,image/webp',capture:'environment','aria-label':'Chụp hoặc chọn ảnh món/nhãn dinh dưỡng'});
  const chooseImage=button('Chọn ảnh / chụp ảnh',()=>image.click());
  const filename=h('span',{class:'muted','aria-live':'polite'},'Chưa chọn ảnh');
  const density=h('input',{type:'text',inputMode:'decimal',placeholder:'Ví dụ: 1,25','aria-label':'Khối lượng riêng có nguồn'});
  const densitySource=h('textarea',{placeholder:'Link tài liệu hoặc số gram và ml ghi trên bao bì',maxLength:1000,'aria-label':'Căn cứ khối lượng riêng'});
  const densityNote=h('p',{class:'muted'},'Chỉ cần khi nhãn ghi theo ml. Nhập số gram trong 1 ml và nguồn đối chiếu; không tự mặc định là 1.');
  const consent=h('input',{type:'checkbox'});
  const consentLabel=h('label',{class:'check-field'},consent,h('span',{},'Tôi đồng ý gửi ảnh này cho Gemini để phân tích.',h('small',{},'Chỉ chọn ảnh món ăn hoặc nhãn. Ảnh không được lưu vào cơ sở dữ liệu.')));
  const setBusy=value=>{busy=value;for(const control of controls)control.disabled=value;};
  function renderDraft(draft){
    const checked=h('input',{type:'checkbox'}),open=button('Tiếp tục chỉnh sửa món',async()=>{
      if(!checked.checked||busy||!isCurrent())return;
      await task(async(_signal,turn)=>{const existing=draft.data.id?await api.foodById(draft.data.id):null;if(!current(turn))return;onDraft(existing?{existing}: {draft:draft.data});});
    });
    open.disabled=true;checked.addEventListener('change',()=>{open.disabled=!checked.checked;});
    const rows=[['Năng lượng',draft.data.kcalPer100g,'kcal'],['Đạm',draft.data.proteinGPer100g,'g'],['Tinh bột / carb',draft.data.carbsGPer100g,'g'],['Chất béo',draft.data.fatGPer100g,'g'],['Chất xơ',draft.data.fiberGPer100g,'g'],['Đường',draft.data.sugarGPer100g,'g'],['Natri',draft.data.sodiumMgPer100g,'mg']];
    const basis={per_100g:'100 g',per_100ml:'100 ml',per_serving_g:'mỗi khẩu phần (gram)',per_serving_ml:'mỗi khẩu phần (ml)'}[draft.basis]||draft.basis;
    result.replaceChildren(h('section',{class:'panel assistant-result'},h('h2',{},draft.data.name),h('p',{},`Nguồn: ${draft.data.sourceLabel}`),h('p',{class:'muted'},`Nhãn gốc: ${basis}. Số liệu dưới đây tính trên 100 g.`),h('details',{class:'assistant-details'},h('summary',{},'Xem thông tin đối chiếu'),h('p',{},draft.evidence)),h('div',{class:'table-wrap'},h('table',{},h('tbody',{},...rows.map(([label,n,unit])=>h('tr',{},h('th',{scope:'row'},label),h('td',{},n==null?'Chưa có dữ liệu':`${n.toLocaleString('vi-VN')} ${unit}`)))))),...draft.warnings.map(s=>h('p',{class:'notice'},s)),h('label',{class:'check-field'},checked,h('span',{},'Tôi đã đối chiếu đúng sản phẩm, đơn vị và số liệu với nhãn hoặc nguồn.')),h('div',{class:'assistant-actions'},open),h('p',{class:'muted'},'Chưa lưu món. Bạn có thể sửa và xác nhận ở bước tiếp theo.')));
  }
  async function task(work){
    if(busy||!isCurrent())return;const turn=++request;controller?.abort();controller=new AbortController();setBusy(true);status.className='loading';status.textContent='Đang xử lý…';
    try{await work(controller.signal,turn);if(current(turn)){status.className='muted';status.textContent='Đã nhận dữ liệu. Kiểm tra trước khi sử dụng.';}}
    catch(error){if(current(turn)){status.className='error';status.textContent=error.message||'Chưa xử lý được. Hãy thử lại.';}}
    finally{if(current(turn))setBusy(false);}
  }
  const search=button('Tra cứu mã vạch',()=>task(async(signal,turn)=>{const draft=await lookupBarcode(code.value,{signal});if(current(turn))renderDraft(draft);}));
  const byId=button('Mở món theo mã',()=>task(async(_signal,turn)=>{const id=foodId.value.trim();if(!/^[a-z0-9-]{1,100}$/.test(id))throw Error('Nhập mã món gồm chữ thường, số và gạch ngang.');const existing=await api.foodById(id);if(!existing)throw Error('Chưa có mã món này trong danh mục chung.');if(current(turn))onDraft({existing});}));
  image.addEventListener('change',()=>{
    request++;controller?.abort();setBusy(false);selected=null;result.replaceChildren();
    if(previewUrl)URL.revokeObjectURL(previewUrl);previewUrl=null;preview.replaceChildren();consent.checked=false;
    const file=image.files?.[0];filename.textContent=file?.name||'Chưa chọn ảnh';if(!file)return;
    if(!['image/jpeg','image/png','image/webp'].includes(file.type)||file.size>8*1024*1024||file.size===0){status.textContent='Chọn ảnh JPEG/PNG/WebP trên 0 và tối đa 8 MB.';status.className='error';return;}
    selected=file;previewUrl=URL.createObjectURL(file);preview.append(h('img',{src:previewUrl,alt:'Ảnh đang chọn, chưa gửi đi',width:260,height:260,class:'food-assistant-preview'}));status.className='muted';status.textContent='Ảnh chỉ nằm trong trình duyệt cho tới khi bạn chọn phân tích.';
  });
  const scanCode=button('Đọc mã vạch trong ảnh',()=>task(async(_signal,turn)=>{
    if(!selected)throw Error('Chụp hoặc chọn ảnh mã vạch trước.');
    if(typeof globalThis.BarcodeDetector!=='function')throw Error('Trình duyệt này chưa hỗ trợ đọc mã vạch từ ảnh. Bạn có thể nhập dãy số dưới mã, hoặc dùng Chrome trên Android.');
    const bitmap=await createImageBitmap(selected);
    try{const detector=new BarcodeDetector({formats:['ean_13','ean_8','upc_a','itf']});const matches=await detector.detect(bitmap);const codes=[...new Set(matches.map(m=>m.rawValue).filter(Boolean))];if(codes.length!==1)throw Error(codes.length?'Ảnh có nhiều mã. Chụp riêng mã sản phẩm cần tra.':'Chưa đọc được mã. Chụp thẳng, rõ và đủ hai mép mã vạch.');const value=barcodeValue(codes[0]);if(current(turn)){code.value=value;const draft=await lookupBarcode(value,{signal:controller.signal});if(current(turn))renderDraft(draft);}}
    finally{bitmap.close();}
  }));
  const analyze=button('Phân tích ảnh bằng AI',()=>task(async(_signal,turn)=>{
    if(!selected)throw Error('Chụp hoặc chọn ảnh trước.');if(!consent.checked)throw Error('Cần đồng ý gửi ảnh để dùng phân tích AI.');
    const encoded=await encodeFoodImage(selected);if(!current(turn))return;
    const raw=await api.analyzeFoodImage(encoded);if(!current(turn))return;
    const d=density.value.trim();const draft=imageDraft(raw,{density:d?Number(d.replace(',','.')):null,densitySource:densitySource.value});renderDraft(draft);
  }));
  controls.push(code,foodId,image,chooseImage,density,densitySource,consent,search,byId,scanCode,analyze);
  scanCode.classList.add('secondary');byId.classList.add('secondary');
  search.classList.remove('secondary');analyze.classList.remove('secondary');
  host.replaceChildren(h('div',{class:'assistant-grid'},
    h('section',{class:'panel assistant-card'},h('h2',{},'Tra mã vạch'),field('Dãy số dưới mã vạch',code),h('div',{class:'assistant-actions'},search)),
    h('section',{class:'panel assistant-card'},h('h2',{},'Dùng ảnh'),h('div',{class:'field'},h('label',{for:'assistant-image'},'Ảnh món ăn hoặc nhãn'),h('div',{class:'assistant-file'},image,chooseImage,filename),h('small',{},'JPEG, PNG hoặc WebP · tối đa 8 MB')),preview,h('p',{class:'muted'},'Chụp rõ bảng dinh dưỡng và đơn vị g/ml. Ảnh món ăn chỉ cho kết quả ước tính.'),h('div',{class:'assistant-actions'},scanCode),
      h('details',{class:'assistant-details'},h('summary',{},'Quy đổi ml sang gram (nếu cần)'),densityNote,field('Số gram trong 1 ml (g/ml)',density),field('Nguồn đối chiếu',densitySource)),consentLabel,h('div',{class:'assistant-actions'},analyze))),
    h('details',{class:'panel assistant-details'},h('summary',{},'Tìm món bằng mã HealthMate'),field('Mã món',foodId),h('div',{class:'assistant-actions'},byId)),
    h('details',{class:'assistant-details'},h('summary',{},'Ảnh được xử lý thế nào?'),h('p',{class:'muted'},'Phân tích ảnh dùng Gemini qua Firebase AI Logic. Ảnh không được lưu vào Firestore; kết quả chỉ điền sẵn để bạn kiểm tra.')),status,result);
  onDispose?.(()=>{request++;controller?.abort();if(previewUrl)URL.revokeObjectURL(previewUrl);selected=null;});
}
export async function encodeFoodImage(file){
  const bitmap=await createImageBitmap(file);
  try{
    if(bitmap.width<32||bitmap.height<32||bitmap.width*bitmap.height>64000000)throw Error('Ảnh quá nhỏ hoặc kích thước giải mã quá lớn. Hãy chụp lại.');
    const scale=Math.min(1,1600/Math.max(bitmap.width,bitmap.height)),canvas=document.createElement('canvas');canvas.width=Math.round(bitmap.width*scale);canvas.height=Math.round(bitmap.height*scale);
    const ctx=canvas.getContext('2d');if(!ctx)throw Error('Trình duyệt chưa xử lý được ảnh.');ctx.fillStyle='white';ctx.fillRect(0,0,canvas.width,canvas.height);ctx.drawImage(bitmap,0,0,canvas.width,canvas.height);
    const data=canvas.toDataURL('image/jpeg',0.9).split(',')[1];canvas.width=canvas.height=0;if(data.length>4*1024*1024)throw Error('Ảnh sau xử lý còn quá lớn. Chọn ảnh nhỏ hơn.');return{data,mimeType:'image/jpeg'};
  }finally{bitmap.close();}
}
