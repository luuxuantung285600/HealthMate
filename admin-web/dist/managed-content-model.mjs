import {text,number} from './validation.mjs';
import {managedDefaults} from './managed-content-defaults.mjs';
export {managedDefaults};
export const managedKinds={workout_programs:'Buổi tập theo đồng hồ',workout_movements:'Động tác trong buổi tập',quest_templates:'Nội dung & bước gợi ý Quest'};
export const movementPoses=['jack','wallSit','wallPush','crunch','squat','lunge','march','plank','bridge','birdDog','sideLeft','sideRight','calfRaise','hinge'];
export const contentId=id=>{if(typeof id!=='string'||!/^[a-zA-Z0-9_-]{1,100}$/.test(id))throw Error('Mã cần 1–100 chữ/số, gạch ngang hoặc gạch dưới.');return id;};
const integer=(v,label,min,max)=>{const n=number(v,label,max);if(!Number.isSafeInteger(n)||n<min)throw Error(`${label}: số nguyên từ ${min} đến ${max}.`);return n;};
export function managedPayload(kind,input,id){
  contentId(id);if(!Object.hasOwn(managedKinds,kind))throw Error('Loại nội dung không hợp lệ.');
  const common={isActive:input.isActive===true,schemaVersion:1};
  if(kind==='workout_movements'){
    if(!movementPoses.includes(input.pose))throw Error('Hình tư thế không hợp lệ.');
    const steps=Array.isArray(input.steps)?input.steps:String(input.steps??'').split('\n').map(s=>s.trim()).filter(Boolean);
    if(steps.length<2||steps.length>6)throw Error('Hướng dẫn cần 2–6 bước.');
    return{...common,name:text(input.name,'Tên động tác',120),focus:text(input.focus,'Cơ tác động',160),pose:input.pose,steps:steps.map(v=>text(v,'Bước tập',400)),easier:text(input.easier,'Biến thể dễ',400)};
  }
  if(kind==='workout_programs'){
    const movementIds=Array.isArray(input.movementIds)?input.movementIds:String(input.movementIds??'').split('\n').map(s=>s.trim()).filter(Boolean);
    if(movementIds.length<1||movementIds.length>16)throw Error('Buổi tập cần 1–16 lượt động tác.');movementIds.forEach(contentId);
    const workSeconds=integer(input.workSeconds,'Giây tập',10,120),restSeconds=integer(input.restSeconds,'Giây nghỉ',5,120),rounds=integer(input.rounds,'Số vòng',1,4);
    if(5+movementIds.length*rounds*(workSeconds+restSeconds)-restSeconds>3600)throw Error('Buổi tập vượt 60 phút. Giảm thời gian hoặc số lượt.');
    return{...common,name:text(input.name,'Tên buổi tập',120),subtitle:text(input.subtitle,'Mô tả',300),tag:text(input.tag,'Nhóm',60),equipment:text(input.equipment,'Dụng cụ',200),movementIds,workSeconds,restSeconds,rounds};
  }
  if(!['meal','water','activity','reflection'].includes(id))throw Error('Loại Quest không hợp lệ.');
  if(id==='reflection'&&!common.isActive)throw Error('Giữ Quest xem lại nhật ký làm gợi ý dự phòng. Có thể sửa nội dung của gợi ý này.');
  return{...common,title:text(input.title,'Tên Quest',120),description:text(input.description,'Mô tả Quest',500),reason:text(input.reason,'Lý do gợi ý',500),stepTarget:integer(input.stepTarget,'Bước gợi ý',1,id==='water'?250:id==='activity'?10:1)};
}
export function mergeManaged(kind,remote){
  const map=new Map(managedDefaults[kind].map(row=>[row.id,{...row,remote:false}]));
  for(const row of remote)map.set(row.id,{...managedPayload(kind,row,row.id),id:row.id,remote:true,updatedAt:row.updatedAt});
  return [...map.values()];
}
