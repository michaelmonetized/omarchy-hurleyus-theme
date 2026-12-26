#!/usr/bin/env bash
# Local CI verification suite for omarchy-hurleyus-theme (michaelmonetized/omarchy-hurleyus-theme).
# Headless, OOM-safe (5 GB RAM / zram), fail-closed (zero GitHub Actions,
# zero external network calls, zero visual mutations, zero TTY hangs).
#
# Recommended invocation:
#   FLEET_CI_STRICT=1 ~/Projects/fleet-ci/run-ci.sh --no-pull <repo-dir>
set -euo pipefail

unset CDPATH GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR \
  GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX \
  DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS \
  HYPRLAND_INSTANCE_SIGNATURE SWAYSOCK \
  GITLEAKS_CONFIG GITLEAKS_CONFIG_TOML

usage() {
  cat <<'USAGE'
Usage: scripts/ci-local.sh [options]

Run omarchy-hurleyus-theme's headless, OOM-safe, fail-closed local CI suite:
  1. Zero symlinks & executable-bit verification
  2. Shell syntax checks (bash -n)
  3. Lua syntax checks (luac -p)
  4. Theme config schema (colors.toml 26 keys, vscode.json, required files, README links,
     no legacy static terminal configs, and standing-rules checks)
  5. Unconditionally required fail-closed gitleaks secret scan

Options:
  --strict        Enforce strict mode (default behavior; kept for fleet uniformity)
  -h, --help      Show this help and exit

Environment overrides:
  FLEET_CI_REPO_DIR   Override target repository root (non-symlink)
  FLEET_CI_STRICT=1   Equivalent to --strict
USAGE
}

die() {
  printf 'ERROR [ci-local]: %s\n' "$*" >&2
  exit 1
}

die_usage() {
  printf 'ERROR [ci-local]: %s\n' "$*" >&2
  exit 2
}

bootstrap_path() {
  local new_path="" entry
  local -a preferred=(
    "$HOME/.local/bin"
    "$HOME/.vite-plus/bin"
    "$HOME/.bun/bin"
    "$HOME/.cargo/bin"
    "$HOME/.local/share/pnpm"
    "$HOME/.local/share/mise/shims"
  )
  for entry in "${preferred[@]}"; do
    if [[ -d "$entry" ]]; then
      case ":${new_path}:" in
        *":$entry:"*) ;;
        *) new_path="${new_path:+$new_path:}$entry" ;;
      esac
    fi
  done
  local -a old_entries=()
  IFS=':' read -r -a old_entries <<< "${PATH:-}"
  for entry in "${old_entries[@]}"; do
    [[ -n "$entry" ]] || continue
    case ":${new_path}:" in
      *":$entry:"*) ;;
      *) new_path="${new_path:+$new_path:}$entry" ;;
    esac
  done
  export PATH="$new_path"
}

STRICT=0
if [[ "${FLEET_CI_STRICT:-0}" == "1" ]]; then
  STRICT=1
fi

