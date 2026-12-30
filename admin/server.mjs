// FOKUS admin panel. No dependencies: Node's own http and crypto, Firebase over REST.
// `node server.mjs hash` reads a password from stdin and prints ADMIN_HASH for the env file.
import { createHash, createSign, randomBytes, scryptSync, timingSafeEqual } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { createServer } from 'node:http';

const HOUR = 3600_000;
const SESSION_MS = 12 * HOUR;
const LOCK_MS = HOUR / 4;
const MAX_FAILS_PER_IP = 5;
const MAX_FAILS_TOTAL = 60; // someone trying from many addresses
const MAX_BODY = 4096;

/** Months of PRO that can be given; 0 takes a gift back. */
const GIFTS = [0, 1, 3, 6, 12, 1200];

export function giftEnd(months, from = new Date()) {
  return months && new Date(from).setMonth(from.getMonth() + months);
}

export const hashPassword = (password, salt = randomBytes(16).toString('hex')) =>
  `${salt}:${scryptSync(password, salt, 64).toString('hex')}`;

export function checkPassword(password, stored) {
  const [salt, hash] = stored.split(':');
  return timingSafeEqual(scryptSync(password, salt, 64), Buffer.from(hash, 'hex'));
}

const sameText = (a, b) =>
  timingSafeEqual(createHash('sha256').update(a).digest(), createHash('sha256').update(b).digest());

/** What the panel shows of an account; never the password hash Google returns with it. */
export const toUser = (u) => ({
  id: u.localId,
  email: u.email ?? '',
  name: u.displayName ?? '',
  verified: u.emailVerified ?? false,
  blocked: u.disabled ?? false,
  created: Number(u.createdAt) || 0,
  seen: Math.max(Number(u.lastLoginAt) || 0, Date.parse(u.lastRefreshAt ?? '') || 0),
  pro: JSON.parse(u.customAttributes || '{}').proUntil ?? 0,
  providers: (u.providerUserInfo ?? []).map((p) => p.providerId),
});

/** Firebase as the project's owner. */
export function firebase(key, fetcher = fetch) {
  let token, expires = 0;

  async function accessToken() {
    if (Date.now() < expires) return token;
    const now = Math.floor(Date.now() / 1000);
    const part = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
    const unsigned = `${part({ alg: 'RS256', typ: 'JWT' })}.${part({
      iss: key.client_email, scope: 'https://www.googleapis.com/auth/cloud-platform',
      aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 3600,
    })}`;
    const assertion = `${unsigned}.${createSign('RSA-SHA256').update(unsigned).sign(key.private_key, 'base64url')}`;
    const response = await fetcher('https://oauth2.googleapis.com/token', {
      method: 'POST',
      body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }),
      signal: AbortSignal.timeout(20_000),
    });
    if (!response.ok) throw new Error(`token: ${response.status}`);
    const body = await response.json();
    expires = Date.now() + (body.expires_in - 60) * 1000;
    return (token = body.access_token);
  }

  async function call(method, url, body) {
    const response = await fetcher(url, {
      method,
      headers: { authorization: `Bearer ${await accessToken()}`, 'content-type': 'application/json' },
      body: body && JSON.stringify(body),
      signal: AbortSignal.timeout(20_000),
    });
    if (!response.ok && !(method === 'DELETE' && response.status === 404))
      throw new Error(`${method} ${new URL(url).pathname}: ${response.status}`);
    return response.json();
  }

  const auth = `https://identitytoolkit.googleapis.com/v1/projects/${key.project_id}/accounts`;
  return {
    // shortcut: every account in one answer, page it on the server past ~20 000 accounts.
    async users() {
      const all = [];
      let next = '';
      do {
        const page = await call('GET', `${auth}:batchGet?maxResults=1000&nextPageToken=${encodeURIComponent(next)}`);
        all.push(...(page.users ?? []).map(toUser));
        next = page.nextPageToken ?? '';
      } while (next);
      return all;
    },
    block: (id, blocked) => call('POST', `${auth}:update`, { localId: id, disableUser: blocked }),
    /** The app reads this from the account's signed token; the user cannot change it. */
    gift: (id, until) => call('POST', `${auth}:update`, { localId: id, customAttributes: JSON.stringify(until ? { proUntil: until } : {}) }),
    resetPassword: (email) => call('POST', `${auth}:sendOobCode`, { requestType: 'PASSWORD_RESET', email }),
    /** The data first: without the account nobody could find it again. */
    async remove(id) {
      await call('DELETE', `https://firestore.googleapis.com/v1/projects/${key.project_id}/databases/(default)/documents/users/${id}`);
      await call('POST', `${auth}:delete`, { localId: id });
    },
  };
}

const asset = (name) => readFileSync(new URL(name, import.meta.url));
const PAGES = {
  '/admin': ['text/html; charset=utf-8', asset('./index.html')],
  '/admin/app.js': ['text/javascript; charset=utf-8', asset('./app.js')],
  '/admin/admin.css': ['text/css; charset=utf-8', asset('./admin.css')],
};

