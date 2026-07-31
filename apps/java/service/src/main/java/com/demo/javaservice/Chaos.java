package com.demo.javaservice;

import org.springframework.stereotype.Component;

import java.util.concurrent.ThreadLocalRandom;

/**
 * Chaos state machine: low baseline, independently scheduled burst windows.
 * See docs/adr/0002-chaos-burst-windows-not-flat-rate.md.
 *
 * Mirrors apps/node/service/chaos.js.
 */
@Component
public class Chaos {

    private static final double BASELINE_ERROR_RATE = 0.003;
    private static final long[] BASELINE_LATENCY_MS = {20, 150};
    private static final double BURST_ERROR_RATE = 0.15;
    private static final long[] BURST_LATENCY_MS = {600, 1500};
    private static final long[] BURST_INTERVAL_MS = {3 * 60_000L, 6 * 60_000L};
    private static final long[] BURST_DURATION_MS = {60_000L, 90_000L};

    private long burstUntil = 0L;
    private long nextBurstAt;

    public Chaos() {
        scheduleNextBurst();
    }

    private synchronized void scheduleNextBurst() {
        nextBurstAt = System.currentTimeMillis() + randLong(BURST_INTERVAL_MS);
    }

    private synchronized boolean inBurst() {
        long now = System.currentTimeMillis();
        if (now < burstUntil) {
            return true;
        }
        if (now >= nextBurstAt) {
            burstUntil = now + randLong(BURST_DURATION_MS);
            scheduleNextBurst();
            return true;
        }
        return false;
    }

    private static long randLong(long[] range) {
        return range[0] + (long) (ThreadLocalRandom.current().nextDouble() * (range[1] - range[0]));
    }

    public record Result(boolean shouldFail, long latencyMs, boolean burst) {}

    public Result simulate() throws InterruptedException {
        boolean burst = inBurst();
        double errorRate = burst ? BURST_ERROR_RATE : BASELINE_ERROR_RATE;
        long[] latencyRange = burst ? BURST_LATENCY_MS : BASELINE_LATENCY_MS;
        long latencyMs = randLong(latencyRange);
        Thread.sleep(latencyMs);
        boolean shouldFail = ThreadLocalRandom.current().nextDouble() < errorRate;
        return new Result(shouldFail, latencyMs, burst);
    }
}
