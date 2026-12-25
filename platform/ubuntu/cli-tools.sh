#!/usr/bin/env bash
# platform/ubuntu/cli-tools.sh
# just, go, helm, crane and gh from their official release tarballs, into the
# user's home
#
# Usage:
#   bash cli-tools.sh install   just|go|helm|crane|gh
#   bash cli-tools.sh uninstall just|go|helm|crane|gh
#
# Notes:
#   - Ubuntu's own packages lag upstream (just, golang-go, gh) or do not exist
#     (helm, crane), and all five projects publish static Linux builds, so
#     there is one install path: unpack the latest release into
#     ~/.local/<tool> and symlink its commands into ~/.local/bin (already on
#     PATH via .bashrc). No sudo, no APT packages.
#   - go finds its GOROOT relative to the real binary, so the symlink works.
#     A C compiler is only needed for cgo; `./bootstrap.sh rust` or `pyenv`
#     brings build-essential.
#   - Uninstall removes a tool only when dotx installed it (utils/marker.sh).
#     ~/go (GOPATH: module cache, `go install` binaries), ~/.config/gh (login),
#     Helm's repositories and registry credentials are never touched.

set -eu

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../utils/marker.sh"

BIN_DIR="$HOME/.local/bin"

# Latest release tag, taken from the redirect of /releases/latest (no API
# rate limit involved)
github_latest_tag() {
  curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest" \
    | sed 's#.*/tag/##'
}

# Commands a tool provides, as paths inside its prefix
tool_commands() {
  case "$1" in
    go) echo "bin/go bin/gofmt" ;;
    gh) echo "bin/gh" ;;
    *)  echo "$1" ;;
  esac
}

tool_version() {
  case "$1" in
    just)  "$2" --version ;;
    go)    "$2" version ;;
    helm)  "$2" version --short ;;
    crane) "$2" version ;;
    gh)    "$2" --version | sed -n 1p ;;
  esac
}

# Sets URL (latest release for this architecture) and STRIP (leading
# directories to drop from the tarball)
resolve_release() {
  local tool="$1" machine goarch tag
  machine=$(uname -m)
  case "$machine" in
    x86_64)        machine=x86_64;  goarch=amd64 ;;
    aarch64|arm64) machine=aarch64; goarch=arm64 ;;
    *) echo "  ✗ Unsupported architecture for $tool: $machine"; return 1 ;;
  esac

  STRIP=0
  case "$tool" in
    just)
      tag=$(github_latest_tag casey/just)
      URL="https://github.com/casey/just/releases/download/$tag/just-$tag-$machine-unknown-linux-musl.tar.gz"
      ;;
    go)
      # First line is the version (go1.x.y), the second a timestamp
      tag=$(curl -fsSL 'https://go.dev/VERSION?m=text' | sed -n 1p)
      URL="https://go.dev/dl/$tag.linux-$goarch.tar.gz"
      STRIP=1
      ;;
    helm)
      tag=$(github_latest_tag helm/helm)
      URL="https://get.helm.sh/helm-$tag-linux-$goarch.tar.gz"
      STRIP=1
      ;;
    crane)
      # Assets are named x86_64 / arm64; the tarball also holds gcrane and krane
      [ "$machine" = "aarch64" ] && machine=arm64
      tag=$(github_latest_tag google/go-containerregistry)
      URL="https://github.com/google/go-containerregistry/releases/download/$tag/go-containerregistry_Linux_$machine.tar.gz"
      ;;
    gh)
      tag=$(github_latest_tag cli/cli)
      URL="https://github.com/cli/cli/releases/download/$tag/gh_${tag#v}_linux_$goarch.tar.gz"
      STRIP=1
      ;;
  esac
}

install_tool() {
  local tool="$1" prefix="$HOME/.local/$1" existing tmp command

  echo "=== $tool ==="

  existing=$(command -v "$tool" || true)
  # ~/.local/bin may not be on PATH yet in the shell that runs dotx
  if [ -z "$existing" ] && [ -x "$BIN_DIR/$tool" ]; then
    existing="$BIN_DIR/$tool"
  fi
  if [ -n "$existing" ]; then
    echo "✓ $tool already installed: $(tool_version "$tool" "$existing" 2>&1)"
    return 0
  fi
  if [ -e "$prefix" ] && ! is_marked_installed "$tool"; then
    echo "  ✗ $prefix exists but was not created by dotx; move it away first"
    return 1
  fi

  if [ "${DRY_RUN:-false}" = "true" ]; then
    echo "[DRY-RUN] Would download the latest $tool release tarball"
    echo "[DRY-RUN] Would extract it to $prefix and symlink its commands into $BIN_DIR"
    return 0
  fi

  resolve_release "$tool"
  tmp=$(mktemp -d)
  echo "Downloading $URL..."
  curl -fSL --progress-bar -o "$tmp/release.tar.gz" "$URL"
  mkdir "$tmp/release"
  tar xzf "$tmp/release.tar.gz" -C "$tmp/release" --strip-components="$STRIP"

  mkdir -p "$BIN_DIR"
  rm -rf "$prefix"
  mv "$tmp/release" "$prefix"
  rm -rf "$tmp"
  mark_installed "$tool"
  for command in $(tool_commands "$tool"); do
    ln -sfn "$prefix/$command" "$BIN_DIR/$(basename "$command")"
  done
  echo "✓ $tool installed: $(tool_version "$tool" "$BIN_DIR/$tool" 2>&1)"
}

uninstall_tool() {
  local tool="$1" prefix="$HOME/.local/$1" command link

  echo "=== $tool Uninstall ==="

  if ! is_marked_installed "$tool"; then
    if command -v "$tool" >/dev/null 2>&1; then
      echo "✓ $tool kept (was not installed by dotx)"
    else
      echo "✓ $tool not installed"
    fi
    return 0
  fi

  for command in $(tool_commands "$tool"); do
    link="$BIN_DIR/$(basename "$command")"
    if [ -L "$link" ] && [ "$(readlink "$link")" = "$prefix/$command" ]; then
      if [ "${DRY_RUN:-false}" = "true" ]; then
        echo "  [DRY-RUN] Would remove symlink $link"
      else
        rm -f "$link"
        echo "  Removed symlink $link"
      fi
    fi
  done
  if [ "${DRY_RUN:-false}" = "true" ]; then
    echo "  [DRY-RUN] Would remove $prefix"
  else
    rm -rf "$prefix"
    unmark_installed "$tool"
    echo "  Removed $prefix"
  fi

  if [ "$tool" = "go" ] && [ -d "$HOME/go" ]; then
    echo "  Note: ~/go (module cache, installed binaries) is kept"
  fi
  if [ "$tool" = "gh" ] && [ -d "$HOME/.config/gh" ]; then
    echo "  Note: ~/.config/gh (login, config) is kept"
  fi
}

# Execute based on mode
MODE="${1:-install}"
TOOL="${2:-}"

case "$TOOL" in
  just|go|helm|crane|gh) ;;
  *)
    echo "Unknown tool: $TOOL"
    exit 1
    ;;
esac

case "$MODE" in
  install)
    install_tool "$TOOL"
    ;;
  uninstall)
    uninstall_tool "$TOOL"
    ;;
  *)
    echo "Unknown mode: $MODE"
    exit 1
    ;;
esac
