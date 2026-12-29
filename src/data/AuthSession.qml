import Quickshell

// one login attempt after another, whatever does the authenticating: PAM in the locker,
// greetd in the greeter. the screens only talk to this, so every monitor shows the same.
//
// a backend answers `started` by opening a conversation, passes its questions to `ask`,
// sends what `answered` carries, and ends with `succeed` or `fail`
Scope {
  id: root

  enum Status {
    Idle,
    Authenticating,
    Failed,
    Error,
    Succeeded
  }

  property int status: AuthSession.Status.Idle
  readonly property bool busy: status === AuthSession.Status.Authenticating || status === AuthSession.Status.Succeeded
  readonly property bool wrong: status === AuthSession.Status.Failed || status === AuthSession.Status.Error
  // what the backend has to say, or why it failed
  property string message: ""

  // typed so far, on any monitor. never shown, and gone as soon as it's submitted
  property string password: ""

  // the backend is waiting for an answer nobody has typed yet
  property bool asking: false
  property string pending: ""

  signal started
  signal answered(response: string)
  signal succeeded

  function submit(): void {
    if (busy || password === "")
      return;
    pending = password;
    password = "";
    message = "";
    status = AuthSession.Status.Authenticating;
    if (asking)
      answer();
    else
      started();
  }

  // the password answers the first question, any later one (a second factor) goes back to the user
  function ask(question: string): void {
    asking = true;
    if (pending !== "") {
      answer();
    } else {
      message = question;
      status = AuthSession.Status.Idle;
    }
  }

  function answer(): void {
    const response = pending;
    pending = "";
    asking = false;
    answered(response);
  }

  function settle(newStatus: int, text: string): void {
    pending = "";
    asking = false;
    message = text;
    status = newStatus;
  }

  function succeed(): void {
    settle(AuthSession.Status.Succeeded, "");
    succeeded();
  }

  function fail(): void {
    settle(AuthSession.Status.Failed, "Wrong password");
  }

  function error(text: string): void {
    settle(AuthSession.Status.Error, text || "Authentication error");
  }

  // back to the start, for when another user is picked
  function reset(): void {
    password = "";
    settle(AuthSession.Status.Idle, "");
  }
}
