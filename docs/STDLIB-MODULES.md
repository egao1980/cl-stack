# cl-stack vs Python stdlib + ecosystem

This file compares cl-stack with the Python standard library and the popular PyPI packages, module by module. It is the companion to [STDLIB-GAP.md](STDLIB-GAP.md), the category matrix, which is **closed**, and to [AI-GAP.md](AI-GAP.md). The latest gap check is [GAP-CHECK-2026-12-05.md](GAP-CHECK-2026-12-05.md).

**This file is the ranked remaining backlog.** Do not rediscover that ANSI lacks HTTP. Pick a wave from here.

**Postponed:** multi-impl CI (ECL/ABCL/CCL, [#42](https://github.com/egao1980/cl-stack/issues/42)). SBCL stays the only required CI implementation until that epic is reopened.

---

## Verdict

Wave-1 I/O, the format tranche, SQL and agent-wire are on par with the *categories* Python treats as batteries. The remaining work is of three kinds: holes at module level, ecosystem products, and depth.

Do not wrap the parts of ANSI that are already strong in the kernel: numbers, sequences, conditions, CLOS. Do not clone LangChain, Django or numpy.

---

## Already on-par

| Python | cl-stack |
|--------|----------|
| `asyncio` / uvloop | `event-protocol` with libuv, libev or nio, plus `cl-stack-executors` |
| `pathlib` | `cl-stack-pathlib` (local, memory and `zip://`) |
| `json` / `tomllib` / YAML / `csv` / `xml.etree` | `json-protocol`, config/TOML, `yaml-protocol`, `csv-protocol`, `xml-protocol` |
| `http.client` / requests / httpx | `http-protocol` + `cl-stack-http` |
| WSGI / Flask | `http-server-protocol` + Clack |
| `ssl` | `cl-stack-ssl` |
| `hashlib` / `hmac` / `secrets` / `uuid` | `crypto-protocol` + `secrets-protocol` |
| `logging` / OTel traces | `log-protocol` + `telemetry-protocol` |
| `argparse` / click | `cli-protocol` |
| `datetime` / `zoneinfo` | `datetime-protocol` + tzdata + calendars |
| `unicodedata` | `unicode-protocol` + ICU i18n/l10n (not gettext) |
| `subprocess` | `process-protocol` |
| model checking (Quint/TLA+) | `spec-protocol` **0.1.1** (`stack-spec`) + `spec-backend-quint` **0.1.1** |
| `sqlite3` / SQLAlchemy | `sql-protocol` + `sql-query` + `sql-orm` + `sql-migrate` |
| `gzip` / zipfile / `tarfile` / `bz2` | `compression-protocol` (xz comes from an overlay) |
| pydantic-settings / pydantic models | `cl-stack-config` (`load-into`, 0.3.0) and `schema-protocol` |
| python-dotenv | `cl-stack-config`: `load-dotenv`, `parse-dotenv` and `load :dotenv` (0.3.0) |
| websockets / SSE / grpcio | `ws-` / `sse-` / `grpc-protocol` |
| FastMCP / a2a-sdk / AG-UI | MCP / A2A / AG-UI |
| OpenAI / Anthropic / RAG | `llm-protocol*` + `rag-protocol` |
| PyJWT / authlib | `cl-stack-jwt` **0.3.3** (`expired-p`, #6, is closed) and `cl-stack-oauth2` |

---

## P0 — platform leftovers

| Item | Status | Notes |
|------|--------|-------|
| Rove vs pytest/JUnit | **in flight** | Fixtures, markers, JUnit XML, timeout, diffs and sharding. See [ROVE-GAPS.md](ROVE-GAPS.md), the [testing](capabilities/testing.md) brief and [egao1980/rove#4](https://github.com/egao1980/rove/pull/4). Upstream PRs are #76–#79. |
| Pin `closer-mop` / `usocket` / `cl-ppcre` | **done** | On GHCR as `1.0.0`, `0.8.9` and `2.1.2`. |
| Pin Serapeum | **done** | On GHCR as `0.1.0`, with its dependencies: `string-case` 0.0.2, `parse-number` 1.8, `trivial-file-size` 0.1.0, `trivial-macroexpand-all` 0.1.0 and `parse-declarations-1.0` 1.0. |
| `cl-stack-jwt` #6 | **done** | Closed. The pin is **0.3.3**. |
| Multi-impl CI #42 | **postponed** | Do not start. |

---

## P1 — stdlib modules with no first-party protocol

| Rank | Python | Ship | Notes |
|------|--------|------|-------|
| 1 | `html` / BeautifulSoup | `html-protocol` + plump | **Shipped**: `parse`, `serialize` and `select`. CSS and JS are kept as opaque text. |
| 2 | `email` + `smtplib` | `mail-protocol` | **Shipped** in 0.3.0: `make-message` and `send`, `add-alternative` and `add-attachment`, `Date` and `Message-ID` headers, RFC 5322 addresses, RFC 2047 headers, SMTP AUTH with STARTTLS and TLS. There is an IMAP client too. See [mail-protocol](capabilities/mail-protocol.md). |
| 3 | `ipaddress` | `ip-protocol` | **Shipped**: `parse-ip` and `parse-network`. No IPv4-mapped IPv6. |
| 4 | `tarfile` / `bz2` / `lzma` | `compression-protocol` backends | **Shipped**: ustar and `:tar.gz`, and `:bzip2` inflate through chipz. xz is still an overlay. |
| 5 | `struct` | `binary-protocol` | **Shipped**: `pack`, `unpack` and `calcsize`. Encodings stay RFC 4648/QP. |
| 6 | `tempfile` / `shutil` | extend `cl-stack-pathlib` | **Shipped**: `with-temp-*`, `rmtree`, `copytree` and `which`. |
| 7 | `signal` | process-protocol extension | **Shipped**: `set-signal` and `raise-signal`. On Windows they work in-process; on Unix they use OS signals. |
| 8 | `configparser` INI | `cl-stack-config` backend | **Shipped**: `:format :ini` and `:auto`. |
| 9 | `mimetypes` | mime-protocol facade | **Shipped**: `guess-type` and `add-type`. |
| 10 | UUID v7 | `secrets-protocol` | **Shipped**: RFC 9562 `make-uuid-v7`. |

**Skip these as new protocols:**

- `re`: pin `cl-ppcre`.
- collections and itertools: use Serapeum.
- `decimal` and `fractions`: use CL rationals.
- `pickle`: use `io-protocol`. It does not speak the CPython wire format.
- CSS and JS engines: they stay opaque in `html-protocol`.

---

## P2 — ecosystem

| Rank | PyPI | Ship |
|------|------|------|
| 1 | Alembic | **Shipped**: `sql-migrate` **0.2.1**, a linear runner on the sql-orm `schema-op`. |
| 2 | FastAPI OpenAPI | **Shipped**: `openapi-protocol` **0.1.0**. It emits documents and has a Clack `document-app`. The dogfood lock is below. |
| 3 | lxml / html5lib | More depth in html-protocol. Selectors are fine. There are still no CSS or JS engines. |
| 4 | redis | **Shipped**: `cache-protocol` **0.2.0** and `cache-backend-redis` **0.3.0** (host/port, URL, AUTH, TLS). See [cache](capabilities/cache.md). |
| 5 | dateutil `rrule` | **Shipped**: `datetime-protocol` **0.5.1** with `schedule` and `event-schedule`. RFC 5545 RRULE goes through `parse-rrule` and `print-rrule`. |
| 6 | watchdog | **Shipped**: `cl-stack-pathlib` **0.10.3** `fs-watch`, with `fs-backend-darwin` (FSEvents), `fs-backend-linux` (inotify) and `fs-backend-windows` (ReadDirectoryChangesW), all at **0.2.0**. |
| 7 | IMAP / async SMTP | IMAP is **shipped** in `mail-protocol` **0.4.0**. The `imap-client` can connect, login, select, fetch, search, append, store and idle, and it checks arguments the way `imaplib` does. Async SMTP is not started. |
| 8 | pillow / openpyxl | For pillow: `image-protocol` 0.2.0 has the editing operations (resize, thumbnail, crop, rotate, flip, composite). For reading with openpyxl: `doc-extract-protocol` 0.4.0 reads XLSX sheets as table blocks. Writing XLSX: leave it unless a demo forces it. |
| 9 | boto3 | **Shipped**: `object-store-protocol` **0.1.0** and `object-store-backend-s3` **0.3.0** (S3 and MinIO, SigV4). Do not clone the AWS SDK. |
| 10 | rich / tqdm | CLI helpers. |
| 11 | hypothesis | **Contract**: `rove/property`, with shrinking and seed replay. See [rove#9](https://github.com/egao1980/rove/pull/9) and the [testing](capabilities/testing.md) brief. |

### OpenAPI reuse lock (P2 #2)

Do **not** invent a JSON Schema dialect, a YAML parser or a CLOS model layer. There is a precedent: `llm-protocol/schema` and `mcp-protocol` already call `schema-protocol-json`.

| Layer | Use |
|-------|-----|
| Document envelope | `json-protocol` `:json` or `yaml-protocol` `:yaml`, each in its **own repo**. YAML **extends** JSON (`yaml-backend` ⊆ `json-backend`). The default output is **block** style, and `:style :json` is optional. JSON backends are optional for YAML. Do **not** turn the dependency around: `json-protocol` must not depend on YAML. |
| Components / schemas | `schema-protocol` models and `schema-protocol-json` draft-07, which already emits OpenAPI `oneOf` and `discriminator`. |
| App contract | The Clack env (`http-server-protocol`). |

### Depth on shipped protocols

These are open depth items on protocols that already shipped:

- HTTP client cache (RFC 9111)
- WS permessage-deflate
- SSE foreign resume
- an A2A canary beyond JSON-RPC
- Arrow and XSD 1.1 depth
- a MySQL dialect

**HTTP/3: do not start.** gettext: no. CFFI enum refs: P2, to be fixed upstream, with no fork pin.

Depth that already shipped, and is not a new wave: `http-protocol` **0.3.8** has Basic `:auth` through encoding-protocol. It was republished to GHCR after the Sept 5 packager outage. `http-encoding-chipz` is at **0.1.1**.

### AI leftovers

They stay in [AI-GAP.md](AI-GAP.md) and do not belong in this file.

---

## P3 / leave

Leave these alone:

- `multiprocessing`. BT, executors and process cover the useful slice.
- `importlib` and `venv`. ASDF and cl-repository do that job.
- `xmlrpc`, `ftplib`, `poplib`.
- `dbm`, `shelve`.
- Django, Celery, numpy, pandas.
- HTTP/3.
- CL21 sugar.

`tkinter` is covered by `ui-protocol` **0.2.2**, the native desktop UI: node trees over canvas-protocol components, a reconciler, and backends.

---

## Wave order

1. **Hygiene (P0):** closer-mop, usocket, cl-ppcre, jwt 0.3.3 and serapeum are shipped. The Rove gaps are still **in flight**. They do not block P2.
2. **Stdlib hole tranche:** compression tar/bz2, pathlib tempfile/shutil, INI, mimetypes and UUID v7 are shipped.
3. **Remaining P1:** html, mail, ip, struct and signal are shipped.
4. **SQL product:** `sql-migrate` **0.1.0** is shipped (GHCR and pin).
5. **OpenAPI emit:** `openapi-protocol` **0.1.0** is shipped (emit and Clack document endpoints).
6. **Cache / watch / rrule:** `cache-protocol`, `fs-watch` and `parse-rrule` are shipped.
7. **AI-GAP** runs on its own track.

Each new domain goes through the same steps: a capability brief, a protocol repo, one hero backend, Rove tests with a license-clean corpus, then a pin and a QUICKSTART row.
