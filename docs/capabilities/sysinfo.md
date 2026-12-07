# sysinfo-protocol — system information (psutil role)

**Issue:** [#591](https://github.com/egao1980/cl-stack/issues/591) (gap check [#587](https://github.com/egao1980/cl-stack/issues/587))  
**Repos:** [`sysinfo-protocol`](https://github.com/egao1980/sysinfo-protocol) · [`sysinfo-backend-darwin`](https://github.com/egao1980/sysinfo-backend-darwin) · [`sysinfo-backend-linux`](https://github.com/egao1980/sysinfo-backend-linux) · [`sysinfo-backend-windows`](https://github.com/egao1980/sysinfo-backend-windows)  
**Current (2026-12-07):** protocol **0.1.2**, darwin **0.1.0**, linux **0.1.1**, windows **0.1.1**.  
**Status:** shipped, alpha. psutil parity runs in CI on Linux, macOS and Windows.

CPU, memory, disks, network and processes, with Python's psutil as the reference: same metrics, same definitions, checked against psutil on the same machine. Java's `OperatingSystemMXBean` / OSHI and Node's `os` cover the same ground.

Conventions: [API.md](../API.md).

---

## Decisions

| Decision | Choice |
|----------|--------|
| **Shape** | CLOS protocol (`sysinfo-protocol`) + one backend per OS. Loading a backend sets `*sysinfo-backend*`; each loads on every OS and supports nothing off its own |
| **Native access** | CFFI against libraries already in the process (libc, libSystem, Windows system DLLs). Nothing to install or ship. No shelling out to `ps`, `top`, `wmic` or PowerShell |
| **Linux** | procfs (`/proc/stat`, `/proc/meminfo`, `/proc/<pid>/{stat,statm,status}`, `/proc/net/dev`, `/proc/self/mounts`), sysfs (CPU topology and frequency), `statvfs`, `sysconf`, `getpwuid_r`. `*procfs-path*` points at another procfs mount |
| **macOS** | `sysctl` / `sysctlbyname`, Mach `host_statistics64` / `host_processor_info`, libproc (`proc_listallpids`, `proc_pidinfo`, `proc_pidpath`), `getattrlist`, `getloadavg` |
| **Windows** | kernel32 (with the psapi `K32*` calls), ntdll `NtQuerySystemInformation` / `NtQueryInformationProcess`, iphlpapi `GetAdaptersAddresses` / `GetIfEntry2`, advapi32 (process user), shell32 `CommandLineToArgvW`, powrprof `CallNtPowerInformation`. 64-bit only |
| **Records** | Read-only structs. Bytes, seconds (double-float), percent 0–100 rounded to 0.1, Unix-epoch times. NIL slot = the OS does not report the field |
| **Missing metric** | `unsupported-metric` (a `sysinfo-error`); `supports-p` says NIL for it (e.g. `load-average` on Windows, `cpu-frequency` on Apple silicon) |
| **Processes** | `process-lookup-error` › `no-such-process` (› `zombie-process`), `access-denied`. `process-iterate` skips pids it may not read; before each skip it signals `skipping-process` (not an error) with restarts `continue` (skip) and `use-value` (another `process-info`) |
| **Restarts** | Every public call offers `use-value`: return a value instead of the error (`load-average` takes a list of three) |
| **Status (macOS)** | `p_stat` is SRUN for nearly every process, so status comes from flags as in psutil (session leader → `:sleeping`; system, exiting → `:idle`) |
| **CPU percent** | No hidden state: `cpu-percent` returns `(values percent sample)`; pass the sample as `:since` next time, or `:interval` to sleep between two samples |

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

psutil → here: `cpu_count` → `cpu-count`, `cpu_times` → `cpu-times` / `per-cpu-times`, `cpu_freq` → `cpu-frequency`, `getloadavg` → `load-average`, `virtual_memory` / `swap_memory`, `disk_partitions` / `disk_usage`, `net_io_counters`, `boot_time`, `pids` / `pid_exists` → `pid-exists-p`, `Process(pid)` → `process-info`, `cmdline` → `process-cmdline`, `process_iter` → `process-iterate`. Full table: the protocol README.

Portable code depends on all three backends:

```lisp
:depends-on ("sysinfo-protocol"
             (:feature :darwin "sysinfo-backend-darwin")
             (:feature :linux "sysinfo-backend-linux")
             (:feature :windows "sysinfo-backend-windows"))
```

## Tests

- `sysinfo-protocol/suite`: `run-sysinfo-suite :backend b` checks invariants on the live machine (used ≤ total, percent in range, own pid listed, …). Every backend runs it.
- `sysinfo-protocol/parity`: `run-psutil-parity :backend b` runs psutil through `uv run --with psutil` before and after our sample. Fixed facts must match (status too, for pid 1 and a sleeping child the runner starts); moving counters must fall between the two psutil samples; levels (memory in use, load) get a tolerance. CI gets uv from the reusable test workflow's `uv: "true"` input; a missing uv fails the parity test in CI and skips it on a dev machine.

## Not yet

- Windows: folder mount points, psutil's `compressed` / `readonly` drive options, usernames for pid 0 and 4: [sysinfo-backend-windows#2](https://github.com/egao1980/sysinfo-backend-windows/issues/2).
- Sensors (temperatures, fans, battery), per-process open files / connections / I/O counters, `net_connections`, `users`.
