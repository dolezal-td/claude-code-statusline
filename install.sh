#!/usr/bin/env bash
# Instalátor status line pro Claude Code.
# Stáhne skript do ~/.claude/scripts/ a zaregistruje ho v settings.json.
# Spuštění:  curl -fsSL https://raw.githubusercontent.com/dolezal-td/claude-code-statusline/main/install.sh | bash
set -euo pipefail

REPO_RAW="https://raw.githubusercontent.com/dolezal-td/claude-code-statusline/main"
CLAUDE_DIR="$HOME/.claude"
SCRIPTS_DIR="$CLAUDE_DIR/scripts"
SCRIPT_PATH="$SCRIPTS_DIR/context-bar.sh"
SETTINGS="$CLAUDE_DIR/settings.json"

echo "==> Status line pro Claude Code"

# 0) Kontrola závislostí
for dep in curl jq; do
    if ! command -v "$dep" >/dev/null 2>&1; then
        echo "CHYBA: chybí '$dep'. Nainstaluj ho a spusť znovu."
        echo "       macOS: brew install $dep"
        exit 1
    fi
done

# 1) Stažení skriptu
mkdir -p "$SCRIPTS_DIR"
echo "==> Stahuji skript do $SCRIPT_PATH"
curl -fsSL "$REPO_RAW/scripts/context-bar.sh" -o "$SCRIPT_PATH"
chmod +x "$SCRIPT_PATH"

# 2) Registrace v settings.json (merge, ne přepis)
STATUSLINE_JSON='{"type":"command","command":"bash ~/.claude/scripts/context-bar.sh"}'

if [[ -f "$SETTINGS" ]]; then
    # záloha
    cp "$SETTINGS" "$SETTINGS.bak.$(date +%s)"
    # přidá/nahradí klíč statusLine, zbytek nechá být
    tmp=$(mktemp)
    jq --argjson sl "$STATUSLINE_JSON" '.statusLine = $sl' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
    echo "==> settings.json aktualizován (záloha vedle s příponou .bak.*)"
else
    echo "{\"statusLine\":$STATUSLINE_JSON}" | jq '.' > "$SETTINGS"
    echo "==> settings.json vytvořen"
fi

echo ""
echo "Hotovo. Restartuj Claude Code (nebo otevři novou session) a status line se objeví."
