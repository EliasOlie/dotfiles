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
# Sem classe (ex.: jogo Bevy sem Window.name): fixa pelo título inicial da janela
ititle=$(jq -r '.initialTitle // .title // empty' <<<"$win")
if [[ -n $class ]]; then key_kind=c; key=$class; label="<b>$class</b>"
else key_kind=t; key=$ititle; label="<b>$ititle</b> <span foreground='#8A8A84'>(pelo título)</span>"; fi
esc() { sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g' <<<"$1"; }

rows=(); kinds=()
if [[ -n $key && -n $ws && $ws -gt 0 ]]; then
    rows+=("<span foreground='#C8F031'>+ fixar</span>  $label  <span foreground='#8A8A84'>→ $(where "$ws") (onde está agora)</span>")
    kinds+=("add")
fi
while IFS=$'\t' read -r k1 k2 k3; do
    [[ -n $k1 ]] || continue
    if [[ -z $k3 ]]; then k3=$k2; k2=$k1; k1=c; fi        # formato antigo: classe<TAB>ws
    tag=$([[ $k1 == t ]] && echo " <span foreground='#8A8A84'>(título)</span>")
    rows+=("<span foreground='#C8F031'>■</span>  $(esc "$k2")$tag  <span foreground='#8A8A84'>→ $(where "$k3")</span>"); kinds+=("$k1"$'\t'"$k2")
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

# remove a linha de uma chave (tipo + valor), aceitando também o formato antigo
drop() { awk -F'\t' -v k="$1" -v v="$2" '!(($1==k && $2==v) || (NF==2 && k=="c" && $1==v))' "$FILE" > "$FILE.tmp"; mv "$FILE.tmp" "$FILE"; }

if [[ $rc == 0 && $kind == add ]]; then
    drop "$key_kind" "$key"; printf '%s\t%s\t%s\n' "$key_kind" "$key" "$ws" >> "$FILE"
    hyprctl reload >/dev/null        # aplica as regras (pins.lua relê a lista)
    notify-send -a fixar "$key fixado" "Abre sempre em $(where "$ws"), sem pegar o foco."
elif [[ $rc == 10 && $kind != add ]]; then
    drop "${kind%%$'\t'*}" "${kind#*$'\t'}"
    hyprctl reload >/dev/null
    notify-send -a fixar "${kind#*$'\t'} solto" "Volta a abrir normalmente."
fi
