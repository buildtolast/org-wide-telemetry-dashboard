// Chaos state machine: low baseline, independently scheduled burst windows.
// See docs/adr/0002-chaos-burst-windows-not-flat-rate.md.

const BASELINE_ERROR_RATE = 0.003;
const BASELINE_LATENCY_MS = [20, 150];
const BURST_ERROR_RATE = 0.15;
const BURST_LATENCY_MS = [600, 1500];
const BURST_INTERVAL_MS = [3 * 60_000, 6 * 60_000];
const BURST_DURATION_MS = [60_000, 90_000];

function randInt([min, max]) {
  return Math.floor(min + Math.random() * (max - min));
}

class Chaos {
  constructor() {
    this.burstUntil = 0;
    this.scheduleNextBurst();
  }

  scheduleNextBurst() {
    const delay = randInt(BURST_INTERVAL_MS);
    this.nextBurstAt = Date.now() + delay;
  }

  inBurst() {
    const now = Date.now();
    if (now < this.burstUntil) return true;
    if (now >= this.nextBurstAt) {
      this.burstUntil = now + randInt(BURST_DURATION_MS);
      this.scheduleNextBurst();
      return true;
    }
    return false;
  }

  async simulate() {
    const burst = this.inBurst();
    const errorRate = burst ? BURST_ERROR_RATE : BASELINE_ERROR_RATE;
    const latencyRange = burst ? BURST_LATENCY_MS : BASELINE_LATENCY_MS;
    const latencyMs = randInt(latencyRange);
    await new Promise((resolve) => setTimeout(resolve, latencyMs));
    const shouldFail = Math.random() < errorRate;
    return { shouldFail, latencyMs, burst };
  }
}

module.exports = { Chaos };
