#!/usr/bin/env bash
# durank v1.0.3 - https://github.com/zharfanug/durank
# SPDX-License-Identifier: GPL-3.0-or-later

TOOL_NAME=durank
TOOL_REPO=zharfanug/durank
TOOL_VERSION=1.0.3

# Logging and colors.

LOG_FILE=${LOG_FILE:-/tmp/${TOOL_NAME}.log}
LOG_TO_FILE=${LOG_TO_FILE:-false}

# shellcheck disable=SC2034
if [ -t 2 ]; then
  ESC=$(printf '\033')
  R="${ESC}[1;31m"
  G="${ESC}[1;32m"
  Y="${ESC}[1;33m"
  B="${ESC}[1;34m"
  DIM="${ESC}[2m"
  C0="${ESC}[0m"
else
  R='' G='' Y='' B='' DIM='' C0=''
fi

log_format() {
  _level=$1
  shift
  _ts=$(date '+%Y-%m-%d %H:%M:%S %z')
  _msg="$_ts - $_level : $*"

  case $_level in
    WARN)  printf '%s\n' "$_ts - ${Y}WARN${C0} : $*" >&2 ;;
    ERROR) printf '%s\n' "$_ts - ${R}ERROR${C0} : $*" >&2 ;;
    *)     printf '%s\n' "$_msg" ;;
  esac

  if [ "$LOG_TO_FILE" = "true" ]; then
    printf '%s\n' "$_msg" >>"$LOG_FILE"
  fi
}

log()       { log_format INFO "$@"; }
log_warn()  { log_format WARN "$@"; }
log_error() { log_format ERROR "$@"; }

die() {
  log_error "$@"
  exit 1
}

# Dependency guards.

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Required command not found: $1"
}

require_cmd_list() {
  for _cmd do
    require_cmd "$_cmd"
  done
}

is_root() {
  [ "$(id -u)" -eq 0 ]
}

# Downloading release assets and verifying checksums.

# Where release assets come from. ZN_DL_BASE may point to a URL or to a local
# directory holding the same files (offline install).
zn_asset_base() {
  printf '%s\n' "${ZN_DL_BASE:-https://github.com/${TOOL_REPO}/releases/latest/download}"
}

# download URL OUTPUT: curl, falling back to wget. Returns non-zero on failure.
download() {
  _url=$1
  _out=$2

  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --connect-timeout 5 --max-time 60 -o "$_out" "$_url"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$_out" --timeout=10 --tries=1 "$_url"
  else
    log_error "Neither curl nor wget is available, please install one of them"
    return 1
  fi
}

# fetch_asset NAME OUTPUT: get one release asset from zn_asset_base.
fetch_asset() {
  _base=$(zn_asset_base)
  if [ -d "$_base" ]; then
    cp "$_base/$1" "$2" 2>/dev/null
  else
    download "$_base/$1" "$2"
  fi
}

# sha256_of FILE: prints the hash, or nothing if no sha256 tool exists.
sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  elif command -v sha256 >/dev/null 2>&1; then
    sha256 -q "$1"
  fi
}

# verify_sha256 FILE HASH_FILE: 0 = verified or skipped (with warning),
# 1 = mismatch.
verify_sha256() {
  _expected=$(awk '{print $1; exit}' "$2" 2>/dev/null)
  if [ -z "$_expected" ]; then
    log_warn "Checksum file is empty, checksum NOT verified"
    return 0
  fi

  _actual=$(sha256_of "$1")
  if [ -z "$_actual" ]; then
    log_warn "No sha256 tool found (sha256sum/shasum/sha256), checksum NOT verified"
    return 0
  fi

  if [ "$_expected" != "$_actual" ]; then
    log_error "Checksum mismatch for ${1##*/} (expected $_expected, got $_actual)"
    return 1
  fi

  log "Checksum verified"
}

# Installing a tool: /opt/<tool> as root, ~/.local/<tool> otherwise.

zn_default_prefix() {
  if is_root; then
    printf '%s\n' "/opt/$TOOL_NAME"
  else
    printf '%s\n' "$HOME/.local/$TOOL_NAME"
  fi
}

# bash build if bash exists, POSIX sh build otherwise.
zn_variant() {
  if command -v bash >/dev/null 2>&1; then
    printf 'bash\n'
  else
    printf 'sh\n'
  fi
}

# zn_realdir DIR: physical path (symlinks and trailing slashes resolved),
# empty if DIR doesn't exist.
zn_realdir() {
  (cd "$1" 2>/dev/null && pwd -P)
}

