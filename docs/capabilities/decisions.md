# Decisions: typed questions, probabilities back

**Status (2026-12-27):** published. `decision-protocol` 0.3.0, `decision-backend-http` 0.3.1, `eval-protocol` 0.4.0.

A decision model scores a fixed set of answers and returns a probability for each. It writes no text. `decision-protocol` is the API; rules that must hold go into [policy-protocol](logic.md), which can use the probabilities.

| Backend | Reaches | Images | Box | None outcome |
|---|---|---|---|---|
| `make-jev-decision-backend` | hosted Jev | yes | yes | no |
| `make-openai-decision-backend` | OpenAI Decisions (`gpt-6-luna`) | yes | no | no |
| `make-gemini-decision-backend` | Gemini Decisions (`gemini-decision-2`) | in the state | no | no |
| `make-http-decision-backend` | Kev, llama.cpp, any `/v1/systemone` server | by `:capabilities` | by `:capabilities` | by `:capabilities` |
| `decision-protocol/llm` | any llm-protocol backend with `:logprobs` | no | no | no |

```lisp
(stack-decision:decide backend
  '(:state "The parcel arrived crushed."
    :questions ((:type :noul :id :damaged :instructions "Is the item damaged?")
                (:type :choice :id :route :instructions "Next step?"
                 :criteria (:refund "Send the money back" :nothing "No action")))))
```

Run live on 2026-12-27: Gemini, OpenAI, Jev (with images and boxes), llama.cpp. Keys in a `.env` file: call `cl-stack-config:load-dotenv` first.

## Before you act on a probability

- The answer keeps the whole mass. `answer-confidence` says how peaked it is, not how often it is right.
- Pin a versioned model id. Probabilities move between versions, and an alias moves with them.
- Fit `fit-platt-map` or `fit-temperature` on labelled cases, check Brier and ECE on others, then set the threshold.
- `coherence-gap` and `decision-flip-rate` need no labels: does the model contradict itself, and does bundling questions change its answers?
- A missing probability is a `decision-schema-error`, never 0.

## Not covered

Audio, video and PDF input (Gemini takes them), thinking controls, evidence spans.

Demo: [`harness/decisions`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/decisions).
