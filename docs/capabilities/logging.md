# log-protocol (P2)

**Issues:** [#102](https://github.com/egao1980/cl-stack/issues/102)  
**Status:** the brief is **locked**. It is a CLOS protocol with backends, and it has **text (log4j) and structured (JSON/SEXP via serdes)** output.

`log-protocol` gives applications one API for leveled logging, with **two first-class layouts**:

1. **Text**: pattern lines in the style of Log4j and Logback, for people, the REPL and classic ops.  
2. **Structured**: one event record encoded as **JSON** or **SEXP**, for machines and aggregators.

Libraries depend on the protocol only. Applications pick the logger backend and the layout or format. The design mirrors **SLF4J** with Logback layouts, and **structlog** processors.

Conventions: [API.md](../API.md). Serdes: [serdes.md](serdes.md). JSON values: [json-protocol.md](json-protocol.md).

---

## Prior art (shape targets)

| Ecosystem | Library | What we steal |
|-----------|---------|---------------|
| **Java** | Log4j2 / Logback | **PatternLayout** for text. The JSON layout / encoder for structured output |
| **Java** | SLF4J | A stable API. MDC becomes our `with-context` |
| **Python** | `logging` + formatters | The split between handlers and formatters |
| **Python** | structlog | Key-value fields and renderers (JSON) |
| **Go** | zap | Structured fields. Its performance is an aspiration and is not the bar for wave-1 |

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | A CLOS protocol, logger backends and a **layout** axis | The backend decides how and where (sinks). The layout decides text or structured |
| **Appenders / sinks / writers** | **Backend configuration only** | They are not protocol surface. The stream and file helpers are a convenience only |
| **Level** | A gate in the protocol (`*log-level*`, `level-enabled-p`, `set-level`) | It runs before filters, async and the backend |
| **Filters** | A chain in the protocol (`add-filter` / `remove-filter` / `*log-filters*`) | All filters must accept. The chain runs after the level check |
| **Async** | A mailbox in the protocol (`:async t` / `:mailbox`, `flush`, `shutdown-async`) | Decouples the call site from sink I/O. Uses a BT worker |
| **Text layout** | A Log4j-style **pattern** (the default for REPL and dev) | `%d %p %c — %m` plus optional key-values. Familiar to ops |
| **Structured layout** | Event record → **[`serdes-protocol`](serdes.md)** | One encoder path for JSON **and** SEXP. No private log JSON |
| **Structured formats** | `:json` (the default for structured) and `:sexp` | JSON for ELK and fluentd. SEXP for Lisp-native pipes and kinship with `cl-stack-http` |
| **Serdes dependency** | Depend on **`serdes-protocol`**. Load the **`json-protocol`** or sexp **implementors** | json-protocol *implements* serdes. It is not wrapped by a serdes-backend-json shim |
| **Default logger backend (A)** | **[log4cl](https://github.com/sharplispers/log4cl)** | Hierarchy, appenders, Slime. Text patterns are native. Structured output goes through the protocol's layout wrapper |
| **Alternate logger (B)** | **[vom](https://github.com/orthecreedence/vom)** | Tiny, and already imported |
| **Watchlist** | **cl-llog** | Structured-native, but young |
| **App call shape** | `(log:info "msg" :k v …)`, the same for both layouts | The layout is chosen at configure time, not per call |
| **Levels** | `:trace :debug :info :warn :error :fatal` | Mapped to the backend's levels |
| **Fields / context** | A plist after the message, and `with-context` | Merged into the event record / MDC |
| **Event record (structured)** | The normative keys below | Stable for aggregators |
| **Selection DX** | ASDF + `*log-backend*` + `log:configure :layout …` | |
| **Libs vs apps** | Libraries use the protocol only | |
| **Windows** | Pure Lisp. Text, JSON and SEXP are all required on `windows-latest` | |

### Event record (structured, normative)

The record is encoded through serdes: as an object or hash for JSON, and as a property list or alist for SEXP (the SEXP policy is in the serdes brief).

| Key | Type | Notes |
|-----|------|-------|
| `ts` | string (ISO-8601) or unix ms | UTC |
| `level` | string or keyword | `info` / `:info`. JSON uses a string |
| `logger` | string | category / package |
| `msg` | string | |
| `fields` | object | the merged context and call-site key-values (no clashes with reserved keys) |

Optional later: `thread`, `file`, `condition`. Wave-1 does not require them.

### Text pattern (wave-1 minimum)

The default pattern (log4j-ish):

```text
%d{yyyy-MM-dd'T'HH:mm:ss.SSSX} %p %c - %m%n
```

When the fields are non-empty, append ` %k` style or ` {k=v, …}`. The exact pattern token is TBD in the implementation. It must be readable on consoles. The full Log4j pattern language is **not** required: a subset is fine.

---

## Bakeoff scorecard (#102)

| Criterion | log4cl | vom | Verbose | cl-llog |
|-----------|--------|-----|---------|---------|
| Text / pattern (log4j-like) | **5** | **2** | **3** | **3** |
| Structured via serdes (stack) | **4**† | **4**† | **3** | **5** |
| Ecosystem / hierarchy / Slime | **5** | **3** | **3** | **2** |
| Dep weight | **3** | **5** | **2** | **4** |
| Already in stack | **1** | **5** | **1** | **1** |
| **Wave role** | **Default (A)** | **Alternate (B)** | reject | watchlist |

† The layout is implemented in `log-protocol`. The backend supplies the appenders and streams.

**Verdict:** log4cl is the default, for its text heritage. **Structured output always goes through serdes** (`:json` / `:sexp`).

---

## Repo layout

| Layer | System |
|-------|--------|
| Serdes interface | `serdes-protocol`, see [serdes.md](serdes.md) |
| JSON implementor | `json-protocol` (implements serdes `:json`) |
| SEXP implementor | `sexp-protocol` (implements serdes `:sexp`) |
| Log protocol | [`egao1980/log-protocol`](https://github.com/egao1980/log-protocol) (`stack-log`), with the in-tree `stream-log-backend` |
| Logger A | [`egao1980/log-backend-log4cl`](https://github.com/egao1980/log-backend-log4cl), a **separate repo** |
| Logger B | [`egao1980/log-backend-vom`](https://github.com/egao1980/log-backend-vom), a **separate repo** |

**Imports:** `log4cl`, and a `vom` pin. The application loads `json-protocol` or sexp to register the serdes formats.

---

## Protocol surface

The package nickname is `stack-log`.

```lisp
(defclass log-backend () ())
(defvar *log-backend* nil)
(defvar *log-context* nil)
(defvar *log-layout* :text)          ; :text | :structured
(defvar *log-serdes-format* :json)   ; when structured: :json | :sexp
(defvar *log-level* :info)
(defvar *log-filters* nil)           ; list of fn or (name . fn)
(defvar *log-async* nil)             ; nil | t | :mailbox

(defgeneric backend-log (backend level logger-name message &key fields layout format))

(defun level-enabled-p (level &optional (min *log-level*)))
(defun set-level (level))
(defun add-filter (fn &key name))
(defun remove-filter (name))
(defun clear-filters ())
(defvar *log-redactors* nil)         ; list of fn or (name . fn)
(defun add-redactor (fn &key name))  ; fn: (key value) -> value to log
(defun remove-redactor (name))
(defun redact-secrets (key value))   ; ready-made, by key name
(defun flush (&key timeout))
(defun shutdown-async ())

(defun log:trace / debug / info / warn / log-error / fatal …)
(defun log-record (level logger-name message fields))
(defmacro log:with-context ((&rest field-plist) &body body))

(defun log:configure (&key backend level layout format stream file pattern
                          async filters)
  "Emit path: level → filters → redactors → sync|async → backend-log.
   STREAM/FILE = convenience sinks only; appenders live on the backend.")
```

The emit path is locked: **`level-enabled-p` → `*log-filters*` → `*log-redactors*` → sync or async queue → `backend-log`**.  
For structured output, the record goes through `(serdes:encode record :format *log-serdes-format*)` and is then written as a line.

### Logger name (0.3.0)

A direct call to `info` and friends logs as the package it is compiled in, so a library keeps its own name in any application. The function objects (`(apply #'stack-log:info …)`) use `*package*` at run time. A caller that computes the level or the fields names the logger with `log-record`.

### Redaction (0.3.0)

A redactor gets `(key value)` and returns the value to log. It runs for every field, `*log-context*` included, and for the message (key `:message`). Filters see the original values, the async queue and the backends only the redacted ones. `redact-secrets` goes by whole words in the key: `password`, `secret`, `token`, `authorization`, `api-key` / `apikey`. It does not look inside nested values. None is installed by default, and an error in a redactor reaches the caller with nothing written.

### Conditions

Nothing is signalled on the hot path. `log-error` is only for misconfiguration: a missing backend or serdes format.

---

## Cookbook (with impl)

**Text (dev):**

```lisp
(asdf:load-system "log-backend-log4cl")
(stack-log:configure :level :info :layout :text)
(stack-log:info "boot" :version "0.1.0")
;; 2026-08-05T18:00:00.123Z INFO common-lisp-user - boot version=0.1.0
```

**Structured JSONL:**

```lisp
(asdf:load-system "json-backend-jzon")   ; json-protocol implements serdes :json
(asdf:load-system "log-backend-log4cl")
(stack-log:configure :level :info :layout :structured :format :json)
(stack-log:with-context (:request-id "abc")
  (stack-log:info "handled" :status 200))
;; {"ts":"…","level":"info","logger":"…","msg":"handled","fields":{"request-id":"abc","status":200}}
```

**Structured SEXP:**

```lisp
(asdf:load-system "sexp-protocol")       ; implements serdes :sexp
(stack-log:configure :layout :structured :format :sexp)
```

---

## Non-goals (this wave)

- OpenTelemetry export  
- Full Log4j pattern language compatibility  
- cl-llog as default  
- Binary log formats (protobuf)  

---

## Implementation tasks

- [x] Brief lock (logging): [#122](https://github.com/egao1980/cl-stack/issues/122)
- [x] **`serdes-protocol` + sexp** (minimal whole-value; Gray stubs): [#133](https://github.com/egao1980/cl-stack/issues/133) ([egao1980/serdes-protocol](https://github.com/egao1980/serdes-protocol) `0.1.0`; the json hard-wire is a follow-on)
- [x] Import log4cl (and pin vom): [#123](https://github.com/egao1980/cl-stack/issues/123) (PR [cl-stack-systems#15](https://github.com/egao1980/cl-stack-systems/pull/15))
- [x] `log-protocol` + log4cl with **text and structured** layouts: [#124](https://github.com/egao1980/cl-stack/issues/124) ([egao1980/log-protocol](https://github.com/egao1980/log-protocol) `0.1.0`)
- [x] vom backend and cookbook: [#125](https://github.com/egao1980/cl-stack/issues/125) · [cookbooks/logging.md](../cookbooks/logging.md)

**Order:** serdes → log imports → log-protocol. This still comes after CLI (#119–#121), unless serdes is pulled earlier for http sexp. The preference is **serdes just before logging**.
