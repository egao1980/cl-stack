# protobuf-protocol (P1)

**Current (2026-12-06):** `protobuf-protocol` **0.3.0**, `protobuf-backend-cl-protobufs` **0.3.1**.  
**Status:** **shipped**. [`egao1980/protobuf-protocol`](https://github.com/egao1980/protobuf-protocol) is on OCI at **0.2.0**, with [`protobuf-backend-cl-protobufs`](https://github.com/egao1980/protobuf-backend-cl-protobufs) **0.2.0**. It includes serdes `:protobuf` and proto3 JSON / WKT.

Binary protobuf encoding and decoding. A2A’s official gRPC binding requires it, and so does AG-UI’s optional protobuf transport.

This is the **format** layer. gRPC *calls* live in [`grpc-protocol`](grpc.md).

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | Implements [serdes-protocol](serdes.md) `:protobuf`. | The brief already reserved protobuf as a serdes implementor. |
| **Default backend (A)** | `protobuf-backend-cl-protobufs` | It is the egao1980 fork. The WKT Lisp is vendored (`2.0-rc2+`), so loading needs no protoc. The Unix overlays still ship `protoc` and the plugin for user `.proto` files. |
| **Second backend** | None in wave-1. | ABCL/Java protobuf can come later if needed. |
| **Values** | CLOS proto messages (cl-protobufs classes). | Don’t invent a parallel DOM. |
| **Octets first** | `encode-to-octets` / `decode-octets` | SSE and gRPC want bytes, not UTF-8 strings. |

## Repo layout

| Layer | Repo |
|-------|------|
| Protocol (serdes register + GFs) | [`egao1980/protobuf-protocol`](https://github.com/egao1980/protobuf-protocol) |
| Default backend | [`egao1980/protobuf-backend-cl-protobufs`](https://github.com/egao1980/protobuf-backend-cl-protobufs) |

## Protocol surface

```lisp
(defclass protobuf-backend (serdes:serdes-backend) ())
(defvar *protobuf-backend* nil)

(defgeneric encode-message (backend message &key))
(defgeneric decode-message (backend octets message-class &key))
(defgeneric load-schema (backend source &key))   ; .proto / proto-descriptor

;; serdes
(serdes:register-format :protobuf (make-instance 'protobuf-backend))
```

Schema compilation (protoc / cl-protobufs ASDF) stays in the backend. The protocol does not shell out.

## Non-goals

- Shipping a new protoc
- gRPC stubs (grpc-protocol)
- Replacing cl-protobufs’ generated classes
