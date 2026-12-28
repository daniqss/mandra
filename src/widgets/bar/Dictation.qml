import QtQuick

import qs.config
import qs.data

// only there while the dictation daemon runs, lit up while it listens or transcribes
BarIndicator {
  id: root

  visible: Dictation.running
  icon: Dictation.recording ? "graphic_eq" : Dictation.transcribing ? "hourglass_top" : "record_voice_over"
  iconWeight: 600
  color: Dictation.recording ? Colors.error : Dictation.transcribing ? Colors.primary : Colors.on_background
  label: Dictation.recording ? "rec" : Dictation.transcribing ? "..." : "stt"
  // the label is what tells the states apart at a glance, so it stays out while busy
  showLabel: containsMouse || Dictation.recording || Dictation.transcribing
  verticalLabel: true

  // left click starts or stops a recording, right click throws it away
  onClicked: event => {
    if (event.button === Qt.LeftButton)
      Dictation.toggle();
    else if (event.button === Qt.RightButton)
      Dictation.cancel();
  }

  // pulses while recording, ending back at full opacity when it stops
  SequentialAnimation on opacity {
    running: Dictation.recording
    loops: Animation.Infinite
    alwaysRunToEnd: true

    NumberAnimation {
      to: 0.35
      duration: 600
      easing.type: Easing.InOutSine
    }
    NumberAnimation {
      to: 1
      duration: 600
      easing.type: Easing.InOutSine
    }
  }
}
