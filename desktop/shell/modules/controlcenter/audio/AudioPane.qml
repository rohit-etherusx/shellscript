pragma ComponentBehavior: Bound

import qs.components
import qs.components.controls
import qs.components.containers
import qs.services
import qs.config
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

// Audio: output volume/mute, output device list, input volume/mute, input device list.
// Click a device to make it the default.
Item {
    id: root

    anchors.fill: parent

    StyledFlickable {
        anchors.fill: parent
        anchors.margins: Appearance.padding.large + Appearance.padding.normal
        contentHeight: layout.implicitHeight
        clip: true

        ColumnLayout {
            id: layout

            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Appearance.spacing.small

            Section {
                title: qsTr("Output")
                node: Audio.sink
                muted: Audio.muted
                volume: Audio.volume
                onSetVolume: v => Audio.setVolume(v)
            }

            Repeater {
                model: Audio.sinks

                DeviceRow {
                    required property PwNode modelData

                    node: modelData
                    active: Audio.sink?.id === modelData.id
                    icon: "speaker"
                    onClicked: Audio.setAudioSink(modelData)
                }
            }

            Section {
                Layout.topMargin: Appearance.spacing.large
                title: qsTr("Input")
                node: Audio.source
                muted: Audio.sourceMuted
                volume: Audio.sourceVolume
                onSetVolume: v => Audio.setSourceVolume(v)
            }

            Repeater {
                model: Audio.sources

                DeviceRow {
                    required property PwNode modelData

                    node: modelData
                    active: Audio.source?.id === modelData.id
                    icon: "mic"
                    onClicked: Audio.setAudioSource(modelData)
                }
            }
        }
    }

    // Heading + mute switch + volume slider for the default node of one direction
    component Section: ColumnLayout {
        id: section

        required property string title
        required property PwNode node
        required property bool muted
        required property real volume
        signal setVolume(real value)

        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        RowLayout {
            spacing: Appearance.spacing.normal

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                StyledText {
                    text: section.title
                    font.pointSize: Appearance.font.size.large
                    font.weight: 500
                }

                StyledText {
                    Layout.fillWidth: true
                    text: section.node ? (section.muted ? qsTr("%1 · Muted").arg(section.node.description) : section.node.description) : qsTr("No device")
                    color: Colours.palette.m3outline
                    elide: Text.ElideRight
                }
            }

            StyledSwitch {
                checked: !section.muted
                onToggled: Audio.setMuted(section.node, !checked)
            }
        }

        CustomMouseArea {
            Layout.fillWidth: true
            implicitHeight: Appearance.padding.normal * 3

            onWheel: event => section.setVolume(section.volume + (event.angleDelta.y > 0 ? 1 : -1) * Config.services.audioIncrement)

            StyledSlider {
                anchors.left: parent.left
                anchors.right: parent.right
                implicitHeight: parent.implicitHeight
                enabled: section.node !== null
                opacity: section.muted ? 0.5 : 1

                value: section.volume
                onMoved: section.setVolume(value)

                Behavior on value {
                    NumberAnimation {
                        duration: Appearance.anim.durations.normal
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Appearance.anim.curves.standard
                    }
                }
            }
        }

        StyledText {
            text: qsTr("Devices")
            font.pointSize: Appearance.font.size.larger
            font.weight: 500
        }
    }

    component DeviceRow: StyledRect {
        id: row

        required property PwNode node
        required property bool active
        required property string icon
        signal clicked

        Layout.fillWidth: true
        implicitHeight: inner.implicitHeight + Appearance.padding.normal * 2
        radius: Appearance.rounding.normal
        color: active ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainer

        StateLayer {
            function onClicked(): void {
                row.clicked();
            }
        }

        RowLayout {
            id: inner

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Appearance.padding.normal
            spacing: Appearance.spacing.normal

            MaterialIcon {
                text: row.icon
                color: row.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                font.pointSize: Appearance.font.size.large
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: row.node.description
                    elide: Text.ElideRight
                    color: row.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                }

                StyledText {
                    Layout.fillWidth: true
                    text: (row.active ? qsTr("Default · ") : "") + row.node.name
                    color: Colours.palette.m3outline
                    font.pointSize: Appearance.font.size.small
                    elide: Text.ElideRight
                }
            }

            MaterialIcon {
                visible: row.active
                text: "check"
                color: Colours.palette.m3onPrimaryContainer
            }
        }
    }
}
