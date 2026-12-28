import SwiftUI
import TurnaroundUI

@main
struct TurnaroundApp: App {
    @State private var store: Store

    init() {
        #if DEBUG
        // The on-screen test names a folder for the save and the game it wants to be dealt.
        let e = ProcessInfo.processInfo.environment
        if let folder = e["TRY_DIR"] {
            let s = Store(directory: URL(fileURLWithPath: folder), till: e["TRY_PRICE"].map { .closed(price: $0) } ?? .everythingOpen())
            if let seed = e["TRY_SEED"].flatMap(UInt64.init), let cause = e["TRY_CAUSE"] { s.dealt = (seed, cause) }
            _store = State(initialValue: s); return
        }
        #endif
        _store = State(initialValue: Store())
    }

    var body: some Scene { WindowGroup { RootView(store: store) } }
}
