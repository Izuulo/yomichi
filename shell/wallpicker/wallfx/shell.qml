// wallfx — a small standalone Quickshell instance that draws skwd-wall's
// wallpaper transitions. It has to outlive the picker (the wall UI quits as
// soon as it hides), so it runs on its own: skwd-wallfx.service.
//   quickshell -p <this dir>/shell.qml
import Quickshell

ShellRoot {
    WallpaperFx {}
}
