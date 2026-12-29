import QtQuick
import Quickshell.Services.Greetd

import qs.data

// AuthSession for the greeter, greetd runs pam and starts the session in its place.
// `succeeded` only means greetd is ready, nothing starts until `launch`
AuthSession {
  id: root

  // login name, and the entry of Sessions to start
  required property string user
  required property var session

  readonly property string unavailable: "greetd isn't running"

  // drops the conversation with greetd, if there's one, for when another user is picked
  function restart(): void {
    Greetd.cancelSession();
    reset();
  }

  // quickshell exits on its own once greetd has the session, which it starts when we're gone
  function launch(): void {
    if (Greetd.state !== GreetdState.ReadyToLaunch) {
      error("greetd isn't ready to start the session");
      return;
    }
    const environment = ["XDG_SESSION_TYPE=wayland", `XDG_SESSION_DESKTOP=${session.id}`, `DESKTOP_SESSION=${session.id}`];
    if (session.desktops.length > 0)
      environment.push(`XDG_CURRENT_DESKTOP=${session.desktops.join(":")}`);
    // a single element, greetd joins them and hands the line to a shell
    Greetd.launch([session.command], environment);
  }

  onStarted: {
    if (!Greetd.available) {
      error(unavailable);
    } else if (user === "") {
      error("There's no user to log in");
    } else if (!session) {
      error("There's no session to start");
    } else {
      Greetd.createSession(user);
      // quickshell waits for the socket forever, but it connects right away or never
      if (Greetd.state === GreetdState.Inactive) {
        Greetd.cancelSession();
        error("Can't connect to greetd");
      }
    }
  }
  onAnswered: response => Greetd.respond(response)

  // don't wait for a password to tell
  Component.onCompleted: {
    if (!Greetd.available)
      error(unavailable);
  }

  Connections {
    target: Greetd

    function onAuthMessage(message: string, error: bool, responseRequired: bool, echoResponse: bool): void {
      if (root.status !== AuthSession.Status.Authenticating)
        return;
      if (responseRequired)
        root.ask(message);
      else
        // quickshell answers these itself
        root.message = message;
    }

    function onAuthFailure(message: string): void {
      root.fail();
    }

    function onReadyToLaunch(): void {
      if (root.status === AuthSession.Status.Authenticating)
        root.succeed();
      else
        // not for this attempt, see onStateChanged
        Greetd.cancelSession();
    }

    function onError(message: string): void {
      if (!root.busy)
        return;
      root.error(message);
      // greetd keeps the failed session around, and wouldn't open another one
      Greetd.cancelSession();
    }

    // quickshell gave up on its own. with a session left over from a greeter that crashed
    // it cancels it and opens another, but takes the reply to the cancel for a login, so
    // let go of that one too and have the user start over
    function onStateChanged(): void {
      if (Greetd.state === GreetdState.Inactive && root.busy)
        root.error("Login interrupted, try again");
    }
  }
}
