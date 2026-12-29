import Quickshell

// window covering a whole monitor, the bar too, one per screen as the delegate of a Variants
PanelWindow { // qmllint disable uncreatable-type
  required property ShellScreen modelData

  screen: modelData
  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }
  exclusionMode: ExclusionMode.Ignore
}
