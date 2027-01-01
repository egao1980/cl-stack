# app-package: describe a Common Lisp application once, package it per OS

**Issue:** [cl-stack#1465](https://github.com/egao1980/cl-stack/issues/1465)
**Repos:** [app-package-protocol](https://github.com/egao1980/app-package-protocol) · [app-package-backend-deb](https://github.com/egao1980/app-package-backend-deb) · [app-package-backend-macos](https://github.com/egao1980/app-package-backend-macos) · [app-package-backend-windows](https://github.com/egao1980/app-package-backend-windows) · [app-package-backend-pwa](https://github.com/egao1980/app-package-backend-pwa)
**Status:** contract, 2026-12-31. The Rove tests in each repo's `tests/` are the sealed part; this file says what they mean.

One description of an application (identity, files by role, entry points, icons, desktop entry, services, install-time needs, signing identity), generic functions over it, and one backend object per package format. The shape is template-protocol's and openapi-protocol's.

```text
cl-repo bundle  ──►  dist/<name>/ (executable, lib/, licenses/)        the input
                          │
application (data) ──►  stage-application ──► install-tree ──► build-package ──► package-result
                          │ backend: deb-backend · macos-app-backend · windows-portable-backend · pwa-backend
packaged app ──► app-package-protocol/runtime: where are my resources?
```

## What the stack already has (step 0)

| Need | Stack piece | Used how |
|------|-------------|----------|
| The executable | `cl-repo bundle` (cl-repository ≥ 0.30; ≥ 0.57.0 for `--gui` and the manifest): `dist/<name>/` with the SBCL executable, `lib/` (natives it opened, their links rewritten, the helper programs and data files beside them), `licenses/` and `bundle.sexp` | The input of a description (a payload of role `:program`); `bundle-manifest` reads `bundle.sexp`. `app-package-protocol/bundle` drives it through process-protocol; nothing is rebuilt here |
| tar, tar.gz, zip | compression-protocol `write-archive-bytes` (modes, dates, deterministic) | data and control tarballs, the `.app` tarball, the Windows zip |
| `ar` | compression-protocol 0.17.0 (`:format :ar`, compression-protocol#66, asked for by this work) | the `.deb` container |
| Digests | crypto-protocol/digest (SHA-256, MD5 for `md5sums`) | result checksums, `md5sums` |
| PNG, resizing | image-protocol (`decode-image`, `resize-image`, `encode-image :png`) | every icon size comes from the one source set |
| `.ico`, `.icns` | image-protocol 0.5.0 with image-backend-lisp 0.2.0 (`encode-image` of a list of images as `:ico` / `:icns`, `icon-images`; image-protocol#19, asked for by this work) | Windows and macOS icons |
| Files | cl-stack-pathlib | reading payloads, writing trees |
| External tools | process-protocol | `cl-repo bundle`; later `codesign`, `rpmbuild`, WiX |
| Signing identity | secrets-protocol/store `secret-ref` | a reference, never key material |
| JSON, XML | json-protocol, xml-protocol | `services.json`, plists |
| Helper executable and natives of a UI app | cl-stack-webview: the helper is "beside the library"; `cl-repo bundle` 0.57.0 copies it there | part of the `:program` payload; a payload of role `:helper` for one that the bundle does not have |

Nothing in the stack packaged applications before this (`cl-repo bundle` leaves `.app` bundles, AppImage, archives and installers to other tools).

## Systems

| System | Package | Holds | Depends on |
|--------|---------|-------|------------|
| `app-package-protocol` | `app-package-protocol` (nickname `stack-app-package`) | description, features, install tree, generic functions, `bundle-manifest`, conditions | compression-protocol, crypto-protocol/digest, image-protocol, secrets-protocol/store, cl-stack-pathlib |
| `app-package-protocol/bundle` | same package | `bundle-command`, `bundle-application` | + process-protocol |
| `app-package-protocol/runtime` | `app-package-runtime` | what the packaged app loads to find its directories | ASDF/UIOP only |
| `app-package-backend-deb` | `app-package-backend-deb` | `deb-backend` | the protocol |
| `app-package-backend-macos` | `app-package-backend-macos` | `macos-app-backend` | the protocol, xml-protocol |
| `app-package-backend-windows` | `app-package-backend-windows` | `windows-portable-backend` | the protocol, json-protocol |
| `app-package-backend-pwa` | `app-package-backend-pwa` | `pwa-backend` | the protocol, json-protocol, html-protocol, encoding-protocol |

Owner's rule: the protocol depends on protocols only; each backend is its own system the user loads; no cycles. A PNG codec (`image-backend-lisp` or `image-backend-stb`) and a deflate codec (`compression-backend-chipz`) are loaded by the user, as for any image-protocol or compression-protocol use.

## What a package is (and is not)

A backend turns a description into files. Nothing in the protocol's generic functions assumes that those files wrap a native executable, that there is an installer, or that a service means an OS service manager: `stage-application` returns a tree of files, `build-package` a result with a path, and each backend says through its capabilities what it can express and maps services, entry points and icons its own way. The first-slice backends happen to wrap an executable. The PWA backend (cl-stack#1481) wraps none: its package is a directory for a web server, and the program is a world, the file that `cl-repo bundle --target emscripten/wasm32` saves. The world is the entry point's `:executable` (`"app.mir"`), so `:missing-executable` holds for it too and stays in the protocol.

A packaged console program is expected to be a `cl-stack-cli` application (cl-stack#1469) once that facade is published. The protocol does not depend on it: an entry point is an executable in a payload, whatever built it.

## The description

Plain CLOS objects made by keyword constructors. A slot of the wrong type is a `type-error` at construction (`check-type`). Objects are not changed after construction. Every initarg has a reader named `<class>-<initarg>`.

```lisp
(make-application
 :name "hello" :version "1.2.3"                       ; required
 :display-name "Hello" :identifier "org.example.hello"
 :vendor "Example Org" :maintainer "Jane Doe <jane@example.org>"
 :license "MIT" :summary "Says hello" :description "Long text." :homepage "https://example.org/hello"
 :payloads (list (make-payload :source #p"dist/hello/" :role :program)
                 (make-payload :source #p"www/" :role :resource :destination "www/"))
 :entry-points (list (make-entry-point :name "hello" :executable "hello" :kind :gui))
 :icons (make-icon-set :sources (list #p"icon-512.png"))
 :desktop-entry (make-desktop-entry :categories '("Utility") :url-schemes '("hello"))
 :services (list (make-service :name "hello-daemon" :entry-point "hello" :arguments '("--serve")
                               :scope :system :start :auto :restart :on-failure))
 :requirements (list (make-requirement :format :deb :name "libgtk-3-0" :version ">= 3.24"))
 :hooks (list (make-hook :phase :post-install :shell :sh :script "echo installed"))
 :signing (make-signing :identity (stack-secrets:make-secret-ref :name "codesign" :key "identity")))
```

| Class | Initargs (defaults) |
|-------|---------------------|
| `application` | `:name` (string, `[a-z0-9][a-z0-9+.-]+`), `:version` (string), `:display-name` (the name), `:identifier`, `:vendor`, `:maintainer`, `:license`, `:summary`, `:description`, `:homepage` (strings or NIL), `:payloads`, `:entry-points`, `:services`, `:requirements`, `:hooks` (lists), `:icons`, `:desktop-entry`, `:signing` (object or NIL) |
| `payload` | `:source` (a directory pathname: every file below it; a file pathname; octets or a string: literal content), `:role` (one of `+payload-roles+`, default `:resource`), `:destination` (path under the role's directory: a directory for a directory source, default `""`; the file's path for a file or literal, default the file's name, required for a literal), `:mode` (NIL: `#o755` for roles `:program`, `:library`, `:helper`, else `#o644`) |
| `entry-point` | `:name` (the command's name), `:executable` (path under the `:program` directory, no `.exe`), `:kind` (`:console` default, or `:gui`), `:arguments` (list of strings), `:on-path` (NIL). The first entry point is the primary one (`application-primary-entry-point`) |
| `icon-set` | `:sources` (PNG files or octets, any sizes, square) |
| `desktop-entry` | `:name` (NIL: the display name), `:comment` (NIL: the summary), `:categories`, `:keywords`, `:mime-types`, `:url-schemes` (lists of strings), `:autostart` (NIL) |
| `service` | `:name`, `:description`, `:entry-point` (an entry point's name), `:arguments`, `:scope` (`:system` default, `:user`), `:start` (`:auto` default: at boot for `:system`, at login for `:user`; `:manual`), `:restart` (`:never` default, `:on-failure`, `:always`), `:restart-delay` (seconds or NIL), `:user` (account name or NIL), `:environment` (alist of strings), `:working-directory` (a role or NIL), `:after` (list; `:network` is the one portable name), `:log` (`:default`, or `(:file "name.log")`) |
| `requirement` | `:format` (a backend's `backend-format`), `:name`, `:version` (a relation string such as `">= 3.24"`, or NIL) |
| `hook` | `:phase` (`:pre-install` `:post-install` `:pre-remove` `:post-remove`), `:shell` (`:sh` or `:powershell`), `:script` (text) |
| `signing` | `:identity` (a `stack-secrets:secret-ref`; anything else is a `type-error`, so key material cannot be put there), `:options` (plist, the backend's) |

`+payload-roles+` is `(:program :library :helper :resource :documentation :license :configuration :data)`.

**Icons.** `(icon-image icon-set size)` returns a SIZE x SIZE image-protocol image: the source of that size as decoded, else the smallest larger source resized down (`resize-image`, Lanczos3), else the largest source resized up. `(icon-png icon-set size)` is its PNG octets. `(icon-set-largest-size icon-set)` is the largest source side. Backends write the sizes of their own list that do not exceed it (at least the smallest of the list).

## Features: what a target cannot express

`(application-features application)` returns the features a description uses, a list of `(feature . subject)` in a fixed order (the table's order, subjects in description order):

| Feature | Used when | Subject |
|---------|-----------|---------|
| `:console-entry-point`, `:gui-entry-point` | the **primary** entry point is of that kind | the entry point |
| `:commands-on-path` | an entry point has `:on-path` | the entry point |
| `:icons` | an icon set | the icon set |
| `:desktop-entry` | a desktop entry | the desktop entry |
| `:file-associations`, `:url-schemes`, `:autostart` | the desktop entry has mime types, URL schemes, autostart | the desktop entry |
| `:service-system-scope`, `:service-user-scope` | a service of that scope | the service |
| `:service-restart` | `:restart` is not `:never` | the service |
| `:service-restart-delay`, `:service-user-account`, `:service-environment`, `:service-working-directory`, `:service-dependencies`, `:service-log-file` | the slot is set | the service |
| `:os-requirements` | a requirement (of any format; a backend ignores those of other formats) | the requirement |
| `:install-hooks` | a hook | the hook |
| `:signing` | a signing object | the signing object |

`(backend-capabilities backend)` is the list of features the backend can express. `(unsupported-features application backend)` returns one `unsupported-feature` condition object (a `warning`, not signalled) per used feature that is not a capability; a backend method may add or remove some. This is a set difference over data, so it is plain code (decision 5).

**The service model** (decision 4), as each first-slice backend maps it:

| | systemd (`.deb`) | launchd (`.app`) | Windows service (portable) |
|---|---|---|---|
| system scope | unit in `usr/lib/systemd/system/` | no: a daemon needs an installer (`.pkg` follow-up) | yes |
| user scope | unit in `usr/lib/systemd/user/` | agent plist | no: Windows has no per-user services |
| start `:auto` / `:manual` | `WantedBy=` and enable in `postinst` / not enabled | `RunAtLoad` true / false | `Automatic` / `Manual` |
| restart | `Restart=no|on-failure|always` | `KeepAlive` false / `{SuccessfulExit: false}` / true | recovery actions (`sc failure`) |
| restart delay | `RestartSec=` | `ThrottleInterval` | recovery delay |
| user account | `User=` | no (agents run as the user) | service account |
| environment | `Environment=` | `EnvironmentVariables` | the service key's `Environment` value |
| working directory | `WorkingDirectory=` | `WorkingDirectory` | no |
| after `:network` | `After=`/`Wants=network-online.target` | no (launchd has no ordering) | `Tcpip` dependency |
| log file | `StandardOutput=append:` | no in this slice | no |

## Backends and generic functions

`package-backend` is the base class; initarg `:architecture` (a string such as `"amd64"` or `"arm64"`; default the host's), reader `backend-architecture`.

| Generic function | Returns | Who defines methods |
|------------------|---------|---------------------|
| `(backend-format backend)` | a keyword: `:deb`, `:app`, `:windows-portable`, `:pwa` | backend |
| `(backend-os backend)` | `:linux`, `:darwin`, `:windows`, `:web` | backend |
| `(backend-capabilities backend)` | list of features | backend |
| `(role-directory backend application role)` | the role's directory in the package, `/`-separated, relative, ending in `/` (`""` is the root) | backend, for every role |
| `(application-problems application backend)` | list of `application-problem` objects (not signalled); method combination `append` | protocol (target-independent checks) and backend (its own) |
| `(unsupported-features application backend)` | list of `unsupported-feature` objects | protocol; backend may refine |
| `(validate-application application backend)` | T. Signals each unsupported feature with `warn`, then `invalid-application` (an error holding the problems) when there are problems; restart `continue` returns NIL and lets the caller go on | protocol |
| `(stage-application application backend)` | a fresh `install-tree` | backend; it starts from `(stage-payloads application backend)` |
| `(package-file-name application backend)` | the package's file name | backend |
| `(entry-point-path entry-point application backend)` | the path in the package of an entry point's executable (with `.exe` on a Windows backend when that is the staged file) | protocol |
| `(build-package application backend &key output-directory overwrite)` | a `package-result` | backend primary method; the protocol's `:around` method validates first and refuses to replace an existing file |
| `(sign-package result backend signing &key store)` | the result | described here, not built in this slice: the default method signals `package-unsupported-operation` |

A backend's `application-problems` method specialises the backend argument only; the protocol's method specialises both, so the protocol's problems come first in the appended list.

**Target-independent problems** (`problem-kind`, subject): `:missing-entry-point` (no entry point; the application), `:missing-executable` (an entry point whose executable is in no `:program` payload; with a backend whose OS is `:windows`, `<executable>.exe` counts), `:unknown-entry-point` (a service naming no entry point; the service), `:duplicate-destination` (two payload files landing on one path; the path), `:missing-source` (a payload source that does not exist; the payload), `:bad-icon` (a source that is not a square PNG; the source).

`build-package`'s `:around` method: `validate-application` (so its warnings and its error reach the caller's handlers), then the output directory (default the current directory) is created, then an existing file or directory of the result's name signals `package-exists` (restart `continue`: replace it) unless `:overwrite` is true. A directory is removed before the new one is written (0.3.0), so no file of the old package stays.

## The install tree

Backends stage into memory, not onto the host's file system: NTFS has no mode bits, and the same tree must become a tarball on any OS.

| Function | Does |
|----------|------|
| `(make-install-tree)` | an empty tree |
| `(tree-add-file tree path content &key mode)` | CONTENT is octets, a string (UTF-8) or a pathname (read when needed). Default mode `#o644`. Parents are added as directories of mode `#o755`. Returns the entry |
| `(tree-add-directory tree path &key mode)` | an explicit directory |
| `(tree-entries tree)` | the entries sorted by path (a directory before what it holds) |
| `(tree-entry tree path)` | the entry or NIL |
| `tree-entry-path`, `-type` (`:file` / `:directory`), `-mode`, `-size`, `(tree-entry-octets entry)` | |
| `(tree-file-string tree path)` | a file's content as a string, for the text files backends write |
| `(tree-archive-entries tree &key prefix directories)` | the list `write-archive-bytes` takes: `(name octets :mode mode)`, names prefixed; with DIRECTORIES, directory entries too (names ending in `/`) |
| `(write-tree tree directory)` | writes the tree under DIRECTORY (modes set where the OS has them); returns DIRECTORY |

Paths are `/`-separated and relative. An absolute path, an empty segment, `.` or `..`, or a backslash is `invalid-tree-path`. A path added twice is `duplicate-tree-path` (restart `continue`: the new entry replaces the old one). Directory paths may be given with or without the final `/`; `tree-entry-path` has none.

`(stage-payloads application backend)` returns a tree with every payload file under its role's directory with its mode, and the layout file (below). The primary entry point's executable is always `#o755`. A payload source that is missing signals `missing-payload-source` (restart `use-value`: another source; `continue`: leave the payload out).

`(make-package-result :path p :application a :backend b :tree tree)` → `package-result-path`, `-application`, `-backend`, `-format` (the backend's), `-paths` (the tree's entry paths), `-size` (bytes of the file; of every file below it when the path is a directory), `(package-result-checksum result &key (algorithm :sha256))` (lower-case hex; a directory has none: NIL).

## Run time: finding the installed directories

A packaged app must find its resources (web assets, data files, a helper executable) wherever the package put them. `stage-payloads` writes `app-package.sexp` into the `:program` directory:

```lisp
(:name "hello" :version "1.2.3" :format :deb
 :roles ((:program . "") (:resource . "../../share/hello/") …))   ; relative to the program directory
```

The app loads `app-package-protocol/runtime` (no packaging code, no dependencies besides UIOP):

| | |
|---|---|
| `app-package-runtime:*layout-directory*` | NIL: the directory of the running executable. Tests and development bind it |
| `(installed-p)` | true when the layout file is there |
| `(layout)` | the plist, or NIL |
| `(role-directory role)` | the absolute directory pathname, or NIL when not installed or the role is unknown |
| `(resource-path relative &key (role :resource))` | a file below a role's directory, or NIL |

The layout file is read with `*read-eval*` NIL. A UI app passes `(role-directory :resource)` to its static-file handler and finds a helper executable with `(resource-path "cl-stack-webview-helper" :role :helper)`.

## UI applications

- An entry point is `:console` or `:gui`. A GUI entry point starts in its window with no console: on Windows the executable is built with `cl-repo bundle --gui` (`bundle-application :gui t`), and only an executable without a `bundle.sexp` gets the GUI subsystem set in its staged copy; a `.app` opens from Finder; a desktop entry has `Terminal=false`.
- Natives are in the `:program` payload already (`cl-repo bundle` puts them in `lib/`, or beside the executable on Windows). So are helper programs beside such a library: cl-repo 0.57.0 copies them with it (the manifest's `:helpers`). Another helper executable is a payload of role `:helper`: every first-slice backend puts `:helper` in the program directory. Until cl-stack-webview#10 is fixed, a bundled app finds the helper of the build machine's store, not its own. Web assets are a payload of role `:resource`.
- What a UI backend needs that it does not export yet is an issue on that backend, not a workaround here.

## Image building

`app-package-protocol/bundle`: `(bundle-command system &key output compression gui target miser asdf work strip-level (cl-repo "cl-repo"))` is the argument list, program first: `("cl-repo" "bundle" SYSTEM "--output" DIR "--compression" "--gui")`, absent options left out. `(bundle-application system &key directory output compression gui target miser asdf work strip-level cl-repo)` runs it in DIRECTORY through process-protocol and returns the bundle's directory: the one cl-repo prints last, or with a cl-repo before 0.57.0 the output directory (default `dist/<system>/` under DIRECTORY). `:gui t` needs 0.57.0; the report of the failure says so. A failure, or a program that cannot be started, is `bundle-failed` (`bundle-failed-command`, `-exit-code` or NIL, `-output`), restarts `retry` and `use-value` (a directory that already holds the bundle).

**A world for the browser** (0.3.0, cl-repo 0.59.0 or later): `:target "emscripten/wasm32"` with `:miser`, a checkout of Miser whose WebAssembly VM is built, and optionally `:asdf`, `:work` (the work directory, kept for the next build) and `:strip-level`. The manifest then has `:executable nil`, `:world`, `:vm`, `:keep-functions`.

**What a bundle is** comes from its manifest, `bundle.sexp` (cl-repo 0.57.0; format in cl-repository's `docs/reference.md`), not from file names. Both functions are in the core system, for backends:

- `(bundle-manifest directory)`: the property list (`:executable`, `:application-type` `:console` or `:gui`, `:libraries`, `:helpers`, `:data`, `:licenses`, `:os`, `:arch`, …), or NIL without one. One that cannot be read, or of another `:bundle-format` than 1, is `invalid-bundle-manifest`.
- `(entry-point-bundle entry-point application backend)`: the manifest of the bundle whose program, or world, the entry point runs, or NIL.

A directory without a manifest is packaged as before. The deb and macOS backends need nothing from the manifest: they keep the bundle's layout, in which libraries and helpers have their place.

## Conditions

All errors are `app-package-error`.

| Condition | Readers | Restarts |
|-----------|---------|----------|
| `invalid-application` | `invalid-application-problems`, `-application`, `-backend` | `continue` |
| `application-problem` (an error object held by the above) | `problem-kind`, `problem-subject`, `problem-message` | |
| `unsupported-feature` (a `warning`, not an `app-package-error`) | `unsupported-feature-name`, `-subject`, `-backend`, `-reason` | `muffle-warning` |
| `invalid-tree-path` | `tree-path-error-path` | |
| `duplicate-tree-path` | `tree-path-error-path` | `continue` |
| `missing-payload-source` | `missing-payload-source-payload` | `use-value`, `continue` |
| `package-exists` | `package-exists-path` | `continue` |
| `package-unsupported-operation` | `unsupported-operation-name`, `-backend` | |
| `bundle-failed` | see above | `retry`, `use-value` |
| `invalid-bundle-manifest` | `invalid-bundle-manifest-path`, `-reason` | |

Reports name the application, the backend's format and the subject.

## Backend: `.deb` (`app-package-backend-deb`)

`(make-deb-backend &key architecture (section "utils") (priority "optional"))`. Format `:deb`, OS `:linux`. File name `<name>_<version>_<architecture>.deb`. Written with compression-protocol only (`ar`, `tar.gz`): no `dpkg`, so it builds on any OS.

| Role | Directory |
|------|-----------|
| `:program`, `:helper` | `usr/lib/<name>/` |
| `:library` | `usr/lib/<name>/lib/` |
| `:resource` | `usr/share/<name>/` |
| `:documentation`, `:license` | `usr/share/doc/<name>/` |
| `:configuration` | `etc/<name>/` (listed in `conffiles`) |
| `:data` | `var/lib/<name>/` |

- **Commands.** An `:on-path` entry point is `usr/bin/<name>`, a two-line `sh` script that `exec`s the executable with its arguments and `"$@"` (compression-protocol's tar writer has no symlinks).
- **Desktop entry.** `usr/share/applications/<name>.desktop`: `Type=Application`, `Name`, `Comment`, `Exec` (the primary entry point by absolute path, `%U` when there are mime types or URL schemes), `Icon=<name>`, `Terminal` (`true` for `:console`), `Categories`, `Keywords`, `MimeType` (mime types, then `x-scheme-handler/<scheme>`), lists `;`-terminated. Autostart: the same file also at `etc/xdg/autostart/<name>.desktop`.
- **Icons.** `usr/share/icons/hicolor/<s>x<s>/apps/<name>.png` for s in 16 24 32 48 64 128 256 512.
- **Services.** `usr/lib/systemd/system/<service>.service` or `usr/lib/systemd/user/<service>.service`, as the service table (`Type=simple`; a log file is `/var/log/<name>/<file>` with `LogsDirectory=<name>`; a working directory is staged as a directory). `postinst` runs `systemctl daemon-reload` and, for `:auto` system services, `systemctl enable --now <service>.service`; `prerm` runs `systemctl disable --now`; `postrm` reloads. User-scope units are installed, not enabled: that is the user's `systemctl --user enable --now`. Every `systemctl` call is guarded by `[ -d /run/systemd/system ]`. Scripts start with `#!/bin/sh` and `set -e`; user hooks of shell `:sh` follow the generated part of their phase. A phase with nothing to do has no script.
- **control.** `Package`, `Version`, `Architecture`, `Maintainer`, `Installed-Size` (KiB, rounded up), `Depends` (requirements of format `:deb`, `name (relation)`), `Section`, `Priority`, `Homepage`, `Description` (the summary; the long text folded as continuation lines, a blank line as ` .`). `md5sums` lists every data file in path order. `control.tar.gz` holds `./`, `control`, `md5sums`, then `conffiles` and the scripts that exist (`preinst`, `postinst`, `prerm`, `postrm`; mode 755); `data.tar.gz` holds `./` and every directory and file, names starting with `./`. Dates are fixed, so the same description gives the same bytes.
- **Problems it adds:** `:missing-maintainer`, `:missing-summary`, `:bad-version` (a Debian version starts with a digit).
- **Capabilities:** all features except `:signing`.
- **Text as data** (exported, so it is checked without unpacking): `(control-file application backend)`, `(desktop-file application backend)`, `(systemd-unit application service backend)`, `(maintainer-script application backend phase)` (NIL when the phase has nothing).
- **CI on Linux** (job `install`; `scripts/check-deb.sh` does the part that installs nothing): package a sample, `dpkg-deb --info` and `--contents`, compare with `dpkg-deb --build` of the same tree (control fields, file list, modes, owner ids, sizes), `lintian`, `sudo dpkg -i`, run the command, `systemctl is-enabled` and `is-active` the unit, `dpkg -r`, `dpkg -P`. The package of a real `cl-repo bundle` build is the demo's part.

## Backend: macOS `.app` (`app-package-backend-macos`)

`(make-macos-app-backend &key architecture (minimum-system-version "11.0") (install-location "/Applications") (archive :tar.gz))`. Format `:app`, OS `:darwin`. The tree's root is `<Display Name>.app/`. With `:archive :tar.gz` the package is `<name>-<version>-macos-<architecture>.app.tar.gz` (modes kept, so it can be built on Windows); with `:archive nil` it is the `.app` directory.

| Role | Directory (under `<Display Name>.app/Contents/`) |
|------|-----------|
| `:program`, `:helper` | `MacOS/` |
| `:library` | `MacOS/lib/` (where `cl-repo bundle` links them: `@executable_path/lib/`) |
| `:resource` | `Resources/` |
| `:documentation` | `Resources/doc/` |
| `:license` | `Resources/licenses/` |
| `:configuration` | `Resources/etc/` |
| `:data` | `Resources/data/` |

- **`Info.plist`** (XML plist through xml-protocol): `CFBundleName`, `CFBundleDisplayName`, `CFBundleIdentifier`, `CFBundleVersion`, `CFBundleShortVersionString`, `CFBundleExecutable`, `CFBundlePackageType` `APPL`, `CFBundleInfoDictionaryVersion` `6.0`, `CFBundleIconFile`, `LSMinimumSystemVersion`, `NSHighResolutionCapable` true, `CFBundleURLTypes` for URL schemes. `PkgInfo` is `APPL????`.
- **Icons.** `Resources/<name>.icns`: `image-protocol:icon-images` of the largest source for `:icns` (16 32 64 128 256 512 1024, never enlarged), encoded as `:icns`.
- **Services.** A user-scope service is `Contents/Library/LaunchAgents/<identifier>.<service>.plist` (where `SMAppService` looks; `launchctl bootstrap` takes it as it is): `Label` (`<identifier>.<service>`), `ProgramArguments` (absolute, under the install location), `RunAtLoad`, `KeepAlive`, `ThrottleInterval`, `EnvironmentVariables`, `WorkingDirectory` (absolute; the directory is staged). A system-scope service has no file and `launchd-plist` returns NIL for it.
- **Problems it adds:** `:missing-identifier`.
- **Capabilities:** `:gui-entry-point` `:icons` `:desktop-entry` `:url-schemes` `:service-user-scope` `:service-restart` `:service-restart-delay` `:service-environment` `:service-working-directory`. Not expressible in an `.app` alone: a console primary entry point (no terminal), commands on PATH, file associations (this slice), autostart (login items need `SMAppService`), system-scope services, service accounts, dependencies and log files, OS requirements, hooks, signing (this slice).
- **Signing and notarization (described, not built).** `make-signing :identity <secret-ref> :options (:entitlements <file> :hardened-runtime t :notarization <secret-ref>)`; `sign-package` will run `codesign` (and `notarytool`, `stapler`) through process-protocol on macOS, resolving the references against a secrets store at that moment. Until then the bundle is unsigned and `sign-package` signals `package-unsupported-operation`.
- **Text as data:** `(info-plist application backend)`, `(launchd-plist application service backend)`.
- **CI on macOS:** bundle and package the demo app, unpack, `plutil -lint` both plists, start the app's executable, `launchctl bootstrap gui/<uid>` the agent, check it runs, `bootout`.

## Backend: Windows portable (`app-package-backend-windows`)

`(make-windows-portable-backend &key architecture (archive :zip))`. Format `:windows-portable`, OS `:windows`. The tree's root is `<name>-<version>-windows-<architecture>/`; with `:archive :zip` the package is that name plus `.zip` (deflate; a zip entry carries no Unix mode, which Windows does not need), with `:archive nil` the folder.

| Role | Directory |
|------|-----------|
| `:program`, `:library`, `:helper` | the root (DLLs beside the executable, as `cl-repo bundle` puts them) |
| `:resource` | `resources/` |
| `:documentation` | `doc/` |
| `:license` | `licenses/` |
| `:configuration` | `config/` |
| `:data` | `data/` |

- **Executables.** An entry point's executable is `<executable>.exe` in the payload. The program of a bundle with a manifest is staged as it was built; one that the manifest calls `:console` is the problem `:console-bundle` for a `:gui` entry point. Another executable of a `:gui` entry point (no manifest: another tool, an older cl-repo) gets PE subsystem 2 (Windows GUI) in its staged copy. A file that is not a PE image is the problem `:not-a-pe-executable`. `(pe-subsystem octets)` → `:console`, `:gui` or another keyword; `(set-pe-subsystem octets kind)` → fresh octets.
- **Icon.** `<name>.ico` in the root: `image-protocol:icon-images` of the largest source for `:ico` (16 24 32 48 64 128 256, never enlarged), encoded as `:ico`. Putting the icon into the executable's resources is a follow-up.
- **`install.ps1` / `uninstall.ps1`** (per user, no elevation except the service part): a Start Menu shortcut with the icon for the desktop entry, URL schemes under `HKCU\Software\Classes`, autostart in the `Run` key, user hooks of shell `:powershell`. The scripts are there only when there is something for them to do. File associations are not written: Windows associates by file extension and the description has MIME types only (follow-up).
- **Services.** `services.json` (json-protocol), one object per service: `name`, `displayName`, `description`, `binPath`, `arguments`, `startType` (`Automatic` / `Manual`), `account`, `dependencies`, `environment`, `recovery` (`restart`, `delaySeconds`; null when the service is not restarted). `binPath` is relative to the folder; the script makes it absolute. `install.ps1 -Services` registers them from that file (`New-Service`, `sc.exe failure`, the `Environment` value) and needs elevation; `uninstall.ps1 -Services` removes them. **A service program must answer the service control manager**; a plain console program registered this way is listed and configurable but stops with error 1053 when started. The service host for a Lisp image is a follow-up; this slice writes and registers the definition.
- **Capabilities:** `:console-entry-point` `:gui-entry-point` `:icons` `:desktop-entry` `:url-schemes` `:autostart` `:service-system-scope` `:service-restart` `:service-restart-delay` `:service-user-account` `:service-environment` `:service-dependencies` `:install-hooks`. Not: commands on PATH, file associations, user-scope services, service working directory and log file, OS requirements, signing.
- **Text as data:** `(service-definitions application backend)` (the parsed list), `(services-json application backend)`, `(install-script application backend)`, `(uninstall-script application backend)`.
- **CI on Windows:** bundle and package the demo app, expand the zip, run the executable, check the subsystem of a GUI build, run `install.ps1 -Services`, compare `sc.exe qc` with `services.json`, `uninstall.ps1 -Services`.

## Backend: PWA (`app-package-backend-pwa`)

`(make-pwa-backend &key …)`. Format `:pwa`, OS `:web`. The package is the directory `<name>-<version>-pwa/`, or with `:archive :zip` a zip with the files in its root. It runs from any directory of any static host with HTTPS: every address in it is relative. Options, page API and hosting notes are in the [README](https://github.com/egao1980/app-package-backend-pwa#readme).

| Role | Directory | Kept for a start with no network |
|------|-----------|---|
| `:program`, `:library`, `:helper`, `:resource` | the root | yes |
| `:configuration` | `config/`; the worker also writes it below `/config/` for Lisp | yes |
| `:data` | `data/` | no: documents that change by themselves |
| `:documentation`, `:license` | `doc/`, `licenses/` | no |

- **Generated:** `index.html`, `manifest.webmanifest`, `pwa.js` (starts the worker, registers the service worker), `worker.js` (VM, world, configuration, storage), `sw.js`, icons of 192 and 512 pixels, a maskable one, `favicon.ico`. A page, worker or icon of the application's own is used in place of the generated one.
- **Installable or refused:** `:missing-icons`, `:small-icon` (none of 512 pixels), `:bad-start-url`. **Works offline or refused:** `:page-file` (the page loads something missing, outside the application or not kept), `:page-without-file`, `:missing-file`, `:reserved-path`. **A program that can be called or refused:** `:not-a-world`, `:missing-entry-function`, `:function-not-kept` (stripping removed it).
- **Updates:** the cache is named after the content of the kept files. A new build is downloaded beside the running one and starts when every tab of the application was closed. The page says so (`:update-notice`, or the event `pwa-update`). No `id` in the manifest: it would be resolved against the host's root.
- **Saved worlds** (0.2.0): with a kept function `save`, `lisp.saveWorld()` keeps the running world in the browser (origin private file system, gzip) and the next start goes on from it. It fits one build; one that is damaged, of another build or held by another tab gives way to the shipped world, and `lisp.saved` says why. Demo: [`harness/web-worker-repl`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/web-worker-repl).
- **Moved to the worker** (0.3.0): `pwa.start(config, { transfer: () => ({ canvas }) })` moves what the worker has to own, such as an `OffscreenCanvas`. A script of `:worker-scripts` takes it with `pwaWorker.ontransfer`, before the world starts, and `pwaWorker.post` goes to `lisp.onpost`. Demo: [`harness/web-worker-drawn-ui`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/web-worker-drawn-ui).
- **Threads** (`:threads N`) take the VM with threads. The host has to send COOP and COEP: `(response-headers backend)` is the list, and without `:host-headers t` there is an `unsupported-feature` warning. The page names the missing headers in place of a broken start.
- **Capabilities:** `:gui-entry-point` `:icons` `:desktop-entry` `:file-associations` `:url-schemes`. Not: commands, console programs, services (Lisp runs while a page of the application is open), autostart, OS requirements, hooks. URL schemes other than `web+…` and the browsers' list, and media types without `:file-extensions`, are warned about.
- **Text as data:** `web-manifest`, `index-page`, `worker-script`, `page-script`, `service-worker`, `response-headers`.
- **Demo:** [`harness/pwa-packaging`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/pwa-packaging): installability, offline start and an update from one build to the next, in Chrome.

## Contract decisions (for the owner's review)

| # | Question (issue) | Decision | Why |
|---|------------------|----------|-----|
| 1 | What exists (Q1) | Build on `cl-repo bundle`; ask compression-protocol for `ar` (#66) and image-protocol for ICO / ICNS (#19); report what cl-repository#350 must add | Step 0 above. No archive, image or build code is written here |
| 2 | Where the executable comes from (Q2) | A description takes a built tree (`dist/<name>/`) as a payload. Driving the build is `app-package-protocol/bundle`, optional | The owner's suggestion. A package can then be made from any executable, and tests need no build |
| 3 | Cross-building (Q3) | Backends stage into an in-memory tree with modes and write archives with stack libraries. `.deb`, `.app.tar.gz` and the Windows zip are built on any OS; only the executable inside is per OS. Signing, notarization and MSIX need their platform | It is checked on the Windows workstation and for real in CI on each OS |
| 4 | Service model (Q4) | One `service` class; the table above says what each target maps and what it warns about | Three systems, about ten common notions; the differences are features |
| 5 | Rules (Q5) | Capabilities are a set of feature keywords per backend and required fields are plain checks. policy-protocol comes in with the first target that has layered rules: snap confinement, sandbox entitlements, MSIX capabilities | The owner's suggestion: real rules through the logic family, simple checks as code. A set difference needs no rule engine |
| 6 | First slice (Q6) | Protocol, `.deb` + systemd, `.app` + launchd, Windows portable zip + service definition. Each other format is a follow-up issue naming what the contract gives it | As the lane was set |
| 7 | Staging target | A tree in memory, not a directory | NTFS has no modes; one tree feeds tar, zip, `ar` and a directory |
| 8 | No symlinks in the tree | Commands on PATH are `sh` wrappers | compression-protocol's tar writer writes none; ask when a format needs one |
| 9 | Finding files at run time | A layout file beside the executable and a dependency-free runtime system | The same app code works from `/usr/lib`, an `.app` and a folder; it is what UI apps need for assets and helpers |
| 10 | GUI on Windows | `cl-repo bundle --gui` builds the program; the backend sets the PE subsystem only in the staged copy of an executable without a `bundle.sexp` | Since cl-repo 0.57.0 (cl-repository#350) the program is built for it and has safe standard streams. The header change (two bytes, the same change SBCL makes) stays because decision 2 promises a package from any executable |
| 11 | Windows service start | Definition and registration only | A service must speak to the service control manager; that host is its own piece of work |
| 12 | macOS output | `.app` in a `tar.gz` | A zip from compression-protocol carries no Unix modes; `.dmg` and `.pkg` are follow-ups |
| 13 | Signing | `signing` holds a `secret-ref`; `sign-package` exists and is unsupported in this slice | No key material in a description; the reference is resolved only when signing runs |
| 14 | Names | `app-package-protocol`, `app-package-backend-{deb,macos,windows}` | The stack's `<name>-protocol` / `<name>-backend-<target>` pattern; `macos` and `windows` hold later formats of that OS (`.dmg`, `.pkg`, MSI) as further backend classes |
| 15 | MSI in the first slice | No | An MSI is a compound file with a database and a cabinet; writing one without a tool is a project of its own |
| 16 | The program of a PWA (#1481) | The world is the entry point's `:executable` | One description serves every target; `:missing-executable` needs no second home |
