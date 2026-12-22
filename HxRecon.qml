import QtQuick
import Quickshell
import Quickshell.Io

// Данные карты сети HEX: один процесс omarchy-hex-recon на все мониторы. Работает, только пока карта на каком-то из них
// ожила (HxLive зовёт want), — под окнами, на блокировке и в простое его нет.
Scope {
  id: recon
  property var net: null        // последний снимок (что внутри — в самом скрипте)
  property string raw: ""       // он же строкой: её байты бегут в столбце hexdump
  property bool full: false     // внешние адреса целиком
  property var asked: ({})
  readonly property bool wanted: Object.keys(asked).some(k => asked[k])
  function want(screen, on) {
    if (!!asked[screen] === on) return
    var a = Object.assign({}, asked); a[screen] = on; asked = a
  }
  function sync() { proc.running = wanted }
  onWantedChanged: sync()
  onFullChanged: if (wanted) { proc.running = false; retry.restart() }
  Timer { id: retry; interval: 1500; onTriggered: recon.sync() }
  Process {
    id: proc
    command: [Quickshell.env("HOME") + "/.local/bin/omarchy-hex-recon", "--watch", "3"].concat(recon.full ? ["--full"] : [])
    stdout: SplitParser {
      onRead: line => { try { recon.net = JSON.parse(line); recon.raw = line } catch (e) {} }
    }
    onExited: if (recon.wanted) retry.restart()
  }
}
