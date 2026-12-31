# cl-stack pins + channels

**Issues:** [#5](https://github.com/egao1980/cl-stack/issues/5) · [#19](https://github.com/egao1980/cl-stack/issues/19) · [#20](https://github.com/egao1980/cl-stack/issues/20) · [#21](https://github.com/egao1980/cl-stack/issues/21) · [#22](https://github.com/egao1980/cl-stack/issues/22)  
**Status:** the pin format and the channel policy are **locked** (#19/#20). The metapackage and its E2E test are `cl-stack/meta`, `pins/stable.pins` and the workflow **Metapackage E2E**

cl-stack is a **curated set** of systems, in the style of Anaconda. The systems live on `ghcr.io/egao1980/cl-systems` and are installed via [`cl-repository`](https://github.com/egao1980/cl-repository). A pin file lists which versions belong to the set. This hub documents the pin file. Resolution at run time is done by `cl-repository-client`.

Related: [overlays.md](overlays.md), [LICENSE-POLICY.md](LICENSE-POLICY.md).

---

## Pin file format (`cl-stack.pins`)

**Format:** an S-expression, in the same family as `cl-repo.lock`. There is one file per channel or profile.

```lisp
;;; cl-stack.pins — curated stack pin (hand-edited or released)
((:pin-format 1)
 (:channel :stable)                         ; or :edge — see Channels
 (:registry "https://ghcr.io" :namespace "egao1980/cl-systems")
 (:defaults
  :event-backend "event-backend-libuv"      ; Windows-primary default
  :http-backend "http-backend-dexador"      ; sync default
  :http-async-backend "http-backend-async"
  :ws-backend "ws-backend-websocket-driver")
 (:systems
  ;; name version &optional :digest "sha256:…"
  ("alexandria" "1.0.1")
  ("cffi" "677cabae64b181330a3bbbda9c11891a2a8edcdc")
  ("cl-idna" "0.1.0")
  ("quri" "0.7.1")
  ("http-protocol" "0.1.0")
  ("http-encoding-chipz" "0.1.1")
  ("http-backend-dexador" "0.1.0")
  ("http-backend-async" "0.1.0")
  ("event-protocol" "0.1.0")
  ("event-backend-libuv" "0.1.0")
  ("ws-protocol" "0.1.0")
  ("ws-backend-websocket-driver" "0.1.0")
  ("cl-stack-ssl" "3.5.9")
  ;; Unix-only second event backend — omit on Windows consumers
  ("event-backend-libev" "0.1.0" :platforms (:unix))))
```

### Rules

1. **Versions** are OCI tags under `ghcr.io/egao1980/cl-systems/<name>:<version>`.
2. The optional **`:digest`** pins the index or manifest digest, for reproducible CI. Prefer digests on `:stable`.
3. **`:platforms`** filters where a system is installed. The values are `:unix` (linux+darwin), `:windows`, or explicit os/arch lists. The default is all wave-1 platforms for that artifact.
4. **`:defaults`** are advisory, for facades and the metapackage. Apps still bind `*http-backend*` / `*event-backend*` themselves.
5. Pins **do not** replace native overlay selection. Overlays resolve via the cl-repository platform match ([overlays.md](overlays.md)).
6. **QUICKSTART parity:** a stable pin equals its `docs/QUICKSTART.md` row (bump both in the release PR), and `edge.pins` never lags `stable.pins`. `cl-stack/pins-test` (CI job **pins-unit**) checks both. A deliberate difference goes in `cl-stack:*quickstart-pin-exceptions*` with its reason ([#571](https://github.com/egao1980/cl-stack/issues/571)).
7. **Tags exist on GHCR:** pins-unit also asks GHCR for every `name:tag` in `stable.pins` and `edge.pins`. It uses `cl-stack:pins-missing-on-registry`, a batched manifest HEAD through the cl-repository client, which takes about 15 s. A missing tag fails the job and lists the tags GHCR does have for that name. A tag counts as missing only when its manifest is 404 twice in a row and the tag list lacks it too. Any other failure (401, 403, 429, 5xx, no connection) is asked again, and if it stays, the job fails with "registry unavailable, not a missing pin", the pins and the first failed request.

8. **Dependency minimums:** a pin is never below the `:version` floor another pin of the same file declares. pins-unit reads each pinned tag's `dev.common-lisp.system.depends-on.versioned` annotation (`ip-protocol@>=0.3.0,…`) through `cl-stack:pins-below-dependency-minimums` and fails on a pin under it, naming the dependent ([#1121](https://github.com/egao1980/cl-stack/issues/1121)). Pinned tags do not change, so a sibling publish cannot turn it red. Commit-tag pins are not compared.

9. **Stale pins:** `scripts/stale-pins.sh` lists every pin in `stable.pins` / `edge.pins`, and every QUICKSTART row with no pin, that is behind the newest version tag on GHCR (`name pinned -> newest (files)`, exit 1 when any). It calls `cl-stack:stale-pins` and needs only `cl-repo` on PATH. Run it before a release PR and bump what it lists, pins and QUICKSTART together. It is not a pins-unit check: a sibling publish would turn every open PR red ([#875](https://github.com/egao1980/cl-stack/issues/875)).

### Minimal / empty example

```lisp
;;; tests/fixtures/minimal.pins — smoke only
((:pin-format 1)
 (:channel :edge)
 (:registry "https://ghcr.io" :namespace "egao1980/cl-systems")
 (:defaults :event-backend "event-backend-libuv")
 (:systems
  ("alexandria" "1.0.1")
  ("event-protocol" "0.1.0")
  ("event-backend-libuv" "0.1.0")))
```

The release pins are [`pins/stable.pins`](../pins/stable.pins) and [`pins/edge.pins`](../pins/edge.pins). The smoke-test pin is [`pins/minimal.pins`](../pins/minimal.pins).

---

## Relationship to `cl-repo.lock`

| Artifact | Owner | Role |
|----------|-------|------|
| **`cl-stack.pins`** | cl-stack (this repo) | Curated **intent**: which systems and channels the stack endorses |
| **`cl-repo.lock`** | The app or CI (cl-repository-client) | The **resolved** install: digests, overlay digests, registry URLs |

Workflow:

1. Start from a published `cl-stack.pins` (stable or edge).
2. Call `cl-repo:add-registry` and install each pin entry (or use the future `cl-repo:restore-pins`).
3. The client writes or updates **`cl-repo.lock`** with concrete digests ([spec § Lockfile](https://github.com/egao1980/cl-repository/blob/main/docs/spec.md)).
4. Apps commit `cl-repo.lock` for bit-for-bit CI, and bump pins when they move channels.

Pins may list only roots. The lock expands the full graph. Digests in pins, when present, must match the lock after resolve.

Refresh the lock of this repo: delete `cl-repo.lock`, run `cl-repo sync`, then `cl-repo test cl-stack/pins-test --client-tree install`. An old lock fails there: the tests load the client's own systems, which need newer dependencies than it names.

---

## Channels: `stable` vs `edge`

In Anaconda terms, **stable** is the set of defaults users should get. **edge** is the newest stack commits that are still expected to install.

| | `:stable` | `:edge` |
|---|-----------|---------|
| **Tag policy** | Semver or known-good OCI tags, with digests | May track `latest` or moving minor tags |
| **When pins move** | With a milestone or release PR on cl-stack, plus a changelog blurb | Any time a sibling library publishes. The hub pin PR may lag by hours. |
| **Breakage** | Treated as a regression | Allowed if CI on the publishing library is green |
| **Default for metapackage (#21)** | **stable** | Opt-in profile |

### Versioning

- Library repos keep their own semver and git tags. These become the OCI `:version`.
- The hub **pin revision** is the git commit of `pins/*.pins` (or a dated `pins/stable-YYYY-MM-DD.pins`).
- To move stable, open a PR that updates the versions and digests. It requires a green OCI consumer smoke test (`cl-stack/oci-corpus` or its successor).

### What qlot / ocicl are for

| Tool | Use in cl-stack world |
|------|------------------------|
| **cl-repository** | The **default** for apps and CI: GHCR systems plus overlays |
| **qlot** | **Import and bootstrap only**: vendoring QL graphs into `cl-stack-systems/imports/*` for republishing, and local library development |
| **ocicl** | An optional alternate client. It is not the stack’s primary way to pin. |
| **`ros install`** | Not for project deps (MEMORY: cl-repository only) |

Never have both a fork **and** a `cl-stack-systems` import for the same library.

---

## Install sketch

```lisp
(asdf:load-system "cl-stack/pins")   ; hub checkout + cl-repository-client
(cl-stack:apply-pins #p"pins/stable.pins")
(asdf:load-system "cl-stack/meta")   ; umbrella over curated roots
```

To install a single root: `(cl-repo:load-system "cl-stack-http" :version "0.1.8")`.

The clean-container E2E test is the workflow **Metapackage E2E** (`scripts/ci-meta-*.lisp`).
