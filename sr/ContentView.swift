import SwiftUI
import PencilKit

struct ContentView: View {
    @State private var canvasView = PKCanvasView()
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        NavigationStack {
            CanvasView(canvasView: $canvasView)
                .ignoresSafeArea(.container, edges: .bottom)
                .navigationTitle("Sketchpad")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarLeading) {
                        Button(action: { undoManager?.undo() }) {
                            Image(systemName: "arrow.uturn.backward")
                        }
                        Button(action: { undoManager?.redo() }) {
                            Image(systemName: "arrow.uturn.forward")
                        }
                    }
                    
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Clear") {
                            canvasView.drawing = PKDrawing()
                        }
                        .foregroundColor(.red)
                    }
                }
        }
    }
}
