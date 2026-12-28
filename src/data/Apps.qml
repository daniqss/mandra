pragma Singleton

import QtQuick
import Quickshell

// the one place that maps apps to desktop entries and icons,
// so the launcher, the bar and everything else agree on which icon an app gets
Singleton {
  id: root

  // every entry once, scanned asynchronously, so bindings reading it rerun when loaded
  readonly property var entries: {
    const seen = new Set();
    return DesktopEntries.applications.values.filter(e => {
      if (seen.has(e.id))
        return false;
      seen.add(e.id);
      return true;
    });
  }

  readonly property var launchable: entries.filter(e => !e.noDisplay)

  readonly property var byExec: {
    const map = {};
    const rank = e => (e.noDisplay ? 2 : 0) + ((e.command?.length ?? 0) > 1 ? 1 : 0);
    for (const e of entries) {
      const bin = (e.command?.[0] ?? "").split("/").pop().toLowerCase();
      if (bin !== "" && (!map[bin] || rank(e) < rank(map[bin])))
        map[bin] = e;
    }
    return map;
  }

  // steam game shortcuts only run `steam steam://rungameid/<id>`, so key them by that id
  readonly property var bySteamId: {
    const map = {};
    for (const e of entries) {
      const m = (e.command ?? []).join(" ").match(/steam:\/\/rungameid\/(\d+)/);
      if (m)
        map[m[1]] = e;
    }
    return map;
  }

  // last resort for windows whose class matches nothing (e.g. cs2), their title is often the entry name
  readonly property var byName: {
    const map = {};
    for (const e of entries) {
      const name = (e.name ?? "").toLowerCase();
      if (name !== "" && !map[name])
        map[name] = e;
    }
    return map;
  }

  // the desktop entry of an app id, window class or binary name (or window title as a last resort), null if none
  function lookup(appId: string, title: string): DesktopEntry {
    if (!appId || entries.length === 0)
      return null;
    const steamId = appId.match(/^steam_app_(\d+)$/)?.[1];
    return DesktopEntries.heuristicLookup(appId) ?? byExec[appId.toLowerCase()] ?? (steamId ? bySteamId[steamId] : null) ?? (title ? byName[title.toLowerCase()] : null) ?? null;
  }

  // resolves an icon name or path, "" when the theme lacks it and there is no fallback
  function iconPath(icon: string, fallback: string): string {
    if (icon) {
      if (icon.startsWith("/"))
        return `file://${icon}`;
      if (icon.includes("://"))
        return icon;
      const path = Quickshell.iconPath(icon, true);
      if (path !== "")
        return path;
    }
    return fallback ? Quickshell.iconPath(fallback, true) : "";
  }

  function iconFor(appId: string, fallback: string, title: string): string {
    const icon = iconPath(lookup(appId, title)?.icon ?? "", "");
    return icon !== "" ? icon : iconPath(appId, fallback);
  }
}
