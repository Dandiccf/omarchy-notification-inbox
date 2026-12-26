import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: root
  visible: false
  property var shell: null
  property var manifest: null
  property var pluginRegistry: null
  property var barWidgetRegistry: null
  property string omarchyPath: ""
  property var snapshot: null
  readonly property string directory: Quickshell.env("HOME") + "/.local/state/omarchy/notifications/"
  function send(request) {
    if (worker.running) worker.write(JSON.stringify(request) + "\n")
  }

  Process {
    id: worker
    command: ["python3", "-I", decodeURIComponent(String(Qt.resolvedUrl("inbox.py")).replace(/^file:\/\//, ""))]
    stdinEnabled: true
    running: true
    stdout: SplitParser {
      onRead: data => { root.snapshot = JSON.parse(data) }
    }
    onExited: {
      root.snapshot = null
      retry.restart()
    }
  }
  Timer { id: retry; interval: 3000; onTriggered: worker.running = true }
  Timer { id: sync; interval: 80; onTriggered: root.send({action: "refresh"}) }
  Repeater {
    model: ["live", "history", "quiet"]
    delegate: Item {
      id: watcher
      required property string modelData
      FileView {
        path: root.directory + watcher.modelData + ".json"
        printErrors: false
        watchChanges: true
        onFileChanged: {
          reload()
          if (watcher.modelData === "quiet") root.send({action: "quiet"})
          else sync.restart()
        }
      }
    }
  }
}
