import Quickshell.Io

// Bottom taskbar (Shellscape addition; Caelestia has no dock).
JsonObject {
    property bool enabled: true
    property int height: 44
    property int iconSize: 28
    property int labelWidth: 120  // max width of the app name shown next to running apps
    property int previewWidth: 240  // live window preview in the hover tooltip
    // Desktop entry ids (the .desktop file name without ".desktop"). Missing apps are skipped.
    property list<string> pinned: ["kitty", "thunar", "com.microsoft.VSCode", "brave-browser", "google-chrome", "net.lutris.Lutris", "steam"]
}
