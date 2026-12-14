//
// DicomHeaderReader.swift
// dcmtag2table
//
// Reads the attributes the table needs from the header of a DICOM file
// (PS3.10): explicit (including deflated) and implicit VR little endian,
// and explicit VR big endian, with or without the preamble.
// It reads the file in blocks, skips the values
// and sequences it does not need, and stops at the pixel data: no pixel value
// is read beyond the block that holds the pixel data element's header.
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

/// The value of one attribute as the file stores it.
struct DicomRawValue: Sendable, Equatable {
    /// The VR the file gives, or nil when the transfer syntax is implicit VR.
    var vr: String?
    var bytes: [UInt8]
    var littleEndian = true
}

enum DicomHeaderError: Error, Equatable {
    case malformed(String)
}

/// Reads the top-level attributes named by `tags` from DICOM files.
struct DicomHeaderReader: Sendable {
    static let specificCharacterSet: UInt32 = 0x0008_0005

    /// The attributes to keep; every other value is skipped without being read.
    let tags: Set<UInt32>

    /// The values of the attributes found at the top level of the dataset,
    /// by tag. A file without the "DICM" prefix is read as a dataset that
    /// starts at its first byte.
    func read(_ url: URL) throws -> [UInt32: DicomRawValue] {
        let source = try ByteSource(url: url)
        defer { source.close() }

        let prefix = try source.peek(132)
        let hasPreamble = prefix.count == 132 && prefix[128...].elementsEqual("DICM".utf8)
        if hasPreamble {
            try source.skip(132)
        }

        var values: [UInt32: DicomRawValue] = [:]
        var transferSyntax: String?
        if hasPreamble || prefix.starts(with: [0x02, 0x00]) {
            transferSyntax = try readFileMeta(source, values: &values)
        }

        var syntax = Syntax(explicitVR: true, littleEndian: true)
        switch transferSyntax {
        case "1.2.840.10008.1.2": syntax.explicitVR = false
        case "1.2.840.10008.1.2.2": syntax.littleEndian = false
        case "1.2.840.10008.1.2.1.99": try source.startDeflate()
        default: break
        }
        // The first element decides between explicit and implicit VR when the
        // file says otherwise or says nothing: two capital letters after its tag
        // are a VR (an implicit length would have to exceed 16 kB to look so).
        let first = try source.peek(6)
        if source.isDeflated {
            guard first.count == 6 else { throw DicomHeaderError.malformed("empty deflated dataset") }
        } else if first.count == 6 {
            syntax.explicitVR = Self.capitals.contains(first[4]) && Self.capitals.contains(first[5])
        }

        while try source.hasElement() {
            let tag = try readTag(source, syntax)
            if Self.pixelDataTags.contains(tag) { break }
            if tag >> 16 == 0xFFFE {
                // An item or delimiter outside a sequence: no VR, a 4-byte length.
                let length = try readUInt32(source, syntax)
                if length != Self.undefinedLength { try source.skip(UInt64(length)) }
                continue
            }
            let (vr, length) = try readVRAndLength(source, syntax)
            if length == Self.undefinedLength {
                try skipUndefinedLengthValue(source, vr == "UN" ? .implicitLittleEndian : syntax)
                continue
            }
            if (tags.contains(tag) || tag == Self.specificCharacterSet), vr != "SQ" {
                values[tag] = DicomRawValue(vr: vr, bytes: try source.readValue(length), littleEndian: syntax.littleEndian)
            } else {
                try source.skip(UInt64(length))
            }
        }
        return values
    }

    // MARK: - Encoding

    struct Syntax: Sendable {
        var explicitVR: Bool
        var littleEndian: Bool
        static let implicitLittleEndian = Syntax(explicitVR: false, littleEndian: true)
    }

