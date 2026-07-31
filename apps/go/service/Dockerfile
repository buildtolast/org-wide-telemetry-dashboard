FROM golang:1.22 AS builder
WORKDIR /app
COPY go.mod .
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -o /out/go-service .

FROM debian:bookworm-slim
WORKDIR /app
COPY --from=builder /out/go-service .
ENV DD_VERSION=1.0.0
ENV DD_TRACE_PROPAGATION_STYLE_EXTRACT=tracecontext,datadog
ENV DD_TRACE_PROPAGATION_STYLE_INJECT=tracecontext
ENV DD_TRACE_SAMPLE_RATE=1
EXPOSE 8080
CMD ["./go-service"]
