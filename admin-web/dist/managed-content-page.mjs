import {managedKinds,managedDefaults,managedPayload,mergeManaged,contentId,movementPoses} from './managed-content-model.mjs';
import {entityVersion,text} from './validation.mjs';
import {userFacingError} from './ui-errors.mjs';
export function managedContentPage({host,api,h,button,openEditor,field,checkbox,values,isCurrent,onDispose}){
  let kind='workout_programs',rows=[],movements=managedDefaults.workout_movements,ready=false,contentReady=false,movementReady=false,epoch=0,stop,stopMovements;
  const status=h('p',{class:'muted','aria-live':'polite'}),list=h('div',{class:'managed-list'}),actions=h('div',{class:'toolbar managed-toolbar'});
  const selection=h('select',{'aria-label':'Loại nội dung quản trị',onChange:e=>{kind=e.target.value;load();}},...Object.entries(managedKinds).map(([id,label])=>h('option',{value:id},label)));
  function edit(row=null){
    if(!ready||!isCurrent())return;
    const data=row??{isActive:true,workSeconds:30,restSeconds:10,rounds:1,movementIds:[],steps:[],pose:'march'};
    const fields=[field('id','Mã nội dung',data.id??'',{readonly:!!row,max:100})];
    if(kind==='workout_programs'){
      const ids=[...(data.movementIds??[])],input=h('textarea',{name:'movementIds',hidden:true}),sequence=h('div');
      const add=h('select',{'aria-label':'Chọn động tác để thêm'},...movements.filter(m=>m.isActive).map(m=>h('option',{value:m.id},m.name)));
      const render=()=>{input.value=ids.join('\n');sequence.replaceChildren(...ids.map((id,i)=>h('div',{class:'toolbar'},h('span',{},`${i+1}. ${movements.find(m=>m.id===id)?.name??id}`),button('Lên',()=>{if(i){[ids[i-1],ids[i]]=[ids[i],ids[i-1]];render();}}),button('Xuống',()=>{if(i<ids.length-1){[ids[i+1],ids[i]]=[ids[i],ids[i+1]];render();}}),button('Bỏ lượt',()=>{ids.splice(i,1);render();}))));};render();
      fields.push(field('name','Tên buổi tập',data.name,{max:120}),field('subtitle','Mô tả',data.subtitle,{type:'textarea',max:300}),field('tag','Nhóm',data.tag,{max:60}),field('equipment','Dụng cụ',data.equipment,{max:200}),h('h3',{},'Thứ tự động tác'),add,button('Thêm lượt động tác',()=>{if(ids.length>=16)return;ids.push(add.value);render();}),sequence,input,field('workSeconds','Giây tập mỗi lượt (10–120)',data.workSeconds,{type:'number'}),field('restSeconds','Giây nghỉ (5–120)',data.restSeconds,{type:'number'}),field('rounds','Số vòng chuẩn (1–4)',data.rounds,{type:'number'}));
    }else if(kind==='workout_movements')fields.push(field('name','Tên động tác',data.name,{max:120}),field('focus','Cơ tác động',data.focus,{max:160}),h('label',{class:'field'},'Tư thế minh họa',h('select',{name:'pose'},...movementPoses.map(p=>h('option',{value:p,selected:p===data.pose},({jack:'Bật nhảy',wallSit:'Ngồi tựa tường',wallPush:'Chống đẩy tường',crunch:'Gập bụng',squat:'Ngồi xổm',lunge:'Chùng chân',march:'Bước tại chỗ',plank:'Chống người',bridge:'Nâng hông',birdDog:'Nâng tay chân đối bên',sideLeft:'Nghiêng trái',sideRight:'Nghiêng phải',calfRaise:'Nhón gót',hinge:'Gập hông'})[p]??p)))),field('steps','Hướng dẫn: mỗi bước một dòng',(data.steps??[]).join('\n'),{type:'textarea',max:2405}),field('easier','Biến thể dễ hơn',data.easier,{type:'textarea',max:400}));
    else fields.push(field('title','Tên nhiệm vụ',data.title,{max:120}),field('description','Mô tả',data.description,{type:'textarea',max:500}),field('questReason','Lý do gợi ý',data.reason,{type:'textarea',max:500}),field('stepTarget','Mức gợi ý mỗi lần',data.stepTarget,{type:'number',hint:'Bữa/lần: 1 · Nước: tối đa 250 ml · Vận động: tối đa 10 phút.'}),h('p',{class:'notice'},'Áp dụng cho nhiệm vụ mới. Nhiệm vụ đã lưu và nhật ký cá nhân được giữ nguyên.'));
    fields.push(checkbox('isActive','Cho phép sử dụng',data.isActive!==false));
    const targetKind=kind;
    openEditor(row?'Chỉnh sửa nội dung':'Thêm nội dung',fields,async form=>{
      if(!ready||!isCurrent())throw Error('Chờ kết nối máy chủ.');
      const input=values(form),id=contentId(input.id),payload=managedPayload(targetKind,{...input,...(targetKind==='quest_templates'?{reason:input.questReason}:{})},id);
      if(targetKind==='workout_programs'&&payload.movementIds.some(mid=>!movements.some(m=>m.id===mid&&m.isActive)))throw Error('Có động tác đang ẩn hoặc không tồn tại. Hãy thay thế trước khi lưu.');
      await api.save(targetKind,id,payload,text(input.reason,'Lý do',200),row?.remote?entityVersion(row):null);
    });
  }
  function render(){
    if(!isCurrent())return;
    actions.replaceChildren(h('label',{class:'field'},'Loại nội dung',selection),...(kind!=='quest_templates'?[h('button',{type:'button',class:'button',disabled:!ready,onClick:()=>edit()},'Thêm nội dung')]:[]),button('Thử tải lại',load));
    list.replaceChildren(...(ready?rows.map(row=>h('section',{class:'panel'},h('h3',{},row.name??row.title),h('p',{},row.subtitle??row.description??row.focus),h('p',{class:'muted'},`${row.id} · ${row.isActive?'Đang dùng':'Đã tắt'}${row.remote?' · Đã lưu máy chủ':' · Bản mặc định trong app'}`),h('button',{type:'button',class:'button secondary',onClick:()=>edit(row)},'Sửa'))):[]));
  }
  function syncReady(){ready=contentReady&&(kind!=='workout_programs'||movementReady);render();}
  function load(){
    stop?.();const turn=++epoch,targetKind=kind,current=()=>isCurrent()&&epoch===turn;
    contentReady=false;ready=false;status.textContent='Đang xác nhận nội dung trên máy chủ…';render();
    stop=api.watchManaged(targetKind,remote=>{
      if(!current())return;
      try{rows=mergeManaged(targetKind,remote);contentReady=true;status.textContent='Đã đồng bộ nội dung.';syncReady();}
      catch(error){contentReady=false;status.textContent=userFacingError(error);syncReady();}
    },error=>{if(current()){contentReady=false;status.textContent=userFacingError(error);syncReady();}},{isCurrent:current});
  }
  host.replaceChildren(actions,status,list,h('details',{class:'ui-details'},h('summary',{},'Thay đổi có hiệu lực khi nào?'),h('p',{class:'muted'},'Buổi tập và nhiệm vụ mới dùng nội dung đã cập nhật trên bản app có hỗ trợ. Buổi tập đang chạy và nhật ký cá nhân vẫn được giữ nguyên.')));
  stopMovements=api.watchManaged('workout_movements',remote=>{if(!isCurrent())return;try{movements=mergeManaged('workout_movements',remote);movementReady=true;syncReady();}catch(error){movementReady=false;status.textContent=userFacingError(error);syncReady();}},error=>{if(isCurrent()){status.textContent=userFacingError(error);movementReady=false;syncReady();}},{isCurrent});
  onDispose?.(()=>{epoch++;stop?.();stopMovements?.();});load();
}
