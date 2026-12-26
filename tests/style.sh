#!/bin/bash
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for item in Commons Ui services; do ln -s "$OMARCHY_PATH/shell/$item" "$work/$item"; done
cp Inbox.qml InboxView.qml Model.js "$work/"
cp -r i18n "$work/"
cat > "$work/shell.qml" <<'EOF'
import QtQuick
import QtTest 1.2
import Quickshell
import qs.Commons as Commons

ShellRoot {
  Commons.Translations { id: translations; directory: Qt.resolvedUrl("i18n") }
  TestEvent { id: events }
  QtObject {
    id: theme
    property color foreground: "#162943"
    property color barForeground: "#f0d090"
    property color urgent: "#fc3232"
    property color background: "#ffffff"
    property string fontFamily: "monospace"
    property bool vertical: false
    property bool transparent: false
    property int barSize: 28
    property var shell: null
    property string position: vertical ? "left" : "top"
    property bool foregroundAnimationEnabled: false
  }
  QtObject {
    id: backend
    property var snapshot: ({rows: Array.from({length:5}, (_, i) => ({
      app:"App "+i, source:"", key:"k"+i, ts:1700000000-i, body:"Body",
      summary:"Title", unread:true, urgency:1
    }))})
  }
  FloatingWindow {
    implicitWidth: 480
    implicitHeight: 680
    Inbox {
      id: widget
      bar: theme
      service: backend
      manageIpc: false
    }
    InboxView {
      id: view
      y: 50
      width: 448
      height: 588
      strings: translations
      service: backend
    }
  }
  Timer {
    property int step: 0
    interval: 250
    running: true
    repeat: true
    onTriggered: {
      const bell = widget.children.find(c => c.ink !== undefined)
      const list = view.children[0].children.find(c => c instanceof ListView)
      function hover(i) {
        const row = list.itemAtIndex(i)
        events.mouseMove(row, 30, row.height - 15, 5, 0, 0)
      }
      if (step === 0) {
        view.forceActiveFocus()
        hover(2)
      }
      if (step === 1) {
        theme.transparent = true
        view.moveCursor(0, 1)
      }
      if (step === 2) {
        backend.snapshot = {rows:backend.snapshot.rows.map(r => Object.assign({}, r, {urgency:2}))}
        hover(1)
      }
      if (step === 3) {
        theme.vertical = true
        theme.transparent = false
        theme.foreground = "#abcdef"
        backend.snapshot = {rows:[]}
      }
      const want = [theme.foreground, theme.barForeground, theme.urgent, theme.foreground][step]
      if (!Qt.colorEqual(bell.ink, want) || bell.unread !== (step < 3)) throw Error("Wrong bell state")
      if (step < 3) {
        const cursors = []
        for (let i=0; i<list.count; i++) {
          const card = list.itemAtIndex(i)?.children.find(c => c.hasCursor !== undefined)
          if (card?.hasCursor) cursors.push(i)
        }
        if (cursors.length !== 1 || cursors[0] !== [2,3,1][step]) throw Error("Cursor mismatch " + cursors)
      } else {
        stop()
        console.log("STYLE PASS")
        Qt.quit()
      }
      step++
    }
  }
}
EOF
output=$(timeout 6 qs -p "$work/shell.qml" 2>&1) || { echo "$output"; exit 1; }
echo "$output"
grep -q 'STYLE PASS' <<<"$output"
