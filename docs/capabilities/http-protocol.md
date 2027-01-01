# http-protocol (wave-1)

**Issues:** [#3](https://github.com/egao1980/cl-stack/issues/3) · [#29](https://github.com/egao1980/cl-stack/issues/29) · [#30](https://github.com/egao1980/cl-stack/issues/30) · [#31](https://github.com/egao1980/cl-stack/issues/31) · [#32](https://github.com/egao1980/cl-stack/issues/32) · encoding [#45](https://github.com/egao1980/cl-stack/issues/45)/[#46](https://github.com/egao1980/cl-stack/issues/46)/[#47](https://github.com/egao1980/cl-stack/issues/47)  
**Pinned versions (2026-12-26)** `http-protocol` **0.15.0**, `http-backend-async` **0.8.2** ([shared I/O loop](#shared-io-loop-http-backend-async-03x)), `http-backend-dexador` **0.3.5**.
**Status:** the brief is locked (#29 closed). The overlays and the CE backends are done.

- `#30`: the sync backend [`http-backend-dexador`](https://github.com/egao1980/http-backend-dexador) and the `http` facade are **done**.
- `#31`: the async backend [`http-backend-async`](https://github.com/egao1980/http-backend-async) on `event-protocol` is **done** (HTTP/1.1, HTTPS, redirects and cookies; live CE via `HTTP_ASYNC_LIVE`).
- `#32`: the hub corpus and the OCI consumer are **done**.
- `#54`: `:auth`, `:range` and `http:trace`+`connect` have **shipped**.
- `#71`: buffered body Gray streams.
- `#73`: `http-file` CLOS and multipart `:data`/`:files`. The wire stays FS-free. The pathlib facade is in [`cl-stack-http`](https://github.com/egao1980/cl-stack-http).

**Layering (Python analogy):** `http-protocol` and its backends are roughly **urllib3 / httpx**: the wire client. The **requests-like** DX is in [`cl-stack-http`](https://github.com/egao1980/cl-stack-http): pathlib upload and download, Session, JSON/sexp, MIME, backend select, Digest/netrc and a CLOS auth protocol. OAuth2 is in [`cl-stack-oauth2`](https://github.com/egao1980/cl-stack-oauth2). JWT crypto is in [`cl-stack-jwt`](https://github.com/egao1980/cl-stack-jwt) (crypto-protocol sign).

**Cookbook (quickstart recipes):** [cookbooks/http-client.md](../cookbooks/http-client.md).

This is an httpx-shaped HTTP **client** facade: sync and async over `event-protocol`, with TLS via `cl-stack-ssl`. The protocol is method-complete (RFC 9110 + PATCH). Backends may stub rare verbs with `unsupported-operation`.

Conventions: [API.md](../API.md). TLS overlays: [overlays.md](../overlays.md). Event DX: [event-protocol.md](event-protocol.md).

---

## Body codecs

A library can register a format once at startup. Supply an encoder, a
decoder or both. An encoder returns text or octets. A decoder takes octets.

```lisp
(http-protocol:register-data-codec
 :note :encoder #'identity
 :decoder (lambda (bytes)
            (encoding-protocol:decode-octets bytes :encoding :utf-8))
 :media-types '("application/x-note" "application/x-note-v1"))
```

The first name supplies the default Content-Type when encoding. An explicit
header takes precedence. With `:auto`, either name selects the codec even
with different case or parameters. Formats such as `:cbor` already have a
media type, so they can omit `:media-types`.

Registering the same format replaces its functions and aliases together.
Use `http:with-data-codec` for a temporary override and
`(http-protocol:unregister-data-codec :note)` to remove the registration.
The [runnable example](https://github.com/egao1980/cl-stack-demos/tree/main/harness/http-codecs)
shows how to restore the previous decoder on scope exit.

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **DX target** | **httpx** (requests-compatible) | Issue #3. Sync and async share one API shape |
| **requests-like layer** | [`cl-stack-http`](https://github.com/egao1980/cl-stack-http) | Path/`download`/`upload`, Session, JSON/sexp, MIME, Digest/netrc and CLOS auth. It wraps the protocol (no core FS) |
| **OAuth2 / JWT** | [`cl-stack-oauth2`](https://github.com/egao1980/cl-stack-oauth2) / [`cl-stack-jwt`](https://github.com/egao1980/cl-stack-jwt) | Token flows and JWT via crypto-protocol (jose escape hatch) |
| **Parity refs** | **Java `java.net.http`**, **Boost.Beast verbs/messages** and the RFCs below | Java is the bar for a high-level client. Beast is the wire vocabulary (not a full client) |
| **Sync backend** | **dexador** | The de-facto CL client: pooling, multipart, cookies, proxy |
| **Async** | On **event-protocol** (≥2 backends) | Not hard-wired to libuv/libev. Promises at the facade |
| **TLS** | **cl+ssl** + `cl-stack-ssl` overlay | #12 is done. HTTPS and WSS consumers share OpenSSL. `cl-stack-ssl` points cl+ssl at the overlay OpenSSL before cl+ssl loads, so depend on `cl-stack-ssl`, not bare cl+ssl (`http-backend-async` ≥ 0.2.16) |
| **WebSocket** | **Out of this protocol**: it goes to `ws-protocol` (#4) | Java puts WS on `HttpClient`. We keep it separate, per API.md |
| **HTTP versions** | **HTTP/1.1**, plus prefer/negotiate **HTTP/2** (wave-2). **HTTP/3** is P2 | The protocol holds the preference and the ALPN/header policy (RFC 7301 / 9113 §8). Backends do the wire (see [HTTP version split](#http-version-clos-split)) |
| **Method surface** | All RFC 9110 methods plus **PATCH** (RFC 5789). Extension methods go through a string/keyword escape | Matches the Beast `http::verb` core and Java `method(...)` |
| **Bodies** | Streams / octets / strings plus `http-file` CLOS. httpx `:content` / `:data` / `:files` | Large payloads are streamed. **No pathnames in the protocol** (pathlib+MIME is a higher layer) |
| **Errors** | Conditions (+ restarts), not status-only | API.md. Mapping 4xx/5xx is optional, via policy |
| **IDNA** | [`egao1980/cl-idna`](https://github.com/egao1980/cl-idna) | IDNA2008 + [UTS #46](https://unicode.org/reports/tr46/). It supersedes `antifuchs/idna` for the stack pin |
| **URI** | **quri** (`egao1980/quri`) | Host/query/IPv6. IDNA via `cl-idna` |
| **Content-Encoding** | **gzip / deflate / br / zstd / snappy** (raw) | httpx parity plus Snappy. See [Content encoding](#content-encoding-wave-1) |
| **MIME / multipart** | **[`mime-protocol`](mime-protocol.md)** (`stack-mime`) for parse/print, CTE and serdes `:mime`/`:multipart`. HTTP `:form-data`/`:files` stay in this package. `cl-mime` is the old LGPL email fork: do not wrap it. | It soft-hooks `*data-serializers*` when mime-protocol is loaded. `:auto` uses them when registered |

---

## Support libraries (pins)

Wave-1 pins what dexador already uses. The one exception is IDNA, where the stack's `cl-idna` is used.

| Concern | Pin | Status |
|---------|-----|--------|
| IDNA / punycode | **[`cl-idna`](https://github.com/egao1980/cl-idna)** | Stack-owned. `to-ascii` / `to-unicode` (UTR#46). OCI `ghcr.io/egao1980/cl-systems/cl-idna:0.1.0`. Not on Quicklisp (Ultralisp/GitHub). |
| URI parse/build | **[`egao1980/quri`](https://github.com/egao1980/quri)** fork `0.7.1` | Patched to `cl-idna` (not QL `idna`). OCI `ghcr.io/egao1980/cl-systems/quri:0.7.1`. **No upstream PR** until `cl-idna` is on Quicklisp. qlot: `github egao1980/quri`. |
| Content decode gzip/deflate | [`compression-protocol`](https://github.com/egao1980/compression-protocol) via [`http-encoding-chipz`](https://github.com/egao1980/http-encoding-chipz) | `compression-backend-chipz` (chipz inflate) |
| Content encode gzip/deflate | same | `compression-backend-chipz` (salza2). HTTP `:deflate` encode = zlib |
| Content decode/encode **br** | [`http-encoding-brotli`](https://github.com/egao1980/http-encoding-brotli) → [`compression-protocol`](https://github.com/egao1980/compression-protocol) `:br` | [`cl-stack-brotli`](https://github.com/egao1980/cl-stack-brotli) overlay |
| Content decode/encode **zstd** | [`http-encoding-zstd`](https://github.com/egao1980/http-encoding-zstd) → `:zstd` | [`cl-stack-zstd`](https://github.com/egao1980/cl-stack-zstd) overlay |
| Content decode/encode **snappy** | [`http-encoding-snappy`](https://github.com/egao1980/http-encoding-snappy) → [`cl-stack-snappy`](https://github.com/egao1980/cl-stack-snappy) **1.3.1.2** | CFFI + `libsnappy`. **Raw** block (not framed) |
| MIME type guess | **`mime-protocol`** `lookup-mime` (or trivial-mimes via dexador) | Filename → type |
| MIME parse/print + CTE | **[`mime-protocol`](https://github.com/egao1980/mime-protocol)** **0.1.5** | First-party. `decode-content` / `encode-content` are **Content-Transfer-Encoding**, **not** HTTP Content-Encoding |
| Multipart / chunked | `http-protocol` streaming multipart + `mime-protocol` `:multipart` + **chunga** | Form uploads stay here. Structured MIME entities go to mime-protocol |
| Charset | **babel** | Via dexador |
| Cookies | **cl-cookie** | Via dexador |
| HTTP parse | **fast-http** | Via dexador |
| TLS | **cl+ssl** + `cl-stack-ssl` | #12 |

Do **not** add a parallel IDNA dependency on `antifuchs/idna` in stack systems.

---

## Normative RFCs (client must respect)

| RFC | Role |
|-----|------|
| **[RFC 9110](https://www.rfc-editor.org/rfc/rfc9110.html)** | HTTP **semantics**: methods (§9), status (§15), content negotiation (§12), conditionals (§13), ranges (§14), auth framework hooks |
| **[RFC 9111](https://www.rfc-editor.org/rfc/rfc9111.html)** | HTTP **caching** (Cache-Control, validators). A client cache is optional P2. Cache headers are still honored and emitted |
| **[RFC 9112](https://www.rfc-editor.org/rfc/rfc9112.html)** | HTTP/1.1 **messaging** (wire) |
| **[RFC 9113](https://www.rfc-editor.org/rfc/rfc9113.html)** | HTTP/2 |
| **[RFC 9114](https://www.rfc-editor.org/rfc/rfc9114.html)** | HTTP/3 (P2) |
| **[RFC 5789](https://www.rfc-editor.org/rfc/rfc5789.html)** | **PATCH** |
| **[RFC 3986](https://www.rfc-editor.org/rfc/rfc3986.html)** | URI |
| **[RFC 5890](https://www.rfc-editor.org/rfc/rfc5890.html)**–**[5894](https://www.rfc-editor.org/rfc/rfc5894.html)** / [UTS #46](https://unicode.org/reports/tr46/) | IDNA2008, implemented by `cl-idna` |
| **[RFC 6265](https://www.rfc-editor.org/rfc/rfc6265.html)** / 6265bis | Cookies |
| **[RFC 6266](https://www.rfc-editor.org/rfc/rfc6266.html)** | `Content-Disposition` (`filename` / `filename*`) |
| **[RFC 8187](https://www.rfc-editor.org/rfc/rfc8187.html)** | Header parameter charset encoding (`ext-value`; obsoletes RFC 5987) |
| **[RFC 7617](https://www.rfc-editor.org/rfc/rfc7617.html)** / **[RFC 7616](https://www.rfc-editor.org/rfc/rfc7616.html)** | Basic / Digest auth |
| **[RFC 6750](https://www.rfc-editor.org/rfc/rfc6750.html)** | Bearer tokens |
| **[RFC 2818](https://www.rfc-editor.org/rfc/rfc2818.html)** | HTTP over TLS |
| **[RFC 7301](https://www.rfc-editor.org/rfc/rfc7301.html)** | ALPN (HTTP/2(/3) negotiation) |
| **[RFC 1950](https://www.rfc-editor.org/rfc/rfc1950.html)** / **[1951](https://www.rfc-editor.org/rfc/rfc1951.html)** / **[1952](https://www.rfc-editor.org/rfc/rfc1952.html)** | zlib / deflate / gzip |
| **[RFC 7932](https://www.rfc-editor.org/rfc/rfc7932.html)** | **Brotli** (`br`) |
| **[RFC 8878](https://www.rfc-editor.org/rfc/rfc8878.html)** | **Zstandard** (`zstd`) content coding |
| **[RFC 7692](https://www.rfc-editor.org/rfc/rfc7692.html)** | (WS) permessage-deflate, owned by `ws-protocol` |
| **[RFC 6455](https://www.rfc-editor.org/rfc/rfc6455.html)** | WebSocket, owned by `ws-protocol` |

Obsolete for new text: RFC 2616 / 7230–7235 (superseded by 911x). Cite 911x only.

---

## Method parity (RFC 9110 §9 + PATCH)

| Method | Safe | Idempotent | Body (typical) | Facade helpers | Wave-1 |
|--------|------|------------|----------------|----------------|--------|
| `GET` | ✓ | ✓ | no | `http:get` / `http:get-async` | **ship** |
| `HEAD` | ✓ | ✓ | no | `http:head` | **ship** |
| `POST` | | | yes | `http:post` | **ship** |
| `PUT` | | ✓ | yes | `http:put` | **ship** |
| `DELETE` | | ✓ | optional | `http:delete` | **ship** |
| `CONNECT` | | | tunnel | `http:connect` / raw | **ship** (proxy tunnels; restricted like Java) |
| `OPTIONS` | ✓ | ✓ | optional | `http:options` | **ship** |
| `TRACE` | ✓ | ✓ | no | `http:trace` | **ship** (may be disabled by default / policy) |
| `PATCH` | | | yes | `http:patch` | **ship** |
| extension / WebDAV / … | per IANA | | | `http:request` / `http:request-async` with `:method` | escape hatch (Beast lists many; they are not first-class helpers) |

**Java:** first-class `GET`/`POST`/`PUT`/`DELETE`/`HEAD`, plus a generic `method(name, bodyPublisher)`.
**Boost.Beast:** the `http::verb` enum covers all RFC methods, PATCH, WebDAV/CalDAV and so on. The message model is HTTP/1-oriented. It is **not** a turnkey client: it has no redirect/cookie/cache stack (Beast FAQ).
**dexador today:** helpers for get/post/…. `request` takes `:method`, and `:GET` `:HEAD` `:OPTIONS` `:PUT` `:POST` `:DELETE` are documented. The protocol facade must still expose PATCH/CONNECT/TRACE/OPTIONS uniformly.
**httpx:** `request(method, …)` plus helpers for get/options/head/post/put/patch/delete.

---

## Feature parity matrix

Legend: **Y** = first-class, **P** = partial or via headers, **N** = absent, **sep** = a separate protocol in cl-stack.

| Feature | RFC / note | Java HttpClient | Boost.Beast | httpx | dexador | cl-stack `http-protocol` |
|---------|------------|-----------------|-------------|-------|---------|--------------------------|
| Sync send | — | Y | Y (sync read/write) | Y | Y | **Y** (`send`) |
| Async send | — | Y (`CompletableFuture`) | Y (Asio) | Y | N | **Y** (promises on event-protocol) |
| All RFC methods + PATCH | 9110, 5789 | Y (+ generic) | Y (enum) | Y | P | **Y** |
| Request/response values | 9110 msg model | Y | Y (message) | Y | P (multi-value return) | **Y** (`http-request` / `http-response`) |
| Streaming request body | 9110 content | Y (`BodyPublisher`) | Y (serializer) | Y | P | **Y**: buffered Gray / chunked (`#71`), plus `http-body-pipe` → H2 request DATA (`http-protocol` **0.3.6** / async **0.2.8**) |
| Streaming response body | 9110 | Y (`BodyHandler`/`Subscriber`) | Y (parser) | Y | Y (`want-stream`) | **Y**, sync and async, H1 **and H2** (`:want-stream` / `http:stream` / `http:stream-async` + CE Gray wrap). Async H2 DATA → Gray stream + `response-trailers` (`http-protocol` **0.3.6** / `http-backend-async` **0.2.8**) |
| Multipart upload | 2046 / form | P (manual) | N (app) | Y | Y (pathname alist) | **Y**: `:data`+`:files` as `http-file`/streams. Pull Gray multipart (`#73`). **No pathnames in the protocol** |
| File upload/download value | — | P | N | Y | P | **Y**: CLOS `http-file` (filename, content-type, length, content stream/octets) and `response-as-http-file`. FS open/save goes to a higher library (pathlib+MIME) |
| JSON convenience | — | N | N | Y | N | **Y** (`:json` → content-type + encode pin) |
| Form urlencoded | — | P | N | Y | Y | **Y** |
| Cookies | 6265 | Y (`CookieHandler`) | N | Y | Y (cl-cookie) | **Y** |
| Basic / Digest / Bearer | 7617/7616/6750 | Y (Authenticator / headers) | N | Y | Y (basic/bearer) | **Y** basic/bearer (`:auth`). Digest is in [`cl-stack-http`](https://github.com/egao1980/cl-stack-http). OAuth2/JWT are separate packages |
| Redirects | 9110 §15.4 | Y (policy) | N | Y | Y (`max-redirects`) | **Y** (NEVER/ALWAYS/NORMAL policy like Java) |
| Timeouts | — | Y (connect + request) | examples | Y (strict) | Y (connect/read) | **Y** (connect / read / total; cancel token async) |
| Proxy HTTP(S) | — | Y | N | Y | Y (env; Win gaps) | **Y**. SOCKS is **P2** unless dexador already covers it |
| TLS verify / client cert | 2818 | Y | via Asio SSL | Y | Y | **Y** via cl-stack-ssl |
| HTTP/2 | 9113 | Y | N (msg model ready) | Y (opt) | N | **Y** prefer/negotiate, see [HTTP version split](#http-version-clos-split) |
| HTTP/3 | 9114 | Y (SE 26) | N | N | N | **P2** |
| Expect: 100-continue | 9110 | Y | app | P | N | **P2** |
| Range requests | 9110 §14 | P (headers) | app | P | P | **Y** helpers (`:range`) |
| Conditional reqs | 9110 §13 | P (headers) | app | P | P | **P** via raw headers in wave-1. Named helpers are **P2** |
| Content negotiation | 9110 §12 | P (headers) | app | P | P | **Y** helpers (`:accept` / `:accept-encoding` / `:accept-language`) |
| Auto decompress | Content-Encoding | Y | N | Y | Y (gzip/deflate) | **Y** (gzip/deflate/**br**/**zstd**/**snappy**) |
| Request compress | Content-Encoding | P | N | P | N | **Y** (opt-in `:content-encoding`) |
| Connection pool / keep-alive | 9112 | Y | app | Y | Y | **Y** (client object) |
| Trailers | 9110 §6.5 | P | Y | P | N | **Y** `response-trailers` (H2 END_STREAM; `http-protocol` **0.3.6**) |
| Push promise (H2) | 9113 | Y (`PushPromiseHandler`) | N | N | N | **P2** |
| Client-side cache | 9111 | N | N | N | N | **P2** |
| WebSocket | 6455 | Y (on HttpClient) | Y | N (other libs) | N | **sep** → `ws-protocol` |
| CONNECT tunnel | 9110 §9.3.6 | restricted | app | P | P | **Y** (proxy path) |

---

## HTTP version (CLOS split)

**RFCs:** [9112](https://www.rfc-editor.org/rfc/rfc9112.html) (HTTP/1.1 messaging), [9113](https://www.rfc-editor.org/rfc/rfc9113.html) (HTTP/2), [7301](https://www.rfc-editor.org/rfc/rfc7301.html) (ALPN), [7541](https://www.rfc-editor.org/rfc/rfc7541.html) (HPACK, in the backend).

| Concern | Owns it | Symbols / notes |
|---------|---------|-----------------|
| Preference on client/request | **protocol** | `:http-version` → `:auto` \| `:http/1.1` \| `:http/2` |
| Capability query | **protocol** generic, **backend** methods | `backend-http-versions` / `backend-supports-http-version-p` |
| ALPN offer / map | **protocol** policy | `alpn-protocols-for-version` / `http-version-from-alpn` |
| Enforce preference | **protocol** | `ensure-http-version-available` / `http-version-not-available`; `send`/`send-async` `:before` |
| H2 header field rules §8.2–8.3 | **protocol** | `make-http2-request-headers`, `filter-headers-for-http-version` (no `Connection`/`Host`/…) |
| TLS ALPN + framing/HPACK/streams | **backend** | async: `http2` + event-protocol pump; winhttp: `WINHTTP_PROTOCOL_FLAG_HTTP2`; dexador: 1.1 only |
| Negotiated result | **backend** → response | `response-http-version` → `:http/1.1` \| `:http/2` |

```lisp
;; protocol — preference only
(make-http-client backend :http-version :auto)   ; prefer 2 when backend can
(make-http-request :url "https://…" :http-version :http/2)

;; backend reports what it can speak
(backend-http-versions async-backend)   ; → (:http/1.1 :http/2)
(backend-http-versions dexador-backend) ; → (:http/1.1)

;; after send
(response-http-version res)             ; negotiated keyword
```

**Out of protocol:** client preface bytes, SETTINGS, stream IDs, flow control, HPACK tables, push promise (P2), h2c prior-knowledge (P2).

---

## Content encoding (wave-1)

Modern clients advertise and decode **br** and **zstd** as well as gzip. This is locked for wave-1 (it was P2). **`snappy`** (raw block, not framed) is a later first-party coding via `http-encoding-snappy` + `cl-stack-snappy` **1.3.1.2**.

### Codings

| Token | Spec | Backend package | Natives |
|-------|------|-----------------|---------|
| `identity` | RFC 9110 | in `http-protocol` | — |
| `gzip` | RFC 1952 | [`http-encoding-chipz`](https://github.com/egao1980/http-encoding-chipz) → `compression-protocol` `:gzip` | `compression-backend-chipz` |
| `deflate` | RFC 1950/1951 | `http-encoding-chipz` → `:zlib` encode; decode zlib then raw `:deflate` | `compression-backend-chipz` |
| `br` | RFC 7932 | [`http-encoding-brotli`](https://github.com/egao1980/http-encoding-brotli) → `:br` | [`cl-stack-brotli`](https://github.com/egao1980/cl-stack-brotli) |
| `zstd` | RFC 8878 | [`http-encoding-zstd`](https://github.com/egao1980/http-encoding-zstd) → `:zstd` | [`cl-stack-zstd`](https://github.com/egao1980/cl-stack-zstd) |
| `snappy` | raw Snappy (not framed; no HTTP RFC) | [`http-encoding-snappy`](https://github.com/egao1980/http-encoding-snappy) | [`cl-stack-snappy`](https://github.com/egao1980/cl-stack-snappy) **1.3.1.2** |

Skip the obsolete `compress` (LZW). Dictionary transport (`dcb` / `dcz`, RFC 9842) is **P2**.

**Layout (same as event-protocol):** `http-protocol` holds the generics, the parsing, the probe of already loaded coding backends (`*content-coding-systems*`) and the shared `http-protocol/conformance`. Encoding backends are **separate repos** that specialize `decode-content-coding` / `encode-content-coding` for octets **and** Gray streams. There is no plugin registry: load the ASDF system and the methods appear; backends and apps load or declare the encoding systems they want — the probe never soft-loads `http-encoding-*` at request time. Natives stay in `cl-stack-brotli` / `cl-stack-zstd` / `cl-stack-snappy` (the overlays do not depend on `http-protocol`).

### Client policy

1. The default is `Accept-Encoding: gzip, deflate, br, zstd`. The order is the preference, and q-values are optional. `snappy` is advertised only when `http-encoding-snappy` is loaded.
2. The response body is **auto-decoded** when `Content-Encoding` is present (the httpx/dexador shape). Opt out with `:decompress nil`.
3. Request body compression is **opt-in**: `:content-encoding :gzip` / `:br` / `:zstd` / `:deflate` / `:snappy`. It sets the header and encodes the publisher.
4. Several codings in one header are applied left-to-right on the wire, so decode them in **reverse** order.
5. An unknown coding signals `http-protocol-error` (or `unsupported-operation`) unless `:decompress nil` is set.
6. When the encoding backend or native overlay for `br`/`zstd`/`snappy` is missing, omit that token from the default `Accept-Encoding` **or** signal at client construction. Prefer to omit and warn once. Never advertise what we cannot decode.

### Protocol / facade bits

**Name clash:** `cl-mime` already exports `decode-content` / `encode-content` for CTE.
HTTP Content-Encoding uses distinct names:

```lisp
(defgeneric decode-content-coding (coding input &key)) ; octets/stream → octets/stream
(defgeneric encode-content-coding (coding input &key level quality))
(defun content-coding-supported-p (coding) …)   ; identity or an already loaded http-encoding-* backend
(defun default-accept-encoding () …)
;; cl-mime (package mime): decode-content / encode-content remain CTE only
```

Facade:

```lisp
(http:get url)                              ; Accept-Encoding + auto-decode
(http:get url :decompress nil)              ; raw compressed body
(http:post url :json data :content-encoding :zstd)
```

### Overlay plan

Ship a `native-library` per os/arch ([overlays.md](../overlays.md)). Windows is primary. Each library is an [`asdf-native`](https://github.com/egao1980/asdf-native) `(:native-library …)` component, loaded at ASDF load from `$CL_STACK_<LIB>_NATIVE`, the overlay's `native/`, `lib/<os>-<arch>/`, then the system library (`:system t`). Publish derives the overlays from `lib/<os>-<arch>/`. Brotli and zstd are `:optional t`: a missing library gives a warning at load, and the load goes on. Versions are upstream + packaging revision (`1.5.7.2` ships zstd 1.5.7).

| Package | Native | Matrix |
|---------|--------|--------|
| `cl-stack-brotli` | `libbrotli` (dec+enc) | linux/amd64+arm64, darwin/arm64, **windows/amd64** |
| `cl-stack-zstd` | `libzstd` | same |
| `cl-stack-snappy` | `libsnappy` (raw) | linux/amd64+arm64, darwin/arm64, windows/amd64 |

The CFFI in the overlay repos is thin. `http-encoding-*` only specializes the HTTP generics. Consumers must not need a C toolchain.

### Dexador gap

Stock dexador auto-decodes gzip/deflate via `http-encoding-chipz` (`compression-protocol`). The wave-1 facade wraps the body pipeline so that `br`/`zstd`/`snappy` work for **both** the sync (dexador) and the async backends. It either post-processes the octet body or injects a decompressing gray stream before charset decode.

---

## Protocol surface

`http-protocol` is a tiny ASDF system: generics, conditions and value types. The sync backend is `http-backend-dexador` (name TBD). Async backends implement the same generics on an event loop.

### Types

| Type | Role |
|------|------|
| `http-client` | Pooling client. Holds the defaults (base-url, headers, auth, cookie-jar, timeout, version, redirect policy, TLS) |
| `http-request` | Method, URI, headers, body publisher, per-request overrides |
| `http-response` | Status, headers, body (or stream), HTTP version, URL after redirects, trailers (optional) |
| `http-backend` | Class. Specialize `send` / `send-async` |
| `body-publisher` | Produces request octets (bytes / string / stream / file / multipart) |
| `body-handler` | Consumes response (string / octets / stream / file / sink fn) |

### Dynamics

| Symbol | Role |
|--------|------|
| `*http-backend*` | Current backend |
| `*http-client*` | Optional default client for facade one-shots |
| `*default-user-agent*` | `"http-protocol/<version>"`, added by `send` / `send-async` `:before` unless the client or request names User-Agent; NIL = none. A User-Agent header with a NIL value sends none (requests' `None`). 0.6.0, #54 |
| `merge-headers` | `(merge-headers client-headers request-headers &key keep-removed)` → one alist, names downcased: client first, a request header replaces the client header of the same name, a NIL value removes the name (requests' session/request merge). SECRETs kept. `:keep-removed t` keeps `(name)` for a library that adds its own default. Backends call it. 0.7.0, #82 |

### Generics (minimum)

```lisp
(defgeneric backend-name (backend))   ; "dexador" | "async-libuv" | …

(defgeneric make-http-client (backend &key
                              base-url headers cookie-jar auth
                              timeout redirect-policy http-version
                              proxy verify ca-path client-cert
                              max-connections))

(defgeneric send (backend client request &key body-handler))
;; → http-response   (blocking)

(defgeneric send-async (backend client request &key body-handler))
;; → promise of http-response   (facade); protocol may take callback+cancel

(defgeneric cancel-request (backend handle))   ; async in-flight
```

### Request construction

```lisp
(make-http-request
  :method :get            ; or "PATCH" / :patch — case-insensitive tokenize
  :url "https://example.com/x"
  :params '(("q" . "1"))  ; query merge
  :headers '(("x-foo" . "bar"))
  :content …              ; octets / string / binary stream / http-file
  :json <lisp-data>       ; encode via pinned JSON lib; sets Content-Type
  :data <alist>           ; form fields (with :files → multipart; alone may urlencode later)
  :files <alist|list>     ; multipart; value = http-file | stream | octets | plist
                          ; or list of http-file (field-name from slot)
  :want-stream t          ; response body as buffered binary input stream
  :auth '(:basic "u" "p") ; or :bearer (Digest / OAuth2 → cl-stack-http / cl-stack-oauth2)
  :cookies …
  :timeout 5.0            ; or (:connect 2 :read 5 :total 10)
  :follow-redirects :normal  ; :never | :always | :normal (Java-like)
  :http-version :http/2   ; preference; actual on response
  ;; :expect-continue — P2
  :range '(0 1023)        ; → Range: bytes=0-1023
  :if-none-match "\"abc\""
  :accept "application/json"
  :accept-encoding '(:gzip :deflate)
  :proxy "http://proxy:8080"
  :verify t)
```

### Facade sketch (all methods)

Package `http` (later `cl-stack/http`):

```lisp
(http:request method url &key …)         ; sync
(http:request-async method url &key …)   ; → promise

(http:get url &key …)
(http:head url &key …)
(http:options url &key …)
(http:trace url &key …)                  ; thin method helper (servers often 405/501)
(http:post url &key …)
(http:put url &key …)
(http:patch url &key …)
(http:delete url &key …)
(http:connect url &key …)                ; tunnel; expert

(http:stream method url &key …)         ; forces :want-stream t (sync)
(http:stream-async method url &key …)   ; async H1 → socket-fed Gray stream (promise)
(http:body-stream response)             ; binary input stream over body
(http:make-http-file content &key filename content-type content-length field-name)
(http:response-as-http-file response &key filename content-type)
;; FS open/save of http-file → higher lib (cl-stack-pathlib + MIME), not protocol
;; *http-stream-buffer-size* — default 65536; peak body memory ≈ buffer, not body

(http:with-client (client &key …) …)
```

Async variants could be `*-async` siblings (httpx) **or** the same names under an async client. The pick is **`*-async` + promises**, to match the event brief.

```lisp
(bb:attach (http:get-async "https://example.com" :accept "application/json")
  (lambda (res)
    (print (http-protocol:response-status res))))
```

### Response accessors

`response-status`, `response-headers`, `response-header`, `response-url`, `response-http-version`, `response-body` / `body-stream`, `response-cookies`, `response-history`. The facade (`stack-http`) adds `response-text` / `response-json`.

### Conditions

| Condition | When |
|-----------|------|
| `http-error` | Base |
| `http-connection-error` | DNS / TCP / TLS handshake |
| `http-timeout-error` | connect / read / total |
| `http-tls-error` | verify / protocol alert |
| `http-protocol-error` | malformed response / unexpected framing |
| `http-redirect-error` | exceeded `max-redirects` / disallowed scheme |
| `http-client-error` | 4xx (optional raise policy) |
| `http-server-error` | 5xx (optional raise policy) |
| `http-canceled` | async cancel |
| `unsupported-operation` | backend missing verb/feature (e.g. HTTP/3) |
| `http-response-too-large` | a response over a size limit (0.8.0, below) |

Restarts: `retry`, `use-value` (synthetic response), `continue-without-verify` (TLS, **debug only**), `redirect-manually`.

By default 4xx/5xx do **not** signal (httpx/requests style: inspect `status`). Opt in with `:raise-for-status t` or `(http:raise-for-status res)`.

### Response size limits (0.8.0, http-protocol#96)

Client `:defaults` keys; a missing key reads the special; NIL = no limit. Every backend honours them (http-backend-async >= 0.7.0, http-backend-dexador >= 0.3.0).

| Key | Special, default |
|-----|------------------|
| `:max-response-header-octets` | `*max-response-header-octets*`, 1 MiB (1xx and a CONNECT reply included) |
| `:max-interim-responses` | `*max-interim-responses*`, 16 |
| `:max-response-body-octets` | `*max-response-body-octets*`, 1 GiB: a body read whole, on the wire and decoded; a larger Content-Length is refused before it is read |
| `:max-content-codings` | `*max-content-codings*`, 5 |

- Past one: `http-response-too-large` (an `http-protocol-error`; `-limit-name` = the key, `-limit`, `-detail`). The connection is closed, not pooled. No restart: raise the limit and send again.
- `client-response-limit client key`: what a backend reads.
- `decode-content-codings codings input &key max-octets max-codings`: capped decoding for backends (octets or a stream; NIL defaults).
- `:want-stream t` bodies have no body limit.

### 0.11.0 additions

- **Request-head checks** (http-protocol#95): `check-request-head (method target headers &key pseudo-headers-p)`, `http-token-p`, `valid-header-value-p`. `send` / `send-async` run it on the final URL and merged headers for every backend; `make-http-request` refuses a bad method or header. `http-protocol-error`, the report names the header, never the value.
- **URL userinfo** (#55): `apply-url-userinfo!` in `send`'s `:before`: userinfo leaves the URL; with no `:auth` it becomes `(:basic user pw)`, percent-decoded.
- **Cache-Control** (#107): `parse-cache-control` → `(name . argument)` list; `response-freshness` → seconds (private cache, RFC 9111 §4.2), 0 for no-store / unqualified no-cache, NIL without max-age.
- **Closing** (#71): `close-http-client client` → `backend-close-client backend client` (default nothing); `http:with-client` closes on exit.
- **Cancel tokens** (#73): `make-http-request :token`, `http-request-token`; `backend-supports-cancel-token-p` (default NIL: a token is refused with `unsupported-operation`, never ignored).
- **h2c** (#88): `http2-prior-knowledge-p version scheme`: forced `:http/2` on `http://` = prior knowledge (RFC 9113 §3.3); `:auto` stays HTTP/1.1.

### 0.12.0: HTTP/1.1 wire codec, server side (http-protocol#108)

For server backends on the stack's own sockets (http-server-protocol#49). Binary `(unsigned-byte 8)` streams, field octets ISO-8859-1.

- `read-request-head stream &key max-head-octets` → `(values method target version headers)`, NIL at clean EOF. Headers `(name . value)`, names lower-cased, order and repeats kept; the stream is left at the first body octet. `*max-request-head-octets*` 65536 (a positive integer, 0.13.0).
- Strict RFC 9112: CRLF only, no obs-fold, no space before the colon, HTTP/1.1 needs exactly one Host.
- Refusals: `http-request-error` (`request-error-status`) → `bad-request-line` (400 / 505), `bad-header-field`, `incomplete-request-head` (400), `request-head-too-large` (431), `bad-body-framing` (400 / 501), `bad-request-body` (400). Reports never show values.
- `request-body-framing headers` → `:none` / `:length n` / `:chunked` (RFC 9112 §6.3). 0.13.0: a repeated Content-Length field is 400, equal values too; a list in one field still reads.
- `make-chunked-input-stream stream &key max-line-octets`, `make-content-length-input-stream stream length`: the body, then EOF; the connection stream stays open, right after the body. 0.13.0: `*max-chunk-line-octets*` 8192 bounds each chunk-size line and the trailer section (`bad-request-body` over it).
- `make-chunked-output-stream stream &key trailers buffer-size`, setf-able `chunked-output-stream-trailers`; `close` writes the last chunk and trailers, `close :abort t` writes nothing.
- `write-response-head stream status headers &key version reason`: one write, no flush; a bad name or value is refused before any octet.

### 0.14.0 additions

- **Retry loop** (http-protocol#120): `call-with-retry request client thunk &key sleep`: what every backend's `send` runs its attempts in. Statuses and conditions by `retry-should-retry-p`, Retry-After, a streamed body closed before the pause, a request with a stream body sent once, the last condition with its restarts.
- **Accept-Encoding** (#121): `accept-encoding-header-value spec`.
- **Server side, request line** (#117): `parse-request-target string` → `(values form path query authority)`; `parse-host-field string` → `(values host port)`. Refusals are `bad-request-line` / `bad-header-field`, 400.
- **Server side, conditions and ranges** (#116): `parse-entity-tag(s)`, `entity-tag-match-p tag tags &key weak`, `parse-byte-ranges`, `resolve-byte-range range length` → inclusive positions or `:unsatisfiable`.
- **Cookies** (#125): request `:cookies` go out with that request only; `Set-Cookie` is stored in the client's jar.
- `response-data :text` decodes with the charset of Content-Type, UTF-8 when there is none or it is unknown (#129).

### 0.15.0: spans and log lines (http-protocol#122)

- `:around` methods on `http-backend` for `send` and `send-async`: one `:client` span per request under the caller's span, named after the method. Attributes: `http.request.method`, `url.scheme`, `server.address`, `server.port`, `http.response.status_code`, `error.type`. Status 400 and up is an error.
- The request object carries the open span, so attempts that a backend's `send` runs through `send-async` on another thread are its children. A retry is an `http.retry` event.
- Log: request, response, retry at debug; a failed request at warn.
- Never recorded: headers, userinfo, path, query, condition text.
- `*http-telemetry*` NIL: neither. An exporter over http-protocol binds it (telemetry-backend-otlp 0.4.2).

### 0.16.0: trace context, redaction (http-protocol#135, cl-stack#1357)

- `:trace-context` on a client and on a request: NIL (default) sends nothing, T sends `traceparent` and `tracestate` to every host, a list of host names to those only. `:trace-baggage`: only the keys the caller names, only where `:trace-context` allows.
- On a redirect to another origin the headers go, like `Authorization`. A backend says so with `backend-drops-trace-context-p` (async 0.10.0, dexador 0.4.0). With another one it is an `unsupported-operation` error unless `:max-redirects` is 0.
- `protect-headers` and `redact-headers` take the secret names from [redaction-protocol](redaction.md). `secret-header-name-p` and its list are gone.

---

## Backend plan

| Layer | Repo (planned) | Notes |
|-------|----------------|-------|
| Protocol | `egao1980/http-protocol` | generics + shared conformance |
| Sync | [`http-backend-dexador`](https://github.com/egao1980/http-backend-dexador) | wave-1 `#30` |
| Async | [`http-backend-async`](https://github.com/egao1980/http-backend-async) on `event-protocol` × libuv + libev | `#31` **done** (NB connect + async TLS WANT_*; cookies/redirects; a shared I/O loop per client since 0.3.0, see below) |
| ABCL / JVM | [`http-backend-java`](https://github.com/egao1980/http-backend-java) (`java.net.http` + WebSocket) + [`event-backend-nio`](https://github.com/egao1980/event-backend-nio) | wave-1 scaffold; HTTP/2 via HttpClient |
| Web worker | [`http-backend-fetch`](https://github.com/egao1980/http-backend-fetch) (`XMLHttpRequest`, `fetch`) | [below](#in-a-web-worker-http-backend-fetch) |
| TLS natives | `egao1980/cl-stack-ssl` | async: socket-BIO + WANT_READ/WANT_WRITE on `register-io` (not run-to-completion) |

Selection DX: ASDF + `*http-backend*`, the same as event. There is no plugin registry.

### In a web worker: http-backend-fetch

[`egao1980/http-backend-fetch`](https://github.com/egao1980/http-backend-fetch) OCI **0.3.0**, package `http-backend-fetch`: `(make-fetch-backend)`. For a Lisp image in a web worker ([web-worker.md](web-worker.md), [#1479](https://github.com/egao1980/cl-stack/issues/1479)); `cl-stack-web-worker` 0.4.0 sets it. It depends on protocols only and reaches the browser over [`js-bridge-protocol`](js-bridge.md). Demo: [cl-stack-demos `harness/http-fetch/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/http-fetch).

| Decision | Choice | Reason |
|---|---|---|
| **`send`** | a synchronous `XMLHttpRequest` | the only blocking request a browser has, allowed in workers. It stops the worker until the response is there |
| **`send-async`** | `fetch`; the response, its chunks and its end are later messages | streams, a read timeout, `cancel-request`, cancel tokens and `close` on the body, all through one abort signal |
| **Fibers** | not used | `concurrency-protocol` has no scheduler on them yet ([concurrency-protocol#20](https://github.com/egao1980/concurrency-protocol/issues/20)). Callbacks work today |
| **A read that would wait** | signals `unsupported-operation` | one thread: the message it waits for could never arrive. `listen` first; `body-pipe-on-data` tells of new octets |
| **Bodies** | octets beside the JSON ([js-bridge.md](js-bridge.md#octets)), since 0.2.0; text has no path of its own | measured below: text through JSON cost a hundred times more. The worker's script has to call `jsBridge.attach` |
| **What the browser decides** | refused with `unsupported-operation` before anything is sent; the restart `continue` sends the request without the option | never dropped silently. `:verify`, `:proxy`, `:pool`, `:cookies`, content codings, a redirect limit other than the browser's 20, forbidden headers. The README has the table |
| **A forced `:http-version`** | `http-version-not-available` | the browser chooses |
| **The browser's HTTP cache** | the browser's default; since 0.3.0 a cache mode on the backend (`:cache`) or on a request (`:extras '(:cache :no-cache)`), which wins. Refused in `send` | the default is what a page gets, but it can answer 200 offline from a kept answer: a request that has to reach the server says so. `XMLHttpRequest` has no mode |
| **No response** | `http-connection-error` | the browser does not say whether it was the connection or CORS; the message says that |

What a body costs, whole requests in headless Edge 159 on the Windows workstation, from the page to the worker, Lisp, a server on the same machine and back (medians of 101 for 100 octets, 7 for 1 MiB, 3 for 8 MiB; the same Miser VM, `123eb7f`):

| | 100 octets, before → 0.2.0 | 1 MiB, before → 0.2.0 | 8 MiB, before → 0.2.0 |
|---|---|---|---|
| response, binary | 4.1 → 3.4 ms | 1187 → 9.5 ms | 9.7 s → 45.5 ms |
| response, UTF-8 | 2.7 → 3.0 ms | 1041 → 11.0 ms | 20.4 s → 49.6 ms |
| request body | 2.4 → 2.6 ms | 1562 → 12.9 ms | 17.8 s → 47.2 ms |
| streamed response, binary | | 1239 → 7.8 ms | 15.6 s → 37.6 ms |

The differences at 100 octets are within the spread from run to run. `tests/browser/run.js SITE BROWSER --measure` in the repository repeats this.

The system's proxy settings are not looked up, so there is no `system-proxy-unavailable` warning. Tests: the Lisp half on SBCL, CCL and ABCL over the loopback bridge; both halves with `http-parity`'s cases on Miser's wasm VM in headless Edge, and those that need no browser under Node.js.

### Shared I/O loop (http-backend-async 0.3.x)

Since 0.3.0 ([http-backend-async#105](https://github.com/egao1980/http-backend-async/pull/105)) a blocking `send` with no loop bound by the caller runs on a shared I/O thread, as Java's `HttpClient` does.

- `async-io-group`: one I/O thread, one long-lived `event-protocol` loop. Callers submit with `wake-call` and wait; any number of threads share it.
- Default client (`:io-loop :shared`) and the per-call client of `http:request` use the process-wide group of the event backend class. `:io-loop :own` gives a client its own group, started lazily, stopped by `close-async-client`. `shutdown-io-groups` runs at exit.
- Connections stay on the loop that dialed them (`loop-pool-key`); keep-alive and h2 streams are reused across threads on that loop.
- In-flight limits per group: `*max-in-flight*` (64), `*max-in-flight-per-host*` (16). Extra requests wait for a slot, never fail for it. Per client: `:max-in-flight` / `:max-in-flight-per-host` (implies `:io-loop :own`).
- Conditions keep their types: made on the I/O thread, signalled again on the caller's. Closing a client fails requests in flight and waiting with `http-client-closed-error` (not retried). A dead I/O thread fails its requests with `io-loop-error`; the next request starts a new thread.
- A caller that binds `*event-backend*` / `*event-loop*` keeps the old behaviour. A blocking `send` from an I/O callback is refused: use `send-async`.
- Needs `event-protocol` ≥ 0.4.0 and `event-backend-libuv` ≥ 0.2.6.
- Pending: a group of several loops (Netty-style), [http-backend-async#108](https://github.com/egao1980/http-backend-async/issues/108).

---

## Conformance / corpus (#32)

Ideas for the shared Rove suite (license-clean):

- Method matrix smoke against an httpbin-like fixture (synthetic MIT)
- Redirect policies, timeouts, cancel
- Multipart + JSON round-trip
- Range 206 / conditional 304
- TLS verify fail / success with overlay
- Async × both event backends

A provenance file is required (same pattern as the `event-protocol` conformance).

---

## Implementation order

1. `#29`: this brief and the condition taxonomy. **Done when merged.**
2. `#45` / `#46`: the `cl-stack-brotli` + `cl-stack-zstd` overlays (can parallel `#30`).
3. `#47` + `#30`: the encoding pipeline in the facade, the sync dexador backend and all method helpers.
4. `#31`: async `send-async` on event-protocol, green on libuv **and** libev. **Done** (cleartext + HTTPS; requests-shaped CE live tests; PR [#6](https://github.com/egao1980/http-backend-async/pull/6) merged).
5. Cookie jar / sessions (`cl-cookie`) on `http-client` + both backends. **Done** (protocol + sync/async wire-up).
6. `#23`/`#26`: the hub `tests/corpus/` layout, the first MIT HTTP slice and `cl-stack/corpus-smoke`. **Done.**
7. `#32`: the OCI consumer (`cl-stack/oci-corpus`). **Done.**
8. `#54`: facade `:auth` / `:range` / `trace`+`connect`. **Done** (stream/expect/Digest → P2).

---

## Out of scope (wave-1)

- HTTP **server** (Clack/Woo, separate)
- WebSocket (`ws-protocol`)
- Full RFC 9111 client cache
- HTTP/3 / QUIC (the QPACK codec exists: `encoding-protocol/qpack`, 0.7.0; there is no QUIC)
- H2 server push consumption
- WebDAV first-class helpers (use `http:request`)
- Browser cookie jar edge cases (ITP etc.)
- ASGI/WSGI in-process transport (an httpx novelty, skipped)
- Compression dictionary transport (`dcb`/`dcz`, RFC 9842)
- Obsolete `Content-Encoding: compress` (LZW)

---

## Sources

- RFC 9110–9114, 5789, 6265, 6750, 7616/7617, 2818, 7301  
- [Java SE `java.net.http`](https://docs.oracle.com/en/java/javase/26/docs/api/java.net.http/java/net/http/package-summary.html) (`HttpClient`, `HttpRequest.Builder`, BodyPublisher/Handler)  
- [Boost.Beast HTTP](https://www.boost.org/doc/libs/latest/libs/beast/doc/html/beast/using_http.html) + [`http::verb`](https://www.boost.org/doc/libs/latest/libs/beast/doc/html/beast/ref/boost__beast__http__verb.html) + [FAQ](https://www.boost.org/doc/libs/develop/libs/beast/doc/html/beast/design_choices/faq.html) (not a full client)  
- [HTTPX](https://www.python-httpx.org/)  
- [dexador](https://github.com/fukamachi/dexador)
