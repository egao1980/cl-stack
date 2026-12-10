# Cookbook: AG-UI (agent ↔ UI events)

**Audience:** you know CopilotKit `HttpAgent` or `@ag-ui/core` and want to stream typed events into a UI.

| Piece | Package | OCI |
|-------|---------|-----|
| Protocol (`stack-ag-ui`) | [`ag-ui-protocol`](https://github.com/egao1980/ag-ui-protocol) | **0.4.1** |
| Client reducer | `ag-ui-protocol/client` | (same) |
| Default backend | [`ag-ui-backend-sse`](https://github.com/egao1980/ag-ui-backend-sse) | **0.2.1** |
| Protobuf (WKT + official oneof) | [`ag-ui-backend-protobuf`](https://github.com/egao1980/ag-ui-backend-protobuf) | **0.4.0** |
| TUI sink | [`ag-ui-backend-tui`](https://github.com/egao1980/ag-ui-backend-tui) | **0.1.0** |
| JSON Patch | [`json-patch`](https://github.com/egao1980/json-patch) | **0.1.0** |

The brief is [ag-ui.md](../capabilities/ag-ui.md) (#187). AG-UI is **not JSON-RPC.** The official HTTP shape is `POST RunAgentInput`, answered with a `text/event-stream`. All **36** event types are supported. The agent loop is `run-ai-agent`: see [ai-agent.md](ai-agent.md).

```lisp
(cl-repo:load-system "ag-ui-protocol" :version "0.4.1")
(cl-repo:load-system "ag-ui-backend-sse" :version "0.2.1")
(cl-repo:load-system "http-server-backend-hunchentoot" :version "0.2.0")
```

---

## 1. Local echo (no HTTP)

```lisp
(use-package :stack-ag-ui)

(let ((agent (make-ag-ui-agent)))
  (run-agent agent
             (make-run-agent-input
              :thread-id "thread_123" :run-id "run_456"
              :messages (list (make-ag-ui-message
                               :role "user" :content "Hello, how are you?")))))
;; ⇒ (RUN_STARTED TEXT_MESSAGE_START TEXT_MESSAGE_CONTENT
;;    TEXT_MESSAGE_END RUN_FINISHED)
```

An incremental handler calls `ag-ui-emit` while `*ag-ui-emit*` is bound. If the handler never emits and returns a list of events, that list is `mapc`'d onto `:on-event`.

```lisp
(make-ag-ui-agent
 :handler (lambda (input)
            (list (make-run-started-event
                   :thread-id (run-agent-input-thread-id input)
                   :run-id (run-agent-input-run-id input))
                  (make-run-finished-event
                   :thread-id (run-agent-input-thread-id input)
                   :run-id (run-agent-input-run-id input)))))
```

Pass `*_CHUNK` events through `expand-ag-ui-chunks` (or a `chunk-expander`) so that reducers only see START/CONTENT/END. An unknown `type` decodes to an `unknown-ag-ui-event` unless you pass `:strict t`.

---

## 2. Serve SSE (stock HttpAgent)

```lisp
(asdf:load-system "ag-ui-backend-sse")
(asdf:load-system "http-server-backend-hunchentoot")

(ag-ui-protocol:serve-ag-ui
 (ag-ui-backend-sse:make-sse-ag-ui-backend
  :agent (ag-ui-protocol:make-ag-ui-agent))
 :host "127.0.0.1" :port 8000 :path "/")
```

```bash
curl -sN -X POST http://127.0.0.1:8000/ \
  -H "Content-Type: application/json" \
  -H "Accept: text/event-stream" \
  -d '{
    "threadId": "thread_123",
    "runId": "run_456",
    "messages": [{"id":"msg_1","role":"user","content":"Hello, how are you?"}],
    "tools": [],
    "context": [],
    "forwardedProps": {}
  }'
```

With `ag-ui-backend-protobuf` loaded, the `Accept` header picks the format:

- `Accept: application/vnd.ag-ui.event+proto` gives length-prefixed WKT `google.protobuf.Value`.
- `Accept: application/vnd.ag-ui.event+oneof` gives the official `@ag-ui/proto` `Event` oneof (0.4).
- Anything else gives SSE JSON.

A GET on the path returns `AgentCapabilities`. If you only want the Clack app, use `make-ag-ui-app`.

---

## 3. Client consume (async × libuv)

```lisp
(asdf:load-system "ag-ui-backend-sse")
(asdf:load-system "event-backend-libuv")
(asdf:load-system "http-backend-async")

(setf http-backend-async:*event-backend-maker*
      #'event-backend-libuv:make-libuv-backend)
(setf http-protocol:*http-backend*
      (http-backend-async:make-async-backend))

(let ((backend (ag-ui-backend-sse:make-sse-ag-ui-backend
                :url "http://127.0.0.1:8000/")))
  (ag-ui-protocol:run-agent
   backend
   (ag-ui-protocol:make-run-agent-input
    :thread-id "t" :run-id "r"
    :messages (list (ag-ui-protocol:make-ag-ui-message
                     :role "user" :content "hi")))))
```

To parse a captured stream, use `decode-ag-ui-sse-stream`.

The reducer folds events into a state. It uses `json-patch` for `STATE_DELTA`:

```lisp
(asdf:load-system "ag-ui-protocol/client")
(ag-ui-client:reduce-events events)   ; → agent-state
```

---

## 4. Interrupts / resume

An interrupt arrives as `RUN_FINISHED` with `outcome: "interrupt"` and `interrupts[]`. Answer it with `RunAgentInput.resume` (`make-resume-entry` / `validate-resume`). The client reducer shows it as `agent-state-status` `:interrupted` plus `agent-state-interrupts`.

A human-in-the-loop (HITL) desk is in [`ag-ui-backend-tui`](https://github.com/egao1980/ag-ui-backend-tui) (`AG_UI_TUI_APPROVE=1`). The product glue is [`cl-stack-llm-tui`](https://github.com/egao1980/cl-stack-llm-tui).

---

## 5. TUI sink

The TUI sink consumes **AG-UI events only**, never an `ai-agent-protocol` `:part`. It is not a wire client, so it has no `run-agent`.

```lisp
(asdf:load-system "ag-ui-backend-tui")
(let ((tr (ag-ui-backend-tui:make-transcript)))
  (ag-ui-backend-tui:apply-ag-ui-event
   tr (ag-ui-protocol:make-text-message-content-event
       :message-id "m" :delta "hi"))
  (ag-ui-backend-tui:render-transcript tr))
```

When painting, the two loops run on separate threads: tuition `tui:run` on the main thread and `event-protocol:run` (libuv) on a side thread. Never call `http:request` on the tuition thread.

The canary is [`ag-ui-parity`](https://github.com/egao1980/ag-ui-parity). It covers SSE JSON in full. WKT is Lisp-only.

---

## Event types

All 36 upstream types are modelled, including reasoning, activity, subagent and chunks. The test `every-upstream-event-type-is-modelled` pins the inventory. See the [brief](../capabilities/ag-ui.md).

---

## 6. JSON Schema (`schema-protocol-json`)

```lisp
(ag-ui-json-schema 'ag-ui-event)
(ag-ui-json-schema 'run-agent-input)
(validate-ag-ui-json "{\"type\":\"RUN_STARTED\",\"threadId\":\"t\",\"runId\":\"r\"}")
```

A tool's `parameters` is a JSON Schema document. Check arguments against it with `validate-tool-arguments`.
