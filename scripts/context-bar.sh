#!/bin/bash

# Statusline:  🧠 context  │  🤖 model+effort  │  🔀 git  │  ⏳ rate limit
# Context (start) a limit (end) jsou barevně i emoji odlišené.
# Předchozí verze: context-bar.sh.bak

# --- Barvy (ANSI 256) ---
C_RESET='\033[0m'
C_BOLD='\033[1m'
C_GRAY='\033[38;5;245m'   # popisky / "of 1000k"
C_SEP='\033[38;5;240m'    # oddělovač │
C_CTX='\033[38;5;80m'     # context: cyan
C_MODEL='\033[38;5;139m'  # model: levandule
C_GIT='\033[38;5;74m'     # git: modrá
C_WT='\033[38;5;180m'     # worktree: tan (před větví)
C_LIMIT='\033[38;5;71m'   # limit: zelená
C_DIR='\033[38;5;109m'    # složka: slate (úplný konec)
C_WARN='\033[38;5;179m'   # 70 %+: jantar
C_CRIT='\033[38;5;167m'   # 90 %+: červená

# barva podle naplnění procenta (kontext i limit): vysoko = varovně + tučně
pct_color() {
    if   [[ "$1" -ge 90 ]]; then printf '%s%s' "$C_CRIT" "$C_BOLD"
    elif [[ "$1" -ge 70 ]]; then printf '%s' "$C_WARN"
    else printf '%s' "$2"; fi
}

input=$(cat)

# --- Context % (z transcriptu, přesnější než usage pole) ---
transcript_path=$(echo "$input" | jq -r '.transcript_path // empty')
max_context=$(echo "$input" | jq -r '.context_window.context_window_size // 200000')
max_k=$((max_context / 1000))
baseline=20000
pct_prefix=""
if [[ -n "$transcript_path" && -f "$transcript_path" ]]; then
    context_length=$(jq -s '
        map(select(.message.usage and .isSidechain != true and .isApiErrorMessage != true)) |
        last |
        if . then
            (.message.usage.input_tokens // 0) +
            (.message.usage.cache_read_input_tokens // 0) +
            (.message.usage.cache_creation_input_tokens // 0)
        else 0 end
    ' < "$transcript_path")
else
    context_length=0
fi
if [[ "$context_length" -gt 0 ]]; then
    pct=$((context_length * 100 / max_context))
else
    # na začátku konverzace je ~20k baseline už načteno
    pct=$((baseline * 100 / max_context))
    pct_prefix="~"
fi
[[ $pct -gt 100 ]] && pct=100

# --- Model + effort: "Opus 4.8 (1M context)" -> "O 4.8 xhigh" ---
model_raw=$(echo "$input" | jq -r '.model.display_name // .model.id // "?"')
case "$model_raw" in
    *Opus*|*opus*)     fam="O" ;;
    *Sonnet*|*sonnet*) fam="S" ;;
    *Haiku*|*haiku*)   fam="H" ;;
    *Fable*|*fable*)   fam="Fable" ;;
    *)                 fam="?" ;;
esac
# Fable zobrazujeme celým názvem "Fable 5" — číselná verze se přidá stejnou logikou
ver=$(echo "$model_raw" | grep -oE '[0-9]+\.[0-9]+' | head -1)
[[ -z "$ver" && "$fam" == "Fable" ]] && ver=$(echo "$model_raw" | grep -oE '[0-9]+' | head -1)
# effort: živě z JSONu (reflektuje /fast i přepnutí za běhu), fallback na settings.json
effort=$(echo "$input" | jq -r '.effort.level // empty')
[[ -z "$effort" ]] && effort=$(jq -r '.effortLevel // empty' ~/.claude/settings.json 2>/dev/null)
model="${fam}${ver:+ $ver}${effort:+ $effort}"

