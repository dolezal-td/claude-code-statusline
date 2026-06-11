# Claude Code status line

Vlastní status line pro [Claude Code](https://claude.com/claude-code). Zobrazuje na dvou řádcích nejdůležitější kontext session: kolik máš zaplněného okna, jaký běží model, stav rate limitu, gitovou větev a název konverzace.

```
🧠 42% of 1000k │ 🤖 O 4.8 high │ ⏳ 33% (14:10) │ 🔀 main (3 unc, sync 2h ago) │ 📁 muj-projekt
💬 Refaktoring status line skriptu
```

## Co jednotlivé části znamenají

| Část | Význam |
|------|--------|
| 🧠 `42% of 1000k` | Zaplnění kontextového okna (kolik z dostupných tokenů už session zabírá). Nad 70 % zežloutne, nad 90 % zčervená. |
| 🤖 `O 4.8 high` | Model a effort. `O` = Opus, `S` = Sonnet, `H` = Haiku, `Fable`. |
| ⏳ `33% (14:10)` | Vyčerpání 5hodinového rate limit okna a čas, kdy se resetuje. |
| 🔀 `main (3 unc, sync 2h ago)` | Git větev, počet necommitnutých souborů a stav vůči remote (sync / ↑ahead / ↓behind). |
| 📁 `muj-projekt` | Aktuální složka. |
| 💬 (druhý řádek) | Název konverzace, který generuje Claude. |

## Co potřebuješ

- **Claude Code** (jakákoli aktuální verze)
- **`jq`** a **`git`** v terminálu
  - macOS: `brew install jq git`
  - Linux: `sudo apt install jq git` (nebo ekvivalent)

## Instalace

### A) Rychle (jeden příkaz)

Zkopíruj do terminálu a spusť:

```bash
curl -fsSL https://raw.githubusercontent.com/dolezal-td/claude-code-statusline/main/install.sh | bash
```

Skript se stáhne do `~/.claude/scripts/context-bar.sh` a sám se zaregistruje v `~/.claude/settings.json`. Pokud už `settings.json` máš, jen se do něj **přidá** klíč `statusLine` (zbytek tvého nastavení zůstane, vytvoří se i záloha).

Pak **restartuj Claude Code** (nebo otevři novou session).

### B) Ručně (vidíš každý krok)

1. Stáhni skript do své Claude složky:

   ```bash
   mkdir -p ~/.claude/scripts
   curl -fsSL https://raw.githubusercontent.com/dolezal-td/claude-code-statusline/main/scripts/context-bar.sh \
     -o ~/.claude/scripts/context-bar.sh
   ```

2. Otevři `~/.claude/settings.json` a přidej do něj tento blok (pokud soubor neexistuje, vytvoř ho s tímto obsahem):

   ```json
   {
     "statusLine": {
       "type": "command",
       "command": "bash ~/.claude/scripts/context-bar.sh"
     }
   }
   ```

   Máš-li v `settings.json` už jiné věci, vlož jen řádek `"statusLine": { ... }` mezi ostatní klíče (nezapomeň na čárku).

3. Restartuj Claude Code.

## Odinstalace

Smaž blok `statusLine` ze `settings.json` (nebo obnov zálohu `settings.json.bak.*`) a případně smaž `~/.claude/scripts/context-bar.sh`.

## Úpravy

Celá logika je v jednom souboru: [`scripts/context-bar.sh`](scripts/context-bar.sh). Barvy se ladí nahoře v sekci ANSI proměnných, skladba řádku úplně dole. Žádné závislosti kromě `jq` a `git`.
