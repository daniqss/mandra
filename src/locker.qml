//@ pragma DataDir $BASE/quickshell/mandra
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.config
import qs.widgets.auth
import qs.widgets.common

// session locker, its own process so nothing that happens to the shell can unlock it:
// `quickshell --path locker.qml`. locks as soon as it loads and quits once unlocked.
// exits with an error if it ends up without the lock, so whoever started it tries again
ShellRoot {
  id: root

  // pam said yes. nothing else sets it, and nothing unlocks without it
  property bool authenticated: false
  property bool unlocked: false

  // a lock surface can't show the desktop under it, so the screen that slides away is a
  // copy on the overlay layer. the lock only goes once every copy has been drawn
  function leave(): void {
    authenticated = true;
    coverTimeout.start();
    unlockIfCovered();
  }

  function unlockIfCovered(): void {
    if (covers.instances.every(cover => cover.drawn)) // qmllint disable missing-property
      unlock();
  }

  function unlock(): void {
    if (!authenticated || unlocked)
      return;
    unlocked = true;
    lock.locked = false;
    screenReveal.shown = false;
    quitTimeout.start();
  }

  // reloading would drop the password and the pam conversation
  settings.watchFiles: false

  // a lock that never started tells nobody. it's taken after this handler, so look later
  Component.onCompleted: Qt.callLater(() => {
    if (!lock.locked && !root.authenticated)
      Qt.exit(1);
  })

  PamSession {
    id: session
    config: "mandra-locker"
    onSucceeded: root.leave()
  }

  Reveal {
    id: screenReveal
    shown: true
    duration: Sizes.auth.slideDuration
    onActiveChanged: {
      if (root.unlocked && !active)
        Qt.quit();
    }
  }

  // loaded by url and not as a type: WlSessionLock unlocks when its surface can't be
  // created, this way a broken widget only leaves the background
  component Screen: Loader {
    anchors.fill: parent
    focus: true
    Component.onCompleted: setSource(Qt.resolvedUrl("widgets/auth/LockScreen.qml"), {
      auth: session,
      reveal: screenReveal,
      focus: true
    })
  }

  WlSessionLock {
    id: lock
    locked: true

    // the compositor denied the lock or took it back, or a surface failed. `locked`
    // doesn't notify and may still read true here
    onSecureStateChanged: {
      if (!secure && !root.authenticated)
        Qt.exit(1);
    }

    WlSessionLockSurface {
      color: Colors.background

      Screen {}
    }
  }

  Variants {
    id: covers
    model: root.authenticated ? Quickshell.screens : []
    // a monitor unplugged before drawing its copy isn't waited for
    onInstancesChanged: {
      if (root.authenticated)
        root.unlockIfCovered();
    }

    PanelWindow { // qmllint disable uncreatable-type
      id: cover

      required property ShellScreen modelData
      property bool drawn: false

      onDrawnChanged: root.unlockIfCovered()

      screen: modelData
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"

      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "quickshell:locker"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      // the desktop is already usable while it slides
      mask: Region {}

      Screen {
        id: content
      }

      // the window counts as visible before it has any content, a flash of the
      // desktop would show if the lock went then
      Connections {
        target: content.Window.window
        enabled: !cover.drawn
        function onFrameSwapped(): void {
          cover.drawn = true;
        }
      }
    }
  }

  // the password was right, a copy that never shows up can't keep the session locked
  Timer {
    id: coverTimeout
    interval: 500
    onTriggered: root.unlock()
  }

  // same for the slide: a process left behind would pass for a running locker
  Timer {
    id: quitTimeout
    interval: Sizes.auth.slideDuration + 1000
    onTriggered: Qt.quit()
  }
}
