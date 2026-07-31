require('dd-trace').init({
  logInjection: true,
  propagationStyle: {
    inject: ['tracecontext'],
    extract: ['tracecontext', 'datadog'],
  },
});

const express = require('express');
const { Chaos } = require('./chaos');

const SERVICE = process.env.DD_SERVICE || 'node-service';
const PORT = process.env.PORT || 8080;
const DOWNSTREAM = [
  process.env.PYTHON_SERVICE_URL || 'http://python-service:8080',
  process.env.GO_SERVICE_URL || 'http://go-service:8080',
  process.env.RUST_SERVICE_URL || 'http://rust-service:8080',
  process.env.JAVA_SERVICE_URL || 'http://java-service:8080',
];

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

app.get('/work', async (req, res) => {
  const { shouldFail, latencyMs, burst } = await chaos.simulate();

  const results = await Promise.allSettled(
    DOWNSTREAM.map((url) =>
      fetch(`${url}/work`, {
        headers: {
          traceparent: req.headers.traceparent || '',
          tracestate: req.headers.tracestate || '',
        },
      }).then((r) => ({ url, ok: r.ok }))
    )
  );

  if (shouldFail) {
    log('error', 'work failed', { latencyMs, burst });
    return res.status(500).json({ status: 'error', latencyMs, downstream: results });
  }

  log('ok', 'work completed', { latencyMs, burst });
  res.json({ status: 'ok', latencyMs, downstream: results });
});

app.listen(PORT, () => log('ok', `${SERVICE} listening on ${PORT}`));
