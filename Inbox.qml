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
  WidgetButton {
    id: bell
    anchors.fill: parent
    bar: root.bar
    readonly property bool unread: !!root.dataSet && root.dataSet.rows.some(row => row.unread)
    hasVisualContent: true
    labelVisible: false
    fixedWidth: vertical ? barSize : Style.bar.iconSlot
    fixedHeight: vertical ? Style.bar.iconSlot : barSize
    tooltipText: strings.t("title") + " · " + strings.t("quiet") + " " + strings.t(root.dataSet?.dnd || "unknown")
    onPressed: button => { if (button === Qt.LeftButton) root.toggle() }
    Item {
      anchors.centerIn: parent
      width: 20
      height: 20
      scale: Style.spaceReal(20) / 20 * bell.pressScale
      Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          fillGradient: LinearGradient {
            y1: 4
            y2: 14
            GradientStop { position: 0.44; color: "transparent" }
            GradientStop { position: 0.45; color: bell.unread ? bell.foreground : "transparent" }
          }
          strokeColor: bell.foreground
          strokeWidth: 1.4
          startX: 5
          startY: 9
          PathArc { x: 15; y: 9; radiusX: 5; radiusY: 5 }
          PathLine { x: 15; y: 13 }
          PathQuad { x: 14; y: 14; controlX: 15; controlY: 14 }
          PathLine { x: 6; y: 14 }
          PathQuad { x: 5; y: 13; controlX: 5; controlY: 14 }
          PathLine { x: 5; y: 9 }
        }
      }
      Rectangle {
        x: 8.5; y: 15.5
        width: 3; height: 2; radius: 1
        color: bell.foreground
      }
      Rectangle {
        visible: root.dataSet?.dnd === "on"
        anchors.centerIn: parent
        width: 20
        height: 3.5
        radius: height / 2
        rotation: -45
        color: Commons.Color.background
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
