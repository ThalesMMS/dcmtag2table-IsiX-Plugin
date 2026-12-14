//
// main.swift
// dcmtag2table tests
//
// Checks the header reader and the CSV writer on synthetic DICOM files written
// here, into a temporary folder, and compares the CSV with the one the former
// Python pipeline (Tests/reference/main.py) writes for the same files, when a
// Python with pydicom and pandas is given with --python.
//
//     TagTableTests [--python <python3>] [--repository <repository root>]
//
// Copyright (c) 2026 Thales Matheus M Santos (ThalesMMS)
//
// This file is free software: you can redistribute it and/or modify it under the
// terms of the GNU Lesser General Public License as published by the Free
// Software Foundation, version 3 of the License.
//
// It is distributed in the hope that it will be useful, but WITHOUT ANY
// WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR
// A PARTICULAR PURPOSE. See the GNU Lesser General Public License for details.
//

import Compression
import Foundation

// MARK: - Checks

nonisolated(unsafe) var passed = 0
nonisolated(unsafe) var failed = 0

@MainActor func check(_ condition: Bool, _ name: String, _ detail: @autoclosure () -> String = "") {
    if condition {
        passed += 1
    } else {
        failed += 1
        print("FAIL \(name) \(detail())")
    }
}

@MainActor func expect(_ actual: String?, _ expected: String, _ name: String) {
    check(actual == expected, name, "got \(actual.map { "«\($0)»" } ?? "nil"), expected «\(expected)»")
}

// MARK: - Synthetic files

struct Element {
    var tag: UInt32
    var vr: String
    var value: [UInt8]
    /// Written with an undefined length; `value` then holds the items and the sequence delimiter is added.
    var undefinedLength = false
}

@MainActor func text(_ tag: UInt32, _ vr: String, _ value: String, _ encoding: String.Encoding = .isoLatin1) -> Element {
    var bytes = Array(value.data(using: encoding)!)
    if bytes.count % 2 == 1 { bytes.append(vr == "UI" ? 0 : 0x20) }
    return Element(tag: tag, vr: vr, value: bytes)
}

@MainActor func raw(_ tag: UInt32, _ vr: String, _ bytes: [UInt8]) -> Element { Element(tag: tag, vr: vr, value: bytes) }

@MainActor func u16(_ value: UInt16, _ little: Bool) -> [UInt8] {
    little ? [UInt8(value & 0xFF), UInt8(value >> 8)] : [UInt8(value >> 8), UInt8(value & 0xFF)]
}

@MainActor func u32(_ value: UInt32, _ little: Bool) -> [UInt8] {
    let bytes = [UInt8(value & 0xFF), UInt8(value >> 8 & 0xFF), UInt8(value >> 16 & 0xFF), UInt8(value >> 24)]
    return little ? bytes : bytes.reversed()
}

@MainActor func encode(_ elements: [Element], explicit: Bool, little: Bool) -> [UInt8] {
    var out: [UInt8] = []
    for element in elements {
        out += u16(UInt16(element.tag >> 16), little) + u16(UInt16(element.tag & 0xFFFF), little)
        let length = element.undefinedLength ? 0xFFFF_FFFF : UInt32(element.value.count)
        if explicit {
            out += Array(element.vr.utf8)
            if ["OB", "OW", "SQ", "UN", "UT", "UC", "UR"].contains(element.vr) {
                out += [0, 0] + u32(length, little)
            } else {
                out += u16(UInt16(length), little)
            }
        } else {
            out += u32(length, little)
        }
        out += element.value
        if element.undefinedLength {
            out += u16(0xFFFE, little) + u16(0xE0DD, little) + u32(0, little)
        }
    }
    return out
}

/// An item of a sequence: undefined length with its delimiter, or defined length.
@MainActor func item(_ elements: [Element], explicit: Bool, little: Bool, undefined: Bool) -> [UInt8] {
    let body = encode(elements, explicit: explicit, little: little)
    var out = u16(0xFFFE, little) + u16(0xE000, little) + u32(undefined ? 0xFFFF_FFFF : UInt32(body.count), little) + body
    if undefined { out += u16(0xFFFE, little) + u16(0xE00D, little) + u32(0, little) }
    return out
}

