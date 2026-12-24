import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

// ASCII-обои (райс Wired): если рядом с обоями лежит <имя>.cells.json (его пишет omarchy-themes/rices/wired/build.py),
// поверх неподвижного кадра играет анимация из ячеек шейдером shaders/ascii.frag — в ролях палитры темы.
// Стоит под окном во весь экран и после 5 минут простоя; неподвижный кадр под ним — первый кадр той же анимации.
Item {
  id: layer

  required property string background   // путь текущих обоев
  required property var screenData
  // полоса (под баром): metaOverride — своё описание анимации, bandRow — первая строка сетки; ячейки 8×16 без масштаба
  property string metaOverride: ""
  property real bandRow: -1
  property bool pauseOnFullscreen: true

  readonly property string metaPath: metaOverride ? metaOverride : /\.(png|jpe?g|webp)$/i.test(background)
    ? background.replace(/\.(png|jpe?g|webp)$/i, ".cells.json") : ""
  property var meta: null
  readonly property bool ready: meta !== null && cellsImg.status === Image.Ready && atlasImg.status === Image.Ready
  readonly property bool fullscreen: Hyprland.monitorFor(screenData)?.activeWorkspace?.hasFullscreen ?? false
  // animate — внешнее разрешение (режим анимаций Wired: от сети / пустой стол / выкл.); без него — первый кадр
  property bool animate: true
  readonly property bool running: ready && visible && animate && !(pauseOnFullscreen && fullscreen) && !idle.isIdle
  onAnimateChanged: if (!animate) frame = 0
  property int frame: 0

  visible: meta !== null

  FileView {
    id: metaFile
    path: layer.metaPath
    printErrors: false
    onLoaded: {
      try {
        const m = JSON.parse(text())
        layer.meta = (m.columns > 0 && m.lines > 0 && m.frames > 0 && m.cells && m.glyphs
                      && Array.isArray(m.roles) && m.roles.length === 16) ? m : null
      } catch (e) {
        layer.meta = null
      }
      layer.frame = 0
    }
    onLoadFailed: layer.meta = null
  }
  onMetaPathChanged: if (!metaPath) meta = null

  IdleMonitor {
    id: idle
    timeout: 300
    respectInhibitors: false
  }

  Timer {
    interval: Math.max(40, Math.round((layer.meta?.frameSeconds ?? 0.12) * 1000))
    repeat: true
    running: layer.running && (layer.meta?.frames ?? 1) > 1
    onTriggered: layer.frame = (layer.frame + 1) % layer.meta.frames
  }

  Image {
    id: cellsImg
    visible: false
    source: layer.meta ? "file://" + layer.meta.cells : ""
    smooth: false
    mipmap: false
    cache: true
  }
  Image {
    id: atlasImg
    visible: false
    source: layer.meta ? "file://" + layer.meta.glyphs : ""
    smooth: false
    mipmap: false
    cache: true
  }

  ShaderEffect {
    anchors.fill: parent
    visible: layer.ready
    readonly property var r: layer.meta ? layer.meta.roles : []
    property real frame: layer.frame
    property size grid: Qt.size(layer.meta?.columns ?? 1, layer.meta?.lines ?? 1)
    // cover: сетка 8×16 заполняет экран, лишнее по краям обрезается
    readonly property real gridAspect: (grid.width * 8) / Math.max(1, grid.height * 16)
    readonly property real screenAspect: width / Math.max(1, height)
    readonly property bool band: layer.bandRow >= 0
    property size view: band ? Qt.size(width / Math.max(1, grid.width * 8), height / Math.max(1, grid.height * 16))
      : screenAspect >= gridAspect ? Qt.size(1, gridAspect / screenAspect) : Qt.size(screenAspect / gridAspect, 1)
    property point offset: band ? Qt.point((1 - view.width) / 2, layer.bandRow / Math.max(1, grid.height))
      : Qt.point((1 - view.width) / 2, (1 - view.height) / 2)
    property color c0: r[0] ?? "black"
    property color c1: r[1] ?? "black"
    property color c2: r[2] ?? "black"
    property color c3: r[3] ?? "black"
    property color c4: r[4] ?? "black"
    property color c5: r[5] ?? "black"
    property color c6: r[6] ?? "black"
    property color c7: r[7] ?? "black"
    property color c8: r[8] ?? "black"
    property color c9: r[9] ?? "black"
    property color c10: r[10] ?? "black"
    property color c11: r[11] ?? "black"
    property color c12: r[12] ?? "black"
    property color c13: r[13] ?? "black"
    property color c14: r[14] ?? "black"
    property color c15: r[15] ?? "black"
    property variant cells: cellsImg
    property variant atlas: atlasImg
    fragmentShader: Qt.resolvedUrl("shaders/ascii.frag.qsb")
  }
}
