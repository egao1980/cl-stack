# telemetry-protocol

**Issues:** [telemetry-protocol#4](https://github.com/egao1980/telemetry-protocol/issues/4) (random ids, fixed in 0.2.1) · [telemetry-protocol#5](https://github.com/egao1980/telemetry-protocol/issues/5) (Prometheus exposition) · epic [#587](https://github.com/egao1980/cl-stack/issues/587)  
**Status:** **published**: `telemetry-protocol` OCI **0.3.2** (traces, instruments, Prometheus text exposition, thread-safe id fallback) + `telemetry-backend-otlp` **0.4.0**.

Traces, spans and metric instruments for libraries and apps. Libs call `with-span` / `record` unconditionally; the default backend does nothing. Logs stay in [log-protocol](logging.md): correlate with `current-trace-id` / `current-span-id` in `log-protocol:with-context`.

Repo: [`egao1980/telemetry-protocol`](https://github.com/egao1980/telemetry-protocol) (package `telemetry-protocol`, nick `stack-telemetry`). Exporter: [`telemetry-backend-otlp`](https://github.com/egao1980/telemetry-backend-otlp) (OTLP/HTTP JSON). Conventions: [API.md](../API.md). Ids: [secrets.md](secrets.md).

---

## Prior art

| Ecosystem | Library | What we take |
|-----------|---------|--------------|
| OpenTelemetry | API + SDK | span model, W3C ids, instrument kinds, GenAI semconv (`gen_ai.*`) |
| Python | `prometheus_client` | text 0.0.4 + OpenMetrics output (gold files), GC collector idea |
| Java | Micrometer | one registry, many export formats |
| Node.js | `prom-client` | `register.metrics()` string, `collectDefaultMetrics` |

---

## Shipped surface (0.2.x)

```lisp
;; backends
(defclass telemetry-backend (tracer-provider) ())
noop-telemetry-backend · recording-telemetry-backend   ; in tree
(defvar *telemetry-backend*)  (defvar *tracer-provider*)
(use-noop-telemetry) (use-recording-telemetry)

;; spans
(defgeneric start-span (backend name &key parent attributes kind))  ; kind :internal :client :server
(defgeneric end-span (backend span &key status attributes))          ; status :ok :error :unset
(defgeneric add-span-event (backend span name &key attributes))
(defgeneric set-span-attribute (backend span key value))
(defgeneric record-span-exception (backend span condition &key))
(defmacro with-span ((name &key attributes kind parent backend) &body body))
(current-span) (current-trace-id) (current-span-id)
(instrument-gen-ai-span span &key operation-name request-model … backend)

;; instruments (no aggregation in the core backends)
(defgeneric get-instrument (provider name kind &key unit description boundaries))
;; kind :counter :up-down-counter :gauge :histogram
(defgeneric record (instrument value &key attributes))
(defgeneric record-instrument (backend instrument value &key attributes))  ; backend hook
(defgeneric record-metric (backend name value &key attributes unit))       ; counter shortcut
(defgeneric flush-telemetry (backend &key))

;; redaction
(defgeneric redact-attributes (policy attributes))   ; *redaction-policy*, make-default-redaction-policy
```

- Spans carry `start-unix-ns` / `end-unix-ns` for exporters.
- Trace / span ids: 32 / 16 lowercase hex, never all zero. From `secrets-protocol:token-hex` when `*secrets-backend*` is set, else a random state seeded once per image (#4).

### Conditions

- `telemetry-error` (`message`). Signalled for a non-span `:parent`, an unknown instrument kind, and an instrument re-registered with another kind (`use-value` restart: supply the instrument).

---

## Prometheus exposition (#5)

### Gap

Metrics leave only through OTLP. `prometheus_client`, Micrometer and `prom-client` all serve the Prometheus text format from a scrape endpoint.

### API (contract)

```lisp
(defclass aggregating-telemetry-backend (telemetry-backend) ())
(make-aggregating-telemetry-backend)  (use-aggregating-telemetry)

(defclass metric-family ()  ; name type help unit samples
  …)
(make-metric-family &key name type help unit samples)   ; type :counter :gauge :histogram
(make-metric-sample &key name labels value)             ; labels: alist of (name . value) strings
metric-family-name / -type / -help / -unit / -samples
metric-sample-name / -labels / -value

(defgeneric collect-metrics (collector))       ; → list of METRIC-FAMILY
(defgeneric register-collector (backend collector))
(defgeneric unregister-collector (backend collector))
(backend-collectors backend)

(defgeneric render-prometheus (source &key format stream))
;; SOURCE: a backend (its instruments, then its collectors) or a list of families
;; FORMAT :prometheus (text 0.0.4, default) | :openmetrics (1.0.0)
;; STREAM NIL → string
(prometheus-content-type format)
(prometheus-name name &key unit kind)          ; instrument name → exposition name

#+sbcl (defclass sbcl-gc-collector () ())  (make-sbcl-gc-collector)
```

### Conditions and restarts

- `invalid-metric-value` (`telemetry-error`; slots `instrument`, `value`): a negative or non-real counter increment, a non-real gauge or histogram value. Restarts: `use-value` (record another value), `continue` (drop the point).
- Unknown `format` → `telemetry-error`.

### Locked decisions

| Decision | Choice |
|----------|--------|
| Where | in `telemetry-protocol` itself: formatting only. HTTP serving is the app's handler (`prometheus-content-type` + `render-prometheus`); for middleware-protocol apps, `metrics-handler` in [middleware-metrics](https://github.com/egao1980/middleware-metrics) serves `/metrics` (middleware.md) |
| Aggregation | new `aggregating-telemetry-backend`; noop / recording stay as they are |
| Kinds | counter → `counter` (`_total`); up-down-counter → `gauge`; gauge → last value; histogram → cumulative `_bucket{le}` + `+Inf`, `_count`, `_sum` |
| Names | invalid characters (`.`, `-`, …) → `_`; unit suffix appended unless already present |
| Units | Prometheus words pass through; UCUM `s` `ms` `By` `1` → `seconds` `milliseconds` `bytes` `ratio`; `{…}` annotations dropped. `# UNIT` only in OpenMetrics |
| Labels | attribute keys mapped like names; values as Python `str()` (floats of any format `0.5`, `1e+20`, `nan`; integers `200`; ratios `1/2`; other values `princ`-ed); escaped `\\` `\"` `\n`; label names sorted (as `prometheus_client`) |
| Order | families in registration order, then collectors in registration order; series in first-record order |
| Numbers | `prometheus_client` `floatToGoString`: `5.0`, `1.2345678e+07`, `+Inf`, `-Inf`, `NaN` |
| HELP | description, `\\` and `\n` escaped; no description → no `# HELP` line |
| Histogram NaN | a NaN observation adds to `_sum` only: no bucket, no `_count` (as `prometheus_client` 0.26.0; Go `client_golang` counts it in `+Inf`). telemetry-protocol 0.3.1 |
| Histogram buckets | instrument boundaries; none → OTel defaults (0 5 10 25 50 75 100 250 500 750 1000 2500 5000 7500 10000) |
| `_created` series | not emitted |
| OpenMetrics | `# TYPE` uses the family name without `_total`; ends with `# EOF` |
| Content types | `text/plain; version=0.0.4; charset=utf-8` · `application/openmetrics-text; version=1.0.0; charset=utf-8` |
| GC collector | `#+sbcl`, opt-in via `register-collector`. Families: `sbcl_dynamic_space_usage_bytes` (gauge), `sbcl_dynamic_space_size_bytes` (gauge), `sbcl_consed_bytes` (counter), `sbcl_gc_run_time_seconds` (counter), `sbcl_threads` (gauge) |

### Out of scope

- HTTP endpoint, push gateway, remote write.
- Summaries / quantiles, exemplars, native histograms, timestamps on samples.
- Collectors for other implementations (CCL, ECL); process metrics (`process_cpu_seconds_total`, …).

### Parity plan

- Gold files from `prometheus_client` for the same instruments, both formats: `tests/gold/prometheus/` in the repo, generator `tests/gold/prometheus/generate.py` (`uv run --with prometheus-client`).
- `promtool check metrics` on the output when `promtool` is installed (optional; not in CI).
- GC collector test checks names and types only.
