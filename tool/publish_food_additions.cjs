'use strict';
// Review-first, create-only catalog release using the existing CLI/IAM session.
// Every food and its audit are atomic. No user paths, updates, or deletions.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const {isDeepStrictEqual: equal} = require('node:util');
const {decode} = require('./import_food_catalog.cjs');
const {wire} = require('./publish_verified_nutrients.cjs');
const root = path.resolve(__dirname, '..');
const project = 'healthmate-app-20261013';
const version = 'food-additions-20261119-v1';
const prefix = `projects/${project}/databases/(default)/documents`;
const hash = data => crypto.createHash('sha256').update(JSON.stringify(data)).digest('hex');
const idOf = doc => doc.name.split('/').at(-1);
const normalize = text => text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/đ/g, 'd').trim().replace(/\s+/g, ' ');
function catalog() {
  const source = JSON.parse(fs.readFileSync(path.join(root, 'assets/nutrition/catalog-additions-2026-11-19.json'), 'utf8'));
  const photos = JSON.parse(fs.readFileSync(path.join(root, 'assets/food_photos/manifest.json'), 'utf8')).photos;
  if (source.foods.length !== 500 || new Set(source.foods.map(f => f.id)).size !== 500 || new Set(source.foods.map(f => normalize(f.name))).size !== 500) throw Error('Expected 500 distinct, reviewed additions.');
  for (const f of source.foods) {
    if (!/^[a-z0-9-]{1,100}$/.test(f.id) || !f.name || f.name.length > 100 || f.servingBasis !== 'per_100g' || f.unit !== 'g' || f.isEstimated !== true || !f.sourceUrl?.startsWith('https://') || !f.sourceLabel || f.sourceLabel.length > 160 || !f.sourceDetails) throw Error('Invalid identity/source/basis: ' + f.id);
    for (const key of ['kcalPer100g','proteinGPer100g','carbsGPer100g','fatGPer100g']) if (!Number.isFinite(f[key]) || f[key] < 0 || f[key] > (key === 'kcalPer100g' ? 1000 : 100)) throw Error('Missing/invalid nutrition: ' + f.id);
    if (f.proteinGPer100g + f.carbsGPer100g + f.fatGPer100g > 101) throw Error('Invalid mass balance: ' + f.id);
    const photo = photos.find(p => p.foodId === f.id);
    if (!photo || photo.foodName !== f.name || hashBytes(fs.readFileSync(path.join(root, photo.assetPath))) !== photo.sha256 || !photo.visualReview) throw Error('Missing reviewed photo: ' + f.id);
  }
  return source.foods;
}
const hashBytes = data => crypto.createHash('sha256').update(data).digest('hex');
function planRelease(foods, documents) {
  const ids = new Set(documents.map(idOf));
  const names = new Map(documents.map(d => [normalize(decode(d.fields).name || ''), idOf(d)]));
  const barcodes = new Set(documents.map(d => decode(d.fields).barcode).filter(Boolean));
  const creates = [], skipped = [], conflicts = [];
  for (const food of foods) {
    if (ids.has(food.id)) {skipped.push(food.id); continue;}
    if (names.has(normalize(food.name)) || (food.barcode && barcodes.has(food.barcode))) {
      conflicts.push({id: food.id, reason: 'Existing name/barcode under another ID'}); continue;
    }
    creates.push(food);
  }
  return {creates, skipped, conflicts};
}
function makeWrites(foods, actorUid) {
  if (!/^firebase-cli:[a-f0-9]{24}$/.test(actorUid)) throw Error('IAM actor required.');
  return foods.flatMap(food => {
    const {id, ...data} = food;
    const operation = `${version}-${id}`;
    const fields = {...data, isActive: true, updatedBy: actorUid, lastAdminOperationId: operation};
    return [
      {update: {name: `${prefix}/food_catalog/${id}`, fields: wire(fields).mapValue.fields}, currentDocument: {exists: false}, updateTransforms: [{fieldPath: 'updatedAt', setToServerValue: 'REQUEST_TIME'}]},
      {update: {name: `${prefix}/admin_audit/${operation}`, fields: wire({actorUid, entityType: 'food_catalog', entityId: id, changedFields: [...Object.keys(fields), 'updatedAt'], reason: `Bổ sung món có ảnh/nguồn đã duyệt · ${version} · Firebase CLI/IAM.`}).mapValue.fields}, currentDocument: {exists: false}, updateTransforms: [{fieldPath: 'at', setToServerValue: 'REQUEST_TIME'}]},
    ];
  });
}
function verifyRelease(foods, before, after, actorUid) {
  const actual = new Map(after.map(d => [idOf(d), d]));
  if (actual.size !== after.length || after.length !== before.length + foods.length) throw Error('Unexpected catalog count.');
  for (const old of before) if (!equal(actual.get(idOf(old)), old)) throw Error('Existing catalog document changed: ' + idOf(old));
  for (const food of foods) {
    const d = actual.get(food.id);
    const expected = makeWrites([food], actorUid)[0].update;
    const fields = {...d?.fields}; delete fields.updatedAt;
    if (!d?.fields.updatedAt?.timestampValue || !equal(decode(fields), decode(expected.fields))) throw Error('Readback differs: ' + food.id);
  }
  return {created: foods.length, unchanged: before.length, total: after.length};
}
async function main(args) {
  const [mode, target] = args;
  const directory = path.resolve(target || '');
  if (!['snapshot','review','apply','verify'].includes(mode) || !directory.startsWith(path.join(root, 'build') + path.sep)) throw Error('Use snapshot|review|apply|verify <new build directory>.');
  if (JSON.parse(fs.readFileSync(path.join(root, '.firebaserc'), 'utf8')).projects.default !== project) throw Error('Project mismatch.');
  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const account = auth.getGlobalDefaultAccount();
  if (!account?.tokens?.refresh_token || !account.user?.email) throw Error('Firebase CLI login required.');
  const actorUid = 'firebase-cli:' + crypto.createHash('sha256').update(account.user.email.toLowerCase()).digest('hex').slice(0, 24);
  const token = await auth.getAccessToken(account.tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  const api = `https://firestore.googleapis.com/v1/${prefix}`;
  const request = async (url, body) => {
    const r = await fetch(url, {method: body ? 'POST' : 'GET', headers: {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'}, body: body ? JSON.stringify(body) : undefined, signal: AbortSignal.timeout(40000)});
    if (!r.ok) throw Error(`Firebase HTTP ${r.status}; no response body/credentials logged. Read back before any retry.`);
    return r.json();
  };
  async function readFoods() {
    const docs = []; let cursor;
    do {
      const query = new URLSearchParams({pageSize: '300'}); if (cursor) query.set('pageToken', cursor);
      const r = await request(`${api}/food_catalog?${query}`); docs.push(...r.documents || []); cursor = r.nextPageToken;
    } while (cursor);
    return docs.sort((a,b) => a.name.localeCompare(b.name));
  }
  const save = (name, data) => fs.writeFileSync(path.join(directory, name), JSON.stringify(data, null, 2) + '\n', {flag: 'wx'});
  const read = name => JSON.parse(fs.readFileSync(path.join(directory, name), 'utf8'));
  if (mode === 'snapshot' || mode === 'review') {
    if (fs.existsSync(directory)) throw Error('Choose a new directory.');
    const before = await readFoods(); fs.mkdirSync(directory, {recursive: true}); save('before.json', before);
    if (mode === 'snapshot') {console.log(JSON.stringify({mode, project, existing: before.length})); return;}
    const foods = catalog(), plan = planRelease(foods, before);
    save('manifest.json', {project, version, actorUid, catalogSha256: hash(foods), beforeSha256: hash(before), ...plan});
    save('writes.json', makeWrites(plan.creates, actorUid));
    console.log(JSON.stringify({mode, existing: before.length, creates: plan.creates.length, skipped: plan.skipped.length, conflicts: plan.conflicts})); return;
  }
  const foods = catalog(), manifest = read('manifest.json'), before = read('before.json');
  const plan = planRelease(foods, before);
  if (manifest.project !== project || manifest.version !== version || manifest.actorUid !== actorUid || manifest.catalogSha256 !== hash(foods) || manifest.beforeSha256 !== hash(before) || !equal(plan, {creates: manifest.creates, skipped: manifest.skipped, conflicts: manifest.conflicts}) || plan.conflicts.length || !equal(makeWrites(plan.creates, actorUid), read('writes.json'))) throw Error('Review/source conflict.');
  if (mode === 'apply') {
    if (!plan.creates.length || fs.existsSync(path.join(directory, 'apply-started.json')) || !equal(await readFoods(), before)) throw Error('Already started or catalog changed; verify before retrying.');
    save('apply-started.json', {at: new Date().toISOString()});
    const created = [];
    for (let offset = 0; offset < plan.creates.length; offset += 200) {
      const batch = plan.creates.slice(offset, offset + 200);
      // Preserve the reviewed baseline and every earlier batch between commits.
      verifyRelease(created, before, await readFoods(), actorUid);
      save(`receipt-${offset}.json`, await request(api + ':commit', {writes: makeWrites(batch, actorUid)}));
      created.push(...batch);
      verifyRelease(created, before, await readFoods(), actorUid);
    }
  }
  const after = await readFoods(), result = verifyRelease(plan.creates, before, after, actorUid);
  for (let offset = 0; offset < plan.creates.length; offset += 100) {
    const audits = makeWrites(plan.creates.slice(offset, offset + 100), actorUid).filter(w => w.update.name.includes('/admin_audit/'));
    const records = await request(api + ':batchGet', {documents: audits.map(w => w.update.name)});
    for (const audit of audits) {
      const d = records.find(r => r.found?.name === audit.update.name)?.found;
      const fields = {...d?.fields}; delete fields.at;
      if (!d?.fields.at?.timestampValue || !equal(decode(fields), decode(audit.update.fields))) throw Error('Audit readback differs.');
    }
  }
  save(`verified-${Date.now()}.json`, {...result, audits: plan.creates.length, at: new Date().toISOString()});
  console.log(JSON.stringify({mode, ...result, audits: plan.creates.length}));
}
module.exports = {catalog, planRelease, makeWrites, verifyRelease};
if (require.main === module) main(process.argv.slice(2)).catch(error => {console.error(error.message); process.exitCode = 1;});
