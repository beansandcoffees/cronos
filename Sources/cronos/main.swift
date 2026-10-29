import AppKit

// Entry point of crønøs.
//
// The process starts on the main thread, so it is safe to assume MainActor
// isolation for the AppKit setup below.

MainActor.assumeIsolated {
    let app = NSApplication.shared
    #if DEBUG
    print("[main-start] args=\(CommandLine.arguments)"); fflush(stdout)
    #endif

    // Development-only flip animation demo (`--flip-demo`), see
    // FlipDemoSupport.swift. It runs before the production clock is created
    // so it never interferes with the real clock window, and it only exists
    // in DEBUG builds.
    #if DEBUG
    if FlipDemo.isRequested() {
        app.setActivationPolicy(.accessory)
        FlipDemo.run()
        app.run()
        return
    }
    #endif

    let delegate = AppDelegate()
    app.delegate = delegate

    // LSUIElement already hides the app from the Dock inside a proper bundle;
    // this also covers bare `swift run` during development.
    app.setActivationPolicy(.accessory)

    app.run()
}
