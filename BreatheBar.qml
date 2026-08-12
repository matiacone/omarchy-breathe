import QtQuick
import qs.Ui

BarWidget {
  id: root
  moduleName: "mathew.breathe"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󱅻"
    tooltipText: "Breathe"
    onPressed: function(mouseButton) {
      if (!root.bar) return
      root.bar.run("omarchy-shell shell toggle mathew.breathe '{}'")
    }
  }
}
