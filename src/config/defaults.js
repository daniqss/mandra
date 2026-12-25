.pragma library

// what the shell uses for every key settings.json leaves out, see Settings.qml
var settings = {
  // should match the compositor so the bar's corners line up with the windows
  window: {
    gaps: 3,
    border: 2,
    rounding: 10
  },
  fonts: {
    mono: "CaskaydiaCove Nerd Font",
    cjk: "Noto Sans CJK JP",
    icons: "Material Symbols Rounded",
    emoji: "Noto Color Emoji"
  },
  // command prefix the tui launchers (nmtui, btm) run under
  terminal: ["ghostty", "-e"],
  // unicode emoji-test.txt the emoji menu is built from, empty uses $QS_EMOJI_DATA
  emojiData: "",
  // material colors json (see the readme for its keys), empty uses colors.json in the data dir
  colorsFile: "",
  // image drawn as the wallpaper on every screen, empty draws none and leaves it to another program
  wallpaper: ""
};
