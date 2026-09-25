import QtQuick
import Quickshell
import qs.Ui
import qs.Commons
import "ServiceRegistry.js" as ServiceRegistry

BarWidget {
  id: root
  moduleName: "pbd.bettermedia"

  // Looked up directly from the plugin's own keepLoaded Service.qml instance
  // rather than through `bar.shell.firstPartyServiceFor(...)`. That facade is
  // only service-capable when the trusted built-in bar hosts the widget;
  // third-party/replacement bars only grant a widget-control facade, so the
  // old lookup silently returned null (and the widget never appeared) on any
  // bar other than the built-in one.
  property int serviceRefreshTick: 0
  readonly property var mediaService: {
    serviceRefreshTick;
    return ServiceRegistry.get();
  }

  // Service.qml (keepLoaded) is expected to already be running by the time a
  // bar widget is created, but poll briefly just in case of load ordering so
  // the widget self-heals instead of staying blank forever.
  Timer {
    interval: 50
    running: !root.mediaService
    repeat: true
    onTriggered: root.serviceRefreshTick++
  }
  readonly property var activePlayer: mediaService ? mediaService.activePlayer : null
  readonly property var sourcePlayers: mediaService ? mediaService.sourcePlayers : []

  readonly property bool hasMedia: activePlayer !== null && (activePlayer.trackTitle || activePlayer.trackArtist)
  readonly property string playIcon: activePlayer && activePlayer.isPlaying ? "󰏤" : "󰐊"
  readonly property string title: activePlayer ? (activePlayer.trackTitle || "") : ""
  readonly property string artist: activePlayer ? (activePlayer.trackArtist || "") : ""

  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false
  readonly property real openPanelIndicatorWidth: row.implicitWidth
  readonly property real openPanelIndicatorHeight: Math.max(Style.space(10), Math.round(Style.bar.iconSlot * 0.55))

  function injectPanel() {
    var target = panelLoader.item;
    if (!target)
      return;
    if ("bar" in target)
      target.bar = root.bar;
    if ("settings" in target)
      target.settings = root.settings;
    if ("anchorItem" in target)
      target.anchorItem = root;
    if ("hostWidget" in target)
      target.hostWidget = root;
  }

  function open() {
    if (panelLoader.item)
      panelLoader.item.open();
  }

  function close() {
    if (panelLoader.item)
      panelLoader.item.close();
  }

  function toggle() {
    if (panelLoader.item)
      panelLoader.item.toggle();
  }

  function closeForPopoutSwitch() {
    if (panelLoader.item)
      panelLoader.item.closeForPopoutSwitch();
  }

  property real maxLabelWidth: 180

  visible: hasMedia
  implicitWidth: hasMedia ? row.implicitWidth + Style.space(14) : 0
  implicitHeight: barSize

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(6)

    Text {
      id: glyph
      anchors.verticalCenter: parent.verticalCenter
      text: root.playIcon
      color: activePlayer && activePlayer.isPlaying ? root.bar.barForeground : Qt.darker(root.bar.barForeground, 1.5)
      font.family: root.bar.fontFamily
      font.pixelSize: Style.font.body
      Behavior on color  {
        enabled: !root.bar || root.bar.foregroundAnimationEnabled
        ColorAnimation {
          duration: 160
        }
      }
    }

    Item {
      id: scrollClip
      width: Math.min(root.maxLabelWidth, labelText.implicitWidth)
      height: glyph.height
      clip: true
      anchors.verticalCenter: parent.verticalCenter
      visible: !root.bar.vertical && root.title !== ""

      Text {
        id: labelText
        textFormat: Text.PlainText
        text: root.title + (root.artist ? "  ·  " + root.artist : "")
        color: root.bar.barForeground
        font.family: root.bar.fontFamily
        font.pixelSize: Style.font.body
        anchors.verticalCenter: parent.verticalCenter

        property bool needsScroll: implicitWidth > scrollClip.width

        // Snap back to the clip's left edge whenever scrolling stops (short
        // text that no longer needs it, the popup opening, or switching to
        // a vertical bar) — otherwise "NumberAnimation on x" just freezes at
        // whatever x it was mid-scroll when `running` flips false, leaving
        // short titles rendered stuck off to one side (e.g. only the very
        // start of the text peeking in from the right edge) instead of
        // restarting cleanly at x=0.
        onNeedsScrollChanged: if (!needsScroll) x = 0
        // A brand new title (track change) should always start its scroll
        // from the right edge, not continue from wherever the previous
        // title's loop happened to be — otherwise a short interruption
        // (e.g. one track's title briefly not needing to scroll) can leave
        // the *next* long title starting mid-way through the clip instead
        // of sliding in from off-screen.
        onTextChanged: if (needsScroll) x = scrollClip.width

        NumberAnimation on x {
          id: scrollAnim
          running: labelText.needsScroll && !root.opened && !root.bar.vertical
          loops: Animation.Infinite
          duration: Math.max(6000, labelText.implicitWidth * 25)
          from: scrollClip.width
          to: -labelText.implicitWidth
          easing.type: Easing.Linear
        }
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: root.activePlayer ? Qt.PointingHandCursor : Qt.ArrowCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

    onClicked: function (mouse) {
      if (!root.activePlayer)
        return;
      if (mouse.button === Qt.MiddleButton) {
        if (root.mediaService)
          root.mediaService.runAction("next", false);
      } else if (mouse.button === Qt.RightButton) {
        if (root.mediaService)
          root.mediaService.runAction("playPause", false);
      } else {
        root.toggle();
      }
    }
    onWheel: function (wheel) {
      if (!root.activePlayer)
        return;
      if (wheel.angleDelta.y > 0 && root.mediaService)
        root.mediaService.runAction("previous", false);
      else if (wheel.angleDelta.y < 0 && root.mediaService)
        root.mediaService.runAction("next", false);
    }
    onEntered: if (root.bar)
      root.bar.showTooltip(root, root.hasMedia ? root.title : "")
    onExited: if (root.bar)
      root.bar.hideTooltip(root)
  }

  onBarChanged: Qt.callLater(injectPanel)
  onSettingsChanged: Qt.callLater(injectPanel)
  Component.onCompleted: Qt.callLater(injectPanel)

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: Qt.callLater(root.injectPanel)
  }
}