enum Syntax: String {
    case explicitLittle = "1.2.840.10008.1.2.1"
    case implicitLittle = "1.2.840.10008.1.2"
    case explicitBig = "1.2.840.10008.1.2.2"
    case deflated = "1.2.840.10008.1.2.1.99"
    var explicit: Bool { self != .implicitLittle }
    var little: Bool { self != .explicitBig }
}

/// A PS3.10 file: preamble, "DICM", the file meta information and the dataset;
/// with `part10` false, the dataset alone.
@MainActor func file(_ elements: [Element], _ syntax: Syntax, part10: Bool = true, trailer: [UInt8] = [], compress: Bool = true) -> [UInt8] {
    let dataset = encode(elements.sorted { $0.tag < $1.tag }, explicit: syntax.explicit, little: syntax.little) + trailer
    guard part10 else { return dataset }
    let metaElements = [raw(0x0002_0001, "OB", [0, 1]),
                        text(0x0002_0002, "UI", "1.2.840.10008.5.1.4.1.1.7"),
                        text(0x0002_0003, "UI", "1.2.3.999"),
                        text(0x0002_0010, "UI", syntax.rawValue)]
    let meta = encode(metaElements, explicit: true, little: true)
    let groupLength = encode([raw(0x0002_0000, "UL", u32(UInt32(meta.count), true))], explicit: true, little: true)
    let prefix = [UInt8](repeating: 0, count: 128) + Array("DICM".utf8) + groupLength + meta
    guard syntax == .deflated, compress else { return prefix + dataset }
    var compressed = Data()
    let filter = try! OutputFilter(.compress, using: .zlib) { if let data = $0 { compressed.append(data) } }
    try! filter.write(Data(dataset))
    try! filter.finalize()
    if compressed.count % 2 != 0 { compressed.append(0) }
    return prefix + compressed
}

/// The eighteen attributes of the table, with the values given, others left out.
@MainActor func attributes(_ values: [String: String], encoding: String.Encoding = .isoLatin1) -> [Element] {
    TagTable.columns.compactMap { column in
        values[column.keyword].map { text(column.tag, column.vr, $0, encoding) }
    }
}

let ordinary: [String: String] = [
    "StudyInstanceUID": "1.2.826.0.1.3680043.2.1125.1", "StudyDescription": "CHEST WITH CONTRAST",
    "StudyDate": "20240102", "StudyTime": "101010.5", "AccessionNumber": "ACC0001", "PatientID": "SYN0001",
    "PatientName": "Synthetic^Patient", "PatientSex": "O", "PatientAge": "045Y", "Modality": "CT",
    "SeriesInstanceUID": "1.2.826.0.1.3680043.2.1125.1.1", "SeriesDescription": "Axial 5mm",
    "SeriesNumber": "3", "ProtocolName": "Chest", "BodyPartExamined": "CHEST", "Manufacturer": "Synthetic",
    "ManufacturerModelName": "Model 1", "StationName": "STATION1",
]

@MainActor func with(_ changes: [String: String?]) -> [String: String] {
    var values = ordinary
    for (key, value) in changes { values[key] = value }
    return values
}

let pixelData = raw(0x7FE0_0010, "OW", [UInt8](repeating: 0x7F, count: 64))
let pixelLength = UInt32(pixelData.value.count)

@MainActor func sequence(_ syntax: Syntax) -> Element {
    // Referenced Image Sequence, undefined length, an undefined-length item that
    // holds a nested undefined-length sequence and a wanted tag (which must not
    // reach the table), then a defined-length item.
    let nested = Element(tag: 0x0008_1155, vr: "SQ",
                         value: item([text(0x0008_1150, "UI", "1.2.3")], explicit: syntax.explicit, little: syntax.little, undefined: true),
                         undefinedLength: true)
    let first = item([text(0x0008_0060, "CS", "XX"), nested], explicit: syntax.explicit, little: syntax.little, undefined: true)
    let second = item([text(0x0010_0010, "PN", "Inside^Sequence")], explicit: syntax.explicit, little: syntax.little, undefined: false)
    return Element(tag: 0x0008_1140, vr: "SQ", value: first + second, undefinedLength: true)
}

let root = FileManager.default.temporaryDirectory.appendingPathComponent("dcmtag2table-tests-\(ProcessInfo.processInfo.processIdentifier)")
try? FileManager.default.removeItem(at: root)

