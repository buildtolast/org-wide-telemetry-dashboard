FROM maven:3.9-eclipse-temurin-21 AS builder
WORKDIR /build
COPY pom.xml .
COPY src ./src
RUN mvn -q -DskipTests package

FROM eclipse-temurin:21-jre
WORKDIR /app
ADD https://dtdg.co/latest-java-tracer /app/dd-java-agent.jar
COPY --from=builder /build/target/app.jar /app/app.jar

ENV DD_VERSION=1.1.0
ENV DD_LOGS_INJECTION=true
ENV DD_TRACE_PROPAGATION_STYLE_EXTRACT=tracecontext,datadog
ENV DD_TRACE_PROPAGATION_STYLE_INJECT=tracecontext
ENV DD_TRACE_SAMPLE_RATE=1

EXPOSE 8080
CMD ["java", "-javaagent:/app/dd-java-agent.jar", "-jar", "/app/app.jar"]