# --- Git: branch (N unc, sync Xh ago) ---
cwd=$(echo "$input" | jq -r '.cwd // empty')
worktree=$(echo "$input" | jq -r '.workspace.git_worktree // .worktree.name // empty')
branch=""; git_status=""
if [[ -n "$cwd" && -d "$cwd" ]]; then
    branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
    if [[ -n "$branch" ]]; then
        file_count=$(git -C "$cwd" --no-optional-locks status --porcelain -uall 2>/dev/null | wc -l | tr -d ' ')
        sync_status=""
        upstream=$(git -C "$cwd" rev-parse --abbrev-ref @{upstream} 2>/dev/null)
        if [[ -n "$upstream" ]]; then
            fetch_ago=""
            fetch_head="$cwd/.git/FETCH_HEAD"
            if [[ -f "$fetch_head" ]]; then
                fetch_time=$(stat -f %m "$fetch_head" 2>/dev/null || stat -c %Y "$fetch_head" 2>/dev/null)
                if [[ -n "$fetch_time" ]]; then
                    now=$(date +%s); d=$((now - fetch_time))
                    if   [[ $d -lt 60 ]];    then fetch_ago="<1m ago"
                    elif [[ $d -lt 3600 ]];  then fetch_ago="$((d/60))m ago"
                    elif [[ $d -lt 86400 ]]; then fetch_ago="$((d/3600))h ago"
                    else fetch_ago="$((d/86400))d ago"; fi
                fi
            fi
            counts=$(git -C "$cwd" rev-list --left-right --count HEAD...@{upstream} 2>/dev/null)
            ahead=$(echo "$counts" | cut -f1); behind=$(echo "$counts" | cut -f2)
            if   [[ "$ahead" -eq 0 && "$behind" -eq 0 ]]; then sync_status="sync${fetch_ago:+ $fetch_ago}"
            elif [[ "$ahead" -gt 0 && "$behind" -eq 0 ]]; then sync_status="↑${ahead}"
            elif [[ "$ahead" -eq 0 && "$behind" -gt 0 ]]; then sync_status="↓${behind}"
            else sync_status="↑${ahead} ↓${behind}"; fi
        else
            sync_status="no upstream"
        fi
        git_status="${file_count} unc, ${sync_status}"
    fi
fi

# --- Rate limit: 5h okno "33% (12:10)" ---
limit_pct=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
limit_reset=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
limit_str=""; lp=0
if [[ -n "$limit_pct" ]]; then
    lp=$(printf '%.0f' "$limit_pct")
    rt=""
    [[ -n "$limit_reset" ]] && rt=$(date -r "$limit_reset" +%H:%M 2>/dev/null || date -d "@$limit_reset" +%H:%M 2>/dev/null)
    limit_str="${lp}%${rt:+ ($rt)}"
fi

# --- Sestavení (jeden řádek) ---
sep="${C_SEP} │ ${C_RESET}"
output="🧠 $(pct_color "$pct" "$C_CTX")${pct_prefix}${pct}%${C_RESET}${C_GRAY} of ${max_k}k${C_RESET}"
output+="${sep}🤖 ${C_MODEL}${model}${C_RESET}"
[[ -n "$limit_str" ]] && output+="${sep}⏳ $(pct_color "$lp" "$C_LIMIT")${limit_str}${C_RESET}"
wt_prefix=""
[[ -n "$worktree" ]] && wt_prefix="${C_WT}${worktree}${C_RESET} "
[[ -n "$branch" ]]    && output+="${sep}🔀 ${wt_prefix}${C_GIT}${branch}${C_RESET}${C_GRAY} (${git_status})${C_RESET}"
[[ -n "$cwd" ]]       && output+="${sep}📁 ${C_DIR}$(basename "$cwd")${C_RESET}"

printf '%b\n' "$output"

# --- Druhý řádek: název konverzace (aiTitle z transcriptu, generuje Claude) ---
title=""
[[ -n "$transcript_path" && -f "$transcript_path" ]] && \
    title=$(jq -rc 'select(.type=="ai-title") | .aiTitle' "$transcript_path" 2>/dev/null | tail -1)
[[ -n "$title" ]] && printf '%b\n' "💬 ${C_GRAY}${title}${C_RESET}"

# statusline musí skončit nulou, jinak ji Claude Code schová (i bez názvu konverzace)
exit 0
