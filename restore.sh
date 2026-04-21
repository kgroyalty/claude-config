#!/usr/bin/env bash
# restore.sh — clone and symlink claude-config on any new Mac
# Usage: bash restore.sh

set -e

REPO="https://github.com/kgroyalty/claude-config.git"
TARGET="$HOME/claude-config-backup"

echo "Cloning claude-config..."
git clone "$REPO" "$TARGET"

echo "Symlinking into ~/.claude/..."
mkdir -p "$HOME/.claude"

ln -sf "$TARGET/hooks"       "$HOME/.claude/hooks"
ln -sf "$TARGET/commands"    "$HOME/.claude/commands"
ln -sf "$TARGET/skills"      "$HOME/.claude/skills"
ln -sf "$TARGET/settings.json" "$HOME/.claude/settings.json"

echo "Done. Restart Claude Code to activate."
