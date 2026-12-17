#!/usr/bin/env bash
# Packs this folder as a .vsix (a zip) and installs it in VS Code.
# Re-run after editing extension.js, then reload the VS Code window.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
code="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/extension"
cp "$here/package.json" "$here/extension.js" "$tmp/extension/"
(cd "$tmp" && zip -qr copy-toast.vsix extension)
"$code" --install-extension "$tmp/copy-toast.vsix" --force
