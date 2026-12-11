import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.calebhat.weather"

  readonly property var radar: bar && bar.shell ? bar.shell.serviceFor("io.github.calebhat.weather") : null

  // Whether the pill shows the temperature text next to the glyph. The
  // manifest default is off, and settings arrive after the widget is created
  // (empty object first), so an empty settings object correctly reads as
  // hidden rather than unknown.
  readonly property bool showBarTemp: root.settings && root.settings["showBarTemp"] === true

  function syncService() {
    if (root.radar && "settings" in root.radar) root.radar.settings = root.settings
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
    if ("radar" in target) target.radar = root.radar
  }

  function refresh() {
    if (panelLoader.item && panelLoader.item.refresh) panelLoader.item.refresh()
  }

  function togglePanel() {
    if (panelLoader.item && panelLoader.item.toggle) panelLoader.item.toggle()
  }

  // Shape contract for shell.summon/hide/toggle routing (Bar.findPanelWidget
  // requires open/close/opened on the bar-widget root). Open maps to the
  // panel's hotkey path so summoning suppresses the center hover reveal,
  // matching what the old per-plugin IpcHandler did.
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false

  function open() {
    if (panelLoader.item && panelLoader.item.openFromHotkey) panelLoader.item.openFromHotkey()
  }

  function close() {
    if (panelLoader.item && panelLoader.item.close) panelLoader.item.close()
  }

  // Forwarded so this widget can stand in for the panel as the bar's popout
  // identity: Bar.requestPopout prefers closeForPopoutSwitch over close, and
  // KeyboardPanel reads popoutSwitchClosing back off its owner.
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  visible: true
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight
  readonly property real openPanelIndicatorWidth: weatherContent.implicitWidth
  readonly property real openPanelIndicatorHeight: weatherContent.implicitHeight

  onBarChanged: injectPanel()
  onSettingsChanged: { injectPanel(); syncService() }
  onRadarChanged: { injectPanel(); syncService() }

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      // Probed at execution time: a plugin rebuild can begin between the queue
      // and the call, and a bare reference would evaluate into the widget being
      // torn down. injectPanel is idempotent, so there is nothing to coalesce.
      Qt.callLater(function() { if (root && root.injectPanel) root.injectPanel() })
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    labelVisible: false
    hasVisualContent: true
    fixedWidth: root.vertical ? -1 : weatherContent.implicitWidth + Style.space(12)
    fixedHeight: root.vertical ? weatherContent.implicitHeight + Style.space(8) : -1
    tooltipText: "Weather — click forecast, middle refresh, right notify"

    onPressed: function(b) {
      if (b === Qt.RightButton) {
        if (panelLoader.item && panelLoader.item.notifyCurrent) panelLoader.item.notifyCurrent()
      } else if (b === Qt.MiddleButton) root.refresh()
      else root.togglePanel()
    }

    GridLayout {
      id: weatherContent
      anchors.centerIn: parent
      columns: root.vertical ? 1 : 2
      rowSpacing: Style.space(1)
      columnSpacing: Style.space(3)

      Text {
        Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
        textFormat: Text.PlainText
        visible: root.showBarTemp
        text: {
          var unit = panelLoader.item ? panelLoader.item.barTempUnit : "°F"
          if (panelLoader.item && panelLoader.item.barTemperature !== "")
            return panelLoader.item.barTemperature + unit
          return "…" + unit
        }
        color: button.foreground
        font.family: button.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.weight: Font.DemiBold
      }

      // The condition glyph renders through OpticalGlyph so its painted ink
      // lands at a fixed icon size: the wttr PUA glyph designs vary from
      // ~77% (moon, clouds) to ~117% (sun) of the em, so a plain Text at
      // caption size drew some conditions at roughly half the visual size
      // of the rest.
      OpticalGlyph {
        Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
        Layout.preferredWidth: Style.font.icon + Style.space(2)
        Layout.preferredHeight: Style.font.icon + Style.space(2)
        visible: text !== ""
        text: panelLoader.item ? panelLoader.item.barConditionGlyph : ""
        fontFamily: button.fontFamily
        fontSize: Style.font.body
        paintedSize: Style.font.icon
        color: button.foreground
      }
    }
  }
}
