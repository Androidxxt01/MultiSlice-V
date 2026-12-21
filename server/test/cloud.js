'use strict';

const assert = require('assert');
const { createOnlineServer } = require('../src/server');
const baseConfig = require('../src/config');

function fakeDiscord(url, init) {
  if (String(url).endsWith('/oauth2/token')) {
    const body = new URLSearchParams(init.body);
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
    assert.strictEqual((await call('POST', 'save', { data: 'one', revision: 0 }, session)).body.revision, 1);
    const conflict = await call('POST', 'save', { data: 'two', revision: 0 }, session);
    assert.strictEqual(conflict.status, 409);
    assert.strictEqual(conflict.body.info.revision, 1);
    assert.strictEqual((await call('POST', 'save', { data: 'two', revision: 1 }, session)).body.revision, 2);
    assert.strictEqual((await call('GET', 'save', null, session)).body.data, 'two');
    assert.strictEqual((await call('POST', 'save', { data: 'x'.repeat(2000), revision: 2 }, session)).status, 413);

    const state = 'abcdefghijklmnopqrstuvwxyz';
    const start = await call('GET', `auth/start?state=${state}`);
    assert.strictEqual(start.status, 302);
    assert.ok(start.headers.get('location').includes(encodeURIComponent('https://example.test/community/auth/callback')));
    assert.strictEqual((await call('GET', `auth/poll?state=${state}`)).body.done, false);
    assert.ok((await call('GET', `auth/callback?state=${state}&code=good-code`)).text.includes('logged in'));
    const done = await call('GET', `auth/poll?state=${state}`);
    assert.strictEqual(done.body.done, true);
    assert.strictEqual((await call('GET', 'save/info', null, done.body.session)).body.revision, 2);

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
