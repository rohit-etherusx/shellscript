pragma ComponentBehavior: Bound

import qs.components
import qs.components.containers
import qs.services
import qs.config
import qs.utils
import "../launcher/services"
import qs.components.effects
import qs.modules.controlcenter
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland as HL
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts

// Shellscape's single bottom bar (replaces Caelestia's left bar): logo + workspaces,
// pinned apps and open windows in the centre, tray / network / bluetooth / battery /
// clock / power / show-desktop on the right. Left-click an app to raise it (switching
// workspace if needed), click it again to minimize, scroll to cycle its windows;
// right-click for a menu, middle-click to open a new window, hover for previews,
// drag a pinned app left/right to reorder it.
Item {
    id: root

    required property ShellScreen screen
    required property PersistentProperties visibilities

    function windowsOf(entry: DesktopEntry): list<var> {
        return Hyprland.toplevels.values.filter(t => root.matches(t, entry));
    }

    function matches(toplevel: var, entry: DesktopEntry): bool {
        const cls = (toplevel.lastIpcObject?.class ?? "").toLowerCase();
        if (!cls || !entry)
            return false;
        return cls === entry.id.toLowerCase() || cls === (entry.startupClass ?? "").toLowerCase() || DesktopEntries.heuristicLookup(cls) === entry;
    }

    // NB: not called "focus" — Item already has a focus property, which shadows a function of that name.
    function focusWindow(toplevel: var): void {
        if (isMinimized(toplevel))  // bring it back onto the current workspace first
            Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${Hyprland.activeWsId}, window = "address:0x${toplevel.address}" })`);
        Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${toplevel.address}" })`);
    }

    // "Minimize" = park the window on the special:minimized workspace (Hyprland has no real minimize).
    function isMinimized(toplevel: var): bool {
        return toplevel.workspace?.name === "special:minimized";
    }

    function minimize(toplevel: var): void {
        Hyprland.dispatch(`hl.dsp.window.move({ workspace = "special:minimized", silent = true, window = "address:0x${toplevel.address}" })`);
        Hyprland.dispatch("hl.dsp.focus({ urgent_or_last = true })");
    }

    function closeWindow(toplevel: var): void {
        Hyprland.dispatch(`hl.dsp.window.close({ window = "address:0x${toplevel.address}" })`);
    }

    // Taskbar click: focused window → minimize (or cycle if the app has several windows);
    // otherwise raise a window on this workspace, else the first one (switches workspace / restores).
    function activate(windows: list<var>): void {
        const idx = windows.indexOf(Hyprland.activeToplevel);
        if (idx >= 0) {
            if (windows.length > 1)
                focusWindow(windows[(idx + 1) % windows.length]);
            else
                minimize(windows[idx]);
            return;
        }
        focusWindow(windows.find(w => w.workspace?.id === Hyprland.activeWsId) ?? windows[0]);
    }

    function cycle(windows: list<var>, delta: int): void {
        const idx = windows.indexOf(Hyprland.activeToplevel);
        focusWindow(windows[(idx + delta + windows.length) % windows.length]);
    }

    // Open/close a drawer (dashboard, session, ...) on the monitor this bar is on
    function toggle(drawer: string): void {
        visibilities[drawer] = !visibilities[drawer];
    }

    function setPinned(entry: DesktopEntry, pin: bool): void {
        if (!entry)
            return;
        const ids = Config.dock.pinned.filter(id => id !== entry.id);
        Config.dock.pinned = pin ? [...ids, entry.id] : ids;
        Config.save();
    }

    // Drop of a dragged pinned app: slot it in before the first pinned icon whose centre
    // is right of the pointer (the dragged icon itself is skipped).
    function reorderPinned(entry: DesktopEntry, windowPos: point): void {
        const x = pinnedRow.mapFromItem(null, windowPos.x, windowPos.y).x;
        const icons = [];
        for (let i = 0; i < pinnedRow.children.length; i++) {
            const c = pinnedRow.children[i];
            if (c.pinnedEntry && c.pinnedEntry !== entry)
                icons.push(c);
        }
        const after = icons.find(c => x < c.x + c.width / 2);
        const ids = Config.dock.pinned.filter(id => id !== entry.id);
        const at = after ? ids.indexOf(after.pinnedEntry.id) : ids.length;
        ids.splice(at < 0 ? ids.length : at, 0, entry.id);
        Config.dock.pinned = ids;
        Config.save();
    }

    // Show desktop: park every window of this workspace, click again to bring them back
    property list<string> parkedByShowDesktop
    function showDesktop(): void {
        if (parkedByShowDesktop.length > 0) {
            const back = Hyprland.toplevels.values.filter(t => parkedByShowDesktop.includes(t.address) && isMinimized(t));
            for (const t of back)
                Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${Hyprland.activeWsId}, silent = true, window = "address:0x${t.address}" })`);
            if (back.length > 0)
                Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${back[0].address}" })`);
            parkedByShowDesktop = [];
            return;
        }
        const here = Hyprland.toplevels.values.filter(t => t.workspace?.id === Hyprland.activeWsId);
        for (const t of here)
            Hyprland.dispatch(`hl.dsp.window.move({ workspace = "special:minimized", silent = true, window = "address:0x${t.address}" })`);
        parkedByShowDesktop = here.map(t => t.address);
    }

    // Looked up in applications.values (not byId) so the list re-evaluates once the
    // desktop entries finish loading after shell start.
    readonly property list<var> pinnedEntries: {
        const apps = DesktopEntries.applications.values;
        return Config.dock.pinned.map(id => apps.find(e => e.id === id)).filter(e => e);
    }
    // Windows that close before Hyprland reports their class (e.g. test runners opening and
    // closing windows in a loop) can linger in the toplevel list with no class; skip them.
    readonly property list<var> unpinnedWindows: Hyprland.toplevels.values.filter(t => t.lastIpcObject?.class && !pinnedEntries.some(e => matches(t, e)))

    function appName(toplevel: var): string {
        const cls = toplevel.lastIpcObject?.class ?? "";
        return DesktopEntries.heuristicLookup(cls)?.name ?? cls;
    }

    // ── Hover tooltip / right-click menu (one popup, two modes) ─────────────
    function hoverIcon(item: Item, hovering: bool, entry: var, windows: list<var>, label: string): void {
        if (hovering) {
            hideTimer.stop();
            if (popup.mode === "menu" && popup.visible)
                return;
            tooltipTimer.pending = { item, entry, windows, label };
            tooltipTimer.restart();
        } else {
            tooltipTimer.stop();
            if (popup.mode === "tooltip")
                hideTimer.restart();
        }
    }

    function openMenu(item: Item, entry: var, windows: list<var>, label: string): void {
        tooltipTimer.stop();
        hideTimer.stop();
        popup.show("menu", item, entry, windows, label);
    }

    Timer {
        id: tooltipTimer

        property var pending
        interval: 500
        onTriggered: popup.show("tooltip", pending.item, pending.entry, pending.windows, pending.label)
    }

    Timer {
        id: hideTimer

        interval: 250
        onTriggered: if (!popupHover.containsMouse) popup.target = null
    }

    PopupWindow {
        id: popup

        property Item target: null
        property string mode: "tooltip"
        property var entry: null
        property list<var> windows: []
        // `windows` is a snapshot from hover time; a window closed before the tooltip delay
        // leaves a destroyed toplevel in it, and that segfaults the Repeater (shell crash).
        readonly property list<var> liveWindows: windows.filter(w => Hyprland.toplevels.values.includes(w))
        property string label

        function show(m: string, item: Item, e: var, ws: list<var>, l: string): void {
            mode = m;
            entry = e;
            windows = ws;
            label = l;
            target = item;
        }

        anchor.window: QsWindow.window
        anchor.item: target
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.bottom: Appearance.padding.small
        visible: target !== null
        color: "transparent"
        implicitWidth: popupContent.implicitWidth + Appearance.padding.normal * 2
        implicitHeight: popupContent.implicitHeight + Appearance.padding.normal * 2

        HL.HyprlandFocusGrab {
            active: popup.visible && popup.mode === "menu"
            windows: [popup]
            onCleared: popup.target = null
        }

        StyledRect {
            anchors.fill: parent
            radius: Appearance.rounding.normal
            color: Colours.palette.m3surfaceContainer
            border.width: 1
            border.color: Colours.palette.m3outlineVariant

            MouseArea {
                id: popupHover

                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
                onContainsMouseChanged: if (!containsMouse && popup.mode === "tooltip") hideTimer.restart()
            }

            ColumnLayout {
                id: popupContent

                anchors.centerIn: parent
                spacing: Appearance.spacing.small

                StyledText {
                    text: popup.label
                    font.weight: 500
                }

                // Tooltip: a live preview per window (click to focus)
                RowLayout {
                    visible: popup.mode === "tooltip" && popup.liveWindows.length > 0
                    spacing: Appearance.spacing.normal

                    Repeater {
                        model: popup.mode === "tooltip" ? popup.liveWindows : []

                        ColumnLayout {
                            id: previewCol

                            required property var modelData
                            spacing: Appearance.spacing.small / 2

                            ClippingWrapperRectangle {
                                color: Colours.palette.m3surfaceContainerHigh
                                radius: Appearance.rounding.small

                                ScreencopyView {
                                    captureSource: previewCol.modelData.wayland ?? null
                                    live: visible
                                    constraintSize.width: Config.dock.previewWidth
                                    constraintSize.height: Config.dock.previewWidth * 0.6

                                    StateLayer {
                                        function onClicked(): void {
                                            root.focusWindow(previewCol.modelData);
                                            popup.target = null;
                                        }
                                    }
                                }
                            }

                            StyledText {
                                Layout.maximumWidth: Config.dock.previewWidth
                                text: previewCol.modelData.title
                                elide: Text.ElideRight
                                font.pointSize: Appearance.font.size.small
                                color: Colours.palette.m3outline
                            }
                        }
                    }
                }

                // Menu
                ColumnLayout {
                    visible: popup.mode === "menu"
                    spacing: 0

                    MenuItem {
                        icon: "add"
                        text: qsTr("New window")
                        visible: popup.entry !== null
                        onClicked: Apps.launch(popup.entry)
                    }

                    MenuItem {
                        icon: popup.entry && Config.dock.pinned.includes(popup.entry.id) ? "keep_off" : "keep"
                        text: popup.entry && Config.dock.pinned.includes(popup.entry.id) ? qsTr("Unpin from taskbar") : qsTr("Pin to taskbar")
                        visible: popup.entry !== null
                        onClicked: root.setPinned(popup.entry, !Config.dock.pinned.includes(popup.entry.id))
                    }

                    MenuItem {
                        icon: "close"
                        text: popup.liveWindows.length > 1 ? qsTr("Close all windows (%1)").arg(popup.liveWindows.length) : qsTr("Close window")
                        visible: popup.liveWindows.length > 0
                        onClicked: popup.liveWindows.forEach(w => root.closeWindow(w))
                    }
                }
            }
        }
    }

    component MenuItem: Item {
        id: menuItem

        property string icon
        property string text
        signal clicked

        Layout.fillWidth: true
        implicitWidth: menuRow.implicitWidth + Appearance.padding.normal * 2
        implicitHeight: menuRow.implicitHeight + Appearance.padding.small * 2

        StateLayer {
            radius: Appearance.rounding.small
            function onClicked(): void {
                popup.target = null;
                menuItem.clicked();
            }
        }

        RowLayout {
            id: menuRow

            anchors.left: parent.left
            anchors.leftMargin: Appearance.padding.normal
            anchors.verticalCenter: parent.verticalCenter
            spacing: Appearance.spacing.normal

            MaterialIcon {
                text: menuItem.icon
                color: Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                text: menuItem.text
            }
        }
    }

    // No background of its own: the frame (Border.qml) paints this strip, so the bar is part of it.
    Item {
        id: bar

        anchors.fill: parent

        // ── Left: logo (start menu: the app launcher) + workspaces ───────────
        RowLayout {
            id: leftRow

            anchors.left: parent.left
            anchors.leftMargin: Config.border.rounding
            anchors.verticalCenter: parent.verticalCenter
            spacing: Appearance.spacing.normal

            Clickable {
                onClicked: root.toggle("launcher")

                ColouredIcon {
                    anchors.centerIn: parent
                    source: SysInfo.osLogo
                    implicitSize: Appearance.font.size.large * 1.2
                    colour: Colours.palette.m3tertiary
                }
            }

            Row {
                spacing: Appearance.spacing.small
                Layout.alignment: Qt.AlignVCenter

                Repeater {
                    model: Config.bar.workspaces.shown

                    StyledRect {
                        id: ws

                        required property int index
                        readonly property int wsId: Math.floor((Hyprland.activeWsId - 1) / 10) * 10 + index + 1
                        readonly property bool active: Hyprland.activeWsId === wsId
                        readonly property bool occupied: Hyprland.workspaces.values.some(w => w.id === wsId && w.toplevels.values.length > 0)

                        implicitWidth: active ? 28 : 12
                        implicitHeight: 12
                        radius: Appearance.rounding.full
                        color: active ? Colours.palette.m3primary : occupied ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3outlineVariant

                        Behavior on implicitWidth { Anim {} }

                        StateLayer {
                            function onClicked(): void {
                                Hyprland.dispatch(`hl.dsp.focus({ workspace = ${ws.wsId} })`);
                            }
                        }
                    }
                }
            }
        }

        // ── Centre: pinned apps + other open windows ─────────────────────────
        RowLayout {
            id: pinnedRow

            anchors.centerIn: parent
            // Centre in the free space between the side groups, not on the screen: the right
            // group is wider, so a screen-centred row sits visibly closer to it.
            anchors.horizontalCenterOffset: (leftRow.width - rightRow.width) / 2
            spacing: Appearance.spacing.small

            Repeater {
                model: root.pinnedEntries

                DockIcon {
                    id: pinnedIcon

                    required property DesktopEntry modelData
                    readonly property DesktopEntry pinnedEntry: modelData  // found by reorderPinned

                    iconSource: Quickshell.iconPath(modelData?.icon ?? "", "image-missing")  // null while desktop files reload
                    label: modelData?.name ?? ""
                    windows: root.windowsOf(modelData)
                    minimized: windows.length > 0 && windows.every(w => root.isMinimized(w))
                    urgent: windows.some(w => Hyprland.isUrgent(w))
                    draggable: true
                    onActivated: windows.length > 0 ? root.activate(windows) : Apps.launch(modelData)
                    onLaunchNew: Apps.launch(modelData)
                    onMenuRequested: root.openMenu(pinnedIcon, modelData, windows, label)
                    onCycle: delta => root.cycle(windows, delta)
                    onHoverChanged: hovering => root.hoverIcon(pinnedIcon, hovering, modelData, windows, label)
                    onDropped: pos => root.reorderPinned(modelData, pos)
                }
            }

            Separator { visible: root.unpinnedWindows.length > 0 }

            Repeater {
                model: root.unpinnedWindows

                DockIcon {
                    id: unpinnedIcon

                    required property var modelData

                    iconSource: Icons.getAppIcon(modelData.lastIpcObject?.class ?? "", "image-missing")
                    label: root.appName(modelData)
                    windows: [modelData]
                    minimized: root.isMinimized(modelData)
                    urgent: Hyprland.isUrgent(modelData)
                    onActivated: root.activate([modelData])
                    onLaunchNew: root.focusWindow(modelData)
                    onMenuRequested: root.openMenu(unpinnedIcon, DesktopEntries.heuristicLookup(modelData.lastIpcObject?.class ?? ""), [modelData], label)
                    onHoverChanged: hovering => root.hoverIcon(unpinnedIcon, hovering, null, [modelData], label)
                }
            }
        }

        // ── Right: tray, status, clock, power, show desktop ──────────────────
        RowLayout {
            id: rightRow

            anchors.right: parent.right
            anchors.rightMargin: Config.border.rounding
            anchors.verticalCenter: parent.verticalCenter
            spacing: Appearance.spacing.normal

            Repeater {
                model: SystemTray.items

                IconImage {
                    id: tray

                    required property SystemTrayItem modelData

                    implicitSize: Appearance.font.size.larger * 1.4
                    source: modelData.icon
                    Layout.alignment: Qt.AlignVCenter

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: event => {
                            if (event.button === Qt.LeftButton)
                                tray.modelData.activate();
                            else if (tray.modelData.hasMenu)
                                tray.modelData.display(QsWindow.window, tray.mapToItem(null, 0, 0).x, tray.mapToItem(null, 0, 0).y);
                        }
                    }
                }
            }

            Clickable {
                onClicked: WindowFactory.create(null, { active: "network" })

                MaterialIcon {
                    anchors.centerIn: parent
                    animate: true
                    text: Network.active ? Icons.getNetworkIcon(Network.active.strength ?? 0) : "wifi_off"
                    color: Colours.palette.m3secondary
                }
            }

            Clickable {
                onClicked: WindowFactory.create(null, { active: "bluetooth" })

                MaterialIcon {
                    anchors.centerIn: parent
                    animate: true
                    text: !Bluetooth.defaultAdapter?.enabled ? "bluetooth_disabled" : Bluetooth.devices.values.some(d => d.connected) ? "bluetooth_connected" : "bluetooth"
                    color: Colours.palette.m3secondary
                }
            }

            Row {
                visible: UPower.displayDevice.isLaptopBattery
                spacing: 2
                Layout.alignment: Qt.AlignVCenter

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    animate: true
                    fill: 1
                    text: {
                        const perc = UPower.displayDevice.percentage;
                        const charging = !UPower.onBattery;
                        if (perc === 1)
                            return charging ? "battery_charging_full" : "battery_full";
                        let level = Math.floor(perc * 7);
                        if (charging && (level === 4 || level === 1))
                            level--;
                        return charging ? `battery_charging_${(level + 3) * 10}` : `battery_${level}_bar`;
                    }
                    color: !UPower.onBattery || UPower.displayDevice.percentage > 0.2 ? Colours.palette.m3secondary : Colours.palette.m3error
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${Math.round(UPower.displayDevice.percentage * 100)}%`
                    font.pointSize: Appearance.font.size.small
                    color: Colours.palette.m3secondary
                }
            }

            Clickable {
                implicitWidth: clock.implicitWidth + Appearance.padding.normal * 2
                onClicked: root.toggle("dashboard")

                StyledText {
                    id: clock

                    anchors.centerIn: parent
                    text: Time.format(Config.services.useTwelveHourClock ? "hh:mm A" : "hh:mm")
                    font.family: Appearance.font.family.mono
                    font.pointSize: Appearance.font.size.normal
                    color: Colours.palette.m3tertiary
                }
            }

            Clickable {
                onClicked: root.toggle("session")

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "power_settings_new"
                    color: Colours.palette.m3error
                    font.bold: true
                }
            }

            // Show desktop (Windows' far-right sliver): parks this workspace's windows, click again restores
            Clickable {
                implicitWidth: Config.dock.height * 0.35
                onClicked: root.showDesktop()

                StyledRect {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                    implicitWidth: 2
                    implicitHeight: Config.dock.height * 0.5
                    radius: 1
                    color: root.parkedByShowDesktop.length > 0 ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
                }
            }
        }
    }

    // Round hover/click target for the icons in the bar
    component Clickable: Item {
        id: clickable

        signal clicked

        implicitWidth: Config.dock.height * 0.7
        implicitHeight: Config.dock.height * 0.7
        Layout.alignment: Qt.AlignVCenter

        StateLayer {
            radius: Appearance.rounding.full
            function onClicked(): void {
                clickable.clicked();
            }
        }
    }

    component Separator: StyledRect {
        implicitWidth: 2
        implicitHeight: Config.dock.height * 0.5
        radius: 1
        color: Colours.palette.m3outlineVariant
        Layout.alignment: Qt.AlignVCenter
    }

    component Anim: NumberAnimation {
        duration: Appearance.anim.durations.normal
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Appearance.anim.curves.standard
    }
}
