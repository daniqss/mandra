pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// accounts a person can log in with, for the greeter: a regular uid and a real login shell
Singleton {
  id: root

  // [{ name, label }] by uid, the label is the full name if the account has one
  readonly property list<var> list: parse(passwd, limits)

  property string passwd: ""
  readonly property var limits: parseLimits(loginDefs.text())

  function parseLimits(text: string): var {
    const limit = (key, fallback) => Number(text.match(new RegExp(`^\\s*${key}\\s+(\\d+)`, "m"))?.[1] ?? fallback);
    return {
      min: limit("UID_MIN", 1000),
      max: limit("UID_MAX", 60000)
    };
  }

  function parse(text: string, limits: var): list<var> {
    const users = new Map();
    for (const line of text.split("\n")) {
      const [name, , uid, , gecos, , shell] = line.split(":");
      // the first entry wins, as in every other lookup by name
      if (!name || shell === undefined || users.has(name))
        continue;
      if (Number(uid) < limits.min || Number(uid) > limits.max || /\/(nologin|false)$/.test(shell.trim()))
        continue;
      users.set(name, {
        name: name,
        uid: Number(uid),
        // gecos can carry an office and phones after the name
        label: gecos.split(",")[0].trim() || name
      });
    }
    return Array.from(users.values()).sort((a, b) => a.uid - b.uid);
  }

  FileView {
    id: loginDefs
    path: "/etc/login.defs"
    blockLoading: true
    // the usual limits apply without it
    printErrors: false
  }

  // not /etc/passwd, users can come from elsewhere (ldap, homed)
  Process {
    command: ["getent", "passwd"]
    running: true

    stdout: StdioCollector {
      onStreamFinished: root.passwd = this.text
    }
  }
}
