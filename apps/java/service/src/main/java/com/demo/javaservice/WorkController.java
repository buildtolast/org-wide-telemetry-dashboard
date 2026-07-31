package com.demo.javaservice;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * java-service is a fan-out target: it receives calls from node-service and
 * does not call further downstream (see CONTEXT.md - Service app).
 */
@RestController
public class WorkController {

    private static final Logger log = LoggerFactory.getLogger(WorkController.class);
    private static final String SERVICE = envOr("DD_SERVICE", "java-service");

    private final Chaos chaos;

    public WorkController(Chaos chaos) {
        this.chaos = chaos;
    }

    private static String envOr(String key, String fallback) {
        String v = System.getenv(key);
        return (v == null || v.isBlank()) ? fallback : v;
    }

    @GetMapping("/health")
    public Map<String, Object> health() {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("status", "ok");
        body.put("service", SERVICE);
        return body;
    }

    @GetMapping("/work")
    public ResponseEntity<Map<String, Object>> work(
            @RequestHeader(value = "traceparent", required = false) String traceparent,
            @RequestHeader(value = "tracestate", required = false) String tracestate
    ) throws InterruptedException {
        Chaos.Result result = chaos.simulate();

        if (result.shouldFail()) {
            logRequest("error", "work failed", result);
            Map<String, Object> body = new LinkedHashMap<>();
            body.put("status", "error");
            body.put("latencyMs", result.latencyMs());
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body(body);
        }

        logRequest("ok", "work completed", result);
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("status", "ok");
        body.put("latencyMs", result.latencyMs());
        return ResponseEntity.ok(body);
    }

    private void logRequest(String status, String message, Chaos.Result result) {
        Map<String, Object> entry = new LinkedHashMap<>();
        entry.put("service", SERVICE);
        entry.put("env", System.getenv("DD_ENV"));
        entry.put("version", System.getenv("DD_VERSION"));
        entry.put("status", status);
        entry.put("message", message);
        entry.put("latency_ms", result.latencyMs());
        entry.put("burst", result.burst());

        MDC.put("json_message", toJson(entry));
        try {
            if ("error".equals(status)) {
                log.error("{}", message);
            } else {
                log.info("{}", message);
            }
        } finally {
            MDC.remove("json_message");
        }
    }

    private static String toJson(Map<String, Object> map) {
        List<String> pairs = new ArrayList<>();
        for (Map.Entry<String, Object> e : map.entrySet()) {
            pairs.add("\"" + e.getKey() + "\":" + jsonValue(e.getValue()));
        }
        return "{" + String.join(",", pairs) + "}";
    }

    private static String jsonValue(Object v) {
        if (v == null) return "null";
        if (v instanceof Number || v instanceof Boolean) return v.toString();
        return "\"" + v.toString().replace("\"", "\\\"") + "\"";
    }
}
