import PencilKit
import SwiftUI
import VisionKit

struct PaperBackgroundView: View {
    var paper: PaperSettings

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper.color))
            let step = CGFloat(max(paper.spacing, 12))
            var pattern = Path()
            switch paper.kind {
            case .blank:
                break
            case .lined:
                var y: CGFloat = step
                while y < size.height {
                    pattern.move(to: CGPoint(x: 0, y: y))
                    pattern.addLine(to: CGPoint(x: size.width, y: y))
                    y += step
                }
            case .grid:
                var x: CGFloat = step
                while x < size.width {
                    pattern.move(to: CGPoint(x: x, y: 0))
                    pattern.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
                var y: CGFloat = step
                while y < size.height {
                    pattern.move(to: CGPoint(x: 0, y: y))
                    pattern.addLine(to: CGPoint(x: size.width, y: y))
                    y += step
                }
            case .dotted:
                var y: CGFloat = step
                while y < size.height {
                    var x: CGFloat = step
                    while x < size.width {
                        pattern.addEllipse(in: CGRect(x: x - 0.8, y: y - 0.8, width: 1.6, height: 1.6))
                        x += step
                    }
                    y += step
                }
            }
            context.stroke(pattern, with: .color(.black.opacity(0.12)), lineWidth: paper.kind == .dotted ? 1.4 : 0.6)
        }
        .allowsHitTesting(false)
    }
}

struct PencilCanvasView: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    var ink: UIColor
    var onStroke: (PKStroke) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> PKCanvasView {
        let view = PKCanvasView()
        view.backgroundColor = .clear
        view.isOpaque = false
        view.drawingPolicy = .anyInput
        view.tool = PKInkingTool(.pen, color: ink, width: 3.4)
        view.drawing = drawing
        view.delegate = context.coordinator
        let bar = PKToolPicker()
        bar.addObserver(view)
        bar.setVisible(true, forFirstResponder: view)
        DispatchQueue.main.async { view.becomeFirstResponder() }
        context.coordinator.toolPicker = bar
        return view
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {
        if view.drawing.dataRepresentation() != drawing.dataRepresentation() {
            view.drawing = drawing
        }
        view.tool = PKInkingTool(.pen, color: ink, width: 3.4)
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: PencilCanvasView
        var toolPicker: PKToolPicker?
        private var count: Int = 0

        init(_ parent: PencilCanvasView) { self.parent = parent }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            parent.drawing = canvasView.drawing
            let strokes = canvasView.drawing.strokes
            if strokes.count > count, let last = strokes.last {
                parent.onStroke(last)
            }
            count = strokes.count
        }
    }
}

struct CanvasWorkspaceView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var page: Page
    var onRecognize: (String) -> Void

    var body: some View {
        ZStack {
            PaperBackgroundView(paper: page.paper)
            PencilCanvasView(
                drawing: Binding(
                    get: { page.drawing },
                    set: { page.drawing = $0 }
                ),
                ink: UIColor(model.inkColor)
            ) { stroke in
                if let (shape, rebuilt) = ShapeRecognizer.recognize(stroke) {
                    var drawing = page.drawing
                    if !drawing.strokes.isEmpty {
                        drawing.strokes.removeLast()
                    }
                    drawing.strokes.append(rebuilt)
                    page.drawing = drawing
                    onRecognize(shape.rawValue)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.black.opacity(0.08), lineWidth: 1)
        )
    }
}

struct DocumentScannerHost: UIViewControllerRepresentable {
    var onFinish: (String) -> Void
    var onCancel: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish, onCancel: onCancel) }

    func makeUIViewController(context: Context) -> UIViewController {
        if VNDocumentCameraViewController.isSupported {
            let vc = VNDocumentCameraViewController()
            vc.delegate = context.coordinator
            return vc
        }
        let alert = UIAlertController(
            title: "Scanner unavailable",
            message: "VisionKit needs a camera device. A sample scan was added instead.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            onFinish("Mock scan: meeting board — Capture / Understand / Share.")
        })
        let host = UIViewController()
        DispatchQueue.main.async { host.present(alert, animated: true) }
        return host
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: (String) -> Void
        let onCancel: () -> Void
        init(onFinish: @escaping (String) -> Void, onCancel: @escaping () -> Void) {
            self.onFinish = onFinish
            self.onCancel = onCancel
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            controller.dismiss(animated: true, completion: onCancel)
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            controller.dismiss(animated: true) {
                self.onFinish("Scanned \(scan.pageCount) page(s) onto this notebook.")
            }
        }
    }
}
