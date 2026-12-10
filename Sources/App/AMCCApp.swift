import SwiftUI

@main
struct AMCCApp: App {
    @State private var model: AppModel
    @State private var connectivity: ConnectivityMonitor
    @State private var notices: NoticeReadStore

    init() {
        PortalAppearance.apply()
        // Nil unless a Debug build was launched with -AMCCDemo YES.
        let demo = DemoLaunch.current
        _model = State(initialValue: AppModel(demo: demo))
        _connectivity = State(initialValue: ConnectivityMonitor(forcedOffline: demo?.screen == .offline))
        let readState = demo == nil ? UserDefaults.standard : DemoLaunch.freshDefaults()
        _notices = State(initialValue: NoticeReadStore(defaults: readState))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(connectivity)
                .environment(notices)
                .onAppear {
                    #if DEBUG
                    if let demo = DemoLaunch.current, demo.showsTag { SampleDataMarker.show() }
                    #endif
                }
        }
    }
}
