import PencilKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @StateObject private var speech = SpeechTranscriber()
    @State private var question = "What belongs next to the pencil?"
    @State private var answer = ""
    @State private var translationLang = "zh-Hant"
    @State private var translation = ""
    @State private var showScanner = false
    @State private var exportText = ""
    @State private var showExport = false
    @State private var pdfData = Data()

    var body: some View {
        NavigationSplitView {
            List(selection: Binding(
                get: { model.selectedNotebookID },
                set: { id in
                    model.selectedNotebookID = id
                    model.selectedPageIndex = 0
                }
            )) {
                ForEach(model.notebooks) { book in
                    NavigationLink(value: book.id) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(book.title)
                                .font(.headline)
                            Text("\(book.pages.count) pages · \(book.destination.title)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Magic Notes")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        model.addNotebook()
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
        } detail: {
            if let book = model.selectedNotebook {
                GeometryReader { geo in
                    HStack(alignment: .top, spacing: 16) {
                        VStack(spacing: 12) {
                            header(book)
                            paperBar
                            CanvasWorkspaceView(
                                page: pageBinding,
                                onRecognize: { name in
                                    model.lastRecognizedShape = name
                                    model.statusMessage = "Snapped to \(name)"
                                }
                            )
                            .frame(minHeight: geo.size.height * 0.55)
                            pageBar(book)
                        }
                        .frame(maxWidth: .infinity)
                        magicRail
                            .frame(width: min(340, geo.size.width * 0.34))
                    }
                    .padding(16)
                    .background(Color(red: 0.93, green: 0.92, blue: 0.89))
                }
            } else {
                ContentUnavailableView("No notebook", systemImage: "note.text", description: Text("Create a notebook to start writing."))
            }
        }
        .sheet(isPresented: $showScanner) {
            DocumentScannerHost(
                onFinish: { note in
                    model.mutatePage { $0.scannedNote = note }
                    showScanner = false
                },
                onCancel: { showScanner = false }
            )
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showExport) {
            NavigationStack {
                ScrollView {
                    Text(exportText)
                        .font(.body.monospaced())
                        .padding()
                }
                .navigationTitle("Plain text")
            }
        }
    }

    private var pageBinding: Binding<Page> {
        Binding(
            get: { model.selectedPage ?? Page.blank(title: "Page", paper: PaperSettings()) },
            set: { newValue in
                model.mutatePage { $0 = newValue }
            }
        )
    }

    private func header(_ book: Notebook) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                TextField("Notebook", text: Binding(
                    get: { book.title },
                    set: { title in model.mutateNotebook { $0.title = title } }
                ))
                .font(.largeTitle.weight(.semibold))
                Text(model.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Picker("Save", selection: Binding(
                get: { book.destination },
                set: { dest in
                    model.mutateNotebook { $0.destination = dest }
                    do {
                        let url = try StorageRouter.provider(for: dest).save(notebook: model.selectedNotebook ?? book)
                        model.statusMessage = "Saved to \(dest.title): \(url.lastPathComponent)"
                    } catch {
                        model.statusMessage = error.localizedDescription
                    }
                }
            )) {
                ForEach(StorageDestination.allCases) { dest in
                    Text(dest.title).tag(dest)
                }
            }
            .pickerStyle(.menu)
            Button("PDF") {
                if let current = model.selectedNotebook {
                    pdfData = ExportService.pdf(notebook: current)
                    model.statusMessage = "PDF ready (\(pdfData.count) bytes)"
                }
            }
            Button("Text") {
                exportText = model.exportPlainText()
                showExport = true
            }
            ShareLink(item: csvTempURL()) {
                Text("CSV")
            }
        }
        .buttonStyle(.bordered)
    }

    private var paperBar: some View {
        HStack(spacing: 8) {
            ForEach(PaperKind.allCases) { kind in
                Button(kind.title) {
                    model.mutatePage { $0.paper.kind = kind }
                }
                .buttonStyle(.bordered)
                .tint(model.selectedPage?.paper.kind == kind ? .primary : .secondary)
            }
            Slider(
                value: Binding(
                    get: { model.selectedPage?.paper.spacing ?? 28 },
                    set: { spacing in model.mutatePage { $0.paper.spacing = spacing } }
                ),
                in: 16...48
            )
            .frame(width: 120)
            ColorPicker(
                "Paper",
                selection: Binding(
                    get: { model.selectedPage?.paper.color ?? .white },
                    set: { color in
                        var hue: CGFloat = 0, sat: CGFloat = 0, bri: CGFloat = 0, a: CGFloat = 0
                        UIColor(color).getHue(&hue, saturation: &sat, brightness: &bri, alpha: &a)
                        model.mutatePage {
                            $0.paper.hue = Double(hue)
                            $0.paper.saturation = Double(sat)
                            $0.paper.brightness = Double(bri)
                        }
                    }
                ),
                supportsOpacity: false
            )
            .labelsHidden()
            if !model.lastRecognizedShape.isEmpty {
                Text("Shape: \(model.lastRecognizedShape)")
                    .font(.caption.monospaced())
            }
        }
    }

    private func pageBar(_ book: Notebook) -> some View {
        HStack {
            ForEach(Array(book.pages.enumerated()), id: \.element.id) { idx, page in
                Button(page.title) {
                    model.selectedPageIndex = idx
                }
                .buttonStyle(.bordered)
                .opacity(idx == model.selectedPageIndex ? 1 : 0.55)
            }
            Button {
                model.addPage()
            } label: {
                Image(systemName: "plus")
            }
            .buttonStyle(.bordered)
        }
    }

    private var magicRail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                let page = model.selectedPage ?? Page.blank(title: "Page", paper: PaperSettings())
                let summary = MagicEngine.summarize(page: page)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Magic Summary")
                        .font(.headline)
                    Text(summary.headline)
                        .font(.subheadline.weight(.semibold))
                    ForEach(summary.bullets, id: \.self) { bullet in
                        Text("– \(bullet)")
                            .font(.footnote)
                    }
                    Text("Language \(summary.language)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Voice")
                        .font(.headline)
                    Text(speech.liveText.isEmpty ? page.transcription : speech.liveText)
                        .font(.footnote)
                    if let err = speech.errorMessage {
                        Text(err).font(.caption).foregroundStyle(.secondary)
                    }
                    Button(speech.isRecording ? "Stop" : "Record") {
                        if speech.isRecording {
                            speech.stop()
                            model.mutatePage { $0.transcription = speech.liveText }
                        } else {
                            speech.start()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(12)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Ask the page")
                        .font(.headline)
                    TextField("Question", text: $question)
                        .textFieldStyle(.roundedBorder)
                    Button("Answer") {
                        answer = MagicEngine.answer(question: question, page: page)
                    }
                    if !answer.isEmpty {
                        Text(answer).font(.footnote)
                    }
                }
                .padding(12)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Translate")
                        .font(.headline)
                    Picker("Language", selection: $translationLang) {
                        Text("中文").tag("zh-Hant")
                        Text("日本語").tag("ja")
                        Text("Español").tag("es")
                        Text("Français").tag("fr")
                    }
                    Button("Translate page") {
                        translation = MagicEngine.translate(page: page, to: translationLang)
                    }
                    if !translation.isEmpty {
                        Text(translation).font(.footnote)
                    }
                }
                .padding(12)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Flashcards")
                        .font(.headline)
                    ForEach(MagicEngine.flashcards(page: page)) { card in
                        VStack(alignment: .leading) {
                            Text(card.front).font(.caption.weight(.semibold))
                            Text(card.back).font(.caption)
                        }
                    }
                }
                .padding(12)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))

                if var table = page.table {
                    TableEditorView(table: Binding(
                        get: { table },
                        set: { newTable in
                            table = newTable
                            model.mutatePage { $0.table = newTable }
                        }
                    ))
                    .padding(12)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }

                if let chart = page.chart {
                    ChartStudioView(chart: chart)
                        .padding(12)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }

                Button("Scan document") { showScanner = true }
                    .buttonStyle(.bordered)
                if !page.scannedNote.isEmpty {
                    Text(page.scannedNote).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func csvTempURL() -> URL {
        let table = model.selectedPage?.table ?? TableBlock(headers: ["Col"], rows: [["—"]])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("magic-notes.csv")
        try? CSVService.exportTable(table).data(using: .utf8)?.write(to: url)
        return url
    }
}
