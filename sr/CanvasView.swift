import SwiftUI
import PencilKit

struct CanvasView: UIViewRepresentable {
    @Binding var canvasView: PKCanvasView
    @State private var toolPicker = PKToolPicker()

    func makeUIView(context: Context) -> PKCanvasView {
        // Allow finger/mouse drawing so you can test it on Appetize.io
        canvasView.drawingPolicy = .anyInput
        canvasView.backgroundColor = .systemBackground
        
        // Show the native floating PencilKit tool palette
        toolPicker.setVisible(true, forFirstResponder: canvasView)
        toolPicker.addObserver(canvasView)
        canvasView.becomeFirstResponder()
        
        return canvasView
    }

    func updateUIView(_ uiView: PKCanvasView, context: Context) {
        // Keep tool picker visible when SwiftUI updates
        toolPicker.setVisible(true, forFirstResponder: uiView)
        toolPicker.addObserver(uiView)
        if !uiView.isFirstResponder {
            uiView.becomeFirstResponder()
        }
    }
}
