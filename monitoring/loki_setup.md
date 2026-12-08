# Grafana Loki & Promtail Setup Guide

This guide covers launching the centralized logging stack (`Loki`, `Promtail`, and `Grafana`) and querying NGINX container logs via LogQL.

## 1. Prerequisites
* Docker Engine and Docker Compose v2+
* Running `nginx-app` container on port `8080`

## 2. Start the Monitoring Stack
~~~bash
docker compose -f monitoring/docker-compose.yaml up -d
docker compose -f monitoring/docker-compose.yaml ps
~~~

Verify service health:
~~~bash
curl -s http://localhost:3100/ready
curl -s http://localhost:9080/ready
~~~

## 3. Configure Loki in Grafana
1. Open Grafana at `http://localhost:3000` (credentials: `admin` / `admin`).
2. Navigate to **Connections → Data sources → Add data source → Loki**.
3. Set **URL** to `http://loki:3100` and click **Save & test**.

## 4. Generate Sample Traffic & Query Logs (LogQL)
Generate `200` and `404` HTTP logs from the NGINX container:
~~~bash
curl -i http://localhost:8080/
curl -i http://localhost:8080/missing-page
~~~

Open **Explore → Loki** in Grafana and run:
* **All NGINX logs:**
  ~~~logql
  {job="nginx-app"}
  ~~~
* **Filter HTTP 404 responses:**
  ~~~logql
  {job="nginx-app"} |= " 404 "
  ~~~
* **Filter HTTP 5xx errors:**
  ~~~logql
  {job="nginx-app"} |~ " 5[0-9]{2} "
  ~~~

## 5. Nomad Production Integration
`monitoring/promtail-config.yaml` automatically extracts `__meta_docker_container_label_com_hashicorp_nomad_alloc_id` into the `nomad_alloc_id` label, allowing per-allocation log filtering when scheduled by HashiCorp Nomad:
~~~logql
{job="nginx-app", nomad_alloc_id!=""}
~~~

## 6. Teardown
~~~bash
docker compose -f monitoring/docker-compose.yaml down -v
~~~