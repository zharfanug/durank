# Changelog

## v1.1.0 - 2026-12-24

### Added
- COUNT and DIRECTORY work in either order: `durank /var/log 20` is the same as `durank 20 /var/log`.

### Changed
- Extra arguments are refused instead of silently ignored (`durank /var/log 20 x`, two counts, two directories). A directory named only with digits needs a path, e.g. `./2024`.
- Logging to a file (`LOG_TO_FILE=true`) now needs `LOG_FILE` too; there's no default file in `/tmp` any more.

## v1.0.3 - 2026-12-04

### Changed
- `durank -U`: after replacing itself, the update finishes in the new version, so later improvements to the update steps apply right away.

## v1.0.2 - 2026-12-04

### Fixed
- Installer and `-U` no longer warn that the install folder is missing from `PATH` when it's there with a trailing slash or via a symlinked path.
- Installer and `-U` now warn when another `durank` earlier in `PATH` would run instead of the one just installed.

## v1.0.1 - 2026-12-04

### Changed
- `durank -U` stops with a clear error if the latest version can't be read (for example a proxy or captive portal page), instead of reporting "up to date".
- `durank -U` confirms the new version after updating.
- Clearer message when `-U` lacks write access to the install folder.

## v1.0.0 - 2026-12-04

First release as a standalone tool (previously part of linux-helper).

### Added
- Install with one command: system-wide to `/opt/durank` (linked as `/usr/local/bin/durank`) or per user to `~/.local/durank`.
- Bash and POSIX `sh` builds; the installer picks one and verifies its SHA-256 checksum.
- `-U` to update, `-v` to show the version.

### Changed
- No longer needs the `column` command.
- Also lists entries whose names start with `..`.
- A directory that doesn't exist is an error, instead of an empty table.
