// Chaos state machine: low baseline, independently scheduled burst windows.
// See docs/adr/0002-chaos-burst-windows-not-flat-rate.md.
// Mirrors apps/node/service/chaos.js (worker uses the identical shape).

use rand::Rng;
use std::sync::Mutex;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

const BASELINE_ERROR_RATE: f64 = 0.003;
const BASELINE_LATENCY_MS: (u64, u64) = (20, 150);
const BURST_ERROR_RATE: f64 = 0.15;
const BURST_LATENCY_MS: (u64, u64) = (600, 1500);
const BURST_INTERVAL_MS: (u64, u64) = (3 * 60_000, 6 * 60_000);
const BURST_DURATION_MS: (u64, u64) = (60_000, 90_000);

fn now_ms() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .expect("system clock before epoch")
        .as_millis() as u64
}

fn rand_int((min, max): (u64, u64)) -> u64 {
    rand::thread_rng().gen_range(min..max)
}

struct ChaosState {
    burst_until: u64,
    next_burst_at: u64,
}

pub struct Chaos {
    state: Mutex<ChaosState>,
}

pub struct SimResult {
    pub should_fail: bool,
    pub latency_ms: u64,
    pub burst: bool,
}

impl Chaos {
    pub fn new() -> Self {
        let next_burst_at = now_ms() + rand_int(BURST_INTERVAL_MS);
        Chaos {
            state: Mutex::new(ChaosState {
                burst_until: 0,
                next_burst_at,
            }),
        }
    }

    fn in_burst(&self) -> bool {
        let mut state = self.state.lock().expect("chaos state mutex poisoned");
        let now = now_ms();
        if now < state.burst_until {
            return true;
        }
        if now >= state.next_burst_at {
            state.burst_until = now + rand_int(BURST_DURATION_MS);
            state.next_burst_at = now + rand_int(BURST_INTERVAL_MS);
            return true;
        }
        false
    }

    pub async fn simulate(&self) -> SimResult {
        let burst = self.in_burst();
        let error_rate = if burst { BURST_ERROR_RATE } else { BASELINE_ERROR_RATE };
        let latency_range = if burst { BURST_LATENCY_MS } else { BASELINE_LATENCY_MS };
        let latency_ms = rand_int(latency_range);

        tokio::time::sleep(Duration::from_millis(latency_ms)).await;

        let should_fail = rand::thread_rng().gen::<f64>() < error_rate;
        SimResult {
            should_fail,
            latency_ms,
            burst,
        }
    }
}
