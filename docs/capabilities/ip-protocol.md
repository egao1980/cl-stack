# ip-protocol (P1)

**Status:** **shipped**. [`egao1980/ip-protocol`](https://github.com/egao1980/ip-protocol) OCI **0.1.0** (`stack-ip`). It is pure Lisp and has no dependencies.

It has `parse-ip`, `parse-network`, `ip-contains-p` and `ip-overlaps-p`, plus the private, loopback, link-local, multicast and unspecified predicates.

IPv4 rejects leading zeros. Only ASCII digits parse. IPv6 text may end in an IPv4 tail (`::ffff:192.0.2.1`); `ipv4-mapped` / `normalize-ip` unmap it, and an IPv4 network contains the mapped form (0.2.0). IPv6 `ip-string` is RFC 5952 short form (0.1.1).
