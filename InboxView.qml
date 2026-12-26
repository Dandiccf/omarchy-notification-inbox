import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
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
  readonly property int gap: width < Style.space(380) ? Style.spacing.labelGap : Style.spacing.rowGap
  color: Qt.rgba(tone.r, tone.g, tone.b, 1)
  property string filter: "unread"
  property string sortMode: "time"
  readonly property bool byApp: sortMode === "apps" && !search.text.trim()
  onFilterChanged: resetPosition()
  onSortModeChanged: resetPosition()
  function resetPosition() {
    arrivals = 0
    expanded = []
    selectedKey = ""
    if (list) {
      if (lines.length) choose(0)
      list.positionViewAtBeginning()
    }
  }
  property double now: Date.now() / 1000
  Timer {
    running: view.visible
    repeat: true
    interval: 10000
    onTriggered: view.now = Date.now() / 1000
  }
  onRowsChanged: now = Date.now() / 1000
  function dateLabel(row) {
    const date = new Date(row.ts * 1000)
    if (date.toDateString() === new Date(now * 1000).toDateString()) return strings.t("today")
    return date.toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), "ddd, d MMM yyyy")
  }
  function timeLabel(items) {
    const locale = Qt.locale(Commons.I18n.formatLocale)
    const newest = new Date(items[0].ts * 1000)
    if (byApp) return newest.toLocaleString(locale, "dd MMM HH:mm")
    const age = Model.relativeAge(items[0].ts, now)
    if (age) return age.value ? strings.t(age.key).arg(number(age.value)) : strings.t(age.key)
    const end = newest.toLocaleString(locale, "HH:mm")
    if (items.length === 1) return end
    const start = new Date(items[items.length - 1].ts * 1000).toLocaleString(locale, "HH:mm")
    return start === end ? end : start + "–" + end
  }
  property bool settingsOpen: false
  property bool searching: false
  property string previousFilter: "unread"
  property int arrivals: 0
  property var knownKeys: null
  property var pending: null
  readonly property bool compact: !settingsOpen && !searching && filter === "unread" && !lines.length && !!stateData && !stateData.error
  readonly property var windows: Hyprland.toplevels.values.map(w => w.lastIpcObject).filter(w => w && /^0x[0-9a-f]+$/i.test(w.address))
  function hasLumiRef(row) {
    return typeof row.lumiRef === "string" && /^[0-9a-f]{32}$/.test(row.lumiRef)
  }
  function targetFor(row) {
    return row.screenshot || row.app.toLowerCase() === "omasnap" ? null : Model.windowFor(row, windows)
  }
  readonly property int unreadCount: rows.filter(row => row.unread).length
  function toggleSearch() {
    searching = !searching
    if (searching) {
      previousFilter = filter
      filter = "all"
      search.forceActiveFocus()
    } else {
      search.clear()
      filter = previousFilter
      list.forceActiveFocus()
    }
  }
  property string confirm: ""
  property var expanded: []
  property string selectedKey: ""
  property string revealScreenshot: ""
  readonly property var rows: (stateData?.rows || []).map(row => {
    if (row.summary !== "Verification notification" || row.body !== "[redacted]") return row
    return Object.assign({}, row, {summary: strings.t("verification"), body: strings.t("redacted")})
  })
  readonly property var lines: Model.groups(rows, filter, search.text, expanded, sortMode)
  readonly property var matches: lines.filter(line => !line.child).reduce((items, line) => items.concat(line.items), [])
  function number(value) { return Commons.I18n.formatNumber(value) }
  function count(key, n) { return strings.tn(key, n).arg(number(n)) }
  function send(action, items) {
    service.send({action, keys: items.map(item => item.key)})
  }
  function resetView() {
    arrivals = 0
    pointerCursor = false
    now = Date.now() / 1000
    searching = false
    search.clear()
    filter = "unread"
    sortMode = "time"
    expanded = []
    confirm = ""
    settingsOpen = false
    selectedKey = ""
    revealScreenshot = ""
    list.positionViewAtBeginning()
  }
  property bool pointerCursor: false
  property point lastPointer: Qt.point(-1, -1)
  function hoverRow(index, position) {
    if (lastPointer.x === position.x && lastPointer.y === position.y) return
    lastPointer = position
    if (list.moving || index < 0 || !lines[index]) return
    pointerCursor = true
    list.currentIndex = index
    selectedKey = lines[index].key
  }
  function choose(index) {
    pointerCursor = false
    if (!lines.length) return
    list.currentIndex = Math.max(0, Math.min(index, lines.length - 1))
    selectedKey = lines[list.currentIndex].key
    list.positionViewAtIndex(list.currentIndex, ListView.Contain)
  }
  function revealSelected(key) {
    if (selectedKey !== key || !expanded.includes(key)) return
    list.forceLayout()
    const item = list.itemAtIndex(list.currentIndex)
    if (item && item.height > list.height) list.positionViewAtIndex(list.currentIndex, ListView.Beginning)
    else list.positionViewAtIndex(list.currentIndex, ListView.Contain)
  }
  function activate(index) {
    const line = lines[index]
    if (!line) return
    const row = line.row
    if (line.items.length === 1 && !row.screenshot && row.app.toLowerCase() !== "omasnap") {
      if (hasLumiRef(row)) {
        const ref = row.lumiRef
        if (row.unread) send("read", line.items)
        dismiss()
        Quickshell.execDetached(["lumi", "--open-message-ref", ref])
        return
      }
      const target = targetFor(row)
      if (target) {
        if (row.unread) send("read", line.items)
        const address = target.address
        dismiss()
        Hyprland.dispatch('hl.dsp.focus({window = hl.get_window("address:' + address + '")})')
        return
      }
    }
    toggleDetails(index)
  }
  function toggleDetails(index) {
    if (!lines[index]) return
    const line = lines[index]
    selectedKey = line.key
    list.forceActiveFocus()
    const open = line.open || expanded.includes(line.key)
    revealScreenshot = !open && line.items.length === 1 && line.row.screenshot ? line.key : ""
    if (open) {
      const closing = new Set(line.items.map(item => item.key))
      closing.add(line.key)
      expanded = expanded.filter(key => !closing.has(key))
    } else expanded = expanded.concat(line.key)
    if (!open) Qt.callLater(view.revealSelected, line.key)
    if (!open && line.items.length === 1 && line.row.unread) send("read", line.items)
  }
  function glyph(row) {
    if (row.urgency === 2) return "󰀪"
    const app = row.app.toLowerCase()
    if (app === "omasnap") return "󰄀"
    if (/mail|thunderbird/.test(app)) return "󰇮"
    if (/calendar/.test(app)) return "󰃭"
    if (/file|download/.test(app)) return "󰉋"
    if (/slack|signal|telegram/.test(app)) return "󰍡"
    return "󰂚"
  }
  onLinesChanged: if (list && list.model) syncList()
  Component.onCompleted: syncList()

  function syncList() {
    // Capture the header before Qt discards the old delegates. A read receipt
    // or a new message can replace the model again just after a click.
    const previous = list.model || []
    // Compare the unfiltered data, so switching filters cannot fake arrivals.
    const follow = list.atYBeginning && !expanded.length
    let incoming = 0
    for (const line of lines) {
      if (line.child || !knownKeys) continue
      for (const row of line.items) {
        if (!knownKeys.has(row.key)) incoming++
      }
    }
    knownKeys = new Set(rows.map(row => row.key))
    if (incoming && !follow && !byApp && !searching && !stateData?.undo) arrivals += incoming
    let anchor = previous.findIndex(line => line.key === selectedKey)
    let item = list.itemAtIndex(anchor)
    if (!item || item.y + item.height <= list.contentY || item.y >= list.contentY + list.height) {
      anchor = list.indexAt(1, list.contentY + list.spacing + 1)
      item = list.itemAtIndex(anchor)
    }
    const offset = item ? item.y - list.contentY : 0
    // A group can shrink to a single message after a read or hide action.
    function locate(key) {
      const exact = lines.findIndex(line => line.key === key)
      if (exact >= 0) return exact
      const old = previous.find(line => line.key === key)
      if (!old) return -1
      const keys = new Set(old.items.map(entry => entry.key))
      return lines.findIndex(line => line.items.some(entry => keys.has(entry.key)))
    }
    let target = item ? locate(previous[anchor].key) : -1
    if (target < 0 && item && lines.length) target = Math.min(anchor, lines.length - 1)
    const selected = locate(selectedKey)
    list.model = lines
    list.forceLayout()
    if (!lines.length) { arrivals = 0; return }
    list.currentIndex = selected >= 0 ? selected : Math.max(0, target)
    selectedKey = lines[list.currentIndex].key
    if (follow && incoming && !byApp) {
      choose(0)
      list.positionViewAtBeginning()
      arrivals = 0
      return
    }
    if (target < 0) {
      list.positionViewAtBeginning()
      return
    }
    list.positionViewAtIndex(target, ListView.Beginning)
    const header = list.itemAtIndex(target)
    if (header) {
      list.contentY = header.y - offset
      list.returnToBounds()
    }
  }
  function toggleSettings() {
    confirm = ""
    settingsOpen = !settingsOpen
    if (settingsOpen) heightSwitch.forceActiveFocus()
    else if (searching) search.forceActiveFocus()
    else list.forceActiveFocus()
  }
  function navigateStack(key) {
    let index = list.currentIndex
    const line = lines[index]
    if (!line) return
    const open = line.open || expanded.includes(line.key)
    if (key === Qt.Key_Right) {
      if (!open) toggleDetails(index)
      else if (line.items.length > 1) choose(index + 1)
    } else if (open) {
      toggleDetails(index)
    } else if (line.child) {
      while (index > 0 && lines[index].child) index--
      choose(index)
    }
  }
  function escapePanel() {
    if (confirm) { confirm = ""; heightSwitch.forceActiveFocus() }
    else if (settingsOpen) toggleSettings()
    else if (searching) toggleSearch()
    else dismiss()
  }
  function moveCursor(dx, dy) {
    list.forceActiveFocus()
    if (dy) choose(list.currentIndex + dy)
    else navigateStack(dx > 0 ? Qt.Key_Right : Qt.Key_Left)
  }
  // Delegate standard panel navigation. Keep editor keys and native controls
  // local, then handle inbox-specific shortcuts and paging here.
  Keys.forwardTo: [navigation]
  Keys.onPressed: event => {
    const key = Util.readingKey(event)
    const ctrl = event.modifiers & Qt.ControlModifier
    if (event.key === Qt.Key_Escape) {
      escapePanel()
    } else if (ctrl && key === Qt.Key_C && list.activeFocus && lines[list.currentIndex]?.row.screenshot
               && lines[list.currentIndex].items.length === 1 && expanded.includes(lines[list.currentIndex].key)) {
      service.send({action: "copyScreenshot", key: lines[list.currentIndex].key})
    } else if (ctrl && key === Qt.Key_Comma) {
      toggleSettings()
    } else if (settingsOpen) return
    else if (!search.activeFocus && [Qt.Key_Home, Qt.Key_End, Qt.Key_PageUp, Qt.Key_PageDown].includes(key)) {
      list.forceActiveFocus()
      if (key === Qt.Key_Home || key === Qt.Key_End) {
        choose(key === Qt.Key_Home ? 0 : lines.length - 1)
        if (key === Qt.Key_Home) { list.positionViewAtBeginning(); arrivals = 0 }
        else list.positionViewAtEnd()
      } else {
        const amount = list.height * (key === Qt.Key_PageUp ? -0.85 : 0.85)
        list.contentY = Math.max(list.originY, Math.min(list.originY + list.contentHeight - list.height, list.contentY + amount))
        const index = list.indexAt(1, list.contentY + list.spacing + 1)
        if (index >= 0) {
          list.currentIndex = index
          selectedKey = lines[index].key
        }
      }
    } else if (ctrl && key === Qt.Key_G && !search.text.trim()) {
      sortMode = byApp ? "time" : "apps"
    } else if (ctrl && key >= Qt.Key_1 && key <= Qt.Key_3) {
      filter = ["all", "unread", "active"][key - Qt.Key_1]
    } else if (ctrl && key === Qt.Key_F) {
      if (!searching) toggleSearch()
      else search.forceActiveFocus()
    } else if (search.activeFocus && (key === Qt.Key_Down || key === Qt.Key_Up)) {
      list.forceActiveFocus()
      choose(key === Qt.Key_Down ? 0 : lines.length - 1)
    } else if (search.activeFocus && (key === Qt.Key_Return || key === Qt.Key_Enter)) {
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
    foreground: view.ink
  }
  component Tool: Action {
    bordered: false
    horizontalPadding: view.width < Style.space(420) ? Style.spacing.labelGap : Style.spacing.controlGap
  }
  component Actions: Flow {
    required property var items
    property bool single: false
    property string screenshotKey: ""
    readonly property var unreadItems: items.filter(item => item.unread)
    // A wrapped Flow reports the width of its widest row. Measure both
    // controls independently so a longer counter cannot lock it into two rows.
    readonly property int singleRowWidth: Math.ceil(hideButton.implicitWidth
      + (unreadItems.length ? readButton.implicitWidth + spacing : 0))
    spacing: view.gap
    Action {
      id: readButton
      text: view.strings.t("read").arg(view.number(parent.unreadItems.length))
      visible: parent.unreadItems.length > 0
      onClicked: view.send("read", parent.unreadItems)
    }
    Action {
      visible: !!parent.screenshotKey
      readonly property var result: view.service?.copyResult
      text: view.strings.t(result?.key === parent.screenshotKey
        ? (result.ok ? "copied" : "copyFailed") : "copyImage")
      tooltipText: view.strings.t("copyImage") + " (Ctrl+C)"
      onClicked: view.service.send({action: "copyScreenshot", key: parent.screenshotKey})
    }
    Action {
      visible: parent.single && !parent.unreadItems.length
      text: view.strings.t("markUnread")
      onClicked: view.send("unread", parent.items)
    }
    Action {
      id: hideButton
      text: parent.items.length === 1 ? view.strings.t("hideOne")
        : view.strings.t("hide").arg(view.number(parent.items.length))
      onClicked: view.send("hide", parent.items)
    }
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: view.gap
    Flow {
      visible: !view.settingsOpen
      Layout.fillWidth: true
      spacing: view.gap
      Row {
        id: filters
        Repeater {
          model: ["all", "unread", "active"]
          Tool {
            required property string modelData
            selected: view.filter === modelData
            readonly property bool activeFilter: modelData === "active"
            iconText: activeFilter ? "󰈶" : ""
            tooltipText: activeFilter ? view.strings.t("activeHint") : ""
            text: activeFilter && !selected ? "" : modelData === "unread" && view.unreadCount
              ? view.strings.t("unreadTab").arg(view.number(view.unreadCount))
              : view.strings.t(modelData)
            onClicked: view.filter = modelData
          }
        }
      }
      Row {
        leftPadding: Math.max(0, view.width - filters.width - view.gap - tools.width)
        Row {
          id: tools
          Repeater {
            model: ["time", "apps"]
            Tool {
              required property string modelData
              visible: !search.text.trim()
              text: view.strings.t(modelData)
              readonly property string hint: modelData === "time" ? "switchTime" : "switchApps"
              tooltipText: view.strings.t(hint) + " (Ctrl+G)"
              selected: view.sortMode === modelData
              onClicked: view.sortMode = modelData
            }
          }
          Tool {
            iconText: view.searching ? "󰅖" : "󰍉"
            tooltipText: view.strings.t(view.searching ? "closeSearch" : "search") + (view.searching ? " (Esc)" : " (Ctrl+F)")
            selected: view.searching
            onClicked: view.toggleSearch()
          }
          Tool {
            iconText: selected ? "󰂛" : "󰂚"
            tooltipText: view.strings.t("quiet") + " · " + view.strings.t(view.stateData?.dnd || "unknown")
            selected: view.stateData?.dnd === "on"
            enabled: !!view.stateData?.dnd
            onClicked: view.service.send({action: "dnd", value: selected ? "off" : "on"})
          }
          Tool {
            iconText: "󰒓"
            tooltipText: view.strings.t("settings") + " (Ctrl+,)"
            selected: view.settingsOpen
            onClicked: view.toggleSettings()
          }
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
      PanelHero {
        Layout.fillWidth: true
        foreground: view.ink
        title: view.strings.t("settings")
        iconComponent: Tool {
          iconText: Commons.I18n.rightToLeft ? "→" : "←"
          tooltipText: view.strings.t("back") + " (Esc)"
          onClicked: view.toggleSettings()
        }
      }
      Toggle {
        id: heightSwitch
        Layout.fillWidth: true
        label: view.strings.t("fullHeight")
        foreground: view.ink
        enabled: !!view.stateData
        checked: !!view.stateData?.fullHeight
        onClicked: view.service.send({action: "settings", fullHeight: !checked})
      }
      Label { text: view.strings.t("archive"); font.bold: true }
      Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: view.strings.t("privacy") }
      Action {
        visible: !!view.stateData && !view.stateData.enabled
        text: view.strings.t("enable")
        onClicked: view.service.send({action: "enable"})
      }
      Repeater {
        model: ["days", "limit"]
        Column {
          id: option
          required property string modelData
          readonly property bool days: modelData === "days"
          visible: !!view.stateData?.enabled && !view.confirm
          Layout.fillWidth: true
          spacing: view.gap
          Label { text: view.strings.t(option.days ? "retention" : "maximum") }
          Flow {
            width: parent.width
            spacing: view.gap
            Repeater {
              model: option.days ? [1,3,7,14,30] : [50,100,250,500]
              Tool {
                required property int modelData
                text: view.number(modelData)
                selected: view.stateData?.[option.modelData] === modelData
                onClicked: {
                  const request = {action:"settings", [option.modelData]: modelData}
                  if (modelData < view.stateData[option.modelData]) {
                    view.pending = request
                    view.confirm = "settings"
                    cancel.forceActiveFocus()
                  } else view.service.send(request)
                }
              }
            }
          }
        }
      }
      Flow {
        Layout.fillWidth: true
        spacing: view.gap
        visible: !!view.stateData?.enabled && !view.confirm
        Repeater {
          model: ["clear", "disable"]
          Action {
            required property string modelData
            text: view.strings.t(modelData)
            onClicked: { view.confirm = modelData; cancel.forceActiveFocus() }
          }
        }
      }
      Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        visible: !!view.confirm
        text: view.confirm === "settings" ? view.strings.t("reduce").arg(view.pending?.days
          ? view.count("days", view.pending.days) : view.strings.t("limit").arg(view.number(view.pending?.limit || 0)))
          : view.strings.t("confirm")
      }
      Row {
        spacing: view.gap
        visible: !!view.confirm
        Action { id: cancel; text: view.strings.t("cancel"); onClicked: {view.confirm = ""; heightSwitch.forceActiveFocus()} }
        Action {
          text: view.strings.t(view.confirm === "settings" ? "apply" : "yes")
          onClicked: {
            view.service.send(view.confirm === "settings" ? Object.assign({}, view.pending, {confirmed:true}) : {action:view.confirm})
            view.confirm = ""
            heightSwitch.forceActiveFocus()
          }
        }
      }
      Item { Layout.fillHeight: true }
    }
    TextField {
      id: search
      visible: view.searching && !view.settingsOpen
      Layout.fillWidth: true
      foreground: view.ink
      placeholderText: view.strings.t("search")
      onTextChanged: view.resetPosition()
      maximumLength: 160
      activeFocusOnTab: true
    }
    Tool {
      visible: view.arrivals > 0 && !view.settingsOpen && !!view.lines.length
      Layout.alignment: Qt.AlignHCenter
      text: "↑ " + view.strings.t("allNew").arg(view.number(view.arrivals))
      onClicked: { view.choose(0); list.positionViewAtBeginning(); view.arrivals = 0; list.forceActiveFocus() }
    }
    ListView {
      visible: !view.settingsOpen
      onMovementEnded: if (atYBeginning) view.arrivals = 0
      id: list
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      activeFocusOnTab: true
      keyNavigationEnabled: false
      highlightMoveDuration: 0
      spacing: view.gap
      boundsBehavior: Flickable.StopAtBounds
      Column {
        anchors.centerIn: parent
        visible: !list.count && !!view.stateData && !view.stateData.error
        spacing: view.gap
        readonly property bool caughtUp: view.filter === "unread" && !search.text.trim()
        Label {
          anchors.horizontalCenter: parent.horizontalCenter
          visible: parent.caughtUp
          font.pixelSize: Style.font.icon * 1.6
          opacity: 0.6
          text: "󰂚"
        }
        Label {
          anchors.horizontalCenter: parent.horizontalCenter
          text: view.strings.t(parent.caughtUp ? "caughtUp" : "empty")
        }
        Action {
          anchors.horizontalCenter: parent.horizontalCenter
          visible: parent.caughtUp && view.rows.length > 0
          text: view.strings.t("showAll")
          onClicked: {
            view.filter = "all"
            list.forceActiveFocus()
          }
        }
      }
      delegate: Column {
        id: line
        required property int index
        required property var modelData
        readonly property var row: modelData.row
        readonly property bool unread: modelData.unread > 0
        readonly property bool group: modelData.items.length > 1
        readonly property bool showing: !!modelData.open || view.expanded.includes(modelData.key)
        readonly property int activeCount: modelData.items.filter(item => item.active).length
        readonly property bool actionable: !group && (view.hasLumiRef(row) || !!view.targetFor(row))
        width: list.width
        spacing: view.gap
        Label {
          readonly property var previous: list.model[line.index - 1]
          visible: line.index === 0 || (view.byApp ? previous?.row.active !== line.row.active : previous?.day !== line.modelData.day)
          text: view.byApp ? view.strings.t(line.row.active ? "active" : "history") : view.dateLabel(line.row)
          font.bold: true
          opacity: 0.8
        }
        CursorSurface {
          foreground: view.ink
          bordered: true
          current: line.unread
          hasCursor: list.currentIndex === line.index && (list.activeFocus || view.activeFocus || view.pointerCursor)
          width: parent.width - (line.modelData.child ? Style.spacing.panelPadding : 0)
          anchors.right: parent.right
          padding: view.gap
          height: content.implicitHeight + contentTopInset + contentBottomInset
          Rectangle {
            visible: line.unread || line.row.urgency === 2
            anchors.left: parent.left
            anchors.leftMargin: parent.borderLeft
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(3)
            height: parent.height - 2 * view.gap
            radius: Math.min(width / 2, Style.cornerRadius)
            color: line.row.urgency === 2 ? Commons.Color.urgent : Commons.Color.accent
          }
          Rectangle {
            visible: line.group && !line.showing
            anchors.top: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 2 * view.gap
            height: Style.space(2)
            color: line.unread ? Commons.Color.accent : view.ink
            opacity: 0.55
          }
          MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: mouse => view.hoverRow(line.index, mapToGlobal(mouse.x, mouse.y))
            onClicked: view.activate(line.index)
          }
          Column {
            id: content
            x: parent.contentLeftInset
            y: parent.contentTopInset
            width: parent.width - parent.contentLeftInset - parent.contentRightInset
            spacing: Style.spacing.labelGap
            RowLayout {
              width: parent.width
              Label {
                color: line.row.urgency === 2 ? Commons.Color.urgent : view.ink
                text: view.glyph(line.row)
                font.pixelSize: Style.font.icon
              }
              Label {
                Layout.fillWidth: true
                text: (line.row.source || line.row.app || view.strings.t("title")) + (line.actionable ? " ↗" : "")
                font.bold: line.unread || line.group
              }
              Label {
                visible: !view.byApp && view.filter !== "active" && line.activeCount > 0
                text: (line.group ? view.number(line.activeCount) + " " : "") + view.strings.t("active")
                font.pixelSize: Style.font.bodySmall
              }
              Label {
                visible: line.group
                text: line.modelData.unread === line.modelData.items.length
                    ? view.strings.t("allNew").arg(view.number(line.modelData.unread))
                    : line.unread ? view.strings.t("newCount").arg(view.number(line.modelData.unread)).arg(view.number(line.modelData.items.length))
                    : view.count("items", line.modelData.items.length)
                color: line.unread ? Commons.Color.accent : view.ink
                font.bold: true
                font.pixelSize: Style.font.bodySmall
              }
              Label {
                text: view.timeLabel(view.byApp ? [line.row] : line.modelData.items)
                font.pixelSize: Style.font.bodySmall
                opacity: 0.75
              }
              Tool {
                iconText: line.showing ? "󰅃" : "󰅀"
                horizontalPadding: Style.spacing.labelGap
                verticalPadding: 0
                tooltipText: view.strings.t(line.showing ? "collapse" : "details")
                onClicked: view.toggleDetails(line.index)
              }
            }
            Label {
              width: parent.width
              visible: !line.group || !line.showing
              font.bold: line.unread || line.row.urgency === 2
              text: line.row.summary
              wrapMode: line.showing ? Text.Wrap : Text.NoWrap
            }
            Label {
              width: parent.width
              visible: !!text && (!line.group || !line.showing)
              opacity: line.unread ? 1 : 0.75
              text: line.row.body
              wrapMode: line.showing && !line.group ? Text.Wrap : Text.NoWrap
              maximumLineCount: line.showing && !line.group ? 4096 : 1
            }
            Image {
              id: preview
              onStatusChanged: {
                if (status === Image.Ready && view.revealScreenshot === line.modelData.key) {
                  view.revealScreenshot = ""
                  Qt.callLater(view.revealSelected, line.modelData.key)
                }
              }
              width: parent.width
              height: visible ? Math.min(Style.space(240), width * implicitHeight / Math.max(1, implicitWidth)) : 0
              visible: status === Image.Ready
              source: line.showing && !line.group && line.row.screenshot ? line.row.screenshot : ""
              sourceSize: Qt.size(1024, 768)
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              cache: false
            }
            Actions {
              width: parent.width
              visible: line.showing && (!line.group || line.modelData.items.length !== view.matches.length)
              single: !line.group
              items: line.modelData.items
              screenshotKey: preview.visible ? line.row.key : ""
            }
          }
        }
      }
    }
    RowLayout {
      visible: !view.settingsOpen && (view.matches.length > 0 || !!view.stateData?.undo)
      Layout.fillWidth: true
      spacing: view.gap
      Label {
        Layout.fillWidth: true
        visible: !view.stateData?.undo
        text: view.count("items", view.matches.length)
        font.pixelSize: Style.font.bodySmall
        opacity: 0.8
      }
      Actions {
        items: view.matches
        visible: items.length > 0 && !view.stateData?.undo && !(items.length === 1 && view.expanded.includes(items[0].key))
        Layout.preferredWidth: singleRowWidth
        Layout.maximumWidth: view.width - (undoButton.visible ? undoButton.implicitWidth + view.gap : 0)
      }
      Action {
        id: undoButton
        visible: !!view.stateData?.undo
        text: view.strings.t("undo") + " (" + (view.stateData?.undo || 0) + ")"
        onClicked: view.service.send({action: "undo"})
      }
    }
  }

  PanelKeyCatcher {
    id: navigation
    focus: false
    blocked: view.settingsOpen || search.activeFocus
    onMoveRequested: (dx, dy) => view.moveCursor(dx, dy)
    onActivateRequested: view.activate(list.currentIndex)
    onCloseRequested: view.escapePanel()
    onTabRequested: direction => {
      view.pointerCursor = false
      const current = view.Window.window?.activeFocusItem || view
      current.nextItemInFocusChain(direction > 0)?.forceActiveFocus()
    }
  }
}
