# ip-protocol (P1)

**Status:** **shipped**. [`egao1980/ip-protocol`](https://github.com/egao1980/ip-protocol) OCI **0.1.0** (`stack-ip`). It is pure Lisp and has no dependencies.

It has `parse-ip`, `parse-network`, `ip-contains-p` and `ip-overlaps-p`, plus the private, loopback, link-local, multicast and unspecified predicates.

No IPv4-mapped IPv6. IPv4 rejects leading zeros. IPv6 `ip-string` is exploded (no `::` compression).
