# Cookbook: RAG ingest / retrieve

**Audience:** you want to chunk text, embed it via `llm-protocol`, store the vectors and retrieve the top-k matches. This is **not** conversation memory. For that see [conversation.md](conversation.md).

| Piece | Package | OCI |
|-------|---------|-----|
| Protocol + mock (`stack-rag`) | [`rag-protocol`](https://github.com/egao1980/rag-protocol) | **0.1.3** |
| In-process cosine store | [`rag-backend-memory`](https://github.com/egao1980/rag-backend-memory) | **0.1.0** |
| SQL persist + Lisp cosine | [`rag-backend-sql`](https://github.com/egao1980/rag-backend-sql) | **0.1.0** |
| Postgres ANN (pgvector) | [`rag-backend-pgvector`](https://github.com/egao1980/rag-backend-pgvector) | **0.1.0** |
| BM25 + RRF / linear hybrid | [`rag-backend-hybrid`](https://github.com/egao1980/rag-backend-hybrid) | **0.1.1** |
| Postgres FTS | [`rag-backend-tsvector`](https://github.com/egao1980/rag-backend-tsvector) | **0.1.0** |
| Sparse store + encoder | [`rag-backend-splade`](https://github.com/egao1980/rag-backend-splade) | **0.1.0** |
| Pairwise rerank | [`rag-backend-cross-encoder`](https://github.com/egao1980/rag-backend-cross-encoder) | **0.1.0** |
| Recursive character splitter | [`rag-backend-text`](https://github.com/egao1980/rag-backend-text) | **0.2.0** |
| Embeddings | [`llm-protocol`](https://github.com/egao1980/llm-protocol) | **0.4.0** |

The brief is [rag.md](../capabilities/rag.md). Embeddings stay on an `llm-backend`: see the [llm cookbook](llm.md).

```lisp
(cl-repo:load-system "rag-protocol" :version "0.1.3")
(cl-repo:load-system "rag-backend-memory" :version "0.1.0")
(cl-repo:load-system "rag-backend-text" :version "0.2.0")

(let* ((store (rag-backend-memory:make-memory-vector-store))
       (chunker (rag-backend-text:make-recursive-character-chunker
                 :size 400 :overlap 80))
       (embedder (stack-llm:make-mock-llm-backend))
       (pipe (stack-rag:make-rag-pipeline
              :store store :chunker chunker :embedder embedder)))
  (stack-rag:ingest pipe
                    (list (stack-rag:make-rag-document :id "a" :text "alpha …")
                          (stack-rag:make-rag-document :id "b" :text "beta …")))
  (stack-rag:retrieve pipe "alpha" :top-k 5))
```

Swap the mock embedder for OpenAI or llama.cpp. They use the same `embed` / `embed-query` generic functions. If you already have the vectors, you can use the store on its own:

```lisp
(rag-backend-memory:use-memory-vector-store)
(stack-rag:upsert stack-rag:*rag-store*
                  (stack-rag:make-rag-chunk
                   :id "a:0" :text "alpha" :embedding #(1.0 0.0)))
(stack-rag:query-store stack-rag:*rag-store* #(1.0 0.0) :top-k 5)
```

A SQL store. This example uses SQLite, and the same generic functions work on any `sql-protocol` connection:

```lisp
(cl-repo:load-system "sql-backend-sqlite3" :version "0.1.0")
(cl-repo:load-system "rag-backend-sql" :version "0.1.0")
(let ((store (rag-backend-sql:make-sql-vector-store
              :driver :sqlite3 :database-name "rag.sqlite")))
  (stack-rag:upsert store
                    (stack-rag:make-rag-chunk
                     :id "a:0" :text "alpha" :embedding #(1.0 0.0)))
  (stack-rag:query-store store #(1.0 0.0) :top-k 5)
  (rag-backend-sql:close-sql-vector-store store))
```

Postgres with pgvector. It uses `<=>` ANN search, and the score is `1 - distance`:

```lisp
(cl-repo:load-system "sql-backend-postgres" :version "0.1.0")
(cl-repo:load-system "rag-backend-pgvector" :version "0.1.0")
(let ((store (rag-backend-pgvector:make-pgvector-store
              :host "localhost" :database-name "postgres"
              :username "postgres" :password "postgres"
              :dimension 2)))
  (stack-rag:upsert store
                    (stack-rag:make-rag-chunk
                     :id "a:0" :text "alpha" :embedding #(1.0 0.0)))
  (stack-rag:query-store store #(1.0 0.0) :top-k 5)
  (rag-backend-pgvector:close-pgvector-store store))
```

A hybrid store combines dense vectors with Okapi BM25, fused by RRF or a linear mix. `retrieve` on protocol **0.1.1+** forwards the query text. The in-process BM25 index needs a re-ingest after a restart unless `:lexical-store` is persisted (`rag-backend-tsvector`).

```lisp
(cl-repo:load-system "rag-backend-hybrid" :version "0.1.1")
(let* ((dense (rag-backend-memory:make-memory-vector-store))
       (store (rag-backend-hybrid:make-hybrid-store :vector-store dense)))
  (stack-rag:upsert store
                    (stack-rag:make-rag-chunk
                     :id "a:0" :text "red apple" :embedding #(1.0 0.0)))
  (stack-rag:query-store store
                         (stack-rag:make-rag-query
                          :text "apple" :embedding #(1.0 0.0))
                         :top-k 5))
```

The default `rerank` is identity: it sorts by score, descending. Errors and their restarts:

- A missing store or embedder signals `rag-missing-backend`, with the restart `use-value`.
- On a dimension mismatch, `continue` skips the chunk and `use-value` supplies a vector.
- Unknown ids passed to `delete-ids` signal `rag-not-found`, with the restart `continue`.

## What not to do

- Don’t put RAG GFs on `llm-protocol`.
- Don’t treat conversation memory as this protocol. See [conversation.md](conversation.md).
- The cross-encoder default is token overlap. Pass `:score-fn` / `:batch-fn` for a real model. Neural SPLADE is `:encode-fn` on the sparse encoder.
