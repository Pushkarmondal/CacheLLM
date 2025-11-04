# LLM Cache Proxy

A production-grade middleware that sits between chat UIs and LLM APIs to semantically cache responses, collapse inflight requests, and cut token spend by 60–80% while improving tail latency.

- Backend: Bun or Node.js with Express
- Data: PostgreSQL with Prisma and pgvector
- Cache: Redis for hot cache and inflight request deduplication
- Embeddings: Optional Python FastAPI using sentence-transformers
- Use cases: Customer chat, internal copilots, eval pipelines, API products

---

## Why this matters for startups

- Cost containment: Significant reduction in token spend by avoiding repeat or near-duplicate completions.
- Latency wins: Cached responses return in milliseconds, improving perceived performance and retention.
- Scales with usage: Semantic cache grows with your domain. Inflight dedupe prevents thundering herds during spikes.
- Production readiness: Observability hooks, schema-first design, and clean separation of concerns.

---

## The problem it solves

Modern LLM applications repeatedly send semantically similar prompts due to UI patterns like retries, slight edits, or template-based generation. Without a semantic cache, each request incurs full provider cost and latency. This proxy introduces a durable semantic cache and inflight deduplication layer that reduces redundant upstream calls, thereby lowering costs and improving tail latency while preserving answer quality.

---

## High-level architecture

Client or chat UI calls the proxy’s chat endpoint. The proxy normalizes the request, computes or fetches an embedding, and checks the semantic cache via pgvector. If a near-duplicate match within threshold is found and not expired, it returns a cached response. Otherwise, it coordinates inflight deduplication via Redis so only one upstream call proceeds. All interactions are logged to Postgres through Prisma. Optionally, a Python FastAPI service provides embeddings using sentence-transformers.

Key paths and services:

- API Proxy: A single chat endpoint compatible with common chat UIs and models.
- Semantic Cache: Similarity search over embeddings stored in Postgres via pgvector.
- Inflight Deduplication: Redis ensures only one equivalent concurrent request calls the provider.
- Logging and Metrics: Structured persistence in Postgres for cost and latency analysis.
- Embedding Service (optional): FastAPI microservice for consistent, controllable embeddings.

---

## Core components

- API Proxy layer (chat endpoint)
  - Accepts chat-style messages and model parameters.
  - Normalizes input, computes or requests an embedding, and performs semantic lookup.
  - Returns cached results when appropriate or forwards to the LLM provider on a miss.
  - Records metadata such as hit or miss, similarity, latency, and cost estimates.

- Semantic Cache using pgvector
  - Stores normalized prompts with embeddings, model context, and responses.
  - Uses approximate nearest neighbor search to find near-duplicate queries.
  - Employs configurable similarity thresholds and time-to-live policies.

- Logging layer via Prisma
  - Captures request context, token usage, latency, provider costs, and cache outcomes.
  - Enables per-tenant attribution and feature-level reporting.

- Optional Python embedding service
  - Wraps sentence-transformers models behind a simple HTTP API.
  - Enables cost control and privacy by avoiding provider-managed embeddings.

- Redis cache and coordination
  - Hot cache for recent responses to minimize database lookups.
  - Inflight request keys prevent duplicate concurrent calls for identical or equivalent payloads.

---

## Endpoint overview

- POST chat
  - Purpose: Proxy chat-style requests to the upstream LLM with semantic cache checks.
  - Typical request fields: messages, model configuration, user or tenant identifiers, and metadata.
  - Typical response fields: model and content, cache hit indicator, similarity, latency, token usage, cost and cost-saved estimates, and a cache key reference.

---

## Setup and local development

Prerequisites:

- Bun or Node.js LTS
- Prisma CLI
- PostgreSQL with the pgvector extension
- Redis

Steps:

1) Prepare environment variables for the provider API key, database URL, Redis URL, and embedding settings. Common variables include a Gemini API key, database URL for Postgres, Redis connection URL, embedding endpoint and model name, and similarity and TTL thresholds.
2) Install project dependencies using your JavaScript package manager.
3) Generate Prisma client and apply database migrations.
4) Start the proxy server in development mode and verify that the chat endpoint is reachable locally.

---

## Environment variables

- GEMINI API key or other provider keys for upstream LLM access
- Server port and Node environment mode
- Database URL for Postgres with appropriate credentials and schema
- Redis URL for caching and inflight request coordination
- Embedding service URL and model specification when using the Python microservice
- Similarity threshold to decide cache hits
- Cache time-to-live and inflight-deduplication TTL values
- Optional observability configuration such as log levels

