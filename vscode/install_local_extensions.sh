#!/usr/bin/env bash
# Packs each extension folder in here as a .vsix (a zip) and installs it.
# Re-run after editing one, then reload the VS Code window.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
code="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

for manifest in "$here"/*/package.json; do
  src="$(dirname "$manifest")"
  name="$(basename "$src")"
  mkdir -p "$tmp/$name/extension"
  cp "$manifest" "$src/extension.js" "$tmp/$name/extension/"
  (cd "$tmp/$name" && zip -qr "$name.vsix" extension)
  "$code" --install-extension "$tmp/$name/$name.vsix" --force
done
