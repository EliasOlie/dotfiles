#!/usr/bin/env bash
# Fixar apps em monitor/workspace (Super+Ctrl+W). Ver ~/.config/hypr/pins.lua.
#   Enter na 1ª linha: fixa o app da janela em foco no workspace onde ela está.
#   Alt+D numa linha fixada: remove a fixação.
set -uo pipefail
pkill -x rofi && exit 0
FILE="$HOME/.local/state/eliasolie/pins.tsv"
mkdir -p "$(dirname "$FILE")"; touch "$FILE"

where() {   # workspace id → "workspace N · notebook|monitor externo"
    local ws=$1 n; n=$(( (ws - 1) % 10 + 1 )); [[ $n == 10 ]] && n=0
    printf 'workspace %s · %s' "$n" "$([[ $ws -gt 10 ]] && echo 'monitor externo' || echo notebook)"
}

win=$(hyprctl activewindow -j 2>/dev/null)
class=$(jq -r '.class // empty' <<<"$win"); ws=$(jq -r '.workspace.id // empty' <<<"$win")

rows=(); kinds=()
if [[ -n $class && -n $ws && $ws -gt 0 ]]; then
    rows+=("<span foreground='#C8F031'>+ fixar</span>  <b>$class</b>  <span foreground='#8A8A84'>→ $(where "$ws") (onde está agora)</span>")
    kinds+=("add")
fi
while IFS=$'\t' read -r c w; do
    [[ -n $c ]] || continue
    rows+=("<span foreground='#C8F031'>■</span>  $c  <span foreground='#8A8A84'>→ $(where "$w")</span>"); kinds+=("$c")
done < "$FILE"

k() { printf "<span foreground='#C8F031'>%s</span> %s" "$1" "$2"; }
SEP="<span foreground='#2A2A27'>  ·  </span>"
HELP="<span font_size='small' foreground='#8A8A84'>app fixado abre quieto no lugar dele (sem foco, sem mexer no seu layout)${SEP}$(k '↵' fixar)${SEP}$(k 'alt d' remover)</span>"
THEME='mainbox { children: [ inputbar, listview, message ]; } message { padding: 10px 0 0 0; border: 1px 0 0 0; border-color: #2A2A27; } textbox { horizontal-align: 0.5; } window { width: 760px; }'
[[ ${#rows[@]} -gt 0 ]] || { notify-send -a fixar "Fixar app" "Foque a janela do app e aperte Super+Ctrl+W."; exit 0; }

i=$(printf '%s\n' "${rows[@]}" | rofi -dmenu -i -markup-rows -no-custom -format i -p "fixar app" \
      -mesg "$HELP" -theme-str "$THEME" -kb-remove-word-forward "Control+Alt+d" -kb-custom-1 "Alt+d")
rc=$?
[[ -n $i ]] || exit 0
kind=${kinds[$i]}

if [[ $rc == 0 && $kind == add ]]; then
    grep -v -P "^\Q$class\E\t" "$FILE" > "$FILE.tmp"; printf '%s\t%s\n' "$class" "$ws" >> "$FILE.tmp"; mv "$FILE.tmp" "$FILE"
    hyprctl reload >/dev/null        # aplica as regras (pins.lua relê a lista)
    notify-send -a fixar "$class fixado" "Abre sempre em $(where "$ws"), sem pegar o foco."
elif [[ $rc == 10 && $kind != add ]]; then
    grep -v -P "^\Q$kind\E\t" "$FILE" > "$FILE.tmp"; mv "$FILE.tmp" "$FILE"
    hyprctl reload >/dev/null
    notify-send -a fixar "$kind solto" "Volta a abrir normalmente."
fi
