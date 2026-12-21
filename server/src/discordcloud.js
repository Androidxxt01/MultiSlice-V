'use strict';

const crypto = require('crypto');

const SESSION_SECONDS = 60 * 60 * 24 * 60;
const AUTH_MS = 10 * 60 * 1000;
const MAX_PENDING = 5000;

class CloudError extends Error {
  constructor(status, code, message, info) {
    super(message);
    this.status = status;
    this.code = code;
    this.info = info;
  }
}

function now() {
  return Date.now();
}

function clean(value, max) {
  return typeof value === 'string' ? value.replace(/[\u0000-\u001f\u007f]/g, '').trim().slice(0, max) : '';
}

class DiscordCloud {
  constructor(config, store, log = () => {}) {
    this.config = config;
    this.store = store;
    this.log = log;
    this.fetch = config.fetch || globalThis.fetch;
    this.pending = new Map();
    this.buckets = new Map();
  }

  attach(server) {
    this.server = server;
  }

  get browserLoginReady() {
    return Boolean(this.config.discordClientId && this.config.discordClientSecret && this.config.publicUrl);
  }

  http(request, response, parts, url) {
    if (parts[0] !== 'community') return undefined;
    this.handle(request, response, parts.slice(1), url || new URL(request.url, 'http://localhost')).catch((error) => {
      const status = error instanceof CloudError ? error.status : 500;
      if (status === 500) this.log(`[d] ${error.stack || error.message}`);
      const body = { error: error instanceof CloudError ? error.code : 'server_error', message: status === 500 ? 'Something went wrong' : error.message };
      if (error.info) body.info = error.info;
      this.send(response, status, body);
    });
    return true;
  }

  send(response, status, body) {
    if (response.headersSent) return;
    const text = JSON.stringify(body);
    response.writeHead(status, {
      'Content-Type': 'application/json; charset=utf-8',
      'Content-Length': Buffer.byteLength(text),
      'Cache-Control': 'no-store',
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS'
    });
    response.end(text);
  }

  page(response, message) {
    const text = `<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>MultiSlice</title><body style="font-family:sans-serif;background:#1b1b2f;color:#fff;display:flex;align-items:center;justify-content:center;height:100vh;margin:0"><p style="font-size:1.3em;text-align:center;padding:1em">${message}</p>`;
    response.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8', 'Content-Length': Buffer.byteLength(text), 'Cache-Control': 'no-store' });
    response.end(text);
  }

  limit(request) {
    const key = (request.headers['x-forwarded-for'] || request.socket.remoteAddress || '').split(',')[0].trim();
    const time = now();
    let bucket = this.buckets.get(key);
    if (!bucket) {
      bucket = { tokens: 30, last: time };
      this.buckets.set(key, bucket);
      if (this.buckets.size > 50000) this.buckets.clear();
    }
    bucket.tokens = Math.min(30, bucket.tokens + ((time - bucket.last) / 1000) * 2);
    bucket.last = time;
    if (bucket.tokens < 1) throw new CloudError(429, 'rate_limited', 'Too many requests, slow down');
    bucket.tokens -= 1;
  }

  async body(request, limit = 4096) {
    let text;
    try {
      text = await this.server.readBody(request, limit);
    } catch (error) {
      throw new CloudError(413, 'too_large', 'The body is too large');
    }
    if (!text) return {};
    try {
      const data = JSON.parse(text);
      return data !== null && typeof data === 'object' ? data : {};
    } catch (error) {
      throw new CloudError(400, 'bad_json', 'The body is not JSON');
    }
  }

  async readJson(key) {
    const value = await this.store.get(key);
    if (value === null || value === undefined) return null;
    if (typeof value === 'object') return value;
    try {
      return JSON.parse(value);
    } catch (error) {
      return null;
    }
  }

  async sessionOf(request) {
    const header = request.headers.authorization || '';
    const token = header.startsWith('Bearer ') ? header.slice(7).trim() : '';
    if (!/^[A-Za-z0-9_-]{20,80}$/.test(token)) throw new CloudError(401, 'not_logged_in', 'Log in with Discord first');
    const session = await this.readJson(`ms:dsession:${token}`);
    if (!session || !session.user || session.expires < now()) throw new CloudError(401, 'not_logged_in', 'Log in with Discord first');
    return { token, user: session.user };
  }

