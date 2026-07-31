# Chaos state machine: low baseline, independently scheduled burst windows.
# See docs/adr/0002-chaos-burst-windows-not-flat-rate.md.
# Mirrors apps/node/service/chaos.js.

import asyncio
import random
import time

BASELINE_ERROR_RATE = 0.003
BASELINE_LATENCY_MS = (20, 150)
BURST_ERROR_RATE = 0.15
BURST_LATENCY_MS = (600, 1500)
BURST_INTERVAL_MS = (3 * 60_000, 6 * 60_000)
BURST_DURATION_MS = (60_000, 90_000)


def rand_int(bounds):
    low, high = bounds
    return int(low + random.random() * (high - low))


class Chaos:
    def __init__(self):
        self.burst_until = 0
        self.next_burst_at = 0
        self._schedule_next_burst()

    def _schedule_next_burst(self):
        delay = rand_int(BURST_INTERVAL_MS)
        self.next_burst_at = time.time() * 1000 + delay

    def _in_burst(self):
        now = time.time() * 1000
        if now < self.burst_until:
            return True
        if now >= self.next_burst_at:
            self.burst_until = now + rand_int(BURST_DURATION_MS)
            self._schedule_next_burst()
            return True
        return False

    async def simulate(self):
        burst = self._in_burst()
        error_rate = BURST_ERROR_RATE if burst else BASELINE_ERROR_RATE
        latency_range = BURST_LATENCY_MS if burst else BASELINE_LATENCY_MS
        latency_ms = rand_int(latency_range)
        await asyncio.sleep(latency_ms / 1000)
        should_fail = random.random() < error_rate
        return {"should_fail": should_fail, "latency_ms": latency_ms, "burst": burst}
