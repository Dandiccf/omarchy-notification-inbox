import QtQuick
import QtQuick.Shapes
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
  BarIconButton {
    id: bell
    anchors.fill: parent
    bar: root.bar
    // Match symbolic Tray icons even when the transparent bar adjusts widget contrast.
    foreground: bar ? bar.foreground : Commons.Color.foreground
    readonly property bool unread: !!root.dataSet && root.dataSet.rows.some(row => row.unread)
    tooltipText: strings.t("title") + " · " + strings.t("quiet") + " " + strings.t(root.dataSet?.dnd || "unknown")
    onPressed: button => { if (button === Qt.LeftButton) root.toggle() }
    iconComponent: Item {
      width: 20
      height: 20
      Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          fillColor: bell.unread ? bell.foreground : "transparent"
          strokeColor: bell.foreground
          strokeWidth: 1.4
          joinStyle: ShapePath.RoundJoin
          PathSvg { path: "M10 3.4 C6.9 3.4 5 5.7 5 9 C5 11.6 4.2 12.6 2.9 14 Q2.5 14.7 3.5 14.7 H16.5 Q17.5 14.7 17.1 14 C15.8 12.6 15 11.6 15 9 C15 5.7 13.1 3.4 10 3.4 Z" }
        }
      }
      Rectangle {
        x: 9; y: 1.3
        width: 2; height: 2.2; radius: 1
        color: bell.foreground
      }
      Rectangle {
        x: 8; y: 16.4
        width: 4; height: 2.4; radius: 1.2
        color: bell.foreground
      }
      Rectangle {
        visible: root.dataSet?.dnd === "on"
        anchors.centerIn: parent
        width: 20
        height: 3.5
        radius: height / 2
        rotation: -45
        color: bell.bar ? bell.bar.background : Commons.Color.bar.background
        Rectangle {
          anchors.centerIn: parent
          width: parent.width
          height: 1.5
          radius: height / 2
          color: bell.foreground
        }
      }
    }
  }
  KeyboardPanel {
    id: popup
    anchorItem: bell
    owner: root
    bar: root.bar
    contentWidth: fittedContentWidth(Style.space(480))
    contentHeight: cappedContentHeight(root.dataSet?.fullHeight ? availableCardHeight : Style.space(loadedContent?.compact ? 240 : 620))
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