export function adminServer({ login, hash, store }) {
  const sessions = new Map(); // token -> when it ends; a restart signs everyone out
  const fails = new Map(); // address -> { count, until }

  const failsOf = (who) => {
    const f = fails.get(who);
    if (f && f.until < Date.now()) fails.delete(who);
    return fails.get(who)?.count ?? 0;
  };
  const addFail = (who) => fails.set(who, { count: failsOf(who) + 1, until: Date.now() + LOCK_MS });
  const tokenOf = (req) => /(?:^|;\s*)fokus_admin=([\w-]+)/.exec(req.headers.cookie ?? '')?.[1];
  const signedIn = (req) => (sessions.get(tokenOf(req)) ?? 0) > Date.now();
  const cookie = (token, seconds) =>
    `fokus_admin=${token}; Path=/admin; HttpOnly; Secure; SameSite=Strict; Max-Age=${seconds}`;

  async function readJson(req) {
    let text = '';
    for await (const chunk of req) {
      text += chunk;
      if (text.length > MAX_BODY) throw new SyntaxError('too long');
    }
    const body = JSON.parse(text || '{}');
    if (body === null || typeof body !== 'object') throw new SyntaxError('not an object');
    return body;
  }

  function signIn(req, body, send) {
    // nginx sets x-real-ip; the server itself listens on 127.0.0.1 only.
    const ip = String(req.headers['x-real-ip'] ?? req.socket.remoteAddress);
    if (failsOf(ip) >= MAX_FAILS_PER_IP || failsOf('*') >= MAX_FAILS_TOTAL) return send(429, { error: 'locked' });
    const rightPassword = checkPassword(String(body.password ?? ''), hash);
    if (!sameText(String(body.login ?? ''), login) || !rightPassword) {
      addFail(ip);
      addFail('*');
      console.warn(`failed sign-in from ${ip}`);
      return send(401, { error: 'wrong' });
    }
    fails.delete(ip);
    for (const [token, end] of sessions) if (end < Date.now()) sessions.delete(token);
    const token = randomBytes(32).toString('base64url');
    sessions.set(token, Date.now() + SESSION_MS);
    send(200, {}, { 'set-cookie': cookie(token, SESSION_MS / 1000) });
  }

  async function action(name, body, send) {
    if (name === 'reset') {
      if (typeof body.email !== 'string' || !body.email.includes('@')) return send(400, { error: 'bad' });
      await store.resetPassword(body.email);
    } else {
      if (!/^[\w-]{1,128}$/.test(body.id ?? '')) return send(400, { error: 'bad' });
      if (name === 'gift') {
        if (!GIFTS.includes(body.months)) return send(400, { error: 'bad' });
        await store.gift(body.id, giftEnd(body.months));
      } else if (name === 'delete') await store.remove(body.id);
      else await store.block(body.id, name === 'block');
    }
    console.log(`${name} ${body.id ?? ''}`);
    send(200, {});
  }

  async function handle(req, res) {
    const path = new URL(req.url, 'http://x').pathname.replace(/\/$/, '');
    const send = (status, body, headers = {}) => {
      res.writeHead(status, {
        'content-type': 'application/json', 'cache-control': 'no-store', 'x-robots-tag': 'noindex', ...headers,
      });
      res.end(body instanceof Buffer ? body : JSON.stringify(body));
    };
    if (req.method === 'GET' && Object.hasOwn(PAGES, path)) {
      return send(200, PAGES[path][1], { 'content-type': PAGES[path][0] });
    }
    if (req.method === 'GET' && path === '/admin/api/users') {
      return signedIn(req) ? send(200, await store.users()) : send(401, { error: 'signin' });
    }
    const name = /^\/admin\/api\/(login|logout|block|unblock|delete|reset|gift)$/.exec(path)?.[1];
    if (req.method !== 'POST' || !name) return send(404, { error: 'none' });
    // A foreign page cannot send this type without asking first, on top of the SameSite cookie.
    if (req.headers['content-type'] !== 'application/json') return send(415, { error: 'bad' });
    if (name !== 'login' && !signedIn(req)) return send(401, { error: 'signin' });
    const body = await readJson(req);
    if (name === 'login') return signIn(req, body, send);
    if (name === 'logout') {
      sessions.delete(tokenOf(req));
      return send(200, {}, { 'set-cookie': cookie('', 0) });
    }
    await action(name, body, send);
  }

  return createServer((req, res) =>
    handle(req, res).catch((e) => {
      const bad = e instanceof SyntaxError;
      if (!bad) console.error(e.message);
      if (!res.headersSent) res.writeHead(bad ? 400 : 502, { 'content-type': 'application/json' });
      res.end(JSON.stringify({ error: bad ? 'bad' : 'firebase' }));
    }));
}

if (process.argv[2] === 'hash') {
  console.log(hashPassword(readFileSync(0, 'utf8').trim()));
} else if (process.argv[2] === 'start') {
  const { ADMIN_LOGIN, ADMIN_HASH, FIREBASE_KEY, PORT = '3260' } = process.env;
  if (!ADMIN_LOGIN || !ADMIN_HASH || !FIREBASE_KEY) throw new Error('ADMIN_LOGIN, ADMIN_HASH and FIREBASE_KEY are required');
  const store = firebase(JSON.parse(readFileSync(FIREBASE_KEY, 'utf8')));
  adminServer({ login: ADMIN_LOGIN, hash: ADMIN_HASH, store }).listen(Number(PORT), '127.0.0.1');
}
