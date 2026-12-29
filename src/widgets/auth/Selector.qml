pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

import qs.config
import qs.widgets.common

// picks one of a few options with the chevrons at its sides or, focused, with left and right
Rectangle {
  id: root

  required property string icon
  // [{ label }]
  required property list<var> options
  property int current: 0
  // shown when there are no options
  property string placeholder: ""
  readonly property bool choosable: options.length > 1

  signal picked(index: int)
  signal accepted

  function move(step: int): void {
    if (choosable)
      picked((current + step + options.length) % options.length);
  }

  Layout.fillWidth: true
  implicitHeight: 40
  radius: Sizes.radius
  color: activeFocus ? Colors.surface_container_highest : "transparent"
  border.width: Sizes.border
  border.color: activeFocus ? Colors.primary : "transparent"
  opacity: enabled ? 1 : 0.5

  Behavior on color {
    ColorAnimation {
      duration: Sizes.animDuration
    }
  }

  Keys.onLeftPressed: move(-1)
  Keys.onRightPressed: move(1)
  Keys.onReturnPressed: accepted()
  Keys.onEnterPressed: accepted()
  Keys.onPressed: event => {
    if (event.key === Qt.Key_H) {
      move(-1);
      event.accepted = true;
    } else if (event.key === Qt.Key_L) {
      move(1);
      event.accepted = true;
    }
  }

  component Chevron: IconButton {
    required property int step

    icon: step < 0 ? "chevron_left" : "chevron_right"
    size: 28
    visible: root.choosable
    onClicked: root.move(step)
  }

  RowLayout {
    anchors {
      fill: parent
      leftMargin: 6
      rightMargin: 6
    }
    spacing: 10

    Chevron {
      step: -1
    }

    // centers the icon and the label together
    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true

      RowLayout {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        spacing: 10

        MaterialSymbol {
          color: Colors.on_surface_variant
          font.pixelSize: Fonts.icon.normal
          icon: root.icon
        }

        Text {
          Layout.fillWidth: true
          text: root.options[root.current]?.label ?? root.placeholder
          color: Colors.on_surface
          font.family: Fonts.mono
          font.pointSize: Fonts.size.medium
          textFormat: Text.PlainText
          elide: Text.ElideRight
        }
      }
    }

    Chevron {
      step: 1
    }
  }
}
