# mq-protocol (P2)

**Current (2026-12-26):** `mq-protocol` **0.3.0**, `mq-backend-amqp` **0.8.0**, `mq-backend-kafka` **0.2.4**.  
**Status:** **shipped**. The parts are [`egao1980/mq-protocol`](https://github.com/egao1980/mq-protocol) OCI **0.1.0** (`stack-mq`), [`mq-backend-amqp`](https://github.com/egao1980/mq-backend-amqp) **0.2.0** (RabbitMQ) and [`mq-backend-kafka`](https://github.com/egao1980/mq-backend-kafka) **0.2.1** (librdkafka). The live canary is [`mq-parity`](https://github.com/egao1980/mq-parity) **0.2.0**. It tests RabbitMQ and Redpanda / Kafka through the backends' own transports.

A CLOS protocol for message queues. The operations are `publish` / `poll-messages` / `ack` / `nack`, plus `subscribe` / `unsubscribe` and transactions. An `mq-message` carries a key, payload octets, headers, a delivery tag, a redelivered flag, an exchange and a topic. `mq-backend-capabilities` tells you what a backend supports.

| Python | cl-stack |
|---|---|
| `pika.BlockingConnection(ConnectionParameters(host, 5672, "/", PlainCredentials(u, p)))` | `mq-backend-amqp:with-amqp-backend (b :host :port :user :password :vhost)` |
| `pika.URLParameters("amqps://u:p@host/vhost")` | `:url "amqps://…"` (TLS goes through cl-stack-ssl. An IPv6 host loses its brackets, as in pika.) |
| `channel.queue_declare` / `exchange_declare` / `queue_bind` | `amqp-declare-queue` / `amqp-declare-exchange` / `amqp-bind-queue` (each waits for its `-Ok`) |
| `channel.basic_publish` / `basic_get` / `basic_ack` / `basic_nack` | `publish` / `poll-messages` / `ack` / `nack` |
| `channel.basic_consume(q, on_message_callback=f)` + `start_consuming()` | `subscribe b q f` (a dispatch thread calls `f`, acks after it), or `:dispatch :manual` + `amqp-start-consuming` |
| `connection.process_data_events(time_limit=t)` / `basic_cancel(tag)` | `amqp-process-events b :timeout t` / `unsubscribe b sub` |
| `confluent_kafka.Producer` + `Consumer({"group.id": g})` | `mq-backend-kafka:make-kafka-backend :bootstrap-servers :group-id :config` |
| `producer.flush()` / `consumer.commit(msg)` | `kafka-flush` / `ack` |

## Locked decisions

| Decision | Choice |
|----------|--------|
| **AMQP** | Pure Lisp AMQP 0-9-1. It does the handshake (SASL PLAIN) and negotiated heartbeats. Heartbeats use no background thread: every call ticks, and a broker that stays silent for two intervals fails the call with `amqp-transport-error`. The full method table is covered. A broker `Close` signals `amqp-connection-closed` / `amqp-channel-closed` with the reply code and text. The channel reopens on next use. |
| **AMQP delivery tags** | A broker channel close retires the tags that were handed out. An `ack` / `nack` of a delivery that is not outstanding sends nothing and signals `amqp-stale-delivery` (reason `:channel-closed` / `:settled` / `:other-connection` / `:no-ack`; restart `continue`). |
| **Kafka** | librdkafka 2.16.0, shipped as native overlays (linux amd64 / arm64, darwin arm64, windows amd64) and loaded at ASDF load by asdf-native. It uses consumer groups with `enable.auto.commit=false`. `ack` is a synchronous offset commit. `nack :requeue t` seeks back. |
| **Kafka rebalances** | The driver has its own rebalance callback (eager and cooperative). An `ack` / `nack` of a message from a partition this member lost commits nothing and signals `kafka-partition-revoked` (restart `continue`). |
| **Kafka threads** | `poll-messages` polls in slices of at most 200 ms and does not hold the session lock, so `ack` and `publish` on other threads do not wait for it. `close` stops a poll in progress (0.2.1). |
| **Delivery** | At-least-once on both. |
| **Push subscribe** | AMQP (0.5.0, [mq-backend-amqp#5](https://github.com/egao1980/mq-backend-amqp/issues/5)): `subscribe` with a handler starts one dispatch thread per backend (`:dispatch :manual`: `amqp-process-events` / `amqp-start-consuming`). Handlers run without the connection lock; the delivery is acked after the handler unless it settled it. A handler error is `amqp-handler-warning` + nack requeue (`:on-error :requeue`, default) or no requeue (`:reject`), or `amqp-handler-error` (`:signal`); restarts `requeue-delivery` / `reject-delivery` / `skip-delivery`. `unsubscribe` of the last handler, `amqp-stop-consuming` and `close` join the thread. A `nil` handler is a pull consumer. The Kafka driver is pull only (`subscribe-p nil`). |
| **Unsubscribe** | `(unsubscribe backend subscription)` (mq-protocol 0.3.0, [#6](https://github.com/egao1980/mq-protocol/issues/6)) → true, or `NIL` when the subscription is not active. Messages already delivered can still be acked or nacked. In memory: after the last subscriber the topic queues for `poll-messages` again. AMQP: `Basic.Cancel`; deliveries read and not dispatched are nacked with requeue, those of a no-ack consumer are the second value. A backend without it (Kafka) signals `mq-error` with `use-value` / `retry`. |