# zn_path_hint BIN_DIR: warn only when typing the tool's name would NOT run
# the copy in BIN_DIR: either BIN_DIR isn't in PATH, or another copy of the
# tool comes earlier in PATH.
zn_path_hint() {
  _bin=$1
  _want=$(zn_realdir "$_bin")
  _first=
  _first_dir=
  _in_path=

  _old_ifs=$IFS
  IFS=:
  set -f
  for _d in $PATH; do
    [ -n "$_d" ] || continue
    _real=$(zn_realdir "$_d")
    [ -n "$_real" ] || continue
    if [ -z "$_first" ] && [ -f "$_d/$TOOL_NAME" ] && [ -x "$_d/$TOOL_NAME" ]; then
      _first=$_d/$TOOL_NAME
      _first_dir=$_real
    fi
    [ "$_real" = "$_want" ] && _in_path=1
  done
  set +f
  IFS=$_old_ifs

  if [ -n "$_in_path" ]; then
    [ "$_first_dir" = "$_want" ] && return 0
    log_warn "$_first comes earlier in your PATH, so '$TOOL_NAME' runs that copy, not $_bin/$TOOL_NAME"
    log_warn "Move $_bin before $(dirname "$_first") in PATH, or remove the other copy"
    return 0
  fi

  if [ -f "$HOME/.bashrc" ]; then
    # shellcheck disable=SC2088
    _rc="~/.bashrc"
  else
    # shellcheck disable=SC2088
    _rc="~/.profile"
  fi

  log_warn "$_bin is not in your PATH. Add it with:"
  # shellcheck disable=SC2016
  printf '\n  echo '\''export PATH="%s:$PATH"'\'' >> %s\n\n' "$_bin" "$_rc" >&2
  log_warn "Then open a new shell. Install as root to get a /usr/local/bin/$TOOL_NAME link for all users instead."
  if [ -n "$_first" ]; then
    log_warn "Until then, '$TOOL_NAME' runs $_first"
  fi
}

# zn_install_files [PREFIX]: download, verify and swap in the latest release,
# and (as root) link it. The part of an install an old copy runs during -U,
# so keep it small and stable. Everything else belongs in zn_post_update.
zn_install_files() {
  _prefix=${1:-$(zn_default_prefix)}
  _variant=$(zn_variant)
  _asset="$TOOL_NAME.$_variant"
  _bin_dir="$_prefix/bin"
  _target="$_bin_dir/$TOOL_NAME"

  _tmp=$(mktemp -d 2>/dev/null) || die "Could not create a temporary directory"
  # shellcheck disable=SC2064
  trap "rm -rf '$_tmp'" EXIT INT TERM

  log "Downloading $_asset from $(zn_asset_base)"
  fetch_asset "$_asset" "$_tmp/$_asset" || die "Failed to download $_asset"

  if fetch_asset "$_asset.sha256" "$_tmp/$_asset.sha256"; then
    verify_sha256 "$_tmp/$_asset" "$_tmp/$_asset.sha256" || die "Aborting install, nothing was changed"
  else
    log_warn "Could not get $_asset.sha256, checksum NOT verified"
  fi

  mkdir -p "$_bin_dir" || die "Could not create $_bin_dir"
  if is_root; then
    # Explicit modes: a hardened umask (e.g. 027) would otherwise leave
    # these 750 and block other users from running the tool.
    chmod 755 "$_prefix" "$_bin_dir" || die "Could not set permissions on $_prefix"
  fi

  # Copy beside the target, then rename: replaces atomically, even while
  # the old copy is running (self-update).
  cp "$_tmp/$_asset" "$_target.new" || die "Could not write to $_bin_dir"
  chmod 755 "$_target.new"
  mv -f "$_target.new" "$_target" || die "Could not install $_target"
  log "Installed $_target ($_variant build)"

  if is_root; then
    ln -sf "$_target" "/usr/local/bin/$TOOL_NAME" || die "Could not link /usr/local/bin/$TOOL_NAME"
    log "Linked /usr/local/bin/$TOOL_NAME"
  fi

  rm -rf "$_tmp"
  trap - EXIT INT TERM
}

# zn_install: fresh install from install.sh (always the newest code).
zn_install() {
  zn_install_files
  is_root || zn_path_hint "$(zn_default_prefix)/bin"
}

# Self-update (-U).

# zn_ver_gt A B: true if version A is newer than B (X.Y.Z, optional "v").
zn_ver_gt() {
  awk -v a="${1#v}" -v b="${2#v}" 'BEGIN {
    na = split(a, x, "."); nb = split(b, y, ".")
    n = na > nb ? na : nb
    for (i = 1; i <= n; i++) {
      if (x[i] + 0 > y[i] + 0) exit 0
      if (x[i] + 0 < y[i] + 0) exit 1
    }
    exit 1
  }'
}

zn_latest_version() {
  _vf=$(mktemp 2>/dev/null) || return 1
  if fetch_asset VERSION "$_vf"; then
    tr -d ' \r\n' <"$_vf"
    rm -f "$_vf"
  else
    rm -f "$_vf"
    return 1
  fi
}