@MainActor func write(_ set: String, _ name: String, _ bytes: [UInt8]) -> String {
    let folder = root.appendingPathComponent(set)
    try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let url = folder.appendingPathComponent(name)
    try! Data(bytes).write(to: url)
    return url.path
}

// Set 1: ordinary images, every series numbered: the numbers make a column of integers.
var ordinaryFiles: [String] = []
ordinaryFiles.append(write("ordinary", "a.dcm", file(attributes(with(["PatientName": "José^Müller"]))
    + [text(0x0008_0005, "CS", "ISO_IR 100"), pixelData], .explicitLittle)))
ordinaryFiles.append(write("ordinary", "b.dcm", file(attributes(with(["SeriesNumber": "12", "ProtocolName": nil]))
    + [sequence(.implicitLittle), text(0x0009_0010, "LO", "SYNTHETIC PRIVATE"), raw(0x0009_1001, "OB", [UInt8](repeating: 9, count: 40_000)), pixelData],
    .implicitLittle, trailer: encode([text(0x0018_1030, "LO", "After pixels")], explicit: false, little: true))))
ordinaryFiles.append(write("ordinary", "c.dcm", file(attributes(with(["SeriesNumber": "01"])) + [sequence(.explicitBig), pixelData], .explicitBig)))
ordinaryFiles.append(write("ordinary", "d.dcm", file(attributes(with(["PatientName": "山田^太郎", "SeriesNumber": "4"]), encoding: .utf8)
    + [text(0x0008_0005, "CS", "ISO_IR 192")], .implicitLittle, part10: false)))
// Pixel data whose length runs past the end of the file: the reader stops at its header.
ordinaryFiles.append(write("ordinary", "e.dcm", file(attributes(with(["SeriesNumber": "5"])) + [sequence(.explicitLittle)], .explicitLittle,
    trailer: u16(0x7FE0, true) + u16(0x0010, true) + Array("OB".utf8) + [0, 0] + u32(1_048_576, true) + [UInt8](repeating: 1, count: 16))))

// Set 2: one series with an empty number: the column becomes one of real numbers.
var realFiles: [String] = []
realFiles.append(write("real", "f.dcm", file(attributes(with(["SeriesNumber": ""])), .explicitLittle)))
realFiles.append(write("real", "g.dcm", file(attributes(with(["SeriesNumber": "7"])), .explicitLittle)))
realFiles.append(write("real", "h.dcm", file(attributes(with(["SeriesNumber": "123456789012"])), .implicitLittle)))

// Set 3: values that are not ordinary: the column of numbers becomes text.
var mixedFiles: [String] = []
mixedFiles.append(write("mixed", "i.dcm", file(attributes(with([
    "SeriesNumber": nil, "Modality": "CT\\PT", "StationName": "St, \"1\"",
    "StudyDescription": "line1\r\nline2", "BodyPartExamined": " CHEST ", "StudyInstanceUID": " 1.2.3 ",
])), .explicitLittle)))
mixedFiles.append(write("mixed", "j.dcm", file(attributes(with([
    "SeriesNumber": "1.5", "ProtocolName": "it's\\x", "ManufacturerModelName": "a\tb\\c", "PatientSex": "", "AccessionNumber": nil,
])) + [raw(0x0008_0050, "SH", Array("AC".utf8) + [0, 0x20])], .explicitLittle)))
mixedFiles.append(write("mixed", "k.dcm", file(attributes(with(["SeriesNumber": "abc", "PatientName": "Jos\u{e9}"])), .explicitLittle)))
mixedFiles.append(write("mixed", "l.dcm", file(attributes(with(["SeriesNumber": "1\\2", "SeriesInstanceUID": "1.2\\3.4"])), .implicitLittle)))
mixedFiles.append(write("mixed", "m.dcm", file(attributes(with(["SeriesNumber": " 2"])), .explicitLittle)))
mixedFiles.append(write("mixed", "n.dcm", file(attributes(with(["SeriesNumber": "+3"])), .explicitLittle)))
mixedFiles.append(write("mixed", "o.dcm", file(attributes(with(["SeriesNumber": "1.0"])), .explicitLittle)))
mixedFiles.append(write("mixed", "p.dcm", file(attributes(with(["SeriesNumber": "inf"])), .explicitLittle)))
mixedFiles.append(write("mixed", "q.dcm", Array("this is not a DICOM file, only text".utf8)))
mixedFiles.append(root.appendingPathComponent("mixed/missing.dcm").path)

