# Zig vs Odin vs C vs TypePHP vs Goose vs Blood vs Rust

This page compares the seven `lnd` implementations.

| | **Zig** (`main`) | **Odin** (`odin`) | **C** (`c`) | **TypePHP** (`php`) | **Goose** (`goose`) | **Blood** (`blood`) | **Rust** (`rust`) |
|---|---|---|---|---|---|---|---|
| Branch | `main` | `odin` | `c` | `php` | `goose` | `blood` | `rust` |
| Build | `zig build -Doptimize=ReleaseSmall` | `make` | `make` | `make` | `make` | `make` | `make` |
| Binary | `zig-out/bin/lnd` | `dist/lnd` | `dist/lnd` | `dist/lnd` | `dist/lnd` | `dist/lnd` | `dist/lnd` |
| Release ELF | ~223 KB | ~259 KB | ~47 KB | ~287 KB | ~97 KB | ~533 KB | ~376 KB |
| Runtime libs | none | none | none | `libphp.so` + `libphpx.so` (~25 MB stripped) | none | none (dynamic `libc`) | none (dynamic `libc`) |
| Cache file | `~/.cache/lnd/namedays.json` | `~/.cache/lnd/namedays.csv` | `~/.cache/lnd/namedays.csv` | `~/.cache/lnd/namedays.json` | `~/.cache/lnd/namedays.csv` | `~/.cache/lnd/namedays.csv` | `~/.cache/lnd/namedays.csv` |

The seven versions use the same CLI, embedded fallback data, VVC `--update` fetch, and 30-day cache TTL.

## Source size

App code only (`main` + embedded data, plus manifest where noted):

| | Zig | Odin | C | TypePHP | Goose | Blood | Rust |
|---|---:|---:|---:|---:|---:|---:|---:|
| Lines | 680 | 736 | 891 | 644 | 723 | 713 | 706 |
| Words | 5,781 | 5,103 | 3,528 | 2,627 | 5,207 | 5,102 | 4,974 |
| Size | 34.8 KB | 30.3 KB | 25.5 KB | 22.4 KB | 32.7 KB | 36.5 KB | 32.4 KB |

Per file:

| File | Lines | Words | Size |
|---|---:|---:|---:|
| `src/main.zig` / `lnd.odin` / `lnd.c` / `lnd.php` / `lnd.goose` / `main.blood` / `src/main.rs` | 306 / 361 / 518 / 269 / 347 / 330 / 320 | 1,071 / 1,136 / 1,743 / 846 / 1,233 / 1,106 / 972 | 9.8 KB / 8.6 KB / 11.6 KB / 7.1 KB / 9.1 KB / 9.5 KB / 8.7 KB |
| `src/data.zig` / `data.odin` / `data.c` / `data.php` / `data.goose` / `data.blood` / `src/data.rs` | 374 / 375 / 373 / 375 / 376 / 377 / 373 | 4,710 / 3,967 / 1,785 / 1,781 / 3,974 / 3,978 / 3,972 | 25.0 KB / 21.7 KB / 13.9 KB / 15.4 KB / 23.5 KB / 26.8 KB / 23.5 KB |

Zig also includes `build.zig` (34 lines, 0.9 KB). Odin, C, TypePHP, Goose, Blood, and Rust use a `Makefile`. TypePHP also has `project.yml` (9 lines). C also includes `data.h` (17 lines). Goose also includes `native.c` (69 lines) and `lnd.build` (2 lines) for `localtime_r` and `curl`. Blood also includes `package.blood` (6 lines). Rust also includes `Cargo.toml` (13 lines).

## Binary size

Sizes are from Linux x86_64 with size-optimized release builds.