    static let undefinedLength: UInt32 = 0xFFFF_FFFF
    static let item: UInt32 = 0xFFFE_E000
    static let itemDelimiter: UInt32 = 0xFFFE_E00D
    static let sequenceDelimiter: UInt32 = 0xFFFE_E0DD
    /// Pixel Data, Float Pixel Data and Double Float Pixel Data: reading stops at the first of them.
    static let pixelDataTags: Set<UInt32> = [0x7FE0_0010, 0x7FE0_0008, 0x7FE0_0009]
    /// The VRs whose explicit length takes 4 bytes after 2 reserved ones.
    static let longLengthVRs: Set<String> = ["OB", "OD", "OF", "OL", "OV", "OW", "SQ", "SV", "UC", "UN", "UR", "UT", "UV"]
    private static let capitals: ClosedRange<UInt8> = 0x41...0x5A

    /// The group 0002 elements, always explicit VR little endian; returns the Transfer Syntax UID.
    private func readFileMeta(_ source: ByteSource, values: inout [UInt32: DicomRawValue]) throws -> String? {
        let meta = Syntax(explicitVR: true, littleEndian: true)
        var transferSyntax: String?
        // A raw DEFLATE stream can itself start with 02 00. Use the group
        // length to avoid interpreting compressed data as another meta element.
        var metaEnd: UInt64?
        while source.offset != metaEnd, try source.peek(2) == [0x02, 0x00] {
            let tag = try readTag(source, meta)
            let (vr, length) = try readVRAndLength(source, meta)
            guard length != Self.undefinedLength else { throw DicomHeaderError.malformed("undefined length in the file meta information") }
            guard tag == 0x0002_0000 || tag == 0x0002_0010 || tags.contains(tag) else {
                try source.skip(UInt64(length))
                continue
            }
            let bytes = try source.readValue(length)
            if tags.contains(tag) { values[tag] = DicomRawValue(vr: vr, bytes: bytes) }
            if tag == 0x0002_0000, bytes.count == 4, bytes.contains(where: { $0 != 0 }) {
                metaEnd = source.offset + UInt64(bytes.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self).littleEndian })
            } else if tag == 0x0002_0010 {
                transferSyntax = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: CharacterSet(charactersIn: "\0 "))
            }
        }
        return transferSyntax
    }

    private func readTag(_ source: ByteSource, _ syntax: Syntax) throws -> UInt32 {
        let bytes = try source.read(4)
        let group = Self.uint16(bytes[0], bytes[1], syntax.littleEndian)
        let element = Self.uint16(bytes[2], bytes[3], syntax.littleEndian)
        return UInt32(group) << 16 | UInt32(element)
    }

    private func readUInt32(_ source: ByteSource, _ syntax: Syntax) throws -> UInt32 {
        let bytes = try source.read(4)
        return syntax.littleEndian
            ? UInt32(bytes[0]) | UInt32(bytes[1]) << 8 | UInt32(bytes[2]) << 16 | UInt32(bytes[3]) << 24
            : UInt32(bytes[3]) | UInt32(bytes[2]) << 8 | UInt32(bytes[1]) << 16 | UInt32(bytes[0]) << 24
    }

    /// The VR (nil in implicit VR) and the value length that follow a tag.
    private func readVRAndLength(_ source: ByteSource, _ syntax: Syntax) throws -> (String?, UInt32) {
        guard syntax.explicitVR else { return (nil, try readUInt32(source, syntax)) }
        let header = try source.read(4)
        let vr = String(decoding: header[0..<2], as: UTF8.self)
        if Self.longLengthVRs.contains(vr) {
            return (vr, try readUInt32(source, syntax))
        }
        return (vr, UInt32(Self.uint16(header[2], header[3], syntax.littleEndian)))
    }

    /// Skips a value of undefined length: the items of a sequence (or the
    /// fragments of an encapsulated value) up to the sequence delimiter.
    private func skipUndefinedLengthValue(_ source: ByteSource, _ syntax: Syntax) throws {
        while try source.hasElement() {
            let tag = try readTag(source, syntax)
            let length = try readUInt32(source, syntax)
            switch tag {
            case Self.sequenceDelimiter:
                return
            case Self.item where length == Self.undefinedLength:
                try skipUndefinedLengthItem(source, syntax)
            case Self.item:
                try source.skip(UInt64(length))
            default:
                throw DicomHeaderError.malformed(String(format: "element (%04X,%04X) inside a sequence", tag >> 16, tag & 0xFFFF))
            }
        }
        throw DicomHeaderError.malformed("missing sequence delimiter")
    }

    /// Skips the elements of an item of undefined length, up to its delimiter.
    private func skipUndefinedLengthItem(_ source: ByteSource, _ syntax: Syntax) throws {
        while try source.hasElement() {
            let tag = try readTag(source, syntax)
            if tag == Self.itemDelimiter {
                _ = try readUInt32(source, syntax)
                return
            }
            let (vr, length) = try readVRAndLength(source, syntax)
            if length == Self.undefinedLength {
                try skipUndefinedLengthValue(source, vr == "UN" ? .implicitLittleEndian : syntax)
            } else {
                try source.skip(UInt64(length))
            }
        }
        throw DicomHeaderError.malformed("missing item delimiter")
    }

    private static func uint16(_ a: UInt8, _ b: UInt8, _ littleEndian: Bool) -> UInt16 {
        littleEndian ? UInt16(a) | UInt16(b) << 8 : UInt16(b) | UInt16(a) << 8
    }
}