// MARK: - Reading the CSV back

@MainActor func parseCSV(_ text: String) -> [[String]] {
    var rows: [[String]] = []
    var row: [String] = []
    var field = ""
    var quoted = false
    var scalars = Array(text.unicodeScalars)[...]
    while let scalar = scalars.popFirst() {
        if quoted {
            if scalar == "\"" {
                if scalars.first == "\"" { scalars.removeFirst(); field.unicodeScalars.append("\"") } else { quoted = false }
            } else {
                field.unicodeScalars.append(scalar)
            }
        } else if scalar == "\"" {
            quoted = true
        } else if scalar == "," {
            row.append(field); field = ""
        } else if scalar == "\n" {
            row.append(field); rows.append(row); row = []; field = ""
        } else {
            field.unicodeScalars.append(scalar)
        }
    }
    return rows
}

@MainActor func table(_ files: [String]) -> (TagTable.Export, [String: [String: String]]) {
    let export = try! TagTable.export(files: files)
    let rows = parseCSV(export.csv)
    var byFile: [String: [String: String]] = [:]
    for row in rows.dropFirst() {
        byFile[URL(fileURLWithPath: row[0]).lastPathComponent] = Dictionary(uniqueKeysWithValues: zip(rows[0], row))
    }
    return (export, byFile)
}

// MARK: - Swift checks

let (ordinaryExport, ordinaryRows) = table(ordinaryFiles)
expect(ordinaryExport.csv.components(separatedBy: "\n").first,
       "Filename,StudyInstanceUID,StudyDescription,StudyDate,StudyTime,AccessionNumber,PatientID,PatientName,PatientSex,"
       + "PatientAge,Modality,SeriesInstanceUID,SeriesDescription,SeriesNumber,ProtocolName,BodyPartExamined,Manufacturer,"
       + "ManufacturerModelName,StationName", "header")
check(ordinaryExport.rowCount == 5, "ordinary row count", "\(ordinaryExport.rowCount)")
expect(ordinaryRows["a.dcm"]?["PatientName"], "José^Müller", "ISO_IR 100 name")
expect(ordinaryRows["a.dcm"]?["SeriesNumber"], "3", "integer")
expect(ordinaryRows["b.dcm"]?["SeriesNumber"], "12", "implicit VR integer")
expect(ordinaryRows["b.dcm"]?["Modality"], "CT", "sequence item values stay out")
expect(ordinaryRows["b.dcm"]?["PatientName"], "Synthetic^Patient", "sequence item name stays out")
expect(ordinaryRows["b.dcm"]?["ProtocolName"], "Not found", "nothing read after the pixel data")
expect(ordinaryRows["c.dcm"]?["SeriesNumber"], "1", "big endian, integer column writes 01 as 1")
expect(ordinaryRows["c.dcm"]?["StudyTime"], "101010.5", "big endian text")
expect(ordinaryRows["d.dcm"]?["PatientName"], "山田^太郎", "ISO_IR 192 name without preamble")
expect(ordinaryRows["e.dcm"]?["Manufacturer"], "Synthetic", "pixel data longer than the file")
let writtenOrder: [String] = parseCSV(ordinaryExport.csv).dropFirst().map { $0[0] }
check(writtenOrder == ordinaryFiles.sorted(), "rows sorted by Filename", "\(writtenOrder)")

let (realExport, realRows) = table(realFiles)
expect(realRows["f.dcm"]?["SeriesNumber"], "", "empty number")
expect(realRows["g.dcm"]?["SeriesNumber"], "7.0", "number in a column with an empty one")
expect(realRows["h.dcm"]?["SeriesNumber"], "123456789012.0", "large number as real")
check(realExport.rowCount == 3, "real row count")

