//@ pragma DataDir $BASE/quickshell/mandra
//@ pragma StateDir $BASE/quickshell/mandra

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import qs.config
import qs.data
import qs.widgets.auth
import qs.widgets.common

// login screen for greetd, a shell of its own that runs as the greeter user before anyone
// is logged in. it exits once a session is launched, and only then
ShellRoot {
  id: root

  // reloading would drop the password and the conversation with greetd
  settings.watchFiles: false

  // back to the first one if there's nothing remembered, or it's gone
  readonly property int userIndex: Math.max(0, Users.list.findIndex(u => u.name === choice.user))
  readonly property int sessionIndex: Math.max(0, Sessions.list.findIndex(s => s.id === choice.session))

  // what's picked, starting with the last login. only saved when logging in
  JsonAdapter {
    id: choice

    property string user: ""
    property string session: ""
  }

  FileView {
    id: choiceFile
    path: Quickshell.statePath("greeter.json")
    adapter: choice // qmllint disable missing-type
    // missing until the first login
    printErrors: false
    blockLoading: true
    // quickshell is about to exit
    blockWrites: true
    onSaveFailed: error => console.warn(`mandra: can't remember the last login: ${FileViewError.toString(error)}`)
  }

  GreetdSession {
    id: login

    user: Users.list[root.userIndex]?.name ?? ""
    session: Sessions.list[root.sessionIndex] ?? null

    onSucceeded: {
      choice.user = user;
      choice.session = session.id;
      choiceFile.writeAdapter();
    }
  }

  // greetd wants us gone right after the launch, so the slide goes first. if the
  // launch fails the status is no longer a success, and the screen comes back
  Reveal {
    id: slide
    shown: login.status !== AuthSession.Status.Succeeded
    duration: Sizes.auth.slideDuration
    onActiveChanged: {
      if (!active)
        login.launch();
    }
  }

  component PowerButton: IconButton {
    id: button

    required property list<string> command

    size: 44
    color: Colors.on_background
    active: activeFocus
    onClicked: Quickshell.execDetached(command)
    Keys.onReturnPressed: Quickshell.execDetached(command)
    Keys.onEnterPressed: Quickshell.execDetached(command)
  }

  Variants {
    model: Quickshell.screens

    PanelWindow { // qmllint disable uncreatable-type
      id: window

      required property ShellScreen modelData

      screen: modelData
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      exclusionMode: ExclusionMode.Ignore
      // what's left behind the slide, until the session draws something
      color: "black"

      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "quickshell:greeter"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      AuthScreen {
        id: screen

        property TextInput field: null

        // the password input is somewhere inside the screen
        function findField(item: Item): TextInput {
          if (item instanceof TextInput)
            return item as TextInput;
          for (const child of item.children) {
            const found = findField(child);
            if (found)
              return found;
          }
          return null;
        }

        // from the password down to the power buttons through the selectors, instead of
        // top to bottom: a tab and an enter after the password shouldn't power off. a selector
        // with a single option has nothing to do. none can have activeFocusOnTab, qt would
        // move the focus before the tab got here
        function cycle(step: int): void {
          const stops = [field, userSelector, sessionSelector, powerOff, reboot].filter(i => i.enabled && i.choosable !== false);
          const current = stops.findIndex(i => i.activeFocus);
          stops[current < 0 ? 0 : (current + step + stops.length) % stops.length].forceActiveFocus(Qt.TabFocusReason);
        }

        // back to the password, or straight to logging in if it's already typed
        function accept(): void {
          field.forceActiveFocus();
          login.submit();
        }

        anchors.fill: parent
        focus: true
        auth: login
        reveal: slide
        Component.onCompleted: field = findField(this)
        Keys.onTabPressed: cycle(1)
        Keys.onBacktabPressed: cycle(-1)

        header: [
          Selector {
            id: userSelector
            icon: "person"
            options: Users.list
            current: root.userIndex
            placeholder: "No users"
            enabled: !login.busy
            onPicked: index => {
              choice.user = Users.list[index].name;
              login.restart();
            }
            onAccepted: screen.accept()
          },
          Selector {
            id: sessionSelector
            icon: "desktop_windows"
            options: Sessions.list
            current: root.sessionIndex
            placeholder: "No sessions"
            enabled: !login.busy
            onPicked: index => choice.session = Sessions.list[index].id
            onAccepted: screen.accept()
          }
        ]

        RowLayout {
          Layout.alignment: Qt.AlignHCenter
          spacing: 12

          PowerButton {
            id: powerOff
            icon: "power_settings_new"
            command: ["systemctl", "poweroff"]
            KeyNavigation.right: reboot
          }

          PowerButton {
            id: reboot
            icon: "restart_alt"
            command: ["systemctl", "reboot"]
          }
        }
      }
    }
  }
}
