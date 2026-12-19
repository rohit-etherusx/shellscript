pragma ComponentBehavior: Bound

import qs.components
import qs.components.controls
import qs.components.containers
import qs.services
import qs.config
import qs.utils
import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

// Wi-Fi: power toggle, rescan, the network list. Click a network to connect; a secured
// network without a saved profile asks for its password inline. The connected one
// offers disconnect.
Item {
    id: root

    // SSID whose password field is open
    property string askingFor
    readonly property list<var> sorted: [...Network.networks].sort((a, b) => (b.active - a.active) || (b.strength - a.strength))

    anchors.fill: parent

    function connect(net: var, password: string): void {
        root.askingFor = "";
        Network.connectToNetwork(net.ssid, password);
    }

    Connections {
        target: Network

        function onLastErrorChanged(): void {
            // A secured network failed (missing or wrong key, handshake, ...): open the
            // password field for it. nmcli's wording varies, so any failure counts.
            const failed = root.sorted.find(n => n.ssid === root.lastTried);
            if (Network.lastError !== "" && failed?.isSecure)
                root.askingFor = root.lastTried;
        }
    }
    property string lastTried

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.padding.large + Appearance.padding.normal
        spacing: Appearance.spacing.small

        RowLayout {
            spacing: Appearance.spacing.normal

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                StyledText {
                    text: qsTr("Wi-Fi")
                    font.pointSize: Appearance.font.size.large
                    font.weight: 500
                }

                StyledText {
                    text: Network.active ? qsTr("Connected to %1").arg(Network.active.ssid) : Network.wifiEnabled ? qsTr("Not connected") : qsTr("Wi-Fi is off")
                    color: Colours.palette.m3outline
                }
            }

            StyledSwitch {
                checked: Network.wifiEnabled
                onToggled: Network.enableWifi(checked)
            }

            StyledRect {
                implicitWidth: implicitHeight
                implicitHeight: scanIcon.implicitHeight + Appearance.padding.normal * 2
                radius: Appearance.rounding.full
                color: Network.scanning ? Colours.palette.m3secondary : Colours.palette.m3secondaryContainer

                StateLayer {
                    color: Network.scanning ? Colours.palette.m3onSecondary : Colours.palette.m3onSecondaryContainer
                    disabled: Network.scanning || !Network.wifiEnabled
                    function onClicked(): void {
                        Network.rescanWifi();
                    }
                }

                MaterialIcon {
                    id: scanIcon

                    anchors.centerIn: parent
                    text: "refresh"
                    color: Network.scanning ? Colours.palette.m3onSecondary : Colours.palette.m3onSecondaryContainer
                }
            }
        }

        StyledText {
            Layout.topMargin: Appearance.spacing.normal
            visible: Network.lastError !== ""
            Layout.fillWidth: true
            text: Network.lastError
            color: Colours.palette.m3error
            wrapMode: Text.Wrap
        }

        StyledText {
            Layout.topMargin: Appearance.spacing.normal
            text: qsTr("Networks (%1)").arg(Network.networks.length)
            font.pointSize: Appearance.font.size.larger
            font.weight: 500
        }

        StyledListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: Appearance.spacing.small / 2
            model: ScriptModel {
                values: root.sorted
            }

            ScrollBar.vertical: StyledScrollBar {}

            delegate: StyledRect {
                id: row

                required property var modelData
                readonly property bool connecting: Network.connecting === modelData.ssid
                readonly property bool asking: root.askingFor === modelData.ssid

                anchors.left: parent.left
                anchors.right: parent.right
                implicitHeight: inner.implicitHeight + Appearance.padding.normal * 2
                radius: Appearance.rounding.normal
                color: modelData.active ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainer

                StateLayer {
                    disabled: Network.connecting !== ""
                    function onClicked(): void {
                        if (row.modelData.active)
                            return;
                        root.lastTried = row.modelData.ssid;
                        if (row.asking)
                            root.askingFor = "";
                        else
                            root.connect(row.modelData, "");
                    }
                }

                ColumnLayout {
                    id: inner

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Appearance.padding.normal
                    spacing: Appearance.spacing.small

                    RowLayout {
                        spacing: Appearance.spacing.normal

                        MaterialIcon {
                            text: Icons.getNetworkIcon(row.modelData.strength)
                            color: row.modelData.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                            font.pointSize: Appearance.font.size.large
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            StyledText {
                                Layout.fillWidth: true
                                text: row.modelData.ssid
                                elide: Text.ElideRight
                                color: row.modelData.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: (row.modelData.active ? qsTr("Connected · ") : "") + (row.modelData.isSecure ? row.modelData.security : qsTr("Open")) + " · " + row.modelData.strength + "%" + (row.modelData.frequency > 4000 ? " · 5 GHz" : " · 2.4 GHz")
                                color: Colours.palette.m3outline
                                font.pointSize: Appearance.font.size.small
                                elide: Text.ElideRight
                            }
                        }

                        MaterialIcon {
                            visible: row.modelData.isSecure && !row.modelData.active
                            text: "lock"
                            color: Colours.palette.m3outline
                        }

                        StyledBusyIndicator {
                            visible: row.connecting
                            running: row.connecting
                            implicitWidth: Appearance.font.size.large
                            implicitHeight: Appearance.font.size.large
                        }

                        StyledRect {
                            visible: row.modelData.active
                            implicitWidth: disconnectLabel.implicitWidth + Appearance.padding.normal * 2
                            implicitHeight: disconnectLabel.implicitHeight + Appearance.padding.smaller * 2
                            radius: Appearance.rounding.full
                            color: Colours.palette.m3primary

                            StateLayer {
                                color: Colours.palette.m3onPrimary
                                function onClicked(): void {
                                    Network.disconnectFromNetwork();
                                }
                            }

                            StyledText {
                                id: disconnectLabel

                                anchors.centerIn: parent
                                text: qsTr("Disconnect")
                                color: Colours.palette.m3onPrimary
                                font.pointSize: Appearance.font.size.small
                            }
                        }
                    }

                    RowLayout {
                        visible: row.asking
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.normal

                        StyledTextField {
                            id: password

                            Layout.fillWidth: true
                            placeholderText: qsTr("Password for %1").arg(row.modelData.ssid)
                            echoMode: TextInput.Password
                            leftPadding: Appearance.padding.normal
                            rightPadding: Appearance.padding.normal
                            onVisibleChanged: if (visible) forceActiveFocus()
                            onAccepted: root.connect(row.modelData, text)

                            background: StyledRect {
                                radius: Appearance.rounding.small
                                color: Colours.tPalette.m3surfaceContainerHigh
                                border.width: 2
                                border.color: Colours.palette.m3primary
                            }
                        }

                        StyledRect {
                            implicitWidth: connectLabel.implicitWidth + Appearance.padding.normal * 2
                            implicitHeight: password.implicitHeight
                            radius: Appearance.rounding.small
                            color: Colours.palette.m3primary

                            StateLayer {
                                color: Colours.palette.m3onPrimary
                                function onClicked(): void {
                                    root.connect(row.modelData, password.text);
                                }
                            }

                            StyledText {
                                id: connectLabel

                                anchors.centerIn: parent
                                text: qsTr("Connect")
                                color: Colours.palette.m3onPrimary
                            }
                        }
                    }
                }
            }
        }
    }
}
