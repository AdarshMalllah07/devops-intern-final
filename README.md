# DevOps Intern Final Assessment (`devops-intern-final`)

End-to-end containerized NGINX web service with POSIX shell utilities, GitHub Actions CI/CD pipeline (ShellCheck, Hadolint, Docker build, `/healthz` integration test, GHCR publish), HashiCorp Nomad service deployment, and centralized log aggregation using Grafana Loki and Promtail.

## Repository Structure

~~~text
devops-intern-final/
├── .github/
│   └── workflows/
│       └── ci.yml                  # Lint, build, healthcheck test, and GHCR publish pipeline
├── app/
│   ├── Dockerfile                  # Non-root NGINX 1.27 Alpine image on port 8080
│   ├── index.html                  # Candidate status page with BUILD_SHA injection
│   └── nginx.conf                  # Non-root NGINX config with /healthz endpoint
├── docs/
│   └── screenshots/                # Verification screenshots (Loki Explore, CI runs)
├── monitoring/
│   ├── docker-compose.yaml         # Loki, Promtail, and Grafana local stack
│   ├── loki-config.yaml            # Loki v13 TSDB filesystem configuration
│   ├── loki_setup.md               # Step-by-step Loki/Promtail setup & LogQL guide
│   └── promtail-config.yaml        # Docker container log scraping & Nomad label relabeling
├── nomad/
│   └── nginx-app.nomad.hcl         # Nomad service job with health checks, restart & rollback
├── scripts/
│   ├── healthcheck.sh              # HTTP 200 readiness check script
│   └── sysinfo.sh                  # POSIX host diagnostics script
├── .gitignore
└── README.md
~~~

## Architecture & Pipeline Flow

~~~text
Git Push / PR ─▶ GitHub Actions (ShellCheck + Hadolint ─▶ Docker Build ─▶ /healthz Test ─▶ GHCR Publish)
                                                                                                │
Grafana (:3000) ◀─ LogQL ─ Loki (:3100) ◀─ Promtail (:9080) ◀─ Docker Logs ◀─ Nomad Job (:8080) ◀┘
~~~

## Quick Start & Local Verification

### 1. Run Host Diagnostics
~~~bash
./scripts/sysinfo.sh
~~~

### 2. Build and Run the Non-Root NGINX Container
~~~bash
BUILD_SHA=$(git rev-parse --short HEAD)
docker build --build-arg BUILD_SHA="$BUILD_SHA" -t devops-intern-final:local ./app
docker run -d --name web-test -p 8080:8080 devops-intern-final:local
~~~

### 3. Verify Endpoints & Healthcheck Script
~~~bash
./scripts/healthcheck.sh http://localhost:8080/healthz
curl -i http://localhost:8080/
~~~
* `/healthz` returns `HTTP/1.1 200 OK` with body `healthy`.
* `/` renders the HTML page displaying candidate details and the injected `BUILD_SHA`.

### 4. Deploy with HashiCorp Nomad
~~~bash
nomad job validate nomad/nginx-app.nomad.hcl
nomad job plan -var="image_tag=latest" nomad/nginx-app.nomad.hcl
nomad job run -var="image_tag=latest" nomad/nginx-app.nomad.hcl
nomad job status nginx-app
~~~

### 5. Start Grafana Loki & Promtail Monitoring
See [monitoring/loki_setup.md](monitoring/loki_setup.md) for complete setup, LogQL queries, and troubleshooting steps.
~~~bash
docker compose -f monitoring/docker-compose.yaml up -d
~~~

## Security & Operational Practices
* **Non-root Execution:** Container runs explicitly as `USER nginx` listening on unprivileged port `8080` with `/tmp` PID and temp directories.
* **Pinned Base Images:** Uses `nginx:1.27-alpine`, `grafana/loki:3.0.0`, `grafana/promtail:3.0.0`, and `grafana/grafana:11.2.0` (no floating `latest` base tags).
* **Safe Rollouts:** Nomad job defines HTTP `/healthz` checks, `auto_revert = true`, bounded `restart`, and exponential `reschedule` policies.