let (mixedExport, mixedRows) = table(mixedFiles)
expect(mixedRows["i.dcm"]?["SeriesNumber"], "Not found", "missing attribute")
expect(mixedRows["i.dcm"]?["Modality"], "['CT', 'PT']", "multiple text values")
expect(mixedRows["i.dcm"]?["StationName"], "St, \"1\"", "comma and quotes")
expect(mixedRows["i.dcm"]?["StudyDescription"], "line1\r\nline2", "line break")
expect(mixedRows["i.dcm"]?["BodyPartExamined"], " CHEST", "leading space kept, trailing removed")
expect(mixedRows["i.dcm"]?["StudyInstanceUID"], "1.2.3", "UID without spaces")
expect(mixedRows["j.dcm"]?["SeriesNumber"], "1.5", "real number")
expect(mixedRows["j.dcm"]?["ProtocolName"], "[\"it's\", 'x']", "quote in a list")
expect(mixedRows["j.dcm"]?["ManufacturerModelName"], "['a\\tb', 'c']", "tab in a list")
expect(mixedRows["j.dcm"]?["PatientSex"], "", "empty text")
expect(mixedRows["j.dcm"]?["AccessionNumber"], "AC", "trailing NUL and space")
expect(mixedRows["k.dcm"]?["SeriesNumber"], "abc", "not a number")
expect(mixedRows["k.dcm"]?["PatientName"], "José", "default repertoire read as ISO 8859-1")
expect(mixedRows["l.dcm"]?["SeriesNumber"], "[1, 2]", "multiple numbers")
expect(mixedRows["l.dcm"]?["SeriesInstanceUID"], "['1.2', '3.4']", "multiple UIDs")
expect(mixedRows["m.dcm"]?["SeriesNumber"], "2", "number without its space")
expect(mixedRows["n.dcm"]?["SeriesNumber"], "+3", "number as written")
expect(mixedRows["o.dcm"]?["SeriesNumber"], "1.0", "whole number written as real")
expect(mixedRows["q.dcm"]?["PatientID"], "Not found", "text file")
check(mixedRows["p.dcm"] == nil && mixedExport.unreadable.map { URL(fileURLWithPath: $0).lastPathComponent } == ["p.dcm"],
      "infinite number leaves the row out", "\(mixedExport.unreadable)")
check(mixedExport.missing.map { URL(fileURLWithPath: $0).lastPathComponent } == ["missing.dcm"], "missing file")

// Several person names: the former pipeline left such a row out (its worker
// processes could not send the value back); the export writes it.
let names = write("other", "names.dcm", file(attributes(with(["PatientName": "A^B\\C^D"])), .explicitLittle))
expect(table([names]).1["names.dcm"]?["PatientName"], "[A^B, C^D]", "multiple names")

let deflated = write("other", "deflated.dcm", file(attributes(ordinary) + [sequence(.deflated), pixelData], .deflated,
    trailer: encode([text(0x0010_0020, "LO", "After pixels")], explicit: true, little: true)))
check(table([deflated]).1["deflated.dcm"] == ordinary.merging(["Filename": deflated]) { _, path in path }, "deflated, nested items and stop at pixel data")
let noPixels = write("other", "no-pixels.dcm", file(attributes(ordinary), .deflated))
check(table([noPixels]).1["no-pixels.dcm"] == ordinary.merging(["Filename": noPixels]) { _, path in path }, "deflated without pixel data")
let metaOnly = file([], .deflated, compress: false)
let invalid = write("other", "invalid.dcm", file(attributes(ordinary), .deflated, compress: false))
let truncated = write("other", "truncated.dcm", Array(file(attributes(ordinary), .deflated).dropLast(6)))
let empty = write("other", "empty.dcm", metaOnly)
let damaged = try! TagTable.export(files: [invalid, truncated, empty, deflated])
check(damaged.unreadable == [invalid, truncated, empty] && damaged.rowCount == 1, "malformed DEFLATE streams skipped")
// An independent RFC 1951 final stored block, including the odd-length pad byte.
let stored = encode([text(0x0008_0060, "CS", "MR")], explicit: true, little: true)
let count = UInt16(stored.count)
let padded = write("other", "padded.dcm", metaOnly + [1] + u16(count, true) + u16(~count, true) + stored + [0])
expect(table([padded]).1["padded.dcm"]?["Modality"], "MR", "raw stored block with padding")

