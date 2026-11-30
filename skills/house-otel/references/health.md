# Health, alerts and monitors

## Health endpoints

- **Map `/alive` and `/health` in every environment**, restricted by network, a
  host filter or a reverse proxy. Never only in development, and never public.
- **`/alive` checks the process only, and the container `HEALTHCHECK` points at
  it.** Restarting the app never fixes its database.
- **`/health` checks each dependency with its own timeout, caches the report for
  about 10 seconds, caps the request at about 5, and returns a JSON body naming
  each check.** A probe then cannot hammer the database.
- **`/health` or a `/version` endpoint reports the project's semver.**
- **A probe matches the body, not only the status** (a keyword or JSON query
  check). An SSO proxy or auth gateway can answer HTTP 200 with a login page
  while the backend is down.

## Alerts and dashboards

```text
Bad (example):  body LIKE '%Data sync failed for sync-worker%'
Good:           usecase.duration count where usecase.outcome = "Failure", or logrecord.event.id = 2313
```

- **Alerts and dashboards query metrics or structured fields, never message
  text.** Reword the log line and a text alert computes 0/0 and never fires
  again.
- **Every alert says what "no data" means**: fire on absence, or compute a rate
  that cannot go 0/0. Staleness rules without an absence clause silently select
  zero series.
- **Performance budgets come from users and become alerts.**
- **Commit alerts, dashboards and monitors with the service**
  (`deploy/observability/`), and route every monitor to an active notification
  channel. An unrouted monitor fails silently; verify routing in review and
  document routes in the deployment configuration.
- **Prove an alert by making it fire.**

## Scheduled jobs

- **A scheduled job proves it ran by pushing** a heartbeat to its push /
  dead-man's-switch monitor on success, so a missed run alerts by itself. A job
  that reports a last-success metric instead gets an alert that also fires when
  the series is absent.

## Reference stack examples (optional, non-normative)

The rules above are vendor-neutral OpenTelemetry/OTLP standards and do not
require any specific backend. As a non-normative example, a self-hosted stack
might pair an OpenTelemetry Collector exporting over OTLP/HTTP to a traces and
metrics backend (such as Jaeger/Tempo + Prometheus/Mimir, or SigNoz), a log
aggregator scraping structured stdout (such as Loki), and a push-capable uptime
monitor (such as Uptime Kuma or Healthchecks.io). Keep concrete collector
endpoints and notification routes in deployment config, not in service code or
universal standards.
