# grpc-protocol (P1)

**Status:** brief **locked**. The protocol is CLOS channel / call / stream. The Windows path is HTTP/2, not C-core.

This is the gRPC **wire** layer: channel, status, connect. The call shapes that apps use live on [`rpc-protocol`](rpc.md), and the adapter between the two is [`rpc-protocol-grpc`](https://github.com/egao1980/rpc-protocol-grpc). A2A’s protobuf binding is `a2a-backend-grpc`, which calls through that adapter.

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | CLOS protocol plus backends | Same approach as http-protocol (client) |
| **Default backend (A)** | `grpc-backend-http2` **0.4.2** (Windows, portable unary **and interleaved bidi**, gzip/deflate frames) | It passes an `http-body-pipe` as the request `:content` together with `:want-stream`. `grpc-send` with `:end` half-closes. |
| **Unix C-core** | `grpc-backend-native` | The qitab/grpc fork with a linux/darwin overlay. Windows stays `:unimplemented`. |
| **Codec** | [protobuf-protocol](protobuf.md) | Messages are proto objects |
| **HTTP/2** | `http-protocol` plus a backend | Framing is done in Lisp (flag+u32be+octets). Do **not** build a vcpkg/MSVC overlay of C++ grpc. |
| **Compression** | http2: `:gzip` / `:deflate` via `encode/decode-content-coding` | It uses `grpc-encoding` and flag 1. It is **not** HTTP `Content-Encoding`. The native backend ignores it. |
| **h2c / `:insecure`** | http2 backend: TLS only | `http-protocol` rejects `:http/2` on `http://`. The native backend still does cleartext. |
| **ABCL** | `grpc-backend-java`, later | Same pattern as event-backend-nio |

## Repo layout

| Layer | Repo |
|-------|------|
| Wire protocol | [`egao1980/grpc-protocol`](https://github.com/egao1980/grpc-protocol) |
| rpc-protocol binding | [`egao1980/rpc-protocol-grpc`](https://github.com/egao1980/rpc-protocol-grpc) |
| HTTP/2 backend | [`egao1980/grpc-backend-http2`](https://github.com/egao1980/grpc-backend-http2) |
| Native backend | [`egao1980/grpc-backend-native`](https://github.com/egao1980/grpc-backend-native) |
| Canary | [`egao1980/grpc-parity`](https://github.com/egao1980/grpc-parity): Lisp calls grpcio with unary, server-stream and interleaved bidi calls (CI includes `windows-latest`) |

`egao1980/grpc` stays the C++/CFFI fork (unix). Do not re-fork. Do not overlay it for Windows.

## Protocol surface

```lisp
(defclass grpc-backend () ())
(defclass grpc-channel () ())
(defclass grpc-call () ())
(defvar *grpc-backend* nil)

(defgeneric backend-grpc-connect (backend target &key credentials metadata))
(defgeneric backend-grpc-call (channel method request &key timeout metadata))
(defgeneric backend-grpc-stream (channel method &key metadata))
(defgeneric grpc-send (stream message &key))
(defgeneric grpc-recv (stream &key timeout))
(defgeneric grpc-close (channel-or-stream &key))

(defun grpc-connect (target &key credentials metadata compression (backend *grpc-backend*)) …)
(defun grpc-call (channel method request &key timeout metadata compression) …)
```

`:compression` is `:gzip`, `:deflate` or `nil`. It can also be given as the metadata key `:compression`. The http2 backend sets `grpc-encoding` and frame flag 1. The codecs are the `http-protocol` content-codings (`http-encoding-chipz`). The native C-core backend ignores the option.

Conditions: `grpc-error` with a status code and details.

Server side (grpc-protocol 0.3.0): the stream a handler gets is a `grpc-accept-stream`; `grpc-accept-stream-metadata` is the call's request metadata (alist in wire order, lower-case names, `-bin` values as octets, reserved and `grpc-*` headers left out). Read it with `grpc-metadata-value` / `grpc-metadata-values`; backends build it with `parse-grpc-metadata`. grpc-backend-http2 0.6.0 fills it (a repeated key keeps its last value: [http-server-protocol#66](https://github.com/egao1980/http-server-protocol/issues/66)). Peer and deadline: [grpc-protocol#11](https://github.com/egao1980/grpc-protocol/issues/11).

## Non-goals

- JSON-RPC-over-gRPC
- Replacing qitab/grpc internals
- vcpkg/MSVC overlay of `egao1980/grpc`
- Reflection / codegen product (use cl-protobufs protoc as today)
