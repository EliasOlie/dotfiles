#!/usr/bin/env python3
"""Controle de player na waybar (MPRIS: Brave/YouTube, mpv, Spotify…).

  player.py waybar play|back|fwd   módulos custom/player-* (JSON contínuo)
  player.py toggle | seek <s> | prev | next   ações dos cliques

Fala com o player por D-Bus direto (Gio), sem criar processos a cada segundo.
Usa o playerctld quando existe (ele aponta para o player usado por último),
senão o primeiro player que estiver tocando. Só atualiza a cada 1 s enquanto
toca (para a barra de progresso do card); pausado ou sem player, fica quieto.

O card (tooltip do botão do meio): título, artista · app, barra de progresso
lima e tempo. Sem player, os três botões somem.
"""
import json, sys, time

import gi
gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

BUS = Gio.bus_get_sync(Gio.BusType.SESSION, None)
IFACE = "org.mpris.MediaPlayer2.Player"
PATH = "/org/mpris/MediaPlayer2"


def call(dest, iface, method, args=None, reply=None):
    try:
        return BUS.call_sync(dest, PATH, iface, method, args, reply, Gio.DBusCallFlags.NONE, 800, None)
    except GLib.Error:
        return None


def players():
    r = BUS.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "ListNames",
                      None, GLib.VariantType("(as)"), Gio.DBusCallFlags.NONE, 800, None)
    return [n for n in r.unpack()[0] if n.startswith("org.mpris.MediaPlayer2.")]


def prop(dest, name):
    r = call(dest, "org.freedesktop.DBus.Properties", "Get", GLib.Variant("(ss)", (IFACE, name)))
    return r.unpack()[0] if r else None


def pick():
    names = players()
    real = [n for n in names if not n.endswith(".playerctld")]
    if not real: return None
    if "org.mpris.MediaPlayer2.playerctld" in names and prop("org.mpris.MediaPlayer2.playerctld", "PlaybackStatus"):
        return "org.mpris.MediaPlayer2.playerctld"
    for n in real:
        if prop(n, "PlaybackStatus") == "Playing": return n
    return real[0]


def state():
    p = pick()
    if not p: return None
    st = prop(p, "PlaybackStatus") or "Stopped"
    if st == "Stopped": return None
    md = prop(p, "Metadata") or {}
    ident = ""
    try:
        r = call(p, "org.freedesktop.DBus.Properties", "Get", GLib.Variant("(ss)", ("org.mpris.MediaPlayer2", "Identity")))
        ident = r.unpack()[0] if r else ""
    except Exception: pass
    artist = md.get("xesam:artist") or []
    return {"player": p, "status": st, "title": md.get("xesam:title") or "sem título",
            "artist": ", ".join(artist) if isinstance(artist, list) else str(artist),
            "app": ident, "length": (md.get("mpris:length") or 0) / 1e6,
            "pos": (prop(p, "Position") or 0) / 1e6, "track": md.get("mpris:trackid") or "/"}


def esc(s): return str(s).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def hms(s):
    s = int(max(0, s)); h, m = divmod(s, 3600); m, s = divmod(m, 60)
    return f"{h}:{m:02d}:{s:02d}" if h else f"{m}:{s:02d}"


def card(s):
    width = 30
    head = f"<span font_desc='Archivo ExtraBold 13' foreground='#EDEDE8'>{esc(s['title'][:60])}</span>"
    sub = " · ".join(x for x in (s["artist"], s["app"]) if x)
    lines = [head]
    if sub: lines.append(f"<span foreground='#8A8A84'>{esc(sub[:70])}</span>")
    if s["length"] > 0:
        frac = min(1, s["pos"] / s["length"])
        n = round(frac * width)
        bar = (f"<span foreground='#C8F031'>{'━' * n}●</span>"
               f"<span foreground='#2A2A27'>{'━' * (width - n)}</span>")
        lines += ["", bar, f"<span foreground='#8A8A84'>{hms(s['pos'])}  /  {hms(s['length'])}"
                           f"{'   ·   pausado' if s['status'] != 'Playing' else ''}</span>"]
    else:
        lines += ["", f"<span foreground='#8A8A84'>{hms(s['pos'])}{'  ·  pausado' if s['status'] != 'Playing' else ''}</span>"]
    lines.append(f"<span foreground='#4A4A45' font_size='small'>clique: pausar · ‹ › voltam/avançam 10 s · direito: faixa anterior/próxima</span>")
    return "\n".join(lines)


def waybar(which):
    last = None
    while True:
        s = state()
        if not s: out = {"text": "", "class": "off"}
        elif which == "back": out = {"text": "\U000f045f", "class": "btn", "tooltip": "voltar 10 s · direito: faixa anterior"}
        elif which == "fwd": out = {"text": "\U000f0211", "class": "btn", "tooltip": "avançar 10 s · direito: próxima faixa"}
        else:
            out = {"text": "\U000f03e4" if s["status"] == "Playing" else "\U000f040a",
                   "class": "playing" if s["status"] == "Playing" else "paused", "tooltip": card(s)}
        line = json.dumps(out, ensure_ascii=False)
        if line != last:
            try: print(line, flush=True)
            except BrokenPipeError: return          # waybar fechou: sai quieto
            last = line
        # tocando: 1 s (só o do meio precisa, pela barra do card); senão, mais devagar
        time.sleep(1 if (s and s["status"] == "Playing" and which == "play") else 2)


def act(cmd, arg=None):
    s = state()
    if not s: return
    p = s["player"]
    if cmd == "toggle": call(p, IFACE, "PlayPause")
    elif cmd == "prev": call(p, IFACE, "Previous")
    elif cmd == "next": call(p, IFACE, "Next")
    elif cmd == "seek": call(p, IFACE, "Seek", GLib.Variant("(x)", (int(float(arg) * 1e6),)))


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["waybar"]: waybar(a[1] if len(a) > 1 else "play")
    elif a: act(a[0], a[1] if len(a) > 1 else None)
    else: print(__doc__)
