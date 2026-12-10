# io-protocol (P2)

**Issues:** [#140](https://github.com/egao1980/cl-stack/issues/140)  
**Current (2026-12-07):** `io-protocol` **0.2.0**. `io-socket` **0.10.1** has deadline-bounded sockets, listeners and UDP, Unix-domain sockets and Windows named pipes. UDP, multicast and Unix sockets work on CCL, ECL and ABCL too; ECL is IPv4 only and signals `io-unimplemented` for IPv6.  
**Status:** wave-1 has **shipped** as OCI **0.1.0**: a CLOS shell with a default print/read, in the manner of Java's ObjectInput / ObjectOutput.

`io-protocol` gives you portable **object streams**: `read-object` and `write-object` on Gray streams. **No serdes, no JSON.** By default it uses the readable Lisp **print** and **read** (like `repr` in Python). Specialize the two functions when you need another wire form.

[`serdes-protocol`](serdes.md) stays **separate**. **io-protocol does not reference serdes.**

Conventions are in [API.md](../API.md). Gray streams come from `trivial-gray-streams`.

---

## Prior art

| Ecosystem | Analogue |
|-----------|----------|
| **Java** | `ObjectInput` / `ObjectOutput` |
| **Python** | `repr` / `eval`. The CL analogue is `prin1` / `read` (REPL) |
| **CL** | `prin1` and `read` as in the REPL, plus Gray streams |

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | A protocol: classes and generic functions | No format registry and no serdes dependency |
| **DX** | `(read-object stream)` / `(write-object stream value)` | Java ObjectInput/Output |
| **Default `write-object`** | **`prin1`** to the stream, followed by a whitespace separator | Usable out of the box, with the native Lisp printer |
| **Default `read-object`** | Plain **`read`** (same as the REPL), with the ambient `*package*` / `*read-eval*`. At EOF it returns `:eof` | No sanitizing. The caller owns the dynamic bindings |
| **Package / reader dynamics** | **Leave ambient** (whatever the REPL or the caller has bound) | Matches `read` / `prin1` at the REPL |
| **Circularity / unreadable** | `prin1` signals or fails as it does today. No custom printer protocol in wave-1 | Keeps the shell thin |
| **Character streams** | The default print/read on the underlying character stream | The primary path |
| **Binary streams** | The default encodes and decodes the same printed text as UTF-8 (Babel), then uses prin1/read | One default for both element types. It is still not serdes |
| **Serdes** | Out of scope | An optional external specialization later |
| **`io-unimplemented`** | Reserved for subclasses that **disable** the default print/read | It is no longer the base default |
| **Not wave-1** | DataInput primitives, Java serialization, cl-store | Follow-on work |

---

## Layering (locked)

```text
io-protocol          ← object streams + default prin1/read
                       NO serdes-protocol dependency

serdes-protocol      ← separate format track
```

**Reject:** io → serdes.  
**Accept:** printable Lisp as the default. Specialize `read-object`/`write-object` elsewhere when needed.

---

## Repo layout

| Layer | Repo |
|-------|------|
| Protocol | `egao1980/io-protocol` (nick `stack-io`) |

Dependencies: `trivial-gray-streams` and `babel` (UTF-8, for the binary default only).

---

## Protocol surface

```lisp
(defpackage #:io-protocol
  (:nicknames #:stack-io)
  (:use #:cl)
  (:export #:io-error #:io-read-error #:io-unimplemented
           #:object-input-stream #:object-output-stream
           #:binary-object-input-stream #:binary-object-output-stream
           #:character-object-input-stream #:character-object-output-stream
           #:read-object #:write-object
           #:make-object-input-stream #:make-object-output-stream
           #:underlying-stream))

(defclass object-input-stream ()
  ((underlying :initarg :underlying :reader underlying-stream)))
(defclass object-output-stream ()
  ((underlying :initarg :underlying :reader underlying-stream)))

;; + Gray binary/character subclasses (delegate byte/char I/O to underlying)

(defgeneric write-object (stream object &key)
  (:documentation "Default on object-output-stream: prin1 + space."))

(defgeneric read-object (stream &key)
  (:documentation "Default on object-input-stream: plain read (REPL); :eof at end."))

(defmethod write-object ((s character-object-output-stream) object &key)
  (prin1 object (underlying-stream s))
  (write-char #\Space (underlying-stream s))
  object)

(defmethod read-object ((s character-object-input-stream) &key)
  (handler-case (read (underlying-stream s))
    (end-of-file () :eof)))

;; binary-*-stream defaults: same via Babel UTF-8 bridge to a string stream
;; (or flexi-streams if already loaded — prefer Babel-only to match stack pins)
```

The Gray methods `stream-read-byte` / `stream-write-char` / … pass through to `underlying-stream` unchanged.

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
- `tls-accept` (`io-socket/tls`, SBCL, cl-stack-ssl) accepts and then runs a server handshake bounded by `:handshake-timeout`. It returns a `tls-stream`.
- TLS failures (0.7.0) are `io-socket-error`s with the SSL condition as the cause: `tls-io-error`, `tls-handshake-error`, `tls-ragged-eof-error`. A peer that closes without `close_notify` reads as end of file by default (as in Python's `ssl`). With `:strict-eof t` it signals, with a `continue` restart (`tls-stream-ragged-eof-p`).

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
- serdes in `.asd` or exports  
- A guaranteed round-trip for all CLOS instances (only what `prin1`/`read` already do)  
- Replacing the http-protocol body streams  

---

## Implementation tasks

- [x] Brief lock: [#140](https://github.com/egao1980/cl-stack/issues/140)
- [x] Repo `io-protocol`: the classes, the **default prin1/read**, the binary UTF-8 bridge and a Rove round-trip test
- [x] OCI and pin: `ghcr.io/egao1980/cl-systems/io-protocol:0.1.0`

---

## Cookbook

Task recipes are in [cookbooks/io.md](../cookbooks/io.md).

```lisp
(asdf:load-system "io-protocol")

(with-output-to-string (raw)
  (let ((out (stack-io:make-object-output-stream raw)))
    (stack-io:write-object out '(:a 1))
    (stack-io:write-object out "hi"))
  ;; raw => "(:A 1) \"hi\" "
  )

(with-input-from-string (raw "(:A 1) \"hi\"")
  (let ((in (stack-io:make-object-input-stream raw)))
    (list (stack-io:read-object in)
          (stack-io:read-object in)
          (stack-io:read-object in))))
;; => ((:A 1) "hi" :EOF)
```
