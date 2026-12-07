# dns-protocol — DNS record queries (dnspython role)

**Issue:** [#588](https://github.com/egao1980/cl-stack/issues/588) (gap check [#587](https://github.com/egao1980/cl-stack/issues/587))  
**Repos:** [`dns-protocol`](https://github.com/egao1980/dns-protocol) · [`dns-backend-stub`](https://github.com/egao1980/dns-backend-stub) · [`dns-backend-doh`](https://github.com/egao1980/dns-backend-doh) · [`dns-backend-dot`](https://github.com/egao1980/dns-backend-dot)  
**Current (2026-12-07):** protocol **0.3.0** (`server-resolver`, padding, privacy profiles), DoH and DoT backends **0.1.0**, stub backend **0.1.2** (resolver EDNS settings reach `resolve`; explicit NIL overrides; CCL, ECL, ABCL).  
**Status:** shipped, alpha. Codec checked against dnspython in CI on Linux, macOS and Windows.

Record lookups beyond "name → address": MX, TXT, SRV, CNAME, PTR, NS, SOA. Python has dnspython, Java JNDI DNS, Node `node:dns`.

Conventions: [API.md](../API.md).

---

## Decisions

| Decision | Choice |
|----------|--------|
| **Shape** | CLOS protocol (`dns-protocol`: records, codec, conditions, `resolve`) + backends implementing `resolver-query` (query message in, response out). Loading a backend sets `*dns-resolver*` |
| **First backend** | `dns-backend-stub`: pure Lisp over io-socket UDP (io-protocol#20), TCP when truncated. SBCL, CCL, ECL, ABCL (io-socket 0.9.1 UDP) |
| **Settings** | `/etc/resolv.conf` on Unix (nameserver, search, domain, ndots, timeout, attempts, rotate, use-vc); `GetNetworkParams` on Windows |
| **Names** | Strings without the final dot, presentation escapes (`a\.b`, `\032`). Non-ASCII is refused: IDNA first |
| **Records** | One class per type with typed slots (`record-address` is an ip-protocol address); unknown types → `generic-record` with raw RDATA |
| **Decoder** | Untrusted input: bounds checks, backward-only compression pointers, label / name limits, exact RDATA, one OPT, no trailing octets, counts checked before allocating → `dns-format-error` with the offset |
| **Conditions** | `dns-name-error` (NXDOMAIN), `dns-no-answer`, `dns-server-failure`, `dns-refused`, `dns-response-error`, `dns-timeout`, `dns-no-nameservers`, `dns-format-error`, `dns-syntax-error`; `resolve` offers `use-value` and `retry` |
| **Safety** | Connected UDP socket, random id, reply must match id and question; spoofed and garbage datagrams are dropped |
| **Reference** | dnspython through `uv run --with dnspython`: gold fixtures both ways plus a live cross-check |

## Surface

```lisp
(dns-protocol:resolve "example.com" :mx)        ; → (#<MX-RECORD example.com. 300 IN MX 10 mail.example.com.>), response
(dns-protocol:resolve-addresses "example.com")  ; → A then AAAA, ip-protocol addresses
(dns-protocol:reverse-lookup "192.0.2.1")       ; → ("host.example.com")
(dns-protocol:encode-message (dns-protocol:make-query "example.com" :srv))
(dns-protocol:message-text (dns-protocol:decode-message octets))   ; dnspython's to_text() form
```

dnspython → here: `resolver.resolve(name, type)` → `resolve`, `resolve_address` → `reverse-lookup`, `message.make_query` → `make-query`, `to_wire` / `from_wire` → `encode-message` / `decode-message`, `NXDOMAIN` / `NoAnswer` / `NoNameservers` / `LifetimeTimeout` → `dns-name-error` / `dns-no-answer` / `dns-no-nameservers` / `dns-timeout`.

## Private DNS: DoH and DoT (dns-protocol#3)

dns-protocol **0.3.0** adds `server-resolver`: a server list with retries, rotate, lifetime, search list, ndots, EDNS padding (RFC 7830 / 8467, 128-octet query blocks) and the RFC 8310 privacy profiles. A backend implements only `resolver-exchange` (one query to one server). Each failed exchange is announced with `dns-exchange-failed` (restart `try-next-server`); new conditions `dns-http-error`, `dns-tls-error`, `dns-tls-authentication-error`, `dns-tls-pin-error`, `dns-transport-error`, warning `dns-privacy-downgrade`.

| | `dns-backend-doh` 0.1.0 (RFC 8484) | `dns-backend-dot` 0.1.0 (RFC 7858) |
|--|--|--|
| Transport | http-backend-async on libuv; POST or GET `application/dns-message`, HTTP/2 when offered, keep-alive; id 0 | io-socket/tls to port 853; length-prefixed frames; one connection per server, pipelined, answers matched by id |
| Endpoint | URL or URI template (`{?dns}`) | authentication name (SNI + certificate) |
| Private resolvers | `:token` (bearer), `:headers` (API keys), client certificate | client certificate |
| Trust | OS store or `:ca-file`, SPKI SHA-256 `:pins` | same |
| Bootstrap | `:addresses`: no plain DNS for the resolver's own name | same |
| Privacy | `:strict` (default): never in clear, a `:fallback` is an error. `:opportunistic` only when asked, each downgrade warns | same |

```lisp
(dns-backend-doh:make-doh-resolver
 '(("https://doh.example.net/dns-query{?dns}"
    :addresses ("192.0.2.53") :token "my-api-token"
    :pins ("8+K/rm50l22vlC0uui46wR47+zPvK9pKcrbTB/akhdU="))))
(dns-backend-dot:make-dot-resolver '(("dns.quad9.net" :addresses ("9.9.9.9"))))
```

Stack changes it took: http-backend-async 0.5.0 (`:tls-context`, `:tls-peer-check`, `:connect-to`, `tls-verify-error`, HTTP/2 `content-length`), http-server-backend-hunchentoot 0.5.0 (`:ssl-client-ca`, mutual TLS) for the test servers.

## Tests

- `dns-protocol`: 20 dnspython-built messages decode to dnspython's text and encode back to the same octets; 17 malformed ones (pointer loops, forward pointers, long names, truncated RDATA, two OPTs, …) are refused as dnspython refuses them; dnspython decodes what we encode; a fuzz pass only ever sees `dns-format-error`.
- `dns-backend-doh` / `dns-backend-dot`: loopback servers with a test CA (Hunchentoot router + the HTTP/2 backend; io-socket `tls-accept`): token (401), mutual TLS, wrong pin, wrong name, untrusted CA, padding on the wire, GET and POST, HTTP/2 and connection reuse, pipelining, failover from a dead server, strict and opportunistic mode. dnspython's DoH and DoT clients query them; our DoT client queries a dnspython server. Cloudflare and Quad9 live only with `DNS_LIVE_TESTS=1`.
- `dns-backend-stub`: a loopback UDP + TCP server in the tests drops, truncates, sends wrong ids and garbage, answers SERVFAIL or refuses EDNS. Live queries only with `DNS_LIVE_TESTS=1`.

## Not yet

- OS resolver backend (getaddrinfo / res_query / DnsQuery_W).
- DNS over QUIC (dns-protocol#6), Oblivious DoH (#7), DDR discovery (#8), an answer cache (#9).
- DNSSEC validation, more typed records (CAA, NAPTR, SVCB/HTTPS, TLSA).
- Windows: per-adapter servers and the search list from the registry.
