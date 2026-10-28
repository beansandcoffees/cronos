import AppKit

// Entry point of crønøs.
//
// The process starts on the main thread, so it is safe to assume MainActor
// isolation for the AppKit setup below.

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate

    // LSUIElement already hides the app from the Dock inside a proper bundle;
    // this also covers bare `swift run` during development.
    app.setActivationPolicy(.accessory)

    app.run()
}
