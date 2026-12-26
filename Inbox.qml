import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  moduleName: "io.github.dandiccf.notification-inbox"
  implicitWidth: bell.implicitWidth
  implicitHeight: bell.implicitHeight
  property var service: null
  readonly property var dataSet: service ? service.snapshot : null
  ipcTarget: moduleName
  function bindService() {
    if (bar && bar.shell && bar.shell.serviceFor)
      service = bar.shell.serviceFor(moduleName)
  }
  onBarChanged: bindService()
  Timer { running: !root.service && !!root.bar; repeat: true; interval: 1000; onTriggered: root.bindService() }
  onOpenedChanged: {
    if (!opened) return
    bindService()
    if (popup.loadedContent) popup.loadedContent.resetView()
    if (service) service.send({action: "open"})
  }
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  BarIconButton {
    id: bell
    anchors.fill: parent
    bar: root.bar
    foreground: bar && !bar.transparent ? bar.foreground : root.barForeground
    activeColor: bar ? bar.urgent : Commons.Color.urgent
    active: !!root.dataSet && root.dataSet.rows.some(row => row.unread && row.urgency === 2)
    readonly property color ink: active && useActiveColor ? activeColor : foreground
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
          fillColor: bell.unread ? bell.ink : "transparent"
          strokeColor: bell.ink
          strokeWidth: 1.4
          joinStyle: ShapePath.RoundJoin
          PathSvg { path: "M10 3.4 C6.9 3.4 5 5.7 5 9 C5 11.6 4.2 12.6 2.9 14 Q2.5 14.7 3.5 14.7 H16.5 Q17.5 14.7 17.1 14 C15.8 12.6 15 11.6 15 9 C15 5.7 13.1 3.4 10 3.4 Z" }
        }
      }
      Rectangle {
        x: 9; y: 1.3
        width: 2; height: 2.2; radius: 1
        color: bell.ink
      }
      Rectangle {
        x: 8; y: 16.4
        width: 4; height: 2.4; radius: 1.2
        color: bell.ink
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
          color: bell.ink
        }
      }
    }
  }
  KeyboardPanel {
    id: popup
    anchorItem: bell
    owner: root
    open: root.opened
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
