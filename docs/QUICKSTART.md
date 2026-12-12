# cl-stack + cl-repository quickstart

This page is the 5‑minute path. It is a living doc. Update it when a wave feature ships (a new package, a pin bump or a user-facing API). The cookbooks go deep on single tasks, and this page stays short.

| Piece | Role |
|-------|------|
| [`cl-repository`](https://github.com/egao1980/cl-repository) | The install transport: OCI packages on GHCR plus platform overlays (native libs, grovel cache) |
| [`cl-stack`](https://github.com/egao1980/cl-stack) (this repo) | The curated stack hub: briefs, cookbooks, pins, issues |
| `ghcr.io/egao1980/cl-systems/*` | The published systems you load with `cl-repo:load-system` |

The stack has three layers: a **protocol** (generics), then a **backend** (wire/OS), then a **facade** (`cl-stack-*`, Python-grade DX). See [API.md](API.md).

---

## 0. Prerequisites

| Tool | Notes |
|------|--------|
| [Roswell](https://roswell.github.io/) + SBCL | `ros install sbcl-bin` |
| `cl-repo` | The only interface, locally and in CI |

Consumer installs need no C toolchain. The native libraries ship in overlays.

---

## 1. Use the project

A directory with an `.asd` or a `qlfile` is a project. The defaults are `https://ghcr.io` / `egao1980/cl-systems`.

```bash
cl-repo sync
cl-repo test
cl-repo publish
```

You need no `CL_SOURCE_REGISTRY` and no `ql:quickload`. A missing `:depends-on` or qlfile name is published, then installed.

`cl-repo install alexandria` pulls one system outside a project. CI checks out only the repo under test and calls `test-system.yml@main`.

---

## 2. Current stack pins (bump when publishing)

| System | OCI tag | Notes |
|--------|---------|--------|
| `cl-repository-client` | **0.33.0** | Bootstrap from `ghcr.io/egao1980/cl-repository/…`. The release tag publishes the client systems there. Check with `cl-repo --version` (cl-repository#347). 0.33.0: `cl-repo run` / `cl-repo ros` with stdin not a terminal (CI, a pipe) start the Lisp with its debugger off, so an unhandled error exits 1 instead of 0 (`CL_REPO_DEBUGGER=1` keeps it, `=0` turns it off); `cl-repo install` also installs the dependency closure, `--no-deps` for the package alone (cl-repository#413). 0.32.1: the client tests need no sb-posix or sb-alien: file identity from cl-stack-pathlib, environment changes from process-protocol (cl-repository#381). 0.32.0: the client no longer compiles or loads ironclad; OCI SHA-256 / SHA-512 digests come from crypto-protocol 0.7.1's built-in code, byte for byte the same and faster when streaming (SHA-256 214 → 263 MiB/s on SBCL); only `sha256` / `sha512` digests are accepted; the QL exporter keeps ironclad's MD5 for itself (cl-repository#378). 0.31.3: crypto-protocol and asn1-protocol join the client tree. 0.31.2: in CI (the `ci` action, `test-system.yml`, `test-system-impl.yml`, `publish-source.yml`) a `:client-tree` lock entry at another version than the runner's client uses the client's copy (`client-tree` input, default `accept`) and leaves `cl-repo.lock` as committed; local runs still default to `error` (cl-repository#375). 0.31.1: the running client's own package gets no lock entry and is never installed from cl-systems (0.31.0 tried `cl-oci:0.31.0`, 404, cl-repository#375); the client carries encoding-protocol 0.8.1, which ABCL reads (cl-repository#373). 0.31.0: `cl-repo.lock` also locks packages the project loads from the client's own tree, marked `:client-tree t`; when the running client has another version of one, sync and test fail with `client-tree-version-mismatch` unless `--client-tree install` (the locked version, for the project) or `--client-tree accept` (the client's, into the lock) says which to use, also `CL_REPO_CLIENT_TREE`. A client-tree package over a dependency the project loads from the install tree goes into the install tree too, so the project no longer recompiles the client's copy (cl-repository#172, #182). 0.30.9: canned CI publish keeps the systems the client runs (fast-http via dexador) through the dependency walk and the packager load, so a newer install-tree copy (fast-http 0.3.1) no longer fails the publish (cl-repository#370; 0.30.8 covered the load only). 0.30.7: a sync pulls the published version when the installed copy is below a `:version` floor and its `.asd` has no `:version` (cl-utilities at a commit tag, trivial-garbage 0.21; cl-repository#367). `cl-repo test` fails when a test's `continue` skips the suite (#365). A stale provides link no longer counts as an install (#148). `cl-repo lock` in a project locks its dependency closure (#159). An edit in the same second as the last compile is compiled again (#201). `cl-repo run` leaves `SBCL_HOME` to the `sbcl` it starts (#153). A test image killed by a signal says so (#210). The fasl lock covers CCL (#173). CI: `cl-repo` on PATH in test jobs (#150), self-hosted impl legs no longer change Roswell's default Lisp (#314), JNA cached (#303), setup-client swaps the tree in at the end (#177). 0.30.6: a secondary system (`foo/bar`) publishes as package `foo` (cl-repository#184). `:cl-repo (:install (:with ("foo/acp")))` puts a secondary's dependencies into the package, so the `(:feature (:or) …)` workaround can go (cl-repository#164). A `:ci :with` name the checkout defines is a local root (cl-repository#330). A secondary below its floor names its own version (cl-repository#308). A sync no longer pulls a stale carrier the closure does not need (cl-repository#329). 0.30.5: `cl-repo publish` pushes with `CL_REPO_REGISTRY_TOKEN`, `GITHUB_TOKEN` + `GITHUB_ACTOR` or Docker's config, so a local publish works (cl-repository#188, #200). A truncated response is retried as a connection error only (cl-repository#161). 0.30.4: a sync pulls the newer version when the installed copy is below a `:version` floor and its `.asd` reads the version from a file (usocket `version.sexp`). An error for a floor no release meets names the published versions (cl-repository#362). 0.30.3: tag lookups read every page of a registry answer (GHCR sends 100 tags a page), so sync, install, `cl-repo info` and check-pins pick the newest version of a package with more than 100 tags (cl-repository#360). 0.30.2: `cl-repo.ros` run straight from an installed client tree (`ros -L ccl-bin/1.14 +Q -- ~/.cl-repository-client/cl-oci-<ver>/roswell/cl-repo.ros`) finds its dependencies under CCL and SBCL (cl-repository#355). 0.30.1: a bundled cl-stack-ssl app runs from a clean directory on macOS, Linux and Windows (cl-repository#351). An unhandled error exits 1 (#352). What the runtime and the bundled libraries link from outside the OS goes into `lib/` too (Homebrew zstd, #353, #350). 0.30.0: `cl-repo bundle` saves an SBCL executable from the `.asd` `:entry-point`, with native libraries in `dist/<name>/lib/`. 0.29.0: `cl-repo init <name> [--template library|protocol|app]` makes a first-party project that passes `cl-repo test` as created. 0.28.0: `cl-repo test --coverage` prints sb-cover coverage of the project's own code, `--coverage-min N` fails under N%, LCOV / HTML reports (cl-repository#320). Since 0.27.56: a busy registry (429, 5xx) is retried, publishes included (cl-repository#246). `cl-repo prune` removes superseded versions from the store (cl-repository#245). `cl-repo test` fails a test image that exits 0 before the suite finished (cl-repository#276, #280). A sync pulls a stale installed tree again instead of failing (cl-repository#283, #295). The store follows `XDG_DATA_HOME` (cl-repository#294). An install adds only its new directory to the source registry and no longer rescans the whole store (`CL_REPO_FULL_RESCAN` brings the old full scan back; cl-repository#299). App packaging and other Lisps: cl-repository#350. Other notes: installs `:defsystem-depends-on` (e.g. `asdf-native`) before reading the `.asd`. A package drops sibling `.asd` files it does not provide (cl-repository#117). A sync without a lock resolves to the newest published version (cl-repository#167). Lock entries carry digest and registry (cl-repository#163). A qlfile-only project gets its entries' closure (cl-repository#170). `cl-repo ros` starts with `+Q` (cl-repository#166). Parallel images share the fasl root under a flock (cl-repository#162, SBCL off Windows). `uiop` / `asdf` / SBCL contribs never become install requests, so a project on `http-backend-dexador` 0.2.0 installs without pulling `uiop:3.1.1` (cl-repository#171). Pulls private packages with credentials from `CL_REPO_REGISTRY_TOKEN`, `GITHUB_TOKEN` or Docker's config (cl-repository#186). An unreachable registry costs one failed request, not retries for every package, and a sync from a current lock sends none (cl-repository#179). `cl-repo --version` prints the client's release (cl-repository#189). The client's own build prints nothing on stdout and keeps its compiler output back unless `CL_REPO_VERBOSE=1` (cl-repository#194). `cl-repo run -- ecl` and `cl-repo ros -L ccl-bin` / `-L abcl-bin` read the startup form, which no longer has SBCL-only `#A` strings (cl-repository#190, #203). A stale lock entry below a package's version floor moves to the installed version that meets it (cl-repository#196). A system the client runs itself (encoding-protocol, http-protocol, ...) gives way to the copy the project syncs, its secondary systems included, so `encoding-protocol/cjk` from 0.4.0 is found (cl-repository#180). An installed system resolves to its own install, not another package's bundled `.asd` (cl-repository#199). With several releases of a dependency in the client tree (`~/.cl-repository-client` after additive upgrades), the newest one loads, not the first in path order (cl-repository#207). A registry `.asd` with `#.` forms is read as data, so a `:version` floor on a system the client runs older (cl-stack-code → `event-backend-libuv` 0.2.4) is met by the installed copy (cl-repository#220). Looking up a secondary system of one the client runs no longer reloads it (cl-repository#208). A package with no `:version` (cl+ssl) installs under the tag it was pulled by, and `cl-repo.lock` never records a system-name anchor's digest (cl-repository#216). A package published only at commit tags resolves to the commit its `latest` anchor names, not the alphabetically last one (cl-repository#230). The digest cache is plain strings any Lisp reads (cl-repository#231). Own-copy and client-tree searches stay behind the pin (cl-repository#233). A `latest` install with no anchor locks the package's only tag (cl-repository#236). An install directory records its index digest, so a tag pushed again is pulled again from a lock, and the mixed-lines error names the stale trees (cl-repository#226) |
| `cl-stack/meta` | hub git | ASDF metapackage: `pins/stable.pins` + `(cl-stack:apply-pins …)` |
| `json-protocol` | **0.3.0** | encode/decode + serdes `:json`. 0.3.0 adds `:style :python` (indent, sort-keys, ensure-ascii, separators) for output identical to `json.dumps`. Load `json-backend-jzon` (default) or `json-backend-yason`. Nick `stack-json` · [cookbook](cookbooks/json.md) |
| `json-backend-jzon` | **0.3.1** | Default JSON backend (com.inuoe.jzon). JSONL + event pull |
| `json-backend-yason` | **0.3.1** | alternate JSON backend (yason) |
| `yaml-protocol` | **0.3.2** | YAML 1.2 native parser. Tag escapes decode as UTF-8 (0.3.2). JSON⊂YAML same Lisp mapping. Serdes `:yaml`. Block output without trailing blanks. A shared alist is an anchored mapping |
| `openapi-protocol` | **0.3.0** | OpenAPI 3.1 emit + Clack `document-app` (`stack-openapi`). 0.3.0: problem `detail` is the message only (`problem-detail-text`), 413 says `Connection: close`, query strings via `query-params` (openapi-protocol#4). 0.2.1: components emitted as JSON Schema 2020-12 with percent-encoded `$ref`s. 0.2.0: `add-operation` binds path / query / body with schema-protocol on http-server-protocol routes, 422 problem+json, `make-document :router` (openapi-protocol#2) |
| `xml-protocol` | **0.4.2** | well-formed XML 1.0 + NS Infoset / events / writer. 0.2.0: exported `xml-escape` (writers, prompt tags). 0.3.0: XPath 1.0 (`xpath-select` / `xpath-value` / `xpath-compile`; lxml 438/451, 13 = libxml2 spec deviations). 0.4.1: loads and passes XPath on ECL. 0.4.2: CCL and ABCL too (CI legs). Serdes `:xml`. Nick `stack-xml` · [cookbook](cookbooks/xml.md) |
| `xml-backend-native` | **0.1.3** | default XML backend (XXE-safe Lisp parser). 0.1.3: char refs past #xFFFF on ABCL |
| `html-protocol` | **0.1.3** | Lenient HTML parse/serialize + tiny CSS `select`. Comment data cannot close its comment. Nick `stack-html` · [html-protocol](capabilities/html-protocol.md) |
| `html-backend-plump` | **0.1.3** | default HTML backend (plump). No empty text nodes |
| `plump` | **2.0.0** | lenient HTML/XML parser (html pin) |
| `array-utils` | **1.3.0** | plump dep |
| `io-protocol` | **0.2.0** | Object streams (`read-object` / `write-object`). Nick `stack-io` · [cookbook](cookbooks/io.md) |
| `io-socket` | **0.10.1** | deadline-bounded binary socket streams, listeners (accept, TLS accept), UDP with multicast, Unix-domain sockets (SBCL, CCL, ECL, ABCL) and Windows named pipes: idle timeouts, absolute deadlines, io-protocol conditions · [io](capabilities/io.md) |
| `babel` | **0.5.0** | UTF-8 octets ↔ string ([text-unicode](capabilities/text-unicode.md)) |
| `closer-mop` | **1.0.0** | MOP portability |
| `usocket` | **0.8.9** | portable sockets |
| `ip-protocol` | **0.2.0** | IPv4/IPv6 + CIDR (`stack-ip`). IPv6 text in RFC 5952 form (ip-protocol#3). IPv4 tails in IPv6 text, `ipv4-mapped` / `normalize-ip`, an IPv4 network contains `::ffff:a.b.c.d`, ASCII digits only (ip-protocol#2, #5) · [ip-protocol](capabilities/ip-protocol.md) |
| `dns-protocol` | **0.3.0** | DNS record queries (A, AAAA, MX, TXT, SRV, CNAME, PTR, NS, SOA), strict wire codec, EDNS0. dnspython parity (cl-stack#588). `server-resolver` (server list, failover, search list, EDNS padding, strict / opportunistic privacy) for encrypted backends (0.3.0, dns-protocol#3) · [brief](capabilities/dns.md) |
| `dns-backend-doh` | **0.1.0** | DNS over HTTPS (RFC 8484): POST / GET over http-backend-async, HTTP/2, URI templates, bearer token / headers, client certificate, own CA, SPKI pins, bootstrap addresses, padding. Strict by default (dns-protocol#3) |
| `dns-backend-dot` | **0.1.0** | DNS over TLS (RFC 7858, Android "Private DNS"): port 853 over io-socket/tls, name + SPKI pin checks, client certificate, pipelined reuse, padding. Strict by default (dns-protocol#3) |
| `dns-backend-stub` | **0.1.2** | Pure-Lisp stub resolver: UDP over io-socket, TCP fallback, resolv.conf / Windows settings, timeouts and retries |
| `cl-ppcre` | **2.1.2** | regex |
| `serapeum` | **0.1.0** | utilities (collections / itertools slice) |
| `string-case` | **0.0.2** | serapeum dep |
| `parse-number` | **1.8** | serapeum dep |
| `trivial-file-size` | **0.1.0** | serapeum dep |
| `trivial-macroexpand-all` | **0.1.0** | serapeum dep |
| `parse-declarations-1.0` | **1.0** | serapeum dep |
| `unicode-protocol` | **0.1.2** | UCD/normalize/case/IDNA/breaks/uset (`stack-unicode`) · [cookbook](cookbooks/unicode.md) |
| `unicode-backend-cl-unicode` | **0.1.1** | Portable default unicode backend. IDNA map no longer loops on repeated mapped input (0.1.1) |
| `unicode-backend-sbcl` | **0.1.0** | SBCL `sb-unicode` (no `:idna`) |
| `unicode-backend-icu` | **0.1.1** | ICU4C CFFI backend |
| `unicode-backend-icu4j` | **0.1.2** | ICU4J / ABCL (auto-bind `#+abcl`) |
| `cl-stack-icu` | **79.1.2** | ICU4C 79.1 overlays + CFFI (linux/darwin/windows). Loads through `asdf-native`, keg-only Homebrew `icu4c` fallback |
| `cl-stack-icu4j` | **79.1.1** | ICU4J 79.1 jar + ABCL bridge |
| `java-backend-openldk` | **0.2.0** | Java jars on SBCL without a JVM (OpenLDK 1.0.2; jars from asdf-java `:maven-dependencies` + `:ldk-classpath`, or one Maven jar + SHA-256; JDK 25 class library; not Windows) · [foreign-runtimes](capabilities/foreign-runtimes.md) |
| `i18n-protocol` | **0.1.0** | locale / MF2 / plural / catalogs (`stack-i18n`) |
| `i18n-backend-icu` | **0.1.1** | ICU4C i18n |
| `i18n-backend-icu4j` | **0.1.1** | ICU4J i18n (auto-bind `#+abcl`) |
| `l10n-protocol` | **0.1.0** | collate / numfmt / date / locale case (`stack-l10n`) |
| `l10n-backend-icu` | **0.1.1** | ICU4C l10n |
| `l10n-backend-icu4j` | **0.1.2** | ICU4J l10n (auto-bind `#+abcl`) |
| `cl-stack-idna` | **0.1.0** | `to-ascii` / `to-unicode` facade (`stack-idna`) |
| `bordeaux-threads` | **0.9.4** | portable threads / bt2 ([concurrency](capabilities/concurrency.md)) |
| `atomic-protocol` | **0.1.2** | atomic references, 64-bit counters, flags, lock-free push / pop-all, `cas` on places (`stack-atomic`); lock-free on SBCL, CCL, ECL, ABCL. 0.1.2: fences around ECL's relaxed CAS, so pushes are safe on arm64 (python-backend-cffi#51) ([concurrency](capabilities/concurrency.md#atomics-atomic-protocol)) |
| `cl-stack-config` | **0.3.1** | env + `.env` (python-dotenv syntax) + TOML + INI (read as Python's `configparser` reads it: whole-line comments, lowercased option names), typed settings (`load-into`) ([config](capabilities/config.md) · [cookbook](cookbooks/config.md)) |
| `tomlet` | **0.1.0** | TOML parser (config pin) |
| `toml-protocol` | **0.1.0** | TOML decode + emit |
| `toml-backend-tomlet` | **0.1.0** | tomlet decode + first-party emit |
| `http-protocol` | **0.5.3** | Wire client. `proxy-kind` :https for an `https://` proxy (TLS to the proxy, never cleartext), `proxy-tls-unsupported` for backends that cannot (http-protocol#53). Basic auth via encoding-protocol. `http-body-pipe` + H2 request DATA. `:auto` codecs. CE gzip/br/zstd/**snappy** (a missing codec backend is probed once). Multipart boundaries: 128 random bits from a process-local state, and an in-memory part that contains the boundary gets a new one. `:files` / multipart content must be a stream, a string or octets, checked when the file or part is made. Content-Encoding bodies decode as they arrive: a gzip or br event stream reaches the reader event by event (`stream-read-available`, 0.5.0, http-protocol#47; snappy still decodes the whole body at once). `http-client-defaults` exported for backend-specific client keys (0.4.6, http-backend-async#94) |
| `cl-stack-http` | **0.3.0** | requests-like facade (`stack-http`). JSON via `json-protocol`/jzon. Re-exports the `http-protocol` response readers and conditions. Proxy precedence as in requests: a request `:proxy`, then the session's, then the environment under `:trust-env`. `:trust-env nil` never reads `*_proxy` (cl-stack-http#34, #35). `:auto` off Windows: async (libuv) → dexador for blocking and `-async` calls (0.3.0, cl-stack-http#32; event-backend-libuv#31 fixed). A bound `*http-backend*` serves calls with no `:backend` / `:preferred` (cl-stack-http#33). No event-loop wiring needed |
| `quri` | **0.7.4** | URI parse / resolve / encode (fork). 0.7.4: IP literals are checked (RFC 3986 3.2.2), so `http://[::1` and `http://[zz]/` signal `uri-malformed-string`. |
| `cl-stack-pathlib` | **0.14.0** | CLOS path + FS (`stack-pathlib`; 0.14.0: `:mode` set at file creation (`open(2)` with the mode, umask as `os.open`), no readable window for secrets; 0.13.0: `file-identity` (device + inode, volume serial + file index on Windows) and `same-file-p` on SBCL, CCL, ECL, ABCL; memory/zip signal `unsupported-operation`; 0.12.2: `octets-hash` 2.3 → 1.1 µs via `encode-base16`; 0.12.1: SHA-256 from crypto-protocol, no own copy; 0.12.0: `which` tries PATHEXT on Windows; 0.11.1: UTF-8 decoding delegates to encoding-protocol; 0.11.0: `utf8-decode :partial`, UTF-8 `zip://` escapes; `zip://`; snapshot-store GC (`snapshot-store-ids` / `-delete`); ranged reads, SHA-256, atomic + `:expected-hash` / `:mode` writes, `fs-chmod` / `(setf fs-mode)`, gitignore matcher, `grep`, `stat`; `with-temp-*` / `rmtree` / `copytree` / `which`). `symlink-p` on Windows = reparse point · [conditions](cookbooks/conditions.md) |
| `datetime-protocol` | **0.6.0** | Instant / duration / period / date / zone / recurrence (`stack-datetime`). 0.6.0: RFC 3339 / ISO fields range-checked (datetime-protocol#19, part), `print-rfc3339 :fraction-digits`, `local-offset-zone`. 0.5.0: `lunar-longitude` (Moon's apparent longitude, Meeus ch. 47 full table 47.A, checked against example 47.a and JPL DE421) and `nutation-in-longitude`. 0.4.0: Ethiopian calendar (`fixed-from-ethiopic`, `ethiopic-new-year-date`, `ethiopic-dates-in-gregorian-year`), every 1 Meskerem 1900–2100 EC checked. 0.3.0: Solar Hijri (Persian) calendar, astronomical noon rule, every 1 Farvardin 1206–1498 checked against the Tehran Calendar Center table. 0.2.0: Chinese / Korean / Vietnamese lunisolar with a `:zone` meridian, GB/T 33661 leap months, checked month by month against HKO, KASI and Hồ Ngọc Đức · [cookbook](cookbooks/datetime.md) |
| `cl-stack-tzdata` | **2026.6.0.1** | IANA tzdb (TZif). No OS zoneinfo |
| `cl-stack-calendars` | **0.75.0** | Holidays / business days / exchange sessions / event-schedule. XNYS / XNAS on the `"NYSE"` calendar (Rule 7.2 + special closures). 0.75.0: ER answers from dated facts (Ministry of Information reports, each cited) over the corpus, provenance `:attested`; no rules, no estimated dates (#249). 0.72.0–0.74.0: former states under ISO 3166-3 codes, registry only, coverage only where the sources reach, no chaining to successors: CSHH (1947–1992, 186 decree rows), DDDE (1952–1990, gold 1990), YUCS (1973–2003), CSXX (2003–2006, union + Serbia), ANHH (1955–2010), VDVN (1946, 1959–1976), BYAA (1948–1991, the USSR rules); aliases DD YU AN VD, never CS; YDYE and Sikkim not built (#166). 0.69.0–0.71.0: 12 states date-holidays never had (WS MO TL MH TV FM PW SB KI NR from their statutes, MV BT from yearly lists) in `list-country-calendars`; no corpus to fall back on, so years outside a coverage signal `calendar-out-of-range`; TP/TPTL→TL and GEHH→KI resolve; QA PS TM MN not built (#166). 0.66.0–0.68.0: 14 African codes (MU NA SH GA BW MR GQ ST BI GW KM ER GM SZ) on rule calendars from their statutes, decrees and yearly notices; coverage only where the sources reach (MU 2015–2027, KM from 2026, GM 2020–2026, …), estimates named as estimates, the corpus answers the rest; EH LR DJ CF stay on the corpus (#166). 0.63.0–0.65.0: 18 Pacific, Caribbean and Gulf codes (CC CX SX BQ PY GU PF TO CK NF AS SR BN FJ CW AW PR BH) on rule calendars from their laws, notices and circulars; `:coverage` may have gaps (BN, FJ: list years only), the corpus answers the rest; VI stays on the corpus (#166). 0.60.0–0.62.0: 15 small European states and territories (GI JE GG IC MC IS LI AX MK ME XK MD AL VA IM) on rule calendars from their statutes, weekend rules as logic modules, gold from the official lists where one exists; BA stays on the corpus (#166). 0.57.0–0.59.0: the 18 Commonwealth Caribbean codes (TT BB BS GD KN MS AG BM JM KY TC GY DM LC AI BZ VC VG) on rule calendars from their Holidays Acts, gold from the official lists; `country-calendar` answers years outside a starter's `:coverage` from the corpus (#166). 0.56.0: the old engine is deleted (its 1990–2050 answers frozen as the test oracle); `*calendar-engine* :legacy` signals `calendar-engine-removed` (0.55.x is the last release with it). 0.55.0: corpus, data and exchange calendars on the logic engine too (listed days as facts; exchange notices, rules and bases joined by rules), `explain-holiday` `:listed` cites the row, `define-proclaimed-days` for new countries (docs/NEW-COUNTRY.md), aliases for renamed states (BU→MM, ZR→CD, HV→BF, DY→BJ, RH→ZW, NH→VU, AIDJ→DJ, GEHH→KI, TP→TL). 0.54.1: on logic-protocol / logic-backend-datalog 0.8.0, cold years 1.0–2.6× the legacy engine. 0.54.0: observance (substitute days, in lieu, passes, decree transfers) is decided by Datalog rule modules, one per statute (logic-protocol); `explain-holiday` gives status, authorities and the proof; `*calendar-engine* :legacy` keeps the old year maps for one release; MY-KUL 2007-01-02 and the US in-lieu collision corrected (#159, #160). 0.52.0–0.53.0: the logic engine as a shadow, checked against the old one on every calendar 1990–2050 (#150). 0.51.2: `"SG"` 2000–2007 from the MOM releases of 1999–2006 (Hari Raya Puasa 27 Dec 2000 and 25 Nov 2003, Deepavali 8 Nov 2007, Polling Days 2001 and 2006; #154). 0.51.1: the Thaipusam estimate uses datetime-protocol 0.5.0 `lunar-longitude`. 0.51.0: `"SG"` from the MOM yearly lists 2008–2027 with Holidays Act s. 4(2) Sunday days (#128), `"MY-KUL"` Kuala Lumpur Federal Territory days (Thaipusam, Hari Wilayah Persekutuan, Nuzul Al-Quran) for XKLS (#129). 0.50.0: `"NYSE"` (XNYS / XNAS) is an exchange calendar built from the NYSE's own record (`data/exchanges/calendars/NYSE.sexp`): modeled from 1953 and `calendar-out-of-range` before (`calendar-coverage` `(1953)`; exchange calendars take `:coverage`), Lincoln's Birthday / Columbus Day / Armistice Day to 1953, Election Day, the 1959 Saturday policy, every 1953–1969 closing (1963 Kennedy, 1968 King, the 1968 paperwork-crisis Wednesdays, 1969 snow, Eisenhower, Apollo 11) as notices with `:issued` / `:published`, XNYS paperwork-crisis hours 1969–1970 and pre-1970 early closes / late opens. Gold 1953–2030 (1953–1969 from the NYSE record with per-day sources) (#50). 0.49.0: the CME family (XCME XCBT XCEC XNYM) on CME Group's Globex calendars per product group (`:product-group` on `find-exchange` and every exchange session function: equity, interest-rate, FX, energy, metals, grains), no-settlement Globex holidays (`exchange-settlement-day-p`, `exchange-trade-date`), every day of the CME 2009-2022 schedules checked. 0.48.0: `"CN"` cites 令第513号 (2007 放假办法) from www.gov.cn (#92). 0.47.0: BVMF XTSE XSAU XTAE on their exchange calendars (B3 lists and Ofícios Circulares: no early closes, Ash Wednesday 13:00, US-DST hours eras; TMX notices, no New Year's Eve early close; Tadawul Eid notices, weekend eras and corrected hours; TASE vacation schedules with the Hebrew-calendar rules, Sunday/Friday hours and the 2026 Monday–Friday week): every #49 MIC on its exchange calendar. 0.46.0: XSES XKLS XIDX XPHS XBKK XSTC on their exchange calendars (MOM lists and SGX RN 8.2.1 half days, 12:30 to 2017-11-12, CNY eve via `lunar-new-year-eve`; KLSE/Bursa lists with Kuala Lumpur holidays and half-day eves 2010–2023; IDX lists, cuti bersama via the new `"ID-CUTI"` calendar, COVID-era hours; PSE memoranda and hours eras from 2020; SET on TH-BANK; HOSE yearly notices). 0.45.0: XNSE XBOM XIMC XASX on their exchange calendars (NSE yearly and partial-modification circulars 2009–2026 on the Maharashtra list, budget weekend sessions, Muhurat 2026 as `:special-sessions`; BSE on the NSE list; MCX 2025 morning/evening holidays, secondary; ASX Trade calendars with the June King's Birthday and 14:10 early closes by era). A later notice's opening revokes an earlier closure. 0.44.0: XHKG XSHG XSHE XSGE XINE XDCE XZCE on their exchange calendars (SEHK circulars, weather closures, Lunar New Year eve half days; SSE/SZSE notices with the 2003-05-06..09 SARS closure; SHFE/INE notices, Saturday 2002-09-28, no night session before a statutory holiday or during the 2020 suspension via `:after-weekday-closure` / `:every-day` regular rules with `:overnight nil`; DCE/CZCE secondary). 0.43.0: XTKS XOSE XKRX XTAI on their exchange calendars (TSE Rule 3 and half-holidays to 2009, morning session to 11:00 before 2011-11-21; OSE holiday trading from 2022-09-23 and night-session eras; KRX lists, year-end closing day, first trading day 10:00 via `:regular` late-open rules, CSAT 10:00–16:30; TWSE closures checked day by day against TWSE statistics, Saturday sessions 2000 and 2006–2018). 0.42.0: exchange-calendar engine for the Asia-Pacific and MENA MICs (notices open weekend days, `:sessions` per-day hours, `:special-sessions` such as Muhurat with `exchange-special-sessions-for-date`, `:sunday` / `:days` era hours, `src/exchange-date-functions.lisp`: KRX year-end, HK Lunar New Year eve, last weekday of the year, TASE Hebrew-calendar days checked against every TASE Vacation Schedule 2013–2028). 0.41.0: XWAR XBUD XPRA XATH XIST on their exchange calendars (GPW lists, BSE resolutions with no trading on decreed working Saturdays, PSE calendars, ASE / Euronext Athens database, ISE/BIST lists with half days and the 2023 earthquake closure), hours eras from the exchange schedules (BIST lunch break to 2019-10-03). 0.40.0: the Nordics (XSTO XCSE XHEL XICE XOSL) on their exchange calendars (Nasdaq Nordic schedules 2008–2027, Oslo Børs lists; Stockholm half days, hours eras from SAXESS 2004, Iceland CET-clock close 2007–2009, Oslo 17:20 close 2008–2012), `"NO"` Ascension Day (#123), `"IS"` First Day of Summer fix (#124). 0.39.0: exchange trading-holiday calendars (`exchange-holiday-calendar`, provenance `:exchange`, `data/exchanges/calendars/`: the exchange's own rules and cited notices with `:issued` / `:published`) for XLON, IFEU, XLME, the Euronext markets (XPAR XAMS XBRU XLIS XDUB XMIL XMAT), XETR, XEUR, XEEE, XSWX, XWBO and XMAD, checked against `exchange_calendars` on every session, hour, early close and late open (exchange notices win, differences recorded). Late opens and `exchange-regular-sessions-for-date`. 0.38.0: `define-calendar :substitute-name` names substitute days (USFED `"Independence Day (observed)"`, AU `"… (substitute day)"`; GB keeps the gov.uk title), weekend-holiday policy (moved vs kept + substitute) documented. 0.37.0: `country-calendar` takes `:types` (`:public` `:bank` `:optional` `:observance`; deferring codes add the corpus rows of the non-public types to the starter), every corpus row of a date is kept (names joined `"; "`, type public over bank), `holiday-info`, `holiday-observance-type`, `calendar-holiday-types`. 0.36.0: `versioned-calendar` picks snapshots by `recorded-at` whatever the insertion order (`calendar-as-of :as-of` = greatest `recorded-at` on or before; ties go to the later add), thread-safe `add-calendar-snapshot`, functional `versioned-calendar-with-snapshot`, duplicate tags signal `duplicate-snapshot-version` (restarts `replace-snapshot`, `continue`). 0.35.0: `"SE"` (annandag pingst to 2004, nationaldagen from 2005) and `"FI"` (pyhäinpäivä; jouluaatto, juhannusaatto, pääsiäislauantai and vapunpäivä per vuosilomalaki § 4(3)) by statute era. Corpus SE / FI defer to the starters. 0.34.0: `"EE"`, `"LV"`, `"LT"` by statute era (LV 4 May from 2002, 24 December from 2007, the next working day off after a weekend 4 May / 18 November, every Cabinet transfer 2001–2026 as rest days and working Saturdays, the 2018 and 2023 one-off days; EE jõululaupäev from 2005; LT Joninės from 2003). Corpus codes defer to the starters. 0.33.0: `"RO"`, `"BG"`, `"GR"`, `"CY"` by statute era (RO Rusalii and 15 August from 2009, 24 January from 2017; BG no 1 November, Good Friday and Holy Saturday from 2010, the чл. 154(2) weekend rule from 2017 and the Council of Ministers transfers; GR the 1 May moves; CY the Central Bank list). Corpus codes defer to the starters. 0.32.0: `"HR"`, `"SI"`, `"SK"`, `"CZ"`, `"HU"`, `"PL"` by statute era (HR 2001/2002 reform, no 6 January 2002; SI no 2 January 2013–2016, 14 August 2023; SK 17 November 2001–2024, no 8 May / 15 September in 2026, 30 October 2018; CZ Velký pátek from 2016; HU Szenteste from 2026 and every munkarend transfer 2001–2026 as rest days and working Saturdays; PL Pentecost Sunday, 12 November 2018). Corpus codes defer to the starters. 0.31.0: `"IT"`, `"NL"`, `"DE"`, `"IE"`, `"PT"` and `"TARGET"` by statute era (IT 2 June from 2001 and the first Sundays of L. 54/1977, 17 March 2011, San Francesco 4 October from 2026; NL Koninginnedag Sunday → Saturday; DE the bundeseinheitliche days and Reformationstag 2017; IE S.I. 419/2001 and 50/2022 days, no weekend substitutes; TARGET 1999–2001 calendars and 31 Dec 1999 / 2001), `europe-statute-eras`. Corpus IT / NL / DE / IE / PT defer to the starters. 0.30.0: `"ZA"`, `"KE"`, `"NG"`, `"ZW"`, `"ZM"`, `"MW"`, `"MG"` by statute era with each statute's weekend rule (ZA s. 2(1) Monday without roll-over, KE s. 4, ZW s. 2(1), ZM s. 2(2), MW s. 4; NG declarations as rows) and every proclaimed, gazetted or declared day of the listed years (ZW Heroes' Day the second Monday of August, MW Kamuzu Day 14 May and Mother's Day 15 Oct, KE Mazingira Day from 2024 and Idd-ul-Azha only when gazetted, NG Democracy Day 29 May 2018, MG Ascension / Whit Monday / Eids from 2013), `yearly-list-statute-eras`. `"ET"` Enkutatash / Meskel / Timkat on the Ethiopian calendar. Corpus codes defer to the starters. 0.29.0: `"KZ"` without Ораза айт, Kurban ait (first day) and 7 January from 2006, the law 267 eras (25 October 1995–2008 and from 2022, 1 December 2012–2021, 7 May from 2013, 6 July from 2008, Nauryz 21–23 March from 2010, 15 March from 2027), the art. 5 weekend carry-over and every transfer decree 2000–2025. `"SN"` with the Grand Magal de Touba on 18 Safar (loi 2013-06) at its declared dates and the Monday after a Sunday Korité / Tabaski. Corpus KZ / SN defer to the starters. 0.28.0: `"EG"`, `"DZ"`, `"MA"`, `"IQ"`, `"KW"`, `"OM"`, `"IR"` hold each year's declared holidays (Eid blocks, extensions, moves, bridge days) by statute era (`*mena-statute-eras*`, `:issued` / `:published` rows): DZ without Easter days, IQ 3 October from 2020 and Law 12/2024, EG Sham el-Nessim and Thursday moves, MA 14 January from 2024, KW without 1 May, OM National Day 20–21 Nov from 2025, IR on the astronomical Solar Hijri calendar with the official lunar lists. AF Nowruz to 2021. `mena-confidence`. Corpus EG / DZ / MA / IR defer to the starters. 0.27.0: `"BD"` holds the government-office general and executive-order days of every holiday list 2013–2027 (2002–2012 from Bangladesh Bank copies, `:secondary`), 17 March / 15 August by era, 5 August from 2025, 7 November from 2026, working Saturdays, Friday-only weekend from 2001-11-10. `"PK"` the federal holidays at the notified Eid/Ashura/Milad dates 2004–2026, Iqbal Day to 2014 and from 2022, Youm-e-Takbeer, weekend eras. `bd-` / `pk-confidence`, tabular estimates only where no list exists. Corpus `"BD"` / `"PK"` defer to the starters. 0.26.0: `"IN"` holds the gazetted holidays of the Central Government offices at Delhi/New Delhi from every DoPT holiday O.M. 2002–2027 (Annexure-I: the 14 compulsory days incl. Mahavir Jayanti and the 3 Delhi picks; O.M. Islamic dates over tabular; 14 April and moon-sighting O.M.s; Annexure-II restricted holidays with `:restricted t`), `:issued` / `:published` on every row, 2028+ flagged by `in-provisional-year-p`. Corpus `"IN"` defers to the starter. 0.25.0: two Thai calendars, `"TH"` (government offices: Cabinet overviews and special days 2019–2026, 2000–2018 lower-confidence, `th-confidence`) and `"TH-BANK"` (every Bank of Thailand financial-institution list 2000–2027; XBKK attaches it), Buddhist days from the Thai lunar calendar (`thai-buddhist-day`: listed dates, then the Suriyayatra athikawan rule and 19-year athikamat cycle), the วันหยุดชดเชย rule by era (`*th-substitute-eras*`), `:issued` / `:published` on every decree row (#93). Corpus `"TH"` defers to the starter. 0.24.0: `"CN"` matches every State Council 放假 notice on www.gov.cn 2007–2027 (2027 notice, 2019 / 2020 amendments) and the 放假办法 of each era (1999, 2008, 2014, 2025), names every day off after its festival (`（补休）` / `（调休）` / `（休息日）`), 2000–2006 from secondary texts tagged lower-confidence (`cn-notice-confidence`), 2028+ flagged by `cn-provisional-year-p`. Corpus `"CN"` defers to the starter. 0.23.0: `"VN"` holds the government-office days off (Tết four days to 2013, five from 2014 as each notice placed them; Quốc khánh 2/9 plus the notice's adjacent day from 2021; 24/11 from 2026, 27/7 from 2027; nghỉ bù; the notices' hoán đổi days and làm bù Saturdays as working days, 2000–2027), 2028+ flagged by `vn-provisional-year-p`. Corpus `"VN"` defers to the starter. 0.22.0: `"MY"` holds the Holidays Act 1951 federal days at the JPM list dates 2008–2027 (Deepavali, Wesak and the Islamic days from the lists, the Agong's birthday, Awal Muharam, Maulidur Rasul, s. 8 additional days) with the s. 3 Sunday replacement. State days left out. 2028+ flagged by `my-provisional-year-p`. Corpus `"MY"` defers to the starter. 0.21.0: `"HK"` (Cap. 149 Schedule by era, Sunday substitutes, s. 6(2)), `"TW"` (行政機關放假日, 補假, 兒童節/清明, 2025 條例, DGPA 調整放假 / 補行上班 as working days), `"PH"` (every proclamation 2000–2027, Eid days, EDSA by year) and `"ID"` (hari libur nasional of every SKB 3 Menteri 2005–2027; cuti bersama only with `:cuti-bersama t`) match their gold, corpus defers to the starters. `tw-` / `ph-` / `id-provisional-year-p`. 0.20.0: `"KR"` matches the 관공서의 공휴일에 관한 규정 on every day 2000–2040 (부처님오신날, 제3조 대체공휴일 by era via the new `define-calendar :observance-pass`, 공직선거법 제34조 election days, 2026 노동절 / 제헌절, 임시공휴일; 2028+ flagged by `kr-provisional-year-p`), corpus `"KR"` defers to the starter. 0.19.0: `"AR"` matches its feriados on every day 2000–2040 (24 March, trasladables by era and Ley 27.399 art. 6, decree moves, turísticos and one-off feriados in `data/ar/transfers.sexp`; días no laborables left out), corpus `"AR"` defers to the starter. 0.18.0: `"MX"` has the LFT inauguration day (1 Dec to 2018, 1 Oct from 2024) and 21 March 2006, `"BR"` only feriados nacionais (Corpus Christi and Carnaval are pontos facultativos), `"PE"` adds Junín, Fuerza Aérea and Arica, corpus `"PE"` defers to the starter. 0.17.0: `"CA"` is the federal Canada Labour Code calendar (Victoria Day the Monday before 25 May, Canada Day 2 July after a Sunday, NDTR from 2021) and `"AU"` the national Fair Work Act subset with substitute days (no King's Birthday). 0.16.0: CL matches its feriados legales on every day 2000–2040 (Sábado Santo, Ley 19.668 / 20.299 moves, winter-solstice Pueblos Indígenas, Ley 20.215 / 20.983 Fiestas Patrias and 2 January as rules), corpus `"CL"` defers to the starter. 0.15.0: CO matches Ley 51/1983 (Emiliani Monday moves for Ascensión / Corpus Christi / Sagrado Corazón and 11 Nov, fixed 8 Dec) and Ley 2578/2026 (Chiquinquirá) on every day 2000–2040, corpus `"CO"` defers to the starter. 0.14.0: RU matches the production calendar on every day 2000–2027 (ст. 112 ч. 5 decrees cancel the automatic transfer, January transfers before 2013, 2027 decree; 2028+ flagged by `ru-provisional-year-p`), corpus `"RU"` defers to the starter. Since 0.6–0.19.0: KR / VN lunar holidays on their own meridians (KST, UTC+7), 2033 中秋 fixed, substitute days independent of rule order, every Hijri occurrence per year, composite/versioned keep working days, era-aware cited MENA/South-Asia weekends, thread-safe year-map cache, corpus queries outside 2000–2040 signal `calendar-out-of-range`. `find-calendar` by code carries every year of its proclamation/decree/gazette data (GB, RU, CN, IN, …). Corpus-only codes resolve to the corpus unless inferred rules reproduce it, and `calendar-provenance` says `:normative` / `:attested` / `:corpus-derived` / `:corpus` |
| `cl-stack-calendar-l10n` | **0.2.0** | localized calendar names (ICU) |
| `schema-protocol` | **0.2.4** | CLOS `defschema` (`stack-schema`). `emit-schema` / `parse-schema`. Bound messages `must be >= 1` / `<= N` / `in [a, b]` (schema-protocol#16) · [cookbook](cookbooks/schema.md) |
| `sql-protocol` | **0.4.0** | connectivity + pool (`stack-sql`). `(with-transaction (c :mode :immediate) …)`, `sql-busy-error` (sql-protocol#12) · [cookbook](cookbooks/sql.md) |
| `sql-query` | **0.3.0** | CLOS SQL DSL. 0.3.0: `emit-string-literal` dialect hook (backslash-safe hex literals) |
| `sql-query-sqlite3` | **0.2.1** | sqlite3 dialect. JSON columns through json-protocol (0.2.1) |
| `sql-query-postgres` | **0.2.1** | postgres dialect. JSON / JSONB through json-protocol (0.2.1) |
| `sql-query-mysql` | **0.1.0** | MySQL dialect: backticks, ON DUPLICATE KEY UPDATE, INSERT IGNORE, REPLACE; `mariadb-dialect` with RETURNING |
| `sql-orm` | **0.4.0** | CLOS ORM (`defmodel`). Schema algebra: `apply-ops-to-snapshot`, `alter-column-op`, `diff-schema :complete`, `reflect-schema` (SQLite, PostgreSQL) |
| `sql-migrate` | **0.2.1** | Alembic-style revision runner (`stack-sql-migrate`; each step's DDL + stamp in one transaction) · [cookbook](cookbooks/sql.md) |
| `diff-protocol` | **0.4.0** | Diffs as values (`stack-diff`): footprints, lazy content, apply / invert / compose / rebase / three-way. Sexp, text (Myers / histogram, diff3) and tree engines. `:unified` render + git-diff parse. Engine extension API (`register-diff-engine`, hooks, `make-conflict`) · [brief](capabilities/diff.md) |
| `revision-protocol` | **0.4.0** | Revision DAG (`stack-rev`): refs + tags with CAS (`replace-annotation` restart where `tag-rewrite-p`), as-of on recorded / valid time, walks, merge-base. Content, targets, resumable plans, projections, composite revisions. In-memory store + target · [brief](capabilities/revision.md) |
| `revision-backend-git` | **0.5.1** | revision-protocol over the git CLI (`stack-rev-git`). Full `refs/…` names used as given. Needs git ≥ 2.56 · [brief](capabilities/revision-backend-git.md) |
| `revision-backend-jj` | **0.3.2** | revision-protocol over the jj CLI (`stack-rev-jj`) · [brief](capabilities/revision-backend-jj.md) |
| `diff-backend-lisp-source` | **0.2.2** | diff engine `:lisp`: form-level diffs keyed like lisp-mcp locators (`stack-diff-lisp`) · [brief](capabilities/diff-backend-lisp-source.md) |
| `sql-query-csv` | **0.1.1** | CSV catalog dialect. Files read through csv-protocol: quoted fields may span lines (sql-query-csv#3) |
| `sql-backend-sqlite3` | **0.2.1** | sqlite3 connectivity. Errors while a statement runs (UNIQUE, BUSY, COMMIT with no transaction) signal sql-protocol conditions (sql-protocol#13) |
| `sql-backend-postgres` | **0.2.0** | postgres connectivity |
| `sql-backend-mysql` | **0.1.0** | MySQL / MariaDB connectivity (`:driver :mysql` / `:mariadb`): pool, transactions, SQLSTATE → conditions. PyMySQL 2.2.8 226/226 on MySQL and on MariaDB. No sql-orm / sql-migrate support yet (sql-orm#17, sql-migrate#8) |
| `mysql-protocol` | **0.1.0** | Pure-Lisp MySQL / MariaDB wire client (no libmysqlclient): caching_sha2 + native auth, TLS (`:tls :preferred`, unverified by default: mysql-protocol#4), prepared statements, multiple result sets |
| `cl-stack-oauth2` | **0.2.0** | OAuth2 scopes/grants/PKCE/401 refresh (`stack-oauth2`) |
| `crypto-protocol` | **0.8.0** | SHA-1 (0.8.0, interop only; JCA/BC/PyCA 80/80) / SHA-256 / SHA-512 + HMAC built in (no backend needed; a loaded backend takes over; faster than ironclad on SBCL, NIST CAVP + JCA/BC tested) + seal/unseal + hazmat + **sign/verify** + X.509 / CSR / PEM / PKCS#8 / PKCS#12 parsed and built in Lisp on asn1-protocol (`stack-crypto`). 2026-12 key defaults (P-384, RSA 3072, `crypto-weak-key`). PQ KEM (`generate-kem-key-pair`, `kem-encapsulate`) and ML-DSA / SLH-DSA names |
| `crypto-backend-ironclad` | **0.4.0** | digest/HMAC/AEAD/sign + secrets (Ironclad; UUID v7). Certificates, key files, PKCS#12 on every OS (not constant-time: servers use openssl). `generate-key-pair :bits` / `:curve`. ECDSA P-384 / P-521. PQ calls signal `crypto-unsupported` |
| `crypto-backend-openssl` | **0.3.0** | RSA / ECDSA sign with key objects, native X.509 / PKCS#8 / PKCS#12 building (`*use-openssl-x509*`), digest/HMAC (OpenSSL via cl-stack-ssl). ML-KEM + hybrid X25519MLKEM768, ML-DSA, SLH-DSA (keys, sign/verify, certificates) |
| `asn1-protocol` | **0.1.0** | ASN.1 DER/BER decode + encode in pure Lisp (`asn1`). `define-asn1-type` schemas, X.509 / PKCS#8 / #10 / #12 in `asn1-pkix`, OID registry with ML-DSA / ML-KEM / SLH-DSA. Size, depth and element limits · [brief](capabilities/asn1.md) |
| `secrets-protocol` | **0.1.3** | CSPRNG/tokens/UUID v4+v7/password KDF API |
| `process-protocol` | **0.6.0** | Subprocess `run`/`launch` + `set-signal`/`raise-signal`. Own environment: `environment-variable`, `(setf environment-variable)` (NIL removes), `unset-environment-variable` on SBCL, CCL, ECL, ABCL (native environ + Java's copy), no sb-posix. Env merge, octet I/O, `:process-group` + `kill :tree`, `process-pid` (`stack-process`) · [cookbook](cookbooks/process.md) |
| `process-backend-uiop` | **0.3.7** | UIOP backend (default). Windows tree kill via job object. Threads that wait on one handle reap it once; SBCL no longer loses a waiting thread's serve-event pipe (0.3.7, process-backend-uiop#24). `run` keeps one timeout deadline across the child wait and the pipe joins (0.3.5, process-backend-uiop#19) |
| `sysinfo-protocol` | **0.1.3** | CPU, memory, disks, network, processes (psutil parity). Load one OS backend. `use-value` on every call, `process-iterate` signals `skipping-process` (`continue` / `use-value`), parity compares status for pid 1 and a sleeping child (0.1.3, sysinfo-protocol#4, #6) · [brief](capabilities/sysinfo.md) |
| `sysinfo-backend-darwin` | **0.1.1** | macOS sysinfo backend (sysctl, Mach host statistics, libproc). Process status from flags as psutil, so sleeping processes read `:sleeping` (0.1.1, sysinfo-backend-darwin#1) |
| `sysinfo-backend-linux` | **0.1.1** | Linux sysinfo backend (procfs, sysfs, statvfs) |
| `sysinfo-backend-windows` | **0.1.1** | Windows sysinfo backend (kernel32, ntdll, psapi, iphlpapi) |
| `named-readtables` | **0.9** | fset dep (SBCL 2.6 pin, not QL 20250622) |
| `fset` | **2.4.4** | Functional sets/maps (`fset2`). spec-protocol runtime |
| `misc-extensions` | **4.3.2** | fset |
| `mt19937` | **1.1** | fset |
| `spec-protocol` | **0.1.2** | `defspec` = CLOS protocol + Quint/TLA+ spec (`stack-spec`). ITF + MBT |
| `spec-backend-quint` | **0.1.1** | Quint emit + typecheck/run/test/verify/compile |
| `logic-protocol` | **0.8.0** | facts, rules, queries, incremental update, proofs (Track L). 0.7.0: stratified aggregates; 0.8.0: `copy-program`, deltas sorted on first read · [logic](capabilities/logic.md) |
| `logic-backend-datalog` | **0.8.0** | pure-Lisp Datalog: semi-naive, incremental (DRed, Quint-checked), stratified negation, aggregates; 0.8.0: fast small models from one rule set |
| `policy-protocol` | **0.5.0** | permit / forbid / ask, layers, obligations, explained decisions on logic-protocol. 0.5.0: real-number thresholds |
| `sat-protocol` | **0.6.1** | formulas, CNF, cardinality and pseudo-Boolean constraints, solve / minimize, unsat cores, sessions, DIMACS, DRAT proofs, certificates for optima and cores |
| `sat-backend-dpll` | **0.2.0** | DPLL SAT backend, DRAT proofs |
| `sat-backend-cdcl` | **0.5.0** | CDCL SAT backend: watched literals, clause learning, VSIDS, restarts, incremental sessions, DRAT proofs |
| `http2-spec` | **0.1.0** | RFC 9113 stream states + flow control `defspec`. MBT driver + frozen regression traces for `http2` ≥ 2.1.2 |
| `rpc-protocol` | **0.2.0** | RPC modes (`stack-rpc`) · [cookbook](cookbooks/rpc.md) |
| `rpc-protocol-json` | **0.1.2** | JSON-RPC 2.0 codec |
| `rpc-protocol-grpc` | **0.2.0** | gRPC binding. `:call-stream` / `:bidi-stream` → `grpc-stream` |
| `rpc-backend-inprocess` | **0.1.0** | in-process unary |
| `rpc-backend-stdio` | **0.5.0** | Newline JSON-RPC over process-protocol. One write lock per transport; `start-stdio-rpc-transport` launches a `:command` child eagerly |
| `rpc-backend-http` | **0.1.3** | JSON-RPC POST (client + Clack) |
| `rpc-backend-sse` | **0.1.4** | JSON-RPC as SSE `data:` |
| `sse-protocol` | **0.1.5** | `text/event-stream` framing (`stack-sse`) · [cookbook](cookbooks/sse.md) |
| `sse-backend-http` | **0.1.2** | SSE client via http-protocol |
| `sse-backend-clack` | **0.1.1** | SSE server (Clack) |
| `mcp-protocol` | **0.6.0** | Dual-era MCP (`2026-07-28` / `2025-11-25`). Argument repair. Server notifications, templated resources. The client side a host needs (every tool field, pagination, server messages, timeouts). Host answers: capabilities from the client's handlers, MRTR sampling / elicitation answers, `call-tool` rounds · [cookbook](cookbooks/mcp.md) |
| `mcp-backend-stdio` | **0.3.0** | Newline JSON-RPC MCP. Notifications from any thread |
| `mcp-backend-streamable-http` | **0.4.1** | Streamable HTTP (POST JSON/SSE; GET 405). Request notifications as SSE events |
| `lisp-source-protocol` | **0.4.4** | Eclector CST, recovery, lint, structural edits. A list headed by a keyword that is not an operator (`(:version "x" _)`, `(:file ___)`) is pattern data; an operator-named head needs `((:quote :body) ___)` (0.4.4). Pattern locators: S-expressions with holes `_` `__` `___`, `(:target P)`, `(:deep P)`, roles, context `(:in C P)` `(:near LINE P)`, pick `(:nth N P)`; `node-selector` prints a node's shortest pattern; string selectors drop `[n]` / `~L` (0.4.0, breaking). `insertion-point` for where first / last; outlines and definition locators descend into wrapper macros (0.3.0) (`squash-plans` folds a chain of plans into one, 0.2.12), table-driven indenter in the context of the enclosing forms. Skips a leading `#!` line. Every `#+`/`#-` branch is a form whatever the features. Edit code keeps its comments. Comment blocks between forms can be located, replaced and deleted (`stack-lisp-source`). Reader errors in an excluded `#+`/`#-` branch are notes; an overflowing number is a reader error on its token (0.2.10). `loop` clauses in flush-left code as SLIME's `lisp-indent-loop`, `*comment-column*` for Emacs's single-`;` comment lines (0.2.9). Lambda lists and `unwind-protect` indent as SLIME (0.2.8) · [cookbook](cookbooks/lisp-mcp.md) |
| `repl-protocol` | **0.6.0** | A session with a live runtime: eval, debugger, stepping, inspector, trace, channels (`stack-repl`). 0.6.0: `:closed` listener event when the image ends the connection (`session-note-closed` for session backends). 0.5.0: interactive restarts and image prompts fail fast (`wire-prompt-function`; Swank reads end of file in place of the image's stdin). 0.4.1: neutral condition wording, conformance fixes. 0.4.0: the core is runtime-neutral, a connection reports its capabilities (`repl-capabilities`, `repl-capability-p`), `:context` next to `:package`, `repl-trace` / `repl-untrace`, `session-connection` for backend writers, `run-capability-conformance`. The Swank/Slynk shared code is the `repl-protocol/swank-family` system · [brief](capabilities/repl.md) · [demo](https://github.com/egao1980/cl-stack-demos/tree/main/harness/repl) |
| `repl-backend-swank` | **0.3.0** | A Lisp image over SLIME Swank. Depends on `repl-protocol/swank-family` |
| `repl-backend-slynk` | **0.3.0** | A Lisp image over Sly Slynk (+ mrepl channels). Depends on `repl-protocol/swank-family` |
| `repl-backend-python` | **0.2.0** | A CPython session (3.9+) through a one-file stdlib helper: eval, error stops with live frames, fix and `RETRY`, stepping at `breakpoint()`, inspector, trace. 0.2.0: `:closed` when the helper exits or is killed. Alpha |
| `repl-backend-shell` | **0.3.0** | A persistent bash (≥ 4.1 and 3.2), zsh or POSIX `sh` session: state stays between evals, the value is the exit status, dry-run expansion, `set -x` as trace events. No debugger. 0.3.0: `:closed` when the shell exits or is killed. Alpha |
| `repl-backend-cdp` | **0.2.1** | JavaScript in Node.js or a browser page over the Chrome DevTools Protocol: the V8 debugger, live edit of a paused function, `repl-restart-frame`. 0.2.0: `:closed` when the runtime exits or its websocket closes. 0.2.1: a failed send closes the session the same way. Alpha |
| `repl-backend-powershell` | **0.2.0** | A PowerShell 7 session through a one-file helper: objects as values, stop on error with live frames, stepping, trace. Windows PowerShell 5.1 without the debugger. 0.2.0: `:closed` when PowerShell exits or is killed. Alpha |
| `lisp-mcp` | **0.15.2** | Common Lisp MCP server (source / edit / live image). 0.15.2: `lisp-source-protocol` 0.4.4 floor: keyword-headed lists in a locator are data. 0.15.1: `process-backend-uiop` 0.3.7 floor: the stdio server no longer dies now and then after `repl-disconnect` of a shell (lisp-mcp#74). 0.15.0: `repl-spawn` takes `directory` (relative to the root, kept under it): the session's working directory and, with an `.asd` there, the cl-repo project, so one repo of a workspace gets a live image without the root's sync (lisp-mcp#71); README `lisp-check` CI step fails on a load error (lisp-mcp#70); `lisp-source-protocol` 0.4.3 floor (lisp-mcp#72). 0.14.2: a dead image (exited, socket closed) drops its tools from `tools/list` at once (`list_changed`) and shows as `DEAD` in `repl-list` until `repl-disconnect`; `lisp-source-protocol` 0.4.2 floor. 0.14.1: `lisp-source-protocol` 0.4.1 floor (learned `&body` macros keyed by package, so the edit tool and `lisp-check format` agree); sources formatted with `lisp-check`; CI lint job (`check` + `format --check`). 0.14.0: `tools/list` (and `lisp-mcp/agent`'s catalog) shows a tool when a live connection can run it, decided by a `logic-protocol` Datalog program; connect / disconnect send `notifications/tools/list_changed`; `repl-list {"tool": …}` says why a tool is hidden; `--tool-list live|all-until-connected|all`. 0.13.0: `lisp-mcp/check`, a lint and format command for the shell and CI (`lisp-check check` / `format --check|--write|--diff`, `file:line:col` lines or `--json`, exit 0 / 1 / 2). 0.12.3: the #49 debugger test also runs over stdio against a child server; its shell session falls back to bash / sh. 0.12.2: macOS exception-port reset from `process-protocol` 0.6.0. 0.12.1: `process-backend-uiop` 0.3.6 floor. 0.12.0: `lisp-mcp/agent` `lisp-tools-connection-info` (a connection's language, implementation, version, context, capabilities); session resources `session:<language>:eval` / `session:<language>:load:<name>` and `image:<backend>:<host>:<port>` for an attach that is not Lisp (breaking). 0.11.0: pattern locators (`(defun foo ___ (:deep (:target (let ___))))`, `(:in (defun foo ___) (:nth 2 (setf x _)))`, `(:near 120 (log _))`), `where` first / last, results print patterns. 0.10.0: one `edit` tool takes a list of ops, run in order and written all or nothing; the seven `edit-*` tools are gone (breaking), the `code` catalog is 3.3 KB. 0.9.0: a job in the debugger says so, strict locators, one unreadable project file no longer fails other calls, observe attaches leave background debuggers with the owner, macOS exception-port reset.  Terse output, stored long output, background jobs. `--tools` groups (`code` / `image`), `comment:N` locator. `expected_hash` also takes the whole-file `sha256:` digest from agent-tools' `read` (0.7.7). `loop` clauses re-indent as SLIME (0.7.6). A stopped image (state T) is reported by `repl-list` / `job-status` instead of hanging (0.7.5) · [tutorial](tutorials/lisp-mcp-session.md) · [cookbook](cookbooks/lisp-mcp.md) |
| `blackboard-protocol` | **0.3.1** | KSAR board + COW workspaces (`stack-blackboard`). 0.3.1 replaces the GHCR 0.3.0 tag, which held a capability-protocol image (cl-repository#287). COW `write-section` merges onto the inherited value, and absent → bound (NIL too) counts as a change (0.2.5, blackboard-protocol#20, #21) · [cookbook](cookbooks/blackboard.md) |
| `blackboard-journal` | **0.1.0** | task-protocol journal adapter for blackboard-protocol |
| `blackboard-wire` | **0.1.0** | MCP / A2A / AG-UI adapters over blackboard-protocol |
| `capability-protocol` | **0.4.0** | `defcapability` + registry (`stack-capability`). `:llm-compaction`. 0.4.0: `decision-interceptor` p-cuts on policy-protocol, `decision-evidence` |
| `schema-protocol-json` | **0.5.0** | `:json` schema-document backend (LLM `:output`, AG-UI, MCP tools). Node cross-check vs hyperjump / ajv (0.5.0). CLOS compile runs unmapped keywords through the validator (0.4.0). `/formats` assertions on stack libraries, `/http` opt-in remote refs (0.3.0). JSON Schema validator for drafts 2020-12 … 04, 100% of the required JSON-Schema-Test-Suite (0.2.0) |
| `schema-protocol-xsd` | **0.1.4** | `:xsd` backend. `decode-validating` (`stack-schema-xsd`) |
| `schema-protocol-arrow` | **0.1.2** | `:arrow` emit + parse (IPC / Parquet) + table↔objects (`stack-schema-arrow`) |
| `schema-protocol-avro` | **0.1.3** | `:avro` emit/parse (`stack-schema-avro`). 0.1.3 ships with avro-protocol 0.1.3 (0.1.2 carried 0.1.0, avro-protocol#7) |
| `json-patch` | **0.1.0** | RFC 6902. AG-UI `STATE_DELTA` via `ag-ui-protocol/client` |
| `llm-protocol` | **0.12.0** | Finish reasons `:refusal` and `:pause-turn`, `llm-finish-reason` exported (0.12.0, llm-protocol-anthropic#19). `llm-protocol/http`: dual-typed transport errors shared by HTTP backends (0.11.0, llm-protocol#15). Turns + parts (audio parts from MCP / `input_audio`, 0.8.0) + catalog + `embed` / `respond` / stream. Exported `retry` restart. `context-window` from the catalog first, then a cached `backend-model-info`. `make-retry-policy :overloaded-factor`. Retry policy by failure class, cache-aware usage, `server-compact` + `portable-turns`, lossless `part-state`, `llm-incomplete-response` for cut streams, typed provider errors (`llm-rate-limited`, `llm-overloaded`, `llm-auth-error`, `llm-not-found`, `llm-transport-error`), `Retry-After`, retry jitter (`stack-llm`) · [cookbook](cookbooks/llm.md) |
| `conversation-protocol` | **0.5.0** | Session store + buffer / window / summary. `compact-turns` (per-call `:instructions`, 0.5.0). `provider-compaction-memory` (`stack-conversation`) · [cookbook](cookbooks/conversation.md) |
| `conversation-backend-sql` | **0.1.0** | sql-protocol session store for conversation-protocol · [conversation](capabilities/conversation.md) |
| `steer-protocol` | **0.4.2** | rules / `SKILL.md` (`stack-steer`; not A2A `agent-skill`) + path-scoped `AGENTS.md` discovery, base prompt builder · [cookbook](cookbooks/steer.md) |
| `rag-protocol` | **0.1.5** | Chunk / store / rerank / `analyze` / `fuse` / `ingest` / `retrieve` (`stack-rag`). Linear fusion weights stay right after empty hit lists (0.1.4, rag-protocol#8) · [cookbook](cookbooks/rag.md) |
| `rag-backend-memory` | **0.1.0** | in-process cosine vector store |
| `rag-backend-sql` | **0.1.0** | Persist via `sql-protocol`. Lisp cosine (not ANN) |
| `rag-backend-pgvector` | **0.1.0** | Postgres `<=>` ANN. Text `'[1,0]'::vector` wire |
| `rag-backend-hybrid` | **0.1.1** | Okapi BM25 + RRF / linear fusion over a vector store |
| `rag-backend-tsvector` | **0.1.0** | Postgres `tsvector` / `ts_rank` lexical store |
| `rag-backend-splade` | **0.1.0** | sparse term-weight store + encoder |
| `rag-backend-cross-encoder` | **0.1.0** | pairwise `rerank` (`:score-fn` / `:batch-fn`) |
| `rag-backend-text` | **0.2.0** | recursive character splitter |
| `llm-protocol-openai` | **0.9.1** | OpenAI-compat `/chat/completions` + `/responses` + `/embeddings` + stream. `prompt_cache_key` + cached-token usage. Inline `<think>…</think>` content becomes a thinking part (llm-protocol-openai#18); audio parts go out as `input_audio` (#23) (0.9.0). Base64 for image and audio data through `encoding-protocol` (#19, 0.9.1) |
| `llm-protocol-anthropic` | **0.8.0** | Anthropic Messages (`/v1/messages`): official / vLLM / llama-server. Refusal → `:refusal` with `anthropic-response-stop-details`, `anthropic-response-input-transformations` (dropped thinking blocks under `thinking-binding-controls-2026-08-01`), `redacted_thinking` sent back as itself (0.8.0, #19). Typed errors + transport errors (llm-protocol-anthropic#7), `:output` → native structured outputs `output_config.format` (#10), audio parts → `llm-unsupported` (#11) (0.7.0). Prompt cache breakpoints, compaction on demand (`compact-2026-09-04`) and at a threshold. Default model `+default-anthropic-model+` = `claude-opus-5-5`, an alias without a date (the retired `claude-sonnet-4-20250514` answered 404; 0.6.1, llm-protocol-anthropic#15). `llm:context-window` from the Models API (`max_input_tokens`), cached, with a model-family table as fallback (0.6.0) |
| `llama-cpp` | **0.3.0** | llama.cpp v1.1.1 (`LLAMA_CPP_REF` in `scripts/native-inputs.env`; a weekly workflow opens a PR when upstream releases, llama-cpp#38). CFFI `libllamastack` ABI 7 (0.3.0; ABI 6 in 0.2.7). `:on-token` runs between C calls, so it may signal or exit non-locally (llama-cpp#22); streamed pieces and text hold whole UTF-8 characters, cut-off bytes become U+FFFD (llama-cpp#24); `(setf log-function)` routes llama.cpp logs to Lisp (llama-cpp#46); shim on `llama_batch_ext` + `llama_process` (llama-cpp#23) (`:grammar` / `:on-token` / `:parsed`; `llama_stack_model`, and loading refuses an older shim, llama-cpp#31). Overlays carry `native-inputs.txt` and publish rebuilds only natives whose inputs changed (llama-cpp#33). `model-chat-template` returns the GGUF's raw chat template, `model-bos-token` / `model-eos-token` its special tokens (llama-cpp#16). Linux / Windows ggml backends (CPU, CUDA, Vulkan) are runtime modules, so it loads without a GPU (llama-cpp#28). C++ shim turns llama.cpp exceptions and grammar dead ends into `llama-error`, exit with a live engine keeps its code. Natives through `asdf-native` (optional CUDA libs). Overlay must match. Causal models compute in 512-token micro-batches, so a 4B model gets a 32k context in 16 GB (`n_ubatch`, llama-cpp#41) |
| `llm-backend-llama-cpp` | **0.4.2** | Native generate / stream / embed. GBNF tools. `:chat-template :auto` renders the GGUF's own Jinja template as transformers does (template-backend-jinja `:hf-chat`, untrusted, template-backend-jinja 0.2.0 default limits; `*chat-template-limits*` or `:limits` override them per render, llm-backend-llama-cpp#13), else ChatML / Llama-3 / plain. `:gguf`, `(:gguf "tool_use")` or a Jinja string. Template failures are `llama-cpp-template-error` with restart `use-heuristic-template` (llama-cpp#16). `llama-error` signalled as llm-protocol conditions (llm-backend-llama-cpp#9). Tool calls constrained per tool (name + its parameter schema), thinking templates (`enable_thinking`) give reasoning parts, unique tool-call ids, `max_tokens` by wire name, one engine call at a time (llm-backend-llama-cpp#16). Tool replies may carry text and then several calls, `{content, tool_calls}` (0.4.1, llm-backend-llama-cpp#18). `context-window` returns `:n-ctx`; GBNF const / enum literals written by json-protocol (0.4.2, llm-backend-llama-cpp#20, #8) |
| `vllm-cpp` | **0.2.4** | CFFI + native overlays for vllm.cpp (libvllm; linux/amd64 is CUDA) |
| `llm-backend-vllm-cpp` | **0.4.2** | llm-protocol backend over vllm-cpp. A tool call cut off by finish `length` is dropped; `context-window` is `:max-model-len` when given (0.4.2, llm-backend-vllm-cpp#12, #11) |
| `ai-agent-protocol` | **0.21.0** | Async-first loop + `:memory` + `:steering` + permissions (always-allow rule store, reject-all-pending; wrapper / combined tool sources keep their tools' permission resources), exported `retry` + `compact-and-retry` restarts, `:compacted` with `:turns-before` / `:replaced`, MCP sampling `:on-response`, background subagents, lazily discovered instructions (`run-ai-agent`, not `run-agent`). A cancel during an in-flight generate finishes the run `:canceled` at once, late parts and response dropped (0.19.0, cl-stack-code#59). No longer redefines `llm-protocol:auto-retry` / `invoke-retry` (0.17.1, #50): the agent restart is `invoke-agent-retry` / `with-auto-retry-generate`. `ai-agent-protocol/mcp` 0.3.0: `make-mcp-sampling-handler :model :max-tokens` (the host picks the model), image content. Deferred tool loading (`make-deferred-tool-source`, `tool_search`, a deferred tool called by name loads, 0.17.0). Denied calls get a tool result. `continue-ai-agent` after a cancel is a fresh turn. `invoke-deny … :by :unattended` / `:policy`. A tool output can end the run (`make-agent-tool-output :end-run t`, finish `:tool-end`, 0.16.1) · [cookbook](cookbooks/ai-agent.md) · [tutorial](tutorials/agent-harness.md) |
| `agent-tools` | **0.4.3** | coding-agent tools: files, search, edit, shell (pty on Unix, process tree kill; 0.4.3: a character cut at the end of shell output is one U+FFFD) · [shell brief](capabilities/agent-tools-shell.md) |
| `agent-runtime-protocol` | **0.1.1** | agent runtime: task lifecycle, workspaces, network policy |
| `agent-runtime-backend-ax` | **0.1.0** | AX gRPC backend for agent-runtime-protocol |
| `agent-runtime-backend-podman` | **0.1.1** | Podman backend for agent-runtime-protocol (long-lived fenced tasks) |
| `compute-protocol` | **0.5.0** | sandboxed compute: `run-sandboxed`, native trusted backend (process-group kill, `:env-mode`) · [confinement](capabilities/confinement.md) |
| `compute-backend-podman` | **0.3.1** | rootless Podman backend for compute-protocol (warm sessions, cp, build) |
| `eval-protocol` | **0.3.2** | datasets, scorers, gates. `scorer-error` names the scorer and is signalled with the failing frames live (eval-protocol#4) · [evals](capabilities/evals.md) |
| `decision-protocol` | **0.1.1** | typed batched probabilities |
| `memory-protocol` | **0.1.1** | append-only identity-scoped memory log |
| `task-protocol` | **0.4.1** | durable-task journal (Temporal-shaped). Schedules from datetime-protocol (0.4.1) |
| `task-backend-sql` | **0.3.0** | sql-protocol journal, worker leases and job queue for task-protocol |
| `websearch-protocol` | **0.2.0** | web search (SearXNG JSON) + fetch-page. Page text through html-protocol, types from mime-protocol (0.2.0) |
| `browser-protocol` | **0.4.0** | headless Chrome / Chromium / Edge over CDP: `launch-browser` / `with-browser` / `connect-cdp` (`browser-protocol/launch`), replies by id, `navigate :wait-until`, `screenshot :full-page`, `print-pdf :page-size`, `set-input-files`, promises awaited, stack JSON + base64 (`stack-browser`) · [brief](capabilities/browser.md) |
| `cl-stack-code` | **0.21.0** | Coding agent CLI (0.21.0: lisp-mcp 0.12.0 session resource names, `repl-eval(session:python:eval)`): headless `-p` (H3a), interactive terminal mode (H3b), sessions + steering (H3c), plan mode plans (H5c-0: explore, `propose_plan` writes a plan document, approve / revise / reject / save), preview mode (H5a), checkpoints + rewind (H5b), retries + timeouts + compaction (H3f), MCP sampling + elicitation through the approval channel, server instructions, deferred tool loading (`tool_search`, H3e-2b). `client-control-unit :callback` never blocks the loop thread; tabs in tool output leave no stale cells; the @ file list is read off the UI thread; a terminal `$EDITOR` is not started from the plan dialog (0.20.0, cl-stack-code#17, #56, #51, #63). Interactive mode sends native stderr to a log while the TUI runs (0.18.5, cl-stack-code#92). A `vllm-cpp:` Qwen tool turn stops after its call (vllm-cpp 0.2.4 carries vllm.cpp#3363; 0.18.4). A bare `--model anthropic` (the default) runs `claude-opus-5-5` (0.18.3, llm-protocol-anthropic#15). Headless `-p`: `cd <root> && …` is decided by the `cd:` rules, a refusal names the allowed forms and 8 refusals in a row stop the run (`error_repeated_refusals`), SIGTERM cancels the run like SIGINT (exit 143) (0.18.2, cl-stack-code#84, #85, #86). Anthropic answers stream as they are sent (gzip SSE decoded live) and use the 1M context window (0.18.1, http-protocol#47, llm-protocol-anthropic#13). In-process models: `--model llama-cpp:<gguf>` and `vllm-cpp:<path>` (or `LLAMA_MODEL_PATH` / `VLLM_MODEL_PATH`), optional systems `cl-stack-code/llama-cpp` and `cl-stack-code/vllm-cpp` loaded on demand (0.18.0, cl-stack-code#80). ACP titles write relative paths with `/` on every OS, and CI runs the ACP suite (0.17.2, cl-stack-code#74). Requires `event-backend-libuv` ≥ 0.2.4 (0.17.1). RPC `plan/approve` / `plan/reject` act on plan documents only, previews via `preview/apply` / `preview/reject` (0.17.0). Headless `--approve-plan` may run the commands the plan's Test plan quotes (0.16.5). Approving a plan whose execution started is refused (-32031, 0.16.4). `--turn-timeout` ends `-p` without waiting for the request (0.16.3) · [brief](capabilities/cl-stack-code.md) |
| `doc-extract-protocol` | **0.5.2** | Document extraction (0.5.2: no crypto backend dependency): HTML, markdown, DOCX and XLSX here (number formats and dates, lists, headers / footers, core properties). PDF / docling / unstructured backends. Restart `retry` exported (doc-extract-protocol#9) |
| `doc-extract-render` | **0.1.2** | render extracted documents |
| `doc-extract-render-pdf` | **0.1.0** | PDF render / parse for extracted documents via browser-protocol print-pdf |
| `doc-extract-render-ooxml` | **0.4.0** | XLSX / DOCX writer with embedded DOCX pictures and header/footer hyperlinks (deflated, byte-stable; openpyxl 40/40, python-docx 61/61) |
| `doc-extract-backend-pdf` | **0.3.0** | pdfium CFFI backend: text, metadata, page rasterization. Paths open as native namestrings (`q[1].pdf`, relative to `*default-pathname-defaults*`), `pdf-password-error` + `use-password` restart, float traps masked around PDFium (Linux) |
| `doc-extract-backend-docling` | **0.1.1** | docling-serve HTTP backend |
| `doc-extract-backend-libreoffice` | **0.1.0** | LibreOffice convert-then-delegate backend |
| `doc-extract-backend-unstructured` | **0.1.2** | Unstructured-API HTTP backend |
| `cl-stack-llm-tui` | **0.1.1** | desk chat (AG-UI TUI sink + agent loop) |
| `cl-stack-jwt` | **0.3.3** | JWT HS* + RS256/PS256/ES256/EdDSA via crypto-protocol (`expired-p` #6 closed) |
| `jose` | **0.1.0** | cl-stack-systems import (JWT escape hatch) |
| `http-backend-async` | **0.5.2** | Async + H2 `:want-stream` + request DATA + `:protocol` HPACK + RFC 8441 WS. Redirects by RFC 9110 §15.4: HEAD stays HEAD, 303 makes anything else a GET, 301/302 make only POST a GET, a kept method resends its body (a streamed upload is refused). A same-origin redirect reuses its kept-alive connection (http-backend-async#84, #85). `https://` proxies: TLS to the proxy (verified against its host name), CONNECT or absolute-form inside it, TLS inside TLS for https origins (http-protocol#53). A redirect through a proxy builds each hop for its own URL: proxy resolved again, absolute-form with `Proxy-Authorization` for `http://`, CONNECT for `https://` with no `Proxy-Authorization` inside the tunnel, `Authorization` dropped on another origin (http-backend-async#82). Concurrent streams on one pooled h2 connection (≤ peer MAX_CONCURRENT_STREAMS, needs `http2` ≥ 2.1.2). A burst waits FIFO for a free stream (`*h2-stream-wait-timeout*` 2 s, `*h2-max-stream-waiters*` 32) instead of dialing. HTTP/1: interim 1xx responses skipped, `Transfer-Encoding: gzip[, chunked]` decoded, a non-final `chunked` refused (http-backend-async#91). Client TLS options in `:defaults`: `:tls-context` (own CA, client certificate), `:tls-peer-check` (key pinning), `:connect-to` (dial given addresses), `tls-verify-error`. HTTP/2 sends `content-length` with a whole body (0.5.0, #115). IPv6 literal URLs connect (parsed by `ip-protocol`); a bound `*event-backend*` without a loop gets its own loop; an idle pooled h2 connection no longer keeps `event-protocol:run` going; a failed blocking WS connect joins its pump, no `destroy-thread` (0.5.1, #109, #80, #79, #92). A blocking WS connect without a bound loop runs on the shared group again (0.5.2, #118). The shared group runs several I/O threads (`:io-threads n`, `*io-threads*`, default CPU count capped at 4, 1 on CCL), each request goes to the thread with the fewest in flight, limits stay per group. 8 callers: 26k → 40–45k req/s (0.4.0, #108; needs `event-backend-libev` ≥ 0.2.3 for libev). Optional systems load under one lock (0.3.2, #107). An IPv6 literal keeps its brackets in `Host` (0.3.1, #104). A blocking `send` runs on a shared I/O thread (`async-io-group`: one long-lived event loop, per event backend class), `:io-loop :own` gives a client its own. In-flight limits `*max-in-flight*` 64 and `*max-in-flight-per-host*` 16 (per client: `:max-in-flight`, `:max-in-flight-per-host`), extra requests wait for a slot. Closing a client fails its waiting requests with `http-client-closed-error`, a dead I/O thread fails its requests with `io-loop-error`. Needs `event-backend-libuv` ≥ 0.2.6 (0.3.0, http-backend-async#105; several loops per group: http-backend-async#108). Compiles with no warnings on CCL 1.14 and its tests run no nested ASDF loads (0.2.38, http-backend-async#103). Compiles and passes its suite on CCL 1.14 arm64, so native Apple Silicon CCL gets the async backend in cl-repo (0.2.37, http-backend-async#101). With http-protocol 0.5.0 a gzip, deflate or br `text/event-stream` arrives live (0.2.36, http-protocol#47). `:strict-tls-eof t` fails a close-delimited HTTPS body that ends without TLS close_notify with `tls-ragged-eof-error` (an `http-tls-error`; restart `continue` accepts the body), default unchanged (0.2.35, http-backend-async#94). The h2 client loads `http2/client` even when an H2 server in the same image already made its package (0.2.34, ws-parity#8) |
| `http2` | **2.1.17** | Fork. 64 KiB HPACK string / header-block limits, reset per block. Header stream errors keep HPACK in sync. Omit zero-increment `WINDOW_UPDATE`. Keep explicit TLS files. Intern literal pseudo-headers. Ignore unknown SETTINGS. Homebrew `libssl` by absolute path on macOS. `stop` ends and waits for the listener and connection threads of a threaded server (http2#12, #13). `http2/tcpip` depends on `http2/core` (2.1.17, http2#20). `create-server` / `start` take `:backlog` (2.1.15, http2#18). A detached server logs to the `*log-stream*` bound where it starts (2.1.14, http2#17). One `make-transport-output-stream`, so CCL compiles `payload-streams.lisp` (2.1.12, http2#15). Slot types that CCL rejected, and no duplicate `print-object` (2.1.11, http2#14) |
| `http-backend-dexador` | **0.2.8** | Sync HTTP/1.1 (CE codecs probed once). Honours `:retry` like http-backend-async; socket failures are `http-connection-error`, TLS failures `http-tls-error` with the OpenSSL reason, a refused `CONNECT` an `http-connection-error` with the proxy status; a read timeout on a reused connection is not resent; a raw body gets no default Content-Type (0.2.8, needs dexador 0.9.16.3, http-backend-dexador#22 #28 #30 #31 #35). `:form-data`, `:data`, `:files` and coded bodies reach the origin as http-protocol encoded them (0.2.0 failed every form post, http-backend-dexador#32). A Content-Type with no body is sent (0.2.5, http-backend-dexador#36: S3 multipart uploads). Redirects followed by the backend, so `response-history` lists them, with http-backend-async's rules (http-backend-dexador#33; 0.2.4: only POST becomes GET on 301/302). Protocol proxy configs resolved (`no_proxy`, SOCKS5). Plain HTTP reaches an HTTP proxy in absolute-form (needs `dexador` 0.9.16.1, published from the egao1980/dexador fork). `https://` proxies refused before any connection with `proxy-tls-unsupported` (dexador dials every proxy in plain TCP; `use-value` restart; http-protocol#53), SOCKS4 and SOCKS5 with credentials refused (`unsupported-operation`). TOTAL deadline + HTTPS read timeout enforced, streamed bodies and `http://` → `https://` redirects included. On Windows (WinHTTP) `send` stops waiting for a call at TOTAL too (http-backend-dexador#29). One connection pool per read timeout / BIO / proxy / `:verify`, POST and PATCH never start on a reused connection |
| `http-backend-winhttp` | **0.1.5** | Windows. HTTP/2 + **H1 WebSocket** (`WinHttpWebSocket*`). Redirects: only POST becomes GET on 301/302, HEAD stays HEAD (0.1.5, http-backend-winhttp#21) |
| `http-backend-java` | **0.1.1** | ABCL `java.net.http` |
| `ws-protocol` | **0.7.0** | CLOS client + `accept` / `make-ws-server` (`:transport` `:auto`/`:http/1.1`/`:http/2`). `ws:upgrade` / `accept-response` mount a websocket in your own Clack app ([#25](https://github.com/egao1980/ws-protocol/issues/25)). Send / ping on a closed connection: `ws-connection-closed` (`ensure-connection-open`, restart `continue`) |
| `ws-backend-websocket-driver` | **0.9.0** | H1 Upgrade + **H2 Extended CONNECT server** (`make-ws-server :transport :http/2`). Client close stops the read thread cooperatively ([#11](https://github.com/egao1980/ws-backend-websocket-driver/issues/11)). `stop-ws-server` on H2 leaves no server threads (needs `http2` ≥ 2.1.10), and the test-op fails on threads left running ([#17](https://github.com/egao1980/ws-backend-websocket-driver/issues/17)). The WSS test run stops its SSL echo server and runs on all three CI OSes ([#19](https://github.com/egao1980/ws-backend-websocket-driver/issues/19)). `accept-response` for H1 (`ws:upgrade` in your own Clack app). Send after a local or peer close signals `ws-connection-closed` ([#24](https://github.com/egao1980/ws-backend-websocket-driver/issues/24)). Canary [`ws-parity`](https://github.com/egao1980/ws-parity) |
| `ag-ui-protocol` | **0.4.2** | 36 typed events + `/client` reducer (`stack-ag-ui`) · [cookbook](cookbooks/ag-ui.md) |
| `a2a-protocol` | **0.2.1** | Agent Card + tasks (`stack-a2a`) · [cookbook](cookbooks/a2a.md) |
| `a2a-backend-jsonrpc` | **0.2.3** | JSON-RPC 2.0 + SSE |
| `a2a-backend-httpjson` | **0.2.2** | HTTP+JSON REST |
| `a2a-backend-grpc` | **0.2.0** | `/lf.a2a.v1.A2AService/*` via `rpc-protocol-grpc` |
| `ag-ui-backend-sse` | **0.2.1** | POST `RunAgentInput` → SSE |
| `ag-ui-backend-protobuf` | **0.4.0** | JSON-as-WKT (`google.protobuf.Value`, `+proto`) and official `Event` oneof (`application/vnd.ag-ui.event+oneof`) |
| `ag-ui-backend-tui` | **0.1.1** | event sink + transcript (not a wire client) |
| `terminal-protocol` | **0.2.0** | headless terminal emulator: feed octets, frames, input encoding, viewport search, selection (`stack-terminal`) · [cookbook](cookbooks/terminal.md) |
| `terminal-backend-ghostty` | **0.3.0** | default emulator backend on libghostty-vt 1.0 (`ghostty-vt` **0.3.1** overlays) |
| `terminal-backend-lisp` | **0.2.2** | pure-Lisp VT core backend. UTF-8 through encoding-protocol (one U+FFFD per maximal subpart). Same parity corpus |
| `pty-protocol` | **0.1.0** | run programs on pseudo-terminals: spawn, read/write, resize, signal (`stack-pty`) · [cookbook](cookbooks/terminal.md) |
| `pty-backend-native` | **0.2.1** | forkpty-style on Unix, ConPTY on Windows (`libpty-cl`) |
| `tui-protocol` | **0.3.0** | Elm-architecture TUIs on a cell canvas (`stack-tui`). 0.3.0: progress bar (tqdm `format_meter`) + table (`rich.table` layout); 406/406 · [tui](capabilities/tui.md) |
| `tui-backend-terminal` | **0.1.0** | headless TUI driver on any `terminal-protocol` emulator (tests, agents) |
| `tui-backend-tty` | **0.1.1** | Real terminal for `tui-protocol`: termios raw mode + `SIGWINCH` (Unix), console VT mode (Windows), CFFI into libc / kernel32. Restores on any exit · [tui](capabilities/tui.md) |
| `markdown-protocol` | **0.4.0** | CommonMark 0.31.2 (652/652) + GFM tables, strike, autolinks, task lists, footnotes (23/23); opt-in code block metadata and source-style round trips with `write-markdown` (`stack-markdown`) · [brief](capabilities/markdown.md) |
| `tui-markdown` | **0.2.1** | markdown + diff rendering for `tui-protocol` (`stack-tui-md`) · [brief](capabilities/tui-markdown.md) |
| `html-markdown` | **0.1.0** | The markdown AST as html-protocol nodes. Safe URL hook, heading ids (`stack-html-markdown`) · [brief](capabilities/html-markdown.md) |
| `canvas-protocol` | **0.6.0** | Live HTML canvases: components, tables, forms with `coerce-form`, htmx helpers, SSE, freeze, chart model, engine SVG, uploads, app assets (`stack-canvas`). 0.4.0 exports `validate-component` and the component slot readers (`card-title`, `input-name`, …) for ui-protocol. 0.5.0: the SVG allowlist and upload `accept` matching are policy-protocol policies; `unsafe-svg-decisions` explains each stripped item (canvas-protocol#10) 0.6.0: per-series `:mark` (`:line` `:scatter` `:step` `:area`) and `:markers` (`t` / `nil` / `:auto`, off above 100 points); SVG backend `canvas-backend-svg` **0.2.0** draws them (canvas-protocol#24) · [canvas](capabilities/canvas.md) |
| `ui-protocol` | **0.2.2** | U0: Elm-style native UI protocol (`stack-ui`): init/update/view over canvas components plus window nodes, a pure reconciler to backend ops, commands and subscriptions, `ui-call` thread hop, a11y lint. `ui-protocol/headless` backend for tests. 0.2.0 exports the backend-facing run engine (`make-ui-run`, `ui-run-step`, `ui-run-wait`, `backend-wake`, …) for U1/U2 backends. 0.1.1 adds the thread 0 hand-off (`run-on-main-thread`, `:on-main-thread`) via trivial-main-thread · [ui-protocol](https://github.com/egao1980/ui-protocol) (draft) |
| `template-protocol` | **0.6.0** | Templates as a structural sexp IR (`stack-template`). Validator with trust profiles (built-in, or policy-protocol policies via `template-protocol/policy`), expression language over the json-protocol data model, filter/test/global/method registries, one code generator plus an IR interpreter, text emitter, `deftemplate`, compile cache, undefined-variable and sandbox-limit conditions with restarts. 0.6.0 adds Jinja block and include options: `(:block name :scoped nil …)`, `(:block-ref name)`, `:include … :inherit-blocks nil` / `:with-context nil`, an error for `(:call-super)` with no parent, a module cache for imports without context, `template-undefined-error` for an undefined callee, and `template-module-name`. 0.5.0 adds macros as values: `(:import name &key with-context)` gives a `template-module` (its macros and top-level names), `(:macro "m")` a `template-macro`, `:call` / `:call-expr` take a callee expression, and the header `:extends` may be an expression (a name or a list, first found). 0.4.0 adds `(:var "n" :default expr)` (no undefined handling for an unbound name) and `template-value-string`, a per-syntax hook for `(:value …)` output. 0.3.0 adds loaders (`make-string-loader`, `make-directory-loader`, `make-system-loader`, `get-template`), `(:include …)` by a name computed at render time with block overrides, working `:block` / `:call-super` / `:extends`, `(:indent …)` line prefixes, `(:render-source …)` (compile and render a source in place), `(:data)` and any value as render data, and `find-syntax-by-extension`. 0.2.4 adds `:value-size` and `:integer-digits` limits on the operators that build values (`*`, `+`, `~`, `**`, checked before building), `check-template-limit` for front-end entries, and per-render `render-template :limits`. 0.2.3 makes the data model generic (`template-items`, `template-length`, `template-truthy-p`, `template-contains-p`, `template-equal`, `template-compare`, so backend values act as sequences or mappings), lists namespace attributes in insertion order, and gives filters `current-template-environment` and `signal-template-render-error`. 0.2.2 lets `:break` / `:continue` leave a `:capture` inside a loop, as Jinja does for a block set (no assignment, the partial capture is dropped). 0.2.1 adds per-environment filter/test/global/method registries, looked up before the global ones. 0.2.0 adds lexical scopes (`:set`, compiled to Lisp variables), namespaces (`:set-attr`), `:capture`, `:call-expr` (short-circuits), recursive loops and `:shallow` undefined · [template](capabilities/template.md) |
| `template-backend-jinja` | **0.4.0** | Jinja 3.1 syntax front end for template-protocol (`stack-template-jinja`). `:jinja` and `:hf-chat` environments. Chat templates render byte for byte as transformers renders them (`render-chat-template`). 0.4.0: `import`, `from … import a as b`, `with` / `without context`, `{% call ns.m() %}`, macros as values, `extends` of any expression (variable, list) on template-protocol 0.5.0 (template-backend-jinja#11). 0.3.0: `extends` (static name), `block`, `super()`, `self.name()`, `include` (`ignore missing`, name lists, `with context`) on template-protocol 0.4.0, templates from the environment's `:loader`; `:include-depth 64` default limit (template-backend-jinja#9). 0.2.2: `startswith` / `endswith` reject a list (or any non-str, non-tuple) with Python's TypeError message (template-backend-jinja#7). 0.2.1: tuples are `(:global "tuple" …)` as method arguments too, and `startswith` / `endswith` take them (template-backend-jinja#2). 0.2.0: untrusted environments get default limits (`*default-limits*`: 100000 loop iterations, recursion 64, 16M output characters and value size, 4300-digit integers; overridable per environment or render, `nil` only with `:profile :trusted`), and `join` / `indent` / `replace` / `sum` / `tojson(indent=)` check value size. `range` keeps Jinja's MAX_RANGE · [template](capabilities/template.md) |
| `template-backend-mustache` | **0.2.0** | Mustache front end for template-protocol (`:mustache`, extension `mustache`). mustache/spec v1.4.3 green with the optional modules (dynamic names, inheritance, lambdas), compiled and interpreted. Lambdas are Lisp functions in the data; partials and parents come through the environment's loader; `{{x}}` escapes `& < > "`. 0.2.0 (on template-protocol 0.4.0): works under `:undefined :strict`; true / false print `true` / `false`, null and missing names `""`; a plain alist or plist iterates, `template-dict` / namespaces / `template-get` objects push as a context · [template](capabilities/template.md) |
| `org-markup` | **0.1.1** | Org-mode subset → the markdown AST + `#+KEY` keywords (`stack-org`) · [brief](capabilities/org-markup.md) |
| `highlight-protocol` | **0.1.0** | syntax highlighting: lexers → `(class . text)` tokens, `hl-` HTML spans, light / dark stylesheet (`stack-highlight`) · [brief](capabilities/highlight.md) |
| `image-protocol` | **0.4.0** | Decode / encode / probe / convert images over several backends, Pillow-equal resize / thumbnail / crop / rotate / flip / composite (`stack-image`). A backend can take over resize (`backend-resize`, 0.3.0). `:reducing-gap` pays off in pure Lisp (image-protocol#9) · [image](capabilities/image.md) |
| `image-backend-lisp` | **0.1.0** | Pure Lisp backend: own PNG / APNG / BMP codecs, cl-jpeg (JPEG), skippy (GIF decode), zpng (PNG encode). Bounded inflate, limits before allocation, fuzz-tested |
| `image-backend-stb` | **0.3.1** | stb_image / stb_image_write with Fedora's security patches. stb_image_resize2 fast path for `resize-image` |
| `music-theory` | **0.6.0** | spelled pitch, intervals, keys, meter, chord symbols, Roman numerals, key detection · [music-theory](capabilities/music-theory.md) |
| `score-protocol` | **0.4.0** | score model: parts, measures, voices, lyrics, chord symbols, edits, builder · [score](capabilities/score.md) |
| `score-backend-musicxml` | **0.1.1** | MusicXML 4.0 (.musicxml, .mxl) reader and writer |
| `midi-protocol` | **0.1.0** | MIDI 1.0 events + Standard MIDI File read / write |
| `audio-protocol` | **0.2.0** | PCM buffers, WAV, mixing, resampling, MIDI rendering, DSP basics · [audio](capabilities/audio.md) |
| `engrave-protocol` | **0.1.0** | scores to SVG pages with id maps, timemaps and PDF · [engrave](capabilities/engrave.md) |
| `transcribe-protocol` | **0.1.0** | monophonic audio-to-notes model and protocol · [transcribe](capabilities/transcribe.md) |
| `transcribe-backend-pyin` | **0.1.0** | pYIN pitch tracking + HMM note segmentation |
| `http-server-protocol` | **0.8.0** | CLOS server. Clack env. 0.8.0: `request-body-octets` / `request-body-text` read the body once with a `:max-bytes` limit and the Content-Type charset; 413 / 400 / 415 conditions (http-server-protocol#12). Named routes: `{id:int}` templates, `url-for`, 405 + `Allow`, mounts (http-server-protocol#15; `%2F` kept under a prefix, #30). `:log` / `:backlog` on `serve` (http-server-protocol#25, #26). Hunchentoot / Woo / **`http-server-backend-http2` 0.6.0** (`http2-server-log`, http2 lines to the log, needs `http2` ≥ 2.1.15). `query-params` → alist, bad escape → `bad-query-string` (router 400) (http-server-protocol#34) |
| `http-server-backend-hunchentoot` | **0.6.0** | Default server backend (Windows + Unix). Bad `%` escapes reach the app (#29). `:backlog` → listen backlog, worker cap via `make-hunchentoot-backend :max-thread-count :max-accept-count` (#26). An unread request body is dropped (≤ 64 KiB) or the connection closes, the app's `Connection: close` closes (#35). Mutual TLS: `:ssl-client-ca` asks for and checks a client certificate (0.5.0, #39). 0.6.0: a chunked `:raw-body` ends at the last chunk; `:ssl-client-verify :optional`/`:required`, client cert in the env (#42) |
| `http-server-backend-woo` | **0.6.1** | Unix / libev second backend. TLS files honoured or refused (#23). Bind errors from `start`, `running-p` follows the loop (#24). Text 500 body (#25). The app's `Connection: close` closes (#35). 0.6.0: client-cert options as Hunchentoot (#42). 0.6.1: woo 0.12.1 (a large request no longer blocks the loop on macOS, #43), fast-http 0.3.1 (a request pipelined after a chunked body, #36) |
| `http-server-backend-http2` | **0.6.0** | HTTP/2 Clack backend (RFC 8441 Extended CONNECT). HTTP/1.1 connection headers from the app are dropped (#35). 0.6.0: request bodies (`:raw-body`, `:content-length`, `:content-type`), peer address, client-cert options (#41, #42; http2 ≥ 2.1.19) |
| `middleware-protocol` | **0.4.0** | abstract handler middleware: one `handle` GF, mixins, `map-response`, `error-handler` · [middleware](capabilities/middleware.md) |
| `middleware-backend-clack` | **0.2.0** | middleware adapter for Clack apps (requests, handler, streaming responses) |
| `middleware-backend-blackbird` | **0.2.0** | middleware adapter for blackbird promises (asynchronous responses) |
| `middleware-cors` | **0.3.1** | CORS headers and preflight, Fetch-spec conformant, decided on policy-protocol |
| `middleware-headers` | **0.1.0** | adds configured response headers |
| `middleware-timing` | **0.1.0** | times each request, immediate and deferred |
| `middleware-metrics` | **0.1.1** | `/metrics` from telemetry-protocol, request duration per route and status, `/healthz` and `/readyz` |
| `middleware-rate-limit` | **0.1.1** | token-bucket rate limits on cache-protocol, decided on policy-protocol, 429 with Retry-After |
| `middleware-token-gate` | **0.1.0** | one-time bootstrap token exchanged for an HttpOnly session cookie, decided on policy-protocol · [middleware](capabilities/middleware.md) |
| `session-protocol` | **0.2.2** | server-side sessions for Clack apps: store over cache-protocol, cookie policy · [session](capabilities/session.md) |
| `cli-protocol` | **0.3.0** | CLI parse/run + Windows dialects; `emit-completion` for bash / zsh / fish / pwsh (Click bash 21/23) ([cookbook](cookbooks/cli.md)) |
| `cli-backend-clingon` | **0.3.0** | default CLI backend |
| `cli-backend-adopt` | **0.2.0** | alternate CLI backend |
| `serdes-protocol` | **0.4.0** | format encode/decode + Gray/JSONL/events + media types · [cookbook](cookbooks/serdes.md) |
| `sexp-protocol` | **0.3.0** | serdes `:sexp` implementor |
| `csv-protocol` | **0.1.0** | serdes `:csv` / `:tsv` (RFC 4180 dialects) · [cookbook](cookbooks/csv.md) |
| `encoding-protocol` | **0.9.0** | RFC 4648 / QP / RLE. Fast Base16, `encode-base16 :case :lower` / `decode-base16` with `:start` / `:end` (0.9.0). RFC 3986 `percent-encode` / `percent-decode`. Strict UTF-8 decode (`stack-encoding`). Lenient and incremental UTF-8 decode, one U+FFFD per maximal subpart (`decode-utf-8-lenient`, `make-utf-8-decoder`, 0.8.0; 0.8.1 loads on ABCL). MIME/IANA charset names (`find-encoding` resolves one without interning it, for untrusted input). windows-125x, cp866, mac-roman, tis-620 / cp874 in core. iso-2022-jp, big5, euc-kr + cp949, gb18030 (Python-exact) in per-charset systems loaded on first use (`*auto-load-charsets*`; `load-charsets` before `save-lisp-and-die`; `/cjk` loads all). Serdes via `/serdes` · [encoding-protocol](capabilities/encoding-protocol.md) |
| `binary-protocol` | **0.1.1** | Python `struct` pack/unpack (`stack-binary`). IEEE infinity / NaN as Python. No RFC 4648 · [binary-protocol](capabilities/binary-protocol.md) |
| `compression-protocol` | **0.10.0** | Codec + zip/ustar (`compress` / `decompress`; `:tar` / `:tar.gz`; `:bzip2` inflate). `stream-read-available` and `octets-ready-p`: decoders read what has arrived instead of waiting for a full buffer. `crc32` (0.9.0). Zip write `:method :deflate` + `:date` (0.10.0; Python zipfile 5/5 both ways) |
| `compression-backend-chipz` | **0.4.0** | `:gzip` `:zlib` `:deflate` + `:bzip2` inflate (chipz + salza2). Streaming inflate passes each flushed block through (chipz 0.8.2) |
| `mime-protocol` | **0.4.1** | Serdes `:mime` / `:multipart` (binary). `parse-mime-body` (media type + body). `effective-content-type` (RFC 2045 default). Nested multiparts. Canonical header names. Browser form-data names (UTF-8, literal backslash). Header fields: C0 controls but HTAB refused (`mime-header-error`), raw non-UTF-8 fields relayed as their octets (`copy-headers`), long lines folded, RFC 2047 `encode-header-text` / `decode-header-text` in any charset encoding-protocol knows (`Shift_JIS`, `gb2312`, `euc-jp`, `windows-31j`, the CJK charsets loaded on first use), RFC 2231 ext-values likewise. RFC 2231 continuations. Form-data has no `name*` / `filename*` (refused unless equal to `filename`, never written; RFC 7578 §4.2, 0.3.6). `guess-type` / `add-type` · [mime-protocol](capabilities/mime-protocol.md) |
| `mail-protocol` | **0.4.0** | Email compose/parse/send (`stack-mail`). Date / Message-ID, `add-alternative` / `add-attachment` (long and non-ASCII filenames as RFC 2231 `filename*`). RFC 5322 addresses (envelope = addr-specs), RFC 2047 headers. Body charsets by IANA / Python name (`Shift_JIS`, `gb2312`, …), CJK charsets loaded on first use (no `encoding-protocol/cjk` dependency; delivered images: `(encoding-protocol:load-charsets :all)` before saving). Bcc envelope-only. IMAP client (no CR/LF/NUL in a command; literals, modified UTF-7) · [mail-protocol](capabilities/mail-protocol.md) |
| `mail-backend-memory` | **0.4.0** | record sent messages |
| `mail-backend-smtp` | **0.4.0** | SMTP AUTH PLAIN / LOGIN, STARTTLS, implicit TLS (cl-stack-ssl). 8BITMIME / SMTPUTF8. No CR/LF in a command |
| `ldap-protocol` | **0.1.0** | LDAP (RFC 4511 / 4515), `stack-ldap` |
| `object-store-protocol` | **0.1.1** | S3-shaped object store + in-memory store. String bodies are UTF-8 (object-store-protocol#1) |
| `object-store-backend-s3` | **0.5.2** | S3 / MinIO backend (SigV4; no crypto backend dependency). botocore credential chain: env, assume-role, web identity, SSO + token refresh (0600 cache), files, `credential_process`, container, IMDSv2; refresh; region / endpoint from profile. botocore 75/75 chain, 22/22 region / endpoint |
| `cache-protocol` | **0.3.1** | Get / put (`:ttl`) / delete / incr / CAS. Atomic in-memory TTL cache, monotonic clock (`stack-cache`). LRU `:max-entries` / `:max-weight`, `:on-evict`, `cache-stats`, `memoize` / `defmemo`, expired purge on put (cachetools 69/69) · [cache](capabilities/cache.md) |
| `redis-protocol` | **0.1.0** | Redis / Valkey client over RESP3: typed commands (strings, hashes, lists, sets, zsets, streams), pipelines, MULTI / EXEC / WATCH, scripts, pub/sub. redis-py 123/123 |
| `cache-backend-redis` | **0.4.0** | cache-protocol on redis-protocol (0.4.0). RESP3 Redis / Valkey: host/port or `redis[s]://` URL, AUTH (Redis 5 fallback), SELECT, TLS. A dropped socket or `-LOADING` is retried once on a new connection. Ratio values and connection options on a caller `:stream` / `:send-fn` are refused |
| `mq-protocol` | **0.1.0** | `publish` / `poll-messages` / `ack` / `nack` (`stack-mq`) · [mq](capabilities/mq.md) |
| `mq-backend-amqp` | **0.4.1** | AMQP 0-9-1 (RabbitMQ) in Lisp: SASL PLAIN, heartbeats, Basic.Get, broker Close as conditions, TLS, `:blocked-connection-timeout`. Field arrays decode to vectors · canary [`mq-parity`](https://github.com/egao1980/mq-parity) **0.2.0** |
| `mq-backend-kafka` | **0.2.3** | Kafka over librdkafka 2.16.0 native overlays (darwin arm64, linux amd64 / arm64, windows amd64): consumer groups, `ack` commits the offset · canary [`mq-parity`](https://github.com/egao1980/mq-parity) **0.2.0** |
| `cbor-protocol` | **0.1.0** | serdes `:cbor` · [cbor-protocol](capabilities/cbor-protocol.md) |
| `messagepack-protocol` | **0.1.0** | serdes `:messagepack` / `:msgpack` · [messagepack-protocol](capabilities/messagepack-protocol.md) |
| `avro-protocol` | **0.1.3** | serdes `:avro` · [avro-protocol](capabilities/avro-protocol.md) |
| `arrow-protocol` | **0.6.1** | Serdes `:arrow` / `:parquet` (`stack-arrow`). `:storage :static` 64-byte aligned where buffer-protocol supports it (0.6.1). `combine-batches` / `table-column` `:storage :static` / `:foreign`, one copy per batch (0.6.0). A null column in IPC has no buffers (0.5.1). IPC reads large / view strings and binaries, large and fixed-size lists, and dictionary fields (0.5.0). Parquet lists nested in lists, maps and structs (0.4.4). Pyarrow 26 cross-check fixes (0.4.3). Decimals as exact values (0.4.0). Arrow C Data Interface, zero copy (`arrow-protocol/c-data`, 0.3.0) · [arrow](capabilities/arrow.md) |
| `buffer-protocol` | **0.3.1** | Typed, sliceable `:lisp` / `:static` / `:foreign` buffers and bulk copies (`stack-buffer`); arrow-protocol and python-backend-cffi storage. `:static :alignment` on SBCL Linux / macOS (up to 4096), elsewhere `buffer-alignment-unsupported` with restart `use-default-alignment` (0.3.0). ABCL `:static` of every element type (0.3.1). Shared owners, aligned foreign buffers (0.2.0) · [buffer-protocol](https://github.com/egao1980/buffer-protocol) |
| `log-protocol` | **0.1.3** | Level + filters + async. text/structured. Stream sink ([cookbook](cookbooks/logging.md)) |
| `telemetry-protocol` | **0.3.2** | Traces / spans + thin metrics (`stack-telemetry`). Random W3C ids. Prometheus text exposition (0.3) |
| `telemetry-backend-otlp` | **0.4.0** | OTLP/HTTP JSON |
| `cl-stack-snappy` | **1.3.1.4** | Snappy raw + framed. HTTP CE uses raw. 4th part = package revision |
| `cl-stack-ssl` | **3.5.9.9** | OpenSSL 3.5.9 LTS overlays for stock `cl+ssl` (linux/darwin/windows). Staged `SSL_CERT_*` reach child images. A dumped image makes its SSL context at first use, not at load (cl-stack-ssl#23). Exports an SSL I/O surface (`ssl-read`, `ssl-write`, `ssl-get-error`, ...). Reads under CCL. TLS defaults: TLS 1.2 minimum, ECDHE + AEAD suites, OpenSSL's X25519MLKEM768-first key shares (`apply-tls-defaults`, `ssl-group-name`) |
| `cl-stack-brotli` | **1.2.1.4** | Brotli 1.2.1 overlays + thin CFFI (`br`). Decoding streams answer `listen` and pass each flushed block through |
| `cl-stack-zstd` | **1.5.7.5** | Zstandard 1.5.7 overlays + thin CFFI (`zstd`). Decoding streams answer `listen` and pass each flushed block through |
| `http-encoding-chipz` | **0.1.2** | `gzip` / `deflate` Content-Encoding. Decoded live |
| `http-encoding-brotli` | **0.1.2** | `br`. Decoded live |
| `http-encoding-zstd` | **0.1.2** | `zstd`. Decoded live |
| `http-encoding-snappy` | **0.1.1** | `snappy` (raw, not framed) |
| `log-backend-log4cl` | **0.1.1** | Default log backend. **Separate repo** |
| `log-backend-vom` | **0.1.1** | Alternate log backend. **Separate repo** |
| `grpc-protocol` | **0.2.0** | gRPC wire / channel (`:compression` facade) |
| `grpc-backend-http2` | **0.5.0** | Unary + server-stream + interleaved bidi. Accept handler runs on the HTTP/2 reader. gzip/deflate frames (`http-body-pipe`). Canary [`grpc-parity`](https://github.com/egao1980/grpc-parity) |
| `grpc-backend-native` | **0.1.0** | C-core (linux/darwin) |
| `protobuf-protocol` | **0.3.0** | serdes `:protobuf` + proto3 JSON / WKT |
| `protobuf-backend-cl-protobufs` | **0.3.1** | default protobuf backend |
| `event-protocol` | **0.7.0** | Event-loop generics (`wake-call` / `submit` / `close-event-loop`). Cancel tokens (`make-cancel-token`, `request-cancel`, `on-cancel`, `:timeout` → `event-timeout`). `event-protocol/promises`: `await` a promise, `gather`, `run-promise` (asyncio.run shape), task groups (`with-task-group`, `spawn-task`, `task-group-error`; asyncio.TaskGroup shape) Promises settled from any thread (0.6.0): `make-promise` (resolve / reject from any thread, `on-cancel`), `wait-promise` (block without driving a loop), `request-cancel-on-loop`, `promise-state`; `on-settled` (0.7.0) |
| `event-backend-libuv` | **0.2.9** | Default (Windows-primary). libuv 1.53.0. Per-loop submit pool. The wake queue is atomic on every Lisp; off SBCL a `wake-call` from another thread could be lost (0.2.9, python-backend-cffi#48). `wake` / `wake-call` from other threads cannot race `close-event-loop`, and a late one signals `event-loop-error` (event-backend-libuv#33, 0.2.5). `close-event-loop` does not wait for a running submit thunk, its late result is dropped (0.2.4) |
| `event-backend-libev` | **0.2.5** | Unix second backend. Per-loop submit pool. The wake queue is atomic on every Lisp (0.2.5, as libuv 0.2.9). One callback table per loop, so loops on several threads keep their own callbacks (0.2.3, http-backend-async#108) |
| `event-backend-nio` | **0.1.2** | ABCL / JVM NIO. Binds `*event-loop*` in `run` |
| `cl-stack-executors` | **0.2.0** | BT pools backends *may* plug into `submit`. Futures and `pmap` (0.2.0) |
| `cffi` | **0.24.1.86.2** | via cl-stack-systems import (egao1980/cffi fork: cffi/cffi master + CCL/macOS symbol lookup fix, cffi/cffi#444, + ABCL vector data fix, cffi/cffi#445; plain upstream once both merge) |
| `asdf-native` | **0.3.3** | `(:native-library "foo")` ASDF component: natives load at ASDF load by absolute path (env override → `native/` overlay → `lib/<os>-<arch>/`). cl-repo derives overlays from it · [overlays](overlays.md) |
| `asdf-python` | **0.4.2** | `(:python-requirements "python" :packages ("numpy>=2"))` ASDF component: installs a system's Python packages at ASDF load into a venv shared across systems (uv or pip; `*venv*` / `ASDF_PYTHON_VENV` pick another). `venv-python`, `venv-python-info` (libpython paths) for CPython wrappers. Version conflicts signal `requirements-conflict` (restarts: own venv, other specs, constraints, uv overrides; `*on-conflict* :split`); `:lock "pylock.toml"` (own venv); one image installs at a time (`venv-locked`) · [foreign runtimes](capabilities/foreign-runtimes.md) `:python-version "3.14"` / `"3.14t"` picks a uv-managed interpreter (0.4.0; `python-version-mismatch` with `recreate-venv`); `venv-python-info` reports `:libpython` and `:free-threaded` |
| `python-backend-cffi` | **0.6.1** | CPython embedded through CFFI (SBCL, CCL, ECL, ABCL over JNA; a C compiler only on ECL): 0.6.1: needs atomic-protocol 0.1.2 (ECL arm64 release queue, #51) and event-backend-libuv 0.2.9 for async tests (#48). `(:cffi-python "python-cffi")` next to `:python-requirements`. Python 3.13–3.15 and free-threaded 3.14t / 3.15t (detector + one file per version). `py-call` / `py-eval` / object protocol; Lisp functions as Python callables from any thread, errors keep identity both ways, non-local exits cross Python frames; zero-copy arrays both ways through `buffer-protocol` (`py-buffer`, `py-memoryview`, `with-python-view` pins a `:lisp` vector for a scope, numpy); `define-python-module` with a module cache (numpy wrapped in 0.01 s on later starts), `define-python-class`, CLOS classes as Python types (`py-export-class`). `python-backend-cffi/async`: `py-await`, `py-promise` on event-protocol promises, `py-async-function`, a pool that grows for nested awaits, `define-python-async-module`, async iteration and `async with`. SBCL, CCL and ECL on x86-64 / arm64, ABCL 1.9 (0.6.0; no pinned views, Python 3.13 needs `-Xss8m`; per-host table in the capability page); one interpreter per image · [foreign runtimes](capabilities/foreign-runtimes.md) |
| `python-backend-py4cl2` | **0.1.0** | Python as a subprocess through py4cl2 (2.10.0 in the registry), in the venv asdf-python installed: `(:py4cl2-python "py4cl2")` next to `:python-requirements`, no init code. Any Lisp py4cl2 supports; values cross as text. `python-running-elsewhere` (restarts `restart-python`, `continue`) · [foreign runtimes](capabilities/foreign-runtimes.md) |
| `asdf-java` | **0.3.1** | `(:maven-dependencies "java" :artifacts ("g:a:v"))` ASDF component (also `g:a:packaging:v`, `g:a:packaging:classifier:v`): resolves a system's Maven artifacts (transitive) at ASDF load into a classpath set shared across systems (coursier or Maven). Version clashes signal `classpath-conflict` (restarts: own set, pins, other artifacts, accept); one image resolves at a time (`set-locked`). `system-classpath`, `system-maven-dependencies` for ABCL / OpenLDK · [foreign runtimes](capabilities/foreign-runtimes.md) |
| `rove` | **0.13.3** | Test framework (fork: `deftest-parametrize`, property tests). Mock docs name which inlined calls see a mock (0.13.3, cl-stack#661). Qlot consumers get every dependency again (0.13.2, cl-repository#345). `rove/mock` function and method mocks (0.13.0, cl-stack#590). `with-fixture` returns the body's values (0.12.2, cl-stack#630) · [testing](capabilities/testing.md) |

The channel and pin-file format is described in [pins.md](pins.md). The overlay platforms are listed in [overlays.md](overlays.md).

---

## 3. Minimal HTTP (facade)

```lisp
(cl-repo:load-system "cl-stack-http" :version "0.3.0")
;; optional CE codecs: http-encoding-chipz / -brotli / -zstd / -snappy

(defpackage #:demo (:use #:cl) (:local-nicknames (#:http #:cl-stack-http)))
(in-package #:demo)

;; :auto picks a backend: async/libuv, then dexador, for blocking and -async
;; calls (winhttp first on Windows). :async wires the libuv event backend
;; itself. A bound http:*http-backend* wins over :auto.
(http:ensure-http-backend :auto)

(let ((r (http:get "https://httpbin.org/get" :params '(("q" . "1")))))
  (format t "~a ~a~%" (http:response-status r) (http:response-http-version r))
  (princ (http:response-text r)))
```

### HTTP/2 preference (`http-protocol` 0.3.1+)

```lisp
(cl-repo:load-system "http-protocol" :version "0.5.2")
(cl-repo:load-system "http-backend-async" :version "0.4.0")
(cl-repo:load-system "event-backend-libuv" :version "0.2.7")

(setf http-backend-async:*event-backend-maker*
      (lambda () (event-backend-libuv:make-libuv-backend)))

(let* ((backend (http-backend-async:make-async-backend))
       (client (http-protocol:make-http-client backend :http-version :http/2))
       (req (http-protocol:make-http-request
             :url "https://nghttp2.org/" :http-version :http/2))
       (res (http-protocol:send backend client req)))
  (format t "~a ~a~%"
          (http-protocol:response-status res)
          (http-protocol:response-http-version res)))
```

| Preference | Meaning |
|------------|---------|
| `:auto` | Prefer H2 when the backend and the peer allow it (ALPN) |
| `:http/1.1` | Force 1.1 |
| `:http/2` | Require H2, or signal `http-version-not-available` |

The CLOS split: the protocol owns the preference, the ALPN helpers and the H2 header policy. The backends own the wire (or WinHTTP). The brief is [capabilities/http-protocol.md](capabilities/http-protocol.md). The recipes are in [cookbooks/http-client.md](cookbooks/http-client.md).

### WebSocket (`ws-protocol` 0.4.0+)

```lisp
(cl-repo:load-system "ws-protocol" :version "0.7.0")
(cl-repo:load-system "ws-backend-websocket-driver" :version "0.9.0") ; H1 Upgrade + H2 CONNECT server
(cl-repo:load-system "http-backend-async" :version "0.4.0") ; :http/2 Extended CONNECT client
;; Windows H1 Upgrade:
;; (cl-repo:load-system "http-backend-winhttp" :version "0.1.5")

(let* ((backend (http-backend-async:make-async-backend))
       (client (ws-protocol:make-ws-client backend :transport :http/2))
       (conn (ws-protocol:connect backend client "wss://example.com/ws")))
  (ws-protocol:on-event conn :message (lambda (msg) (print msg)))
  (ws-protocol:send-text conn "hi")
  (ws-protocol:close-connection conn))
```

| Preference | Meaning |
|------------|---------|
| `:auto` | Prefer `:http/2` when the backend lists it, else `:http/1.1` |
| `:http/1.1` | RFC 6455 Upgrade (websocket-driver / WinHTTP) |
| `:http/2` | RFC 8441 Extended CONNECT (async client; H2 server via `make-ws-server :transport :http/2`) |

An H2 server. `:ssl-cert` / `:ssl-key` are required, and `:auto` stays H1:

```lisp
(let* ((backend (ws-backend-websocket-driver:make-websocket-driver-backend))
       (server (ws-protocol:make-ws-server backend :transport :http/2
                                           :host "127.0.0.1" :port 8443 :path "/echo"
                                           :ssl-cert "cert.pem" :ssl-key "key.pem"
                                           :on-connect
                                           (lambda (conn)
                                             (ws-protocol:on-event conn :message
                                               (lambda (msg) (ws-protocol:send-text conn msg)))))))
  (ws-protocol:start-ws-server server))
```

A websocket next to your own routes on one Clack app (`ws-protocol` 0.6.0, `ws-backend-websocket-driver` 0.8.0, H1):

```lisp
(setf ws:*ws-backend* (ws-backend-websocket-driver:make-websocket-driver-backend))
(defun app (env)
  (if (string= (getf env :path-info) "/ws")
      (ws:upgrade env :on-connect (lambda (conn)
                                    (ws:on conn :message
                                           (lambda (msg) (ws:send conn msg)))))
      '(200 (:content-type "text/plain") ("hello"))))
```

The live gates are `HTTP_ASYNC_WS_H2_LIVE=1` and `WINHTTP_WS_LIVE=1` (or `feature-or-env-enabled-p`). The brief is [capabilities/ws-protocol.md](capabilities/ws-protocol.md). Recipes and demos are in [cookbooks/websocket.md](cookbooks/websocket.md).

### OAuth2 / JWT (optional packages)

```lisp
(cl-repo:load-system "cl-stack-oauth2" :version "0.2.0")
(cl-repo:load-system "cl-stack-jwt" :version "0.3.3")

;; OAuth2 client-credentials → pass as :auth to stack-http
(defvar *auth*
  (stack-oauth2:make-oauth2-auth
   :token-url "https://as.example/oauth/token"
   :client-id "cid" :client-secret "sec"
   :scope '("api.read") :grant :client-credentials))
(http:get "https://api.example/v1/me" :auth *auth*)

;; JWT crypto (not HTTP) — crypto-protocol sign/hmac
(stack-jwt:encode :hs256 key '(("sub" . "u")))
(stack-jwt:decode :hs256 key token)
```

---

## 4. Event loop (promises)

```lisp
(cl-repo:load-system "event-protocol" :version "0.5.0")
(cl-repo:load-system "event-backend-libuv" :version "0.2.7")

(let* ((eb (event-backend-libuv:make-libuv-backend))
       (el (event-protocol:make-event-loop eb)))
  (event-protocol:with-event-backend (eb)
    (event-protocol:with-event-loop-var (el)
      ;; defer / sleep* / register-io / wake-call / submit — see capability brief
      )))
```

From synchronous code, `run-promise` does what `asyncio.run(asyncio.gather(…))` does: it makes a loop, binds it, awaits the promise and closes the loop.

```lisp
(cl-repo:load-system "event-protocol" :version "0.5.0")   ; + event-protocol/promises
(stack-event-promises:run-promise
 (lambda ()
   (stack-event-promises:gather
    (stack-http:get-async "https://httpbin.org/get")
    (stack-http:get-async "https://httpbin.org/uuid")))
 :backend (event-backend-libuv:make-libuv-backend)
 :timeout 30)
;; => (#<HTTP-RESPONSE> #<HTTP-RESPONSE>)
```

The default backend is **libuv** (Windows-primary). The second backend on Unix is **libev**. The brief is [capabilities/event-protocol.md](capabilities/event-protocol.md).

---

## 5. A live session in another runtime (`repl-protocol` 0.4.1+)

The same calls drive a Lisp image, Python, Node.js, a browser page, a shell and PowerShell. Each connection says what it can do (`repl-capabilities`). Here is Python: an error is a returned `debugger-state`, the frames stay alive, and you can fix the code and retry. This needs `python3` on `PATH`. It is alpha.

```lisp
(asdf:load-system "repl-backend-python")
(asdf:load-system "process-backend-uiop")
(process-backend-uiop:use-uiop-process-backend)

(defvar *py* (stack-repl:repl-spawn (repl-backend-python:make-python-backend)))

(stack-repl:repl-eval *py* "x = 41")
(stack-repl:repl-eval *py* "x + 1")              ; → #<EVAL-RESULT 42>

(stack-repl:repl-compile-string *py* "def ratio(a, b):
    return a / b")

(stack-repl:repl-eval *py* "ratio(1, 0) + 1")
;; → #<PYTHON-DEBUGGER-STATE level 1 thread MainThread: ZeroDivisionError: division by zero>
;;   restarts: 0 ABORT, 1 RETRY

(stack-repl:repl-frame-locals *py* 0)       ; a = 1, b = 0

;; fix the function while the stop is open
(stack-repl:repl-compile-string *py* "def ratio(a, b):
    return a / b if b else 0")

(stack-repl:repl-invoke-restart *py* 1)     ; RETRY → #<EVAL-RESULT 1>
(stack-repl:repl-disconnect *py* :kill t)
```

The other runtimes are `repl-backend-shell`, `repl-backend-cdp`, `repl-backend-powershell`, and `repl-backend-swank` / `repl-backend-slynk` for Lisp images. The brief, with the measured capability matrix, is [capabilities/repl.md](capabilities/repl.md).

---

## 6. Consumer CI skeleton

```yaml
jobs:
  test:
    uses: egao1980/cl-repository/.github/workflows/test-system.yml@main
```

Rules (non-negotiable):

- Dependencies come from **GHCR via cl-repo**, not from sibling git checkouts.
- An unforked third-party library goes through a [`cl-stack-systems`](https://github.com/egao1980/cl-stack-systems) import and is republished into `cl-systems`.
- Never require `LD_LIBRARY_PATH` / `DYLD_LIBRARY_PATH` for correctness.

---

## 7. Where next

| Want | Go |
|------|----|
| requests/httpx recipes | [cookbooks/http-client.md](cookbooks/http-client.md) |
| WebSocket recipes / demos | [cookbooks/websocket.md](cookbooks/websocket.md) |
| RPC / SSE / MCP | [cookbooks/rpc.md](cookbooks/rpc.md) · [sse.md](cookbooks/sse.md) · [mcp.md](cookbooks/mcp.md) |
| Lisp tools for agents (MCP) | [cookbooks/lisp-mcp.md](cookbooks/lisp-mcp.md) · [tutorial](tutorials/lisp-mcp-session.md) |
| Live sessions: Lisp, Python, JavaScript, shells, PowerShell | [capabilities/repl.md](capabilities/repl.md) |
| A2A / AG-UI | [cookbooks/a2a.md](cookbooks/a2a.md) · [ag-ui.md](cookbooks/ag-ui.md) |
| AI agent loop | [cookbooks/ai-agent.md](cookbooks/ai-agent.md) · [tutorial: long runs](tutorials/agent-harness.md) |
| Blackboard / capabilities | [cookbooks/blackboard.md](cookbooks/blackboard.md) |
| LLM generate / stream / embed | [cookbooks/llm.md](cookbooks/llm.md) |
| Schema / datetime / conditions | [schema.md](cookbooks/schema.md) · [datetime.md](cookbooks/datetime.md) · [conditions.md](cookbooks/conditions.md) |
| Protocol decisions / RFCs | [capabilities/](capabilities/) |
| Overlay platforms | [overlays.md](overlays.md) |
| Pin channels | [pins.md](pins.md) |
| cl-repository deep dive | [egao1980/cl-repository](https://github.com/egao1980/cl-repository) |
| macOS protobuf/grpc note | [lisp-workspace QUICKSTART-MAC](https://github.com/egao1980/lisp-workspace/blob/main/docs/QUICKSTART-MAC.md) (agent workspace) |

---

## Maintaining this doc

When you merge and publish a user-visible feature:

1. Bump the row in [§2 Current stack pins](#2-current-stack-pins-bump-when-publishing).
2. Add or adjust a minimal snippet in §3–5 if the DX entry point changed.
3. Link any new cookbook under [cookbooks/README.md](cookbooks/README.md).
4. Keep the design depth in the capability briefs. Do not dump RFCs here.

Agents: treat an outdated pin table as a bug. Edit this file in the same PR that publishes the OCI tag when you can.
