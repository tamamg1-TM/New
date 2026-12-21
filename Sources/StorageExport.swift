import Foundation
import PDFKit
import PencilKit
import SwiftUI
import UIKit

protocol StorageProvider {
    var destination: StorageDestination { get }
    func save(notebook: Notebook) throws -> URL
}

struct LocalStorage: StorageProvider {
    let destination = StorageDestination.local
    func save(notebook: Notebook) throws -> URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MagicNotes", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(notebook.title.safeFile).json")
        let data = try JSONEncoder().encode(notebook)
        try data.write(to: url, options: .atomic)
        return url
    }
}

struct iCloudStorage: StorageProvider {
    let destination = StorageDestination.iCloud
    func save(notebook: Notebook) throws -> URL {
        guard let root = FileManager.default.url(forUbiquityContainerIdentifier: nil)?
            .appendingPathComponent("Documents", isDirectory: true) else {
            throw StorageError.icloudUnavailable
        }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let url = root.appendingPathComponent("\(notebook.title.safeFile).json")
        try JSONEncoder().encode(notebook).write(to: url, options: .atomic)
        return url
    }
}

/// OAuth client IDs are not bundled. These adapters write a local staging file
/// that a future Drive/Graph upload session can pick up.
struct StagedCloudStorage: StorageProvider {
    var destination: StorageDestination
    func save(notebook: Notebook) throws -> URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MagicNotes/staging/\(destination.rawValue)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(notebook.title.safeFile).json")
        try JSONEncoder().encode(notebook).write(to: url, options: .atomic)
        return url
    }
}

enum StorageError: LocalizedError {
    case icloudUnavailable
    var errorDescription: String? {
        "iCloud Drive is not available for this App ID yet. The notebook stayed on this device."
    }
}

enum StorageRouter {
    static func provider(for destination: StorageDestination) -> StorageProvider {
        switch destination {
        case .local: LocalStorage()
        case .iCloud: iCloudStorage()
        case .googleDrive: StagedCloudStorage(destination: .googleDrive)
        case .oneDrive: StagedCloudStorage(destination: .oneDrive)
        }
    }
}

enum ExportService {
    static func plainText(notebook: Notebook) -> String {
        var parts = ["# \(notebook.title)", ""]
        for page in notebook.pages {
            parts.append("## \(page.title)")
            parts.append(page.text)
            if !page.transcription.isEmpty {
                parts.append("Transcript: \(page.transcription)")
            }
            if let table = page.table {
                parts.append(table.headers.joined(separator: " | "))
                for row in table.rows {
                    parts.append(row.joined(separator: " | "))
                }
            }
            parts.append("")
        }
        return parts.joined(separator: "\n")
    }

    static func pdf(notebook: Notebook) -> Data {
        let bounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)
        return renderer.pdfData { ctx in
            for page in notebook.pages {
                ctx.beginPage()
                let title = NSAttributedString(
                    string: page.title,
                    attributes: [.font: UIFont.systemFont(ofSize: 22, weight: .semibold)]
                )
                title.draw(at: CGPoint(x: 36, y: 36))
                let body = NSAttributedString(
                    string: page.text,
                    attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.darkGray]
                )
                body.draw(in: CGRect(x: 36, y: 72, width: 540, height: 240))
                if let drawing = try? PKDrawing(data: page.drawingData) {
                    let image = drawing.image(from: CGRect(x: 0, y: 0, width: 540, height: 360), scale: 2)
                    image.draw(in: CGRect(x: 36, y: 330, width: 540, height: 360))
                }
            }
        }
    }
}

enum CSVService {
    static func exportTable(_ table: TableBlock) -> String {
        ([table.headers] + table.rows)
            .map { $0.map(escape).joined(separator: ",") }
            .joined(separator: "\n")
    }

    static func importCSV(_ raw: String) -> TableBlock {
        let lines = raw.components(separatedBy: .newlines).filter { !$0.isEmpty }
        guard let first = lines.first else {
            return TableBlock(headers: ["A", "B"], rows: [["", ""]])
        }
        let headers = splitCSV(first)
        let rows = lines.dropFirst().map(splitCSV)
        return TableBlock(headers: headers, rows: rows)
    }

    private static func escape(_ cell: String) -> String {
        if cell.contains(",") || cell.contains("\"") {
            return "\"\(cell.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return cell
    }

    private static func splitCSV(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var quoted = false
        for ch in line {
            if ch == "\"" { quoted.toggle(); continue }
            if ch == ",", !quoted {
                result.append(current)
                current = ""
            } else {
                current.append(ch)
            }
        }
        result.append(current)
        return result
    }
}

private extension String {
    var safeFile: String {
        replacingOccurrences(of: "/", with: "-")
    }
}
