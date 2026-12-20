#!/usr/bin/env bash
# Per-machine setup for the chrome-devtools CLI and its Claude Code skill.
# (The MCP server + all skills already come from the project plugin in
#  .claude/settings.json; this adds the terminal CLI and the user-level skill.)
set -euo pipefail
npm i chrome-devtools-mcp@latest -g
mkdir -p ~/.claude/skills
rm -rf ~/.claude/skills/chrome-devtools-cli
cp -R "$(npm root -g)/chrome-devtools-mcp/skills/chrome-devtools-cli" ~/.claude/skills/
echo "chrome-devtools $(chrome-devtools --version) installed; skill copied to ~/.claude/skills/chrome-devtools-cli"
