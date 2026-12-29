# Latvian Name Days

`lnd` looks up Latvian name days from the command line.

## Requirements

- [Blood](https://blood-lang.org/) 0.0.26+ (`blood` on `PATH`)
- Clang 16+ (Blood uses it to build native code)
- `curl` (at runtime, for `lnd --update`)

On Arch Linux, the [blood-lang](https://aur.archlinux.org/packages/blood-lang) AUR package is a common install path.

## Build

```sh
make
```

Binary: `dist/lnd`

Install to `~/.local/bin`:

```sh
make install
```

### Build flags

The Makefile runs:

```sh
blood build lnd.main -o dist/lnd
strip -s dist/lnd
```

Release size on Linux x86_64 is about 533 KB (stripped ELF). The Blood runtime is linked into the binary.

Check and test:

```sh
make check
make test
```

## Usage

```sh
# Today's name days
dist/lnd

# Specific date
dist/lnd -d 2026-05-22

# Refresh cached data from VVC
dist/lnd --update
```

## Data source

The tool fetches name lists from the [VVC](https://www.vvc.gov.lv/lv/latviesu-tradicionalo-kalendarvardu-saraksts)
(Latvian State Language Center). It stores them locally as CSV (`~/.cache/lnd/namedays.csv`, 30-day TTL).
If the cache is missing, expired, or unreadable, the tool uses built-in data.

### Cache format

```
version=1
cached_at=1735459200
---
1|1|Laimnesis, Solvita, Solvija
...
```

## Other implementations

| Language | Branch |
|---|---|
| Zig | `main` |
| Odin | `odin` |
| C | `c` |
| TypePHP | `php` |
| Goose | `goose` |
| Blood | `blood` (this branch) |
| Rust | `rust` |

See [vs.md](vs.md) for a comparison of the seven versions.