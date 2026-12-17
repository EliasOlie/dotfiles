#!/usr/bin/env bash
# Modo acordado (botão na waybar): impede o notebook de escurecer, bloquear,
# desligar a tela, suspender/hibernar e de suspender ao fechar a tampa.
#   caffeine.sh toggle   liga/desliga        caffeine.sh waybar   JSON do módulo
# Ligado = hypridle parado (sem escurecer/bloquear/apagar a tela) + um "inibidor"
# do systemd segurando suspender, hibernar, ociosidade e tampa. Desligou, tudo volta.
set -u
UNIT=eliasolie-caffeine

on() { systemctl --user is-active --quiet "$UNIT"; }

case "${1:-toggle}" in
toggle)
    if on; then
        systemctl --user stop "$UNIT"
        pgrep -x hypridle >/dev/null || hyprctl dispatch 'hl.dsp.exec_cmd("hypridle")' >/dev/null
        notify-send -a acordado -i weather-clear-night "Modo acordado desligado" "Volta a escurecer, bloquear e suspender normalmente."
    else
        systemd-run --user --quiet --unit="$UNIT" \
            systemd-inhibit --what=sleep:idle:handle-lid-switch --who="Modo acordado" \
            --why="Botão da waybar" --mode=block sleep infinity
        pkill -x hypridle
        notify-send -a acordado -i weather-clear "Modo acordado ligado" "Não escurece, não bloqueia e não suspende (nem fechando a tampa) até você desligar."
    fi
    pkill -RTMIN+12 -x waybar ;;
waybar)
    if on; then echo '{"text":"󰅶","class":"on","tooltip":"Modo acordado LIGADO: não bloqueia, não apaga a tela, não suspende nem com a tampa fechada · clique para desligar"}'
    else echo '{"text":"󰾪","class":"off","tooltip":"Modo acordado · clique para impedir bloquear, apagar a tela e suspender"}'; fi ;;
esac
