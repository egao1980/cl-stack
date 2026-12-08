# Platform overlays (wave-1)

A platform overlay is an extra layer of an OCI package that holds files for one operating system and CPU architecture. cl-stack ships its native dependencies this way (OpenSSL, the event-loop libraries, CFFI grovel output), through [`egao1980/cl-repository`](https://github.com/egao1980/cl-repository). People who install a package need no local C toolchain.

How the packager and the client must behave is defined in [cl-repository `docs/spec.md`](https://github.com/egao1980/cl-repository/blob/main/docs/spec.md) (Platform Selection, media types, naming). This document is the **cl-stack policy** on top of it: which platforms we ship, how we name GHCR artifacts, and when to pin an ABI.

## Wave-1 platform matrix

| Status | OS | Arch | Builder notes |
|--------|----|------|----------------|
| **Required** | `linux` | `amd64` | GitHub-hosted Ubuntu runner |
| **Required** | `linux` | `arm64` | GitHub-hosted ARM Ubuntu runner |
| **Required** | `darwin` | `arm64` | Apple Silicon (e.g. `macos-14`). A self-hosted M4 is fine |
| **Required** | `windows` | `amd64` | Self-hosted Windows builder (maintainer machine / runner) |
| Stretch | `darwin` | `amd64` | An Intel Mac runner, if one is available |

The CL implementation for wave-1 CI is **SBCL** (the required gate). ECL and ABCL form a secondary smoke matrix: see [multi-impl.md](multi-impl.md) ([cl-stack#42](https://github.com/egao1980/cl-stack/issues/42)). Overlays that hold only grovel output or native libraries do **not** need a `:lisp` / `dev.common-lisp.implementation` pin, because one overlay serves every implementation on that OS/arch. Use `--lisp` only for compiled artifacts that are specific to one implementation.

## Overlay keys (`os` / `arch` / `os-version`)

These are the keys you write when authoring an overlay with cl-repository (`.asd` `:platform`, `overlay-spec`, `cl-repo add-overlay`):

| Key | OCI field | Required | Examples |
|-----|-----------|----------|----------|
| `os` | `platform.os` | yes (overlays) | `linux`, `darwin`, `windows` |
| `arch` | `platform.architecture` | yes (overlays) | `amd64`, `arm64` |
| `os-version` | `platform.os.version` | optional | `ubuntu-22.04`, `ubuntu-24.04`, `macos-14`, `windows-11` |
| `lisp` | annotation `dev.common-lisp.implementation` | optional | `sbcl` |

> Workspace notes sometimes say `release` for the third dimension. The **wire/API name is `os-version`** (OCI `os.version`). Prefer that name in pins, docs and the CLI.

### When to set `os-version`

| Case | Policy |
|------|--------|
| Shared libs built on oldest supported glibc / macOS SDK, forward-compatible | Omit `os-version` and publish with bare `os`+`arch` |
| Grovel output or natives tied to a specific distro/SDK ABI | Set `os-version` (e.g. `ubuntu-22.04`) |
| Both generic and versioned overlays exist | The spec says: prefer an exact `os.version` match, then fall back to the generic `os`+`arch` |

**Wave-1 default:** build Linux natives on the **oldest LTS we support** and publish **without** `os-version`. If a package proves sensitive to the ABI, add a versioned overlay and keep a generic fallback if possible.

### Consumer selection (summary)

1. Always install the **universal** manifest (no `platform`).
2. Match overlays by local `os` + `arch`.
3. Prefer an `os.version` match when there is one. Otherwise take the generic overlay.
4. Optionally filter by the CL implementation annotation.
5. Standard OCI clients work too: `oras pull --platform linux/amd64 <ref>`. Without `--platform` you get the first (universal) manifest.

This has already been proven in a clean container with `grpc` / `cl-protobufs` on GHCR (see [overlay-ci.md](overlay-ci.md) § Prior art). New natives should reuse that consume path: Linux first (with no `gcc` or headers), then Windows when the overlay exists.

## GHCR namespace + artifact naming

### Canonical namespace (wave-1)

```
ghcr.io/egao1980/cl-systems/<system-name>:<version>
```

| Piece | Value | Rationale |
|-------|-------|-----------|
| Registry | `ghcr.io` | The cl-repository default |
| Namespace | `egao1980/cl-systems` | Matches how we already publish and consume, and works with a shared catalog |
| Repository | ASDF **system name** (canonical) | One OCI repo per system. Systems that provide several names mount the secondaries |
| Tag | Semver / upstream version string | Digests are pinned in `cl-repo.lock` and in future cl-stack pins |

Natives do **not** go under `ghcr.io/egao1980/cl-stack/<lib>`: cl-stack is the hub for docs and pins. Sibling libraries publish into **`cl-systems`**. A future metapackage may use `ghcr.io/egao1980/cl-stack/cl-stack:<version>` (#21). That does not replace the per-system overlay repos.

Lowercase all path segments (GHCR requires it). On the CLI: `--registry ghcr.io --namespace egao1980/cl-systems`.

### Staging paths (source tree / CI)

```
lib/<os>-<arch>/<soname>                 # generic overlay
lib/<os>-<arch>-<shortver>/<soname>      # when os-version pinned (e.g. u2204)
```

Examples: `lib/linux-amd64/libfoo.so`, `lib/darwin-arm64/libfoo.dylib`, `lib/linux-amd64-u2204/libfoo.so`.

Keep overlay file lists **relative** to the packager source directory. Absolute paths produce empty layers. When you use `build-package`, prefer to stage natives outside the published source tree, so they are not swept into the universal tarball.

### Media types (reference)

| Role | Media type |
|------|------------|
| Index | `application/vnd.oci.image.index.v1+json` |
| Manifest | `application/vnd.oci.image.manifest.v1+json` |
| Layer | `application/vnd.oci.image.layer.v1.tar+gzip` |
| CL config | `application/vnd.common-lisp.system.config.v1+json` |
| Artifact type | `application/vnd.common-lisp.system.v1` |

Overlay layers use roles such as `native-library`, `cffi-grovel-output`, `cffi-wrapper`, `headers` (see cl-repository spec).

### Declaring natives: `asdf-native` (default since 2026-11)

The cl-stack natives (`cl-stack-brotli`, `-zstd`, `-snappy`, `-icu`, `event-backend-libuv` / `-libev`, `ghostty-vt`, `llama-cpp`, `vllm-cpp`, `pty-backend-native`, `image-backend-stb`, `doc-extract-backend-pdf`) declare their libraries as [`asdf-native`](https://github.com/egao1980/asdf-native) components. They have no hand-written `:overlays`, init script or `load-*` function. The exception is `cl-stack-ssl`: stock `cl+ssl` opens OpenSSL itself, so `cl-stack-ssl/paths` points it at the overlay before it loads, and its `:overlays` stay explicit.

```lisp
(defsystem "my-cffi-lib"
  :defsystem-depends-on ("asdf-native")
  :depends-on ("cffi")
  :serial t
  :components ((:file "package")
               (:native-library "foo" :versions ("1") :env "MY_CFFI_LIB_NATIVE")
               (:file "ffi")))
```

- **Load.** `(asdf:load-system "my-cffi-lib")` loads the library by truename. The search order is `$MY_CFFI_LIB_NATIVE`, then `native/` (the installed overlay), then `lib/<os>-<arch>/` (a checkout build). `:optional t` turns a miss into a warning, and `:system t` falls back to the OS library. A miss signals `asdf-native:native-library-not-found` with `use-value` / `continue` restarts.
- **Publish.** `cl-repo publish` (and the canned `publish-native-package.yml`) makes each `lib/<os>-<arch>/` directory that platform's overlay. Packaging fails if a directory lacks a non-optional library. Explicit `:overlays` are only for extras (headers, data, a named `cuda` flavour). Normative: cl-repository [`native-deps.md`](https://github.com/egao1980/cl-repository/blob/main/docs/requirements/native-deps.md).
- **Version.** The `.asd` `:version` is the only copy, with no version-sync script. A 4th part is the package revision on top of the upstream release: `3.5.9.3` is OpenSSL 3.5.9, revision 3.

### Manual publish commands (systems without `:native-library`)

Publish the source-only package first, then add overlays one at a time, one per platform. If CI runs them in parallel, serialize the index updates:

```sh
# Universal (pure Lisp or source + later overlays)
cl-repo publish my-cffi-lib \
  --registry ghcr.io --namespace egao1980/cl-systems

# linux/amd64 overlay (generic ABI)
cl-repo add-overlay my-cffi-lib \
  --os linux --arch amd64 \
  --native-paths lib/linux-amd64/libfoo.so \
  --tag 1.0.0 \
  --registry ghcr.io --namespace egao1980/cl-systems

# linux/amd64 + ubuntu-22.04 (ABI-sensitive)
cl-repo add-overlay my-cffi-lib \
  --os linux --arch amd64 --os-version ubuntu-22.04 \
  --native-paths lib/linux-amd64-u2204/libfoo.so \
  --tag 1.0.0 \
  --registry ghcr.io --namespace egao1980/cl-systems

# darwin/arm64
cl-repo add-overlay my-cffi-lib \
  --os darwin --arch arm64 \
  --native-paths lib/darwin-arm64/libfoo.dylib \
  --tag 1.0.0 \
  --registry ghcr.io --namespace egao1980/cl-systems

# windows/amd64 (self-hosted builder)
cl-repo add-overlay my-cffi-lib \
  --os windows --arch amd64 \
  --native-paths lib/windows-amd64/foo.dll \
  --tag 1.0.0 \
  --registry ghcr.io --namespace egao1980/cl-systems
```

A consumer runs `cl-repo sync` in a project that depends on `my-cffi-lib`, or `cl-repo install my-cffi-lib:1.0.0`. After that a plain `(asdf:load-system "my-cffi-lib")` works.

To pull with an external OCI client:

```sh
oras pull --platform linux/amd64 \
  ghcr.io/egao1980/cl-systems/my-cffi-lib:1.0.0
```

## Wave-1 deliverables (tracking)

| Task | Issue | Status |
|------|-------|--------|
| This matrix + naming | #8 #9 | done |
| Spike: one native → GHCR → clean container | #10 | Done. Prior art: grpc / cl-protobufs ([overlay-ci.md](overlay-ci.md)) |
| Multi-arch CI pattern | #11 | Done: the pattern is in grpc. Windows runs on `windows-latest` or a self-hosted runner ([overlay-ci.md](overlay-ci.md)) |
| OpenSSL overlay | #12 | Done. [`egao1980/cl-stack-ssl`](https://github.com/egao1980/cl-stack-ssl) first shipped as `ghcr.io/egao1980/cl-systems/cl-stack-ssl:3.5.9` and is now **3.5.9.8** (linux/amd64+arm64, darwin/arm64, windows/amd64). Clean-container smoke OK |
| libuv overlay (event A) | #16 | Done. [`egao1980/event-backend-libuv`](https://github.com/egao1980/event-backend-libuv) first shipped as `ghcr.io/egao1980/cl-systems/event-backend-libuv:0.1.4` and is now **0.2.6** (linux/amd64+arm64, darwin/arm64, windows/amd64). Clean-container smoke OK. See [event-protocol.md](capabilities/event-protocol.md) |
| libev overlay (event B) | #17 | Done. [`egao1980/event-backend-libev`](https://github.com/egao1980/event-backend-libev) first shipped as `ghcr.io/egao1980/cl-systems/event-backend-libev:0.1.0` and is now **0.2.2** (linux/amd64+arm64, darwin/arm64; Unix-only). Clean-container smoke OK. See [event-protocol.md](capabilities/event-protocol.md) |
| Brotli (`br`) overlay | #45 | Done. [`egao1980/cl-stack-brotli`](https://github.com/egao1980/cl-stack-brotli) first shipped as `ghcr.io/egao1980/cl-systems/cl-stack-brotli:1.2.1` and is now **1.2.1.4** (linux/amd64+arm64, darwin/arm64, windows/amd64). See [http-protocol.md](capabilities/http-protocol.md) |
| Zstd overlay | #46 | Done. [`egao1980/cl-stack-zstd`](https://github.com/egao1980/cl-stack-zstd) first shipped as `ghcr.io/egao1980/cl-systems/cl-stack-zstd:1.5.7` and is now **1.5.7.5** (same matrix). See [http-protocol.md](capabilities/http-protocol.md) |

## Pitfalls (short)

- Namespace case: it must be lowercase. Workflows often use `echo "${GITHUB_REPOSITORY,,}"`.
- The catalog package under a namespace may be writable only by the repo that created it. When a cross-repo publish hits a 403, use `:skip-catalog t` or the packager's warn path.
- For a local registry from act or a devcontainer, use `host.docker.internal` and `--add-host=host.docker.internal:host-gateway` as needed.
- Binaries linked against Homebrew are not portable overlays. Bundle self-contained natives or official static releases.
- Windows overlays: ship the set of DLLs the consumer needs (CRT/UCRT linkage). Don't assume MSVC Build Tools on the install machine. Prefer GHA `windows-latest`; a self-hosted runner is optional. See [overlay-ci.md](overlay-ci.md).
