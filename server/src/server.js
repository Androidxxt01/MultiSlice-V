'use strict';

const { createServer } = require('./network');
const { MultiSlice } = require('./multislice');
const { Accounts } = require('./accounts');
const { createStore } = require('./store');
const { DiscordCloud } = require('./discordcloud');

function createOnlineServer(config, log = console.log) {
  const server = createServer({
    host: config.host,
    port: config.port,
    path: config.path,
    name: config.serverName,
    game: 'multislice',
    protocol: config.protocolVersion,
    motd: config.motd,
    uniqueNames: true,
    maxNameLength: 20,
    maxClients: config.maxClients,
    maxRooms: config.maxRooms,
    maxPlayersPerRoom: config.maxPlayersLimit,
    maxSpectators: config.maxSpectators,
    heartbeatInterval: config.heartbeatMs,
    heartbeatTimeout: config.timeoutMs,
    graceMs: config.graceMs,
    allowedOrigins: config.origins,
    discoveryPort: config.discoveryPort,
    discoveryRequest: 'MULTISLICE_DISCOVER',
    discoveryTag: 'multislice',
    log: false
  });
  const store = createStore(config);
  const accounts = config.accounts === false ? null : new Accounts(store, log);
  server.use(new MultiSlice(config, log, accounts));
  if (config.discordCloud !== false) server.use(new DiscordCloud(config, store, log));
  server.accounts = accounts;
  return server;
}

module.exports = { createOnlineServer };
