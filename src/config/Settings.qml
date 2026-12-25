pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "defaults.js" as Defaults

// user settings, read from $MANDRA_SETTINGS or $XDG_CONFIG_HOME/mandra/settings.json
// and applied again whenever the file changes. every key is optional, anything
// the file leaves out (or the whole file, when there's none) uses defaults.js
//
// on top of it sits the runtime state, $MANDRA_STATE or $XDG_STATE_HOME/mandra/state.json,
// which the shell writes itself (e.g. `mandra ipc call wallpaper set`). settings.json may be
// read-only, so changes made at runtime go there instead and win over it:
// defaults < settings.json < state.json
Singleton {
  id: root

  readonly property string home: Quickshell.env("HOME")
  readonly property string path: Quickshell.env("MANDRA_SETTINGS") || `${Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"}/mandra/settings.json`
  readonly property string statePath: Quickshell.env("MANDRA_STATE") || `${Quickshell.env("XDG_STATE_HOME") || home + "/.local/state"}/mandra/state.json`

  // parsed state.json, only ever replaced as a whole so the bindings on it update
  property var overrides: ({})

  readonly property WindowSettings window: adapter.window
  readonly property FontSettings fonts: adapter.fonts
  readonly property list<string> terminal: adapter.terminal
  readonly property string emojiData: adapter.emojiData || (Quickshell.env("QS_EMOJI_DATA") ?? "")
  readonly property string colorsFile: adapter.colorsFile || Quickshell.dataPath("colors.json")
  readonly property string wallpaper: expandPath(override("wallpaper", adapter.wallpaper))

  // the value state.json has for a key, or `base` when it has none (or one of another type).
  // a key only takes runtime overrides where its property goes through this
  function override(key: string, base: var): var {
    const value = overrides[key];
    return value !== undefined && typeof value === typeof base ? value : base;
  }

  // stores a runtime override in state.json, the file and its directory are created on the first one
  function setOverride(key: string, value: var): void {
    const next = Object.assign({}, overrides);
    next[key] = value;
    writeOverrides(next);
  }

  // drops a runtime override, so the key goes back to settings.json
  function clearOverride(key: string): void {
    if (overrides[key] === undefined)
      return;
    const next = Object.assign({}, overrides);
    delete next[key];
    writeOverrides(next);
  }

  function writeOverrides(next: var): void {
    // applied right away, the watcher reloading our own write changes nothing
    overrides = next;
    stateFile.setText(JSON.stringify(next, null, 2) + "\n");
  }

  // `~/...` and `file://...` to a plain path
  function expandPath(path: string): string {
    if (path.startsWith("file://"))
      path = decodeURIComponent(path.slice(7));
    if (path === "~" || path.startsWith("~/"))
      path = home + path.slice(1);
    return path;
  }

  component WindowSettings: JsonObject {
    property int gaps: Defaults.settings.window.gaps
    property int border: Defaults.settings.window.border
    property int rounding: Defaults.settings.window.rounding
  }

  component FontSettings: JsonObject {
    property string mono: Defaults.settings.fonts.mono
    property string cjk: Defaults.settings.fonts.cjk
    property string icons: Defaults.settings.fonts.icons
    property string emoji: Defaults.settings.fonts.emoji
  }

  // the adapter only writes the keys it finds, so a key dropped from the
  // file has to be put back to its default by hand
  function restoreMissing(target: var, defaults: var, json: var): void {
    for (const [key, value] of Object.entries(defaults)) {
      if (value !== null && typeof value === "object" && !Array.isArray(value))
        restoreMissing(target[key], value, json?.[key]);
      else if (json?.[key] === undefined)
        target[key] = value;
    }
  }

  // declared outside the FileView so its id lives in the root scope
  JsonAdapter {
    id: adapter

    readonly property WindowSettings window: WindowSettings {}
    readonly property FontSettings fonts: FontSettings {}
    property list<string> terminal: Defaults.settings.terminal
    property string emojiData: Defaults.settings.emojiData
    property string colorsFile: Defaults.settings.colorsFile
    property string wallpaper: Defaults.settings.wallpaper
  }

  FileView {
    id: file

    path: root.path
    adapter: adapter
    // a missing file is fine, it just means defaults
    printErrors: false
    // read before the first frame so the bar doesn't jump from the defaults
    blockLoading: true
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      let json;
      try {
        json = JSON.parse(file.text());
      } catch (e) {
        // the adapter already warned, keep what was there
        return;
      }
      root.restoreMissing(adapter, Defaults.settings, json);
    }
    onLoadFailed: error => {
      if (error === FileViewError.FileNotFound)
        root.restoreMissing(adapter, Defaults.settings, {});
      else
        console.warn(`mandra: can't read settings from ${root.path}: ${FileViewError.toString(error)}`);
    }
  }

  FileView {
    id: stateFile

    path: root.statePath
    printErrors: false
    // overrides like the wallpaper should be there for the first frame too
    blockLoading: true
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        const json = JSON.parse(stateFile.text());
        root.overrides = json !== null && typeof json === "object" && !Array.isArray(json) ? json : {};
      } catch (e) {
        console.warn(`mandra: can't parse ${root.statePath}, ignoring the change: ${e}`);
      }
    }
    onLoadFailed: error => {
      if (error === FileViewError.FileNotFound)
        root.overrides = {};
      else
        console.warn(`mandra: can't read state from ${root.statePath}: ${FileViewError.toString(error)}`);
    }
    // the watcher is set up with the path, so it misses a directory created by the first write.
    // reloading sets it up again
    onSaved: reload()
    onSaveFailed: error => console.warn(`mandra: can't write state to ${root.statePath}: ${FileViewError.toString(error)}`)
  }
}
