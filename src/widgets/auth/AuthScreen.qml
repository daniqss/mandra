import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

import qs.config
import qs.data
import qs.widgets.common

// everything the locker and the greeter show on a monitor: the blurred wallpaper, a
// clock and the password card. hiding `reveal` slides it all out through the top
FocusScope {
  id: root

  required property AuthSession auth
  required property Reveal reveal
  // the password input, to give it the focus back
  readonly property alias field: passwordField.input
  // above the password field, inside its card
  property alias header: headerColumn.data
  // below the card
  default property alias footer: footerColumn.data

  EdgeSlide {
    anchors.fill: parent
    edge: Qt.TopEdge
    reveal: root.reveal
    prerender: true

    Rectangle {
      anchors.fill: parent
      color: Colors.background
    }

    Image {
      id: wallpaper
      anchors.fill: parent
      visible: false
      source: Settings.wallpaperUrl
      fillMode: Image.PreserveAspectCrop
      // it ends up blurred, no need for the file's full size
      sourceSize.height: 720
    }

    MultiEffect {
      anchors.fill: parent
      visible: wallpaper.status === Image.Ready
      source: wallpaper
      autoPaddingEnabled: false
      blurEnabled: true
      blur: 1
      blurMax: 48
      brightness: -0.15
    }

    ColumnLayout {
      anchors.centerIn: parent
      spacing: 0

      ColumnLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: 0

        Text {
          Layout.alignment: Qt.AlignHCenter
          text: Time.time
          color: Colors.on_background
          font.family: Fonts.mono
          font.pointSize: Fonts.size.clock
          font.weight: 700
          // a style name set by the platform theme (qt6ct) would win over the weight
          font.styleName: ""
        }

        Text {
          Layout.alignment: Qt.AlignHCenter
          text: Time.fullDate
          color: Colors.on_background
          font.family: Fonts.mono
          font.pointSize: Fonts.size.large
        }
      }

      AuthCard {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Sizes.auth.spacing

        ColumnLayout {
          id: headerColumn
          visible: children.length > 0
          spacing: 8
        }

        PasswordField {
          id: passwordField
          auth: root.auth
        }

        Text {
          Layout.fillWidth: true
          visible: text !== ""
          text: root.auth.message
          color: root.auth.wrong ? Colors.error : Colors.on_surface_variant
          font.family: Fonts.mono
          font.pointSize: Fonts.size.small
          horizontalAlignment: Text.AlignHCenter
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
        }
      }

      ColumnLayout {
        id: footerColumn
        Layout.alignment: Qt.AlignHCenter
        // no gap while it is empty
        Layout.topMargin: implicitHeight > 0 ? Sizes.auth.spacing : 0
        spacing: Sizes.auth.spacing
      }
    }
  }
}
