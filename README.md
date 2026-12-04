# durank

Show what is using disk space in a directory, largest first.

```
$ durank 5 /var

Disk usage in: /var
─────────────────────────────────────────
  2.1G  /var/lib
864.0M  /var/cache
120.3M  /var/log
  4.0M  /var/backups
   12K  /var/spool
─────────────────────────────────────────
Total: 3.1G
```

## Install

System-wide (installs to `/opt/durank`, available to all users as `durank`):

```sh
curl -fsSL https://github.com/zharfanug/durank/releases/latest/download/install.sh | sudo sh
```

Current user only (installs to `~/.local/durank`, no root needed):

```sh
curl -fsSL https://github.com/zharfanug/durank/releases/latest/download/install.sh | sh
```

No curl? Use `wget -qO- <url> | sh` instead.

The installer uses the bash build when bash is available and the POSIX `sh` build otherwise, and verifies the download against its published SHA-256 checksum.

## Usage

```
durank [COUNT] [DIRECTORY]
```

| Argument | Description |
|---|---|
| `COUNT` | Number of entries to show (default `10`, `0` = all) |
| `DIRECTORY` | Directory to inspect (default: current directory) |

| Option | Description |
|---|---|
| `-U` | Update to the latest release |
| `-v`, `--version` | Show version |
| `-h`, `--help` | Show help |

Examples:

```sh
durank              # top 10 in the current directory
durank 20 /var/log  # top 20 in /var/log
durank 0 /          # everything under /
```

Hidden files and directories are included.

## Update

```sh
sudo durank -U   # system-wide install
durank -U        # current-user install
```

## Uninstall

```sh
sudo rm -rf /opt/durank /usr/local/bin/durank   # system-wide
rm -rf ~/.local/durank                          # current user
```

## License

[GPL-3.0-or-later](LICENSE)
