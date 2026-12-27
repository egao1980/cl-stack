# telemetry-protocol

**Issues:** [telemetry-protocol#4](https://github.com/egao1980/telemetry-protocol/issues/4) (random ids, fixed in 0.2.1) · [telemetry-protocol#5](https://github.com/egao1980/telemetry-protocol/issues/5) (Prometheus exposition) · [telemetry-protocol#8](https://github.com/egao1980/telemetry-protocol/issues/8) (scoped attributes, 0.5.0) · epic [#587](https://github.com/egao1980/cl-stack/issues/587)  
**Status:** **published**. `telemetry-protocol` OCI **0.9.0** has scoped attributes, W3C trace context, text redaction, traces, instruments, Prometheus text exposition and a thread-safe id fallback. `telemetry-backend-otlp` is at **0.4.0**.

`telemetry-protocol` provides traces, spans and metric instruments for libraries and applications. Libraries call `with-span` and `record` unconditionally, and the default backend does nothing. Logs stay in [log-protocol](logging.md). To correlate them, put `current-trace-id` and `current-span-id` into `log-protocol:with-context`.

Repo: [`egao1980/telemetry-protocol`](https://github.com/egao1980/telemetry-protocol) (package `telemetry-protocol`, nickname `stack-telemetry`). Exporter: [`telemetry-backend-otlp`](https://github.com/egao1980/telemetry-backend-otlp) (OTLP/HTTP JSON). Conventions: [API.md](../API.md). Ids: [secrets.md](secrets.md).

---

## Scoped attributes

```lisp
(stack-telemetry:with-telemetry-attributes
    ("tenant.id" tenant "session.id" session (:metrics "region") region)
  (serve-request))
```

Flat key and value pairs are evaluated once, left to right. Ordinary keys
apply to both spans and metrics. **Default ID routing:** `user.id`,
`session.id` and `gen_ai.conversation.id` stay on spans, so IDs do not
create a metric series each. **Tagged keys** select a destination
explicitly: `(:spans "request.id") request (:metrics "region") region` or
`(:both "tenant.id") tenant`. The tag changes the context key's
destination; attributes passed directly to a span or measurement are not
rerouted.

**Nested scopes** shadow: an inner binding replaces the outer value and
destination of the same key, and the last binding wins within a scope.
The macro returns the body's values and restores the outer scope on exit.
Explicit call attributes take priority, including when the attribute
limit is tight. Redaction and provider limits apply when recording; a
span captures the context when it starts.

**Propagation:** when dispatching work to a thread, capture and rebind
`*telemetry-attributes*` with the other telemetry specials; its value is
opaque. `ai-agent-protocol/telemetry` 0.2.1 (`ai-agent-protocol` 0.23.5)
does this for model and tool workers, so their spans and metrics see the
active scope.

## Prior art

| Ecosystem | Library | What we take |
|-----------|---------|--------------|
| OpenTelemetry | API + SDK | The span model, W3C ids, instrument kinds, GenAI semantic conventions (`gen_ai.*`) |
| Python | `prometheus_client` | Text 0.0.4 and OpenMetrics output (gold files), and the idea of a GC collector |
| Java | Micrometer | One registry, many export formats |
| Node.js | `prom-client` | The `register.metrics()` string, `collectDefaultMetrics` |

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
- Trace ids are 32 lowercase hex digits and span ids are 16. They are never all zero. They come from `secrets-protocol:token-hex` when `*secrets-backend*` is set, and otherwise from a random state seeded once per image (#4).

### Redaction, limits and clock (0.4.0)

Fixes from the 2026-12-17 review ([#19](https://github.com/egao1980/telemetry-protocol/issues/19), [#20](https://github.com/egao1980/telemetry-protocol/issues/20), [#21](https://github.com/egao1980/telemetry-protocol/issues/21)).

```lisp
;; provider initargs / accessors (OTel SDK defaults)
:attribute-count-limit         tracer-provider-attribute-count-limit          ; 128
:attribute-value-length-limit  tracer-provider-attribute-value-length-limit   ; NIL
:event-count-limit             tracer-provider-event-count-limit              ; 128
(make-aggregating-telemetry-backend &key series-limit)  backend-series-limit  ; *default-series-limit* 2000
```

- Every stored attribute (start, end, set, event, `record`) is redacted, truncated and count-limited the same way. The rules are redaction-protocol's ([redaction.md](redaction.md)). 0.9.0: values are searched too, in strings, lists and vectors; a `…tokens` key stays only with a number.
- Past the series limit, points go to one `otel_metric_overflow="true"` series per instrument.
- A histogram attribute `le` is exported as `exported_le`; empty label names are dropped.
- `telemetry-unix-nano` reads `datetime-protocol:now` once (sub-second on SBCL), so timestamps do not go back.

### Text redaction and exception messages (0.6.0)

[telemetry-protocol#28](https://github.com/egao1980/telemetry-protocol/issues/28).

```lisp
(defgeneric redact-text (policy text))   ; secrets inside a text: JSON members, key=value, Key: value lines
(defvar *record-exception-messages* t)   ; NIL: with-span stores the exception type only
```

- 0.7.0: a value may be on the next line, in a YAML block, a folded header, a PEM block or JSON inside JSON; the password in `scheme://user:password@host` goes too. When the end of a value is in doubt, more is redacted: `password=a,b` to the end of the line. 0.9.0: also `--password p1`, printed Lisp and XML (telemetry-protocol#33).
- 0.7.0: `record-span-exception` passes the message through `redact-text` with the policy in force.
- `redact-attributes` works on keys; `redact-text` is for a value that is itself a document, such as a prompt. It finds a secret by the key before it, not a bare one in running text.
- Bind `*record-exception-messages*` to NIL where an error text may repeat user input. LLM providers do this.
- `ai-agent-protocol/telemetry` 0.4.0 (`ai-agent-protocol` 0.30.0, [ai-agent-protocol#122](https://github.com/egao1980/ai-agent-protocol/issues/122)) records `exception.message` on `invoke_agent` and `execute_tool` only while `llm-protocol:*capture-llm-content*` is on, redacted and capped. This also covers spans that tools and backends open inside a run. `*capture-tool-content*` turns on tool arguments and results only.
- A span your program opens around an agent keeps the default and stores the message. Bind `*record-exception-messages*` to NIL around it.
- The model call itself: [llm.md, Telemetry](llm.md#telemetry).

### Trace context across processes (0.8.0, telemetry-protocol#9)

- `(extract-trace-context headers)` → a `trace-context` for `with-span :parent`, and the received baggage as second value. Malformed headers give NIL. An alist of environment variables (`TRACEPARENT`) works too.
- `(inject-trace-context &key span baggage)` → an alist with `traceparent` and `tracestate`. Nothing is sent unless a caller asks.
- **Baggage** can be private and receivers pass it on: only what the caller names in `:baggage` is sent, secret keys never. Received baggage is used for nothing.
- A backend that keeps no spans (`records-spans-p` NIL: noop, aggregating) sends the context it got, or nothing.
- Tests: the W3C trace-context suite at strict level 2, the examples of the baggage specification. Demo: `cl-stack-demos/harness/trace-propagation`.
- The HTTP client and server do it when told to: `:trace-context` (http-protocol 0.16.0) and `:trust-trace-context` (http-server-protocol 0.17.0), both off by default. Not there yet: MCP and cl-stack-code (mcp-protocol#45, cl-stack-code#127).

### Conditions

- `telemetry-error` (`message`). It is signalled for a `:parent` that is not a span, for an unknown instrument kind, and for an instrument re-registered with another kind. In that last case the `use-value` restart lets you supply the instrument.

---

## Prometheus exposition (#5)

### Gap

Metrics can leave only through OTLP. `prometheus_client`, Micrometer and `prom-client` all serve the Prometheus text format from a scrape endpoint.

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

- `invalid-metric-value` (a `telemetry-error` with slots `instrument` and `value`). It is signalled for a negative or non-real counter increment, and for a non-real gauge or histogram value. The restarts are `use-value` (record another value) and `continue` (drop the point).
- An unknown `format` signals `telemetry-error`.

### Locked decisions

| Decision | Choice |
|----------|--------|
| Where | In `telemetry-protocol` itself, which does formatting only. Serving over HTTP is the job of the app's handler (`prometheus-content-type` + `render-prometheus`). For middleware-protocol apps, `metrics-handler` in [middleware-metrics](https://github.com/egao1980/middleware-metrics) serves `/metrics` (middleware.md) |
| Aggregation | A new `aggregating-telemetry-backend`. The noop and recording backends stay as they are |
| Kinds | A counter becomes a `counter` (`_total`). An up-down-counter becomes a `gauge`. A gauge reports its last value. A histogram becomes cumulative `_bucket{le}` series with `+Inf`, plus `_count` and `_sum` |
| Names | Invalid characters (`.`, `-`, …) become `_`. The unit suffix is appended unless it is already present |
| Units | Prometheus words pass through. UCUM `s` `ms` `By` `1` become `seconds` `milliseconds` `bytes` `ratio`. `{…}` annotations are dropped. `# UNIT` appears only in OpenMetrics |
| Labels | Attribute keys are mapped like names. Values are printed as Python's `str()` prints them: floats of any format as `0.5`, `1e+20`, `nan`; integers as `200`; ratios as `1/2`; other values are `princ`-ed. `\\` `\"` `\n` are escaped. Label names are sorted, as in `prometheus_client` |
| Order | Families in registration order, then collectors in registration order. Series in first-record order |
| Numbers | As `prometheus_client` `floatToGoString` prints them: `5.0`, `1.2345678e+07`, `+Inf`, `-Inf`, `NaN` |
| HELP | The description, with `\\` and `\n` escaped. With no description there is no `# HELP` line |
| Histogram NaN | A NaN observation adds to `_sum` only: no bucket, no `_count`. This matches `prometheus_client` 0.26.0. Go's `client_golang` counts it in `+Inf`. Since telemetry-protocol 0.3.1 |
| Histogram buckets | The instrument's boundaries. When there are none, the OTel defaults (0 5 10 25 50 75 100 250 500 750 1000 2500 5000 7500 10000) |
| `_created` series | Not emitted |
| OpenMetrics | `# TYPE` uses the family name without `_total`. The output ends with `# EOF` |
| Content types | `text/plain; version=0.0.4; charset=utf-8` · `application/openmetrics-text; version=1.0.0; charset=utf-8` |
| GC collector | `#+sbcl` only, and opt-in through `register-collector`. Families: `sbcl_dynamic_space_usage_bytes` (gauge), `sbcl_dynamic_space_size_bytes` (gauge), `sbcl_consed_bytes` (counter), `sbcl_gc_run_time_seconds` (counter), `sbcl_threads` (gauge) |

### Out of scope

- HTTP endpoint, push gateway, remote write.
- Summaries / quantiles, exemplars, native histograms, timestamps on samples.
- Collectors for other implementations (CCL, ECL); process metrics (`process_cpu_seconds_total`, …).

### Parity plan

- Gold files from `prometheus_client` for the same instruments, in both formats. They are in `tests/gold/prometheus/` in the repo. The generator is `tests/gold/prometheus/generate.py` (`uv run --with prometheus-client`).
- `promtool check metrics` runs on the output when `promtool` is installed. This is optional and is not in CI.
- The GC collector test checks names and types only.
