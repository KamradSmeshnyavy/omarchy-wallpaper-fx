import QtQuick

// Дождь цифр HEX (профиль Matrix): shaders/hxrain.frag, 12 шагов в секунду — капли и так прыгают по строкам.
Rectangle {
  id: rain
  required property var pal
  property bool moving: false
  property real t: 40
  color: pal.bg
  Image { id: digits; visible: false; source: Qt.resolvedUrl("shaders/hex-atlas.png"); smooth: false }
  Timer { interval: 83; repeat: true; running: rain.moving; onTriggered: rain.t = (rain.t + 0.083) % 3600 }
  ShaderEffect {
    anchors.fill: parent
    visible: digits.status === Image.Ready
    property size size: Qt.size(width, height)
    property size cell: Qt.size(16, 20)
    property real t: rain.t
    property real shine: Number(rain.pal.look.glow) || 0
    property color bg: rain.pal.bg
    property color ink: rain.pal.accent
    property color hot: rain.pal.bright
    property variant atlas: digits
    fragmentShader: Qt.resolvedUrl("shaders/hxrain.frag.qsb")
  }
  // бар HEX бывает прозрачным: под его строкой дождь почти гаснет, иначе цифры сливаются с надписями
  Rectangle { width: parent.width; height: 25; color: rain.pal.alpha(rain.pal.bg, 0.88) }
}
