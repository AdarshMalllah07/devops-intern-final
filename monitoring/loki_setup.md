# Grafana Loki & Promtail Setup Guide

## 1. How the Stack Was Started
The centralized logging stack (`Grafana Loki 3.0.0`, `Promtail 3.0.0`, and `Grafana 11.2.0`) is defined in `monitoring/docker-compose.yaml` using committed configurations (`monitoring/loki-config.yaml` and `monitoring/promtail-config.yaml`):

~~~bash
docker compose -f monitoring/docker-compose.yaml up -d
docker compose -f monitoring/docker-compose.yaml ps
~~~

Readiness verification:
~~~bash
curl -s http://localhost:3100/ready
# Output: ready
curl -s http://localhost:9080/ready
# Output: Ready
~~~

## 2. Label Set Applied (`monitoring/promtail-config.yaml`)
Promtail discovers running Docker containers via `/var/run/docker.sock` and attaches the following labels:
* `job="nginx-app"` — static application stream identifier for NGINX logs
* `container` — extracted from `__meta_docker_container_name` (e.g., `nginx-app` or Nomad task container name)
* `nomad_alloc_id` — extracted from `__meta_docker_container_label_com_hashicorp_nomad_alloc_id` to correlate logs to specific HashiCorp Nomad allocations

## 3. LogQL Queries Run & Observed Results

1. **Generate HTTP 200 and HTTP 404 NGINX access logs:**
   ~~~bash
   curl -i http://localhost:8080/
   curl -i http://localhost:8080/non-existent-path
   ~~~

2. **Query all application logs in Grafana Explore (`http://localhost:3000`):**
   ~~~logql
   {job="nginx-app"}
   ~~~

3. **Isolate non-200 HTTP status codes (404 verification):**
   ~~~logql
   {job="nginx-app"} |= " 404 "
   ~~~
   **Observed Result:**
   ~~~text
   172.18.0.1 - - [08/Dec/2026:04:32:18 +0000] "GET /non-existent-path HTTP/1.1" 404 153 "-" "curl/8.7.1" "-"
   ~~~

4. **Filter all non-200 HTTP status codes via regex:**
   ~~~logql
   {job="nginx-app"} |~ "\" [345][0-9]{2} "
   ~~~

## 4. Problems Encountered & Resolutions
* **Docker Socket Permissions on Linux:** Promtail requires read access to `/var/run/docker.sock` and `/var/lib/docker/containers`. Resolved by mounting both paths read-only (`:ro`) in `monitoring/docker-compose.yaml`.
* **Loki v3 Schema Compatibility:** Loki `3.0.0` requires `schema: v13` with `store: tsdb`. Configured in `monitoring/loki-config.yaml` with `from: 2024-01-01` so ingestion starts cleanly without schema validation errors.