expect(TagTable.pythonRepr(1e16), "1e+16", "real 1e16")
expect(TagTable.pythonRepr(1.5e-5), "1.5e-05", "real 1.5e-05")
expect(TagTable.pythonRepr(0.0001), "0.0001", "real 0.0001")
expect(TagTable.pythonRepr(-2), "-2.0", "real -2")

do {
    var cancelled = false
    _ = try TagTable.export(files: ordinaryFiles, shouldStop: { cancelled })
    cancelled = true
    _ = try TagTable.export(files: ordinaryFiles, shouldStop: { cancelled })
    check(false, "cancel")
} catch is CancellationError {
    check(true, "cancel")
} catch {
    check(false, "cancel", "\(error)")
}

// MARK: - The former pipeline

var arguments = CommandLine.arguments.dropFirst()
var python: String?
var repository = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent().path
while let argument = arguments.popFirst() {
    switch argument {
    case "--python": python = arguments.popFirst()
    case "--repository": repository = arguments.popFirst() ?? repository
    default: print("unknown argument \(argument)"); exit(2)
    }
}

let dictionary = URL(fileURLWithPath: repository).appendingPathComponent("dcmtag2table-IsiX-Plugin/Dcmtag2table/Sources/Resources/DicomKeywords.tsv")
@MainActor func selection(_ text: String) throws -> [TagColumn] {
    let path = write("config", "tags.txt", Array(text.utf8))
    return try TagSelection.columns(file: URL(fileURLWithPath: path), dictionary: dictionary)
}

check(try! TagSelection.columns(file: nil, dictionary: nil) == TagTable.columns, "no tags file")
check(try! selection(" \n # ignore\n") == TagTable.columns, "empty list restores defaults")
check(try! selection(TagTable.columns.map(\.keyword).joined(separator: "\n")) == TagTable.columns, "all default keywords")
let customText = "\u{feff}  # custom tags\r\n  Rows \r\n\nModality\nPixelSpacing\nSliceThickness\nPatientBirthDate\n"
let custom = try! selection(customText)
check(custom.map(\.keyword) == ["Rows", "Modality", "PixelSpacing", "SliceThickness", "PatientBirthDate"], "BOM, comments, CRLF, order")
for invalid in ["UnknownKeyword", "PixelData", "ReferencedImageSequence"] {
    do {
        _ = try selection("Modality\n# ignored\n" + invalid)
        check(false, "reject \(invalid)")
    } catch {
        check(error.localizedDescription.contains("line 3"), "report the invalid line", error.localizedDescription)
    }
}

// Incompressible bytes span several input blocks as well as output blocks.
var seed: UInt32 = 42
var noise: [UInt8] = []
for _ in 0..<70_000 {
    seed = seed &* 1664525 &+ 1013904223
    noise.append(UInt8(seed >> 24))
}
let customFiles = [Syntax.explicitLittle, .implicitLittle, .explicitBig, .deflated].map { syntax in
    let elements = [
        text(0x0008_0060, "CS", "CT"), sequence(syntax),
        raw(0x0009_1001, "OB", noise),
        text(0x0018_0050, "DS", "1.25"), raw(0x0028_0010, "US", u16(512, syntax.little)),
        text(0x0028_0030, "DS", "0.75\\0.5"),
        raw(0x0028_0103, "US", u16(1, syntax.little)),
        raw(0x0028_0120, "SS", u16(0xfffc, syntax.little)),
        raw(0x0018_602c, "FD", syntax.little ? u32(0, true) + u32(0x3ff00000, true) : u32(0x3ff00000, false) + u32(0, false)),
        pixelData
    ]
    return write("custom", "\(syntax).dcm", file(elements, syntax))
}
let customExport = try! TagTable.export(files: customFiles, columns: custom)
check(customExport.rowCount == 4, "custom row count", customExport.csv)
for row in parseCSV(customExport.csv).dropFirst() {
    check(Array(row.dropFirst()) == ["512", "CT", "[0.75, 0.5]", "1.25", "Not found"], "custom numeric values", "\(row)")
}
let signedExport = try! TagTable.export(files: customFiles, columns: selection("PixelPaddingValue"))
check(parseCSV(signedExport.csv).dropFirst().map { $0[1] } == Array(repeating: "-4", count: 4), "implicit signed VR and endianness")
let floatExport = try! TagTable.export(files: customFiles, columns: selection("PhysicalDeltaX"))
check(parseCSV(floatExport.csv).dropFirst().map { $0[1] } == Array(repeating: "1.0", count: 4), "double across transfer syntaxes")
let metaExport = try! TagTable.export(files: [customFiles.last!], columns: selection("TransferSyntaxUID"))
expect(parseCSV(metaExport.csv).last?.last, Syntax.deflated.rawValue, "uncompressed file meta before deflate")

