# io-protocol (P2)

**Issues:** [#140](https://github.com/egao1980/cl-stack/issues/140)  
[io-protocol 0.3.1](https://github.com/egao1980/io-protocol) provides object input and output on Gray streams. The same repository ships `io-socket` for deadline-bounded sockets, listeners, UDP, Unix-domain sockets and Windows named pipes.

## Object streams

Wrap an existing stream with `stack-io:make-object-input-stream` or `stack-io:make-object-output-stream`. Both constructors default to character streams. Pass `:element-type '(unsigned-byte 8)` for binary streams. Closing the wrapper closes the underlying stream.

| Operation | Default behavior |
|-----------|------------------|
| `write-object` | Write the value with `prin1`, add a space and return the value. |
| `read-object` | Read one datum with `sexp-protocol:safe-read-sexp`. Return `:eof` between objects at end of input, including after complete comments. |
| `underlying-stream` | Return the wrapped stream. Gray character or byte operations pass through to it. |
| `object-input-stream-symbols` | Return the symbols supplied to the input constructor with `:symbols`. |

The reader accepts `nil`, `t`, existing keywords and explicitly supplied symbols. It never interns a new symbol or evaluates input. Unknown symbols, refused syntax, malformed input and EOF inside an object signal `io-read-error`. Printing an arbitrary Lisp object does not guarantee it can be read back.

Binary streams carry UTF-8. The input wrapper uses the incremental decoder from `encoding-protocol` and replaces malformed sequences with U+FFFD. It requests characters as needed and keeps lookahead across calls. With `:preserve-whitespace t`, the safe reader returns at a closing parenthesis or quote without waiting for another byte. A number or symbol needs a delimiter or EOF.

Specialize the two generic functions on a stream subclass to change the wire representation. For format selection and event parsing, see [serdes-protocol](serdes.md). The [I/O cookbook](../cookbooks/io.md) shows both stream types.

### Conditions

```text
io-error
├── io-read-error          ; unreadable / reader error
└── io-unimplemented       ; explicit opt-out / abstract subclass
```

### io-socket listeners (0.5.0)

Listeners live in the same repo, in the system `io-socket` (nickname `stack-io-socket`). Servers take connections as `deadline-stream`s, so reads, writes and accepts share one set of timeouts and conditions.

```lisp
(stack-io-socket:with-listener (l "127.0.0.1" 0)
  (loop for s = (stack-io-socket:socket-accept l :read-timeout 30)
        while s                ; NIL once CLOSE-LISTENER ran, from any thread
        do (serve s)))
```

- `socket-listen host port &key backlog reuse-address` returns a `socket-listener`. It takes IPv4, IPv6 and names. Port 0 picks an ephemeral port, which `socket-listener-port` reports.
- `socket-accept listener &key timeout read-timeout write-timeout nodelay` returns a `deadline-stream` or NIL. A timeout and `*io-deadline*` signal `io-accept-timeout` (operation `:accept`) with the `extend-deadline` restart.
- `close-listener` wakes every waiting accept on every OS (on Linux `close()` alone does not).
- `tls-accept` (`io-socket/tls`, cl-stack-ssl) accepts and then runs a server handshake bounded by `:handshake-timeout`. It returns a `tls-stream`.
- 0.13.0 (io-protocol#72): `tls-stream`, `wrap-tls` and `tls-accept` load on every Lisp (before: SBCL only). Tested on SBCL, CCL and Miser; ABCL loads no OpenSSL.
  - A raw stream with a descriptor (an SBCL socket) keeps the descriptor transport. One without (other Lisps, a Windows named pipe) gets two memory BIOs after the handshake, and io-socket moves the ciphertext through the raw stream's bounded reads and writes.
  - Client handshake (0.15.0, io-protocol#78): `tls-connect host port &key connect-timeout read-timeout write-timeout nodelay hostname verify alpn-protocols certificate key password cipher-list method handshake-timeout strict-eof` connects and runs the client handshake. `wrap-tls-client raw &key …` (the same TLS keys) does it on a raw stream you already have (`unix-connect`, `pipe-connect`, STARTTLS). Both pick the transport as `tls-accept` does and return a `tls-stream`. Unsupplied cl+ssl options keep cl+ssl's defaults (`:verify :required`). `tls-connect` sends HOST as SNI unless it is an IP literal. A failed handshake signals `tls-handshake-error` (cause: the cl+ssl condition), a timeout an `io-timeout`; either way the raw stream is closed.

    ```lisp
    (stack-io-socket:tls-connect "example.com" 443 :connect-timeout 5 :handshake-timeout 10)
    ```
  - `tls-close-notify stream` sends close_notify and keeps reading: a TLS half close. A write after it signals `tls-error`.
  - Demo: [`harness/io-socket-tls-lisps`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/io-socket-tls-lisps).
- 0.14.0 (io-protocol#82): `deadline-stream-peer-host` / `deadline-stream-peer-port` give the peer of a connected or accepted stream: 4 or 16 octets (network order) and the port, read once at connect / accept, still there after `close`. NIL for Unix-domain sockets and named pipes. For a `tls-stream`, ask its `tls-stream-raw`.
  - Text, for the peer and `socket-listener-host` alike: `(ip-protocol:ip-string (ip-protocol:ip-from-octets host))` → `"127.0.0.1"`, `"::1"`.
  - Demo: [`harness/io-socket-server`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/io-socket-server), demo 11.
- TLS failures (0.7.0) are `io-socket-error`s with the SSL condition as the cause: `tls-io-error`, `tls-handshake-error`, `tls-ragged-eof-error`. A peer that closes without `close_notify` reads as end of file by default (as in Python's `ssl`). With `:strict-eof t` it signals, with a `continue` restart (`tls-stream-ragged-eof-p`).

### io-socket cancel tokens (0.18.0)

`(with-io-cancel (token) body)` puts an event-protocol cancel token in force for the socket calls of this thread. Once it is canceled, from any thread or a loop, a waiting call signals the token's reason within about 0.1 s and a later one at once.

- Covers read, write, accept, connect, UDP, `wait-readable`, TLS and named pipes.
- Read, accept, UDP receive and `wait-readable` leave the stream or listener usable. A canceled connect or handshake closes its connection. A canceled write may be partly sent.
- Works with `with-io-deadline` and the streams' timeouts; nested tokens all count. Without a token nothing changes.
- Not covered: name lookup, and a TCP connect in progress outside SBCL.
- Demo: [`harness/task-groups`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/task-groups), section 5.

### io-socket UDP (0.6.0; CCL, ECL, ABCL since 0.9.0)

- `udp-open &key host port connect-host connect-port family reuse-address broadcast read-timeout write-timeout` returns a `udp-socket`.
- `udp-send socket buffer &key host port` sends a datagram (no address when connected). `udp-receive socket buffer` returns `(values count host port size)`. SIZE > COUNT when the datagram was truncated. It returns NIL once the socket is closed.
- Receives are bounded like stream reads (`io-read-timeout`, `extend-deadline`). `udp-close` from another thread wakes a waiting receive.
- Also `udp-broadcast`, `udp-join-group` / `udp-leave-group` and `udp-set-multicast` (loop, ttl, interface), for IPv4 and IPv6.
- 0.9.0 (io-protocol#34): CCL, ECL and ABCL run over usocket datagram sockets, with the same API and conditions. ECL is IPv4 only. `udp-connect` on an open socket re-opens it on the same port.
- 0.10.0 (io-protocol#39): multicast on CCL (`setsockopt` via `external-call`), ECL (`c-inline`, IPv4 only) and ABCL (java.nio `DatagramChannel.join` → `MembershipKey`, `setOption(IP_MULTICAST_*)`), with the same API and conditions as SBCL. CCL and ABCL UDP sockets now open in the address's own family (usocket made them dual-stack IPv6).
- 0.9.1: ECL `udp-receive` takes each datagram once (`recvfrom` through `c-inline`; ECL's sb-bsd-sockets left it queued). ECL TCP I/O and timed connect run on the descriptor (`poll`, non-blocking `recv` / `send`).

### io-socket Unix-domain sockets and named pipes (0.8.0; Unix sockets on CCL, ECL, ABCL since 0.9.0)

- `unix-connect path &key connect-timeout read-timeout write-timeout abstract` returns a `deadline-stream`. `unix-listen path &key backlog mode unlink-stale abstract` returns a `socket-listener`. `socket-accept`, `tls-accept` and `close-listener` work as for TCP, and there is `with-unix-listener`.
- Supported on macOS, Linux and Windows 10 1803+ (AF_UNIX). For Linux abstract names pass `:abstract t` or use a leading NUL.
- A stale socket file is replaced. A live listener or a non-socket file is refused. `:mode` is set before `listen()`. `close-listener` removes the file.
- `socket-peer-credentials stream` returns `(:pid :uid :gid)`, with the keys the OS reports (SO_PEERCRED, getpeereid + LOCAL_PEERPID, SIO_AF_UNIX_GETPEERPID). A non-AF_UNIX stream signals `io-socket-error` on every OS (0.8.1, io-protocol#35: macOS gave TCP peers uid 0).
- 0.9.0 (io-protocol#34): Unix sockets on CCL (`:address-family :file`), ECL (sb-bsd-sockets `local-socket`) and ABCL (java.nio UNIX channels, Java 16+). Peer credentials are `(:pid :uid :gid)` on CCL and ECL, and `(:user :group)` names on ABCL (Java's SO_PEERCRED). There are no abstract names on these three. Named pipes stay SBCL-only (Windows).

| | UDP | Unix sockets | Peer credentials | Named pipes |
|--|--|--|--|--|
| SBCL | yes | yes | `:pid :uid :gid` per OS | Windows |
| CCL | yes | yes | `:pid :uid :gid` | no |
| ECL | IPv4 | yes | `:pid :uid :gid` (Linux) | no |
| ABCL | yes | yes | `:user :group` | no |
- Windows named pipes: `pipe-listen name &key instances reject-remote message` returns a `pipe-listener`, and `pipe-connect name` returns a `deadline-stream`. They use overlapped I/O, with the same timeouts and shutdown.
- `tls-stream-info tls` returns `(:version :cipher :group)`.
- The tests cross-check against Python `socket.AF_UNIX` and `multiprocessing.connection` (uv).

---

## Non-goals

- Format selection (`:json`, …) inside io-protocol  
- A guaranteed round trip for arbitrary CLOS instances
- Replacing the http-protocol body streams  

---

## Cookbook

Task recipes are in [cookbooks/io.md](../cookbooks/io.md).

```lisp
(asdf:load-system "io-protocol")

(with-output-to-string (raw)
  (let ((out (stack-io:make-object-output-stream raw)))
    (stack-io:write-object out '(:a 1))
    (stack-io:write-object out "hi")))
;; => "(:A 1) \"hi\" "

(with-input-from-string (raw "(:A 1) \"hi\"")
  (let ((in (stack-io:make-object-input-stream raw)))
    (list (stack-io:read-object in)
          (stack-io:read-object in)
          (stack-io:read-object in))))
;; => ((:A 1) "hi" :EOF)
```
