import SwiftUI

@main
struct YTDLApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var state = AppState.shared

    init() {
        // До первого кадра, иначе окно успеет нарисоваться системным шрифтом.
        Fonts.register()
    }

    var body: some Scene {
        Window("Загрузчик видео", id: "main") {
            ContentView()
                .environment(state)
                .frame(minWidth: 1120, minHeight: 680)
        }
        .defaultSize(width: 1160, height: 760)
        .windowToolbarStyle(.unified(showsTitle: false))
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Нужно при запуске голого бинарника через `swift run`.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        AppState.shared.cancelAll()
    }
}
