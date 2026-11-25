import SwiftUI

@main
struct AMCCApp: App {
    @State private var model = AppModel()
    @State private var connectivity = ConnectivityMonitor()
    @State private var notices = NoticeReadStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(connectivity)
                .environment(notices)
        }
    }
}
