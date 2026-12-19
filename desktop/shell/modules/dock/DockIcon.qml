import qs.components
import qs.services
import qs.config
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

// One dock entry: icon and a dot per open window (max 3). Running apps expand
// to show their name next to the icon, like a classic taskbar button.
// Left: Dock.activate. Right: menu. Middle: new window. Scroll: cycle windows.
// Hover: tooltip with previews. Drag left/right: reorder (pinned apps).
Item {
    id: root

    property string iconSource
    property list<var> windows
    property bool minimized  // every window is parked on special:minimized
    property bool urgent     // a window asked for attention
    property string label
    property bool draggable
    readonly property bool expanded: windows.length > 0 && label !== ""

    // true from the first real movement until the click that ends the press has been swallowed
    property bool dragging
    property point pressPos

    signal activated
    signal launchNew
    signal menuRequested
    signal cycle(int delta)
    signal hoverChanged(bool hovering)
    signal dropped(point windowPos)  // release position in window coordinates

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
        id: pill

        anchors.fill: parent
        anchors.topMargin: Appearance.padding.smaller
        anchors.bottomMargin: Appearance.padding.smaller
        radius: Appearance.rounding.normal
        color: root.windows.some(w => w === Hyprland.activeToplevel) ? Colours.layer(Colours.palette.m3surfaceContainerHighest, 2) : "transparent"

        // Attention: pulse an overlay until the window gets focus (an animation on
        // pill.color itself would replace the focus-highlight binding above)
        StyledRect {
            anchors.fill: parent
            radius: parent.radius
            color: Colours.palette.m3tertiaryContainer
            opacity: 0

            SequentialAnimation on opacity {
                running: root.urgent
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { to: 1; duration: 500 }
                NumberAnimation { to: 0; duration: 500 }
            }
        }

        StateLayer {
            id: layer

            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            function onClicked(event): void {
                if (root.dragging) {
                    root.dragging = false;  // the click that ends a drag
                    return;
                }
                if (event.button === Qt.RightButton)
                    root.menuRequested();
                else if (event.button === Qt.MiddleButton)
                    root.launchNew();
                else
                    root.activated();
            }
            onPositionChanged: event => {
                if (root.draggable && pressed && (event.buttons & Qt.LeftButton) && Math.abs(event.x - root.pressPos.x) > 12)
                    root.dragging = true;
            }
            onReleased: event => {
                if (!root.dragging)
                    return;
                const pos = mapToItem(null, event.x, event.y);
                // Deferred: the drop reorders the pinned list, which rebuilds this very item.
                // `clicked` fires right after `released` while the pointer is still inside
                // and sees dragging === true; the deferred reset covers a release outside.
                Qt.callLater(() => {
                    root.dragging = false;
                    root.dropped(pos);
                });
            }
            onWheel: event => root.windows.length > 1 && root.cycle(event.angleDelta.y > 0 ? -1 : 1)
        }

        // Not an onPressed on the StateLayer instance: that would sit beside its own ripple handler
        Connections {
            target: layer
            function onPressed(event): void {
                root.pressPos = Qt.point(event.x, event.y);
            }
        }
    }

    IconImage {
        id: icon

        anchors.left: parent.left
        anchors.leftMargin: Appearance.padding.small
        anchors.verticalCenter: parent.verticalCenter
        implicitSize: Config.dock.iconSize
        source: root.iconSource
        opacity: root.minimized ? 0.4 : 1
        // Grow on hover only for bare icons; an expanded button would scale into its label
        scale: hover.containsMouse && !root.expanded ? 1.12 : 1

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
        onContainsMouseChanged: root.hoverChanged(containsMouse)
    }

    Row {
        anchors.horizontalCenter: icon.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 1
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
