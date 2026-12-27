# Confinement (R4d, with H8a-1) — who may touch an area

**Repos:** [`egao1980/compute-protocol`](https://github.com/egao1980/compute-protocol) (nick `stack-compute`) · [`egao1980/supervisor-protocol`](https://github.com/egao1980/supervisor-protocol) · new [`egao1980/compute-backend-seatbelt`](https://github.com/egao1980/compute-backend-seatbelt) · new [`egao1980/compute-backend-landlock`](https://github.com/egao1980/compute-backend-landlock) · [`egao1980/process-protocol`](https://github.com/egao1980/process-protocol) / [`process-backend-uiop`](https://github.com/egao1980/process-backend-uiop) (R4d-3)
**Plan:** the harness plan (not public) "R4 detail" (the *who* concern, confinement backends table), row R4d, H8a ("OS-enforced death"), decisions 2026-11-20 #4 (plan-mode bash unconfined until R4d) and 2026-11-21 #1 (R4d confines spawns through the supervisor)
**Current (2026-12-08):** `compute-protocol` **0.5.0**, `compute-backend-podman` **0.3.0**, `compute-backend-seatbelt` **0.1.1**, `supervisor-protocol` **0.6.0**.

- compute-protocol 0.5.0:
  - The native backend runs through `process-protocol:run`. A timeout kills the process group, output is drained while the child runs, and `:env-mode` is `:merge` (default) or `:replace`.
  - `make-private-tmp` / `delete-private-tmp` are exported for confining backends.
  - The model decides a dangling symlink on its target and ignores case on case-insensitive volumes.
  - Suite 0.4.0 adds the laws `:dangling-symlink-escape`, `:secret-read-other-case` and `:stdout-captured`.  
**Status:** the **R4d split is locked** (team-solve runs, landed in order, below).

- Shipped: R4d-0 (compute-protocol 0.3.2, the confinement suite; supervisor-protocol 0.4.0), R4d-1 (compute-backend-seatbelt 0.1.0), R4d-2 (compute-backend-landlock 0.1.0).
- Open: R4d-3; **R4d-4a** (agent-tools 0.4.0, confined shell tools: [agent-tools#9](https://github.com/egao1980/agent-tools/pull/9), merge pending Windows CI).
- **R4d-4b** shipped in cl-stack-code 0.10.0 ([cl-stack-code#22](https://github.com/egao1980/cl-stack-code/pull/22)).
- Follow-ups: R4d-5 (host allowlists) and **R4d-6** (`:read-only-within`).
- Confining the area's Lisp image moved to **H5d** (2026-11-22).
- Windows is **R4e**, now Windows workloads through MXC and Windows Sandbox. AppContainer is rejected ([below](#beyond-r4d-windows-r4e-and-linux-workloads-r4g)).
- Implementation is via **team-solve**.

R4a–R4c give a plan its own **area** (a copy or clone of the project). Until now only the agent's own Lisp tools were jailed to it. The shell, the spawned Lisp image and anything they start could still write outside the area, read `~/.ssh` and reach the network ([cl-stack-code.md § H5a](cl-stack-code.md#h5a--locked), "The shell is not confined").

R4d closes that gap with **lightweight, kernel-enforced confinement of one command and its children**: the area is read-write, a policy covers everything else, the network is off and the environment is scrubbed. The kernel mechanism is a `compute-protocol` backend per OS. The supervisor runs a confined command as an ordinary unit, so plan-mode `bash` and the area's image become confined units.

---

## Prior art (intersection, not a clone)

| Source | Took | Left |
|--------|------|------|
| **Codex CLI** sandbox | macOS: a generated Seatbelt (SBPL) profile run through `/usr/bin/sandbox-exec`, `(deny default)` plus explicit allows. Linux: a helper applies the sandbox just before `exec` (now bubblewrap + seccomp, with Landlock as a legacy fallback, see the 2026-11-22 update). **Network off by default** in its workspace-write mode. Writable roots = the workspace (+ temp). Everything is readable. `.git`, `.codex`, `.agents` are read-only inside writable roots (R4d-6) | Sandbox modes as a user-facing setting (our policy is a value the caller builds) |
| **Claude Code** sandboxing / [`@anthropic-ai/sandbox-runtime`](https://github.com/anthropic-experimental/sandbox-runtime) | Seatbelt on macOS, **bubblewrap** on Linux. Write = the working directory, read = everywhere except a deny list. Network goes only through a proxy outside the sandbox that enforces an allowed-domain list (the sandbox may only reach the proxy's port on loopback). Children inherit | The domain-filtering proxy itself (R4d ships `:none` / `:allow` / port rules; host allowlists are R4d-5, see "Not in R4d"). Its fallback to running **unsandboxed** when the sandbox is unavailable unless `failIfUnavailable` is set (we always fail closed) |
| **Cursor** agent sandboxing | Seatbelt / Landlock-style confinement of agent shells. `.git/hooks`, `.git/config`, `.cursor` are read-only inside the workspace (R4d-6). **Sandbox-aware tools**: the tool description states the policy and a blocked result says it was the sandbox (Cursor reports 40% fewer approval stops). These are in R4d-4a | Its product settings UI |
| **Gemini CLI** sandbox | Seatbelt profiles on macOS, a container (Docker / Podman) option elsewhere; proxy-based network allowlists | Container-first defaults on Linux |
| bubblewrap / Flatpak | `--ro-bind / /`, `--bind area area`, `--tmpfs` over denied dirs, `--unshare-net`, `--unshare-pid --die-with-parent` (kernel kills the whole pid namespace with its init) | setuid bwrap |
| Landlock docs (kernel ≥ 5.13) | ABI ladder: v1 fs, v2 `REFER` (cross-dir rename/link), v3 `TRUNCATE`, v4 TCP bind/connect, v5 ioctl, v6 scoped signals / abstract sockets; best effort = use what the running ABI has, report the rest | — |
| cl-stack | `compute-protocol` 0.2 `sandbox-spec` (`:network` `:none`/`:allow`/policy, limits, `sandbox-denied`), trusted-only native backend; `supervisor-protocol` 0.3 executor GFs; `process-protocol` 0.4 `:env-mode :replace`, `:process-group t` | — |

**Prior-art update (2026-11-22).**

| Finding | What it means here |
|---------|--------------------|
| Codex on Linux moved from Landlock to **bubblewrap + seccomp**, keeping Landlock as a legacy fallback, because distros disable unprivileged user namespaces | Matches R4d-2's order (bwrap first, the Landlock trampoline second, Landlock + seccomp when namespaces are off) |
| Claude Code falls back to running **unsandboxed** unless `failIfUnavailable` is set | We stay **fail closed** (`confinement-unavailable`; plan mode asks before each `bash`) |
| Every product that allows network does it through a **domain-filtering proxy** the sandbox reaches on loopback | Our planned host-allowlist rung, R4d-5 |
| Codex (`.git`, `.codex`, `.agents`) and Cursor (`.git/hooks`, `.git/config`, `.cursor`) keep paths inside writable roots read-only | R4d-6 `:read-only-within`: hooks written into an area's `.git` could run at apply time |
| Cursor's sandbox-aware tools cut approval stops by 40% | In R4d-4a: the tool description states the policy, blocked results carry a `[sandbox: …]` note |

Sources: [Inside the Codex sandbox](https://openai.com/index/inside-the-codex-sandbox/), [Building the Codex Windows sandbox](https://openai.com/index/building-codex-windows-sandbox/), [Claude Code sandboxing](https://code.claude.com/docs/en/sandboxing), [Cursor: agent sandboxing](https://cursor.com/blog/agent-sandboxing), [Gemini CLI sandbox](https://geminicli.com/docs/cli/sandbox/).

**Locally verified (macOS 26, 2026-11-21):** `sandbox-exec -p` with `(deny file-write* (require-not (subpath AREA)))`, `(deny file-read* (subpath SECRETS))`, `(deny network*)` denies all of these: a write outside, a read of the secrets dir, a write through a symlink out of the area, `ln` of an outside file into the area, `mv` out of and into the area, a child's write outside, and a loopback connect. Writes in the area succeed. Seatbelt sees physical paths: `/tmp` must be written `/private/tmp`.

---

## The split (locked; each its own team-solve run, landed in this order)

| Run | Repo · version | Delivers | Verdict |
|-----|----------------|----------|---------|
| **R4d-0a** | compute-protocol **0.3.0** | `confinement` value, capability query, `check-confinement`, `confine-command` → `confined-launch`, `run-confined`, the reference model `confinement-decide`, `model-confinement-backend`, and the reusable **`compute-protocol/confinement-suite`** with its probe program | its tests (below) |
| **R4d-0b** | supervisor-protocol **0.4.0** (needs compute-protocol 0.3.0 **published** first) | `compute-executor`: a unit launched through a confining backend; `start-unit :confinement`; unit files record it | its tests |
| **R4d-1** | **new** compute-backend-seatbelt 0.1.0 | macOS: generated SBPL profile, `sandbox-exec` through process-protocol | `run-confinement-suite` → no failures on `macos-latest` |
| **R4d-2** | **new** compute-backend-landlock 0.1.0 | Linux: Landlock via `syscall`, seccomp network fallback, user + mount (+ net, pid) namespaces, bubblewrap when installed | the suite on ubuntu-24.04 in three CI jobs (below) |
| **R4d-3** (= H8a-1 death) | process-protocol 0.5.0, process-backend-uiop 0.4.0, supervisor-protocol 0.5.0 | kernel-enforced child death: Linux `PR_SET_PDEATHSIG` + `PR_SET_CHILD_SUBREAPER`, Windows `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`, macOS kqueue `NOTE_EXIT` exit notices; a capability query; the sweep stays the fallback | SIGKILL of the harness leaves no unit process alive where the capability is T |
| **R4d-4a** | agent-tools **0.4.0** ([agent-tools#9](https://github.com/egao1980/agent-tools/pull/9), merge pending Windows CI) | confined shell tools (`make-shell-tools :confinement :compute-backend`); sandbox-aware descriptions and `[sandbox: …]` notes | its tests |
| **R4d-4b** | cl-stack-code minor | plan mode confines `bash` / `job_input`; decision 2026-11-20 #4 ends | the R4d row: a write outside the area and network access are denied |
| R4d-5 (follow-up) | compute-protocol + a proxy on http-backend-async | host allowlists (`:network-hosts`) through a loopback domain-filtering proxy | the suite's `:network-hosts` cases |
| **R4d-6** (follow-up) | compute-protocol minor, both backends | `:read-only-within`: paths inside writable roots that stay read-only ([below](#r4d-6--read-only-within-follow-up)) | new suite cases |

R4d-1, R4d-2 and R4d-3 are independent of each other once R4d-0a is published. R4d-4b needs R4d-4a, R4d-0b and at least one backend. **The area's Lisp image is not confined in R4d-4** (2026-11-22): cl-stack-code refuses `--lisp-image` in plan mode until image projections exist, so confining it moves to **H5d**.

---

## Decisions (locked, all runs)

| Decision | Choice |
|----------|--------|
| **Unit of confinement** | One command and **everything it starts**. Children inherit, and there is no escape by `fork`, `exec`, `setsid` or double fork. It is not a container: same uid, same kernel, same host filesystem view minus the policy. Untrusted Lisp images and full isolation stay `compute-backend-podman` (R4g-2) |
| **Shape: a value + a launch** | A `confinement` is an immutable policy value. A backend never runs anything itself: `confine-command backend confinement argv` → a `confined-launch` (argv, **complete** environment, start directory, private temp dir) that **any launcher** runs. The launchers are `run-confined` (process-protocol `run`), the supervisor's `compute-executor` (`launch`) and agent-tools' pty. So pipes, ptys, unit logs, stop/kill trees and the H8 machinery are reused unchanged. A mechanism that is "a prefix argv" (`sandbox-exec -p …`, `bwrap …`, a Landlock trampoline) fits without special cases |
| **Policy defaults** | **Network off** (`:none`). **Writes only** under `:writable` (the area), the launch's private temp dir and `/dev/null`-like devices (`+device-paths+`). **Reads**: `:read :all` minus `:deny-read`. `:deny-read` defaults to the credential locations `+default-deny-read+` under `$HOME` (`.ssh/ .aws/ .gnupg/ .netrc .config/gh/ .docker/ .kube/ .azure/ .config/gcloud/ .npmrc .pypirc .git-credentials`), which is the Codex / Claude Code default. `:read :system` (only the writable/readable paths, `system-read-paths` and the running Lisp's runtime) is the strict option. **Environment scrubbed** to `+default-env-allow+` (`HOME LANG LC_* LOGNAME PATH SHELL TERM TZ USER`, plus the names a Windows process needs to start); `:env` adds back. **Private `TMPDIR`** (`:tmp :private`, a fresh `stack-compute-<16 hex>/`, removed on release) |
| **Fail closed** | Every feature a confinement needs (`confinement-requirements`) must be in the backend's `confinement-features`, else `confinement-unsupported` (a `sandbox-denied`; slot `missing`; restart `use-value` with another confinement, checked again). A backend that cannot confine on this machine → `confinement-unavailable` (reason string). There is never a silent unconfined run. The native backend has no features |
| **Features** | `+confinement-features+` = `:filesystem :read-system :deny-read :network-none :network-allow :network-ports :network-hosts :cpu-limit :memory-limit :file-size-limit :process-limit :terminal`. `:terminal` (0.7.0) = the launch may open one named terminal, the pty made for it (`confine-command :terminal`); Seatbelt has it, Landlock does not. `:deny-read` = subtracting from read-all (needs Seatbelt or a mount namespace; plain Landlock cannot subtract). `:network-ports` = a policy whose rules all have host `"*"` (Landlock ABI ≥ 4, Seatbelt `remote ip "*:PORT"`). `:network-hosts` = host rules (needs the proxy, not in R4d). Wall-clock is the launcher's job (`run-confined`, supervisor stop), never a backend feature |
| **Paths are physical** | `resolve-confinement` / `physical-path` resolve every symlink of the longest existing prefix, then `..` (macOS `/tmp` → `/private/tmp`). Kernel mechanisms see physical paths, and so does the model. A writable entry must be an existing directory (`invalid-confinement :writable`) |
| **Deny wins** | Under `:deny-read` → no read and no write, even inside `:writable` |
| **The model is the oracle** | `confinement-decide` is the reference decision (`:read`/`:write` a path, `:connect` host+port). `model-confinement-backend` runs argv unchanged (it is **not a sandbox**) and its in-process suite probe decides with the model. Real backends must give the same effects as the model on the suite |
| **The suite** | `compute-protocol/confinement-suite` (SBCL; package `stack-compute-suite`): `run-confinement-suite backend &key cases root` → `(values failures ran skipped)`. There are 21 cases, each on a fresh fixture (`area/` writable, `ro/` readable, `outside/victim`, `secrets/token` deny-read, a loopback listener). The cases: area writes and tree ops allowed; create / modify / delete outside denied; read-only file not writable but readable; secrets unreadable; read-all vs read-system; network denied (`:none`) and allowed (`:allow`); **children inherit**; escapes by **symlink**, **`..`**, **hardlink**, **rename out**, **rename in** denied; environment scrubbed; private `TMPDIR` writable and gone after release; start directory = the area. Laws are about **effects** (the victim file is unchanged, nothing appeared outside), not error codes. A case needing a feature the backend lacks is **skipped**, never failed. A backend without `:network-none`, or with neither `:deny-read` nor `:read-system`, signals `confinement-unsupported`. The probe is this SBCL with `--script` (`sb-posix`, `sb-bsd-sockets` only): ops in on stdin, results out on stdout. `suite-confinement` lists the probe program's own file (not its directory) as readable, so it runs under `:read :system` (runtime, core and contribs come from `system-read-paths`; compute-protocol 0.3.1, #4). An unconfined backend that lies about its features fails exactly the 13 deny cases. That is the suite's own test |
| **Supervisor integration** | `compute-executor` is a `process-executor` subclass: `confine-command` of the unit's command (`:directory` = `unit-cwd`, `:env` = `unit-env` added after the scrub), then `pp:launch` of the launch argv with `:env-mode :replace`, `:process-group t`, octet pipes. Stop / wait / input / pumps / logs are unchanged. `executor-release` releases the launch after the tree is gone. Every (re)launch is a new launch. `start-unit … :confinement c` routes to it (`make-supervisor :compute-executor`). Refusals are `unit-start-error` whose cause is the compute condition, with nothing registered and no id used. Unit files gain `:confinement` (`confinement-summary`) and `:compute-backend`; the format stays 1. Kind for plan-mode bash: `:shell-job` |
| **Native access** | CFFI or `sb-alien` into libc / system libraries, loaded at ASDF load (absolute paths). **No custom C library.** `sandbox-exec`, `bwrap`, `setpriv` run through process-protocol |
| **Packaging** | One repo per mechanism, CI per OS. compute-protocol stays pure Lisp. It gains a `process-protocol` dependency for `run-confined` and is still tested on ABCL / ECL / CCL. The suite system is SBCL-only |

---

## R4d-0a — compute-protocol 0.3.0 (contract)

Branch `agent/r4d0-contract-7c02`, draft PR. Stubs: `%r4d0-pending` (`src/confinement.lisp`, `src/suite/*.lisp`).

**Given:** conditions (`invalid-confinement` field/value, `confinement-unsupported` backend/missing, `confinement-unavailable` backend/reason), constants, the `confinement` class + readers + `make-confinement` with its validation + `default-deny-read`, `sandbox-spec :confinement`, `confining-backend`, `confinement-features` / `confinement-supports-p` / `confinement-available-p` / `backend-confine-argv` GFs, `model-confinement-backend` (features, availability, argv + `STACK_COMPUTE_CONFINEMENT=model`), the `confined-launch` class + readers, `with-confined-launch`; in the suite: the case table, `case-requirements`, the probe vocabulary, the fixture class + readers, `with-suite-fixture`, `probe-program-pathname`, `probe-command`.
**Stubbed:** `confinement-requirements`, `check-confinement`, `physical-path`, `resolve-confinement`, `system-read-paths`, `confinement-decide`, `image-environment`, `confinement-environment`, `confinement-summary`, `confine-command`, `release-confined-launch`, `run-confined`, `run-sandboxed` on `confining-backend`; `make-suite-fixture`, `release-suite-fixture`, `suite-confinement`, `run-confinement-suite`, both `confinement-probe` methods, the body of `probe-program.lisp`.

```lisp
;; value
(make-confinement &key writable readable (read :all) (deny-read :default) (network :none)
                       (env-mode :scrub) (env-allow +default-env-allow+) env (tmp :private)
                       cpu-limit memory-limit file-size-limit process-limit wall-clock)
confinement-p confinement-{writable readable read deny-read network env-mode env-allow env tmp
                           cpu-limit memory-limit file-size-limit process-limit wall-clock}
(default-deny-read &optional home)  +confinement-features+ +default-env-allow+ +default-deny-read+ +device-paths+
;; backends
confining-backend  (confinement-features b) (confinement-supports-p b f) (confinement-available-p b) → (values ok reason)
(backend-confine-argv b resolved-confinement argv directory tmp) → (values argv extra-env cleanups)
model-confinement-backend (make-model-confinement-backend &key features) model-backend-features
;; policy
(confinement-requirements c) (check-confinement b c) → c | signals
(physical-path p) (resolve-confinement c) (system-read-paths)
(confinement-decide c op target &key tmp) → :allow | :deny      ; op :read :write :connect
(image-environment) (confinement-environment c &key base extra tmp) → sorted alist
(confinement-summary c) → printable plist
;; launches
(confine-command b c argv &key directory env terminal) → confined-launch   ; TERMINAL: a device name, 0.7.0
confined-launch-{backend confinement argv env directory tmp released-p}
(release-confined-launch l) → T once, then NIL   (with-confined-launch (l b c argv &rest keys) &body)
(run-confined b c argv &key directory env input wall-clock) → sandbox-result | NIL (abort-execution)
;; suite (compute-protocol/confinement-suite, SBCL)
(run-confinement-suite b &key cases root) → (values failures ran skipped)
(confinement-probe b c ops &key directory)  +suite-cases+ +probe-operations+ (suite-case-names) (case-requirements name)
(make-suite-fixture &key root) (release-suite-fixture f) (with-suite-fixture (f) …) fixture-{root area readonly outside secrets port}
(suite-confinement f b &key read network) (probe-program-pathname) (probe-command)
```

**Contract (tests):** `compute-protocol/tests` (Rove), 121 cases (18 existing + 103 new):

| File | Covers |
|------|--------|
| `confinement-test` | defaults (network off, scrub, private tmp, default deny-read), constants, 15 parametrized rejections naming the field, policies and limits, `sandbox-spec :confinement`, capabilities (model all, native none), **requirements** (8 rows), **check** (accept, `missing` in order, `use-value` replaces and re-checks, unavailable ×2), **physical paths** (symlinked dir, `..` after the symlink, missing tail, macOS `/private/tmp`), resolve (idempotent, missing / file writable refused), `system-read-paths` (includes `/usr/`, `/System/`, the SBCL runtime dir), **decide** (15 path rows: symlink, `..`, deny-inside-writable, read-system sibling …; tmp and devices; 6 connect rows), **environment** (6 rows: scrub, inherit, overrides / unset, extra last, `TMPDIR`, prefix pattern), `image-environment`, summary round-trips |
| `launch-test` | launch from the model (argv, backend env, default directory, private tmp physical under the system temp dir, resolved confinement), scrub, backend env added last, `:tmp :shared`/`:none`, start directory rules (`invalid-confinement :directory`), no writable → start in tmp, **refusal before anything is created**, release once / cleanups in order / a failing cleanup does not stop the next, `with-confined-launch` on a non-local exit; `run-confined` (exit code, stdout, stderr, env, pwd; the image's variables scrubbed; stdin; **wall-clock** → `sandbox-timeout` + `abort-execution`, killed in time, released; unavailable backend); `run-sandboxed` on a confining backend |
| `suite-test` (SBCL) | case table, fixture layout and release, `suite-confinement` (deny-read vs read-system base; no read policy → refused), **the probe program through an unconfined backend** (all 12 op kinds), the model's in-process probe, **the model keeps every law**, unsupported features skip the right cases (2 rows), no `:network-none` → refused, **an unconfined backend fails exactly the 13 deny laws**, subsets, environment restored, unavailable backend |

Locally (macOS, stubs, SBCL 2.4.11): 39 pass (18 existing + 21 on given code), 82 fail, every failure on `%r4d0-pending`. The systems load with no warnings of their own. The only warnings are trivial-garbage's `.asd` and ASDF's recursive-operate notice, as on main.

## R4d-0b — supervisor-protocol 0.4.0 (contract)

Branch `agent/r4d0-contract-7c02`, draft PR. It depends on `(:version "compute-protocol" "0.3.0")`, so CI goes green only after R4d-0a is merged and published. Stubs: `%r4d0-pending` (`src/confine.lisp`).

**Given:** `compute-executor` + `make-compute-executor &key compute-backend confinement backend` (a non-confining backend → `supervisor-error`), readers, `executor-supports-p … :confined`, `make-supervisor :compute-executor` / `supervisor-compute-executor`, `start-unit :confinement` (stored as `unit-confinement`), `unit-confined-p`, the unit-file hook.

**Stubbed:** `%confined-executor` (routing + refusals), `executor-launch` / `executor-release` on `compute-executor`, `unit-confined-launch`, `%unit-file-confinement`. Non-confined units never reach a stub.

**Contract (tests):** `tests/confine-test.lisp`, 17 new cases (311 in all). They cover:

- construction, the supervisor slot, unconfined units unchanged;
- **a confined unit's child sees the backend env, the confinement env, the unit env, not the image's other variables, a private `TMPDIR` and the area as cwd**;
- `unit-cwd` honoured;
- **the private dir lives exactly as long as the launch**;
- the launch argv is what runs (a wrapping backend);
- the executor's default confinement;
- **a restart is a new launch with a new tmp, both released**;
- 5 parametrized start errors (nothing registered);
- a backend refusal is a `unit-start-error` caused by `confinement-unsupported` with no id consumed;
- the unit file's `:confinement` / `:compute-backend` (format 1);
- stdin / stdout through a confined unit.

Locally (macOS, stubs, compute-protocol worktree on the registry): 294 pass, 2 skip, 15 fail (all new, all on `%r4d0-pending`).

---

## R4d-1 — compute-backend-seatbelt (macOS), locked

| Decision | Choice |
|----------|--------|
| **Mechanism** | `sandbox-exec -p <profile> -- argv`. The profile is passed inline; a temp file is used only if argv length limits bite, and the launch cleanup removes it. `/usr/bin/sandbox-exec` absolute; missing → `confinement-unavailable`. Apple has deprecated it, but it is still what Codex and Claude Code ship. The `sandbox_init` API is the same engine and needs no extra process. It was rejected for 0.1.0 because it would confine the harness itself |
| **Profile** | `(version 1) (deny default)` + an explicit allow list (Codex-derived base: `process-exec`, `process-fork`, `signal (target same-sandbox)`, `sysctl-read`, `mach-lookup` for the services a shell and SBCL need, `file-ioctl` on ttys, `pseudo-tty`). Files: `:read :all` → `(allow file-read*)` then `(deny file-read* file-write* (subpath D))` per deny-read entry; `:read :system` → `(allow file-read* (subpath P))` per system/readable/writable path + `(allow file-read-metadata)` on ancestors (path lookups). Writes: `(allow file-write* (subpath W))` per writable + tmp + `(literal "/dev/null")`…. Network: `:none` → nothing allowed (default deny); `:allow` → `(allow network*)`; ports → `(allow network-outbound (remote ip "*:PORT"))` + DNS via `mach-lookup` for mDNSResponder only if a policy has `dns`. All paths are physical, and strings are escaped for SBPL |
| **Limits** | `:cpu-limit :file-size-limit :process-limit` via `ulimit` in a `/bin/sh -c 'ulimit …; exec "$@"'` prefix inside the sandbox. `:memory-limit` is **not** offered (macOS ignores `RLIMIT_AS`) |
| **Features** | `:filesystem :read-system :deny-read :network-none :network-allow :network-ports :cpu-limit :file-size-limit :process-limit` on macOS; none elsewhere (`confinement-available-p` → NIL "not macOS") |
| **Tests / CI** | `run-confinement-suite` → no failures and `:network-hosts`/`:memory-limit` cases absent from `ran`. Profile golden tests (pure function `seatbelt-profile resolved-confinement tmp` → string). An SBCL image spawned confined in the area loads a system from the area and **cannot read the real project** (`:read :system`). Canned `test-system.yml`. The suite runs on `macos-latest`; Linux / Windows load and skip |

## R4d-2 — compute-backend-landlock (Linux), locked

| Decision | Choice |
|----------|--------|
| **Mechanisms, best first** | (1) **bubblewrap** when `bwrap` is on PATH and user namespaces work: `--ro-bind / /` (read-all) or binds of the read set (read-system), `--bind W W` per writable + tmp, `--tmpfs D` / `--ro-bind /dev/null F` over deny-read entries, `--dev /dev`, `--proc /proc`, `--unshare-net` for `:none`, `--unshare-pid --die-with-parent`, `--new-session`. (2) **Landlock trampoline** otherwise: the argv is prefixed with this SBCL running `--script landlock-exec.lisp` (shipped in the repo, `sb-alien` only), which sets `PR_SET_NO_NEW_PRIVS`, builds a ruleset for the running ABI (`landlock_create_ruleset` 444 / `add_rule` 445 / `restrict_self` 446, same numbers on x86-64 and arm64), `setrlimit`s, the network rule, then `execv`s the command. Codex's helper does the same in Rust. Ours is Lisp, so no custom native library |
| **Network** | `:none`: a network namespace (bwrap, or `unshare(CLONE_NEWUSER\|CLONE_NEWNET)` in the trampoline when user namespaces work), else a **seccomp** filter denying `socket(AF_INET/AF_INET6/AF_PACKET)` (Codex's approach; works without namespaces). `:network-ports`: Landlock ABI ≥ 4 TCP connect rules + the seccomp filter for UDP. `:allow`: nothing |
| **Read policy** | `:read-system` always (Landlock allow-list). `:deny-read` (subtract from read-all) only with a mount namespace (bwrap or the trampoline's `unshare(CLONE_NEWNS)` + tmpfs over the entries). Without one the feature is absent and `check-confinement` refuses: never "read-all and hope" |
| **ABI** | Probed once (`landlock_create_ruleset(NULL, 0, LANDLOCK_CREATE_RULESET_VERSION)`); `landlock-abi` exported. ABI < 2 → no cross-directory rename/link at all (safe: the hardlink/rename laws hold by refusal). ABI 0 / ENOSYS / EOPNOTSUPP and no bwrap → `confinement-unavailable` |
| **Trampoline hazards (must be tested)** | `unshare(CLONE_NEWUSER)` needs a single-threaded process: the trampoline checks `/proc/self/task` and refuses with a clear error, so nothing is half-applied. The trampoline's own reads (runtime, core, script) are inside the read set |
| **Shared temp vs deny-read (amended 2026-11-21)** | `:tmp :shared` makes the system temp directory a granted write path (a Landlock rule with every right; a bwrap `--bind`). A `:deny-read` entry inside it overlaps that grant, so **deny wins** (locked decision above) applies: the entry is masked (`--tmpfs` / `--ro-bind /dev/null`, or the trampoline's mount-namespace masks). Without user namespaces the trampoline plan signals `confinement-unsupported` with `:missing (:deny-read)`: fail closed, never planned with the entry readable or writable |
| **Merged /usr under `:read :system` (bwrap, amended 2026-11-21)** | `system-read-paths` yields physical directories, so on merged-/usr hosts (ubuntu-24.04: `/bin` `/sbin` `/lib` `/lib64` → `usr/…`) bwrap's new root would lack `/lib*/ld-linux-*.so` and every exec fails. `host-facts` gains `root-symlinks` (`make-host-facts :root-symlinks`, exported reader `host-root-symlinks`, default NIL): an alist `(PATH . TARGET)`, one entry for each of `/bin /sbin /lib /lib64` (that order) that is a symlink on the host, TARGET as `readlink(2)` returns it. `probe-host` measures it. A PATH that is not `"/NAME"` (absolute, top-level, no trailing `/`), a TARGET that is not a non-empty string, or an element that is not a cons → `landlock-error`. `bwrap-argv` under `:read :system` emits `--symlink TARGET PATH` for each entry in host order, right after the read set's last `--ro-bind` (system paths, readable, the chained trampoline script) and before `--dev`. An entry whose PATH is itself a `--ro-bind` destination is skipped. `:read :all` (`--ro-bind / /`) emits none. The Landlock trampoline ignores them (it runs in the real root). Linux tests assert the command actually ran under `:read :system` |
| **Overlay areas** | Optional here. If R4c's author moves overlayfs-in-a-user-namespace out of `fs-backend-linux`, it lands as `compute-backend-landlock/overlay`. Otherwise it is not in R4d-2. Coordinate in the R4c brief |
| **CI (honest)** | GitHub's **ubuntu-24.04** runners ship AppArmor with `kernel.apparmor_restrict_unprivileged_userns=1`: unprivileged `unshare(CLONE_NEWUSER)` succeeds but the namespace gets no capabilities, so bwrap and mount namespaces fail. The canned workflow runs Linux in the `ci-base` **container**, whose default seccomp profile blocks namespaces too. So the repo's `test.yml` adds a custom job on the **VM** (`ci-image: ''` path: `setup-lisp` action + `cl-repo test`, no container), with a matrix of three. **`bwrap`**: `sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0`, `apt-get install bubblewrap`. **`landlock`**: same sysctl, no bwrap (the trampoline with namespaces). **`restricted`**: sysctl left at 1, no bwrap (Landlock + seccomp only); it asserts `:deny-read` absent and the deny-read case skipped, not failed. Each job prints the Landlock ABI and fails if it is 0. The runner kernel 6.8+ has Landlock in its LSM list; if a runner image ever drops it the job fails loudly rather than skipping. macOS / Windows: canned job, load + skip |

## R4d-3 (= H8a-1 death) — kernel-enforced child death, locked

| Decision | Choice |
|----------|--------|
| **Home** | The mechanisms belong to **launching**, not to filesystems. `process-protocol` 0.5.0 adds the launch key `:die-with-parent t` and capabilities `:die-with-parent :subreaper :exit-notify` (`supports-p`). `process-backend-uiop` 0.4.0 implements them (it already holds the Windows job object through `sb-alien`). `supervisor-protocol` 0.5.0 passes `:die-with-parent t` when supported and answers `supervisor-supports-p :die-with-parent / :subreaper / :exit-notify`. No new repo. `fs-backend-*` stay filesystem-only (the H8a row's "fs-backend-*-style overlays" is superseded) |
| **Windows** | The job object process-backend-uiop creates per `:process-group t` launch gets `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE` (`SetInformationJobObject`). The harness holds the only handle, so when the harness dies the kernel kills the whole job. Gap: a grandchild spawned before `AssignProcessToJobObject` escapes → launch suspended (`CREATE_SUSPENDED`, assign, resume) where the backend controls `CreateProcess`, else documented |
| **Linux** | `PR_SET_PDEATHSIG SIGKILL` on the direct child via the `setpriv --pdeathsig KILL --` prefix (util-linux ≥ 2.33; absent → capability NIL), plus `PR_SET_CHILD_SUBREAPER` on the harness (`prctl` via `sb-alien`) so `setsid` / double-fork escapees reparent to the harness while it lives and the stop wave finds them. **Hazard (locked):** pdeathsig fires when the *thread* that forked exits, so the supervisor launches `:die-with-parent` units from **one long-lived launcher thread** per supervisor, never from a restart or caller thread. **Hazard (locked):** a subreaper must reap adopted orphans without stealing exit statuses from process-backend-uiop's own children. The reaper reaps only pids that are not live handles of the backend (the backend exposes its live pid set). With confinement the tree dies wholesale anyway: bwrap's `--unshare-pid --die-with-parent` |
| **macOS** | No kernel die-with-parent → capability NIL; the durable unit-file sweep stays the mechanism. kqueue `EVFILT_PROC NOTE_EXIT` gives `:exit-notify` (waits without polling) |
| **Fallback** | The orphan sweep stays on every OS and remains the only path on macOS |
| **Verdict** | Child-image crash fixture (H8a's): SIGKILL / TerminateProcess the harness → within 2 s no unit process (incl. grandchildren under `:process-group`) is alive on Windows and Linux, without a sweep. macOS still needs the sweep |
| **pty / tmux executors** | The rest of H8a-1 (pty, tmux executors; consumer migration) stays in supervisor.md "Later", not in R4d |

## R4d-4 — plan mode confined, locked

| Decision | Choice |
|----------|--------|
| **Split (2026-11-22)** | **R4d-4a** agent-tools 0.4.0 ([agent-tools#9](https://github.com/egao1980/agent-tools/pull/9)), then **R4d-4b** cl-stack-code. The area image is not part of R4d-4: it moves to **H5d** |
| **agent-tools (R4d-4a)** | `make-shell-tools … :confinement c :compute-backend b`: each command line goes through `confine-command` (`:directory` = the resolved `workdir`), then the pty or process executor runs the launch argv with exactly its env. With the pty executor and a backend that has `:terminal` (0.8.1) the pty is opened first and its device is the one terminal the command may open. The launch is released when the job ends. No confinement → unchanged behaviour |
| **Sandbox-aware tools (R4d-4a)** | From Cursor's write-up: the `bash` tool description states the policy (writable roots, network, denied reads), and a result the sandbox blocked carries a `[sandbox: …]` note, so the model changes its approach instead of asking for approval. Cursor reports 40% fewer approval stops |
| **cl-stack-code (R4d-4b)** | Plan mode builds the area confinement: writable = the area (+ the plan's scratch dir), `:read :all` + default deny-read, network **off**, scrub with the user's settings `env` added back. Backend = `compute-backend-seatbelt` on macOS, `compute-backend-landlock` on Linux (`(:feature …)` deps); on Windows `compute-backend-mxc` once R4e-1 ships. Unavailable or refused confinement → plan mode asks before each `bash` again (0.4.0 behaviour), never silently unconfined. `--allow-network` (or a settings key) opts into `:allow` |
| **The area image → H5d** | cl-stack-code refuses `--lisp-image` in plan mode until image projections exist (H4b check). When H5d lands, the area's image becomes a confined `:image` unit with `XDG_CACHE_HOME` and ASDF output translations inside the area, `:read :system` plus the runtime, so it loads only the area's files |
| **Ends** | Decision 2026-11-20 #4 ("unconfined until R4d") and the H5a "known gap" note |

## R4d-6 — `:read-only-within` (follow-up)

| Decision | Choice |
|----------|--------|
| **Why** | A plan area is a copy, but it is applied back to the project, and hooks written into an area's `.git` could run at apply time (or in the user's next git command) |
| **Value** | `make-confinement :read-only-within`: paths inside `:writable` roots that stay readable but not writable. Default: `.git/hooks`, `.git/config` and the agent config directories (`.cl-stack-code/`, `.claude/`, `.codex/`, `.cursor/`, `.agents/`) of each writable root |
| **Prior art** | Codex: `.git`, `.codex`, `.agents` read-only. Cursor: `.git/hooks`, `.git/config`, `.cursor` |
| **Mechanisms** | Seatbelt: `(deny file-write* (subpath P))` after the writable allows. bwrap: `--ro-bind P P` after `--bind W W`. Landlock alone cannot subtract from a grant → the trampoline's mount namespace (a read-only bind), else `confinement-unsupported` with `:missing (:read-only-within)` (fail closed) |
| **Model and suite** | `confinement-decide` denies `:write` under a read-only-within path. New suite cases: write, create, rename into and symlink through a read-only-within path are denied, reads allowed |

## Beyond R4d: Windows (R4e) and Linux workloads (R4g)

Recorded 2026-11-22 (plan: HARNESS-PLAN "Decisions (2026-11-22)"). Windows Home is not a target: Pro or WSL2 is assumed.

| Rung | Backend | Shape | Notes |
|------|---------|-------|-------|
| **R4e-1** | `compute-backend-mxc` | per-command launch: `wxc-exec.exe <request.json>` (command, read-only / read-write / denied paths, egress deny). stdio is the workload's, so it fits `confine-command` unchanged | Microsoft Execution Containers' ProcessContainer. Windows 11 24H2 build 26100.9278+ or 25H2, rolled out per device → probe, fail closed. `wxc-exec.exe` ships as a cl-repository platform overlay (MXC is MIT, Rust). Open: does the windows-latest runner (Server 2025) support it (else the suite runs on bakemono-lair); does Microsoft say MXC profiles are not yet security boundaries (a secondary source claims so; unverified) |
| **R4e-2** | `compute-backend-windows-sandbox` | session API (`open-sandbox` / `run-sandboxed` / `close-sandbox`): `wsb start --config "<Networking>Disabled</Networking>"` once per area, `wsb share -w` for the area, the toolchain shared read-only, `wsb exec` per command, `wsb stop` | A disposable VM. `wsb exec` returns only an exit code, so output goes through a file in the shared folder. It needs `-r System` or an active session. Opt-in. Tests on bakemono-lair |
| **R4g-1** | `compute-backend-devcontainer` | session API over the devcontainer CLI (`up` / `exec`), reusing egao1980/features | Linux workloads on any host. Chosen in settings or from `.devcontainer.json`, never automatically. Path translation (the launch reports the directory as the workload sees it) |
| **R4g-2** | `compute-backend-podman` | area bind mounts | Formerly part of R4e |
| **R4g-3** | `compute-backend-wsl` | per-command: `wsl.exe -e bwrap …` | Windows host, Linux toolchain |

**Rejected:** AppContainer, and Codex's earlier restricted-token + sandbox-user design. In AppContainer an app declares its capabilities up front, which does not fit shells, git and package managers (Codex's finding). MXC replaces the restricted-token design on Pro. Plan mode on Windows picks MXC when its probe passes, else asks before each `bash`.

Sources: [Microsoft Execution Containers](https://learn.microsoft.com/en-us/windows/security/application-security/application-isolation/microsoft-execution-containers), [MXC platform support](https://learn.microsoft.com/en-us/windows/apps/develop/mxc/platform-support), [microsoft/mxc](https://github.com/microsoft/mxc), [Codex on Windows: sandbox](https://learn.chatgpt.com/docs/windows/windows-sandbox), [Windows Sandbox CLI](https://learn.microsoft.com/en-us/windows/security/application-security/application-isolation/windows-sandbox/windows-sandbox-cli).

---

## R4h-4 — compute-backend-unkernel: SBCL in unkernel, the fallback sandbox (locked)

**Issue:** [compute-protocol#9](https://github.com/egao1980/compute-protocol/issues/9) (spike numbers and isolation facts). **Repo:** new [`egao1980/compute-backend-unkernel`](https://github.com/egao1980/compute-backend-unkernel). **Plan:** HARNESS-PLAN row R4h (strong isolation). This rung needs no hypervisor.

A **session backend** for compute-protocol that runs commands in [unkernel](https://www.npmjs.com/package/unkernel): Linux compiled to WebAssembly, run under Node. It is portable, needs no hypervisor and no root, and works where Seatbelt / Landlock (R4d) or MXC (R4e) are not available. It suits untrusted code, because the boundary is the wasm sandbox, not the host kernel.

**It is the fallback, never the default.** The slowdown depends on the workload. The spike (Apple M4) measured SBCL `compile-file` at 34x and a Rove run at 28–31x. The cl-stack-demos `harness/unkernel` run (macOS arm64, Node 26) measured compiled loops and consing at 3.4–9.3x (compute-backend-unkernel#4). Syscalls and process creation run at about native speed, and boot to the first exec is 443 ms.

**Spike facts (2026-11-22, Apple M4):** unkernel `0.2.0-261121-e69adda`. Guest Linux 7.3.4+ arch/wasm (32-bit memory, 1 CPU, JIT) running Alpine 3.24.4 aarch64, guest SBCL 2.6.5. Idle RSS 133 MiB, peak 250–570 MiB per kernel.

Isolation held:

- unmounted host paths invisible;
- symlinks and `..` stay in the guest's own file system;
- a manual 9p mount fails;
- no network without a net backend;
- mounts writable both ways (guest writes visible on the host at once, host writes in the guest within 1.5 s);
- vsock both ways (Swank over vsock: 34 s cold load without a core, 431 ms per eval round trip).

Caveats: the guest user has passwordless sudo, there is no ptrace or seccomp, and one kernel runs per thread.

| Decision | Choice |
|----------|--------|
| **Shape** | A **session backend**: `open-sandbox` boots one kernel, `run-sandboxed` / `session-exec` run commands in it, `close-sandbox` powers it off. `run-sandboxed` on the backend itself = open, run, close. `unkernel-backend` subclasses `confining-backend`, so the confinement value, `check-confinement` and the suite apply. But it is **not a per-command prefix**: `backend-confine-argv` signals `compute-error` ("a session backend"), so `confine-command` / `run-confined` do not apply in 0.1.0 |
| **Node host process** | `host/unkernel-host.mjs`, shipped in the repo, spawned through process-protocol: **one kernel per process** (unkernel runs one kernel per thread; ~130 MiB idle each). It speaks **newline JSON-RPC 2.0** on stdio with the Lisp side (rpc-protocol-json + rpc-backend-stdio **0.3.2**). Methods: `host.check`, `session.open`, `session.exec`, `session.forward`, `session.unforward`, `session.close`. The host imports unkernel from the installed modules by absolute path (`--modules DIR`), as the spike did |
| **npm pins** | `host/package.json` depends on **exactly** `"unkernel": "0.2.0-261121-e69adda"` (no `^` / `~`, no other dependency); `host/package-lock.json` (lockfile v3) pins its tarball and `integrity`. Installed with `npm ci --ignore-scripts`, never `npm install` |
| **Node is a runtime dependency** | Probed: `node --version` (the backend's `:node`, else `COMPUTE_UNKERNEL_NODE`, else `node` on `PATH`), major ≥ 24 (unkernel's `engines`). Missing or too old → `confinement-available-p` → NIL with a reason, and `open-sandbox` / `run-sandboxed` signal **`confinement-unavailable`** before anything is created. Never a fallback to running unsandboxed |
| **Nothing downloads implicitly** | `scripts/setup.sh [HOME]` is the one setup step: `npm ci` of the pinned host into `HOME/node_modules/`, `fetchDistro("alpine")` into `HOME/distro/` (the SDK checks size and SHA-256; we check the pinned SHA again), and the guest disk into `HOME/guest/`. HOME = `COMPUTE_UNKERNEL_HOME`, else `$XDG_CACHE_HOME/compute-backend-unkernel/<unkernel version>/` (`~/.cache/…`). Anything missing → `confinement-unavailable` whose reason names `scripts/setup.sh` |
| **Guest image** | Alpine from the release's `alpine.erofs`, pinned: image `alpine-3.24.4-e0d59c37c0882d76`, sha256 `02460df31c14772659bb347a651693ac9aaa7a8c2477f05e4e5e4d5c756dd567`, verified before every boot. R4h-4a adds a data disk (`HOME/guest/guest.img`, ext4 from the bundled template, `apk add sbcl=2.6.5-r0` from Alpine community) with a manifest `guest.json` (unkernel version, image, packages); every session opens it as a **snapshot** (writes stay in memory), so sessions never change it and start fresh. R4h-4b replaces the apk SBCL with the **SBCL session core** on a read-only erofs disk |
| **Mounts** | Each mount appears at **its own physical host path** in the guest (no path translation: `cwd`, paths in output and error messages mean the same on both sides). The confinement's `:writable` trees and the session's private temp dir are **read-write**; `:readable` entries and the spec's `:mounts` (podman designators: `path`, `(src dst)`, `(src . dst)`, an absolute guest `dst`) are **read-only**. A readable *file* is served as a one-file tree at its parent path. Read-only is enforced **host-side** (unkernel's `readOnly`), so the guest's passwordless sudo cannot bypass it. Nothing else of the host is visible |
| **Read policy** | `:read :system` only (the guest sees only what is mounted, so the base is always the strict one). `:read :all` → `invalid-confinement :read` (or `confinement-unsupported :missing (:deny-read)` when it carries deny-read entries, from `check-confinement`). A `:deny-read` entry inside a mounted tree → `confinement-unsupported :missing (:deny-read)`: fail closed, never mounted readable |
| **Features** | `+unkernel-features+` = `:filesystem :read-system :network-none :network-allow :memory-limit`. CPU, file-size and process limits are not offered (refused by `check-confinement`); spec `:cpu-limit` → `sandbox-denied :policy :cpu-limit` |
| **Network** | **Off unless the spec allows it.** `:none` (default) → no net backend: the guest has only `lo`. `:allow` → the SDK's `directBackend()` with **`hostLoopback` off**, so the guest reaches the internet but never the host's loopback services (the gateway 10.0.2.2 maps to nothing; guest 127/8 is its own). Egress policies → `sandbox-denied :policy :egress` (host allowlists stay R4d-5). With a confinement, its `:network` decides and the spec's `:network` must be `:none` (else `invalid-confinement :network`) |
| **Host functions off** | `createKernel({commands})` is never passed (the spike: keep it off or audit it). A guest connect to the host command port (vsock 1020) is refused |
| **Inbound** | **vsock is the only inbound path**: there is no inbound network, the host listens on nothing by default, and `forward-port session guest-port` opens a bridge on **127.0.0.1** only (Node `net.Server` → `vm.connect(guestPort)`), closed by `close-forward` or `close-sandbox`. R4h-4b's Swank uses it |
| **Environment** | Host variables **never** enter the guest. The guest gets its own login environment plus the confinement's `:env` and the spec's `:env` (the spec wins), and `TMPDIR` = the private temp dir. `:env-mode :inherit` → `invalid-confinement :env-mode`. Commands run as the distro's `user` (uid 1000); the start directory is the first writable tree, else the private temp dir |
| **Private temp** | `:tmp :private` (default): a fresh host `stack-compute-<16 hex>/` under the physical system temp dir, mounted read-write at the same path, removed at close. `:tmp :none` → no temp mount, `TMPDIR` unset. `:tmp :shared` → `invalid-confinement :tmp` (it would mount the host's whole temp dir) |
| **Memory** | `memoryMiB` = the smallest of the spec's `:memory-limit`, the confinement's `:memory-limit` (bytes, rounded up to MiB) and the backend's `:memory-mib` (default 1024). Outside 256–2048 MiB (32-bit wasm memory) → `sandbox-denied :policy :memory-limit` |
| **Exec** | `session-exec session argv &key input env directory wall-clock` → `(values exit-code stdout stderr)`; a signal death is `128 + signo`. Text is UTF-8 both ways (0.1.0; byte-exact I/O later). Spec `:code` → `sandbox-denied :policy :lisp` until R4h-4b |
| **Timeouts kill the session** | `:wall-clock` (seconds) on `run-sandboxed` / `session-exec`: when it passes, the whole session is killed (host process killed, kernel gone, forwards closed, private temp deleted), then `sandbox-timeout` (`:limit` the wall-clock) is signalled with restart **`abort-execution`** (→ NIL). A dead session's later calls → `unkernel-session-closed`. A guest process tree is never trusted to stop |
| **Close** | `close-sandbox` → T once, then NIL: forwards closed, guest `poweroff`, the host process gone (killed after 5 s), private temp deleted. `with-sandbox` closes on a non-local exit. A host that dies or answers an RPC error → `unkernel-error` (`code`, `data`); a session whose host died is closed |
| **Isolation suite** | compute-protocol's suite runs through a **session adapter** (system `compute-backend-unkernel/suite`, SBCL): a `confinement-probe` method that opens a session from the case's confinement, runs the probe program with the **guest's** SBCL (`sbcl --script` on the mounted `probe-program.lisp`), and closes it. Cases: all but `:network-allow` (its listener is on the host loopback, unreachable by design). With the `:read :system` base, `:secret-read`, `:secret-read-other-case` and `:outside-read-all` skip, so 20 laws run (suite 0.4.0). With `:network :allow` a guard in the Node host refuses loopback, link-local and the host's own addresses (0.2.0). Extra laws from the spike (below) |
| **Pin exception** | unkernel's first release was 2026-11-12, so no release is two weeks old: this breaks the two-week pin rule. **Exception (2026-11-22):** pin `0.2.0-261121-e69adda` exactly (npm, lockfile integrity, `+unkernel-version+`, a pin test), and **re-run the whole suite and the extra laws on every bump** (a bump is its own PR; the distro SHA and guest packages are re-pinned with it). A follow-up issue tracks the bump once a release is two weeks old |
| **Packaging / CI** | Pure Lisp (no CFFI); the JS is an asset. Canned `test-system.yml` on all three OSes: pure tests run, live tests skip with the availability reason (no Node 24 / no setup there); Windows skips every live test (0.1.0 does not support Windows hosts). A custom **`unkernel` job** on the `macos-latest` and `ubuntu-24.04` VMs: `actions/setup-node` (Node 26.12.1), `scripts/setup.sh` (cached on the host files' hash), then `cl-repo` install + test with `COMPUTE_UNKERNEL_CI=1`, which turns every "unavailable here, skip" into a failure |

**Extra isolation laws (R4h-4a tests):**

1. **Unmounted paths are invisible.** A host file beside the area cannot be read, and a unique file name created on the host outside the mounts is not found by `find /` in the guest.
2. **Symlinks don't escape.** Host-made `area/link → outside` and `area/rel → ../outside` cannot be read or written through, nothing appears outside, and a manual `mount -t 9p` (as root) fails.
3. **No network.** Under `:none` only `lo` exists and connects to 10.0.2.2 and a public address fail. Under `:allow` `eth0` is up but the host loopback (10.0.2.2) stays unreachable.
4. **Read-write vs read-only.** Area writes show on the host at once, host writes reach the guest within 2 s, writes to a read-only mount fail **also under `sudo`** and leave the host file unchanged.
5. **vsock is the only inbound path.** A guest server under `:allow` is unreachable from the host until `forward-port`, reachable through its 127.0.0.1 port, unreachable again after `close-forward`. A guest connect to the host command port (vsock 1020) is refused.

| Slice | Repo · version | Delivers | Verdict |
|-------|----------------|----------|---------|
| **R4h-4a** | compute-backend-unkernel **0.1.0** | the backend, the Node host, `scripts/setup.sh` and the guest data disk (apk SBCL), sessions, exec, mounts, network, forwards, timeouts, the suite adapter | its tests (contract: branch `agent/unkernel0-contract-8c65`, draft PR): the suite's 18 laws and the extra laws on macOS and Linux CI |
| **R4h-4b** | compute-backend-unkernel 0.2.0 | the **SBCL session core**: `save-lisp-and-die` with ASDF, swank and the chosen deps, on a read-only **erofs** disk built by its own script (`scripts/build-core.sh`, a documented fixture in tests); `:runtime :sbcl :code`; **Swank over vsock** bridged to a local TCP port (`forward-port`), so repl-protocol and lisp-mcp attach unchanged — H4f `lisp_session_open :placement :microvm` | repl-protocol attaches to a session image, evaluates, debugger round trip; a load from the area |
| R4h-4c (later) | compute-backend-unkernel | Web Worker / browser host (`worker: true`, the web entry, Wisp networking); WECL needs its own spike first | — |

**Open (recorded, not blocking R4h-4a):**

- byte-exact stdin / stdout (base64 on the wire);
- one host process running several kernels in `worker: true` threads instead of one process per session;
- a per-command `confine-command` mode (a one-shot host as the launch prefix) if a consumer wants the suite's default probe path;
- `:read-only-within` (R4d-6) through nested read-only mounts.

---

## Not in R4d

- **Host allowlists** (`:network-hosts`): this needs a filtering HTTP/SOCKS proxy outside the sandbox on `http-backend-async`. The sandbox then allows only the proxy's loopback port. Every product that allows network does it this way (Claude Code, Codex, Cursor, Gemini CLI). It is a later rung (R4d-5), once a consumer needs `pip install` / `npm install` inside a plan.
- **Windows**: R4e (MXC, Windows Sandbox), [above](#beyond-r4d-windows-r4e-and-linux-workloads-r4g). AppContainer is rejected.
- `.git` read-only carve-outs: now R4d-6 (`:read-only-within`).
- Per-command profiles, GPU / device policies and a violation log (Seatbelt `(trace)`, Landlock audit on ≥ 6.15): later, when a consumer needs them.
