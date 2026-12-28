pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// voxtype's daemon writes idle, recording or transcribing to its state file
// and removes it on exit, so a missing file means dictation isn't available
Singleton {
  id: root

  readonly property string path: `${Quickshell.env("XDG_RUNTIME_DIR")}/voxtype/state`

  property string state: ""
  readonly property bool running: state !== "" && state !== "stopped"
  readonly property bool recording: state === "recording"
  readonly property bool transcribing: state === "transcribing"

  // the daemon is on the session's PATH, it isn't one of the shell's runtime programs
  function toggle(): void {
    control.command = ["voxtype", "record", "toggle"];
    control.running = true;
  }

  function cancel(): void {
    control.command = ["voxtype", "record", "cancel"];
    control.running = true;
  }

  FileView {
    id: file

    path: root.path
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.state = text().trim()
    onLoadFailed: root.state = ""
  }

  // inotify can't watch a file before it exists (or after it's removed and
  // created again), so keep looking while the daemon isn't there
  Timer {
    interval: 2000
    running: !root.running
    repeat: true
    onTriggered: file.reload()
  }

  Process {
    id: control
  }
}
