import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

// fx: звук видеообоев. Играет его сам owe (дорожка ролика, один поток на все экраны); здесь — только включить,
// выключить и громкость. Настройки — ~/.config/omarchy/customizer/owe.json (Customizer → Wallpaper FX → Live
// wallpapers, у Caelestia ещё Super+M → Look):
//   oweSound       звук включён (по умолчанию нет)
//   oweVolume      громкость, 0…100 (40)
//   oweSoundQuiet  замолкать, пока играет что-то ещё — музыка, видео в браузере (да)
// Поток узнаём по имени «Live wallpaper» из systemd/owed-sound.conf. Без него поток неотличим от обычного mpv, и его
// выключенный звук WirePlumber запомнил бы для mpv, — поэтому чужие потоки не трогаем.
Item {
  id: root
  visible: false

  property bool enabledByUser: false
  property int level: 40
  property bool quiet: true

  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/customizer/owe.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var d = {}
      try { d = JSON.parse(text()) || {} } catch (e) { return }
      root.enabledByUser = d.oweSound === true || d.oweSound === "true"
      var v = Number(d.oweVolume)
      root.level = isFinite(v) && d.oweVolume !== undefined ? Math.max(0, Math.min(100, v)) : 40
      root.quiet = !(d.oweSoundQuiet === false || d.oweSoundQuiet === "false")
    }
    onLoadFailed: { root.enabledByUser = false; root.level = 40; root.quiet = true }
  }

  readonly property var node: {
    var all = Pipewire.nodes ? Pipewire.nodes.values : []
    for (var i = 0; i < all.length; i++) {
      var n = all[i]
      if (n && n.isStream && n.isSink && n.audio && n.properties && n.properties["application.id"] === "owe.wallpaper") return n
    }
    return null
  }
  PwObjectTracker { objects: (Pipewire.nodes ? Pipewire.nodes.values : []).filter(function(n) { return n && n.isStream && n.name === "mpv" }) }

  // плееры телефона (KDE Connect) не в счёт: их звук не здесь
  readonly property bool otherPlaying: {
    var ps = Mpris.players ? Mpris.players.values : []
    for (var i = 0; i < ps.length; i++)
      if (ps[i] && ps[i].isPlaying && String(ps[i].dbusName || "").toLowerCase().indexOf("kdeconnect") < 0) return true
    return false
  }

  readonly property real target: enabledByUser && !(quiet && otherPlaying) ? level / 100 : 0
  property real now: 0
  onTargetChanged: { fade.to = target; fade.restart() }
  NumberAnimation { id: fade; target: root; property: "now"; duration: 700; easing.type: Easing.InOutSine; onStopped: root.put() }
  onNowChanged: put()
  onNodeChanged: put()
  Connections { target: root.node; ignoreUnknownSignals: true; function onReadyChanged() { root.put() } }

  function put() {
    if (!node || !node.ready || !node.audio) return
    var off = now <= 0.004
    if (!off) node.audio.volume = now
    if (node.audio.muted !== off) node.audio.muted = off
  }
}
