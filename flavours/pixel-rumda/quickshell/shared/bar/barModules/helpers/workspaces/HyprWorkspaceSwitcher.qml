import Quickshell
import Quickshell.Hyprland

Scope {
  readonly property var model: Hyprland.workspaces
  readonly property bool hoverEnabled: false

  function isActive(entry) {
    return entry.modelData.active;
  }

  function scroll(up) {
    const direction = up ? "-1" : "+1";
    Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.focus({ workspace = "e' + direction + '" })' :
                                          "workspace e" + direction);
  }
}
