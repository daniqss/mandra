import QtQuick
import QtQuick.Layouts

import qs.config
import qs.data
import qs.widgets.common

// what the locker shows on a monitor: the password card and, below, what's playing
AuthScreen {
  AuthCard {
    Layout.alignment: Qt.AlignHCenter
    visible: Player.available

    PlayerDisplay {
      Layout.fillWidth: true
      Layout.preferredHeight: Sizes.osd.fullCover
    }
  }
}
