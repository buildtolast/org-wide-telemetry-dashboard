FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
ENV DD_VERSION=1.0.0
ENV DD_LOGS_INJECTION=true
ENV DD_TRACE_PROPAGATION_STYLE_EXTRACT=tracecontext,datadog
ENV DD_TRACE_PROPAGATION_STYLE_INJECT=tracecontext
ENV DD_TRACE_SAMPLE_RATE=1
EXPOSE 8080
CMD ["ddtrace-run", "uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8080"]
