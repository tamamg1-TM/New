import Charts
import SceneKit
import SwiftUI

struct TableEditorView: View {
    @Binding var table: TableBlock
    @State private var csv = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Table")
                .font(.headline)
            ForEach(table.rows.indices, id: \.self) { r in
                HStack {
                    ForEach(table.headers.indices, id: \.self) { c in
                        TextField(
                            table.headers[c],
                            text: binding(r: r, c: c)
                        )
                        .textFieldStyle(.roundedBorder)
                    }
                }
            }
            HStack {
                Button("Add row") {
                    table.rows.append(Array(repeating: "", count: table.headers.count))
                }
                Button("Import CSV") {
                    table = CSVService.importCSV(csv)
                }
                ShareLink(item: CSVService.exportTable(table)) {
                    Label("Export CSV", systemImage: "square.and.arrow.up")
                }
            }
            .buttonStyle(.bordered)
            TextEditor(text: $csv)
                .frame(height: 72)
                .border(Color.black.opacity(0.08))
        }
    }

    private func binding(r: Int, c: Int) -> Binding<String> {
        Binding(
            get: {
                guard table.rows.indices.contains(r), table.rows[r].indices.contains(c) else { return "" }
                return table.rows[r][c]
            },
            set: { table.rows[r][c] = $0 }
        )
    }
}

struct ChartStudioView: View {
    var chart: ChartBlock
    @State private var show3D = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Charts")
                    .font(.headline)
                Spacer()
                Toggle("3D", isOn: $show3D)
                    .toggleStyle(.switch)
                    .labelsHidden()
                Text(show3D ? "Scene" : "Plane")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if show3D {
                Chart3DView(chart: chart)
                    .frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                Chart {
                    ForEach(chart.series, id: \.name) { series in
                        ForEach(Array(series.values.enumerated()), id: \.offset) { idx, value in
                            LineMark(
                                x: .value("Day", chart.categories[safe: idx] ?? "\(idx)"),
                                y: .value(series.name, value)
                            )
                            .foregroundStyle(by: .value("Series", series.name))
                            AreaMark(
                                x: .value("Day", chart.categories[safe: idx] ?? "\(idx)"),
                                y: .value(series.name, value)
                            )
                            .foregroundStyle(by: .value("Series", series.name))
                            .opacity(0.12)
                        }
                    }
                }
                .frame(height: 180)
            }
        }
    }
}

struct Chart3DView: UIViewRepresentable {
    var chart: ChartBlock

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = SCNScene()
        view.backgroundColor = .clear
        view.allowsCameraControl = true
        view.autoenablesDefaultLighting = true
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        let scene = SCNScene()
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.position = SCNVector3(6, 8, 14)
        camera.look(at: SCNVector3(4, 1, 0))
        scene.rootNode.addChildNode(camera)

        for (s, series) in chart.series.enumerated() {
            for (i, value) in series.values.enumerated() {
                let height = CGFloat(max(value, 0.2)) * 0.35
                let box = SCNBox(width: 0.6, height: height, length: 0.6, chamferRadius: 0.04)
                box.firstMaterial?.diffuse.contents = s == 0
                    ? UIColor(red: 0.18, green: 0.42, blue: 0.72, alpha: 1)
                    : UIColor(red: 0.72, green: 0.42, blue: 0.18, alpha: 1)
                let node = SCNNode(geometry: box)
                node.position = SCNVector3(Float(i) * 1.2, Float(height) / 2, Float(s) * 1.4)
                scene.rootNode.addChildNode(node)
            }
        }
        view.scene = scene
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
