#!/bin/sh
# Installs twice from a local web server into a throwaway HOME, then uninstalls.
set -eu
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
port="${1:-8765}"
python3 -m http.server "$port" --bind 127.0.0.1 >/dev/null 2>&1 &
server=$!
trap 'kill $server; rm -rf "$work"' EXIT
export FIREWORKS_BASE="http://127.0.0.1:$port"
i=0; until curl -fs "$FIREWORKS_BASE/LICENSE" >/dev/null; do i=$((i+1)); [ $i -lt 50 ]; sleep 0.1; done
unset ZDOTDIR
# Terminal on macOS opens login shells, which for bash read .bash_profile and not .bashrc
flags=-ic; if [ "$(uname)" = Darwin ]; then flags=-lic; fi

for sh in zsh bash; do
  export HOME="$work/$sh" SHELL="/bin/$sh"
  mkdir -p "$HOME"
  rc="$HOME/.zshrc"
  if [ $sh = bash ]; then if [ "$(uname)" = Darwin ]; then rc="$HOME/.bash_profile"; else rc="$HOME/.bashrc"; fi; fi
  printf '# mine\nexport MINE=1\n' > "$rc"
  cp "$rc" "$work/original"
  curl -fsSL "$FIREWORKS_BASE/install.sh" | sh >/dev/null
  curl -fsSL "$FIREWORKS_BASE/install.sh" | sh >/dev/null
  [ "$(grep -c fireworks-path "$rc")" = 1 ]
  cmp fireworks.pl "$HOME/.fireworks/fireworks"
  found="$(PATH="$PATH" sh -c ". '$rc'; command -v fireworks")"
  [ "$found" = "$HOME/.fireworks/fireworks" ]
  if command -v $sh >/dev/null; then
    got="$($sh $flags 'command -v fireworks' 2>/dev/null || true)"
    [ "$got" = "$found" ] || { echo "FAIL $sh $flags found: $got"; exit 1; }
  fi
  "$found" --help | grep -q usage
  curl -fsSL "$FIREWORKS_BASE/uninstall.sh" | sh >/dev/null
  cmp "$rc" "$work/original"
  [ ! -e "$HOME/.fireworks" ]
  echo "ok   install and uninstall with $sh"
done
