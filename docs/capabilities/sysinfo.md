# sysinfo-protocol — system information (psutil role)

**Issue:** [#591](https://github.com/egao1980/cl-stack/issues/591) (gap check [#587](https://github.com/egao1980/cl-stack/issues/587))  
**Repos:** [`sysinfo-protocol`](https://github.com/egao1980/sysinfo-protocol) · [`sysinfo-backend-darwin`](https://github.com/egao1980/sysinfo-backend-darwin) · [`sysinfo-backend-linux`](https://github.com/egao1980/sysinfo-backend-linux) · [`sysinfo-backend-windows`](https://github.com/egao1980/sysinfo-backend-windows)  
**Current (2026-12-07):** protocol **0.1.2**, darwin **0.1.0**, linux **0.1.1**, windows **0.1.1**.  
**Status:** shipped, alpha. psutil parity runs in CI on Linux, macOS and Windows.

This library reports on CPU, memory, disks, network and processes. Python's psutil is the reference: the same metrics with the same definitions, checked against psutil on the same machine. Java's `OperatingSystemMXBean` / OSHI and Node's `os` cover the same ground.

Conventions: [API.md](../API.md).

---

## Decisions

| Decision | Choice |
|----------|--------|
| **Shape** | A CLOS protocol (`sysinfo-protocol`) plus one backend per OS. Loading a backend sets `*sysinfo-backend*`. Each backend loads on every OS and supports nothing outside its own. |
| **Native access** | CFFI against libraries that are already in the process (libc, libSystem, Windows system DLLs). There is nothing to install or ship. It never shells out to `ps`, `top`, `wmic` or PowerShell. |
| **Linux** | procfs (`/proc/stat`, `/proc/meminfo`, `/proc/<pid>/{stat,statm,status}`, `/proc/net/dev`, `/proc/self/mounts`), sysfs (CPU topology and frequency), `statvfs`, `sysconf`, `getpwuid_r`. `*procfs-path*` points at another procfs mount. |
| **macOS** | `sysctl` / `sysctlbyname`, Mach `host_statistics64` / `host_processor_info`, libproc (`proc_listallpids`, `proc_pidinfo`, `proc_pidpath`), `getattrlist`, `getloadavg`. |
| **Windows** | kernel32 (with the psapi `K32*` calls), ntdll `NtQuerySystemInformation` / `NtQueryInformationProcess`, iphlpapi `GetAdaptersAddresses` / `GetIfEntry2`, advapi32 (process user), shell32 `CommandLineToArgvW`, powrprof `CallNtPowerInformation`. 64-bit only. |
| **Records** | Read-only structs. Sizes are in bytes, durations in seconds (double-float), percentages run 0–100 rounded to 0.1, and times are Unix-epoch. A NIL slot means the OS does not report the field. |
| **Missing metric** | Signals `unsupported-metric` (a `sysinfo-error`). `supports-p` returns NIL for it (for example `load-average` on Windows and `cpu-frequency` on Apple silicon). |
| **Processes** | `process-lookup-error` is the parent of `no-such-process` (which is the parent of `zombie-process`) and `access-denied`. `process-iterate` skips pids it may not read. Before each skip it signals `skipping-process` (not an error) with the restarts `continue` (skip) and `use-value` (supply another `process-info`). |
| **Restarts** | Every public call offers `use-value`, which returns a value in place of the error (`load-average` takes a list of three). |
| **Status (macOS)** | `p_stat` is SRUN for nearly every process, so the status comes from flags, as in psutil (session leader → `:sleeping`; system, exiting → `:idle`). |
| **CPU percent** | There is no hidden state. `cpu-percent` returns `(values percent sample)`. Pass the sample as `:since` next time, or pass `:interval` to sleep between two samples. |

## Surface

```lisp
(sysinfo-protocol:cpu-count)                   ; → 10
(sysinfo-protocol:cpu-percent :interval 0.5)   ; → 12.3d0, sample
(sysinfo-protocol:virtual-memory)              ; → #S(VIRTUAL-MEMORY :TOTAL … :PERCENT 65.7d0 …)
(sysinfo-protocol:disk-usage "/")
(sysinfo-protocol:net-io-counters :pernic t)
(sysinfo-protocol:process-info nil)            ; this process
(sysinfo-protocol:process-iterate #'print)     ; every readable process
```

How psutil names map to this library:

- `cpu_count` is `cpu-count`.
- `cpu_times` is `cpu-times` / `per-cpu-times`.
- `cpu_freq` is `cpu-frequency`.
- `getloadavg` is `load-average`.
- `virtual_memory` / `swap_memory`, `disk_partitions` / `disk_usage`, `net_io_counters` and `boot_time` are covered too.
- `pids` / `pid_exists` is `pid-exists-p`.
- `Process(pid)` is `process-info`.
- `cmdline` is `process-cmdline`.
- `process_iter` is `process-iterate`.

The full table is in the protocol README.

Portable code depends on all three backends:

```lisp
:depends-on ("sysinfo-protocol"
             (:feature :darwin "sysinfo-backend-darwin")
             (:feature :linux "sysinfo-backend-linux")
             (:feature :windows "sysinfo-backend-windows"))
```

## Tests

- `sysinfo-protocol/suite`: `run-sysinfo-suite :backend b` checks invariants on the live machine (used ≤ total, percent in range, own pid listed, …). Every backend runs it.
- `sysinfo-protocol/parity`: `run-psutil-parity :backend b` runs psutil through `uv run --with psutil` before and after our sample.
  - Fixed facts must match. That includes the status, for pid 1 and for a sleeping child the runner starts.
  - Moving counters must fall between the two psutil samples.
  - Levels (memory in use, load) get a tolerance.
  - CI gets uv from the reusable test workflow's `uv: "true"` input. A missing uv fails the parity test in CI and skips it on a dev machine.

## Not yet

- Windows: folder mount points, psutil's `compressed` / `readonly` drive options, usernames for pid 0 and 4: [sysinfo-backend-windows#2](https://github.com/egao1980/sysinfo-backend-windows/issues/2).
- Sensors (temperatures, fans, battery), per-process open files / connections / I/O counters, `net_connections`, `users`.
