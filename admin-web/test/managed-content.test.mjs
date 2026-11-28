import test from 'node:test';
import assert from 'node:assert/strict';
import {managedDefaults,managedPayload,mergeManaged} from '../dist/managed-content-model.mjs';
test('all exported defaults validate; ordered repeated movement slots survive roundtrip',()=>{
  for(const [kind,rows] of Object.entries(managedDefaults))for(const row of rows)managedPayload(kind,row,row.id);
  const input={...managedDefaults.workout_programs[0],movementIds:['squat','march','squat']};assert.deepEqual(managedPayload('workout_programs',input,input.id).movementIds,input.movementIds);
});
test('hidden overrides replace defaults, versions survive, malformed last slot cannot slip through',()=>{
  const row={...managedDefaults.workout_programs[0],isActive:false,updatedAt:{seconds:4,nanoseconds:0}};const merged=mergeManaged('workout_programs',[row]);assert.equal(merged.find(r=>r.id===row.id).isActive,false);assert.equal(merged.find(r=>r.id===row.id).remote,true);
  assert.throws(()=>managedPayload('workout_programs',{...row,movementIds:[...Array(15).fill('squat'),'bad/id']},row.id));
  assert.throws(()=>managedPayload('workout_programs',{...row,movementIds:Array(16).fill('squat'),workSeconds:120,restSeconds:120,rounds:4},row.id));
});
test('Quest caps remain safe and reflection stays available',()=>{
  const row=managedDefaults.quest_templates.find(r=>r.id==='water');assert.throws(()=>managedPayload('quest_templates',{...row,stepTarget:251},'water'));
  const reflection=managedDefaults.quest_templates.find(r=>r.id==='reflection');assert.throws(()=>managedPayload('quest_templates',{...reflection,isActive:false},'reflection'));
});
