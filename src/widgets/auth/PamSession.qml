import QtQuick
import Quickshell.Services.Pam

import qs.data

// AuthSession checked by pam against the user running the shell. only pam saying
// Success ever succeeds, anything unexpected counts as an error
AuthSession {
  id: root

  property alias config: pam.config

  onStarted: {
    if (!pam.start())
      error("Can't start PAM");
  }
  onAnswered: response => pam.respond(response)

  PamContext {
    id: pam

    onPamMessage: {
      if (responseRequired)
        root.ask(message);
      else
        root.message = message;
    }

    onError: error => root.error(PamError.toString(error))

    onCompleted: result => {
      switch (result) {
      case PamResult.Success:
        root.succeed();
        break;
      case PamResult.Failed:
      case PamResult.MaxTries:
        root.fail();
        break;
      default:
        // also comes right after `error`, whose message says more
        if (root.status !== AuthSession.Status.Error)
          root.error("");
      }
    }
  }
}
