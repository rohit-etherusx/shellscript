import qs.components
import qs.services
import qs.config
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

// One dock entry: icon and a dot per open window (max 3). Running apps expand
// to show their name next to the icon, like a classic taskbar button.
// Left click: focus / minimize / cycle (see Dock.activate). Scroll: cycle windows.
Item {
    id: root

    property string iconSource
    property list<var> windows
    property bool minimized  // every window is parked on special:minimized
    property string label
    readonly property bool expanded: windows.length > 0 && label !== ""

    signal activated
    signal launchNew
    signal togglePin
    signal cycle(int delta)

    implicitWidth: Config.dock.iconSize + Appearance.padding.small * 2 + (expanded ? name.width + Appearance.spacing.small + Appearance.padding.small : 0)
    implicitHeight: Config.dock.height
    Layout.alignment: Qt.AlignVCenter

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Appearance.anim.durations.normal
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.anim.curves.standard
        }
    }

    StyledRect {
        anchors.fill: parent
        anchors.topMargin: Appearance.padding.smaller
        anchors.bottomMargin: Appearance.padding.smaller
        radius: Appearance.rounding.normal
        color: root.windows.some(w => w === Hyprland.activeToplevel) ? Colours.layer(Colours.palette.m3surfaceContainerHighest, 2) : "transparent"

        StateLayer {
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            function onClicked(event): void {
                if (event.button === Qt.RightButton)
                    root.togglePin();
                else if (event.button === Qt.MiddleButton)
                    root.launchNew();
                else
                    root.activated();
            }
            onWheel: event => root.windows.length > 1 && root.cycle(event.angleDelta.y > 0 ? -1 : 1)
        }
    }

    IconImage {
        id: icon

        anchors.left: parent.left
        anchors.leftMargin: Appearance.padding.small
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -2
        implicitSize: Config.dock.iconSize
        source: root.iconSource
        scale: hover.containsMouse ? 1.12 : 1
        opacity: root.minimized ? 0.4 : 1

        Behavior on scale {
            NumberAnimation {
                duration: Appearance.anim.durations.small
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.anim.durations.normal
            }
        }
    }

    StyledText {
        id: name

        anchors.left: icon.right
        anchors.leftMargin: Appearance.spacing.small
        anchors.verticalCenter: icon.verticalCenter
        visible: root.expanded
        width: Math.min(implicitWidth, Config.dock.labelWidth)
        text: root.label
        elide: Text.ElideRight
        font.pointSize: Appearance.font.size.small
        color: root.minimized ? Colours.palette.m3outline : Colours.palette.m3onSurface
    }

    MouseArea {
        id: hover

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }

    Row {
        anchors.horizontalCenter: icon.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        spacing: 3

        Repeater {
            model: Math.min(root.windows.length, 3)

            StyledRect {
                implicitWidth: 5
                implicitHeight: 5
                radius: 3
                color: root.minimized ? Colours.palette.m3outline : Colours.palette.m3primary
            }
        }
    }
}
