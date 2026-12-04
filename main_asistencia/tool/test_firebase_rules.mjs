import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';

const root = 'http://127.0.0.1:8080/v1/projects/demo-main-asistencia/databases/(default)/documents';
const authRoot = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const run = randomUUID();
const password = randomUUID();

function fields(values) {
  return Object.fromEntries(Object.entries(values).map(([key, value]) => [
    key,
    typeof value === 'number' ? { integerValue: String(value) } :
    typeof value === 'boolean' ? { booleanValue: value } : { stringValue: value },
  ]));
}

async function call(url, token, body, method = 'POST', expected = 200) {
  const result = await fetch(url, {
    method,
    headers: { ...(token ? { Authorization: 'Bearer ' + token } : {}), 'Content-Type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const data = await result.json();
  assert.equal(result.status, expected, JSON.stringify(data));
  return data;
}

const create = (role) => call(authRoot + '/accounts:signUp?key=demo', null, {
  email: role + '-' + run + '@example.test', password, returnSecureToken: true,
});
const update = (path, data) => ({
  update: {
    name: 'projects/demo-main-asistencia/databases/(default)/documents/' + path,
    fields: fields(data),
  },
});
const commit = (token, writes, expected) => call(root + ':commit', token, { writes }, 'POST', expected);
const read = (token, path, expected) => call(root + '/' + path, token, undefined, 'GET', expected);
const admin = await create('main');
const manager = await create('manager');
const employee = await create('employee');
const outsider = await create('outsider');
function profile(user, role, org) {
  return {
    id: user.localId, email: user.email, name: role, role, org, active: true,
    area: 'Operaciones', site: 'Cusco', start: 540, end: 1080, tol: 10, rest: 60, since: '2026-12-03',
  };
}
function profileWrite(user, role, company) {
  const write = update('profiles/' + user.localId, profile(user, role, company));
  write.update.fields.days = { arrayValue: { values: [{ integerValue: '4' }] } };
  return write;
}

await commit('owner', [profileWrite(admin, 'MAIN', ''), profileWrite(outsider, 'Personal', 'otra')]);
await commit(admin.idToken, [
  update('companies/' + run, { id: run, name: 'Equipo de prueba' }),
  profileWrite(manager, 'Encargado', run),
]);
await commit(manager.idToken, [profileWrite(employee, 'Personal', run)]);
await commit(employee.idToken, [profileWrite(employee, 'Encargado', run)], 403);

const record = 'companies/' + run + '/attendance/' + employee.localId + '_2026-12-03';
const write = update(record, { user: employee.localId, org: run, date: '2026-12-03', in: 541, start: 540, end: 1080, tol: 10 });
write.update.fields.breaks = { arrayValue: {} };
await read(employee.idToken, record, 404);
await commit(employee.idToken, [write]);
assert.equal((await read(manager.idToken, record)).fields.in.integerValue, '541');
await read(outsider.idToken, record, 403);

const journal = 'companies/' + run + '/profiles/' + employee.localId + '/journal/evidence';
const note = update(journal, { body: 'Revisión del inventario', date: '2026-12-03' });
note.update.fields.photo = { nullValue: null };
note.update.fields.location = { nullValue: null };
await commit(employee.idToken, [note]);
await read(employee.idToken, journal);
await read(manager.idToken, journal, 403);
console.log('Firebase local: cuentas, marcación compartida y aislamiento verificados.');
