#!/usr/bin/env bash
set -euo pipefail

current_user="$(id -un)"
effective_uid="$(id -u)"
hostname_val="$(uname -n)"
kernel_release="$(uname -r)"
iso_date="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

printf "=== Host System Information ===\n"
printf "User: %s (UID: %s)\n" "$current_user" "$effective_uid"
printf "Hostname: %s\n" "$hostname_val"
printf "Kernel Release: %s\n" "$kernel_release"
printf "Timestamp (ISO-8601): %s\n" "$iso_date"

printf "\n--- Disk Usage ---\n"
df -hP

printf "\n--- Memory Usage ---\n"
if command -v free >/dev/null 2>&1; then
  free -h
else
  awk '/MemTotal|MemFree|MemAvailable/ {print $1, $2, $3}' /proc/meminfo
fi

printf "\n--- Docker Daemon Status ---\n"
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
  printf "Docker daemon: RUNNING\n"
else
  printf "Docker daemon: NOT RUNNING OR UNAVAILABLE\n"
fi