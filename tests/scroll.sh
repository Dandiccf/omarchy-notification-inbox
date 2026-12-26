#!/bin/bash
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for item in Commons Ui services; do ln -s "$OMARCHY_PATH/shell/$item" "$work/$item"; done
cp InboxView.qml Model.js "$work/"
cp -r i18n "$work/"
cat > "$work/shell.qml" <<'EOF'
import QtQuick
import Quickshell
import qs.Commons as Commons
ShellRoot {
  Commons.Translations { id: stringsForTest; directory: Qt.resolvedUrl("i18n") }
  QtObject {
    id: backend
    property var request
    function send(data) { request = data }
    property int dismissed: 0
    property var snapshot: ({dnd:"off", rows: Array.from({length: 100}, (_, i) => ({
      app: "App " + Math.floor(i / 3), source: "", key: "k" + i, active: false, unread: false,
      ts: 1700000000 - i, summary: "Test", body: "Body", urgency: 1
    }))})
  }
  FloatingWindow {
    implicitWidth: 480
    implicitHeight: 620
    InboxView {
      id: view
      anchors.centerIn: parent
      width: 448
      height: 588
      strings: stringsForTest
      service: backend
      onDismiss: backend.dismissed++
    }
  }
  Timer {
    property int step: -3
    property var original
    property real before: 0
    property var list
    interval: 180
    running: true
    repeat: true
    onTriggered: {
      if (step < 0) {
        if (step === -3) original = backend.snapshot
        if (step === -1) {
          const footer = view.children[0].children[view.children[0].children.length - 1]
          const buttons = footer.children[1]
          if (buttons.children[3].y !== 0 || buttons.width < buttons.singleRowWidth) {
            console.log("FOOTER FAIL")
            Qt.quit()
            return
          }
          backend.snapshot = original
        } else {
          const rows = original.rows.slice(0, step === -3 ? 9 : 100)
          backend.snapshot = {dnd: "off", rows: rows.map(row => Object.assign({}, row, {unread:true}))}
        }
      } else if (step === 0) {
        list = view.children[0].children.find(child => child instanceof ListView)
        if (view.filter !== "unread" || list.count !== 0) {
          console.log("DEFAULT FILTER FAIL")
          Qt.quit()
          return
        }
        view.filter = "all"
        list.positionViewAtIndex(17, ListView.Beginning)
        list.contentY -= 100
      } else {
        const index = step >= 3 ? 18 : 17
        const item = list.itemAtIndex(index)
        const offset = item ? item.y - list.contentY : -999
        console.log("step", step, "offset", offset, "rows", list.count)
        if (step === 1) before = offset
        else if (Math.abs(offset - before) > 1 || list.count !== [0, 34, 37, 38, 35][step] || item?.modelData.row.app !== "App 17") {
          console.log("SCROLL FAIL")
          Qt.quit()
          return
        }
        if (step === 3 && view.arrivals !== 1) throw Error("Arrival indicator")
        if (step === 2) {
          const incoming = Object.assign({}, backend.snapshot.rows[0], {app: "New", key: "new"})
          backend.snapshot = {dnd: "off", rows: [incoming].concat(backend.snapshot.rows)}
        } else if (step === 4) {
          const incoming = Object.assign({}, backend.snapshot.rows[0], {app: "App 17", key: "more", unread: true})
          view.sortMode = "apps"
          view.activate(index)
          backend.snapshot = {dnd: "off", rows: [incoming].concat(backend.snapshot.rows)}
          const group = view.lines[0]
          if (!view.expanded.includes(group.key) || group.unread !== 1 || view.lines[1].key !== "more") {
            console.log("GROUP FAIL")
            Qt.quit()
            return
          }
          view.send("read", group.items)
          if (backend.request.keys.join(",") !== "more,k51,k52,k53") {
            console.log("SELECTION FAIL")
            Qt.quit()
            return
          }
          view.resetView()
          if (view.filter !== "unread" || view.sortMode !== "time" || list.count !== 1 || view.lines[0].key !== "more") {
            console.log("REOPEN FAIL")
            Qt.quit()
            return
          }
          view.navigateStack(Qt.Key_Right)
          if (backend.dismissed || !view.expanded.includes("more")) throw Error("Details changed window")
          view.navigateStack(Qt.Key_Left)
          view.activate(0)
          if (backend.dismissed || !view.expanded.includes("more")) throw Error("Detail fallback")
          const added = ["first", "second"].map((key,i) => Object.assign({}, incoming, {key,ts:incoming.ts+2-i}))
          backend.snapshot = {rows:added.concat(incoming)}
          if (!view.lines[0].open || !view.lines[3].child || view.selectedKey !== "more") throw Error("Reading interrupted")
          view.resetView()
          view.toggleSearch()
          if (view.filter !== "all") throw Error("Search scope")
          view.toggleSearch()
          if (view.filter !== "unread") throw Error("Restore filter")
          backend.snapshot = {rows:[Object.assign({}, incoming, {key:"latest", app:"Latest",ts:incoming.ts+60})].concat(added,incoming)}
          if (!list.atYBeginning || view.selectedKey !== "latest") throw Error("Newest arrival")
          stop()
          console.log("SCROLL PASS")
          Qt.quit()
          return
        } else {
          view.choose(index)
          view.navigateStack(step === 1 ? Qt.Key_Right : Qt.Key_Left)
        }
      }
      step++
    }
  }
}
EOF
output=$(timeout 6 qs -p "$work/shell.qml" 2>&1)
echo "$output"
if grep -Eq "FAIL|TypeError|ReferenceError|Error: " <<<"$output"; then exit 1; fi
grep -q 'SCROLL PASS' <<<"$output"
