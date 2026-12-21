import Combine
import Foundation
import PencilKit
import SwiftUI

enum PaperKind: String, Codable, CaseIterable, Identifiable {
    case blank, lined, grid, dotted
    var id: String { rawValue }
    var title: String {
        switch self {
        case .blank: "Blank"
        case .lined: "Lined"
        case .grid: "Grid"
        case .dotted: "Dotted"
        }
    }
}

enum StorageDestination: String, Codable, CaseIterable, Identifiable {
    case local, iCloud, googleDrive, oneDrive
    var id: String { rawValue }
    var title: String {
        switch self {
        case .local: "This Device"
        case .iCloud: "iCloud"
        case .googleDrive: "Google Drive"
        case .oneDrive: "OneDrive"
        }
    }
}

struct PaperSettings: Codable, Equatable {
    var kind: PaperKind = .dotted
    var spacing: Double = 28
    var hue: Double = 0.08
    var saturation: Double = 0.08
    var brightness: Double = 0.98

    var color: Color {
        Color(hue: hue, saturation: saturation, brightness: brightness)
    }
}

struct TableBlock: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var headers: [String]
    var rows: [[String]]
}

struct ChartSeriesBlock: Codable, Equatable {
    var name: String
    var values: [Double]
}

struct ChartBlock: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var categories: [String]
    var series: [ChartSeriesBlock]
}

struct Flashcard: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var front: String
    var back: String
}

struct Page: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var text: String
    var drawingData: Data
    var paper: PaperSettings
    var table: TableBlock?
    var chart: ChartBlock?
    var transcription: String
    var scannedNote: String

    static func blank(title: String, paper: PaperSettings) -> Page {
        Page(
            title: title,
            text: "",
            drawingData: Data(),
            paper: paper,
            table: nil,
            chart: nil,
            transcription: "",
            scannedNote: ""
        )
    }

    var drawing: PKDrawing {
        get { (try? PKDrawing(data: drawingData)) ?? PKDrawing() }
        set { drawingData = newValue.dataRepresentation() }
    }
}

struct Notebook: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var destination: StorageDestination
    var pages: [Page]
    var updatedAt: Date
}

@MainActor
final class AppModel: ObservableObject {
    @Published var notebooks: [Notebook]
    @Published var selectedNotebookID: UUID?
    @Published var selectedPageIndex: Int = 0
    @Published var inkColor: Color = Color(red: 0.12, green: 0.16, blue: 0.22)
    @Published var lastRecognizedShape: String = ""
    @Published var statusMessage: String = "Ready"

    private let storeURL: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        storeURL = docs.appendingPathComponent("magic-notes.json")
        if let data = try? Data(contentsOf: storeURL),
           let decoded = try? JSONDecoder().decode([Notebook].self, from: data),
           !decoded.isEmpty {
            notebooks = decoded
        } else {
            notebooks = [SampleNotebooks.lantern]
        }
        selectedNotebookID = notebooks.first?.id
    }

    var selectedNotebook: Notebook? {
        notebooks.first { $0.id == selectedNotebookID }
    }

    var selectedPage: Page? {
        guard let notebook = selectedNotebook,
              notebooks.first(where: { $0.id == notebook.id }) != nil,
              selectedPageIndex >= 0,
              selectedPageIndex < notebook.pages.count else { return nil }
        return notebook.pages[selectedPageIndex]
    }

    func select(_ notebook: Notebook) {
        selectedNotebookID = notebook.id
        selectedPageIndex = 0
    }

    func addNotebook() {
        let paper = PaperSettings()
        let book = Notebook(
            title: "Untitled notebook",
            destination: .local,
            pages: [Page.blank(title: "Page 1", paper: paper)],
            updatedAt: .now
        )
        notebooks.insert(book, at: 0)
        selectedNotebookID = book.id
        selectedPageIndex = 0
        persist()
    }

    func addPage() {
        mutateNotebook { book in
            let n = book.pages.count + 1
            let paper = book.pages.last?.paper ?? PaperSettings()
            book.pages.append(Page.blank(title: "Page \(n)", paper: paper))
        }
        if let count = selectedNotebook?.pages.count {
            selectedPageIndex = count - 1
        }
    }

    func mutatePage(_ body: (inout Page) -> Void) {
        mutateNotebook { book in
            guard selectedPageIndex >= 0, selectedPageIndex < book.pages.count else { return }
            body(&book.pages[selectedPageIndex])
        }
    }

    func mutateNotebook(_ body: (inout Notebook) -> Void) {
        guard let id = selectedNotebookID,
              let idx = notebooks.firstIndex(where: { $0.id == id }) else { return }
        body(&notebooks[idx])
        notebooks[idx].updatedAt = .now
        persist()
    }

    func persist() {
        if let data = try? JSONEncoder().encode(notebooks) {
            try? data.write(to: storeURL, options: .atomic)
        }
    }

    func exportPlainText() -> String {
        guard let book = selectedNotebook else { return "" }
        return ExportService.plainText(notebook: book)
    }
}

enum SampleNotebooks {
    static var lantern: Notebook {
        let paper = PaperSettings(kind: .dotted, spacing: 26, hue: 0.1, saturation: 0.06, brightness: 0.97)
        let page1 = Page(
            title: "Lantern brief",
            text: """
            Product: Magic Notes
            Audience: designers and researchers who think in ink.

            The canvas should feel like a desk, not a document. Handwriting, sketches, and voice land on the same page. Magic reads across them.

            Key points
            - Paper: blank, lined, grid, dotted — spacing and tint are first-class.
            - Pencil strokes stay vectors. Circles and boxes snap when the stroke is clean.
            - Record in the margin. Transcription stays on device.
            - Summary cards, Q&A, translation, flashcards from the same ink.
            """,
            drawingData: Data(),
            paper: paper,
            table: TableBlock(
                headers: ["Surface", "Owner", "Status"],
                rows: [
                    ["Freeform canvas", "Ink", "Shipped"],
                    ["Magic Summary", "Language", "Shipped"],
                    ["Drive / OneDrive", "Storage", "Adapter"],
                ]
            ),
            chart: ChartBlock(
                categories: ["Mon", "Tue", "Wed", "Thu", "Fri"],
                series: [
                    ChartSeriesBlock(name: "Sketches", values: [4, 7, 6, 9, 8]),
                    ChartSeriesBlock(name: "Voice notes", values: [1, 2, 3, 2, 4]),
                ]
            ),
            transcription: "We should keep paper settings next to the pencil, not buried in a sheet. Magic Summary should read handwriting after we convert it, not only typed text.",
            scannedNote: "Whiteboard photo: three columns — Capture, Understand, Share."
        )
        var page2 = Page.blank(title: "Study cards", paper: PaperSettings(kind: .lined, spacing: 32, hue: 0.55, saturation: 0.04, brightness: 0.98))
        page2.text = "Translate this page into zh-Hant and pull flashcards from the key points."
        return Notebook(
            title: "Lantern Studio",
            destination: .local,
            pages: [page1, page2],
            updatedAt: .now
        )
    }
}
