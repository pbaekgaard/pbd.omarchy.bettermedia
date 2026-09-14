.pragma library

// Tiny process-wide handoff so BarWidget.qml/Panel.qml can reach the
// keepLoaded Service.qml instance without going through `bar.shell`.
// `bar.shell` is a host-provided facade that is only granted a
// service-capable lookup (`firstPartyServiceFor`) when the *trusted*
// built-in bar hosts the widget. Third-party/replacement bars (e.g. a
// custom pill bar) only ever get a narrow widget-control facade with no
// service access, so relying on `bar.shell.firstPartyServiceFor(...)`
// silently returns null there and the widget never shows any media.
// Service.qml registers itself here on load; widgets read it directly,
// independent of whichever bar plugin is currently active.

var instance = null;

function set(obj) {
  instance = obj || null;
}

function get() {
  return instance;
}
