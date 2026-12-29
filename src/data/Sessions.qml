pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// wayland sessions installed in the system, for the greeter. x sessions are left out,
// greetd doesn't start an x server for them
Singleton {
  id: root

  // [{ id, label, command, desktops }] by name, the id is the file's name
  property list<var> list: []

  // the desktop entry's string escapes
  function unescapeString(text: string): string {
    const escapes = {
      s: " ",
      n: "\n",
      t: "\t",
      r: "\r",
      "\\": "\\"
    };
    return text.replace(/\\([sntr\\])/g, (_, c) => escapes[c]);
  }

  // keys of the [Desktop Entry] group, the other groups are extra actions
  function parseEntry(text: string): var {
    const entry = {};
    let inside = false;
    for (const line of text.split("\n")) {
      if (line.startsWith("[")) {
        inside = line.trim() === "[Desktop Entry]";
        continue;
      }
      const [, key, value] = line.match(/^([A-Za-z0-9-]+)\s*=\s*(.*)$/) ?? [];
      if (inside && key)
        entry[key] = unescapeString(value.trim());
    }
    return entry;
  }

  // every file comes after a line with \x1e and its path
  function parse(text: string): list<var> {
    const sessions = new Map();
    for (const file of text.split("\x1e").slice(1)) {
      const end = file.indexOf("\n");
      const id = file.slice(0, end).split("/").pop().replace(/\.desktop$/, "");
      // the first dir wins, even to hide a session of the next ones
      if (sessions.has(id))
        continue;
      const entry = parseEntry(file.slice(end + 1));
      // field codes are for launchers, a session is opened with no files. %% is a plain %
      const command = (entry.Exec ?? "").replace(/%(.)/g, (_, c) => c === "%" ? "%" : "").trim();
      const usable = command !== "" && entry.Hidden !== "true" && entry.NoDisplay !== "true";
      sessions.set(id, usable ? {
        id: id,
        label: entry.Name || id,
        command: command,
        desktops: (entry.DesktopNames ?? "").split(";").filter(d => d !== "")
      } : null);
    }
    return Array.from(sessions.values()).filter(s => s !== null).sort((a, b) => a.label.localeCompare(b.label));
  }

  Process {
    command: ["sh", "-c", `IFS=:
      for dir in \${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
        for file in "$dir"/wayland-sessions/*.desktop; do
          [ -r "$file" ] || continue
          printf '\\036%s\\n' "$file"
          cat "$file"
        done
      done`]
    running: true

    stdout: StdioCollector {
      onStreamFinished: root.list = root.parse(this.text)
    }
  }
}