while (( $# > 0 )); do
  case "$1" in
    --strict) STRICT=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die_usage "Unknown option: $1 (use --help for usage)" ;;
  esac
done

bootstrap_path

SCRIPT_SOURCE="${BASH_SOURCE[0]}"
[[ -f "$SCRIPT_SOURCE" && ! -L "$SCRIPT_SOURCE" ]] || die "Refusing missing or symlinked script path: $SCRIPT_SOURCE"
SCRIPT_DIR="$(cd -- "$(dirname -- "$SCRIPT_SOURCE")" && pwd -P)"

if [[ -n "${FLEET_CI_REPO_DIR:-}" ]]; then
  RAW_REPO_DIR="$FLEET_CI_REPO_DIR"
  while [[ "$RAW_REPO_DIR" != "/" && "$RAW_REPO_DIR" == */ ]]; do
    RAW_REPO_DIR="${RAW_REPO_DIR%/}"
  done
  [[ -n "$RAW_REPO_DIR" && ! -L "$RAW_REPO_DIR" && -d "$RAW_REPO_DIR" ]] \
    || die "FLEET_CI_REPO_DIR must be an existing non-symlink directory: $FLEET_CI_REPO_DIR"
  REPO_DIR="$(realpath -e -- "$RAW_REPO_DIR")"
else
  REPO_DIR="$(realpath -e -- "$SCRIPT_DIR/..")"
fi

cd -- "$REPO_DIR"

for tool in bash python3 luac git gitleaks; do
  command -v "$tool" >/dev/null 2>&1 || die "Required tool not found on PATH: $tool"
done

[[ -n "${HOME:-}" && -d "$HOME" ]] || die "HOME must be an existing directory"
REAL_HOME="$(realpath -e -- "$HOME")"

BASE_TMP=""
if [[ -n "${TMPDIR:-}" && -d "$TMPDIR" && ! -L "$TMPDIR" && -w "$TMPDIR" ]]; then
  canon_tmp="$(realpath -e -- "$TMPDIR")"
  fs_type="$(stat -f -c '%T' -- "$canon_tmp" 2>/dev/null || echo unknown)"
  if [[ "$canon_tmp" == "$REAL_HOME/"* && "$fs_type" != "tmpfs" ]]; then
    BASE_TMP="$canon_tmp"
  fi
fi
if [[ -z "$BASE_TMP" ]]; then
  [[ ! -L "$REAL_HOME/.cache" ]] || die "Refusing symlink cache directory: $REAL_HOME/.cache"
  mkdir -p -- "$REAL_HOME/.cache"
  [[ -d "$REAL_HOME/.cache" && ! -L "$REAL_HOME/.cache" && -w "$REAL_HOME/.cache" ]] \
    || die "Cache directory is not a writable non-symlink directory: $REAL_HOME/.cache"
  BASE_TMP="$REAL_HOME/.cache"
fi

CI_WORK=""
CLEANUP_DONE=0
cleanup() {
  local rc=$?
  if (( CLEANUP_DONE == 1 )); then
    return "$rc"
  fi
  CLEANUP_DONE=1
  set +e
  if [[ -n "${CI_WORK:-}" && -d "$CI_WORK" ]]; then
    rm -rf -- "$CI_WORK"
  fi
  return "$rc"
}
on_signal() {
  local sig_rc="$1"
  trap - INT TERM HUP
  cleanup
  exit "$sig_rc"
}
trap cleanup EXIT
trap 'on_signal 130' INT
trap 'on_signal 143' TERM
trap 'on_signal 129' HUP

old_umask="$(umask)"
umask 077
CI_WORK="$(mktemp -d "$BASE_TMP/omarchy-hurleyus-theme-ci.XXXXXX")"
mkdir -p -m 700 -- "$CI_WORK/tmp" "$CI_WORK/pycache" "$CI_WORK/wt-scan"
EMPTY_IGNORE="$CI_WORK/empty.gitleaksignore"
: > "$EMPTY_IGNORE"
umask "$old_umask"

export TMPDIR="$CI_WORK/tmp"
export TMP="$CI_WORK/tmp"
export TEMP="$CI_WORK/tmp"
export PYTHONDONTWRITEBYTECODE=1
export PYTHONPYCACHEPREFIX="$CI_WORK/pycache"

stages_run=0
run_stage() {
  local label="$1"
  shift
  local start_s="$SECONDS"
  printf '\n=== [ci-local] %s ===\n' "$label"
  "$@"
  local elapsed=$((SECONDS - start_s))
  stages_run=$((stages_run + 1))
  printf -- '--- [ci-local] %s OK (%ds) ---\n' "$label" "$elapsed"
}

printf '[ci-local] repo=%s python3=%s strict=%d tmpdir=%s\n' \
  "$REPO_DIR" "$(python3 --version)" "$STRICT" "$TMPDIR"

# Stage 1: Zero symlinks & executable-bit checks
check_symlinks_and_exec() {
  local links
  links="$(find . -path './.git' -prune -o -type l -print)"
  if [[ -n "$links" ]]; then
    printf 'Symlinks are forbidden in Omarchy theme repositories:\n%s\n' "$links" >&2
    return 1
  fi
  local f
  for f in scripts/ci-local.sh branding/install-uboot-logo.sh; do
    [[ -f "$f" && ! -L "$f" ]] || die "Missing required script: $f"
    [[ -x "$f" ]] || die "Script must be executable: $f"
  done
  printf 'Zero symlinks; required scripts are executable.\n'
}
run_stage "zero symlinks & executable bits" check_symlinks_and_exec

# Stage 2: Shell syntax checks
check_bash_syntax() {
  local -a sh_files=()
  mapfile -d '' sh_files < <(find . -path './.git' -prune -o -type f -name '*.sh' -print0 | sort -z)
  (( ${#sh_files[@]} > 0 )) || die "No .sh scripts found in $REPO_DIR"
  local f
  for f in "${sh_files[@]}"; do
    printf 'bash -n -- %s\n' "$f"
    bash -n -- "$f"
  done
}
run_stage "bash -n" check_bash_syntax

# Stage 3: Lua syntax checks
check_lua_syntax() {
  local -a lua_files=()
  mapfile -d '' lua_files < <(find . -path './.git' -prune -o -type f -name '*.lua' -print0 | sort -z)
  (( ${#lua_files[@]} > 0 )) || die "No .lua files found in $REPO_DIR"
  local f
  for f in "${lua_files[@]}"; do
    printf 'luac -p -- %s\n' "$f"
    luac -p -- "$f"
  done
}
run_stage "luac -p syntax check" check_lua_syntax

# Stage 4: Theme schema, required files, README image links, and standing-rules checks
check_theme_schema_and_rules() {
  python3 -B - <<'PY'
import json
import os
import re
import subprocess
import sys
import tomllib
from pathlib import Path

repo_root = Path.cwd().resolve()

# 1. Required files must exist and be non-empty regular non-symlink files
required_files = [
    "colors.toml",
    "hyprland.lua",
    "neovim.lua",
    "vscode.json",
    "icons.theme",
    "preview.png",
    "README.md",
    "LICENSE",
]
for rel in required_files:
    p = Path(rel)
    if not p.is_file() or p.is_symlink() or p.stat().st_size == 0:
        raise SystemExit(f"Missing, symlinked, or empty required theme file: {rel}")

# 2. Reject legacy static terminal palette configs that break Omarchy 4.x templates
legacy_forbidden = ["alacritty.toml", "foot.ini", "ghostty.conf", "kitty.conf"]
for rel in legacy_forbidden:
    if Path(rel).exists() or Path(rel).is_symlink():
        raise SystemExit(f"Legacy static terminal config is forbidden in Omarchy 4.x themes: {rel}")

# 3. Validate colors.toml (26 required Omarchy 4.x keys + hex format + mode)
colors = tomllib.loads(Path("colors.toml").read_text(encoding="utf-8"))
required_color_keys = [
    "accent",
    "selection",
    "muted",
    "background",
    "dark_background",
    "darker_background",
    "lighter_background",
    "foreground",
    "dark_foreground",
    "light_foreground",
    "bright_foreground",
    "red",
    "yellow",
    "orange",
    "green",
    "cyan",
    "blue",
    "magenta",
    "brown",
    "bright_red",
    "bright_yellow",
    "bright_green",
    "bright_cyan",
    "bright_blue",
    "bright_magenta",
]
mode = colors.get("mode")
if mode not in {"dark", "light"}:
    raise SystemExit(f"colors.toml mode must be 'dark' or 'light' (got {mode!r})")
hex_re = re.compile(r"^#[0-9a-fA-F]{6}$")
missing_keys = [k for k in required_color_keys if k not in colors]
if missing_keys:
    raise SystemExit(f"colors.toml missing required keys: {', '.join(missing_keys)}")
for k in required_color_keys:
    val = colors[k]
    if not isinstance(val, str) or not hex_re.fullmatch(val):
        raise SystemExit(f"colors.toml key {k!r} must be #rrggbb hex (got {val!r})")

# 4. Validate vscode.json
vscode = json.loads(Path("vscode.json").read_text(encoding="utf-8"))
if not isinstance(vscode, dict):
    raise SystemExit("vscode.json must be a JSON object")
for k in ("name", "extension"):
    v = vscode.get(k)
    if not isinstance(v, str) or not v.strip():
        raise SystemExit(f"vscode.json missing non-empty string {k!r}")

# 5. Validate icons.theme
icons = Path("icons.theme").read_text(encoding="utf-8").strip()
if not icons or "\n" in icons:
    raise SystemExit(f"icons.theme must be a single non-empty line (got {icons!r})")

# 6. Validate backgrounds/ has at least one non-empty image
bg_dir = Path("backgrounds")
if not bg_dir.is_dir() or bg_dir.is_symlink():
    raise SystemExit("backgrounds/ directory missing or symlink")
bg_images = [
    p for p in sorted(bg_dir.iterdir())
    if p.is_file() and not p.is_symlink() and p.suffix.lower() in {".jpg", ".jpeg", ".png", ".webp"} and p.stat().st_size > 0
]
if not bg_images:
    raise SystemExit("backgrounds/ must contain at least one non-empty image")

# 7. Validate all local Markdown image links in README.md resolve inside repo
readme_text = Path("README.md").read_text(encoding="utf-8")
for match in re.finditer(r"!\[[^\]]*\]\(([^)]+)\)", readme_text):
    target = match.group(1).strip()
    if target.startswith(("http://", "https://")):
        continue
    resolved = (repo_root / target).resolve()
    if not str(resolved).startswith(str(repo_root) + os.sep) or not resolved.is_file() or (repo_root / target).is_symlink():
        raise SystemExit(f"Broken or unsafe README.md image link: {target}")

# 8. Binary-safe standing-rules scan across tracked + non-ignored untracked text files
aur_re = re.compile(r"\b(?:" + "ya" + "y|" + "pa" + "ru|" + "PKG" + "BUILD)\b|" + "aur\\.archlinux" + "\\.org", re.IGNORECASE)
priv_ip_re = re.compile(r"\b(?:100\.(?:6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.\d{1,3}\.\d{1,3}|192\.168\.\d{1,3}\.\d{1,3})\b")
home_path_re = re.compile(r"(?:/home/[a-z][a-z0-9_-]*|/Users/[a-z][a-z0-9_-]*)", re.IGNORECASE)
fleet_tokens = ["intel" + "pro", "hpelite" + "client", "m1pro" + "16", "m1pro" + "13", "hustle" + "launch"]

files = []
if Path(".git").exists():
    raw = subprocess.check_output(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"])
    files = [os.fsdecode(x) for x in raw.split(b"\0") if x]
else:
    for root, dirs, names in os.walk("."):
        dirs[:] = [d for d in sorted(dirs) if d not in {".git", "__pycache__"}]
        for n in sorted(names):
            files.append(os.path.relpath(os.path.join(root, n), "."))

errors = []
for rel in sorted(set(files)):
    p = Path(rel)
    if not p.is_file() or p.is_symlink():
        continue
    with p.open("rb") as fh:
        head = fh.read(4096)
        if b"\x00" in head:
            continue
        raw = head + fh.read()
    text = raw.decode("utf-8", errors="ignore")
    low = text.lower()
    if aur_re.search(text):
        errors.append(f"{rel}: forbidden AUR reference")
    if priv_ip_re.search(text):
        errors.append(f"{rel}: forbidden private/Tailscale IP")
    if home_path_re.search(text):
        errors.append(f"{rel}: forbidden workstation home path")
    for tok in fleet_tokens:
        if tok in low:
            errors.append(f"{rel}: forbidden private fleet identifier")

if errors:
    for e in errors:
        print(f"RULE VIOLATION: {e}", file=sys.stderr)
    raise SystemExit(1)

print(f"Theme validation OK: colors.toml (26 keys, mode={mode}), vscode.json, {len(bg_images)} backgrounds, README links, standing rules.")
PY
}
run_stage "theme schema, links & standing-rules checks" check_theme_schema_and_rules

# Stage 5: Unconditionally required fail-closed gitleaks scan
check_no_gitleaks_overrides() {
  local overrides
  overrides="$(find . -path './.git' -prune -o \( -name '.gitleaks.toml' -o -name '.gitleaksignore' \) -print)"
  if [[ -n "$overrides" ]]; then
    printf 'Unexpected gitleaks override file in repository:\n%s\n' "$overrides" >&2
    return 1
  fi
  printf 'No gitleaks override files found.\n'
}
run_stage "gitleaks override check" check_no_gitleaks_overrides

copy_for_scan() {
  local rel="$1"
  [[ -n "$rel" ]] || return 1
  if [[ "$rel" == /* || "$rel" == ".." || "$rel" == "../"* || "$rel" == *"/../"* || "$rel" == *"/.." ]]; then
    die "Refusing unsafe relative path during secret scan: $rel"
  fi
  [[ -f "$rel" && ! -L "$rel" ]] || return 1
  local canon
  canon="$(realpath -e -- "$rel")"
  [[ "$canon" == "$REPO_DIR/"* ]] || die "Refusing file resolving outside repo during secret scan: $rel -> $canon"
  local parent
  parent="$(dirname -- "$rel")"
  mkdir -p -- "$CI_WORK/wt-scan/$parent"
  cp -P -- "./$rel" "$CI_WORK/wt-scan/$rel"
  return 0
}

run_gitleaks_scan() {
  local in_git=0 git_top canon_top
  git_top="$(git rev-parse --show-toplevel 2>/dev/null || true)"
  if [[ -n "$git_top" && -d "$git_top" ]]; then
    canon_top="$(realpath -e -- "$git_top")"
    if [[ "$canon_top" == "$REPO_DIR" ]]; then
      in_git=1
    fi
  fi

  local wt_list="$CI_WORK/wt-files.nul"
  : > "$wt_list"

  if (( in_git == 1 )); then
    if git rev-parse --verify HEAD >/dev/null 2>&1; then
      printf 'Scanning git history with gitleaks...\n'
      env -u GITLEAKS_CONFIG -u GITLEAKS_CONFIG_TOML TMPDIR="$CI_WORK/tmp" \
        gitleaks git --no-banner --redact \
        --ignore-gitleaks-allow --gitleaks-ignore-path "$EMPTY_IGNORE"
    fi

    local staged_rc=0
    git diff --cached --quiet -- || staged_rc=$?
    if (( staged_rc == 1 )); then
      printf 'Scanning staged changes with gitleaks...\n'
      env -u GITLEAKS_CONFIG -u GITLEAKS_CONFIG_TOML TMPDIR="$CI_WORK/tmp" \
        gitleaks git --staged --no-banner --redact \
        --ignore-gitleaks-allow --gitleaks-ignore-path "$EMPTY_IGNORE"
    elif (( staged_rc > 1 )); then
      die "git diff --cached --quiet failed with exit code $staged_rc"
    fi

    git diff -z --name-only --diff-filter=ACMRT >> "$wt_list"
    git ls-files -z --others --exclude-standard >> "$wt_list"
  else
    find . -path './.git' -prune -o -type f -print0 > "$wt_list"
  fi

  local -A seen=()
  local copied=0 rel
  while IFS= read -r -d '' rel; do
    rel="${rel#./}"
    [[ -n "$rel" && -z "${seen[$rel]:-}" ]] || continue
    seen["$rel"]=1
    if copy_for_scan "$rel"; then
      copied=$((copied + 1))
    fi
  done < "$wt_list"

  if (( in_git == 0 && copied == 0 )); then
    die "No files found to scan in non-git directory $REPO_DIR"
  fi
  if (( copied > 0 )); then
    printf 'Scanning %d working-tree file(s) with gitleaks dir...\n' "$copied"
    env -u GITLEAKS_CONFIG -u GITLEAKS_CONFIG_TOML TMPDIR="$CI_WORK/tmp" \
      gitleaks dir --max-archive-depth 2 --no-banner --redact \
      --ignore-gitleaks-allow --gitleaks-ignore-path "$EMPTY_IGNORE" \
      -- "$CI_WORK/wt-scan"
  fi
}
run_stage "gitleaks secret scan" run_gitleaks_scan

printf '\n[ci-local] ALL STAGES PASSED (%d stages)\n' "$stages_run"
