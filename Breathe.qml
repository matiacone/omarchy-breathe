import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Ui

Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false

  // Configuration (adjustable on the setup screen, persists while the shell runs)
  property int sessionMinutes: 5
  property real breathsPerMinute: 6.0

  // Cues: interval (breath) start, interval midpoint (exhale), session finish
  readonly property string soundDir: (root.manifest && root.manifest.__sourceDir)
    ? (root.manifest.__sourceDir + "/sounds")
    : String(Qt.resolvedUrl("sounds")).replace(/^file:\/\//, "")
  property string soundIn: soundDir + "/in.ogg"
  property string soundOut: soundDir + "/out.ogg"
  property string soundDone: soundDir + "/done.ogg"

  // Session state
  property string screen: "setup"   // setup | running | done
  property double startedAt: 0
  property int elapsedMs: 0
  property int lastCycle: -1
  property bool lastExhale: false

  readonly property int cycleMs: Math.round(60000 / root.breathsPerMinute)
  readonly property int totalMs: root.sessionMinutes * 60000
  readonly property real cycleProgress: (root.elapsedMs % root.cycleMs) / root.cycleMs
  readonly property bool exhaling: root.cycleProgress >= 0.5
  readonly property int remainingSec: Math.max(0, Math.ceil((root.totalMs - root.elapsedMs) / 1000))

  property string fontFamily: Style.font.menuFamily
  property color background: Color.menu.background
  property color foreground: Color.menu.text
  property color border: Color.menu.border
  property var borderSpec: Border.surfaceSpec("menu", "border", border, Math.max(1, Style.space(2)))
  property color scrim: Color.menu.scrim
  readonly property int cornerRadius: Style.cornerRadius
  property int contentMargin: Style.spacing.panelPadding
  property int cardWidth: Math.min(Style.space(340), panel.width - Style.gapsOut * 2)
  property int cardHeight: Math.min(Style.space(340), panel.height - Style.gapsOut * 2)

  function open(payloadJson) {
    var payload = ({})
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = ({}) }
    if (payload.fontFamily) root.fontFamily = payload.fontFamily
    if (payload.minutes) root.sessionMinutes = Math.max(1, parseInt(payload.minutes, 10) || root.sessionMinutes)
    if (payload.bpm) root.breathsPerMinute = Math.max(2, parseFloat(payload.bpm) || root.breathsPerMinute)

    root.opened = true
    root.screen = "setup"
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    root.stop()
    root.opened = false
  }

  function dismiss() {
    root.stop()
    root.opened = false
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "mathew.breathe")
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  function playSound(path) {
    Quickshell.execDetached(["pw-play", path])
  }

  function start() {
    root.startedAt = Date.now()
    root.elapsedMs = 0
    root.lastCycle = 0
    root.lastExhale = false
    root.screen = "running"
    root.playSound(root.soundIn)
    ticker.start()
  }

  function stop() {
    ticker.stop()
    root.screen = "setup"
  }

  function tick() {
    root.elapsedMs = Date.now() - root.startedAt

    if (root.elapsedMs >= root.totalMs) {
      ticker.stop()
      root.screen = "done"
      root.playSound(root.soundDone)
      return
    }

    var cycle = Math.floor(root.elapsedMs / root.cycleMs)
    if (cycle !== root.lastCycle) {
      root.lastCycle = cycle
      root.lastExhale = false
      root.playSound(root.soundIn)
    } else if (root.exhaling && !root.lastExhale) {
      root.lastExhale = true
      root.playSound(root.soundOut)
    }
  }

  Timer {
    id: ticker
    interval: 50
    repeat: true
    onTriggered: root.tick()
  }

  PanelWindow {
    id: panel
    visible: root.opened
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "mathew-breathe"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    Rectangle {
      anchors.fill: parent
      color: root.scrim
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    BorderSurface {
      id: card
      width: root.cardWidth
      height: root.cardHeight
      radius: root.cornerRadius
      anchors.centerIn: parent
      color: root.background
      borderSpec: root.borderSpec
      padding: root.contentMargin

      MouseArea { anchors.fill: parent; onClicked: {} }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            if (root.screen === "running") root.stop()
            else root.dismiss()
            event.accepted = true
            return
          }

          if (root.screen === "setup") {
            if (event.key === Qt.Key_Up) root.sessionMinutes = Math.min(60, root.sessionMinutes + 1)
            else if (event.key === Qt.Key_Down) root.sessionMinutes = Math.max(1, root.sessionMinutes - 1)
            else if (event.key === Qt.Key_Right) root.breathsPerMinute = Math.min(12, root.breathsPerMinute + 0.5)
            else if (event.key === Qt.Key_Left) root.breathsPerMinute = Math.max(2, root.breathsPerMinute - 0.5)
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.start()
            event.accepted = true
          } else if (root.screen === "done") {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.screen = "setup"
            event.accepted = true
          }
        }
      }

      Item {
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset

        // ---- Setup screen ----
        Column {
          visible: root.screen === "setup"
          anchors.centerIn: parent
          spacing: Style.space(10)

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Resonance Breathing"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.sessionMinutes + " min"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.heading
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.breathsPerMinute.toFixed(1) + " breaths/min  (" + (root.cycleMs / 1000).toFixed(1) + "s cycle)"
            color: root.foreground
            opacity: 0.7
            font.family: root.fontFamily
            font.pixelSize: Style.font.heading
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "↑↓ minutes   ←→ pace   ⏎ start   esc close"
            color: root.foreground
            opacity: 0.45
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
          }
        }

        // ---- Running screen ----
        Item {
          visible: root.screen === "running"
          anchors.fill: parent

          Canvas {
            id: breathCanvas
            anchors.fill: parent
            // Sine ease: 0 -> 1 over the inhale half, back to 0 over the exhale half
            property real breath: Math.sin(root.cycleProgress * Math.PI)
            onBreathChanged: requestPaint()

            onPaint: {
              var ctx = getContext("2d")
              ctx.reset()
              var cx = width / 2
              var cy = height / 2
              var minR = Style.space(34)
              var maxR = Math.min(width, height) / 2 - Style.space(24)
              var r = minR + (maxR - minR) * breath

              // Theme accent drives the palette; monochrome accents fall
              // back to a calm teal so the ring still reads as color.
              var accent = Color.accent
              var hue = (accent.hslHue >= 0 && accent.hslSaturation > 0.12) ? accent.hslHue : 0.55
              var sat = Math.max(accent.hslSaturation, 0.45)
              var drift = (root.elapsedMs / 24000) % 1

              var glow = ctx.createRadialGradient(cx, cy, r * 0.2, cx, cy, r * 1.4)
              glow.addColorStop(0, Qt.hsla(hue, sat, 0.6, 0.10 + 0.18 * breath))
              glow.addColorStop(1, Qt.hsla(hue, sat, 0.6, 0))
              ctx.fillStyle = glow
              ctx.fillRect(0, 0, width, height)

              ctx.fillStyle = Qt.hsla(hue, sat, 0.6, 0.05 + 0.09 * breath)
              ctx.beginPath()
              ctx.arc(cx, cy, r, 0, 2 * Math.PI)
              ctx.fill()

              var ring = ctx.createConicalGradient(cx, cy, drift * 2 * Math.PI)
              ring.addColorStop(0.0, Qt.hsla(hue, sat, 0.68, 0.95))
              ring.addColorStop(0.33, Qt.hsla((hue + 0.10) % 1, sat, 0.55, 0.95))
              ring.addColorStop(0.66, Qt.hsla((hue + 0.90) % 1, sat, 0.50, 0.95))
              ring.addColorStop(1.0, Qt.hsla(hue, sat, 0.68, 0.95))
              ctx.strokeStyle = ring
              ctx.lineWidth = 3 + 4 * breath
              ctx.beginPath()
              ctx.arc(cx, cy, r, 0, 2 * Math.PI)
              ctx.stroke()

              // Progress dot orbits once per breath, from the top.
              var ang = -Math.PI / 2 + root.cycleProgress * 2 * Math.PI
              ctx.fillStyle = Qt.hsla(hue, sat, 0.85, 0.95)
              ctx.beginPath()
              ctx.arc(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r, 4 + 2 * breath, 0, 2 * Math.PI)
              ctx.fill()
            }
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            text: root.exhaling ? "Breathe out" : "Breathe in"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            text: Math.floor(root.remainingSec / 60) + ":" + String(root.remainingSec % 60).padStart(2, "0")
            color: root.foreground
            opacity: 0.6
            font.family: root.fontFamily
            font.pixelSize: Style.font.heading
          }
        }

        // ---- Done screen ----
        Column {
          visible: root.screen === "done"
          anchors.centerIn: parent
          spacing: Style.space(10)

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Session complete"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "⏎ again   esc close"
            color: root.foreground
            opacity: 0.45
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
          }
        }
      }
    }
  }
}
