#!/usr/bin/env bash
#
# Starts the stack and checks that the metrics and the logs reach Grafana.
#
#   GRAFANA_ADMIN_PASSWORD=... bash tests/stack.test.sh
#
# Written for the CI. On a machine, it uses the real stack and leaves it running:
# it only removes its own test container.

# Stop on any error, on any undefined variable, and on errors inside pipes.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

DASHBOARD=config/grafana/dashboards/docker-overview.json
SAMPLE=observability-test
SOURCES="http://localhost:${GRAFANA_PORT:-3000}/api/datasources/proxy/uid"

# Everything is asked through Grafana: the test also covers its data sources.
ask() {
  curl --fail --silent --get --user "admin:$GRAFANA_ADMIN_PASSWORD" "$@"
}

# Tries a check again until it succeeds, for 2 minutes at most.
wait_for() {
  local label="$1"
  shift
  for _ in $(seq 60); do
    if "$@" > /dev/null 2>&1; then
      echo "ok: $label"
      return
    fi
    sleep 2
  done
  echo "::error::$label"
  docker compose ps --all
  docker compose logs --tail 20
  exit 1
}

# Succeeds if the query returns at least one series.
has_metric() {
  ask "$SOURCES/prometheus/api/v1/query" --data-urlencode "query=$1" \
    | jq --exit-status '.data.result | length > 0'
}

# Prints the log lines returned by a query.
log_lines() {
  ask "$SOURCES/loki/loki/api/v1/query_range" --data-urlencode "query=$1" \
    --data-urlencode "limit=1000" | jq --raw-output '.data.result[].values[][1]'
}

has_log() {
  log_lines "$1" | grep --fixed-strings "$2"
}

# Prints the queries of the dashboard for one type of data source, with every
# container selected.
dashboard_queries() {
  # shellcheck disable=SC2016  # $container is a Grafana variable, not a shell one
  jq --raw-output --arg type "$1" \
    '.panels[] | select(.datasource.type == $type) | .targets[].expr | gsub("\\$container"; ".+")' \
    "$DASHBOARD"
}

docker compose up --detach

# A container that writes one error and one normal line.
docker rm --force "$SAMPLE" > /dev/null 2>&1 || true
trap 'docker rm --force "$SAMPLE" > /dev/null 2>&1 || true' EXIT
docker run --detach --name "$SAMPLE" busybox:1.37 sh -c \
  'echo "level=error msg=\"test failed\""; echo "level=info msg=\"no error here\""; sleep 600' > /dev/null

wait_for "Grafana answers" ask "http://localhost:${GRAFANA_PORT:-3000}/api/org"
wait_for "the dashboard is loaded" ask "http://localhost:${GRAFANA_PORT:-3000}/api/dashboards/uid/docker-overview"
wait_for "the memory of a container is known by its name" \
  has_metric "container_memory_working_set_bytes{name=\"$SAMPLE\"}"

while IFS= read -r query; do
  wait_for "dashboard: $query" has_metric "$query"
done < <(dashboard_queries prometheus)

wait_for "the logs of a container are collected" \
  has_log "{job=\"docker\", container=\"$SAMPLE\"}" "no error here"

errors="$(dashboard_queries loki | head -n 1)"
wait_for "the error is in Recent errors" has_log "$errors" "test failed"
if has_log "$errors" "no error here" > /dev/null; then
  echo "::error::Recent errors shows a line marked info"
  exit 1
fi
echo "ok: a line marked info is not in Recent errors"
