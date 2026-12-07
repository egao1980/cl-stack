# openapi-protocol (P2)

**Status:** **shipped** — [`egao1980/openapi-protocol`](https://github.com/egao1980/openapi-protocol) OCI **0.2.0** (`stack-openapi`).

OpenAPI 3.1 document emit. Schemas via [`schema-protocol-json`](schema.md) (`oneOf` + `discriminator`; `$defs` hoisted to `components.schemas`). Envelope via [`json-protocol`](json-protocol.md) / `yaml-protocol`. App contract stays Clack (`http-server-protocol`) — `document-app` / `wrap-app` only.

YAML **extends** JSON (`yaml-backend` ⊆ `json-backend`, same repo). JSON ⊂ YAML at the document level. `json-protocol` does not depend on YAML.

Wave-1: emit only. No codegen.

## Request binding (0.2.0, openapi-protocol#2)

One declaration per operation, on an http-server-protocol router (0.5.2). Gap-check epic #587.

```lisp
(stack-openapi:add-operation r "/items/{item_id}" #'update-item
  :method :put :operation-id "updateItem"
  :path 'item-path :query 'item-query :body 'item
  :responses '((200 . item)))
(stack-openapi:make-document :title "Items" :router r)   ; same schemas
```

- Before the handler: path and query parsed with `schema-protocol` `:coerce t`, the JSON body strictly. Handler env: `:openapi.path` / `:openapi.query` / `:openapi.body` (`bound-path`, `bound-query`, `bound-body`). A schema instance returned by the handler goes out as JSON.
- `bind-request` collects issues from all three parts into one `request-validation-error` (restart `use-value`). `request-body-malformed` 400, `unsupported-media-type` 415, `request-body-too-large` 413 (`*max-body-length*`). `binding-app` maps them through `problem-response` to `application/problem+json`; 422 `errors[].loc` is FastAPI's (`["query","limit"]`).
- `make-document :router`: every route with a method list; parameters from the `:path` / `:query` schema properties (or the route converters), `requestBody` + `components.schemas` from `:body`, a 422 response with the `validation-problem` schema.
- Parity: FastAPI gold in the repo (14 requests, status + error locations, parameters, body, responses). Known differences: non-JSON body 400 (FastAPI 422); unknown body fields rejected by default (Pydantic ignores them).