  profile(user) {
    return { id: user.id, username: user.username, globalName: user.globalName, avatar: user.avatar, bio: '', joined: user.joined || 0, online: true, lastSeen: now() };
  }

  async handle(request, response, parts, url) {
    if (request.method === 'OPTIONS') return this.send(response, 204, {});
    this.limit(request);
    const route = `${request.method} ${parts.join('/')}`;
    switch (route) {
      case 'POST login': {
        const body = await this.body(request);
        return this.send(response, 200, await this.login(await this.verify(body.token)));
      }
      case 'POST logout': {
        const { token } = await this.sessionOf(request);
        await this.store.del(`ms:dsession:${token}`);
        return this.send(response, 200, { ok: true });
      }
      case 'GET me': {
        const { user } = await this.sessionOf(request);
        return this.send(response, 200, { me: this.profile(user), stats: null });
      }
      case 'GET friends':
        await this.sessionOf(request);
        return this.send(response, 200, { friends: [], incoming: [], outgoing: [] });
      case 'GET auth/start':
      case 'GET auth/callback':
      case 'GET auth/poll':
        return this.browserAuth(response, parts[1], url);
      case 'GET save/info': {
        const { user } = await this.sessionOf(request);
        return this.send(response, 200, this.info(await this.readJson(`ms:dsave:${user.id}`)));
      }
      case 'GET save': {
        const { user } = await this.sessionOf(request);
        const save = await this.readJson(`ms:dsave:${user.id}`);
        if (!save) throw new CloudError(404, 'no_save', 'There is no cloud save yet');
        return this.send(response, 200, Object.assign(this.info(save), { data: save.data }));
      }
      case 'POST save': {
        const { user } = await this.sessionOf(request);
        return this.send(response, 200, await this.write(user, await this.body(request, this.config.maxSaveBytes + 4096)));
      }
      case 'POST save/delete': {
        const { user } = await this.sessionOf(request);
        await this.store.del(`ms:dsave:${user.id}`);
        return this.send(response, 200, this.info(null));
      }
      default:
        throw new CloudError(404, 'not_found', 'Unknown community route');
    }
  }

  info(save) {
    if (!save) return { exists: false, revision: 0, updatedAt: 0, size: 0, hash: '' };
    return { exists: true, revision: save.revision, updatedAt: save.updatedAt, size: save.size, hash: save.hash, device: save.device || '' };
  }

  async write(user, body) {
    if (typeof body.data !== 'string' || body.data.length === 0) throw new CloudError(400, 'bad_save', 'The save is missing');
    const size = Buffer.byteLength(body.data);
    if (size > this.config.maxSaveBytes) throw new CloudError(413, 'too_large', 'The save is too large');
    const key = `ms:dsave:${user.id}`;
    const current = this.info(await this.readJson(key));
    if (body.force !== true && current.exists && Number(body.revision) !== current.revision) {
      throw new CloudError(409, 'conflict', 'The cloud save changed on another device', current);
    }
    const hash = crypto.createHash('sha256').update(body.data).digest('hex');
    if (current.exists && current.hash === hash) return current;
    const save = { revision: current.revision + 1, updatedAt: now(), size, hash, device: clean(body.device, 40), data: body.data };
    await this.store.set(key, JSON.stringify(save));
    return this.info(save);
  }

  async verify(token) {
    if (typeof token !== 'string' || token.length < 10 || token.length > 200) throw new CloudError(400, 'bad_token', 'Missing Discord token');
    if (typeof this.fetch !== 'function') throw new CloudError(500, 'no_fetch', 'The server cannot reach Discord');
    const result = await this.fetch(`${this.config.discordApi}/oauth2/@me`, { headers: { Authorization: `Bearer ${token}` } });
    if (result.status === 401) throw new CloudError(401, 'bad_token', 'Discord did not accept the login');
    if (!result.ok) throw new CloudError(502, 'discord_error', `Discord answered ${result.status}`);
    const data = await result.json();
    const application = data && data.application ? String(data.application.id) : '';
    if (this.config.discordClientId && application !== this.config.discordClientId) throw new CloudError(403, 'wrong_app', 'The login came from another app');
    if (!data.user || !data.user.id) throw new CloudError(403, 'no_identify', 'The login has no identify scope');
    return data.user;
  }

