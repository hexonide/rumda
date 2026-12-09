import QtQuick
import Quickshell
import Quickshell.Io

Scope {
  id: root
  readonly property var model: workspaceModel
  readonly property bool hoverEnabled: true

  function isActive(entry) {
    return entry.active;
  }

  function scroll(up) {
    const direction = up ? "prev" : "next";
    Quickshell.execDetached(["swaymsg", "workspace", direction]);
  }

  ListModel {
    id: workspaceModel
  }

  function syncWorkspaces(list) {
    for (let i = workspaceModel.count - 1; i >= 0; i--) {
      const id = workspaceModel.get(i).id
      if (!list.some(w => w.id === id)) {
        workspaceModel.remove(i)
      }
    }

    for (const w of list) {
      let idx = -1
      for (let i = 0; i < workspaceModel.count; i++) {
        if (workspaceModel.get(i).id === w.id) {
          idx = i
          break
        }
      }

      if (idx === -1) {
        workspaceModel.append({ id: w.id, name: w.name, active: w.focused })
      } else {
        workspaceModel.setProperty(idx, "active", w.focused)
        workspaceModel.setProperty(idx, "name", w.name)
      }
    }
  }

  Process {
    id: workspaceQuery
    command: ["swaymsg", "-t", "get_workspaces"]
    stdout: StdioCollector {
      onStreamFinished: {
        root.syncWorkspaces(JSON.parse(text))
      }
    }
  }

  Process {
    id: workspaceSubscribe
    command: ["swaymsg", "-m", "-t", "subscribe", "[\"workspace\"]"]
    running: true
    stdout: SplitParser {
      onRead: line => {
        workspaceQuery.running = true
      }
    }
  }

  Component.onCompleted: workspaceQuery.running = true
}
