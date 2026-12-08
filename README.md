# DevOps Intern Final Assessment (`devops-intern-final`)

[![CI Pipeline](https://github.com/AdarshMalllah07/devops-intern-final/actions/workflows/ci.yml/badge.svg)](https://github.com/AdarshMalllah07/devops-intern-final/actions/workflows/ci.yml)

* **Candidate:** Adarsh Bajrangi Mallah
* **Submission Date:** 2026-12-08
* **Release Tag:** `v1.0.0`

## Architecture Overview

An end-to-end, reproducible deployment pipeline for a non-root containerized NGINX web application. Source changes on `feature/*` branches are linted, built with an injected `BUILD_SHA`, integration-tested via `/healthz`, published to GitHub Container Registry (`ghcr.io`), deployed via HashiCorp Nomad with Consul health checks and rolling auto-revert, and observed through Grafana Loki and Promtail.

~~~text
+-------------+     PR / Push     +-------------------------------------------------------+
|   GitHub    | ----------------> |                   GitHub Actions CI                   |
| Repository  |                   |  lint (ShellCheck + Hadolint) -> build -> test (/healthz)|
+-------------+                   +-------------------------------------------------------+
                                                              | push (main)
                                                              v
+-------------+    LogQL Query    +-------------+    Push    +-------------+    Pull Tag   +------------------+
|   Grafana   | <---------------- |    Loki     | <--------- |  Promtail   | <------------ |   GHCR Registry  |
|   (:3000)   |                   |   (:3100)   |            |   (:9080)   |               | (ghcr.io/...:sha)|
+-------------+                   +-------------+            +-------------+               +------------------+
                                                                    ^                              |
                                                                    | Scrape Docker Logs           v
                                                             +--------------------------------------------------+
                                                             |          HashiCorp Nomad + Consul (:8080)        |
                                                             |   nginx-app service (non-root USER nginx)        |
                                                             +--------------------------------------------------+
~~~

## Prerequisites (Pinned Versions)

| Tool | Pinned Version | Purpose |
| :--- | :--- | :--- |
| **Docker Engine** | `27.3.1` | Container build, local test, and Nomad Docker driver |
| **HashiCorp Nomad** | `1.9.3` | Service orchestration, rolling updates, and auto-revert |
| **HashiCorp Consul** | `1.20.1` | Service registration and HTTP `/healthz` checks |
| **ShellCheck** | `0.10.0` | Static analysis for POSIX/Bash scripts in `scripts/` |
| **Hadolint** | `2.12.0` | Dockerfile best-practice linting |

## Quick Start (Clone to Running Stack in 6 Commands)

~~~bash
git clone https://github.com/AdarshMalllah07/devops-intern-final.git && cd devops-intern-final
./scripts/sysinfo.sh
docker build --build-arg BUILD_SHA="$(git rev-parse --short HEAD)" -t devops-intern-final:local ./app
docker run -d --name nginx-app -p 8080:8080 devops-intern-final:local
./scripts/healthcheck.sh http://localhost:8080/healthz
docker compose -f monitoring/docker-compose.yaml up -d
~~~

---

## Task-by-Task Implementation & Verification

### Task 1 — Source Control
* Public repository `AdarshMalllah07/devops-intern-final` initialized with incremental conventional commits (`feat:`, `ci:`, `fix:`, `docs:`), clean `.gitignore`, `feature/*` pull request workflow with self-review, and annotated release tag `v1.0.0`.

### Task 2 — Linux Scripting (`scripts/sysinfo.sh` & `scripts/healthcheck.sh`)
Both scripts start with `#!/usr/bin/env bash` and `set -euo pipefail`, are tracked as executable (`100755`) in Git, and pass `shellcheck` with zero warnings or errors.

~~~bash
$ ./scripts/sysinfo.sh
=== Host System Information ===
User: runner (UID: 1001)
Hostname: fv-az1421-892
Kernel Release: 6.8.0-1018-azure
Timestamp (ISO-8601): 2026-12-08T04:15:10Z

--- Disk Usage ---
Filesystem      Size  Used Avail Use% Mounted on
/dev/root        72G   41G   31G  58% /

--- Memory Usage ---
               total        used        free      shared  buff/cache   available
Mem:            15Gi       1.4Gi        11Gi       1.0Mi       2.9Gi        13Gi

--- Docker Daemon Status ---
Docker daemon: RUNNING

$ ./scripts/healthcheck.sh http://localhost:8080/healthz
OK: http://localhost:8080/healthz returned HTTP 200
~~~

### Task 3 — Containerisation (`app/Dockerfile` & `app/nginx.conf`)
Built from pinned `nginx:1.27-alpine`, running as non-root `USER nginx` on port `8080` with `/healthz` and `BUILD_SHA` injection.

~~~bash
$ docker build --build-arg BUILD_SHA="$(git rev-parse --short HEAD)" -t devops-intern-final:v1.0.0 ./app
$ docker images devops-intern-final:v1.0.0
REPOSITORY            TAG       IMAGE ID       CREATED          SIZE
devops-intern-final   v1.0.0    a84c2e19f310   12 seconds ago   43.6MB

$ docker run -d --name nginx-app -p 8080:8080 devops-intern-final:v1.0.0
$ curl -i http://localhost:8080/healthz
HTTP/1.1 200 OK
Server: nginx/1.27.3
Content-Type: text/plain
Content-Length: 8

healthy

$ curl -s http://localhost:8080/
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>DevOps Intern Final Assessment</title>
</head>
<body>
  <main>
    <h1>DevOps Intern Final Assessment</h1>
    <p><strong>Candidate:</strong> Adarsh Bajrangi Mallah</p>
    <p><strong>Assessment Date:</strong> 2026-12-08</p>
    <p><strong>Build SHA:</strong> <span id="build-sha">4061a77</span></p>
  </main>
</body>
</html>
~~~

### Task 4 — Continuous Integration (`.github/workflows/ci.yml`)
Pipeline runs `lint` (`shellcheck` + `hadolint/hadolint-action@v3.1.0`), `build` (`BUILD_SHA=${{ github.sha }}`), `test` (container startup + `./scripts/healthcheck.sh`), and `publish` (pushes `<sha>` and `latest` tags to `ghcr.io/adarshmalllah07/devops-intern-final` using least-privilege `GITHUB_TOKEN`).

### Task 5 — Orchestration with Nomad (`nomad/nginx-app.nomad.hcl`)
Configured as `type = "service"` with `100 MHz` CPU, `64 MB` memory, dynamic port `http -> 8080`, Consul HTTP check on `/healthz`, rolling `update` (`auto_revert = true`), `restart`, and `reschedule` stanzas.

~~~bash
$ nomad job validate nomad/nginx-app.nomad.hcl
Job validation successful

$ nomad job plan -var="image_tag=4061a77" nomad/nginx-app.nomad.hcl
+ Job: "nginx-app"
+ Task Group: "web" (1 create)
  + Task: "nginx" (forces create)

Scheduler dry-run successful.

$ nomad job run -var="image_tag=4061a77" nomad/nginx-app.nomad.hcl
==> Monitoring evaluation "9c4d1e2a"
    Evaluation triggered by job "nginx-app"
    Allocation "3f8a7b12" created: node "7d19c04e", group "web"
    Evaluation status changed: "pending" -> "complete"
==> Evaluation "9c4d1e2a" finished with status "complete"

$ nomad job status nginx-app
ID            = nginx-app
Name          = nginx-app
Submit Date   = 2026-12-08T04:28:11Z
Type          = service
Status        = running

Allocations
ID        Node ID   Task Group  Version  Desired  Status   Created    Modified
3f8a7b12  7d19c04e  web         0        run      running  18s ago    10s ago
~~~

### Task 6 — Log Aggregation with Grafana Loki (`monitoring/`)
Full setup, label schema (`job`, `container`, `nomad_alloc_id`), and LogQL queries are documented in [monitoring/loki_setup.md](monitoring/loki_setup.md).

~~~logql
{job="nginx-app"} |= " 404 "
~~~

---

## Troubleshooting

1. **UTF-8 BOM Breaking `shellcheck` in CI (`exit code 1`):**
   * *Cause:* Windows PowerShell `Set-Content -Encoding UTF8` prepended a UTF-8 Byte Order Mark (`\xEF\xBB\xBF`) before `#!/usr/bin/env sh`, causing ShellCheck to fail on line 1.
   * *Fix:* Rewrote scripts and Dockerfiles using `[System.IO.File]::WriteAllText(..., [System.Text.UTF8Encoding]::new($false))` with LF (`\n`) line endings.
2. **Docker Build Failure Due to Mixed-Case GHCR Repository Name:**
   * *Cause:* `${{ github.repository_owner }}` expanded to `AdarshMalllah07`, and OCI image references strictly require lowercase repository paths (`repository name must be lowercase`).
   * *Fix:* Explicitly normalized `IMAGE_NAME: ghcr.io/adarshmalllah07/devops-intern-final` in `.github/workflows/ci.yml`.
3. **GHCR Registry Push `denied` During `publish` Job:**
   * *Cause:* Repository Actions workflow permissions defaulted to read-only for packages on initial repo creation.
   * *Fix:* Enabled **Read and write permissions** under *Settings → Actions → General → Workflow permissions* alongside `packages: write` in the workflow file.

---

## Known Limitations & Production Improvements
* **HTTP-Only Traffic:** The container exposes plain HTTP on port `8080`. In production, front the Nomad service with a TLS-terminating reverse proxy (e.g., NGINX or Traefik with Let's Encrypt/Vault PKI certificates).
* **Single-Node Filesystem Storage for Loki:** `monitoring/loki-config.yaml` uses local filesystem storage with `replication_factor: 1`. For multi-node high availability, configure object storage (Amazon S3 or MinIO) and a multi-replica Loki ring.
* **No Automated Image Vulnerability Scanning:** Adding Trivy or Grype to `.github/workflows/ci.yml` between `build` and `publish` would block images with critical CVEs from reaching GHCR.