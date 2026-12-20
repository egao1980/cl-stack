---
title: "Process review: how work moves through cl-stack"
date: 2026-12-20 09:00
tags: [process]
slug: process-review
---

cl-stack is about 500 public repositories, written almost entirely by coding agents and steered by one person. This is a review of the process that keeps that moving: what it is, what the numbers say, where it strains, and what to change next.

<!--more-->

## The process today

![How a change moves: first-party flow and the upstream path](images/process-flow.svg)

**One list.** Every open issue and pull request sits in one priority queue with a score. The score is computed from a few inputs (kind, layer, how many repositories depend on it, what it unblocks, effort), so two agents rank the same issue the same way. Work is taken from the top; the owner naming a task is the only override.

**No work without a claim.** An agent claims an item before it touches a repository. One lane (one agent session on one topic) per repository at a time. Anything else it finds is filed and ranked, not fixed in passing.

**Contract first for new things.** A new protocol or a feature with an open API starts with a written contract and failing tests. Fresh agents then implement it, and a script gives the verdict, not the agent that wrote the code.

**Pull requests are for tracking.** Nobody reviews them by hand. A PR merges when its checks are green, then the package is published to the OCI registry, then a demo runs against the published version. A lane that ends with an open PR, an unpublished merge or no demo is not done.

**Upstream is slower on purpose.** A failure in someone else's library gets a minimal reproduction on their unmodified code, a fix carried in our fork, and a draft. Nothing is posted until the owner approves the exact text, replies included. Projects that decline AI-written contributions get none.

## What the numbers say

Figures are from the [progress report of the same day](2026-12-20-progress.md).

| | |
|---|---|
| Queue items in public repositories | 2532, of which 1711 done |
| PRs merged in the last five weeks | 3260 |
| Open items by tier | 3 P0, 46 P1, 307 P2, 465 P3 |
| Upstream PRs since November | 77: 27 merged, 44 open, 6 closed |
| Upstream issues since November | 67: 17 closed, 50 open |

What works:

- **Throughput.** 400 to 1000 merged PRs a week since mid-November, with one person steering.
- **Ordering.** The open list is mostly low tier: three P0 and 46 P1 items against 772 at P2 and P3. Urgent work does get taken first.
- **Fix waves leave a record.** Lanes such as `core-readability` (67 items) and `wasm-3` (38) finished everything they claimed; each item names what it fixed.
- **Upstream acceptance.** Where maintainers answered, most PRs merged: chipz, dexador, Miser, Roswell, rove, ironclad.

## Where it strains

1. **The backlog grows faster than it closes.** Last week 956 issues were opened and 689 closed. Reviews and sweeps file issues faster than lanes clear them. 344 of the open items are low-tier follow-ups, which no lane will reach while bugs keep arriving.
2. **Claims go stale.** Seven items are in progress; some have been since a sweep was paused, and four of them are in one repository, against the one-lane-per-repository rule. A claim has no expiry and nothing reports its age.
3. **Paused work leaves debris.** Unfinished lanes leave worktrees, unposted drafts and work-in-progress branches behind. Resuming depends on notes rather than on the queue.
4. **Upstream review is the long pole.** 44 PRs wait for a maintainer; 13 are in one project and seven each in two others. Each review round needs a new draft and an approval, so the owner is the bottleneck exactly where patience matters most.
5. **The queue tool is slow at this size.** Listing 2600 items takes minutes; a session start that sweeps and lists pays that every time.
6. **The local toolchain is fragile.** While this site was built, a changed default Lisp in Roswell broke the package client, and the live Lisp image could not see the installed systems, so work fell back to batch runs. One machine setting stalled every tool above it.
7. **Progress was invisible.** State lived in the queue, in notes and in ledgers. There was no one place to see streams, throughput and upstream state. This site is the fix.

## Changes

| # | Change | Addresses |
|---|---|---|
| 1 | Stale-claim report: the sweep lists claims older than three days; the coordinator releases or resumes them | 2, 3 |
| 2 | Cap open follow-ups: batch P3 follow-ups older than 30 days into one item per repository, or close them | 1 |
| 3 | A "pause" step for lanes: push the branch, comment the state on the issue, release the claim, remove the worktree | 3 |
| 4 | Batch upstream rounds: one approval session a week over all pending drafts; at most five open PRs per upstream project | 4 |
| 5 | Cache the queue export once per session and let `list` filter it | 5 |
| 6 | A doctor script at session start: default Lisp, package client, live image | 6 |
| 7 | A progress report on this site every week, generated from GitHub | 7 |

The next review compares these against the reports in between.
