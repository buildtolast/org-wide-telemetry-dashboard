require('dd-trace').init({
  logInjection: true,
  propagationStyle: {
    inject: ['tracecontext'],
    extract: ['tracecontext', 'datadog'],
  },
});

const SERVICE = process.env.DD_SERVICE || 'loadgen';

const TARGETS = [
  {
    name: 'node-service',
    url: `${process.env.NODE_SERVICE_URL || 'http://node-service:8080'}/work`,
    minMs: 2000,
    maxMs: 4000,
  },
  {
    name: 'node-worker',
    url: `${process.env.NODE_WORKER_URL || 'http://node-worker:8080'}/run`,
    minMs: 5000,
    maxMs: 10000,
  },
  {
    name: 'python-worker',
    url: `${process.env.PYTHON_WORKER_URL || 'http://python-worker:8080'}/run`,
    minMs: 5000,
    maxMs: 10000,
  },
  {
    name: 'go-worker',
    url: `${process.env.GO_WORKER_URL || 'http://go-worker:8080'}/run`,
    minMs: 5000,
    maxMs: 10000,
  },
  {
    name: 'rust-worker',
    url: `${process.env.RUST_WORKER_URL || 'http://rust-worker:8080'}/run`,
    minMs: 5000,
    maxMs: 10000,
  },
  {
    name: 'java-worker',
    url: `${process.env.JAVA_WORKER_URL || 'http://java-worker:8080'}/run`,
    minMs: 5000,
    maxMs: 10000,
  },
];

function log(target, status, httpStatus, durationMs) {
  console.log(JSON.stringify({
    service: SERVICE,
    env: process.env.DD_ENV,
    version: process.env.DD_VERSION,
    target,
    status,
    http_status: httpStatus,
    duration_ms: durationMs,
  }));
}

function randomDelay(minMs, maxMs) {
  return minMs + Math.random() * (maxMs - minMs);
}

async function callOnce(target) {
  const start = Date.now();
  try {
    const res = await fetch(target.url);
    const durationMs = Date.now() - start;
    log(target.name, res.ok ? 'ok' : 'error', res.status, durationMs);
  } catch (err) {
    const durationMs = Date.now() - start;
    log(target.name, 'error', 0, durationMs);
  }
}

function scheduleLoop(target) {
  async function tick() {
    await callOnce(target);
    setTimeout(tick, randomDelay(target.minMs, target.maxMs));
  }
  setTimeout(tick, randomDelay(target.minMs, target.maxMs));
}

for (const target of TARGETS) {
  scheduleLoop(target);
}
