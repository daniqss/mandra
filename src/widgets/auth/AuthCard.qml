import QtQuick
import QtQuick.Layouts

import qs.config

// panel floating over the wallpaper, as tall as its content
Rectangle {
  id: root

  default property alias content: column.data

  implicitWidth: Sizes.auth.cardWidth
  implicitHeight: column.implicitHeight + 2 * column.anchors.margins
  radius: Sizes.menu.panelRounding
  color: Colors.background
  border.width: Sizes.border
  border.color: Colors.surface_bright

  ColumnLayout {
    id: column
    anchors {
      fill: parent
      margins: Sizes.popup.padding + 4
    }
    spacing: 12
  }
}
