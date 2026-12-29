import QtQuick
import QtQuick.Layouts

import qs.config

// frame of a text input: a leading icon and room for the input, sunk into the panel holding it
Rectangle {
  id: root

  property string icon
  property color accent: Colors.primary
  property bool focused: false
  default property alias content: row.data

  Layout.fillWidth: true
  implicitHeight: 40
  radius: Sizes.radius
  color: Colors.surface_container_lowest
  border.width: Sizes.border
  border.color: focused ? accent : Colors.outline_variant

  RowLayout {
    id: row
    anchors {
      fill: parent
      leftMargin: 12
      rightMargin: 12
    }
    spacing: 10

    MaterialSymbol {
      color: Colors.on_surface_variant
      font.pixelSize: Fonts.icon.normal
      icon: root.icon
    }
  }
}
