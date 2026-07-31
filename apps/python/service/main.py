import json
import logging
import os
import sys

from fastapi import FastAPI, Response
from chaos import Chaos

SERVICE = os.environ.get("DD_SERVICE", "python-service")

chaos = Chaos()
app = FastAPI()


class JsonFormatter(logging.Formatter):
    def format(self, record):
        payload = {
            "service": SERVICE,
            "env": os.environ.get("DD_ENV"),
            "version": os.environ.get("DD_VERSION"),
            "status": getattr(record, "status", "ok"),
            "message": record.getMessage(),
        }
        for field in ("latency_ms", "burst"):
            if hasattr(record, field):
                payload[field] = getattr(record, field)
        for field in ("dd.trace_id", "dd.span_id"):
            if hasattr(record, field):
                payload[field] = getattr(record, field)
        return json.dumps(payload)


handler = logging.StreamHandler(sys.stdout)
handler.setFormatter(JsonFormatter())
logger = logging.getLogger(SERVICE)
logger.setLevel(logging.INFO)
logger.addHandler(handler)


def log(status, message, **extra):
    logger.info(message, extra={"status": status, **extra})


@app.get("/health")
async def health():
    return {"status": "ok", "service": SERVICE}


@app.get("/work")
async def work(response: Response):
    result = await chaos.simulate()
    should_fail = result["should_fail"]
    latency_ms = result["latency_ms"]
    burst = result["burst"]

    if should_fail:
        log("error", "work failed", latency_ms=latency_ms, burst=burst)
        response.status_code = 500
        return {"status": "error", "latency_ms": latency_ms}

    log("ok", "work completed", latency_ms=latency_ms, burst=burst)
    return {"status": "ok", "latency_ms": latency_ms}
