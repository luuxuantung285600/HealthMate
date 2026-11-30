// Public test account, localhost only. Never reads/writes Firebase production.
const project = 'demo-healthmate-admin';
const auth = 'http://127.0.0.1:9098';
const store = `http://127.0.0.1:8092/v1/projects/${project}/databases/(default)/documents`;
const password = 'LocalHealthMate!2026';
async function call(url, body, {method = 'POST', owner = false} = {}) {
  const response = await fetch(url, {
    method,
    headers: {'Content-Type': 'application/json', ...(owner ? {Authorization: 'Bearer owner'} : {})},
    ...(body === undefined ? {} : {body: JSON.stringify(body)}),
    signal: AbortSignal.timeout(12000),
  });
  const data = await response.json();
  if (!response.ok) throw Object.assign(new Error(`Local emulator: HTTP ${response.status}`), {status: response.status, code: data.error?.message});
  return data;
}
function value(v) {
  if (v === null) return {nullValue: null};
  if (v instanceof Date) return {timestampValue: v.toISOString()};
  if (typeof v === 'boolean') return {booleanValue: v};
  if (Number.isInteger(v)) return {integerValue: String(v)};
  if (typeof v === 'number') return {doubleValue: v};
  return {stringValue: String(v)};
}
async function setIfMissing(document, data) {
  try { await call(`${store}/${document}`, undefined, {method: 'GET', owner: true}); return; }
  catch (error) { if (error.status !== 404) throw error; }
  await call(`${store}/${document}`, {fields: Object.fromEntries(Object.entries(data).map(([k, v]) => [k, value(v)]))}, {method: 'PATCH', owner: true});
}
const now = new Date();
for (const [email, displayName, admin] of [
  ['member@healthmate.local', 'Tài khoản demo', false],
  ['admin@healthmate.local', 'Quản trị demo', true],
]) {
  let account;
  try {
    account = await call(`${auth}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-key`, {email, password, returnSecureToken: true});
  } catch (error) {
    if (error.code !== 'EMAIL_EXISTS') throw error;
    account = await call(`${auth}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-key`, {email, password, returnSecureToken: true});
  }
  await call(`${auth}/identitytoolkit.googleapis.com/v1/accounts:update?key=demo-key`, {localId: account.localId, emailVerified: true}, {owner: true});
  await setIfMissing(`users/${account.localId}`, {
    displayName, email, heightCm: 170,
    birthDate: new Date('2000-01-01T00:00:00Z'), healthGoal: 'healthier_habits',
    targetWeightKg: null, onboardingCompletedAt: now,
    createdAt: now, updatedAt: now, schemaVersion: 2,
  });
  await setIfMissing(`user_directory/${account.localId}`, {displayName, email, createdAt: now, updatedAt: now});
  if (admin) await setIfMissing(`admin_roles/${account.localId}`, {enabled: true});
}
// Explicitly disable external AI in this local dataset; do not seed health logs.
await setIfMissing('app_config/runtime', {chatbotEnabled: false, foodScannerEnabled: false, maintenanceMode: false, maintenanceMessage: '', updatedAt: now});
console.log('Local demo ready: demo-healthmate-admin; no production calls.');
console.log(`App: member@healthmate.local / ${password}`);
console.log(`Admin: admin@healthmate.local / ${password}`);