| Build | ELF size |
|---|---:|
| Zig `ReleaseSmall` | 223 KB |
| Odin `-o:size -disable-assert` + strip + `--gc-sections` | 259 KB |
| C `-O2 -s` + `--gc-sections` | 47 KB |
| TypePHP `-O2 --lto` + strip | 287 KB |
| Goose `goose build` + strip | 97 KB |
| Blood `blood build` + strip | 533 KB |
| Rust `cargo build --release` (`opt-level = "z"`, LTO) + strip | 376 KB |

C is still the smallest standalone ELF. Goose sits between C and Zig. Blood and Rust link larger runtimes; Rust with `opt-level = "z"` sits between Goose and Zig in size.

TypePHP is a different class of binary. The ELF is 287 KB, close to Zig and Odin, because it is dynamically linked. At start it loads:

| Library | Stripped size |
|---|---:|
| `libphp.so` (embed SAPI) | 23.3 MB |
| `libphpx.so` | 1.4 MB |
| `lnd` + both libs | 24.9 MB |

Zig, Odin, C, Goose, Blood, and Rust do not need those libraries. A fair TypePHP deploy size is about 25 MB, not 287 KB.

## Runtime

Process wall time on Linux x86_64. Each figure is the median of 200 runs after 20 warm-up runs. The timer wraps a full process start and exit, so most of the cost is startup, not the name table scan.

Lookup for a fixed date (`lnd -d 2026-06-24`):

| | Zig | Odin | C | TypePHP | Goose | Blood | Rust |
|---|---:|---:|---:|---:|---:|---:|---:|
| Median | 1.45 ms | 1.29 ms | 0.98 ms | 25.7 ms | 1.43 ms | 4.15 ms | 4.39 ms |
| Mean | 1.45 ms | 1.29 ms | 0.99 ms | 25.5 ms | 1.36 ms | 4.09 ms | 4.38 ms |
| Min | 1.11 ms | 0.90 ms | 0.47 ms | 11.6 ms | 0.60 ms | 1.75 ms | 1.67 ms |
| p95 | 1.67 ms | 1.58 ms | 1.26 ms | 30.7 ms | 1.70 ms | 4.96 ms | 5.40 ms |
| vs C (median) | 1.5× | 1.3× | 1.0× | 26× | 1.5× | 4.2× | 4.5× |

Blood and Rust figures use the same harness on one machine (`date +%s%N` around process start and exit).

Today's names (`lnd`) and help (`lnd --help`) land in the same band for each language. C is the fastest process start. Zig, Odin, and Goose cluster around 1.3–1.5 ms. TypePHP spends about 26 ms on PHP embed startup before it does any lookup.

## Differences

| Topic | Zig | Odin | C | TypePHP | Goose | Blood | Rust |
|---|---|---|---|---|---|---|---|
| Cache format | JSON | Pipe-delimited CSV | Pipe-delimited CSV | JSON | Pipe-delimited CSV | Pipe-delimited CSV | Pipe-delimited CSV |
| Date/time | `localtime_r` via libc | `libc.localtime` | `localtime_r` | PHP `localtime` after `/etc/timezone` | `localtime_r` via `native.c` | `std.time.local` + `wall_ns` | `localtime_r` via `libc` crate |
| Update fetch | `curl` via `std.process` | `curl` via `os.process_exec` | `curl` via `popen` | `curl` via `shell_exec` | `curl` via `system` in `native.c` | `curl` via `std.sys.shell_command` | `curl` via `std::process::Command` |
| Fallback | Embedded `data.zig` | Embedded `data.odin` | Embedded `data.c` | Embedded `data.php` | Embedded `data.goose` | `data.blood` | `src/data.rs` |

## Build commands

```sh
# Zig (main branch)
git checkout main
zig build -Doptimize=ReleaseSmall

# Odin (odin branch)
git checkout odin
make

# C (c branch)
git checkout c
make

# TypePHP (php branch)
git checkout php
make

# Goose (goose branch)
git checkout goose
make

# Blood (blood branch)
git checkout blood
make

# Rust (rust branch)
git checkout rust
make
```
