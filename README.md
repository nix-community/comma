# comma

Comma runs software without installing it.

Basically it just wraps together `nix shell -c` and `nix-index`. You stick a `,` in front of a command to
run it from whatever location it happens to occupy in `nixpkgs` without really thinking about it.

## Installation

  comma is in nixpkgs so you can install it just like any other package.

  Either add `comma` to `systemPackages` in your NixOS configuration (PREFERRED)

  ```nix
  environment.systemPackages = with pkgs; [ comma ];
  ```

  Or install it in your nix environment. (DISCOURAGED)

  ```bash
  nix-env -f '<nixpkgs>' -iA comma
  ```

  Get the required nix-index database from

  [nix-index-database ad-hoc-download section](https://github.com/nix-community/nix-index-database?tab=readme-ov-file#ad-hoc-download)
  Remember to keep it up to date

  Alternatively you may use `programs.nix-index-database.comma.enable` in the module from [nix-index-database](https://github.com/nix-community/nix-index-database), in that case do not add `comma` to `systemPackages` yourself.

## Usage

```bash
, cowsay neato
```

### Shell

Use `-s`/`--shell` to open a shell that has the packages of the given commands
instead of running one. It is the shell comma was started from, and several
commands can be given:

```bash
, -s cowsay lolcat
```

### Install

Use `-i`/`--install` to install the package of a command into your profile
instead of running it, from the same nixpkgs that commands are run from:

```bash
, -i cowsay
```

This uses `nix-env`, or `nix profile` if your profile is managed by it.

Consider switching from `nix-env` to `nix profile`. It records the flake that
a package is from, so `nix profile upgrade` upgrades it from there. Installing
anything with `nix profile install` turns your profile into one of
`nix profile`; `nix-env` can't be used on it after that, and comma uses
`nix profile` for it from then on.

### Choosing nixpkgs

By default comma uses `<nixpkgs>` from `NIX_PATH` if it is set, otherwise the
`nixpkgs` flake from the registry. Use `-F`/`--nixpkgs-flake` or the
`COMMA_NIXPKGS_FLAKE` environment variable to pick another flake; it takes
precedence over `NIX_PATH`:

```bash
, -F github:nixos/nixpkgs/nixos-unstable croc --version
```

### Cache

Comma supports caching both the choices (i.e., once you select a derivation for
a command, it will always return the same derivation) and paths (i.e., once the
path is evaluated by Nix, we will always return the same path until it is GC'd).
You can control those options by using `--cache-level` flag or `COMMA_CACHING`
environment variable:

- `0`: completely disables caching
- `1`: only cache choices
- `2` (default): also caches paths

To always evaluate the path again for only some commands, while still
remembering the package choice, list them in the `COMMA_NO_CACHE_PATH`
environment variable (comma separated). For a single run, `--cache-level 1`
does the same:

```bash
export COMMA_NO_CACHE_PATH=yt-dlp,gallery-dl
```

These commands then always run the version from the nixpkgs comma currently
uses, which isn't necessarily the newest one. The `nixpkgs` flake follows the
flake registry; on NixOS it is usually pinned to the system's nixpkgs and only
changes with `nixos-rebuild`. A `<nixpkgs>` channel only changes when the
channel is updated.

Use `, --print-cache` to see the cached choices and paths, `--delete-entry` to
drop the entry for a command and `--empty-cache` to clear it completely.

The cache is the file `$XDG_STATE_HOME/comma/choices`
(`~/.local/state/comma/choices`). If comma can't decode it, e.g. because it
was written by a version of comma with another cache format, the file is moved
to `choices.old` next to it and comma starts with an empty cache.

Cache for path is the default since it makes subsequent usage of a command much
faster:

```
$ hyperfine "./result/bin/comma --cache-level=1 ls" "./result/bin/comma --cache-level=2 ls"
Benchmark 1: ./result/bin/comma --cache-level=1 ls
  Time (mean ± σ):      1.050 s ±  0.021 s    [User: 0.540 s, System: 0.210 s]
  Range (min … max):    1.009 s …  1.075 s    10 runs

Benchmark 2: ./result/bin/comma --cache-level=2 ls
  Time (mean ± σ):       6.6 ms ±   1.0 ms    [User: 3.0 ms, System: 3.5 ms]
  Range (min … max):     5.8 ms …  11.3 ms    297 runs

  Warning: Statistical outliers were detected. Consider re-running this benchmark on a quiet system without any interferences from other programs. It might help to use the '--warmup' or '--prepare' options.

Summary
  ./result/bin/comma --cache-level=2 ls ran
  159.25 ± 23.44 times faster than ./result/bin/comma --cache-level=1 ls
```

However, it also means you may not run the most up-to-date version of a
command, specially if you don't run Nix's garbage collector often. If this is
an issue for you, set `COMMA_CACHING=1`.

## Using another implementation of Nix

To use another implementation of Nix, such as Lix, override the package. With
the package of this flake, only its wrapper is built again, not comma:

```nix
environment.systemPackages = [ (pkgs.comma.override { nix = pkgs.lix; }) ];
```

## Prebuilt index

https://github.com/nix-community/nix-index-database

Comma looks for the database in `$NIX_INDEX_DATABASE` if it is set, otherwise
in `$XDG_CACHE_HOME/nix-index/files` (`~/.cache/nix-index/files`).

The NixOS, nix-darwin and home-manager modules of nix-index-database don't put
the database in either place. They wrap `nix-locate` so that only it knows
where the database is, and the `comma` package doesn't run the `nix-locate`
from `PATH`. So a `comma` that you install yourself next to the module fails
with `Nix-index database not found`, even though `nix-locate` and
`command-not-found` work.

Let the module install a comma that knows the database instead, and remove
`comma` from your own packages:

```nix
programs.nix-index-database.comma.enable = true;
```

With the home-manager module, `programs.nix-index.symlinkToCacheHome = true;`
also works, since it links the database to `~/.cache/nix-index/files`.

## Running with Sudo

If your nix-index isn't at the default location then you will need to pass the NIX_INDEX_DATABASE variable.
```bash
sudo --preserve-env=NIX_INDEX_DATABASE , hello
```
