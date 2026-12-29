#!/bin/sh
# Installs the `fireworks` command for the current user (no sudo needed). macOS / Linux.
#   curl -fsSL https://raw.githubusercontent.com/pokjuk/fireworks/main/install.sh | sh
set -eu
base="${FIREWORKS_BASE:-https://raw.githubusercontent.com/pokjuk/fireworks/main}"
dir="$HOME/.fireworks"

command -v perl >/dev/null 2>&1 || { echo "fireworks needs perl, which was not found." >&2; exit 1; }
mkdir -p "$dir"
curl -fsSL "$base/fireworks.pl" -o "$dir/fireworks.tmp"
mv "$dir/fireworks.tmp" "$dir/fireworks"
chmod +x "$dir/fireworks"

# Add the folder to PATH in the startup file of the user's shell
case "${SHELL:-}" in
  */zsh)  rc="${ZDOTDIR:-$HOME}/.zshrc" ;;
  */bash) if [ "$(uname)" = Darwin ]; then rc="$HOME/.bash_profile"; else rc="$HOME/.bashrc"; fi ;;
  *)      rc="$HOME/.profile" ;;
esac
if ! grep -qs '# fireworks-path$' "$rc"; then
  # start on a new line even if the file does not end with one
  if [ -s "$rc" ] && [ -n "$(tail -c 1 "$rc")" ]; then echo >> "$rc"; fi
  echo 'export PATH="$PATH:$HOME/.fireworks" # fireworks-path' >> "$rc"
fi

echo "Installed to $dir."
echo "Open a new terminal and type: fireworks"
echo "Or run it right now:          ~/.fireworks/fireworks"
