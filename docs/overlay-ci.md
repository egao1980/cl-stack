# Multi-arch overlay CI (wave-1)

This is the policy companion to [overlays.md](overlays.md). It describes how native library packages are built in CI for each platform. **Canonical live pipelines** already exist, so do not reinvent a toy `libcalc` spike.

## Prior art (#10 done)

| Package | GHCR | Workflow | Platforms published |
|---------|------|----------|---------------------|
| [`egao1980/grpc`](https://github.com/egao1980/grpc) | `ghcr.io/egao1980/cl-systems/grpc` | [`.github/workflows/publish-oci.yml`](https://github.com/egao1980/grpc/blob/main/.github/workflows/publish-oci.yml) | `linux/amd64`, `linux/arm64`, `darwin/arm64` |
| [`egao1980/cl-protobufs`](https://github.com/egao1980/cl-protobufs) | `ghcr.io/egao1980/cl-systems/cl-protobufs` | same pattern | same trio |

The pattern has three steps:

1. A **parallel matrix build** uploads `native-<os>-<arch>` artifacts.
2. A single `publish` job arranges them under `lib/<os>-<arch>/`.
3. That job runs an atomic `build-package` / `publish-package` into `egao1980/cl-systems`.

There is a **formalized reusable workflow**. Prefer it for new packages:

`egao1980/cl-repository/.github/workflows/publish-native-package.yml@main`

Its docs are in [cl-repository `docs/ci-native-publish.md`](https://github.com/egao1980/cl-repository/blob/main/docs/ci-native-publish.md). The caller owns only the **build matrix**. Publishing, staging and the oras verification are shared. The reference consumer is [`cl-stack-ssl` `publish-oci.yml`](https://github.com/egao1980/cl-stack-ssl/blob/main/.github/workflows/publish-oci.yml).

To consume a package locally or in a clean container, use each repo’s `scripts/test-oci-local.sh`, and read the workspace notes in [lisp-workspace `LESSONS_LEARNED.md`](https://github.com/egao1980/lisp-workspace/blob/main/LESSONS_LEARNED.md). The notes cover:

- relative overlay `:files`
- empty layers from `(directory #p"*")`
- the catalog 403 and `:skip-catalog`
- `host.docker.internal` for act → local registry

**The spike criteria for #10 are satisfied by the above.** New stack natives should **call the reusable workflow** and should not paste another copy of the publish job.

## Consumer test matrix (Windows primary) — #55

For Windows-primary packages, the Lisp **test** workflows must include `windows-latest`. This applies to tests, not only to overlay publishing.

| Repo | Windows row | Notes |
|------|-------------|-------|
| `http-backend-async` | ✓ (`libuv`) | libev is the Unix-only exception |
| `http-backend-dexador` | ✓ | |
| `http-encoding-{chipz,brotli,zstd}` | ✓ | |
| `event-backend-libuv` / `cl-stack-ssl` / natives | ✓ | |
| `cl-idna` / `cl-mime` / `cl-stack-pathlib` | ✓ | |
| `quri` | ✓ (added with #55) | |
| `event-backend-libev` | Unix-only | libev has no Windows |

A flaky Windows `ERROR 12002` during a GHCR pull means retry. It is not a reason to mark a package Unix-only.

## Recommended GHA matrix (#11)

GitHub-hosted runners cover all the **required** wave-1 platforms. You may still prefer a self-hosted runner for Windows, to control the toolchain:

| `os` | `arch` | `runs-on` | Notes |
|------|--------|-----------|-------|
| `linux` | `amd64` | `ubuntu-latest` | default |
| `linux` | `arm64` | `ubuntu-24.04-arm` / `ubuntu-24.04-arm64` | match the current grpc label |
| `darwin` | `arm64` | `macos-latest` (Apple Silicon) | a self-hosted M4 is optional |
| `windows` | `amd64` | **`windows-latest`** | **hosted and available**. Use this by default |
| `darwin` | `amd64` | `macos-13` (Intel) | stretch only |

An example matrix fragment (a parallel batch, the same shape as grpc):

```yaml
strategy:
  fail-fast: true
  matrix:
    include:
      - os: linux
        arch: amd64
        runner: ubuntu-latest
      - os: linux
        arch: arm64
        runner: ubuntu-24.04-arm64
      - os: darwin
        arch: arm64
        runner: macos-latest
      - os: windows
        arch: amd64
        runner: windows-latest   # or: [self-hosted, windows, x64]
```

The `publish` job stays on `ubuntu-latest` (oras and the SBCL packager). Only the **native compile** steps need Windows or macOS.

### Windows on hosted vs self-hosted

| | `windows-latest` (hosted) | Self-hosted (your PC) |
|--|---------------------------|------------------------|
| Availability | Yes, with no special allowlist | You register the machine |
| Minutes | Billed (hosted Windows costs more than Linux) | Uses no GHA minutes |
| Toolchain | The image has MSVC Build Tools and common SDKs. Still pin versions | Full control (vcpkg, custom OpenSSL, GPU, etc.) |
| When to use | The default for OpenSSL and simple CFFI overlays | Heavy dependencies, private caches, or libraries missing from the hosted image |

**grpc today:** the matrix is linux×2 and darwin/arm64 only. Actions allows adding `windows-latest`, but **grpc’s workflow is Homebrew-centric**. A Windows row first needs a real MSVC/vcpkg (or similar) build and a path for bundling DLLs. Prefer bringing Windows online on the next simpler native (**OpenSSL #12**), then back-port it to grpc.

## Expose your Windows machine as a build node

Use a **GitHub Actions self-hosted runner**. The runner polls GitHub over outbound HTTPS, so no inbound port forward is required.

### 1. Create runner registration

1. Repo (or user/org) → **Settings → Actions → Runners → New self-hosted runner**
2. OS: **Windows** / Architecture: **x64**
3. Copy the one-time token (≈1h lifetime)

Prefer **user/org-level** runners if several `egao1980/*` repos will publish overlays. Otherwise a repo-scoped runner is fine (for example, register it on `egao1980/cl-stack` or on the library being built).

### 2. Install on the Windows box (PowerShell, elevated)

Pin the runner version from [actions/runner releases](https://github.com/actions/runner/releases). The example uses `2.336.0`. Check for the latest:

```powershell
mkdir C:\actions-runner; cd C:\actions-runner
Invoke-WebRequest -Uri https://github.com/actions/runner/releases/download/v2.336.0/actions-runner-win-x64-2.336.0.zip `
  -OutFile actions-runner-win-x64-2.336.0.zip
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::ExtractToDirectory("$PWD\actions-runner-win-x64-2.336.0.zip", "$PWD")

.\config.cmd --url https://github.com/egao1980/<repo-or-leave-for-org-ui> `
  --token <TOKEN_FROM_UI> `
  --name "windows-amd64-overlay" `
  --labels "self-hosted,windows,x64,overlay" `
  --work "_work" `
  --unattended

.\svc.cmd install
.\svc.cmd start
```

The GitHub UI also prints the download URL for the current release. Prefer that over a stale version pin.

### 3. Target it from a workflow

```yaml
- os: windows
  arch: amd64
  runner: [self-hosted, windows, x64, overlay]
```

Or use `runs-on: [self-hosted, windows, x64]` if the labels are enough.

### 4. Hardening (short)

- Treat the machine as a **CI node**. Run only trusted workflows on it: private repos, or required approval for forks. **Never** let public PRs run unconstrained on your desktop.
- Install the build dependencies on the host (MSVC Build Tools, and `pkg-config`/vcpkg as needed). The runner does not bring a full VS image unless you install it.
- Keep the service account able to write `C:\actions-runner\_work` and your package caches.
- Outbound **443** to `github.com` / `*.actions.githubusercontent.com` is enough. No router port mapping is needed.

## Pitfalls (CI-specific)

- Serialize incremental `publish-overlay` updates (`max-parallel: 1`) if you are not using the atomic batch publish.
- Stage natives under `$RUNNER_TEMP`, or elsewhere outside `:source-dir`, so that `build-package` does not sweep `.so`/`.dll` files into the universal source layer.
- Overlay `:files` must be **relative**. Absolute paths give empty layers.
- The GHCR namespace is `egao1980/cl-systems` (lowercase). The publish job needs `packages: write`.
- Windows artifacts: upload the DLLs, and follow the policy for dependent CRT/UCRT in [overlays.md](overlays.md).
