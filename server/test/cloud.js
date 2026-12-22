'use strict';

const assert = require('assert');
const { createOnlineServer } = require('../src/server');
const baseConfig = require('../src/config');

function fakeDiscord(url, init) {
  if (String(url).endsWith('/oauth2/token')) {
    const body = new URLSearchParams(init.body);
    if (body.get('code') === 'no-client') return Promise.resolve({ ok: false, status: 401, json: async () => ({ error: 'invalid_client' }) });
    if (!body.get('code_verifier')) return Promise.resolve({ ok: false, status: 400, json: async () => ({ error: 'invalid_grant' }) });
    if (body.get('code') !== 'good-code') return Promise.resolve({ ok: false, status: 400, json: async () => ({}) });
    return Promise.resolve({ ok: true, status: 200, json: async () => ({ access_token: 'tokenAlice' }) });
  }
  const token = (init.headers.Authorization || '').slice(7);
  if (token !== 'tokenAlice') return Promise.resolve({ ok: false, status: 401, json: async () => ({}) });
  return Promise.resolve({ ok: true, status: 200, json: async () => ({ application: { id: '123' }, scopes: ['identify'], user: { id: '100', username: 'alice' } }) });
}

async function main() {
  const server = createOnlineServer({
    ...baseConfig, port: 0, host: '127.0.0.1', discoveryPort: 0, accountsFile: '', upstashUrl: '',
    discordClientId: '123', discordClientSecret: 'secret', publicUrl: 'https://example.test', fetch: fakeDiscord, maxSaveBytes: 1000
  }, () => {});
  const { port } = await server.listen(0, '127.0.0.1');
  const base = `http://127.0.0.1:${port}/community`;
  const call = async (method, route, body, session) => {
    const headers = { 'Content-Type': 'application/json' };
    if (session) headers.Authorization = `Bearer ${session}`;
    const response = await fetch(`${base}/${route}`, { method, headers, body: body ? JSON.stringify(body) : undefined, redirect: 'manual' });
    const text = await response.text();
    let json = null;
    try { json = JSON.parse(text); } catch (error) {}
    return { status: response.status, body: json, text, headers: response.headers };
  };
  try {
    assert.strictEqual((await call('POST', 'login', { token: 'badbadbadbad' })).status, 401);
    const session = (await call('POST', 'login', { token: 'tokenAlice' })).body.session;
    assert.strictEqual((await call('GET', 'me', null, session)).body.me.id, '100');
    assert.strictEqual((await call('GET', 'save', null, session)).status, 404);
    const first = (await call('POST', 'save', { data: 'one', revision: 0 }, session)).body.revision;
    assert.ok(first > 1000);
    const conflict = await call('POST', 'save', { data: 'two', revision: 0 }, session);
    assert.strictEqual(conflict.status, 409);
    assert.strictEqual(conflict.body.info.revision, first);
    assert.strictEqual((await call('POST', 'save', { data: 'two', revision: first }, session)).body.revision, first + 1);
    assert.strictEqual((await call('GET', 'save', null, session)).body.data, 'two');
    assert.strictEqual((await call('POST', 'save', { data: 'x'.repeat(2000), revision: first + 1 }, session)).status, 413);

    const state = 'abcdefghijklmnopqrstuvwxyz';
    const start = await call('GET', `auth/start?state=${state}`);
    assert.strictEqual(start.status, 302);
    assert.ok(start.headers.get('location').includes(encodeURIComponent('https://example.test/community/auth/callback')));
    assert.strictEqual((await call('GET', `auth/poll?state=${state}`)).body.done, false);
    assert.ok((await call('GET', `auth/callback?state=${state}&code=good-code`)).text.includes('logged in'));
    const done = await call('GET', `auth/poll?state=${state}`);
    assert.strictEqual(done.body.done, true);
    assert.strictEqual((await call('GET', 'save/info', null, done.body.session)).body.revision, first + 1);

    const info = (await call('GET', 'info')).body;
    assert.strictEqual(info.browserLogin, true);
    assert.strictEqual(info.persistent, false);
    assert.ok(start.headers.get('location').includes('code_challenge_method=S256'));

    const other = 'zyxwvutsrqponmlkjihgfedcba';
    await call('GET', `auth/start?state=${other}`);
    assert.ok((await call('GET', `auth/callback?state=${other}&code=no-client`)).text.includes('client secret'));
    assert.strictEqual((await call('GET', `auth/poll?state=${other}`)).body.error, 'login_failed');
    const page = await fetch(`${base}/auth/start?state=short`, { headers: { Accept: 'text/html' } });
    assert.ok(page.headers.get('content-type').includes('text/html'));

    const restarted = createOnlineServer({
      ...baseConfig, port: 0, host: '127.0.0.1', discoveryPort: 0, accountsFile: '', upstashUrl: '',
      discordClientId: '123', discordClientSecret: 'secret', publicUrl: 'https://example.test', fetch: fakeDiscord
    }, () => {});
    const again = await restarted.listen(0, '127.0.0.1');
    const me = await fetch(`http://127.0.0.1:${again.port}/community/me`, { headers: { Authorization: `Bearer ${session}` } });
    assert.strictEqual(me.status, 200);
    await restarted.close();
    const forged = `${session.split('.')[0]}.${'A'.repeat(43)}`;
    assert.strictEqual((await call('GET', 'me', null, forged)).status, 401);

    await call('POST', 'logout', {}, session);
    assert.strictEqual((await call('GET', 'save/info', null, session)).status, 401);
    console.log('cloud ok');
  } finally {
    await server.close();
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
