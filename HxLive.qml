import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland

// Живые обои райса HEX: на обоях N-netmap.png темы HEX поверх неподвижного кадра рисуется карта настоящей сети
// (HxNetMap), на N-rain.png — дождь (HxRain). ~/.config/omarchy/hex.json (его нет — так, как указано первым):
//   "wall"  empty | always | ac | empty-ac | off — когда двигаться: на пустом столе, всегда, от сети, …;
//           off — неподвижная картинка вместо живых обоев;
//   "mask"  true | false — внешние адреса «142.250.x.x» или целиком;
//   "view"  0 | 1 | 2 | 3 — вид карты по столу или всегда один: LAN, интернет, программы.
// Стоит — значит, не рисует ни кадра: каждый кадр обоев заставляет Hyprland заново размыть всё, что над ними.
Item {
  id: live
  required property string background
  required property var screenData
  required property var recon
  property bool settled: true   // переход обоев закончился

  HxPal { id: pal }
  property string mode: "empty"
  property int view: 0
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/hex.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { var c = JSON.parse(text()); live.mode = String(c.wall || "empty"); live.recon.full = c.mask === false; live.view = Number(c.view) || 0 }
      catch (e) { live.mode = "empty"; live.view = 0 }
    }
    onLoadFailed: { live.mode = "empty"; live.view = 0 }
  }

  readonly property string scene: {
    var m = /\/\d+-(netmap|rain)\.png$/.exec(background)
    return m && pal.ok && mode !== "off" ? m[1] : ""
  }
  readonly property var monitor: Hyprland.monitorFor(screenData)
  readonly property var space: monitor ? monitor.activeWorkspace : null
  readonly property bool empty: !space || !space.toplevels || space.toplevels.values.length === 0
  readonly property bool allowed: mode === "always" ? !(space && space.hasFullscreen)
    : mode === "ac" ? !UPower.onBattery && !(space && space.hasFullscreen) : mode === "empty-ac" ? empty && !UPower.onBattery : empty
  readonly property bool moving: scene !== "" && settled && allowed && !idle.isIdle
  IdleMonitor { id: idle; timeout: 180; respectInhibitors: false }

  // карте нужен хотя бы один снимок, даже если двигаться ей сейчас нельзя
  readonly property bool asks: scene === "netmap" && settled && (moving || !recon.net)
  onAsksChanged: recon.want(String(screenData && screenData.name), asks)
  Component.onCompleted: recon.want(String(screenData && screenData.name), asks)
  Component.onDestruction: recon.want(String(screenData && screenData.name), false)

  Loader {
    anchors.fill: parent
    active: live.scene !== ""
    visible: live.settled
    sourceComponent: live.scene === "rain" ? rain : map
  }
  Component {
    id: map
    HxNetMap {
      pal: live.palette_; net: live.recon.net; raw: live.recon.raw; moving: live.moving
      workspace: live.view > 0 ? live.view * 3 - 1 : live.space && live.space.id > 0 ? live.space.id : 1
    }
  }
  Component { id: rain; HxRain { pal: live.palette_; moving: live.moving } }
  readonly property var palette_: pal
}
