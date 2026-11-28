import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            Text("Encore")
                .navigationTitle("Encore")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { FeedbackButton() }
                }
        }
    }
}

#Preview {
    ContentView()
}
