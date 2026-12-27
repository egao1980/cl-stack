# cache-protocol (P2)

**Current (2026-12-06):** `cache-backend-redis` **0.3.0**.  
**Status:** **shipped**. [`egao1980/cache-protocol`](https://github.com/egao1980/cache-protocol) is on OCI at **0.2.0** (`stack-cache`), with [`cache-backend-redis`](https://github.com/egao1980/cache-backend-redis) **0.2.0**.

A CLOS cache with five operations: `cache-get`, `cache-put` (`:ttl` in seconds, any real), `cache-delete`, `cache-incr` and `cache-cas`. Code written against the in-memory backend behaves the same on Redis and Valkey.

| Python (redis-py) | cl-stack |
|---|---|
| `redis.Redis(host, port, username=, password=, db=)` | `make-redis-cache-backend :host :port :username :password :db`. It connects lazily and sends `HELLO 3 AUTH` and `SELECT`. Redis 5 falls back to `AUTH` on RESP2. |
| `redis.from_url("rediss://user:pw@host:6380/0")` | `make-redis-cache-backend :url "rediss://…"`. TLS goes through cl-stack-ssl. `?db=` and IPv6 literals are read as redis-py reads them. Explicit keywords win. |
| `with redis.Redis(...) as r:` / `r.close()` | `with-redis-cache` / `cl:close` |
| `r.set(k, v, ex=60)` / `px=1500` | `cache-put c k v :ttl 60` / `:ttl 1.5` (sent as `PX 1500`) |
| `r.incr(k)` | `cache-incr` (keeps the TTL) |
| `WATCH` / `MULTI` CAS, `SET NX` | `cache-cas c k expected new [:ttl]`. It runs as Lua. An expected value of `nil` means create-if-absent. |
| `cachetools.TTLCache` | `make-in-memory-ttl-cache`. It uses a sub-second monotonic clock (`monotonic-seconds`) and one lock, so `incr` and `cas` are atomic. |

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Expiry** | An entry is gone once its TTL has elapsed (`expiry <= now`). The TTL is any real, and a NaN TTL is a `cache-error`. |
| **Atomicity** | `incr` and `cas` are atomic on every backend. The in-memory one runs them under a recursive bt2 lock. |
| **`incr`** | Keeps the entry's TTL (Redis `INCR`). Only integer text (`-?[0-9]+`) counts. Anything else is a `cache-error`. |
| **Conditions** | `cache-error` (`key`, `message`) is the base. Under it are `cache-cas-mismatch` (`expected`, `actual`) and `cache-connection-error` (`cause`: usocket / stream / cl+ssl). |
| **Metrics** | `cache-protocol/telemetry` (0.5.0): a telemetry-protocol collector over `cache-stats`, read when the page is. One label, the name the application gives. Never a key or a value: they can be private. A Redis cache counts hits and misses of `cache-get` in the client (cache-backend-redis 0.6.0), per object and without a request; its entries, weight and evictions are the server's and are not in it. |
| **Redis errors** | Every error reply signals `cache-error` with the server's text. A URL error masks the password. |
| **Reconnect** | A command on a dropped socket is resent once on a new connection (`:retries`, default 1). After that it signals `cache-connection-error` with a `reconnect` restart. A refused connect or a refused `AUTH` is not retried. |
| **Transport** | usocket. TLS is cl+ssl through cl-stack-ssl. URLs are parsed by quri (0.7.2 for userinfo before an IPv6 literal). |

## Open

- [cache-backend-redis#9](https://github.com/egao1980/cache-backend-redis/issues/9): on Windows (SBCL), over plain TCP, a server that accepts and never answers blocks the call past `:connect-timeout`. TLS and other platforms fail on time.

Demo: [cl-stack-demos `harness/cache-ttl`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/cache-ttl) (cache-protocol 0.2.0).

Metrics: [`harness/cache-metrics`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/cache-metrics) (cache-protocol 0.5.0).
