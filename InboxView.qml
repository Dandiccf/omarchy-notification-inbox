import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

Rectangle {
  id: view
  required property var service
  required property var strings
  signal dismiss()
  readonly property var stateData: service?.snapshot
  readonly property color ink: Commons.Color.popups.text
  readonly property color tone: Commons.Color.popups.background
  readonly property int gap: Style.space(width < Style.space(380) ? 4 : 7)
  color: Qt.rgba(tone.r, tone.g, tone.b, 1)
  property string filter: "all"
  property bool settingsOpen: false
  property string confirm: ""
  property var expanded: []
  property string selectedKey: ""
  readonly property var rows: (stateData?.rows || []).map(row => {
    if (row.summary !== "Verification notification" || row.body !== "[redacted]") return row
    return Object.assign({}, row, {summary: strings.t("verification"), body: strings.t("redacted")})
  })
  readonly property var lines: Model.groups(rows, filter, search.text, expanded)
  readonly property var matches: lines.filter(line => !line.child).reduce((items, line) => items.concat(line.items), [])
  function tint(alpha) { return Qt.rgba(ink.r, ink.g, ink.b, alpha) }
  function number(value) { return Commons.I18n.formatNumber(value) }
  function count(key, n) { return strings.tn(key, n).arg(number(n)) }
  function send(action, items) {
    service.send({action, keys: items.map(item => action === "hide" ? item.token : item.key)})
  }
  function resetView() {
    search.clear()
    filter = "all"
    expanded = []
    confirm = ""
    settingsOpen = false
    selectedKey = ""
    list.positionViewAtBeginning()
  }
  function choose(index) {
    if (!lines.length) return
    list.currentIndex = Math.max(0, Math.min(index, lines.length - 1))
    selectedKey = lines[list.currentIndex].key
    list.positionViewAtIndex(list.currentIndex, ListView.Contain)
  }
  function activate(index) {
    if (!lines[index]) return
    choose(index)
    list.forceActiveFocus()
    const line = lines[index]
    const open = expanded.includes(line.key)
    expanded = open ? expanded.filter(k => k !== line.key) : expanded.concat(line.key)
    if (!open && line.items.length === 1 && line.row.unread) send("read", line.items)
  }
  function glyph(row) {
    if (row.urgency === 2) return "󰀪"
    const app = row.app.toLowerCase()
    if (/mail|thunderbird/.test(app)) return "󰇮"
    if (/calendar/.test(app)) return "󰃭"
    if (/file|download/.test(app)) return "󰉋"
    if (/slack|signal|telegram/.test(app)) return "󰍡"
    return "󰂚"
  }
  function windowFor(row) {
    if (!row.app || row.source && row.source !== row.app) return null
    const windows = ToplevelManager.toplevels.values.filter(w => w.appId && w.appId.toLowerCase() === row.app.toLowerCase())
    return windows.length === 1 ? windows[0] : null
  }
  onLinesChanged: Qt.callLater(restoreSelection)
  function restoreSelection() {
    const index = lines.findIndex(line => line.key === selectedKey)
    if (index >= 0) {
      list.currentIndex = index
      if (list.activeFocus) list.positionViewAtIndex(index, ListView.Contain)
    } else if (lines.length) {
      list.currentIndex = 0
      selectedKey = lines[0].key
    }
  }
  Keys.onPressed: event => {
    if (event.key === Qt.Key_Escape) {
      if (confirm) confirm = ""
      else if (settingsOpen) settingsOpen = false
      else if (search.activeFocus || search.text) {
        search.clear()
        list.forceActiveFocus()
      } else dismiss()
    } else if (event.key === Qt.Key_F && event.modifiers & Qt.ControlModifier) {
      settingsOpen = false
      search.forceActiveFocus()
    } else if (!settingsOpen && (event.key === Qt.Key_Down || event.key === Qt.Key_Up)) {
      list.forceActiveFocus()
      choose(list.currentIndex + (event.key === Qt.Key_Down ? 1 : -1))
    } else if (!settingsOpen && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
      activate(list.currentIndex)
    } else return
    event.accepted = true
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: view.ink
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }
  component Action: Button {
    focusable: true
    bordered: true
    fontSize: Style.font.bodySmall
    horizontalPadding: Style.space(6)
    verticalPadding: Style.space(5)
  }
  component Actions: Flow {
    required property var items
    spacing: view.gap
    Action {
      text: view.strings.t("read").arg(view.number(parent.items.length))
      enabled: parent.items.some(item => item.unread)
      onClicked: view.send("read", parent.items)
    }
    Action {
      text: view.strings.t("hide").arg(view.number(parent.items.length))
      onClicked: view.send("hide", parent.items)
    }
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: view.gap
    Flow {
      Layout.fillWidth: true
      spacing: view.gap
      Label {
        width: Math.max(implicitWidth, parent.width - quietButton.width - gear.width - 2 * view.gap)
        height: quietButton.height
        verticalAlignment: Text.AlignVCenter
        text: view.strings.t("title")
        font.pixelSize: Style.font.title
        font.bold: true
      }
      Action {
        id: quietButton
        text: view.strings.t("quiet") + " · " + view.strings.t(view.stateData?.dnd || "unknown")
        selected: view.stateData?.dnd === "on"
        enabled: !!view.stateData?.dnd
        onClicked: view.service.send({action: "dnd", value: selected ? "off" : "on"})
      }
      Action {
        id: gear
        text: "󰒓"
        tooltipText: view.strings.t("settings")
        selected: view.settingsOpen
        onClicked: {
          view.settingsOpen = !view.settingsOpen
          view.confirm = ""
        }
      }
    }
    Label {
      visible: !view.stateData || !!view.stateData.error
      Layout.fillWidth: true
      wrapMode: Text.Wrap
      text: view.strings.t("error")
    }
    ColumnLayout {
      visible: view.settingsOpen
      Layout.fillWidth: true
      spacing: view.gap
      Label { text: view.strings.t("archive"); font.bold: true }
      Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: view.strings.t("privacy") }
      Flow {
        Layout.fillWidth: true
        spacing: view.gap
        visible: !!view.stateData && !view.confirm
        Action {
          visible: !view.stateData?.enabled
          text: view.strings.t("enable")
          onClicked: view.service.send({action: "enable"})
        }
        Action {
          visible: !!view.stateData?.enabled
          text: view.count("days", view.stateData?.days || 7)
          onClicked: {
            const values = [1, 3, 7, 14, 30]
            view.service.send({action: "settings", days: values[(values.indexOf(view.stateData.days) + 1) % values.length]})
          }
        }
        Action {
          visible: !!view.stateData?.enabled
          text: view.strings.t("limit").arg(view.number(view.stateData?.limit || 500))
          onClicked: {
            const values = [50, 100, 250, 500]
            view.service.send({action: "settings", limit: values[(values.indexOf(view.stateData.limit) + 1) % values.length]})
          }
        }
        Action {
          visible: !!view.stateData?.enabled
          text: view.strings.t("clear")
          onClicked: view.confirm = "clear"
        }
        Action {
          visible: !!view.stateData?.enabled
          text: view.strings.t("disable")
          onClicked: view.confirm = "disable"
        }
      }
      Flow {
        Layout.fillWidth: true
        spacing: view.gap
        visible: !!view.confirm
        Label { text: view.strings.t("confirm") }
        Action { text: view.strings.t("cancel"); onClicked: view.confirm = "" }
        Action {
          text: view.strings.t("yes")
          onClicked: {
            view.service.send({action: view.confirm})
            view.confirm = ""
          }
        }
      }
    }
    Rectangle {
      Layout.fillWidth: true
      implicitHeight: Style.space(34)
      color: "transparent"
      radius: Style.cornerRadius
      border.color: search.activeFocus ? Commons.Color.accent : view.tint(0.3)
      TextInput {
        id: search
        anchors.fill: parent
        anchors.margins: view.gap
        clip: true
        activeFocusOnTab: true
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        verticalAlignment: TextInput.AlignVCenter
        color: view.ink
        maximumLength: 160
        Label {
          anchors.verticalCenter: parent.verticalCenter
          visible: !search.text && !search.activeFocus
          opacity: 0.75
          text: view.strings.t("search")
        }
      }
    }
    Flow {
      Layout.fillWidth: true
      spacing: view.gap
      Repeater {
        model: ["all", "unread", "active"]
        Action {
          required property string modelData
          selected: view.filter === modelData
          text: view.strings.t(modelData)
          onClicked: view.filter = modelData
        }
      }
      Actions { items: view.matches; visible: items.length > 0; width: Math.min(view.width, children[0].implicitWidth + children[1].implicitWidth + view.gap) }
    }
    ListView {
      id: list
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      activeFocusOnTab: true
      keyNavigationEnabled: false
      spacing: view.gap
      model: view.lines
      boundsBehavior: Flickable.StopAtBounds
      Label { anchors.centerIn: parent; visible: !list.count; text: view.strings.t("empty") }
      delegate: Column {
        id: line
        required property int index
        required property var modelData
        readonly property var row: modelData.row
        readonly property bool group: modelData.items.length > 1
        readonly property bool showing: view.expanded.includes(modelData.key)
        readonly property var appWindow: showing && !group ? view.windowFor(row) : null
        width: list.width
        spacing: view.gap
        Label {
          visible: line.index === 0 || view.lines[line.index - 1]?.row.active !== line.row.active
          text: view.strings.t(line.row.active ? "active" : "history")
          font.bold: true
          opacity: 0.8
        }
        Rectangle {
          width: parent.width - (line.modelData.child ? Style.space(16) : 0)
          anchors.right: parent.right
          height: content.implicitHeight + 2 * view.gap
          radius: Style.cornerRadius
          color: view.tint(mouse.containsMouse ? 0.11 : 0.045)
          border.color: list.currentIndex === line.index && (list.activeFocus || view.activeFocus) ? Commons.Color.accent : view.tint(0.16)
          MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: view.activate(line.index)
          }
          Column {
            id: content
            x: view.gap
            y: view.gap
            width: parent.width - 2 * view.gap
            spacing: Style.space(3)
            RowLayout {
              width: parent.width
              Label { text: view.glyph(line.row); font.pixelSize: Style.font.icon }
              Label {
                Layout.fillWidth: true
                text: (line.modelData.items.some(item => item.unread) ? "● " : "") + (line.row.source || line.row.app || view.strings.t("title"))
                font.pixelSize: Style.font.bodySmall
              }
              Label {
                text: line.group ? view.count("items", line.modelData.items.length) + (line.showing ? " 󰅃" : " 󰅀") : line.row.urgency === 2 ? "! " + view.strings.t("critical") : ""
                font.bold: true
              }
              Label {
                text: new Date(line.row.ts * 1000).toLocaleString(Qt.locale(Commons.I18n.formatLocale), "dd MMM HH:mm")
                font.pixelSize: Style.font.bodySmall
                opacity: 0.75
              }
            }
            Label {
              width: parent.width
              font.bold: true
              text: line.row.summary
              wrapMode: line.showing ? Text.Wrap : Text.NoWrap
            }
            Label {
              width: parent.width
              visible: !!text
              opacity: 0.85
              text: line.row.body
              wrapMode: line.showing && !line.group ? Text.Wrap : Text.NoWrap
              maximumLineCount: line.showing && !line.group ? 4096 : 1
            }
            Actions { width: parent.width; visible: line.showing; items: line.modelData.items }
            Action {
              visible: !!line.appWindow
              text: view.strings.t("app")
              onClicked: {
                const target = view.windowFor(line.row)
                if (target) { view.dismiss(); target.activate() }
              }
            }
          }
        }
      }
    }
    RowLayout {
      Layout.fillWidth: true
      Label { Layout.fillWidth: true; text: view.count("items", view.matches.length) }
      Action {
        visible: !!view.stateData?.undo
        text: view.strings.t("undo")
        onClicked: view.service.send({action: "undo"})
      }
    }
  }
}
