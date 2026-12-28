pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import qs.config

// draws Settings.wallpaper behind everything on every screen, fading between images
// when it changes. gifs and webps play. with no wallpaper set there are no windows
// at all, so another wallpaper program can do the job instead. it only comes from
// settings.json, change it there (with nix, `programs.mandra.settings.wallpaper`)
//
// ipc:
// - mandra ipc call wallpaper get  the wallpaper in use
Scope {
  id: root

  // file url for the wallpaper, with every path segment escaped so spaces, # or ? survive
  readonly property string source: Settings.wallpaper === "" ? "" : "file://" + Settings.wallpaper.split("/").map(encodeURIComponent).join("/")

  IpcHandler {
    target: "wallpaper"

    function get(): string {
      return Settings.wallpaper;
    }
  }

  // one of the two layers the wallpaper fades between. animated formats need AnimatedImage
  // to play, everything else goes through Image, which can decode at the screen's size
  component Picture: Loader {
    id: picture

    // the url this layer was asked to load, Image.source may come back normalised
    property string wanted: ""
    property size decodeSize
    readonly property bool animated: /\.(gif|webp)$/i.test(wanted)
    readonly property int imageStatus: item ? (item as Image).status : Image.Null

    anchors.fill: parent
    opacity: 0
    // an empty layer holds no image at all
    active: wanted !== ""
    sourceComponent: animated ? movie : still

    Component {
      id: still

      Image {
        source: picture.wanted
        asynchronous: true
        // nothing else shows the image, and a file rewritten in place should load again
        cache: false
        fillMode: Image.PreserveAspectCrop
        // decoded at the screen's size instead of the file's, which saves a lot of memory on big images
        sourceSize: picture.decodeSize
      }
    }

    Component {
      id: movie

      AnimatedImage {
        source: picture.wanted
        asynchronous: true
        cache: false
        fillMode: Image.PreserveAspectCrop
      }
    }
  }

  Variants {
    model: root.source !== "" ? Quickshell.screens : []

    PanelWindow { // qmllint disable uncreatable-type
      id: window

      required property ShellScreen modelData

      screen: modelData
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      // under the bar too, and taking no space from anyone
      exclusionMode: ExclusionMode.Ignore
      color: Colors.background

      WlrLayershell.layer: WlrLayer.Background
      WlrLayershell.namespace: "quickshell:wallpaper"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      // clicks fall through to the compositor
      mask: Region {}

      Item {
        id: stack

        // the image on top, the other one loads the next wallpaper underneath
        property Picture front: null
        readonly property string source: root.source
        readonly property size decodeSize: Qt.size(window.modelData.width * window.modelData.devicePixelRatio, window.modelData.height * window.modelData.devicePixelRatio)

        function load(): void {
          if (source === "" || front?.wanted === source)
            return;
          const back = front === first ? second : first;
          if (back.wanted === source && back.imageStatus === Image.Ready)
            show(back);
          else
            back.wanted = source;
        }

        function loaded(image: Picture): void {
          if (image.imageStatus === Image.Ready && image.wanted === source)
            show(image);
          else if (image.imageStatus === Image.Error)
            console.warn(`mandra: can't load wallpaper ${image.wanted}`);
        }

        // puts the image on top and fades it in over the old one
        function show(image: Picture): void {
          if (image === front)
            return;
          if (front)
            front.z = 0;
          fade.old = front;
          front = image;
          image.z = 1;
          fade.target = image;
          fade.restart();
        }

        anchors.fill: parent
        onSourceChanged: load()
        Component.onCompleted: load()

        Picture {
          id: first

          decodeSize: stack.decodeSize
          onImageStatusChanged: stack.loaded(this)
        }

        Picture {
          id: second

          decodeSize: stack.decodeSize
          onImageStatusChanged: stack.loaded(this)
        }

        NumberAnimation {
          id: fade

          property Picture old: null

          property: "opacity"
          from: 0
          to: 1
          duration: 400
          easing.type: Easing.InOutQuad
          // the old image is covered now, let go of it unless it's already loading the next one
          onFinished: {
            if (old && old !== stack.front && old.wanted !== stack.source)
              old.wanted = "";
          }
        }
      }
    }
  }
}
