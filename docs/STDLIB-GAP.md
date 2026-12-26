# Stdlib gap analysis (ANSI / CDR / CL21 vs Python / Java)

This is the canonical matrix that cl-stack uses to set priorities. It compares what ANSI Common Lisp and its ecosystem give you with the standard libraries of Python and Java, category by category. **Do not rediscover** that ANSI lacks threads, HTTP or i18n: see the [Absent appendix](#absent-appendix).

**The tags diagnose the CL ecosystem.** A tag says why a category needs a protocol or a pin. It does not say how complete the category is. The **action** column is the living scorecard, and the pins are in [QUICKSTART](QUICKSTART.md) §2.

- Module-level backlog: [STDLIB-MODULES.md](STDLIB-MODULES.md).
- LLM leftovers: [AI-GAP.md](AI-GAP.md).
- Latest gap check: [GAP-CHECK-2026-12-05.md](GAP-CHECK-2026-12-05.md).
- Versions are the GHCR tags as of 2026-12-05.

**Postponed:** multi-impl CI ([#42](https://github.com/egao1980/cl-stack/issues/42)).

## Taxonomy

| Tag | Meaning |
|-----|---------|
| Kernel-strong | ANSI/CDR is better or equal. Teach it, don't wrap it away |
| De-facto converged | There is one obvious Quicklisp answer. Pin it |
| Fragmented | Many libraries exist. Use a protocol and a curated default (ICU, jzon, …) |
| Impl-private | Only available per implementation. Needs a portability layer |
| Absent | Known missing batteries |
| Wrong-shape | Exists, but is hostile to overlays, async or developer experience |

## Category matrix (summary)

| Category | Tag | Priority | cl-stack action |
|----------|-----|----------|-----------------|
| Conditions / restarts | Kernel-strong | P2 | **Cookbook shipped**: [conditions.md](cookbooks/conditions.md) ([#107](https://github.com/egao1980/cl-stack/issues/107)) |
| CLOS / MOP | Kernel-strong | P0 | Generic-function protocols. `closer-mop` **1.0.0** pinned |
| Numbers / sequences | Kernel-strong | P2–P3 | Alexandria **1.0.1** pinned. Serapeum **0.1.0** pinned |
| Concurrency | De-facto converged | P1 | concurrency-protocol (contract, [#883](https://github.com/egao1980/cl-stack/issues/883)) + atomic-protocol; bt2 **0.9.4** for third-party code ([concurrency.md](capabilities/concurrency.md)) |
| Async I/O / event loop | Wrong-shape | P0 | **Shipped.** `event-protocol` **0.4.0** (`wake-call` / `submit` / `close-event-loop`) with libuv **0.2.6**, libev **0.2.2** and nio **0.1.2**, plus `cl-stack-executors` **0.2.0** (futures, `pmap`). See [event-protocol.md](capabilities/event-protocol.md) |
| Sockets / DNS | De-facto converged | P1 | Consumed by `http-protocol`. `usocket` **0.8.9** pinned |
| HTTP client | Fragmented | P0 | **Shipped.** `http-protocol` **0.5.1** (`http-body-pipe` + H2 request DATA) and `cl-stack-http` **0.2.1**. The first-party backend is `http-backend-async` **0.2.38** × libuv. It has H2 `:want-stream`, request streaming and `:protocol` HPACK. Concurrent streams share one pooled h2 connection, and bursts wait for a free stream. Other backends: dexador (maintenance), winhttp, java. Content encodings: gzip/deflate/br/zstd/**snappy**. See [http-protocol.md](capabilities/http-protocol.md) · [cookbook](cookbooks/http-client.md) |
| HTTP server | Fragmented | P1 | **Shipped.** `http-server-protocol` **0.4.0** with Hunchentoot, Woo and **H2** (`http-server-backend-http2` **0.5.0**: `ENABLE_CONNECT_PROTOCOL`, CONNECT on `process-end-headers`). See [#93](https://github.com/egao1980/cl-stack/issues/93) · [cookbook](cookbooks/http-server.md) |
| WebSocket | Fragmented | P0 | **Shipped.** `ws-protocol` **0.6.0** and `ws-backend-websocket-driver` **0.8.0** (H1 Upgrade + **H2 Extended CONNECT server**). See [ws-protocol.md](capabilities/ws-protocol.md) · [cookbook](cookbooks/websocket.md) |
| TLS / SSL | Wrong-shape | P0 | **Shipped.** `cl-stack-ssl` **3.5.9.8** overlays (OpenSSL 3.5.9 LTS + packaging revision). It points stock cl+ssl at the overlay OpenSSL before cl+ssl loads. See [overlays.md](overlays.md) |
| Crypto / secrets | De-facto converged | P2 | **Shipped.** `crypto-protocol` **0.2.0** (sign/verify) · `secrets-protocol` **0.1.3** · `crypto-backend-ironclad` **0.2.2**. See [#104](https://github.com/egao1980/cl-stack/issues/104) · [crypto.md](cookbooks/crypto.md) |
| Auth | Fragmented | P1 | **Shipped.** `cl-stack-oauth2` **0.2.0** · `cl-stack-jwt` **0.3.3** (RS/ES/EdDSA; `expired-p` #6 closed) |
| Octets / UTF-8 | De-facto converged | P1 | Babel **0.5.0**. See [text-unicode.md](capabilities/text-unicode.md) ([#94](https://github.com/egao1980/cl-stack/issues/94)) |
| Unicode | Fragmented | P1 | **Shipped.** `unicode-protocol` **0.1.2** (UCD / normalize / IDNA / breaks / uset) with cl-unicode, sbcl, ICU4C **79.1.2** and ICU4J **79.1.0** backends. The facade is `cl-stack-idna` **0.1.0**. See [unicode-protocol.md](capabilities/unicode-protocol.md) · [cookbook](cookbooks/unicode.md) |
| i18n / l10n | Fragmented | P1 | **Shipped** on ICU4C and ICU4J. [#151](https://github.com/egao1980/cl-stack/issues/151) is **closed**. `i18n-protocol` **0.1.0** (locale / MF2 / plural / catalogs) · `l10n-protocol` **0.1.0** (collate / number / date / currency / list / relative-time / locale case). This is **not** gettext. The locked scope is the ICU *app* surface. It does not cover every ICU header: no translit, bidi, `uregex`, spoof or MeasureFormat. See [i18n.md](capabilities/i18n.md) · [l10n.md](capabilities/l10n.md) |
| Regex | De-facto converged | P2 | `cl-ppcre` **2.1.2** pinned |
| Pathnames / FS | Wrong-shape | P1 | **Shipped.** `cl-stack-pathlib` **0.10.3** (`stack-pathlib`; local/memory/`zip://`; restarts; `fs-watch`) |
| Subprocess | De-facto converged | P2 | **Shipped.** `process-protocol` **0.4.2** and `process-backend-uiop` **0.3.4**. See [#106](https://github.com/egao1980/cl-stack/issues/106) · [process.md](cookbooks/process.md) |
| RPC | Fragmented | P1 | **Shipped.** `rpc-protocol` **0.2.0** with JSON-RPC and gRPC bindings over inprocess/stdio/http/sse. See [#170](https://github.com/egao1980/cl-stack/issues/170) · [rpc.md](cookbooks/rpc.md) |
| SSE | Fragmented | P1 | **Shipped.** `sse-protocol` **0.1.5** with http and clack. See [sse.md](cookbooks/sse.md) |
| Protobuf / gRPC | Fragmented | P1 | **Shipped.** `protobuf-protocol` **0.3.0** and `protobuf-backend-cl-protobufs` **0.3.1**. `grpc-protocol` **0.2.0** with `grpc-backend-http2` **0.5.0** (unary + interleaved bidi + gzip/deflate frames) or the native backend. See [protobuf.md](capabilities/protobuf.md) · [grpc.md](capabilities/grpc.md) |
| JSON / YAML / CSV / XML / MIME / CBOR / MessagePack / Avro / encodings | Fragmented | P1 | All **shipped**. JSON: `json-protocol` **0.3.0** + jzon, [#91](https://github.com/egao1980/cl-stack/issues/91) · [json.md](cookbooks/json.md). YAML: `yaml-protocol` **0.3.0** (own repo; same Lisp mapping; serdes `:yaml`). CSV: [`csv-protocol`](https://github.com/egao1980/csv-protocol) OCI **0.1.0** (serdes `:csv`/`:tsv`, dialects) · [csv.md](cookbooks/csv.md). XML: `xml-protocol` **0.1.0** + `xml-backend-native`, [xml.md](cookbooks/xml.md). MIME: `mime-protocol` **0.3.7** (serdes `:mime`/`:multipart`) · [mime-protocol.md](capabilities/mime-protocol.md). CBOR: `cbor-protocol` **0.1.0** · [cbor-protocol.md](capabilities/cbor-protocol.md). MessagePack: `messagepack-protocol` **0.1.0** · [messagepack-protocol.md](capabilities/messagepack-protocol.md). Avro: `avro-protocol` **0.1.2** + `schema-protocol-avro` **0.1.2** · [avro-protocol.md](capabilities/avro-protocol.md). Encodings: `encoding-protocol` **0.6.2** (RFC 4648 / QP / RLE; this is not HTTP content encoding) · [encoding-protocol.md](capabilities/encoding-protocol.md) |
| Schema | Fragmented | P2 | **Shipped.** `schema-protocol` **0.2.3** (`emit-schema` / `parse-schema`) with `schema-protocol-json` **0.1.4**, `schema-protocol-xsd` **0.1.4**, `schema-protocol-arrow` **0.1.2** and `schema-protocol-avro` **0.1.2**. See [schema.md](cookbooks/schema.md) |
| SQL | Fragmented | P2 | **Shipped.** `sql-protocol` **0.3.0** · `sql-query` **0.2.4** · `sql-query-postgres` / `-sqlite3` **0.2.0** · `sql-orm` **0.4.0** · `sql-migrate` **0.2.1** (not Mito). See [#101](https://github.com/egao1980/cl-stack/issues/101) · [sql.md](cookbooks/sql.md) |
| I/O object streams | Wrong-shape | P2 | **Shipped.** `io-protocol` **0.2.0** (ObjectInput/Output CLOS shell; no serdes). See [#140](https://github.com/egao1980/cl-stack/issues/140) · [io.md](capabilities/io.md) |
| Serdes | Fragmented | P2 | **Shipped.** `serdes-protocol` **0.4.0** (media-type registry) with JSONL/events. It is implemented by json / yaml / sexp / csv / xml / arrow / protobuf / mime / cbor / messagepack / avro / encoding. See [#132](https://github.com/egao1980/cl-stack/issues/132) · [serdes.md](capabilities/serdes.md) |
| Logging | Fragmented | P2 | **Shipped.** `log-protocol` **0.2.0**. The backends [`log-backend-log4cl`](https://github.com/egao1980/log-backend-log4cl) and [`log-backend-vom`](https://github.com/egao1980/log-backend-vom) **0.2.0** live in separate repos. See [#102](https://github.com/egao1980/cl-stack/issues/102) · [logging.md](cookbooks/logging.md) |
| CLI | Fragmented | P2 | **Shipped.** `cli-protocol` **0.2.1** with clingon and adopt. See [#103](https://github.com/egao1980/cl-stack/issues/103) · [cli.md](capabilities/cli.md) |
| Config | Fragmented | P1 | **Shipped.** `cl-stack-config` **0.3.1** with tomlet (env overlay). See [#98](https://github.com/egao1980/cl-stack/issues/98) / [#99](https://github.com/egao1980/cl-stack/issues/99) · [config.md](cookbooks/config.md) |
| Packaging | Fragmented | P0 | **cl-repository**, GHCR overlays and `pins/stable.pins` |
| FFI | De-facto converged | P0 | CFFI **0.24.1** plus overlays. Natives load at ASDF load through [`asdf-native`](https://github.com/egao1980/asdf-native) **0.3.2** `(:native-library …)` components |
| Time / TZ | Fragmented | P2 | **Shipped.** `datetime-protocol` **0.5.1**, `cl-stack-tzdata` **2026.6.0.1** and `cl-stack-calendars` **0.51.2**. This is **not** a `local-time` pin. See [#105](https://github.com/egao1980/cl-stack/issues/105) · [datetime.md](cookbooks/datetime.md) |
| Testing | Fragmented | P0 | **Rove** and a license-clean corpus. See [ROVE-GAPS.md](ROVE-GAPS.md) |
| LLM / agents / wire | Fragmented | P1 | **Shipped** as protocols (this is not an ANSI hole): generate/stream/embed, MCP/A2A/AG-UI and the agent loop. Leftovers (RAG / memory / providers) are in [AI-GAP.md](AI-GAP.md) |
| Gray streams | De-facto converged | P1 | trivial-gray-streams (via I/O / serdes). Not a `stable.pins` row |
| Weak refs | De-facto converged | P2 | trivial-garbage **0.21** |

## Wave-1 (done)

Overlays, `event-protocol`, `http-protocol`, `ws-protocol`, cl-repository pins and Rove with the corpus have all **shipped**. Do not treat this list as the current P0.

**Still open on this matrix:** none of the format rows. AI leftovers stay in [AI-GAP.md](AI-GAP.md).

**Depth tranche ([#220](https://github.com/egao1980/cl-stack/issues/220) closed):**

- H2 `:want-stream` and trailers.
- Request-body pipe and H2 DATA (`http-protocol` **0.3.7** / async **0.2.8**).
- gRPC http2 **interleaved** bidi and gzip/deflate frames (`grpc-backend-http2` **0.3.1**, live grpcio).
- Crypto `sign`/`verify`.
- JWT RS/ES/EdDSA.
- H2 Clack backend **0.2.0** (`ENABLE_CONNECT_PROTOCOL`).
- WS H1 `accept` and the **H2 Extended CONNECT server** (`ws-backend-websocket-driver` **0.4.0**).

Cross-language canaries: [`grpc-parity`](https://github.com/egao1980/grpc-parity) (Lisp → grpcio, Windows required) · [`ws-parity`](https://github.com/egao1980/ws-parity) (Lisp ↔ Python `websockets` / Node `ws`, echo + close 1000).

**Format tranche (done):** MIME, CBOR, MessagePack and Avro as serdes implementors. `schema-protocol` **0.2.0** `emit-schema` / `parse-schema`. `encoding-protocol` **0.1.2** (RFC 4648 / QP / RLE). Compressed gRPC frames **shipped** (http2 **0.3.1**). Do **not** start HTTP/3 or [AI-GAP](AI-GAP.md).

## Absent appendix

ANSI is missing: threads, async I/O, sockets/HTTP/WS, TLS, regex, UUID, JSON/CSV/XML, SQL, crypto, logging, argparse, subprocess, pathlib-grade FS, i18n and a venv-equivalent. The pins and facades above address all of these except the venv-equivalent. cl-repository fills that role, and it is not a venv.

## CDR / CL21

The CDR1 MOP is real. The other CDRs are language polish. CL21 stalled, and it ignored batteries. Coherent batteries come from curation and protocols, which is what this project does.

## Full deep dives

The deep dives are the capability briefs and cookbooks under [docs/](.). This file does not hold them.