---

## Schema overview

A primary cache table stores a cache key, a content hash, normalized prompt text, an embedding vector column using pgvector, the response text, model parameters, similarity metadata, token counts, cost estimates, timestamps, and an optional expiration time. Appropriate indexes should be configured for vector search, such as an approximate nearest neighbor index over the embedding column and an index on the expiration timestamp.

A logging table records each chat request and response, including whether the cache was hit or missed, similarity scores, end-to-end and provider latencies, token usage, costs, and cost savings. These logs are used for dashboards and cost attribution.

---

## How the request path works

1) The proxy normalizes incoming chat payloads into a consistent representation and constructs a cache key with relevant scoping information such as model and tenant.
2) An embedding is computed for the normalized prompt, either in-process or via the optional FastAPI service.
3) The proxy queries Postgres for nearest neighbors using the pgvector index.
4) If a neighbor is found within the configured similarity threshold and remains valid under TTL, the cached answer is returned.
5) Otherwise, Redis is used to coordinate inflight requests so only one caller triggers an upstream provider request while others await the result.
6) The upstream response is persisted into the cache table, logs are written, and hot cache entries in Redis are updated.
7) The proxy responds with structured metadata indicating cache status, similarity, latency, token usage, and cost savings.

---

## Performance metrics

- Cache hit rate over a sliding window
- Cost saved in provider currency, estimated from avoided calls and token usage
- End-to-end latency distribution including p50 and p95
- Provider latency as seen by the proxy
- Token usage broken down into prompt, completion, and total
- Drift indicators derived from similarity score distributions and match quality over time

---

## Redis usage

The system maintains a hot cache of recent responses in Redis for ultra-low-latency reads and reduces database load. It also uses short-lived keys to deduplicate inflight requests with equivalent payloads so that only one request reaches the upstream provider during concurrency spikes. After the winner request completes, the result is distributed to waiting callers and persisted for future hits.

---

## Optional embedding microservice

A Python FastAPI service provides HTTP endpoints for generating embeddings using sentence-transformers models. This design centralizes embedding configuration, ensures consistent outputs across multiple Node processes, and reduces dependency on provider-managed embedding APIs. It improves cost predictability and can be swapped or upgraded independently of the proxy.

---

## Configuration guidelines

- Choose a similarity threshold appropriate for your domain. Higher thresholds reduce false positives but lower hit rates.
- Set cache TTLs based on content volatility and business SLAs. Frequently changing content should have shorter TTLs.
- Include model parameters and safety settings in the cache key to keep entries coherent across configurations.
- Scope keys by tenant or user where isolation is required to prevent cross-tenant leakage.

---

## Security and multi-tenancy

- Gate the chat endpoint with authorization for internal services when appropriate.
- Enforce tenant isolation via key scoping and, if necessary, database row-level security.
- Avoid storing sensitive or personally identifiable content unless required for your use case. Consider hashing or partial redaction policies for prompts and responses.

---

## Production considerations

- Use a managed Postgres service with pgvector and tune approximate nearest neighbor index parameters for your scale.
- Horizontally scale the Node servers and use Redis clustering for resiliency.
- Configure timeouts, retries, and circuit breakers for upstream LLM providers.
- Emit structured logs and export metrics to your observability stack.
- Plan backups and vacuum settings suited to vector-heavy workloads and high write rates.

---

## Roadmap and future work

- Model drift handling via periodic re-embedding of cache entries when models change
- Adaptive TTL tuning based on hit frequency, freshness signals, and drift indicators
- Operational dashboard covering hit rate, cost saved, latency, and similarity distributions
- Provider multiplexing to route by cost and latency SLOs with automatic failover
- RAG-aware caching that incorporates retrieval context hashes into cache keys
- Streaming support with speculative cache checks and partial response handling

---

## Why this approach works

Semantic caching aligns with real-world prompt patterns where users and systems repeatedly issue near-duplicate requests. By combining vector search, inflight deduplication, and structured logging, teams achieve material cost savings, tighter latency distributions, and visibility into operational efficiency, all without major application changes.

---

## Contributing

Contributions are welcome. Please open an issue to discuss substantial changes before submitting a pull request. Include tests for behavioral changes and keep endpoints backward-compatible.

---