zn_self_update() {
  _self=$(readlink -f "$0" 2>/dev/null) || _self=$0
  _prefix=${_self%/bin/*}

  if [ "$_self" != "$_prefix/bin/$TOOL_NAME" ]; then
    die "$_self is not an installed copy, use the install script instead"
  fi

  if [ ! -w "$_prefix/bin" ]; then
    case $_prefix in
      /opt/*) die "No write access to $_prefix/bin, run as root: sudo $TOOL_NAME -U" ;;
      *) die "No write access to $_prefix/bin, run -U as the user who installed it" ;;
    esac
  fi

  _latest=$(zn_latest_version) || die "Could not get the latest version"
  case $_latest in
    ''|*[!0-9.]*|.*|*.|*..*) die "Got an invalid latest version ('$(printf '%.40s' "$_latest")'), check your network or proxy" ;;
  esac

  if ! zn_ver_gt "$_latest" "$TOOL_VERSION"; then
    log "$TOOL_NAME v$TOOL_VERSION is up to date"
    return 0
  fi

  log "Updating $TOOL_NAME v$TOOL_VERSION -> v$_latest"
  zn_install_files "$_prefix"

  _new="$_prefix/bin/$TOOL_NAME"
  _now=$("$_new" -v 2>/dev/null)
  if [ "$_now" != "$TOOL_NAME v$_latest" ]; then
    die "Update finished but the installed copy reports '${_now:-nothing}', expected v$_latest"
  fi

  # Hand over: the rest of the update runs in the NEW version's code.
  exec "$_new" --post-update "$TOOL_VERSION"
}

# zn_post_update OLD_VERSION: runs in the new copy right after -U swapped it
# in. Tools can define tool_post_update OLD_VERSION for config migrations,
# service restarts, cleanup.
zn_post_update() {
  _old=$1
  [ -n "$_old" ] || die "--post-update needs the previous version"

  _self=$(readlink -f "$0" 2>/dev/null) || _self=$0
  _prefix=${_self%/bin/*}

  if command -v tool_post_update >/dev/null 2>&1; then
    tool_post_update "$_old" \
      || die "Post-update step failed, fix the problem and run: $TOOL_NAME --post-update $_old"
  fi

  is_root || zn_path_hint "$_prefix/bin"
  log "Updated to v$TOOL_VERSION"
}

# Options every tool shares. Each tool defines show_help and calls
# zn_common_opt "$@" before parsing its own arguments.

zn_help_common() {
  cat <<EOF
  -U            Update to the latest release
  -v, --version Show version
  -h, --help    Show this help
EOF
}

zn_common_opt() {
  case $1 in
    -h|--help)
      show_help
      exit 0
      ;;
    -v|--version)
      printf '%s v%s\n' "$TOOL_NAME" "$TOOL_VERSION"
      exit 0
      ;;
    -U)
      zn_self_update
      exit $?
      ;;
    --post-update)
      # Internal, not in help: run by the previous version after -U.
      zn_post_update "$2"
      exit $?
      ;;
  esac
}

# durank: disk usage under a directory, largest first.

show_help() {
  cat <<EOF
Usage: $TOOL_NAME [COUNT] [DIRECTORY]

Show disk usage of the entries in DIRECTORY, largest first.

Arguments:
  COUNT         Number of entries to show (default: 10, 0 = all)
  DIRECTORY     Directory to inspect (default: current directory)

Options:
$(zn_help_common)

Examples:
  $TOOL_NAME
  $TOOL_NAME 20
  $TOOL_NAME /var/log
  $TOOL_NAME 20 /var/log
  $TOOL_NAME 0 /
EOF
}

durank() {
  _count=$1
  _dir=$2

  [ "$_dir" != "/" ] && _dir=${_dir%/}
  [ -d "$_dir" ] || die "Not a directory: $_dir"
  _abs=$(cd "$_dir" 2>/dev/null && pwd -P) || die "Cannot access: $_dir"

  printf '\nDisk usage in: %s\n' "$_abs"
  printf '─────────────────────────────────────────\n'

  # Unmatched globs stay literal; du fails on them quietly.
  du -sk "$_dir"/* "$_dir"/.[!.]* "$_dir"/..?* 2>/dev/null \
    | sort -rn \
    | awk -v max="$_count" '
      function human(k) {
        if (k >= 1048576) return sprintf("%.1fG", k / 1048576)
        if (k >= 1024)    return sprintf("%.1fM", k / 1024)
        return sprintf("%dK", k)
      }
      max != 0 && n >= max { next }
      {
        path = $0
        sub(/^[0-9]+[ \t]+/, "", path)
        sub(/^\/\/+/, "/", path)
        size[++n] = human($1)
        name[n] = path
        if (length(size[n]) > w) w = length(size[n])
      }
      END {
        for (i = 1; i <= n; i++)
          printf "%" w "s  %s\n", size[i], name[i]
      }'

  printf '─────────────────────────────────────────\n'
  printf 'Total: %s\n' "$(du -sh "$_dir" 2>/dev/null | cut -f1)"
}

main() {
  zn_common_opt "$@"
  require_cmd_list du sort awk cut

  _count=10
  _dir=.

  case $1 in
    "") ;;
    -*) die "Unknown option: $1 (see $TOOL_NAME -h)" ;;
    *[!0-9]*) _dir=$1 ;;
    *)
      _count=$1
      [ -n "$2" ] && _dir=$2
      ;;
  esac

  durank "$_count" "$_dir"
}

main "$@"
