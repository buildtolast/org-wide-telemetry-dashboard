// Chaos state machine: low baseline, independently scheduled burst windows.
// See docs/adr/0002-chaos-burst-windows-not-flat-rate.md.
// Mirrors apps/node/service/chaos.js.

package main

import (
	"math/rand"
	"sync"
	"time"
)

const (
	baselineErrorRate = 0.003
	burstErrorRate    = 0.15
)

var (
	baselineLatencyMs = [2]int{20, 150}
	burstLatencyMs    = [2]int{600, 1500}
	burstIntervalMs   = [2]int{3 * 60_000, 6 * 60_000}
	burstDurationMs   = [2]int{60_000, 90_000}
)

func randInt(rng [2]int) int {
	min, max := rng[0], rng[1]
	return min + rand.Intn(max-min)
}

// Chaos tracks burst-window scheduling state. Safe for concurrent use.
type Chaos struct {
	mu          sync.Mutex
	nextBurstAt time.Time
	burstUntil  time.Time
}

func NewChaos() *Chaos {
	c := &Chaos{}
	c.scheduleNextBurst()
	return c
}

func (c *Chaos) scheduleNextBurst() {
	delay := time.Duration(randInt(burstIntervalMs)) * time.Millisecond
	c.nextBurstAt = time.Now().Add(delay)
}

func (c *Chaos) inBurst() bool {
	c.mu.Lock()
	defer c.mu.Unlock()

	now := time.Now()
	if now.Before(c.burstUntil) {
		return true
	}
	if !now.Before(c.nextBurstAt) {
		c.burstUntil = now.Add(time.Duration(randInt(burstDurationMs)) * time.Millisecond)
		c.scheduleNextBurst()
		return true
	}
	return false
}

// Simulate sleeps for a randomized latency and returns whether the request
// should fail, the latency in milliseconds, and whether it ran during a burst.
func (c *Chaos) Simulate() (shouldFail bool, latencyMs int, burst bool) {
	burst = c.inBurst()

	errorRate := baselineErrorRate
	latencyRange := baselineLatencyMs
	if burst {
		errorRate = burstErrorRate
		latencyRange = burstLatencyMs
	}

	latencyMs = randInt(latencyRange)
	time.Sleep(time.Duration(latencyMs) * time.Millisecond)
	shouldFail = rand.Float64() < errorRate
	return shouldFail, latencyMs, burst
}
