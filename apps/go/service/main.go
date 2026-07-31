package main

import (
	"encoding/json"
	"log"
	"net/http"
	"os"

	httptrace "gopkg.in/DataDog/dd-trace-go.v1/contrib/net/http"
	"gopkg.in/DataDog/dd-trace-go.v1/ddtrace/tracer"
)

var (
	service = envOr("DD_SERVICE", "go-service")
	port    = envOr("PORT", "8080")
)

func envOr(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

func logJSON(r *http.Request, status, message string, extra map[string]interface{}) {
	fields := map[string]interface{}{
		"service": service,
		"env":     os.Getenv("DD_ENV"),
		"version": os.Getenv("DD_VERSION"),
		"status":  status,
		"message": message,
	}
	if span, ok := tracer.SpanFromContext(r.Context()); ok {
		fields["trace_id"] = span.Context().TraceID()
		fields["span_id"] = span.Context().SpanID()
	}
	for k, v := range extra {
		fields[k] = v
	}
	line, err := json.Marshal(fields)
	if err != nil {
		log.Printf("failed to marshal log fields: %v", err)
		return
	}
	log.Println(string(line))
}

func healthHandler(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]string{
		"status":  "ok",
		"service": service,
	})
}

func workHandler(chaos *Chaos) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		shouldFail, latencyMs, burst := chaos.Simulate()

		if shouldFail {
			logJSON(r, "error", "work failed", map[string]interface{}{
				"latency_ms": latencyMs,
				"burst":      burst,
			})
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]interface{}{
				"status":     "error",
				"latencyMs":  latencyMs,
			})
			return
		}

		logJSON(r, "ok", "work completed", map[string]interface{}{
			"latency_ms": latencyMs,
			"burst":      burst,
		})
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]interface{}{
			"status":    "ok",
			"latencyMs": latencyMs,
		})
	}
}

func main() {
	err := tracer.Start(
		tracer.WithService(service),
		tracer.WithLogStartup(false),
	)
	if err != nil {
		log.Fatalf("failed to start tracer: %v", err)
	}
	defer tracer.Stop()

	chaos := NewChaos()
	mux := http.NewServeMux()

	mux.Handle("/health", httptrace.WrapHandler(http.HandlerFunc(healthHandler), service, "GET /health"))
	mux.Handle("/work", httptrace.WrapHandler(workHandler(chaos), service, "GET /work"))

	logJSON(&http.Request{}, "ok", service+" listening on "+port, nil)
	if err := http.ListenAndServe(":"+port, mux); err != nil {
		log.Fatalf("server failed: %v", err)
	}
}
