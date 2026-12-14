// SPDX-License-Identifier: LGPL-3.0-only
import Foundation

/// The same one-keyword-per-line format as the original tags.txt.
/// Only scalar attributes have table columns. Never treat a typo as a request
/// for the full default set, which includes patient identifiers.
enum TagSelection {
    static var legacyFile: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: "dcmtag2table-output/tags.txt")
    }

    struct InvalidSelection: LocalizedError {
        let errorDescription: String?
        init(_ message: String) { errorDescription = message }
    }

    static func columns(file: URL?, dictionary: URL?) throws -> [TagColumn] {
        guard let file else { return TagTable.columns }
        let text = try String(contentsOf: file, encoding: .utf8)
        let lines = text.drop(while: { $0 == "\u{feff}" })
            .split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        let requested = lines.enumerated().compactMap { index, line -> (Int, String)? in
            let keyword = line.trimmingCharacters(in: .whitespaces)
            return keyword.isEmpty || keyword.hasPrefix("#") ? nil : (index + 1, keyword)
        }
        guard !requested.isEmpty else { return TagTable.columns }
        guard let dictionary else { throw InvalidSelection("DicomKeywords.tsv is missing from the plugin.") }

        var lookup: [String: TagColumn] = [:]
        let keywords = Set(requested.map(\.1))
        let entries = try String(contentsOf: dictionary, encoding: .utf8)
        for entry in entries.split(separator: "\n") {
            let fields = entry.split(separator: "\t")
            guard fields.count == 3, let tag = UInt32(fields[1], radix: 16) else {
                throw InvalidSelection("The plugin's DICOM dictionary is invalid.")
            }
            let name = String(fields[0])
            if keywords.contains(name) {
                lookup[name] = TagColumn(keyword: name, tag: tag, vr: String(fields[2]))
            }
        }
        return try requested.map { line, keyword in
            guard let column = lookup[keyword] else {
                throw InvalidSelection("\(file.lastPathComponent), line \(line): unknown or unsupported DICOM keyword “\(keyword)”.")
            }
            return column
        }
    }
}
