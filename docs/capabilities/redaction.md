# redaction-protocol

**Status:** **shipped**. [`egao1980/redaction-protocol`](https://github.com/egao1980/redaction-protocol) OCI **0.1.0** (`stack-redaction`). Pure Lisp, no dependencies. Alpha.

One set of rules for what must not reach a log, an error text or a journal. Before, seven systems had their own ([#1357](https://github.com/egao1980/cl-stack/issues/1357)).

| Name | Use |
|---|---|
| `secret-key-p key &key patterns value` | does the key name a secret (`accessToken`, `X-Api-Key`, `DB_PASSWORD`) |
| `redact-text text &key patterns` | secrets in a text: JSON, `key=value`, headers, YAML, command lines, printed Lisp, XML, URLs |
| `redact-url url &key shown-parameters` | one URL: no user, password, parameter values or fragment |
| `redact-known-secrets text secrets` | secrets the caller knows, whole, cut or escaped |

- When a rule cannot tell, it redacts.
- Not found: a secret with nothing next to it that says so, Base64, `-pSECRET` as one word.
- Users: telemetry-protocol, log-protocol, task-protocol, http-protocol, redis-protocol, mq-backend-amqp, llm-protocol-openai, llm-protocol-anthropic, cl-stack-code.
- Demo: [`harness/redaction`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/redaction).
