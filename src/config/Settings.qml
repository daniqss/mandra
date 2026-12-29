pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "defaults.js" as Defaults

// user settings, read from $MANDRA_SETTINGS or $XDG_CONFIG_HOME/mandra/settings.json
// and applied again whenever the file changes. every key is optional, anything
// the file leaves out (or the whole file, when there's none) uses defaults.js.
// the shell never writes any state of its own, settings.json is all there is
Singleton {
  id: root

  readonly property string home: Quickshell.env("HOME")
  readonly property string path: Quickshell.env("MANDRA_SETTINGS") || `${Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"}/mandra/settings.json`

  readonly property WindowSettings window: jsonAdapter.window
  readonly property FontSettings fonts: jsonAdapter.fonts
  readonly property list<string> terminal: jsonAdapter.terminal
  readonly property string emojiData: jsonAdapter.emojiData || (Quickshell.env("QS_EMOJI_DATA") ?? "")
  readonly property string colorsFile: jsonAdapter.colorsFile || Quickshell.dataPath("colors.json")
  readonly property string wallpaper: expandPath(jsonAdapter.wallpaper)
  // file url for the wallpaper, with every path segment escaped so spaces, # or ? survive
  readonly property string wallpaperUrl: wallpaper === "" ? "" : "file://" + wallpaper.split("/").map(encodeURIComponent).join("/")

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
    id: jsonAdapter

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
    adapter: jsonAdapter // qmllint disable missing-type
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
      root.restoreMissing(jsonAdapter, Defaults.settings, json);
    }
    onLoadFailed: error => {
      if (error === FileViewError.FileNotFound)
        root.restoreMissing(jsonAdapter, Defaults.settings, {});
      else
        console.warn(`mandra: can't read settings from ${root.path}: ${FileViewError.toString(error)}`);
    }
  }
}
