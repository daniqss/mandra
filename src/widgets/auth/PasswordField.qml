import QtQuick
import QtQuick.Layouts

import qs.config
import qs.data
import qs.widgets.common

// password input for an AuthSession, what's typed only ever shows as dots
InputFrame {
  id: root

  required property AuthSession auth
  readonly property alias input: field

  icon: auth.wrong ? "lock_reset" : "lock"
  accent: auth.wrong ? Colors.error : Colors.primary
  focused: field.activeFocus || auth.wrong

  TextInput {
    id: field
    Layout.fillWidth: true
    focus: true
    clip: true
    readOnly: root.auth.busy
    // keeps the fields of every monitor on the same text
    text: root.auth.password
    onTextEdited: root.auth.password = text
    onAccepted: root.auth.submit()
    Keys.onEscapePressed: root.auth.password = ""

    echoMode: TextInput.Password
    passwordMaskDelay: 0
    passwordCharacter: "●"
    selectByMouse: false
    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
    color: Colors.on_surface
    font.family: Fonts.mono
    font.pointSize: Fonts.size.medium

    Text {
      anchors.verticalCenter: parent.verticalCenter
      visible: field.text === ""
      text: root.auth.busy ? "Authenticating…" : "Password"
      color: Colors.outline
      font: field.font
    }
  }
}
