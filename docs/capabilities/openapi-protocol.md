# openapi-protocol (P2)

**Status:** **shipped**. [`egao1980/openapi-protocol`](https://github.com/egao1980/openapi-protocol) is on OCI at **0.5.0** (`stack-openapi`).

This protocol emits OpenAPI 3.1 documents, binds requests to their schemas, reads documents and generates clients and servers from them.

- Schemas come from [`schema-protocol-json`](schema.md) (`oneOf` + `discriminator`; `$defs` are hoisted to `components.schemas`).
- The envelope is written through [`json-protocol`](json-protocol.md) / `yaml-protocol`.
- The app contract stays Clack (`http-server-protocol`). The only entry points on that side are `document-app` / `wrap-app`.

YAML **extends** JSON (`yaml-backend` ⊆ `json-backend`, same repo). JSON ⊂ YAML at the document level. `json-protocol` does not depend on YAML.

## Request binding (0.2.0, openapi-protocol#2)

You write one declaration per operation, on an http-server-protocol router (0.5.2). This is part of the gap-check epic #587.

```lisp
(stack-openapi:add-operation r "/items/{item_id}" #'update-item
  :method :put :operation-id "updateItem"
  :path 'item-path :query 'item-query :body 'item
  :responses '((200 . item)))
(stack-openapi:make-document :title "Items" :router r)   ; same schemas
```

- Before the handler runs, the path and query are parsed with `schema-protocol` `:coerce t`, and the JSON body is parsed strictly. The handler env gets `:openapi.path` / `:openapi.query` / `:openapi.body` (`bound-path`, `bound-query`, `bound-body`). A schema instance returned by the handler goes out as JSON.
- `bind-request` collects the issues from all three parts into one `request-validation-error` (restart `use-value`). The other conditions are `request-body-malformed` (400), `unsupported-media-type` (415) and `request-body-too-large` (413, `*max-body-length*`). `binding-app` maps them through `problem-response` to `application/problem+json`. The 422 `errors[].loc` is FastAPI's (`["query","limit"]`).
- Component keys (0.4.0, [openapi-protocol#6](https://github.com/egao1980/openapi-protocol/issues/6)): the downcased name; a character outside `a-zA-Z0-9._-` becomes `_xHHHH_` (`%pet` → `_x0025_pet`), and different names give different keys. Two different schemas with one key (same name in two packages, or differing in case) signal `openapi-error`; `continue` keeps the first.
- `make-document :router` lists every route with a method list. Parameters come from the `:path` / `:query` schema properties (or the route converters). `requestBody` and `components.schemas` come from `:body`. A 422 response with the `validation-problem` schema is added.
- Parity: a FastAPI gold file is in the repo (14 requests; status and error locations, parameters, body, responses). Known differences: a non-JSON body gives 400 (FastAPI gives 422), and unknown body fields are rejected by default (Pydantic ignores them).

## Clients and servers from a document (0.5.0, openapi-protocol#15)

The shape is that of `template-protocol`: one front end, one model, generic functions that turn it into code, and a backend that picks the target.

```lisp
(stack-openapi:parse-api #p"petstore.yaml")                    ; OpenAPI 3.0 / 3.1, JSON or YAML
(stack-openapi:define-client pets (:source "petstore.yaml"))   ; with openapi-protocol/client
(stack-openapi:define-server pets-api (:source "petstore.yaml")) ; with openapi-protocol/server
(show-pet-by-id "7")                                           ; -> a PETS-SCHEMAS:PET
(make-pets-api-router :show-pet-by-id #'my-handler)            ; the rest answers 501
```

- Component and inline schemas become `schema-protocol` classes through `schema-protocol-json`. Unknown fields survive in the model, in results and in `encode`.
- `$ref` is followed offline: in the document and in files beside it. A resolver opens more; HTTP is opt-in (`schema-protocol-json/http`).
- Client errors are conditions: `api-client-error` / `api-server-error` (restarts `retry-request`, `use-value`), `api-response-mismatch` (`continue`), `missing-argument`.
- Backends: `openapi-protocol/client` is on `http-protocol`, `openapi-protocol/server` on `http-server-protocol`. A client backend for another library is one method, `generate-call`; a server backend is `generate-router` and `generate-route`. Drakma and Clack are openapi-protocol#16 and #17.
- `write-client` / `write-server` write the generated code to a file.
- Not bound by the generated server yet: forms, multipart, cookies, delimited parameters (openapi-protocol#18). Each is a warning when the code is generated.
- Parity: openapi-core 0.23.1 (Python) on five documents, 852 of 854 checks; the two others are Matrix paths that end in a space.
- Demo: `cl-stack-demos/harness/openapi-import`.
