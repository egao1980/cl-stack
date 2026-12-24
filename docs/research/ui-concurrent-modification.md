# Concurrent modification: what open-source libraries offer, for `ui-protocol`

**Target:** the briefs [ui.md](../capabilities/ui.md) (open question 23) and [command.md](../capabilities/command.md).
**Question (user):** "concurrent modification features?", then: "Survey it".
**Issue:** [cl-stack#1057](https://github.com/egao1980/cl-stack/issues/1057)
**Date:** 2026-12-24
**Method:** two research passes over primary pages (project docs, repositories, release pages, RFCs), each given the brief's current rules and its constraints:
- sync engines: CRDT and OT libraries, server-authoritative mutation systems, presence primitives;
- the user-interface level: what frameworks, editors and applications show and do when several people, devices or agents work in the same state.

I checked two facts against the sources myself: Automerge's conflicts object (`getConflicts` returns the winner and the losers) and Payload's document lock (taken on edit, 300 s inactivity default, take-over notifies the first editor). The rest is as the passes reported it; items they could not confirm on a primary source are marked **(unverified)**. Nothing was built or run.

Follows [ui-oss-libraries.md](ui-oss-libraries.md). Constraints that stand (user, 2026-12-12): no local-first apps, no model replication in ui-protocol; state a view keeps while away is a local model, an overlay or proxy of the main one. Proposals are numbered **X1–X14**.

**Accepted (user, 2026-12-24):** all of X1–X14 (ui.md decision 25). With them the user gave a direction (decision 26): "use full power of Lisp, datalog, sat etc", "steer towards recomposable dynamic applications and AI agent interaction", "take into account that we have WASM compiler / DSL". How the proposals are built under that direction is in ui.md, [Concurrent modification](../capabilities/ui.md#concurrent-modification). It goes beyond this note in three places:
- a third stale rule, `:rebase`, and merging through a generic function, so §4's "client-side mutators replayed" is still not taken but its effect is had in the run, by speculation;
- selection problems (which suggestions to keep, which queued events still apply, which parts compose) go to sat-protocol;
- view-side logic can be a WebAssembly module compiled from the rules, only when needed ("use webassembly when needed only", "for example when UI is in browser").

The text below is the note as written before that answer.

---

## 1. What was read

| Group | Libraries and projects |
|-------|------------------------|
| **CRDT and OT** | Yjs 13.6.33 with y-protocols awareness, Hocuspocus 4.11.0 · Automerge 3.6.0 · Loro 1.21.2 · Diamond Types · json-joy 18.30.0 · ShareDB 9.0.0 |
| **Server-authoritative, optimistic clients** | Replicache 15.3.0 and Zero 1.13.0 · Convex · PowerSync · Electric · Figma's published multiplayer design · Linear's sync engine **(unverified, talks only)** |
| **Stores with sync** | TinyBase 10.1.0 · Jazz 2 beta · Triplit · InstantDB · Liveblocks 3.25.4 |
| **Presence** | Phoenix Presence and Tracker · Yjs awareness · InstantDB rooms |
| **Preconditions and merge** | HTTP `If-Match` (RFC 9110) · JSON Patch `test` (RFC 6902) · node-diff3 · Rails `lock_version` |
| **Frameworks** | Vaadin 25.4.1 (Collaboration Kit is deprecated, to be removed in Vaadin 26; shared signals replace it) · Phoenix LiveView · Turbo · Blazor Server |
| **Editors** | Zed 1.33.0 (collaboration and agent review) · VS Code 1.151.1 (merge editor; Live Share is closed) · Emacs (file locks, crdt.el 0.3.8) · Neovim 0.13.0 · instant.nvim · Jupyter collaboration 5.0.4 and jupyter-suggestions · tmux 3.8a |
| **Applications** | Etherpad · CryptPad · HedgeDoc · Excalidraw · OnlyOffice 10.0.0 (fast and strict modes) · Collabora Online · Nextcloud (files_lock) · NocoDB · Baserow · Grist · Payload 3.97.0 · Directus · Strapi |
| **Agents as collaborators** | Zed agent panel · Cline 4.1.30 · Aider 0.86.0 · AG-UI (shared state, interrupts) · prosemirror-suggest-changes 0.1.8 · GitHub suggestions |

Several of these are not open source in the strict sense (tldraw, Outline, Directus, Replicache, parts of NocoDB and Tiptap). They were read for what they show, and nothing here depends on them.

---

## 2. Where the design stands

One run owns one model. Every view and agent feeds one queue, in arrival order. That is a total order, and the field has a name for it: **server-authoritative**. Figma, Replicache, Zero, Convex, PowerSync and Linear all work this way and keep CRDTs, if at all, for text only.

**What a single queue gives up:**
- Character-level merging of text edited by two people at once, or edited offline. The default is last writer wins per field. Figma accepts the same: simultaneous edits to one text value do not merge.
- Unlimited offline work. A long-offline outbox mostly fails validation on return.
- Peer-to-peer sync and end-to-end encryption.
- Branching and merging of divergent models (Automerge, Loro).

**What it keeps:**
- No tombstones, vector clocks or garbage collection; schema changes are ordinary.
- Real validation and access control on every change. A CRDT system can only refuse a whole update; no library read has per-field write control inside a merged document.
- Exact attribution and a linear history from the commit log.
- Explicit refusal: Replicache and PowerSync have no "your write was rejected" signal at all; the brief already reports a refused event to the view.

**Already the same as the field:**

| The field does | The brief has |
|----------------|---------------|
| Figma discards incoming values that conflict with a client's unacknowledged edits | O11: ops wait behind unacknowledged input |
| Replicache numbers each client's mutations and the server records the last one seen; delivery is at most once | Event ids in the outbox |
| Phoenix Presence reports joins and leaves, several connections per person | `view-event` attach, away, back and detach |
| Zed guests are read-only until granted write; tmux `attach -r` | A view may be read-only by policy |
| tmux negotiates one window size for all clients; Neovim intersects UI capabilities | Not needed: geometry is per view, and a view class has its own tree |
| Zed, Cline and AG-UI ask a person before an agent acts | `:ask` in the access policy; `ui-action-needs-approval` |

---

## 3. Gaps and proposals

Arrival order settles *which* change wins. It says nothing about whether the person or agent who sent a change had seen the state it replaces. That is the gap, and most proposals below are about it.

### 3.1 Stale changes

- **X1. Say what the default is.** Add to the brief: changes are applied in arrival order; for one value, the last writer wins; nothing is merged. Stated plainly, as Baserow does ("the last person to save wins"), it stops being a surprise.
- **X2. A stale rule per handler.** A third declared rule beside the offline rule and the rate rule (O12). An event names the commit it was made against, so the run can tell whether the value it changes has changed since.
  - `:last-wins`: apply regardless. The default for a connected view.
  - `:if-unchanged`: apply only if the value the event changes is the one the sender saw; otherwise refuse it as stale and report the current value. This is JSON Patch's `test` and HTTP's `If-Match`, per field instead of per document.
  - Default `:if-unchanged` for value changes that waited in an outbox. Today a view that comes back after an hour silently overwrites what others did meanwhile, as long as the node and handler still exist.
  - Default `:if-unchanged` for agents: `ui-act` carries the commit of the agent's last read of that node, and a stale action signals `ui-not-actionable` with reason `:stale`. Zed refuses an agent's edit when the file changed since the agent read it, for the same reason.
- **X3. A result for every event.** The view learns, per event id, whether it was applied or refused and why (`:stale`, `:gone`, `:denied`, `:invalid`). Zero gives each mutation a server-side result; Replicache and PowerSync do not, and their users have to infer it. The commit acknowledgement from O11 carries it. Events sent as one group (a form's fields and its submit) are refused together when one of them is.
- **X4. Losers are kept, in the overlay.** When a view's change is refused, or its unsent value is overtaken, the value is not thrown away. Automerge is the one library that hands the application a conflict object with the losing values, and it is the right idea.
  - The view's local model (the overlay of decision 22) records, per value, the base it was made against, the local value and the current one.
  - The node shows it through a state beside `:invalid` (O7): `:conflict`, with the other value and who set it. The person keeps theirs (sent again with the new base), takes the other, or edits.
  - For text, base, mine and theirs are all known, so a three-way merge is possible. The stack has it: diff-protocol's `three-way-diff` returns the merged result and the conflicts as data, and `rebase-diff` moves a pending change onto a new base. No project read ships a per-field merge dialog for forms; this would be one.
  - This is also the answer to "a version check when an overlay is accepted": accepting an overlay is sending its changes under `:if-unchanged`.
- **X5. Positions name keys, never indexes.** An event that inserts, moves or drops (O16) refers to neighbours by key (`:before key`), and a move is one event carrying the new parent and the position. Then two people reordering one list cannot scramble it, and a stale move is detectable. Figma stores parent and position in one property for the same reason and rejects a move that would make a cycle. How the model stores the order (fractional indexes or a list) is the program's.

### 3.2 Seeing the others

Focus, selection and caret are view-local today, and nobody can see who else is there. Every collaborative application read shows at least some of it.

- **X6. Presence is view facts, opt-in.** A run started with presence sharing lets each view publish a small record: who (the principal's label, a colour), what it has focused (a key path), its selection in a collection, whether it is editing. Agents are views, so "the agent is working here" needs nothing more.
  - The record is ephemeral: not in the model, not in commits, gone on detach. A view that is away keeps its entry, marked away.
  - The program reads the records through a subscription, as it reads `view-event`.
  - Shape: Phoenix Presence (a key per person, one entry per connection, joins and leaves as diffs) and Yjs awareness (a state per client, a timeout, an empty state means gone).
- **X7. Showing presence is a UI overlay.** Decision 22 already lists it among the uses of an overlay ("an agent's highlight of what it is about to act on; annotations in a shared session"). The gallery gets the standard ones: a row of who is attached (Vaadin's avatar group), a named highlight on the field someone else has focused (Vaadin's collaboration binder, NocoDB's cell outlines), a marker where an agent is acting. The protocol adds no nodes for it.
- **X8. Attribution on commits.** Each op in a commit says which view and principal caused it. Other views can then mark a value that just changed under them and say who changed it (OnlyOffice highlights incoming changes; Baserow keeps a row history). The same log gives record and replay and "changed by" in the agent tree.
- **X9. Follow mode.** A view may follow another: it applies the leader's location (F13) and restoration record (F5) as they change. It is hand-off, continuously. It ends when the follower types or scrolls, which is Zed's rule. Following an agent is the same.

### 3.3 Claims

- **X10. Claims: advisory locks as facts.** Some applications prevent the conflict instead of resolving it: Payload locks a document when someone starts editing, OnlyOffice's strict mode locks the paragraph, Emacs locks the file.
  - A view or agent **claims** a key path, on focus or by a command. The claim is run state, like pending input: holder, time, the path.
  - It ends when the holder releases it, detaches, or has been inactive for a set time (Payload: 300 s by default). "Away is for ever" must not hold a claim for ever.
  - Another view may take it over; the displaced holder is told (Payload does this).
  - What a claim *means* is a rule, per the rules-and-logic rule: claims are facts, and the program's rules decide whether others see the part read-only, see a warning only (NocoDB chooses warning over locking), or are unaffected. "Held by this view" is a view fact, so one tree serves the holder and the others through `choose`.
  - The headless backend scripts it: claim, take over, expire.

### 3.4 Suggestions and agents

- **X11. A `:suggest` access level.** Between `:read` and `:act`. Actions from a view with `:suggest` go to an overlay instead of the model: pending changes with their author.
  - Others see each pending change beside the current value and keep or reject it, one at a time or all (Zed's review of agent edits per hunk; GitHub's suggestions; prosemirror-suggest-changes).
  - Keeping one sends it under `:if-unchanged` (X2), so a suggestion made against old state cannot overwrite newer work.
  - It serves agents first, and human reviewers the same way. No library read has "a proposed change awaiting approval" in its core; here it falls out of overlays and the access policy.
- **X12. Checkpoints.** Cline snapshots after every tool use and can compare and restore; Aider commits before and after its own edits. With O18's pair of state functions a checkpoint is the saved model at a commit. Proposal: when an agent with `:act` starts a turn the run takes a checkpoint, and a declared command restores it. The model is a value and messages are data, so there is nothing else to build.
- **X13. Approval requests expire and carry a schema.** AG-UI's interrupts have a response schema and an expiry, and a run cannot resume until each is answered. `ui-action-needs-approval` gains an expiry (the action is denied when it passes) and, for anything beyond approve or deny, a schema-protocol schema for the answer.

### 3.5 Testing

- **X14. A model of the protocol, checked.** The rules now interact: commits, acknowledgements, outboxes, stale rules, claims, take-over. Zed tests collaboration with several simulated clients on a seeded deterministic scheduler; the stack can go further with what it has.
  - A `defspec` of run, views and outbox (spec-protocol, emitted to Quint), with invariants: no event applied twice; a refused event is always reported; every view ends on the current commit; a claim has at most one holder.
  - Traces from the model replayed against `ui-protocol/headless` (spec-mbt-conformance).
  - A seeded random interleaving of several headless views as an ordinary Rove test.

---

## 4. Not taking

- **A replicated document model** (Yjs, Automerge, Loro) in the protocol. The constraint stands, and §2 says what it costs.
- **Client-side mutators replayed over new server state** (Replicache, Zero). They need the program's update function on the view's side. Where that is wanted it is a local worker with an overlay, which the brief has.
- **Hard locks enforced by the protocol.** X10's claims are facts for rules; a program that wants a hard lock writes the rule.
- **Per-user undo in ui-protocol.** Undo is the program's, and command-protocol has it as a later topic. The requirements to carry there: undo only your own changes (Yjs's undo manager tracks origins), and Figma's invariant that undoing several steps and redoing them all leaves the document as it was.
- **A shared screen** (Neovim's one grid for all clients, tmux's negotiated size). Views are independent; following (X9) is opt-in.

---

## 5. Open questions

1. *(closed: X2 accepted with these defaults.)*
2. *(closed: X4 accepted.)*
3. **Text edited by two people at once.** Three ways, not exclusive:
   - leave it at last writer wins, plus claims (X10) for long text;
   - a text input reports edits (insert and delete at a position, against a base commit) instead of whole values, and the run transforms them in arrival order. With one central queue this is the simple, server-side form of OT that ShareDB uses, and carets can then be anchored;
   - a canvas component that wraps a co-editing editor with its own sync (decision 13).
4. **X6:** is presence off by default and enabled per run, and may a person hide theirs?
5. **X10:** claim on focus by default for some nodes (a form, a long text), or only by explicit command?
6. **X11:** should `:suggest` be the default access for agents in windows a person is using, in place of `:read`?
7. **The same person on several devices:** should a view be told "active elsewhere", and may one view detach the others (tmux `attach -d`)? Presence (X6) gives the facts; this asks for the behaviour.
