import QtQuick
import QtQuick.Window

// Карта сети HEX: этот ноутбук, шлюз и соседи (LAN), туннель и внешние адреса, программы, которые с ними говорят.
// Один мир шириной в три экрана; стол двигает по нему взгляд: 1–3 — LAN, 4–6 — интернет, 7–9 — программы (внутри тройки
// — на шаг). Импульсы — настоящий трафик: ребро без байт стоит, гуще — больше байт, направление — приём или отдача.
// Нет трафика — нет и кадров. Узел держит своё место, пока он в сети; новый занимает первое свободное.
Rectangle {
  id: map
  required property var pal
  property var net: null
  property string raw: ""
  property bool moving: false
  property int workspace: 1
  property int fps: 24
  color: pal.bg
  clip: true

  // ── взгляд ── шагами 30 раз в секунду (см. SceneTerrain.qml: почему не Behavior)
  readonly property real panTo: Math.min(2, Math.floor((workspace - 1) / 3)) + ((workspace - 1) % 3 - 1) * 0.06
  property real pan: 0
  property real panFrom: 0
  property real panStart: 0
  Component.onCompleted: { pan = panTo; refresh() }
  onPanToChanged: { panFrom = pan; panStart = Date.now(); panTicker.restart() }
  Timer {
    id: panTicker
    interval: 33; repeat: true
    onTriggered: {
      var k = Math.min(1, (Date.now() - map.panStart) / 900)
      map.pan = map.panFrom + (map.panTo - map.panFrom) * (k < 0.5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2)
      if (k >= 1) stop()
    }
  }

  // ── импульсы ──
  property real way: 0
  // есть ли движение в видимой части: импульсы за краем экрана кадров не стоят
  readonly property bool busy: edges.some(e => (e.up > 0 || e.down > 0) && Math.max(e.a[0], e.b[0]) > pan && Math.min(e.a[0], e.b[0]) < pan + 1)
  Timer { interval: Math.round(1000 / map.fps); repeat: true; running: map.moving && map.busy; onTriggered: map.way = (map.way + 110 / map.fps) % 1000000 }

  // ── места ── доли экрана; у интернета x + 1, у программ x + 2
  readonly property var spots: ({
    lan: [[.30, .32], [.22, .54], [.33, .76], [.14, .37], [.50, .84], [.12, .70], [.43, .19], [.21, .87], [.25, .15]],
    peers: [[.67, .22], [.78, .68], [.64, .80], [.80, .14], [.57, .12], [.76, .86]],
    remote: [[1.44, .30], [1.60, .54], [1.46, .72], [1.63, .20], [1.42, .50], [1.64, .82], [1.62, .37], [1.45, .14], [1.44, .88],
      [1.78, .28], [1.63, .68], [1.79, .62], [1.78, .12], [1.78, .86]],
    procs: [[2.36, .30], [2.42, .56], [2.36, .78], [2.52, .18], [2.56, .42], [2.54, .70], [2.34, .13], [2.52, .88], [2.36, .44]]
  })
  readonly property var home: ({ self: [.50, .52], gw: [.72, .42], wan: [1.20, .50], host: [2.70, .52] })
  property var taken: ({ lan: [], peers: [], remote: [], procs: [] })   // группа → id по местам
  function seat(group, items) {
    var old = taken[group], n = spots[group].length, out = []
    for (var i = 0; i < n; i++) out.push(items.find(x => x.id === old[i]) || null)
    items.forEach(x => { if (out.indexOf(x) === -1) { var k = out.indexOf(null); if (k !== -1) out[k] = x } })
    taken[group] = out.map(x => x ? x.id : null)
    return out
  }
  // байт/с → густота импульсов: до 200 Б/с — покой (служебные пакеты), 1 МБ/с — почти сплошь; ступенями, чтобы не дрожало
  function level(b) { return b < 200 ? 0 : Math.max(1, Math.min(8, Math.round((Math.log10(b) - 2.3) / 4.2 * 8))) / 8 }
  function rate(b) { return b >= 1048576 ? (b / 1048576).toFixed(1) + "M/s" : b >= 1024 ? Math.round(b / 1024) + "K/s" : "" }
  function both(x) { var s = rate(x.rx + x.tx); return s ? "  " + s : "" }

  property var nodes: []
  property var edges: []
  property var totals: ({ lan: 0, remote: 0, procs: 0, rx: 0, tx: 0 })
  onNetChanged: refresh()
  function refresh() {
    var d = net || { self: { name: "hex", ip: "", rx: 0, tx: 0 }, gw: null, lan: [], peers: [], remote: [], procs: [], wan: { name: "internet", place: "" } }
    var ns = [], es = [], me = d.self, on = !!d.gw
    var node = (kind, p, name, sub) => ns.push({ kind: kind, x: p[0], y: p[1], name: name, sub: sub })
    // up — от первого конца ко второму
    var edge = (a, b, up, down, role, dash) => es.push({ a: a, b: b, up: level(up), down: level(down), role: role || "accent", dash: !!dash })
    if (on) { edge(home.self, home.gw, me.tx, me.rx); edge(home.gw, home.wan, me.tx, me.rx) }
    seat("lan", d.lan).forEach((h, i) => {
      var p = spots.lan[i]
      if (h) edge(home.self, p, h.tx, h.rx)
      node(h ? "lan" : "", p, h ? h.name : "", h ? h.ip + both(h) : "")
    })
    seat("peers", d.peers).forEach((h, i) => {
      var p = spots.peers[i]
      if (h) edge(home.self, p, h.tx, h.rx, "accent2", true)
      node(h ? "peer" : "", p, h ? h.name : "", h ? h.ip + both(h) : "")
    })
    var where = {}
    seat("remote", d.remote).forEach((h, i) => {
      var p = spots.remote[i]
      if (h) { where[h.id] = p; edge(home.wan, p, h.tx, h.rx) }
      node(h ? "net" : "", p, h ? h.name : "", h ? ":" + h.port + (h.n > 1 ? " x" + h.n : "") + both(h) : "")
    })
    seat("procs", d.procs).forEach((h, i) => {
      var p = spots.procs[i]
      if (h) {
        h.to.forEach(id => { if (where[id]) edge(where[id], p, h.rx / h.to.length, h.tx / h.to.length, "accent2", true) })
        edge(p, home.host, h.rx, h.tx)
      }
      node(h ? "proc" : "", p, h ? h.name : "", h ? h.n + (h.n > 1 ? " sockets" : " socket") + both(h) : "")
    })
    node("self", home.self, me.name, me.ip || "offline")
    node(on ? "lan" : "", home.gw, "gateway", on ? d.gw.ip : "")
    node(on ? "gate" : "", home.wan, d.wan.name, d.wan.place ? "exit " + d.wan.place : "")
    node("self", home.host, me.name, "localhost")
    nodes = ns; edges = es
    totals = { lan: d.lan.length + (on ? 1 : 0), remote: d.remote.length, procs: d.procs.length, rx: me.rx, tx: me.tx }
  }

  component T: Text {
    font.family: map.pal.font; font.pixelSize: map.pal.size
    textFormat: Text.PlainText
  }

  // ── фон: точки сетки (едут медленнее карты) и hexdump самого снимка ──
  Image {
    x: -((map.pan * map.width * 0.3) % 29) - 29
    width: parent.width + 58; height: parent.height
    fillMode: Image.Tile
    sourceSize: Qt.size(29, 29)
    source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='29' height='29'><rect x='14' y='14' width='1' height='1' fill='%23" + String(map.pal.line).slice(-6) + "'/></svg>"
  }
  T {
    anchors { right: parent.right; rightMargin: 40; top: parent.top; topMargin: 52 }
    readonly property int rows: Math.max(1, Math.floor((map.height - 110) / 17))
    lineHeight: 17; lineHeightMode: Text.FixedHeight
    color: map.pal.line
    text: {
      var s = map.raw, out = []
      for (var r = 0; r < rows && r * 8 < s.length; r++) {
        var row = ""
        for (var i = r * 8; i < r * 8 + 8 && i < s.length; i++) row += (s.charCodeAt(i) & 255).toString(16).padStart(2, "0") + " "
        out.push((r * 8).toString(16).padStart(4, "0") + "  " + row.trim())
      }
      return out.join("\n")
    }
  }

  Repeater {
    model: map.edges.length
    delegate: ShaderEffect {
      id: wire
      required property int index
      readonly property var e: map.edges[index] || ({ a: [0, 0], b: [0, 0], up: 0, down: 0, role: "accent", dash: false })
      readonly property real dx: (e.b[0] - e.a[0]) * map.width
      readonly property real dy: (e.b[1] - e.a[1]) * map.height
      visible: Math.max(e.a[0], e.b[0]) > map.pan && Math.min(e.a[0], e.b[0]) < map.pan + 1
      x: (e.a[0] - map.pan) * map.width; y: e.a[1] * map.height - height / 2
      width: Math.max(1, Math.sqrt(dx * dx + dy * dy)); height: 34
      transformOrigin: Item.Left
      rotation: Math.atan2(dy, dx) * 180 / Math.PI
      property size size: Qt.size(width, height)
      property real t: visible && (up > 0 || down > 0) ? map.way : 0
      property real up: e.up
      property real down: e.down
      property real dash: e.dash ? 1 : 0
      property real strength: 0.32 + 0.4 * Math.max(up, down)
      property real shine: Number(map.pal.look.glow) || 0
      property color ink: map.pal[e.role]
      property color hot: map.pal.bright
      property real thick: 1 + 1.4 * Math.max(up, down)
      fragmentShader: Qt.resolvedUrl("shaders/hxedge.frag.qsb")
    }
  }

  // круги у этого компьютера
  Repeater {
    model: 6
    Rectangle {
      required property int index
      readonly property var c: index < 3 ? map.home.self : map.home.host
      readonly property int r: [26, 48, 75][index % 3]
      x: (c[0] - map.pan) * map.width - r; y: c[1] * map.height - r; width: r * 2; height: width; radius: r
      color: "transparent"; border { width: 1; color: map.pal.alpha(map.pal.accent, 0.3) }
    }
  }

  Repeater {
    model: map.nodes.length
    delegate: Item {
      id: node
      required property int index
      readonly property var n: map.nodes[index] || ({ kind: "", x: 0, y: 0, name: "", sub: "" })
      visible: n.kind !== "" && n.x > map.pan - 0.2 && n.x < map.pan + 1.05
      x: Math.round((n.x - map.pan) * map.width); y: Math.round(n.y * map.height)
      readonly property color ink: n.kind === "self" ? map.pal.bright : n.kind === "peer" || n.kind === "proc" ? map.pal.accent2 : n.kind === "net" ? map.pal.dim : map.pal.accent
      Rectangle { anchors.centerIn: parent; width: 22; height: 22; radius: 11; color: map.pal.bg }
      Rectangle {
        anchors.centerIn: parent
        width: node.n.kind === "gate" ? 18 : node.n.kind === "net" ? 11 : 14; height: width
        radius: node.n.kind === "lan" || node.n.kind === "self" ? 7 : 0
        rotation: node.n.kind === "peer" || node.n.kind === "gate" ? 45 : 0
        color: "transparent"
        border { width: node.n.kind === "self" ? 2 : 1.5; color: node.ink }
        antialiasing: true
        Rectangle { visible: node.n.kind === "self" || node.n.kind === "gate" || node.n.kind === "proc"; anchors.centerIn: parent; width: 5; height: 5; radius: node.n.kind === "self" ? 3 : 0; color: node.ink }
      }
      // подложка: линия не режет подпись
      Rectangle { x: 13; y: -17; width: Math.max(name.implicitWidth, sub.implicitWidth) + 4; height: 34; color: map.pal.alpha(map.pal.bg, 0.8) }
      T { id: name; x: 15; y: -17; text: node.n.name; color: map.pal.fg; font.bold: true }
      T { id: sub; x: 15; y: 0; text: node.n.sub; color: map.pal.dim }
    }
  }

  // ── подпись вида ──
  T {
    anchors { left: parent.left; bottom: parent.bottom; margins: 18 }
    readonly property int zone: Math.max(0, Math.min(2, Math.round(map.pan)))
    text: "[" + ["lan", "internet", "processes"][zone] + "] "
      + [map.totals.lan + " hosts", map.totals.remote + " remote", map.totals.procs + " talking"][zone]
      + "  rx " + (map.rate(map.totals.rx) || "0K/s") + "  tx " + (map.rate(map.totals.tx) || "0K/s")
    color: map.pal.dim
  }
}
