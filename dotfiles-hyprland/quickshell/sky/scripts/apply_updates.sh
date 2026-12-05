#!/usr/bin/env bash
# Runs the system updaters in order: cachy-update, then brew update + upgrade.
# Launched in its own terminal by UpdateService.applyAll().

brew_bin="$(command -v brew || true)"
[ -z "$brew_bin" ] && [ -x /home/linuxbrew/.linuxbrew/bin/brew ] && brew_bin=/home/linuxbrew/.linuxbrew/bin/brew

cachy-update

# llama.cpp: update to the latest ROCm build (no compile, always latest b####).
# Managed install at ~/.local/share/llama-cpp, symlinked from ~/.local/bin/llama.
# Idempotent: prints "up to date" when the installed build is already the newest.
"$HOME/.local/bin/llama-update" || echo "llama-update failed; keeping current build"

if [ -n "$brew_bin" ]; then
    "$brew_bin" update && "$brew_bin" upgrade
fi

echo
read -rp "Press Enter to close..."
