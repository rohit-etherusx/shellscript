pragma ComponentBehavior: Bound

import qs.components
import qs.components.containers
import qs.services
import qs.config
import qs.modules.bar
import qs.modules.dock
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland as HL
import QtQuick
import QtQuick.Effects

Variants {
    model: Quickshell.screens

    Scope {
        id: scope

        required property ShellScreen modelData

        Exclusions {
            screen: scope.modelData
            bar: bar
        }

        StyledWindow {
            id: win

            screen: scope.modelData
            name: "drawers"
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: visibilities.launcher || visibilities.session || visibilities.overview ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            mask: Region {
                x: bar.implicitWidth
                y: Config.border.thickness
                width: win.width - bar.implicitWidth - Config.border.thickness
                height: win.height - Config.border.thickness - Config.bottomInset
                intersection: Intersection.Xor

                regions: regions.instances
            }

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            Variants {
                id: regions

                model: panels.children

                Region {
                    required property Item modelData

                    x: modelData.x + bar.implicitWidth
                    y: modelData.y + Config.border.thickness
                    width: modelData.width
                    height: modelData.height
                    intersection: Intersection.Subtract
                }
            }

            // Self-heal: after a scale/mode change (e.g. docking to a TV) the compositor
            // sometimes never re-configures this full-screen layer, so it keeps the old
            // size and the taskbar ends up below the visible area. If the window and the
            // monitor's logical size disagree twice in a row, reload the shell.
            Timer {
                property int strikes

                interval: 2000
                running: true
                repeat: true
                onTriggered: {
                    const m = Hyprland.monitorFor(scope.modelData)?.lastIpcObject;
                    if (!m || !m.scale)
                        return;
                    const rotated = m.transform % 2 === 1;
                    const lw = Math.round((rotated ? m.height : m.width) / m.scale);
                    const lh = Math.round((rotated ? m.width : m.height) / m.scale);
                    if (Math.abs(lw - win.width) > 1 || Math.abs(lh - win.height) > 1) {
                        if (++strikes >= 2) {
                            console.warn(`[drawers] ${scope.modelData.name}: window ${win.width}x${win.height} but monitor is ${lw}x${lh}, reloading shell`);
                            strikes = 0;
                            Quickshell.reload(true);
                        }
                    } else {
                        strikes = 0;
                    }
                }
            }

            HL.HyprlandFocusGrab {
                active: (visibilities.launcher && Config.launcher.enabled) || (visibilities.session && Config.session.enabled) || visibilities.overview
                windows: [win]
                onCleared: {
                    visibilities.launcher = false;
                    visibilities.session = false;
                    visibilities.overview = false;
                }
            }

            StyledRect {
                anchors.fill: parent
                opacity: (visibilities.session && Config.session.enabled) || visibilities.overview ? 0.5 : 0
                color: Colours.palette.m3scrim

                Behavior on opacity {
                    NumberAnimation {
                        duration: Appearance.anim.durations.normal
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Appearance.anim.curves.standard
                    }
                }
            }

            Item {
                anchors.fill: parent
                opacity: Colours.transparency.enabled ? Colours.transparency.base : 1
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    blurMax: 15
                    shadowColor: Qt.alpha(Colours.palette.m3shadow, 0.7)
                }

                Border {
                    bar: bar
                }

                Backgrounds {
                    panels: panels
                    bar: bar
                }
            }

            PersistentProperties {
                id: visibilities

                property bool osd
                property bool session
                property bool launcher
                property bool dashboard
                property bool utilities
                property bool overview

                Component.onCompleted: Visibilities.load(scope.modelData, this)
            }

            Interactions {
                screen: scope.modelData
                popouts: panels.popouts
                visibilities: visibilities
                panels: panels
                bar: bar

                Panels {
                    id: panels

                    screen: scope.modelData
                    visibilities: visibilities
                    bar: bar
                }

                BarWrapper {
                    id: bar

                    anchors.top: parent.top
                    anchors.bottom: parent.bottom

                    screen: scope.modelData
                    visibilities: visibilities
                    popouts: panels.popouts
                }
            }

            Dock {
                visible: Config.dock.enabled
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Config.bottomInset

                screen: scope.modelData
                visibilities: visibilities
            }
        }
    }
}