// MARK: - The plugin manager's line

// IsiX's plugin manager shows CFBundleGetInfoString under the plugin's name, read
// from the InfoPlist.strings of the language it runs in: English and pt-BR here.
let resources = URL(fileURLWithPath: repository).appendingPathComponent("dcmtag2table-IsiX-Plugin/Dcmtag2table/Sources/Resources")
var managerLines: [String: String] = [:]
for language in ["en", "pt-BR"] {
    let url = resources.appendingPathComponent("\(language).lproj/InfoPlist.strings")
    let strings = (try? Data(contentsOf: url)).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) } as? [String: String]
    managerLines[language] = strings?["CFBundleGetInfoString"]
    check(strings.map { Set($0.keys) == ["CFBundleGetInfoString"] } == true && managerLines[language]?.isEmpty == false,
          "the plugin manager's line in \(language)", "\(url.path): \(strings.map { "\($0)" } ?? "unreadable")")
}
check(managerLines["en"] != managerLines["pt-BR"], "the plugin manager's line is translated to pt-BR")

@MainActor func referenceCSV(_ files: [String], python: String, keywords: [String]? = nil) -> String? {
    let folder = root.appendingPathComponent("reference-\(UUID().uuidString)")
    try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let manifest = folder.appendingPathComponent("manifest.json")
    let entries = files.map { ["file_path": $0] }
    try! JSONSerialization.data(withJSONObject: ["series": entries]).write(to: manifest)
    let process = Process()
    process.executableURL = URL(fileURLWithPath: python)
    let script = URL(fileURLWithPath: repository).appendingPathComponent("dcmtag2table-IsiX-Plugin/Tests/reference/main.py").path
    // The script imports dcmtag2table: the package at the repository's root.
    process.arguments = ["-W", "ignore", script, "--manifest", manifest.path, "--output-dir", folder.path]
    if let keywords {
        let tags = folder.appendingPathComponent("tags.txt")
        try! keywords.joined(separator: "\n").write(to: tags, atomically: true, encoding: .utf8)
        process.arguments! += ["--tags-file", tags.path]
    }
    process.environment = ["PYTHONPATH": repository, "PATH": "/usr/bin:/bin"]
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    try! process.run()
    let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    guard process.terminationStatus == 0,
          let line = output.split(separator: "\n").first(where: { $0.hasPrefix("CSV_OUTPUT=") }) else {
        print("reference pipeline failed: \(output)")
        return nil
    }
    return try? String(contentsOfFile: String(line.dropFirst("CSV_OUTPUT=".count)), encoding: .utf8)
}

if let python {
    let reference = referenceCSV(customFiles, python: python, keywords: custom.map(\.keyword))
    expect(reference, customExport.csv, "same custom CSV as the former pipeline")
    for (name, files) in [("ordinary", ordinaryFiles), ("real", realFiles), ("mixed", mixedFiles), ("deflated", [noPixels, deflated, padded])] {
        let swift = try! TagTable.export(files: files).csv
        guard let reference = referenceCSV(files, python: python) else {
            check(false, "reference \(name)")
            continue
        }
        if swift == reference {
            check(true, "same CSV as the former pipeline: \(name)")
        } else {
            let a = swift.components(separatedBy: "\n"), b = reference.components(separatedBy: "\n")
            let line = Array(zip(a, b)).firstIndex { $0.0 != $0.1 } ?? min(a.count, b.count)
            check(false, "same CSV as the former pipeline: \(name)",
                  "\nline \(line)\n swift: \(a.indices.contains(line) ? a[line] : "<none>")\n  python: \(b.indices.contains(line) ? b[line] : "<none>")")
        }
    }
} else {
    print("SKIP comparison with the former Python pipeline: no --python with pydicom and pandas")
}

try? FileManager.default.removeItem(at: root)
print("\(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)
