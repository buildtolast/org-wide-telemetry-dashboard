// rust-worker: triggered directly by Loadgen on its own schedule.
// Does not call further downstream apps. See CONTEXT.md and
// docs/adr/0004-forced-full-sampling-and-dual-propagation.md for why this
// stack uses manual OpenTelemetry instead of dd-trace.

mod chaos;

use axum::{
    extract::{Request, State},
    http::{HeaderMap, StatusCode},
    middleware::{self, Next},
    response::Response,
    routing::get,
    Json, Router,
};
use chaos::Chaos;
use opentelemetry::propagation::Extractor;
use opentelemetry::trace::{TraceContextExt, TracerProvider as _};
use opentelemetry::KeyValue;
use opentelemetry_otlp::WithExportConfig;
use opentelemetry_sdk::propagation::TraceContextPropagator;
use opentelemetry_sdk::trace::{self as sdktrace, Sampler};
use opentelemetry_sdk::Resource;
use serde_json::json;
use std::sync::Arc;
use tracing::Instrument;
use tracing_opentelemetry::OpenTelemetrySpanExt;
use tracing_subscriber::layer::SubscriberExt;
use tracing_subscriber::util::SubscriberInitExt;

struct AppState {
    chaos: Chaos,
    service: String,
    env: String,
    version: String,
}

struct HeaderExtractor<'a>(&'a HeaderMap);

impl<'a> Extractor for HeaderExtractor<'a> {
    fn get(&self, key: &str) -> Option<&str> {
        self.0.get(key).and_then(|v| v.to_str().ok())
    }

    fn keys(&self) -> Vec<&str> {
        self.0.keys().map(|k| k.as_str()).collect()
    }
}

fn init_tracing(service: &str, env: &str, version: &str, stack: &str) {
    let endpoint = std::env::var("OTEL_EXPORTER_OTLP_ENDPOINT")
        .unwrap_or_else(|_| "http://datadog-agent:4317".to_string());

    let resource = Resource::new(vec![
        KeyValue::new("service.name", service.to_string()),
        KeyValue::new("deployment.environment", env.to_string()),
        KeyValue::new("service.version", version.to_string()),
        KeyValue::new("stack", stack.to_string()),
    ]);

    let provider = opentelemetry_otlp::new_pipeline()
        .tracing()
        .with_exporter(
            opentelemetry_otlp::new_exporter()
                .tonic()
                .with_endpoint(endpoint),
        )
        .with_trace_config(
            sdktrace::Config::default()
                .with_sampler(Sampler::AlwaysOn)
                .with_resource(resource),
        )
        .install_batch(opentelemetry_sdk::runtime::Tokio)
        .expect("failed to install OTLP tracer");

    opentelemetry::global::set_text_map_propagator(TraceContextPropagator::new());

    let tracer = provider.tracer("rust-worker");
    let otel_layer = tracing_opentelemetry::layer().with_tracer(tracer);

    tracing_subscriber::registry().with(otel_layer).init();
}

// Manually extracts the dd.trace_id / dd.span_id fields since Rust has no
// dd-trace log-injection helper. Datadog's 64-bit trace id is the low-order
// 64 bits of the 128-bit OTel trace id.
fn current_dd_ids() -> (String, String) {
    let span = tracing::Span::current();
    let context = span.context();
    let span_ref = context.span();
    let span_context = span_ref.span_context();

    let trace_bytes = span_context.trace_id().to_bytes();
    let low64 = u64::from_be_bytes(trace_bytes[8..16].try_into().unwrap());
    let span_id = u64::from_be_bytes(span_context.span_id().to_bytes());

    (low64.to_string(), span_id.to_string())
}

fn log_line(state: &AppState, status: &str, message: &str, latency_ms: u64, burst: bool) {
    let (trace_id, span_id) = current_dd_ids();
    println!(
        "{}",
        json!({
            "service": state.service,
            "env": state.env,
            "version": state.version,
            "status": status,
            "message": message,
            "latency_ms": latency_ms,
            "burst": burst,
            "dd.trace_id": trace_id,
            "dd.span_id": span_id,
        })
    );
}

async fn trace_context_middleware(request: Request, next: Next) -> Response {
    let parent_cx = opentelemetry::global::get_text_map_propagator(|propagator| {
        propagator.extract(&HeaderExtractor(request.headers()))
    });

    let span = tracing::info_span!("http_request", otel.name = %request.uri().path());
    span.set_parent(parent_cx);

    next.run(request).instrument(span).await
}

#[tracing::instrument(skip(state))]
async fn health(State(state): State<Arc<AppState>>) -> Json<serde_json::Value> {
    Json(json!({ "status": "ok", "service": state.service }))
}

#[tracing::instrument(skip(state))]
async fn run(State(state): State<Arc<AppState>>) -> (StatusCode, Json<serde_json::Value>) {
    let result = state.chaos.simulate().await;

    if result.should_fail {
        log_line(&state, "error", "run failed", result.latency_ms, result.burst);
        return (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(json!({ "status": "error", "latencyMs": result.latency_ms })),
        );
    }

    log_line(&state, "ok", "run completed", result.latency_ms, result.burst);
    (
        StatusCode::OK,
        Json(json!({ "status": "ok", "latencyMs": result.latency_ms })),
    )
}

#[tokio::main]
async fn main() {
    let service = std::env::var("DD_SERVICE").unwrap_or_else(|_| "rust-worker".to_string());
    let env = std::env::var("DD_ENV").unwrap_or_default();
    let version = std::env::var("DD_VERSION").unwrap_or_default();
    let stack = std::env::var("DD_STACK").unwrap_or_else(|_| "rust".to_string());
    let port: u16 = std::env::var("PORT")
        .ok()
        .and_then(|p| p.parse().ok())
        .unwrap_or(8080);

    init_tracing(&service, &env, &version, &stack);

    let state = Arc::new(AppState {
        chaos: Chaos::new(),
        service: service.clone(),
        env,
        version,
    });

    let app = Router::new()
        .route("/health", get(health))
        .route("/run", get(run))
        .layer(middleware::from_fn(trace_context_middleware))
        .with_state(state);

    let listener = tokio::net::TcpListener::bind(("0.0.0.0", port))
        .await
        .expect("failed to bind port");

    println!(
        "{}",
        json!({
            "service": service,
            "status": "ok",
            "message": format!("{} listening on {}", service, port),
        })
    );

    axum::serve(listener, app).await.expect("server error");
}
