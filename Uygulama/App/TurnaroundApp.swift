import SwiftUI
import TurnaroundUI

@main
struct TurnaroundApp: App {
    @State private var store: Store

    init() { _store = State(initialValue: Store()) }

    var body: some Scene { WindowGroup { RootView(store: store) } }
}
