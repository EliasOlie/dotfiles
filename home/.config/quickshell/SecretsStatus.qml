pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Cofre dos segredos (envs-cofre): os arquivos .env/config estão iguais ao que
// foi guardado no Bitwarden? Só compara hashes, não abre o cofre.
// Fica ruim se há mudança não enviada ou se o timer (de hora em hora) parou.
Singleton {
    id: root
    readonly property int maxHours: 3
    property bool ok: false        // script respondeu
    property bool synced: false
    property real last: 0          // epoch da última checagem do timer
    property real now: Date.now() / 1000
    readonly property real hours: (now - last) / 3600
    readonly property bool stale: last === 0 || hours >= maxHours
    readonly property bool fresh: ok && synced && !stale
    readonly property string detail: !ok ? "sem dados"
        : !synced ? "não enviado"
        : stale ? "timer parado"
        : "em dia"

    Process {
        id: proc
        command: [Quickshell.env("HOME") + "/.local/bin/envs-cofre", "estado"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(" ")
                root.ok = p[0] === "ok" || p[0] === "pendente"
                root.synced = p[0] === "ok"
                root.last = parseFloat(p[1]) || 0
            }
        }
    }
    Timer {
        interval: 5 * 60 * 1000; running: SysStats.active; repeat: true; triggeredOnStart: true
        onTriggered: { root.now = Date.now() / 1000; proc.running = true }
    }
}
