pragma ComponentBehavior: Bound

import qs.components
import qs.services
import qs.config
import qs.utils
import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

// All ten workspaces of the current group as cards with their windows.
// Click a card to go there, click a window to focus it, middle-click to close it,
// drag a window onto another card to move it. Minimized windows sit in a row below.
StyledRect {
    id: root

    required property PersistentProperties visibilities

    readonly property int groupOffset: Math.floor((Hyprland.activeWsId - 1) / 10) * 10
    readonly property list<var> minimized: Hyprland.toplevels.values.filter(t => t.workspace?.name === "special:minimized")

    // Window being dragged between cards, and the cursor position in root coordinates
    property var dragging: null
    property point dragPos

    implicitWidth: layout.implicitWidth + Appearance.padding.large * 2
    implicitHeight: layout.implicitHeight + Appearance.padding.large * 2
    radius: Appearance.rounding.large
    color: Colours.palette.m3surface

    focus: true
    Keys.onEscapePressed: close()
    Component.onCompleted: forceActiveFocus()

    function close(): void {
        visibilities.overview = false;
    }

    function addr(t: var): string {
        return `address:0x${t.address}`;
    }

    function focusWindow(t: var): void {
        if (t.workspace?.name === "special:minimized")
            Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${Hyprland.activeWsId}, window = "${addr(t)}" })`);
        Hyprland.dispatch(`hl.dsp.focus({ window = "${addr(t)}" })`);
        close();
    }

    function moveWindow(t: var, ws: int): void {
        if (t.workspace?.id !== ws)
            Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${ws}, silent = true, window = "${addr(t)}" })`);
    }

    // The card under the cursor while dragging (or null)
    function dropTarget(): var {
        if (!dragging)
            return null;
        const p = root.mapToItem(grid, dragPos.x, dragPos.y);
        const c = grid.childAt(p.x, p.y);
        return c?.wsId ? c : null;
    }

    ColumnLayout {
        id: layout

        anchors.centerIn: parent
        spacing: Appearance.spacing.normal

        RowLayout {
            spacing: Appearance.spacing.normal

            StyledText {
                text: qsTr("Workspaces %1 – %2").arg(root.groupOffset + 1).arg(root.groupOffset + 10)
                font.pointSize: Appearance.font.size.large
                font.weight: 500
            }

            Item {
                Layout.fillWidth: true
            }

            StyledText {
                text: qsTr("Click a workspace to switch · drag a window onto one to move it · middle-click closes · Esc")
                color: Colours.palette.m3outline
            }
        }

        Grid {
            id: grid

            columns: 5
            spacing: Appearance.spacing.normal

            Repeater {
                model: 10

                StyledRect {
                    id: card

                    required property int index
                    readonly property int wsId: root.groupOffset + index + 1
                    readonly property bool active: Hyprland.activeWsId === wsId
                    readonly property list<var> windows: Hyprland.toplevels.values.filter(t => t.workspace?.id === wsId)
                    readonly property bool dropHover: root.dropTarget() === card

                    implicitWidth: 210
                    implicitHeight: 150
                    radius: Appearance.rounding.normal
                    color: dropHover ? Colours.palette.m3secondaryContainer : active ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainer
                    border.width: active ? 2 : 0
                    border.color: Colours.palette.m3primary

                    StateLayer {
                        radius: card.radius
                        function onClicked(): void {
                            Hyprland.dispatch(`hl.dsp.focus({ workspace = ${card.wsId} })`);
                            root.close();
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Appearance.padding.normal
                        spacing: Appearance.spacing.small

                        RowLayout {
                            StyledText {
                                text: card.wsId
                                font.pointSize: Appearance.font.size.larger
                                font.weight: 600
                                color: card.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            StyledText {
                                text: card.windows.length === 0 ? qsTr("empty") : card.windows.length === 1 ? qsTr("1 window") : qsTr("%1 windows").arg(card.windows.length)
                                font.pointSize: Appearance.font.size.small
                                color: Colours.palette.m3outline
                            }
                        }

                        Repeater {
                            model: card.windows.slice(0, 4)

                            WindowRow {
                                required property var modelData

                                toplevel: modelData
                                Layout.fillWidth: true
                            }
                        }

                        StyledText {
                            visible: card.windows.length > 4
                            text: qsTr("+%1 more").arg(card.windows.length - 4)
                            font.pointSize: Appearance.font.size.small
                            color: Colours.palette.m3outline
                        }

                        Item {
                            Layout.fillHeight: true
                        }
                    }
                }
            }
        }

        RowLayout {
            visible: root.minimized.length > 0
            spacing: Appearance.spacing.normal

            StyledText {
                text: qsTr("Minimized")
                color: Colours.palette.m3outline
            }

            Repeater {
                model: root.minimized

                WindowRow {
                    required property var modelData

                    toplevel: modelData
                    implicitWidth: 180
                }
            }

            Item {
                Layout.fillWidth: true
            }
        }
    }

    // Ghost icon that follows the cursor while a window is being dragged
    IconImage {
        visible: root.dragging !== null
        z: 10
        x: root.dragPos.x - width / 2
        y: root.dragPos.y - height / 2
        implicitSize: 28
        source: root.dragging ? Icons.getAppIcon(root.dragging.lastIpcObject?.class ?? "", "image-missing") : ""
    }

    component WindowRow: Item {
        id: row

        required property var toplevel

        implicitHeight: 24

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Appearance.padding.small
            anchors.rightMargin: Appearance.padding.small
            spacing: Appearance.spacing.small

            IconImage {
                implicitSize: 18
                source: Icons.getAppIcon(row.toplevel.lastIpcObject?.class ?? "", "image-missing")
            }

            StyledText {
                Layout.fillWidth: true
                text: row.toplevel.title
                elide: Text.ElideRight
                font.pointSize: Appearance.font.size.small
            }
        }

        StateLayer {
            id: rowMouse

            property point pressPos

            radius: Appearance.rounding.small
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            preventStealing: true

            onPressed: event => pressPos = Qt.point(event.x, event.y)
            onPositionChanged: event => {
                if (!pressed)
                    return;
                // A few pixels of movement turns the press into a drag
                if (root.dragging || Math.abs(event.x - pressPos.x) + Math.abs(event.y - pressPos.y) > 8) {
                    root.dragging = row.toplevel;
                    root.dragPos = rowMouse.mapToItem(root, event.x, event.y);
                }
            }
            onReleased: {
                if (!root.dragging)
                    return;
                const target = root.dropTarget();
                if (target)
                    root.moveWindow(root.dragging, target.wsId);
                root.dragging = null;
            }
            function onClicked(event): void {
                if (event.button === Qt.MiddleButton)
                    Hyprland.dispatch(`hl.dsp.window.close({ window = "${root.addr(row.toplevel)}" })`);
                else
                    root.focusWindow(row.toplevel);
            }
        }
    }
}