/// Forward-only reads. Plain files can seek over unwanted values. For a
/// deflated dataset, discard them one block at a time, retaining the inflater's
/// history but never buffering the entire dataset or writing a temporary file.
private final class ByteSource {
    private static let blockSize = 16 * 1024
    private let handle: FileHandle
    private var filter: InputFilter<Data>?
    private var buffer = ArraySlice<UInt8>()
    private(set) var offset: UInt64 = 0
    var isDeflated: Bool { filter != nil }

    init(url: URL) throws {
        handle = try FileHandle(forReadingFrom: url)
    }

    func close() { try? handle.close() }

    func startDeflate() throws {
        // File meta is uncompressed. Rewind any read-ahead to the dataset
        // boundary. Compression's .zlib uses raw RFC 1951 (PS3.5 A.5).
        try handle.seek(toOffset: offset)
        buffer = []
        offset = 0
        filter = try InputFilter(.decompress, using: .zlib, bufferCapacity: Self.blockSize) { [handle] count in
            try handle.read(upToCount: count)
        }
    }

    func hasElement() throws -> Bool {
        let count = try peek(8).count
        if isDeflated && count != 0 && count < 8 {
            throw DicomHeaderError.malformed("truncated deflated element")
        }
        return count == 8
    }

    func peek(_ count: Int) throws -> [UInt8] {
        while buffer.count < count {
            let data: Data?
            if let filter {
                guard offset + UInt64(buffer.count) < 256 * 1024 * 1024 else {
                    throw DicomHeaderError.malformed("deflated header exceeds 256 MiB")
                }
                data = try filter.readData(ofLength: Self.blockSize)
            } else {
                data = try handle.read(upToCount: Self.blockSize)
            }
            guard let data, !data.isEmpty else { break }
            if buffer.isEmpty { buffer = Array(data)[...] }
            else { buffer.append(contentsOf: data) }
        }
        return Array(buffer.prefix(count))
    }

    func read(_ count: Int) throws -> [UInt8] {
        let bytes = try peek(count)
        guard bytes.count == count else { throw DicomHeaderError.malformed("truncated element") }
        buffer.removeFirst(count)
        offset += UInt64(count)
        return bytes
    }

    func readValue(_ length: UInt32) throws -> [UInt8] {
        guard length <= 16 * 1024 * 1024 else { throw DicomHeaderError.malformed("attribute exceeds 16 MiB") }
        return try read(Int(length))
    }

    func skip(_ count: UInt64) throws {
        if count > buffer.count && !isDeflated {
            offset += count
            buffer = []
            try handle.seek(toOffset: offset)
            return
        }
        var left = Int(count)
        while left > 0 {
            if buffer.isEmpty, try peek(1).isEmpty { throw DicomHeaderError.malformed("truncated value") }
            let step = min(left, buffer.count)
            buffer.removeFirst(step)
            offset += UInt64(step)
            left -= step
        }
    }
}
