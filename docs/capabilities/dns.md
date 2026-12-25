# dns-protocol — DNS record queries (dnspython role)

**Issue:** [#588](https://github.com/egao1980/cl-stack/issues/588) (gap check [#587](https://github.com/egao1980/cl-stack/issues/587))  
**Repos:** [`dns-protocol`](https://github.com/egao1980/dns-protocol) · [`dns-backend-stub`](https://github.com/egao1980/dns-backend-stub) · [`dns-backend-doh`](https://github.com/egao1980/dns-backend-doh) · [`dns-backend-dot`](https://github.com/egao1980/dns-backend-dot) · [`dns-backend-system`](https://github.com/egao1980/dns-backend-system)  
**Current (2026-12-07):** protocol **0.3.0** (`server-resolver`, padding, privacy profiles), DoH and DoT backends **0.1.0**, stub backend **0.1.2** (the resolver's EDNS settings reach `resolve`, an explicit NIL overrides them, and it runs on CCL, ECL and ABCL).  
**Status:** shipped, alpha. The codec is checked against dnspython in CI on Linux, macOS and Windows.

This library does DNS record lookups that go beyond "name → address": MX, TXT, SRV, CNAME, PTR, NS, SOA. Python has dnspython for this, Java has JNDI DNS, and Node has `node:dns`.

Conventions: [API.md](../API.md).

---

## Decisions

| Decision | Choice |
|----------|--------|
| **Shape** | A CLOS protocol (`dns-protocol`: records, codec, conditions, `resolve`) plus backends that implement `resolver-query` (a query message in, a response out). Loading a backend sets `*dns-resolver*`. |
| **First backend** | `dns-backend-stub`: pure Lisp over io-socket UDP (io-protocol#20), with TCP when the answer is truncated. It runs on SBCL, CCL, ECL and ABCL (io-socket 0.9.1 UDP). |
| **Settings** | On Unix, `/etc/resolv.conf` (nameserver, search, domain, ndots, timeout, attempts, rotate, use-vc). On Windows, `GetNetworkParams`. |
| **Names** | Strings without the final dot, with presentation escapes (`a\.b`, `\032`). Non-ASCII names are refused: apply IDNA first. |
| **Records** | One class per type with typed slots (`record-address` is an ip-protocol address). Unknown types become a `generic-record` with the raw RDATA. |
| **Decoder** | The input is untrusted. The decoder does bounds checks, accepts only backward compression pointers, enforces label and name limits, requires exact RDATA, allows one OPT, allows no trailing octets and checks counts before allocating. A failure signals `dns-format-error` with the offset. |
| **Conditions** | `dns-name-error` (NXDOMAIN), `dns-no-answer`, `dns-server-failure`, `dns-refused`, `dns-response-error`, `dns-timeout`, `dns-no-nameservers`, `dns-format-error`, `dns-syntax-error`. `resolve` offers the restarts `use-value` and `retry`. |
| **Safety** | A connected UDP socket and a random id. The reply must match the id and the question. Spoofed and garbage datagrams are dropped. |
| **Reference** | dnspython, run through `uv run --with dnspython`: gold fixtures in both directions plus a live cross-check. |

## Surface

```lisp
(dns-protocol:resolve "example.com" :mx)        ; → (#<MX-RECORD example.com. 300 IN MX 10 mail.example.com.>), response
(dns-protocol:resolve-addresses "example.com")  ; → A then AAAA, ip-protocol addresses
(dns-protocol:reverse-lookup "192.0.2.1")       ; → ("host.example.com")
(dns-protocol:encode-message (dns-protocol:make-query "example.com" :srv))
(dns-protocol:message-text (dns-protocol:decode-message octets))   ; dnspython's to_text() form
```

How dnspython names map to this library:

- `resolver.resolve(name, type)` is `resolve`.
- `resolve_address` is `reverse-lookup`.
- `message.make_query` is `make-query`.
- `to_wire` / `from_wire` are `encode-message` / `decode-message`.
- `NXDOMAIN` / `NoAnswer` / `NoNameservers` / `LifetimeTimeout` are `dns-name-error` / `dns-no-answer` / `dns-no-nameservers` / `dns-timeout`.

Since dns-protocol **0.4.0**: the search list goes on after a NODATA answer (glibc `res_search`), and query ids come from `secrets-protocol:random-bytes`, so `make-query` without `:id` needs a secrets backend loaded (`crypto-backend-ironclad`; every DNS backend loads it).

## Private DNS: DoH and DoT (dns-protocol#3)

dns-protocol **0.3.0** adds `server-resolver`. It holds a server list and handles retries, rotate, lifetime, the search list, ndots, EDNS padding (RFC 7830 / 8467, 128-octet query blocks) and the RFC 8310 privacy profiles. A backend implements only `resolver-exchange`: one query to one server.

Each failed exchange is announced with `dns-exchange-failed` (restart `try-next-server`). The new conditions are `dns-http-error`, `dns-tls-error`, `dns-tls-authentication-error`, `dns-tls-pin-error` and `dns-transport-error`, plus the warning `dns-privacy-downgrade`.

| | `dns-backend-doh` 0.1.0 (RFC 8484) | `dns-backend-dot` 0.1.0 (RFC 7858) |
|--|--|--|
| Transport | http-backend-async on libuv. POST or GET with `application/dns-message`, HTTP/2 when offered, keep-alive. The message id is 0. | io-socket/tls to port 853 with length-prefixed frames. One connection per server, pipelined, with answers matched by id. |
| Endpoint | URL or URI template (`{?dns}`) | Authentication name (SNI and certificate) |
| Private resolvers | `:token` (bearer), `:headers` (API keys), client certificate | Client certificate |
| Trust | OS store or `:ca-file`, SPKI SHA-256 `:pins` | same |
| Bootstrap | `:addresses`: no plain DNS for the resolver's own name | same |
| Privacy | `:strict` (default): never in clear, and a `:fallback` is an error. `:opportunistic` only when asked, and each downgrade warns. | same |

```lisp
(dns-backend-doh:make-doh-resolver
 '(("https://doh.example.net/dns-query{?dns}"
    :addresses ("192.0.2.53") :token "my-api-token"
    :pins ("8+K/rm50l22vlC0uui46wR47+zPvK9pKcrbTB/akhdU="))))
(dns-backend-dot:make-dot-resolver '(("dns.quad9.net" :addresses ("9.9.9.9"))))
```

This needed two changes elsewhere in the stack:

- http-backend-async 0.5.0: `:tls-context`, `:tls-peer-check`, `:connect-to`, `tls-verify-error`, HTTP/2 `content-length`.
- http-server-backend-hunchentoot 0.5.0: `:ssl-client-ca` and mutual TLS, for the test servers.

## Answer cache (dns-protocol#9)

dns-protocol **0.7.0** keeps answers on any `dns-resolver` (stub, DoH, DoT) when given a cache. Default: no cache.

```lisp
(setf (dns-protocol:resolver-cache r) (dns-protocol:make-dns-cache :max-entries 1024))
(dns-protocol:resolve "example.com" :a :resolver r)   ; asks the server
(dns-protocol:resolve "example.com" :a :resolver r)   ; from the cache, TTLs counted down
(dns-protocol:dns-cache-flush (dns-protocol:resolver-cache r) :name "example.com")
```

- Key: the only question's name (no case, RFC 4343), type and class. `:cache t` at `make-instance` makes a fresh one; one cache may be shared.
- Positive: smallest answer TTL, capped at `:max-ttl` (86400). NXDOMAIN / NODATA: min(SOA TTL, MINIMUM) (RFC 2308), capped at `:max-negative-ttl` (10800). TTL 0, TC, other rcodes and conditions are not kept.
- A cached NXDOMAIN still signals `dns-name-error` with `use-value` and `retry`.
- LRU bound `:max-entries` (4096); `dns-cache-size`, `-hits`, `-misses`; `:clock` for tests. Thread safe through `concurrency-protocol`.
- Open: DoH `cache-control` (dns-backend-doh#5), a `:cache` key on the factories (dns-backend-dot#8). Demo: `cl-stack-demos/harness/dns`, section 15.

### Serve-stale (dns-protocol#27)

dns-protocol **0.10.0**: RFC 8767. Off by default.

```lisp
(dns-protocol:make-dns-cache :stale-window 86400 :stale-ttl 30)  ; keep expired entries one day
(handler-bind ((dns-protocol:dns-stale-answer
                 (lambda (w) (log-it (dns-protocol:dns-stale-answer-age w)
                                     (dns-protocol:dns-stale-answer-cause w))
                   (muffle-warning w))))
  (dns-protocol:resolve "example.com" :a :resolver r))   ; old answer, TTL 30, if every server failed
```

- An entry goes stale at its lifetime and is dropped at lifetime + `:stale-window`. A stale lookup is a miss: the resolver is always asked first.
- Served only after `dns-timeout`, `dns-no-nameservers`, `dns-transport-error` or a SERVFAIL response. REFUSED, NXDOMAIN, `dns-format-error` pass through.
- Every record gets TTL `:stale-ttl`. A stale NXDOMAIN / NODATA still signals `dns-name-error` / `dns-no-answer`.
- `dns-stale-answer` warning first: `-name`, `-rr-type`, `-age` (whole seconds), `-cause` (the condition, or a `dns-server-failure` with the response).
- `dns-cache-stale-hits` counts them. Serving does not refresh the entry; a fresh answer replaces it.
- Not yet: the client-response timer, the failure-recheck timer, EDE code 3. Demo: `cl-stack-demos/harness/dns`, section 17.

### Backend caps a lifetime (dns-protocol#36)

dns-protocol **0.12.0**: a backend lowers how long the cache keeps one answer (DoH `cache-control: max-age`, RFC 8484 §5.1).

```lisp
(defmethod dns-protocol:resolver-response-lifetime ((r my-resolver) query response lifetime)
  (let ((max-age (max-age-of response)))
    (if max-age (min max-age lifetime) lifetime)))
```

- Called once per answer the cache rule would keep, after `:max-ttl`; never on a hit, without a cache, or for a stale answer.
- Lower only: the cache keeps min(result, LIFETIME). It drives expiry, hit TTLs and the start of the stale window.
- NIL or <= 0: not stored (the caller still gets the answer; an entry already there stays). Anything else: `type-error`, nothing stored.
- DoH wiring: dns-backend-doh#5. Demo: `cl-stack-demos/harness/dns`, section 20.

## SVCB and HTTPS records (dns-protocol#28)

dns-protocol **0.8.0** types SVCB (64) and HTTPS (65, a subclass), RFC 9460. Needed for DDR (#8): the `_dns.resolver.arpa` answer is SVCB.

```lisp
(dns-protocol:make-record :https "example.com" :ttl 300 :priority 1 :target "."
                          :params '((:port . 443) (:alpn "h2" "h3")))  ; sorted by key
(dns-protocol:svcb-params r)          ; ((:alpn "h2" "h3") (:port . 443))
(dns-protocol:svcb-param r "alpn")    ; → ("h2" "h3"), T  (keyword, code or text key)
(dns-protocol:svcb-alias-mode-p r)    ; priority 0
```

- Keys: mandatory, alpn, no-default-alpn, port, ipv4hint, ech, ipv6hint (RFC 9460 §7), dohpath (RFC 9461), ohttp (RFC 9540); others as integer key + octets, text `keyNNNNN`. Hints are ip-protocol addresses.
- Strict decoder (`dns-format-error`): keys strictly increasing, exact value lengths, mandatory rules (§8), ech length prefix. TargetName is never compressed; a pointer in it is refused.
- AliasMode with params decodes (§2.4.2 "MUST ignore"). dnspython refuses it: the one known difference.
- Encoder refusals signal `dns-syntax-error`. Text is dnspython's `to_text()`; it reads back with `:text` since 0.13.0 (RFC 9460 Appendix A: any order, any case, `keyNNNN`).
- New dependency: `encoding-protocol` (base64 for ech, UTF-8 for dohpath).
- Tests: RFC 9460 Appendix D vectors, DDR answers and 23 malformed RDATA, gold from dnspython 2.9.2. Demo: `cl-stack-demos/harness/dns`, section 16.

## Records from text or RDATA (dns-protocol#37)

dns-protocol **0.13.0**: the inverse of `rdata-text` / `record-text`, for every registered type, SVCB / HTTPS and `define-record-type` types. Brief: `dns-protocol/docs/brief-record-from-text.md`.

```lisp
(dns-protocol:make-record :mx "example.com" :text "10 mail.example.com.")
(dns-protocol:make-record :a "example.com" :rdata #(192 0 2 1))          ; uncompressed RDATA
(dns-protocol:make-record 65282 "example.com" :text "\\# 3 abcdef")      ; RFC 3597, any type
(dns-protocol:parse-record-text "example.com. 300 IN MX 10 mail.example.com.")
```

- Text is one line: no parentheses, `;` comments, `$ORIGIN`, `@` or TTL units; names absolute, the final dot optional. A type with no layout takes only `\# LENGTH HEX`.
- Bad text: `dns-syntax-error`. Bad RDATA: `dns-format-error` with offsets from the RDATA start; a compression pointer is refused. `:text`, `:rdata` and field initargs exclude each other.
- Round trip on all 85 gold records (text and wire). Used by dns-backend-system 0.2.0 on ABCL (JNDI text or `byte[]`).
- Demo: `cl-stack-demos/harness/dns`, section 21 (7 of 7 agree with dnspython's `from_text().to_wire()`).

### One string to the end of RDATA (dns-protocol#44)

dns-protocol **0.14.0**: field kind `:string-rest` for `define-record-type` (URI target, RFC 7553). Brief: `dns-protocol/docs/brief-string-rest.md`.

```lisp
(dns-protocol:define-record-type uri-record 256
  (priority :u16) (weight :u16) (target :string-rest))
(dns-protocol:make-record 256 "_http._tcp.example.com" :text "10 1 \"https://example.com/\"")
```

- Wire: the rest of the RDATA, no length octet, no 255-octet limit; empty allowed. Value: octets (`make-record` takes a string or octets).
- Text: one quoted string with `:strings` escapes; reads quoted or bare. None, two, a bad quote or escape: `dns-syntax-error`. Last field only.
- `parse-record-text (record-text r)` keeps class, text and wire. Demo: `cl-stack-demos/harness/dns`, section 22 (3 of 3 agree with dnspython).

## Designated resolvers, DDR (dns-protocol#8)

dns-protocol **0.11.0**: RFC 9462. Ask the plain resolver, known by IP, for `_dns.resolver.arpa` SVCB; the DoH / DoT resolvers it names come back as data. Brief: `dns-protocol/docs/brief-ddr.md`.

```lisp
(dns-protocol:discover-designated-resolvers plain "192.168.1.1" :privacy :opportunistic)
;; → (values designations skipped ttl): doh-designation / dot-designation, ((svcb-record . reason) …), min TTL
(dns-protocol:designation-url d)                  ; "https://dns.example/dns-query{?dns}"
(dns-protocol:make-designated-resolver d :privacy :strict)   ; GF: dns-backend-doh / -dot
(dns-protocol:make-ddr-resolver plain "8.8.8.8")  ; discovers on the first query, again after the TTL
```

- Records → designations: alpn `dot` → DoT, `h2` / `http/1.1` → DoH; `h3` / `doq` give none (no QUIC). Skip reasons: `:alias-mode`, `:bad-target`, `:unknown-mandatory`, `:no-alpn`, `:no-dohpath`, `:unsupported-alpn`. Order: SvcPriority, answer order, alpn order.
- Mode through `*dns-privacy-policy*`, action `"unverified-designation"`: `:opportunistic` only under `:privacy :opportunistic` and a private / ULA / link-local ADDRESS (loopback is not local); connects to ADDRESS only. Else `:verified`: hints, then glue; the backend checks the name and that the certificate lists ADDRESS.
- No backend loaded: `dns-designation-unsupported`. `ddr-resolver` with no usable designation: `dns-no-designation`, restart `use-plain-resolver`. Its lock is not recursive (dns-protocol#40).
- Backends: dns-backend-doh 0.3.0 (#7), dns-backend-dot 0.4.0 (#11); the IP check is `cl-stack-ssl:certificate-names-host-p` / `ssl-verify-peer` (cl-stack-ssl#72). Demos: `harness/dns` section 19 (DoT), `harness/private-dns` section 13 (DoH). Not yet: AliasMode chains, resolvers known by name (§5), DNR, re-discovery on network change.
- Demo: `cl-stack-demos/harness/dns`, section 18.

## OS resolver (dns-protocol#2)

[`dns-backend-system`](https://github.com/egao1980/dns-backend-system) **0.2.0** asks the operating system, like `getent hosts`, Python's `socket.getaddrinfo` or Java's `InetAddress`. It follows nsswitch, `/etc/hosts`, mDNS, VPN split DNS and the OS search list. Design: its `BRIEF.md`.

```lisp
(let ((r (dns-backend-system:make-system-resolver)))      ; &key cache
  (dns-protocol:resolve "localhost" :a :resolver r)       ; getaddrinfo, TTL 0
  (dns-protocol:resolve "example.com" :mx :resolver r))   ; res_nquery → decode-message
```

- A/AAAA: getaddrinfo (`GetAddrInfoW`), one record per address, TTL 0, so a `dns-cache` keeps none. Other types: `res_nquery` with a per-call `res_state` (macOS `res_9_*`, glibc), `DnsQuery_W` on Windows. ABCL: `InetAddress` and JNDI DNS, no CFFI.
- Queries have id 0 and no EDNS (the OS sets both): no secrets backend needed. Loading sets `*dns-resolver*` when it is NIL.
- Seam: the generic functions `system-lookup-addresses` / `system-lookup-records` → `(values answer status)`; a subclass feeds fixed answers. `native-status` maps `EAI_*`, `h_errno` and `DNS_STATUS` codes to `:ok :name-error :no-data :again :failure`; `:again` signals `dns-timeout`.
- Run on macOS only (SBCL, CCL, ABCL); Linux and Windows not yet (dns-backend-system#2). ABCL reads every type: JNDI asked by type code, its text or `byte[]` through `make-record :text` / `:rdata` (0.2.0, dns-backend-system#3). Demo: `cl-stack-demos/harness/dns-system`.

## Tests

- `dns-protocol`:
  - 20 messages built by dnspython decode to dnspython's text and encode back to the same octets.
  - 17 malformed ones (pointer loops, forward pointers, long names, truncated RDATA, two OPTs, …) are refused, as dnspython refuses them.
  - dnspython decodes what we encode.
  - A fuzz pass only ever sees `dns-format-error`.
- `dns-backend-doh` / `dns-backend-dot`:
  - The tests run loopback servers with a test CA (the Hunchentoot router plus the HTTP/2 backend, and io-socket `tls-accept`).
  - They cover the token (401), mutual TLS, a wrong pin, a wrong name, an untrusted CA, padding on the wire, GET and POST, HTTP/2 and connection reuse, pipelining, failover from a dead server, and strict and opportunistic mode.
  - dnspython's DoH and DoT clients query these servers, and our DoT client queries a dnspython server.
  - Cloudflare and Quad9 are queried live only with `DNS_LIVE_TESTS=1`.
- `dns-backend-stub`: a loopback UDP and TCP server in the tests drops packets, truncates, sends wrong ids and garbage, answers SERVFAIL or refuses EDNS. Live queries run only with `DNS_LIVE_TESTS=1`.

## Not yet

- DNS over QUIC (dns-protocol#6), Oblivious DoH (#7). Serve-stale timers and EDE code 3 (RFC 8767, beyond #27).
- DNSSEC validation, more typed records (CAA, NAPTR, TLSA).
- Windows: per-adapter servers and the search list from the registry.
