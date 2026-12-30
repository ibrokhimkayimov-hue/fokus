import assert from 'node:assert/strict';
import { generateKeyPairSync } from 'node:crypto';
import { after, before, test } from 'node:test';
import { adminServer, firebase, giftEnd, hashPassword, toUser } from './server.mjs';

const calls = [];
const store = {
  users: async () => [toUser({ localId: 'u1', email: 'a@b.c', passwordHash: 'secret', createdAt: '5' })],
  block: async (id, blocked) => calls.push(['block', id, blocked]),
  resetPassword: async (email) => calls.push(['reset', email]),
  gift: async (id, until) => calls.push(['gift', id, until > Date.now() + 27 * 86400000]),
  remove: async (id) => calls.push(['delete', id]),
};
const server = adminServer({ login: 'boss', hash: hashPassword('right'), store });
let base;
before(async () => {
  await new Promise((done) => server.listen(0, '127.0.0.1', done));
  base = `http://127.0.0.1:${server.address().port}/admin`;
});
after(() => server.close());

const post = (name, body, headers = {}) =>
  fetch(`${base}/api/${name}`, { method: 'POST', body: JSON.stringify(body), headers: { 'content-type': 'application/json', ...headers } });
const signIn = async (ip) => {
  const response = await post('login', { login: 'boss', password: 'right' }, { 'x-real-ip': ip });
  return response.headers.get('set-cookie');
};

test('nothing is served or done without signing in', async () => {
  assert.equal((await fetch(`${base}/api/users`)).status, 401);
  for (const name of ['block', 'unblock', 'delete', 'reset', 'gift']) {
    assert.equal((await post(name, { id: 'u1', email: 'a@b.c' }, { cookie: 'fokus_admin=guess' })).status, 401);
  }
  assert.deepEqual(calls, []);
});

test('wrong login or password is refused, and locked after five tries from one address', async () => {
  assert.equal((await post('login', { login: 'boss', password: 'wrong' }, { 'x-real-ip': '1' })).status, 401);
  assert.equal((await post('login', { login: 'other', password: 'right' }, { 'x-real-ip': '1' })).status, 401);
  for (let i = 0; i < 3; i++) await post('login', {}, { 'x-real-ip': '1' });
  assert.equal((await post('login', { login: 'boss', password: 'right' }, { 'x-real-ip': '1' })).status, 429);
  assert.match(await signIn('2'), /HttpOnly; Secure; SameSite=Strict/);
});

test('a signed-in admin sees accounts without password hashes, acts on them and signs out', async () => {
  const cookie = (await signIn('3')).split(';')[0];
  const users = await (await fetch(`${base}/api/users`, { headers: { cookie } })).json();
  assert.equal(users[0].email, 'a@b.c');
  assert.ok(!JSON.stringify(users).includes('secret'));

  assert.equal((await post('block', { id: 'u1' }, { cookie })).status, 200);
  assert.equal((await post('unblock', { id: 'u1' }, { cookie })).status, 200);
  assert.equal((await post('delete', { id: 'u1' }, { cookie })).status, 200);
  assert.equal((await post('reset', { email: 'a@b.c' }, { cookie })).status, 200);
  assert.deepEqual(calls, [['block', 'u1', true], ['block', 'u1', false], ['delete', 'u1'], ['reset', 'a@b.c']]);

  assert.equal((await post('delete', { id: '../x' }, { cookie })).status, 400);
  assert.equal((await post('delete', {}, { cookie })).status, 400);
  assert.equal((await post('delete', { id: 'u1' }, { cookie, 'content-type': 'text/plain' })).status, 415);
  assert.equal((await fetch(`${base}/api/block`, { method: 'POST', body: '{', headers: { cookie, 'content-type': 'application/json' } })).status, 400);
  assert.equal(calls.length, 4);

  assert.equal((await post('gift', { id: 'u1', months: 1 }, { cookie })).status, 200);
  assert.equal((await post('gift', { id: 'u1', months: 0 }, { cookie })).status, 200);
  assert.equal((await post('gift', { id: 'u1', months: 7 }, { cookie })).status, 400);
  assert.equal((await post('gift', { id: 'u1' }, { cookie })).status, 400);
  assert.deepEqual(calls.slice(4), [['gift', 'u1', true], ['gift', 'u1', false]]);

  await post('logout', {}, { cookie });
  assert.equal((await fetch(`${base}/api/users`, { headers: { cookie } })).status, 401);
});

test('a gift ends whole months later and is read back from the account', () => {
  assert.equal(giftEnd(3, new Date(2026, 10, 15)), +new Date(2027, 1, 15));
  assert.equal(giftEnd(0), 0);
  assert.equal(toUser({ customAttributes: '{"proUntil":9}' }).pro, 9);
  assert.equal(toUser({}).pro, 0);
});

test('Firebase: follows pages, and removes the data before the account', async () => {
  const { privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const asked = [];
  const answers = (url) => {
    if (url.includes('oauth2')) return { access_token: 't', expires_in: 3600 };
    if (url.endsWith('nextPageToken=')) return { users: [{ localId: 'a' }], nextPageToken: 'n' };
    if (url.includes('batchGet')) return { users: [{ localId: 'b' }] };
    return {};
  };
  const fake = async (url, options) => {
    asked.push(`${options.method} ${url.split('/').at(-1)}`);
    // No saved data yet: the account still has to go.
    const gone = options.method === 'DELETE';
    return new Response(JSON.stringify(answers(url)), { status: gone ? 404 : 200 });
  };
  const db = firebase({ client_email: 'x', project_id: 'p', private_key: privateKey.export({ type: 'pkcs8', format: 'pem' }) }, fake);
  assert.deepEqual((await db.users()).map((u) => u.id), ['a', 'b']);
  asked.length = 0;
  await db.remove('a');
  assert.deepEqual(asked, ['DELETE a', 'POST accounts:delete']);
});
