#!/bin/sh
# Removes the `fireworks` command and the PATH line that the old installer added.
#   curl -fsSL https://raw.githubusercontent.com/pokjuk/fireworks/main/uninstall.sh | sh
set -eu
dir="$HOME/.fireworks"
rm -f "$dir/fireworks"
rmdir "$dir" 2>/dev/null || true   # only if nothing else is in it

for rc in "${ZDOTDIR:-$HOME}/.zshrc" "$HOME/.bash_profile" "$HOME/.bashrc" "$HOME/.profile"; do
  if grep -qs '# fireworks-path$' "$rc"; then
    tmp="$(mktemp)"
    grep -v '# fireworks-path$' "$rc" > "$tmp" || true
    cat "$tmp" > "$rc"               # keeps the file's permissions and links
    rm -f "$tmp"
  fi
done
echo "fireworks removed."
