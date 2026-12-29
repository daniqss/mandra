pragma Singleton

import QtQuick
import Quickshell

Singleton {
  readonly property string mono: Settings.fonts.mono
  readonly property string cjk: Settings.fonts.cjk
  readonly property string icons: Settings.fonts.icons
  readonly property string emoji: Settings.fonts.emoji

  // point sizes for text
  component TextSizes: QtObject {
    readonly property real small: 9
    readonly property real workspace: 10
    readonly property real medium: 11
    readonly property real large: 14
    readonly property real clock: 80
  }

  // pixel sizes for material symbols
  component IconSizes: QtObject {
    readonly property int small: 16
    readonly property int normal: 20
    readonly property int medium: 22
    readonly property int large: 24
    readonly property int huge: 26
  }

  readonly property TextSizes size: TextSizes {}
  readonly property IconSizes icon: IconSizes {}
}
