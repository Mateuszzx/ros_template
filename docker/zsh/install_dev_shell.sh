#!/usr/bin/env bash
# Idempotent Oh My Zsh + autosuggestions + syntax-highlighting setup for
# container users. Run as the non-root image user during Dockerfile build.
#
# Prerequisites (apt, installed by the image Dockerfile):
#   zsh git curl fzf ca-certificates btop
#
# Usage:
#   install_dev_shell.sh
#   install_dev_shell.sh /path/to/zshrc.snippet   # optional override
set -euo pipefail

SNIPPET="${1:-}"
if [ -z "$SNIPPET" ]; then
  SNIPPET="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/zshrc.snippet"
fi
if [ ! -f "$SNIPPET" ]; then
  echo "install_dev_shell: missing snippet: $SNIPPET" >&2
  exit 1
fi

for cmd in zsh git curl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "install_dev_shell: required command not found: $cmd" >&2
    exit 1
  fi
done

export ZSH="${ZSH:-$HOME/.oh-my-zsh}"
MARKER_BEGIN='# >>> ros_ws_tools docker zsh (managed) >>>'
MARKER_END='# <<< ros_ws_tools docker zsh (managed) <<<'

if [ ! -d "$ZSH" ]; then
  echo "install_dev_shell: installing Oh My Zsh → $ZSH"
  RUNZSH=no CHSH=no KEEP_ZSHRC=yes \
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
else
  echo "install_dev_shell: Oh My Zsh already present ($ZSH)"
fi

CUSTOM_PLUGINS="${ZSH}/custom/plugins"
mkdir -p "$CUSTOM_PLUGINS"

clone_plugin() {
  local name="$1"
  local url="$2"
  local dest="${CUSTOM_PLUGINS}/${name}"
  if [ -d "$dest/.git" ]; then
    echo "install_dev_shell: plugin ${name} already cloned"
    return 0
  fi
  echo "install_dev_shell: cloning ${name}"
  git clone --depth=1 "$url" "$dest"
}

clone_plugin zsh-autosuggestions \
  https://github.com/zsh-users/zsh-autosuggestions.git
clone_plugin zsh-syntax-highlighting \
  https://github.com/zsh-users/zsh-syntax-highlighting.git

# Vendored fzf key-bindings + host-style prompt (Debian often omits doc examples).
_ZSH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
_FZF_SRC="${_ZSH_DIR}/fzf"
_FZF_DST="${ZSH}/custom/fzf"
mkdir -p "${_FZF_DST}" "${ZSH}/custom"
if [ -f "${_FZF_SRC}/key-bindings.zsh" ]; then
  cp -f "${_FZF_SRC}/key-bindings.zsh" "${_FZF_DST}/key-bindings.zsh"
  cp -f "${_FZF_SRC}/completion.zsh" "${_FZF_DST}/completion.zsh"
  echo "install_dev_shell: installed fzf shell scripts → ${_FZF_DST}"
else
  echo "install_dev_shell: warning: missing ${_FZF_SRC}/key-bindings.zsh" >&2
fi
if [ -f "${_ZSH_DIR}/prompt.zsh" ]; then
  cp -f "${_ZSH_DIR}/prompt.zsh" "${ZSH}/custom/prompt.zsh"
  echo "install_dev_shell: installed prompt → ${ZSH}/custom/prompt.zsh"
fi

ZSHRC="${HOME}/.zshrc"
touch "$ZSHRC"

before="$(mktemp)"
after="$(mktemp)"
trap 'rm -f "$before" "$after"' EXIT

if grep -qF "$MARKER_BEGIN" "$ZSHRC" 2>/dev/null; then
  echo "install_dev_shell: refreshing managed block in $ZSHRC"
  awk -v begin="$MARKER_BEGIN" -v end="$MARKER_END" \
    -v before_out="$before" -v after_out="$after" '
    $0 == begin { skip=1; next }
    $0 == end { skip=0; in_after=1; next }
    skip { next }
    in_after { print > after_out; next }
    { print > before_out }
  ' "$ZSHRC"
else
  # Drop the OMZ default template; workspace Dockerfiles append hooks after.
  echo "install_dev_shell: writing managed $ZSHRC from snippet"
  : >"$before"
  : >"$after"
fi

{
  if [ -s "$before" ]; then cat "$before"; echo; fi
  cat "$SNIPPET"
  if [ -s "$after" ]; then echo; cat "$after"; fi
} >"$ZSHRC"

echo "install_dev_shell: done (append your workspace shell.zsh hook after the managed block)"
