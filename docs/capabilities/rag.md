# rag-protocol (P1)

**Status:** `rag-protocol` **0.1.3** (time / kind filters on `retrieve`), with memory / sql / pgvector **0.1.0**, hybrid **0.1.1**, tsvector / splade / cross-encoder **0.1.0** and text **0.2.0** (`block-tree-chunker`). Cookbook: [rag.md](../cookbooks/rag.md)

A CLOS protocol for retrieval-augmented generation: chunk, store, rerank, retrieve. It is its own protocol and is **not** stuffed into `llm-protocol`. Embeddings stay `embed` / `embed-query` on an `llm-backend`.

Conversation memory is a **different** protocol. See [conversation.md](../cookbooks/conversation.md).

---

## Prior art (intersection, not a clone)

| Source | Took | Left |
|--------|------|------|
| LlamaIndex / LangChain retrievers | `ingest` is chunk, embed, upsert. `retrieve` is embed, query, rerank. | Graph / agents / query engines |
| LangChain `RecursiveCharacterTextSplitter` | Size, overlap and a separator cascade | Token splitters, semantic chunkers |
| LangChain4j / Spring `VectorStore` | `upsert` / `delete-ids` / `query-store`. SQL persistence and pgvector ANN. | Pinecone / other hosted stores |
| Cross-encoders | The `rerank` generic function | `rag-backend-cross-encoder` (`:score-fn` / `:batch-fn`; the default is token overlap) |

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | `rag-vector-store` + `rag-chunker` + `rag-reranker` + `rag-pipeline` |
| **GFs** | `chunk` / `upsert` / `delete-ids` / `query-store` / `rerank` / `ingest` / `retrieve` / `analyze` / `fuse` / `encode-sparse` |
| **Embed** | Not here. The pipeline calls `llm-protocol:embed` / `embed-query`. The store takes float vectors. |
| **Types** | `rag-document` `rag-chunk` `rag-hit` `rag-query` |
| **Default rerank** | Identity: sort by score descending and truncate to `top-k`. |
| **Default chunker on ingest** | Protocol passthrough (one chunk per document) unless a `rag-chunker` is bound. |
| **In-tree mock** | `mock-vector-store` for protocol tests |
| **First store** | `rag-backend-memory`: brute-force cosine. The dimension is fixed on the first upsert. |
| **SQL store** | `rag-backend-sql`: persists via `sql-protocol`. Cosine is still computed in Lisp. |
| **pgvector store** | `rag-backend-pgvector`: `<=>` ANN, the text `'[1,0]'::vector` wire form, optional HNSW. |
| **Hybrid** | `rag-backend-hybrid`: Okapi BM25 plus RRF or linear fusion over a vector store. The lexical side persists via `:lexical-store`. |
| **FTS / sparse / CE** | `rag-backend-tsvector`, `rag-backend-splade`, `rag-backend-cross-encoder` |
| **First chunker** | `rag-backend-text`: a recursive character splitter (CL characters). |
| **Not here** | Conversation memory, token splitters, shipped BERT/CE weights |

---

## Protocol surface

Package nickname: `stack-rag`.

```lisp
(defclass rag-vector-store () ())
(defclass rag-chunker () ())
(defclass rag-reranker () ())
(defclass rag-pipeline () ())

(defgeneric chunk (chunker document &key size overlap))
(defgeneric upsert (store chunks))
(defgeneric delete-ids (store ids))
(defgeneric query-store (store query &key top-k filter))
(defgeneric rerank (reranker query hits &key top-k))
(defgeneric ingest (pipeline documents &key model dimensions))
(defgeneric retrieve (pipeline query &key top-k model dimensions))
(defgeneric analyze (analyzer text))
(defgeneric fuse (fusion hit-lists &key top-k))
(defgeneric encode-sparse (encoder text))
```

| Layer | Repo | OCI |
|-------|------|-----|
| Protocol + mock | [`egao1980/rag-protocol`](https://github.com/egao1980/rag-protocol) | **0.1.3** |
| Memory store | [`egao1980/rag-backend-memory`](https://github.com/egao1980/rag-backend-memory) | **0.1.0** |
| SQL store | [`egao1980/rag-backend-sql`](https://github.com/egao1980/rag-backend-sql) | **0.1.0** |
| pgvector store | [`egao1980/rag-backend-pgvector`](https://github.com/egao1980/rag-backend-pgvector) | **0.1.0** |
| Hybrid BM25 + RRF | [`egao1980/rag-backend-hybrid`](https://github.com/egao1980/rag-backend-hybrid) | **0.1.1** |
| Postgres FTS | [`egao1980/rag-backend-tsvector`](https://github.com/egao1980/rag-backend-tsvector) | **0.1.0** |
| Sparse / SPLADE | [`egao1980/rag-backend-splade`](https://github.com/egao1980/rag-backend-splade) | **0.1.0** |
| Cross-encoder | [`egao1980/rag-backend-cross-encoder`](https://github.com/egao1980/rag-backend-cross-encoder) | **0.1.0** |
| Text chunker | [`egao1980/rag-backend-text`](https://github.com/egao1980/rag-backend-text) | **0.2.0** |

Conditions, with their restarts:

- `rag-error`
- `rag-missing-backend` (`use-value`)
- `rag-dimension-mismatch` (`continue` / `use-value`)
- `rag-not-found` (`continue`)
