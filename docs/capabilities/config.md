# Config facade (env + TOML)

**Issues:** [#92](https://github.com/egao1980/cl-stack/issues/92) · [#98](https://github.com/egao1980/cl-stack/issues/98) · [#99](https://github.com/egao1980/cl-stack/issues/99)  
**Status:** **published**. [`egao1980/cl-stack-config`](https://github.com/egao1980/cl-stack-config) OCI **0.3.1** and tomlet are on GHCR. The cookbook is [config.md](../cookbooks/config.md). 0.3.0 added `.env` files and typed settings (see [.env and typed settings](#env-and-typed-settings-030)). 0.3.1 reads INI the way Python's `configparser` does.

`cl-stack-config` gives an application one way to read its configuration: a structured file, an overlay from the environment, and explicit overrides on top. It saves every project from growing its own pile of envy setups and ad-hoc `uiop:getenv` calls.

Conventions: [API.md](../API.md). Gap row: [STDLIB-GAP.md](../STDLIB-GAP.md) (Config → facade).

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **System name** | **`cl-stack-config`** (nick `stack-config`) | Matches the naming of the `cl-stack-http` and pathlib facades |
| **File format (default)** | **TOML**. INI is available through `:format :ini` or `:auto` | Easy for people to read in service config. It maps cleanly to hash-tables and vectors, the same shape as `json-protocol` |
| **Parser pin** | **[tomlet](https://github.com/fukamachi/tomlet)** | Complies with TOML **v1.0.0** (official suite), MIT, **pure Lisp** (its only dependency is `cl-ppcre`), so it needs no native overlay |
| **Not default** | **YAML** (`cl-yaml` / libyaml) | Needs **libyaml** through CFFI plus overlays. YAML 1.1 has footguns. It is heavier than config needs |
| **Also considered** | **cl-toml** (cxxxr) | On QL. Older and esrap-based. Its compliance story is weaker than tomlet's |
| **Env library** | **Owned by the facade** (a thin layer over `uiop:getenv`). Not envy | envy gives named config *profiles* in Lisp source. We want a **file plus an env overlay**, not `defconfig` tables |
| **Value tree** | A hash-table (`equal`) and vectors. TOML tables become nested hash-tables | Lines up with `json-protocol` and tomlet's JSON-compatible output |
| **Key path** | Dot-separated strings (`"database.host"`) or a list `("database" "host")` | The cookbook teaches dots. The list form is for programs |
| **Precedence** | **file < .env < env < explicit** | Explicit means `with-config`, `config-set` or load keywords. The `.env` layer came in 0.3.0 |
| **Env naming** | A prefix plus `__` for nesting: `APP_DATABASE__HOST` → `database.host` | The double underscore separates tables (12-factor-ish). The prefix is configurable (the default comes from `load`) |
| **Types** | Typed getters coerce strings from env. File values keep their TOML types | `get-integer`, `get-boolean`, `get-string`, `get-list` |
| **Missing keys** | Signal `config-missing-error`, **or** return the default when `:default` is supplied | A required key never silently comes back as `nil` |
| **Reload** | Explicit `load` / `reload`. No file watch in wave-2 | Keeps the MVP small |
| **Secrets** | Out of scope (see crypto/secrets P2) | Env may carry secrets. There is no vault |

To select it, load `cl-stack-config` with ASDF. It depends on tomlet. There is no `config-protocol`: INI is a parser inside the facade (`parse-ini`), and TOML stays the default. As an escape hatch, applications may still parse YAML themselves. That path is not curated.

---

## Bakeoff scorecard (#98)

Scores run from **1** (poor) to **5** (excellent) against cl-stack needs.

| Criterion | TOML + tomlet | YAML + cl-yaml | envy alone |
|-----------|---------------|----------------|------------|
| File readability (ops / services) | **5** | **4** | **1** (no file) |
| Spec compliance / test suite | **5** (tomlet 734/734) | **3** | n/a |
| Pure Lisp / no native overlay | **5** | **1** (libyaml) | **5** |
| Env overlay story | **4** (facade) | **4** (facade) | **3** (profiles only) |
| Aligns with json-protocol values | **5** | **3** | **2** |
| Windows / consumer install cost | **5** | **2** | **5** |
| Already in stack | **2** | **1** | **1** |
| **Wave-2 role** | **Default** | reject as pin | reject as primary |

**Verdict:** the default is **TOML via tomlet**. Do **not** pin YAML. envy does not replace file plus env.

---

## Repo layout (locked)

| Layer | Repo |
|-------|------|
| Facade | `egao1980/cl-stack-config` |
| Parser pin | tomlet, imported through `cl-stack-systems` and published to GHCR |

There is no separate `config-protocol` unless a second format becomes first-class later.

---

## Protocol surface

The package nickname is `stack-config`.

### Load / bind

```lisp
;; Load TOML file into a config object (hash-table tree + metadata).
(config:load #p"config.toml"
             :prefix "APP"          ; env prefix; NIL = no env overlay
             :env t                 ; apply getenv overlay
             :overrides '(("debug" . t)))  ; explicit; highest precedence

(defvar *config*)                   ; optional dynamic default
(config:with-config (cfg) …)        ; bind *config*
```

### Access

```lisp
(config:get cfg "database.host")              ; → string / error
(config:get cfg "database.host" :default "localhost")
(config:get cfg '("database" "host"))

(config:get-string cfg "database.host")
(config:get-integer cfg "database.port")
(config:get-boolean cfg "database.enabled")
(config:get-list cfg "features")              ; vector → list optional

(config:section cfg "database")               ; sub-table as config or hash-table
```

### Env overlay rules

Given `:prefix "APP"`:

| Env | Maps to |
|-----|---------|
| `APP_DEBUG=true` | `debug`. Typed getters coerce booleans from `true|false|1|0|yes|no` |
| `APP_DATABASE__HOST=db` | `database.host` |
| `APP_FEATURES__0=auth` | An optional list index. This is **P2**. The MVP may support only scalar and table env |

Raw, unprefixed `uiop:getenv` remains available. The facade does not take over the process env.

### Conditions

```text
config-error
├── config-parse-error       ; TOML syntax
├── config-missing-error     ; required key absent
├── config-type-error        ; typed getter coercion failed
├── config-file-error        ; missing / unreadable file (.env: CONTINUE skips it)
└── config-validation-error  ; load-into (also a stack-schema:schema-validation-error)
dotenv-syntax-warning        ; a .env statement that does not parse; skipped
```

### .env and typed settings (0.3.0)

This part covers what python-dotenv and pydantic-settings do. It was tracked in [cl-stack-config#8](https://github.com/egao1980/cl-stack-config/issues/8).

```lisp
(config:parse-dotenv text)                ; ((name . value) ...), python-dotenv syntax
(config:read-dotenv #p".env")
(config:load-dotenv)                      ; load_dotenv(): set unset variables; :override t
(config:load #p"config.toml" :prefix "APP" :dotenv #p".env")   ; layer: file < .env < env < explicit
(config:load-into 'app-settings cfg)       ; schema-protocol defschema; coerced; every field error at once
```

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **.env syntax** | The grammar of python-dotenv 1.1 (a port of its `parser.py`). It covers comments, `export`, quotes and escapes, multi-line quoted values, bare names, and `${NAME}` / `${NAME:-default}`. A bad line is logged and skipped (`dotenv-syntax-warning`). LF, CR and CRLF each end a line. A blank is any whitespace that Python's `\s` matches (NBSP, VT, U+3000, ...). A bare name defines the name, so `${NAME:-d}` after it is `""`. A file is read with universal newlines (CRLF and CR become LF), as in Python's text mode | It is the format people already have. The tests hold a parity table and check 600 random texts against python-dotenv |
| **Deliberate differences** | Single-quoted values are literal. `NAME= # note` is empty. `\\"` closes a quoted value. A file's UTF-8 BOM is dropped | These are the sh and docker compose semantics. python-dotenv expands inside single quotes and keeps `# note`. It reads `\\"` as an escaped quote and runs on to the next quote. It keeps the BOM in the first name |
| **Layer, not mutation** | `load :dotenv` never touches the process env. `load-dotenv` does, and only for unset names unless `:override` is given | 12-factor: the real env wins |
| **Typed settings** | `load-into` is `schema-protocol:parse` with `:coerce t` over the config tree. `config-validation-error` is both a `config-type-error` and a `schema-validation-error` | There is no second validation layer. schema-protocol owns coercion and issues |
| **Key style** | Env names become snake_case keys, so settings schemas use `(:key-style :snake)` | Matches pydantic field names |

---

## Non-goals

- Spring-style profiles / multi-document YAML
- Hot reload / file watchers
- JSON/EDN as second curated format (use `json-protocol` directly)
- Secret stores / KMS
- Schema validation beyond `load-into` (schema-protocol does it)

---

## Implementation tasks

- [x] #98 Brief + TOML vs YAML bakeoff (this doc)
- [x] #99 Implement `cl-stack-config` + tomlet import + GHCR + cookbook + Rove (env overlay)
- [x] cl-stack-config#8: `.env` files (`parse-dotenv` / `read-dotenv` / `load-dotenv`, `load :dotenv`) and `load-into` typed settings. This is 0.3.0, publish pending

## Cookbook (with #99)

A small service: `config.toml`, an `APP_DATABASE__HOST` override, and typed getters.
