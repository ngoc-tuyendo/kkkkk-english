import SwiftUI
#if os(macOS)
import AppKit
#endif
#if SWIFT_PACKAGE
import SpeakingCore
#endif

#if os(macOS)
private final class SpeakingMacAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
#endif

@main
struct SpeakingApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(SpeakingMacAppDelegate.self) private var appDelegate
    #endif

    var body: some Scene {
        WindowGroup("Speaking") {
            RootShellView()
                #if os(macOS)
                .frame(minWidth: 420, idealWidth: 1040, minHeight: 680, idealHeight: 760)
                #endif
        }
    }
}
