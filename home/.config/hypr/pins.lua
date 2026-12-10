-- Apps fixados em monitor/workspace (Super+Ctrl+W, scripts/pins.sh)
--   Um app fixado sempre abre no workspace dele, QUIETO: sem pegar o foco e sem
--   mexer no workspace em que você está (nada de layout shift no navegador
--   quando o build do jogo termina e a janela abre). Uma notificação avisa onde.
--   Lista em ~/.local/state/eliasolie/pins.tsv: "classe<TAB>workspace" por linha
--   (workspace no bloco do monitor: eDP-1 = 1..10, HDMI-A-1 = 11..20).

PINS = {}
local file = os.getenv("HOME") .. "/.local/state/eliasolie/pins.tsv"

local function rx_escape(s) return (s:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?%{%}|\\])", "\\%1")) end

local f = io.open(file)
if f then
    for line in f:lines() do
        local class, ws = line:match("^([^\t]+)\t(%d+)")
        if class then
            PINS[class] = tonumber(ws)
            hl.window_rule({ name = "pin-" .. class, match = { class = "^" .. rx_escape(class) .. "$" },
                workspace = ws .. " silent", no_initial_focus = true })
        end
    end
    f:close()
end

-- Avisa onde o app fixado abriu (ele não aparece na sua frente)
hl.on("window.open", function(w)
    if not w or not w.class then return end
    local ws = PINS[w.class]
    if not ws then return end
    local mon = ws > 10 and "monitor externo" or "notebook"
    local n = (ws - 1) % 10 + 1
    hl.exec_cmd(string.format("notify-send -a fixar 'Abriu no workspace %d (%s)' '%s · fixado com Super+Ctrl+W'",
        n == 10 and 0 or n, mon, (w.title or w.class):gsub("'", "")))
end)
