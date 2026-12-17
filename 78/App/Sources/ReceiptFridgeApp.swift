import SwiftUI

@main
struct ReceiptFridgeApp: App {
    @State private var library = Library()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(library)
                .tint(.teal)
        }
    }
}
