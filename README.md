# Latvian Name Days

`lnd` looks up Latvian name days from the command line.

This branch compiles the tool with [TypePHP](https://github.com/swoole/typephp) (`tpc`).

## Requirements

- [TypePHP](https://github.com/swoole/typephp) `tpc` 0.6.5 or later
- PHP 8.5 with the embed SAPI (`libphp.so`) and `php-config`
- [PHPX](https://github.com/swoole/phpx) built against that same PHP (`libphpx.so`)
- A C++ compiler (`g++`)
- `curl` (at runtime, to fetch data from VVC)

Set `PHP_HOME`, `PHPX_HOME`, and `LD_LIBRARY_PATH` so `tpc` and `lnd` can load `libphp.so` and `libphpx.so`. See the [TypePHP install docs](https://swoole.com/aot/en/docs/install).

The Makefile defaults:

```
TPC_HOME  = ~/.local/share/typephp/tpc
PHP_HOME  = ~/.local/share/typephp/php
PHPX_HOME = $(TPC_HOME)/vendor/swoole/phpx
```

Override these if your layout differs.

## Build

```sh
make
```

Binary: `dist/lnd`

Install the binary to `~/.local/bin`:

```sh
make install
```

The process still needs `libphp.so` and `libphpx.so` on the library path. Example:

```sh
export PHP_HOME="$HOME/.local/share/typephp/php"
export PHPX_HOME="$HOME/.local/share/typephp/tpc/vendor/swoole/phpx"
export LD_LIBRARY_PATH="$PHP_HOME/lib:$PHPX_HOME/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
```

### Build flags

The Makefile builds for a small ELF:

```sh
tpc project.yml -O2 --lto --php-version 8.5 -o dist/lnd
strip -s dist/lnd
```

Release ELF size: about 287 KB. That file is not standalone. It loads `libphp.so` (about 23 MB stripped) and `libphpx.so` (about 1.4 MB stripped). Together that is about 25 MB.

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
(Latvian State Language Center). It stores them locally (`~/.cache/lnd/namedays.json`, 30-day TTL).
If the cache is missing, expired, or the network is unavailable, the tool uses built-in data.

## Other implementations

| Language | Branch |
|---|---|
| Zig | `main` |
| Odin | `odin` |
| C | `c` |
| TypePHP | `php` (this branch) |
| Goose | `goose` |
| Blood | `blood` |
| Rust | `rust` |

See [vs.md](vs.md) for a comparison of the seven versions.
