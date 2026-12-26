import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.dandiccf.notification-inbox"
  implicitWidth: bell.implicitWidth
  implicitHeight: bell.implicitHeight
  property var service: null
  readonly property var dataSet: service ? service.snapshot : null
  readonly property bool opened: popup.open
  function bindService() {
    if (bar && bar.shell && bar.shell.serviceFor)
      service = bar.shell.serviceFor(moduleName)
  }
  onBarChanged: bindService()
  Timer { running: !root.service && !!root.bar; repeat: true; interval: 1000; onTriggered: root.bindService() }
  function open() {
    bindService()
    if (popup.loadedContent) popup.loadedContent.resetView()
    if (service) service.send({action: "open"})
    popup.open = true
  }
  function close() { popup.open = false }
  function toggle() { if (opened) close(); else open() }
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  WidgetButton {
    id: bell
    anchors.fill: parent
    bar: root.bar
    text: !root.dataSet || !root.dataSet.dnd ? "󰂜" : root.dataSet.dnd === "on" ? "󰂛" : "󰂚"
    tooltipText: strings.t("title") + " · " + strings.t("quiet") + " " + strings.t(root.dataSet?.dnd || "unknown")
    onPressed: button => { if (button === Qt.LeftButton) root.toggle() }
    Rectangle {
      visible: !!root.dataSet && root.dataSet.rows.some(row => row.unread)
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Style.space(3)
      width: Style.space(5)
      height: width
      radius: width / 2
      color: bell.foreground
    }
  }
  KeyboardPanel {
    id: popup
    anchorItem: bell
    owner: root
    bar: root.bar
    padding: Style.space(10)
    contentWidth: fittedContentWidth(Style.space(480))
    contentHeight: cappedContentHeight(Style.space(570))
    focusTarget: loadedContent
    content: Component {
      InboxView {
        service: root.service
        strings: popup.stringsRef
        onDismiss: root.close()
      }
    }
    readonly property var stringsRef: strings
  }
}
