# Java and Python libraries from Common Lisp

How to call a Java or Python library from a cl-stack app, and what the stack ships for it. Prefer a cl-stack protocol when one covers the need. These routes are for libraries the stack has no equivalent for, and for the JVM backends on ABCL.

## Java

There are two routes, and they don't mix:

| Route | Runtime | Use it for |
|-------|---------|-----------|
| **ABCL** (real JVM) | ABCL 1.9.x on a JDK | Anything on the classpath: `java:jstatic`, `java:jnew`, `java:jcall`, `java:add-to-classpath`. The JVM backends below. |
| **OpenLDK** (no JVM) | SBCL, outside Windows | Pure-Java jars translated to Lisp: small utility libraries, no JVM process |

### Maven dependencies

[`asdf-java`](https://github.com/egao1980/asdf-java) 0.3.1 resolves a system's Maven artifacts at ASDF load: `(:maven-dependencies "java" :artifacts ("org.apache.pdfbox:pdfbox:3.0.4"))` in the `.asd`. Coordinates may name a packaging and a classifier, in Maven's order (`group:artifact:jar:natives-linux:version`). Resolution, transitive dependencies included, goes to coursier or Maven, and all systems share one classpath set by default. `asdf-java:system-classpath` returns the jars for `java:add-to-classpath` (ABCL) or the OpenLDK classpath. Version clashes between systems signal `classpath-conflict`.

### ABCL backends

They bind themselves on `#+abcl`. On other implementations they load stubs that signal when called.

| System | Version | Role |
|--------|---------|------|
| [`cl-stack-icu4j`](https://github.com/egao1980/cl-stack-icu4j) | **79.1.0** | ICU4J 79.1 jar on the classpath, plus a Lisp API over `com.ibm.icu.*` |
| [`unicode-backend-icu4j`](https://github.com/egao1980/unicode-backend-icu4j) | **0.1.2** | `unicode-protocol` on ICU4J |
| [`i18n-backend-icu4j`](https://github.com/egao1980/i18n-backend-icu4j) | **0.1.1** | `i18n-protocol` on ICU4J |
| [`l10n-backend-icu4j`](https://github.com/egao1980/l10n-backend-icu4j) | **0.1.2** | `l10n-protocol` on ICU4J |
| [`http-backend-java`](https://github.com/egao1980/http-backend-java) | **0.1.1** | `http-protocol` / `ws-protocol` on `java.net.http` (HTTP/1.1, HTTP/2, WebSocket) |
| [`event-backend-nio`](https://github.com/egao1980/event-backend-nio) | **0.1.2** | `event-protocol` on NIO `Selector`. Prefer it over libuv on ABCL. |

ABCL needs a JDK, and CFFI on ABCL needs the JNA jars on `CLASSPATH`. CI setup and the other ABCL pitfalls are in [multi-impl.md](../multi-impl.md#abcl-pitfalls-agents--ci). A gRPC backend on the JVM (`grpc-backend-java`) is planned ([grpc.md](grpc.md)).

### OpenLDK on SBCL

[`java-backend-openldk`](https://github.com/egao1980/java-backend-openldk) **0.2.0** (nickname `ldk-java`) loads Java libraries on SBCL through [OpenLDK](https://github.com/atgreen/openldk) 1.0.2, which translates JVM bytecode to Lisp. OpenLDK is an unmodified `cl-stack-systems` import. The loader calls only `openldk.interop`.

Jars come from [`asdf-java`](https://github.com/egao1980/asdf-java): list the artifacts with `:maven-dependencies` (transitive dependencies, coursier or Maven) and add an `:ldk-classpath` component. Loading the system puts the jars on the OpenLDK classpath, no init code:

```lisp
(defsystem "my-app"
  :defsystem-depends-on ("java-backend-openldk") ; brings asdf-java
  :components ((:maven-dependencies "java" :artifacts ("org.apache.commons:commons-lang3:3.17.0"))
               (:ldk-classpath "openldk")   ; :from "java" picks a component; default the first
               (:file "app")))

(ldk-java:jstatic "java.lang.Math" "max(II)" 3 4)   ; => 4
```

From code: `(ldk-java:add-system-classpath "my-app")`. Single jars without a resolver: `(ldk-java:add-maven-jar "g:a:v" :sha256 "…")`, which downloads with `cl-stack-http` and checks SHA-256 with `crypto-protocol` (load a `crypto-backend-*` and a `cl-stack-http` backend first). The `:ldk-maven-jar` component is deprecated in 0.2.x: it signals `ldk-java:deprecated-component` (a `style-warning`).

Limits:
- `JAVA_HOME` must point to a JDK 25, which supplies the class library. OpenLDK can fetch Temurin itself, but only on Linux.
- No Windows: OpenLDK uses `sb-posix:mmap`, which Windows SBCL doesn't export. The download, checksum and `system-jars-to-add` code still loads there.
- The `:maven-dependencies` route needs `coursier`/`cs` or `mvn` on `PATH`, and has no per-jar SHA-256 pin.
- Not every JDK class is implemented. For example, `java.security.MessageDigest` is missing, so Commons Codec `DigestUtils` fails.
- Licence: OpenLDK is GPL-3.0-or-later with the Classpath exception. `java-backend-openldk` itself is MIT.

Demo: [`java-ldk-demo`](https://github.com/egao1980/java-ldk-demo) calls Commons Lang `StringUtils.reverse` on SBCL with no JVM.

## Python

Two backends call Python objects from Lisp. Both take the interpreter and the packages from [`asdf-python`](https://github.com/egao1980/asdf-python), so a system lists its Python packages in the `.asd` and needs no init code.

```lisp
(defsystem "music-analysis"
  :defsystem-depends-on ("python-backend-cffi")
  :components ((:python-requirements "python" :packages ("numpy>=2") :python-version "3.14")
               (:cffi-python "python-cffi")
               (:file "analysis")))
```

| Need | Route |
|------|-------|
| Call Python in-process: objects, callbacks, numpy without copies, asyncio | [`python-backend-cffi`](https://github.com/egao1980/python-backend-cffi) 0.6.0. CPython embedded in the Lisp image through CFFI. SBCL, CCL and ECL on x86-64 or arm64, and ABCL (JVM, through JNA); a C compiler only on ECL. See the tables below. |
| Call Python from any Lisp, or keep Python in its own process | [`python-backend-py4cl2`](https://github.com/egao1980/python-backend-py4cl2) 0.1.1 over [py4cl2](https://github.com/digikar99/py4cl2) 2.10.0.1 (a fork that also starts with the bash 3.2 of macOS). Python runs as a subprocess; values cross as text (large numpy arrays as `.npy` files). `(:py4cl2-python "py4cl2")` in the `.asd`. |
| Install the Python packages a system needs | [`asdf-python`](https://github.com/egao1980/asdf-python) 0.4.2: `(:python-requirements "python" :packages (…))`. Installs at ASDF load into a venv shared across systems (uv or pip). `:python-version "3.14"` or `"3.14t"` picks a uv-managed interpreter. `:lock "pylock.toml"` installs a lock file. Conflicts, version mismatches and concurrent installs are conditions with restarts. |
| Run a Python script or tool and read its output | [`process-protocol`](process.md) (`uv run …` as a subprocess), with JSON over stdout via `json-protocol` |
| Drive a live Python session: eval, debugger, inspector, trace | [`repl-backend-python`](https://github.com/egao1980/repl-backend-python) 0.1.1 ([repl.md](repl.md)). Values come back as printed text. Alpha. |
| Exchange data with Python | `arrow-protocol` (Arrow IPC / Parquet), `messagepack-protocol`, `json-protocol`. `pickle` is not supported ([STDLIB-MODULES.md](../STDLIB-MODULES.md)). |

### python-backend-cffi

| | |
|--|--|
| Python versions | 3.13, 3.14, 3.15, free-threaded 3.14t and 3.15t. A detector reads the loaded library's version and picks a runtime class; each version has its own file. The interpreter comes from uv, and libpython is found from the venv. Tested on Linux for all five, on macOS for 3.14, on Windows for 3.14 and 3.14t |
| Lisp calls Python | `py-call`, `py-eval`, `py-exec`, `py-import`, `py-attr`, `py-method`, `py-item`, `py-compare`, `py-operator` (`py+` …), `do-python`, `with-python-context`. Numbers, strings, bytes, lists, tuples and dicts convert; anything else is a `python-object` |
| Python calls Lisp | A Lisp function passed to Python is a callable, from any Python thread. Lisp objects appear as `lisp.Object` proxies and come back as the same object. Module `lisp`: `lisp.eval`, `lisp.function`, `lisp.symbol_value` |
| CLOS classes as Python types | `py-export-class` makes a Python type per CLOS class (`from lisp.types import Account`): calling it runs `make-instance`, slots are attributes through their readers and writers, generic functions are methods. Bases follow the class precedence list; Python can subclass them |
| Errors | Python exception → `python-error`. Lisp error in a callback → `lisp.LispError`; back in Lisp the original condition is signalled again. `throw`, `return-from` and restarts cross Python frames (`lisp.LispUnwind`) |
| Arrays | No copy in either direction, through [`buffer-protocol`](https://github.com/egao1980/buffer-protocol): `py-buffer` views Python memory (numpy, `array`, `bytearray`); `py-memoryview` shows a `:static` / `:foreign` buffer to Python and keeps it alive while Python holds a view; `with-python-view` shows a `:lisp` vector for a scope, pinned so the GC can't move it |
| Async | System `python-backend-cffi/async` on [event-protocol](event-protocol.md) promises: `py-await`, `py-promise` (works with `gather` and task groups), `py-async-function`, `do-python-async`, `with-python-async-context`, `define-python-async-module` (wrappers that await or return promises). Lisp bodies run on a pool that grows while bodies wait, so nested awaits don't run out of threads. Cancellation and timeouts go both ways |
| Modules and classes | `define-python-module` makes a Lisp package of functions from a module (arglists from `inspect.signature`); `define-python-class` subclasses Python classes with Lisp methods. A module cache keeps the compiled wrappers per module version: numpy takes 0.01 s on later starts |
| Lisps | SBCL, CCL 1.14 and ECL 26.5 on x86-64 or arm64, and ABCL 1.9 on JDK 21+, one host file each, loaded by the same system. Per-host differences are in the table below |
| Limits | One interpreter per image, and `stop-python` is final. The first start in a venv wraps a module live (numpy 0.3–1 s); later starts load the cache. Open gaps are listed in the repository README |

| | SBCL | CCL | ECL | ABCL |
|--|--|--|--|--|
| Lisp exits through Python frames | yes | yes | yes | yes |
| Python threads call Lisp | yes | Linux, FreeBSD x86-64 (not macOS) | yes | yes |
| `:lisp` vectors to Python without a copy | pinned for a scope (`with-python-view`) | no (`copy-buffer`; `:static` buffers share) | yes, any time (the GC never moves them) | no (`copy-buffer`; `:static` buffers share) |
| needs a C compiler | no | no | yes (a small shim, built at load) | no (JNA) |
| Python 3.13 | yes | yes | yes | with `-Xss8m` (else a clear condition at start) |
| CI | Linux, macOS, Windows | Linux, macOS arm64 | Linux, macOS arm64 | Linux |

Inside the stack, Python serves only as a test oracle. Gold vectors come from CPython libraries (`holidays`, `exchange_calendars`, `codecs`, `email`, `dateutil`), generated with `uv run` and frozen as fixtures. See [datetime.md](datetime.md) and the encoding-protocol and cl-stack-calendars test data.

The [Python to Common Lisp](https://egao1980.github.io/python-to-cl/) site has worked examples: py4cl2 with PyTorch and transformers on its [PyTorch page](https://egao1980.github.io/python-to-cl/pytorch.html).
