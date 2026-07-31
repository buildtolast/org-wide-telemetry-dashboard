require('dd-trace').init({
  logInjection: true,
  propagationStyle: {
    inject: ['tracecontext'],
    extract: ['tracecontext', 'datadog'],
  },
});

const express = require('express');
const { Chaos } = require('./chaos');

const SERVICE = process.env.DD_SERVICE || 'node-worker';
const PORT = process.env.PORT || 8080;

const chaos = new Chaos();
const app = express();

function log(status, message, extra = {}) {
  console.log(JSON.stringify({
    service: SERVICE,
    env: process.env.DD_ENV,
    version: process.env.DD_VERSION,
    status,
    message,
    ...extra,
  }));
}

app.get('/health', (_req, res) => res.json({ status: 'ok', service: SERVICE }));

app.get('/run', async (_req, res) => {
  const { shouldFail, latencyMs, burst } = await chaos.simulate();
  if (shouldFail) {
    log('error', 'run failed', { latencyMs, burst });
    return res.status(500).json({ status: 'error', latencyMs });
  }
  log('ok', 'run completed', { latencyMs, burst });
  res.json({ status: 'ok', latencyMs });
});

app.listen(PORT, () => log('ok', `${SERVICE} listening on ${PORT}`));