  async login(discord) {
    const user = {
      id: String(discord.id),
      username: clean(discord.username, 40),
      globalName: clean(discord.global_name || '', 40),
      avatar: clean(discord.avatar || '', 80)
    };
    const token = crypto.randomBytes(24).toString('base64url');
    const expires = now() + SESSION_SECONDS * 1000;
    await this.store.set(`ms:dsession:${token}`, JSON.stringify({ user, expires }), SESSION_SECONDS);
    return { session: token, expires, me: this.profile(user) };
  }

  redirectUri() {
    return `${String(this.config.publicUrl).replace(/\/+$/, '')}/community/auth/callback`;
  }

  async browserAuth(response, step, url) {
    const state = url.searchParams.get('state') || '';
    if (!/^[A-Za-z0-9_-]{16,64}$/.test(state)) throw new CloudError(400, 'bad_state', 'Missing login state');
    const time = now();
    for (const [key, entry] of this.pending) if (entry.expires < time) this.pending.delete(key);

    if (step === 'start') {
      if (!this.browserLoginReady) throw new CloudError(503, 'no_browser_login', 'This server cannot log in with the browser');
      if (!this.pending.has(state)) {
        if (this.pending.size >= MAX_PENDING) throw new CloudError(503, 'busy', 'Too many logins, try again later');
        this.pending.set(state, { expires: time + AUTH_MS, result: null, error: null });
      }
      const target = new URL('https://discord.com/oauth2/authorize');
      target.searchParams.set('client_id', this.config.discordClientId);
      target.searchParams.set('response_type', 'code');
      target.searchParams.set('scope', 'identify');
      target.searchParams.set('redirect_uri', this.redirectUri());
      target.searchParams.set('state', state);
      response.writeHead(302, { Location: target.toString(), 'Cache-Control': 'no-store' });
      return response.end();
    }

    const entry = this.pending.get(state);
    if (step === 'callback') {
      if (!entry) return this.page(response, 'This login expired. Go back to the game and try again.');
      const code = url.searchParams.get('code');
      if (!code) {
        entry.error = 'Discord login was cancelled';
        return this.page(response, 'The login was cancelled. You can go back to the game.');
      }
      try {
        entry.result = await this.login(await this.verify(await this.exchange(code)));
        return this.page(response, 'You are logged in. You can go back to the game.');
      } catch (error) {
        entry.error = error instanceof CloudError ? error.message : 'Discord login failed';
        return this.page(response, 'The login failed. Go back to the game and try again.');
      }
    }

    if (!entry) throw new CloudError(404, 'no_login', 'This login expired');
    if (entry.error) {
      this.pending.delete(state);
      throw new CloudError(401, 'login_failed', entry.error);
    }
    if (!entry.result) return this.send(response, 200, { done: false });
    this.pending.delete(state);
    return this.send(response, 200, Object.assign({ done: true }, entry.result));
  }

  async exchange(code) {
    const form = new URLSearchParams({
      client_id: this.config.discordClientId,
      client_secret: this.config.discordClientSecret,
      grant_type: 'authorization_code',
      code: String(code).slice(0, 200),
      redirect_uri: this.redirectUri()
    });
    const result = await this.fetch(`${this.config.discordApi}/oauth2/token`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: form.toString()
    });
    if (!result.ok) throw new CloudError(401, 'bad_code', 'Discord did not accept the login');
    const data = await result.json();
    if (!data || typeof data.access_token !== 'string') throw new CloudError(502, 'discord_error', 'Discord sent no token');
    return data.access_token;
  }
}

module.exports = { DiscordCloud };
