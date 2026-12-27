# ip-protocol (P1)

**Status:** **shipped**. [`egao1980/ip-protocol`](https://github.com/egao1980/ip-protocol) OCI **0.4.0** (`stack-ip`). It is pure Lisp and has no dependencies.

It has `parse-ip`, `parse-network`, `ip-contains-p` and `ip-overlaps-p`, plus the private, loopback, link-local, multicast and unspecified predicates.

IPv4 rejects leading zeros. Only ASCII digits parse. IPv6 text may end in an IPv4 tail (`::ffff:192.0.2.1`); `ipv4-mapped` / `normalize-ip` unmap it, and an IPv4 network contains the mapped form (0.2.0). IPv6 `ip-string` is RFC 5952 short form (0.1.1).

`ip-global-p` (0.4.0) is true for a unicast address of the public Internet, by IANA's special-purpose registries. Use it for request forgery (SSRF) checks.

- IPv4-mapped and NAT64 (`64:ff9b::/96`) addresses are judged as the IPv4 address inside. 6to4, Teredo and IPv4-compatible ones are never global.
- Stricter than Python's `is_global`: special IPv4 addresses inside NAT64, multicast, IPv6 outside `2000::/3`.
- Demo: [`harness/ip-global`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ip-global).
