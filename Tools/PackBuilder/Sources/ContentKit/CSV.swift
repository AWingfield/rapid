import Foundation

/// A small RFC 4180 reader: quoted fields, doubled quotes, commas and newlines inside quotes.
public enum CSV {
    public struct Row: Sendable {
        public let line: Int
        public let fields: [String: String]
        public subscript(_ key: String) -> String { fields[key] ?? "" }
    }

    public enum ParseError: Error, CustomStringConvertible, Equatable {
        case empty
        case unterminatedQuote(line: Int)
        case wrongFieldCount(line: Int, expected: Int, found: Int)
        public var description: String {
            switch self {
            case .empty: "The CSV is empty."
            case .unterminatedQuote(let l): "Line \(l): a quoted field never ends."
            case .wrongFieldCount(let l, let e, let f): "Line \(l): expected \(e) fields, found \(f)."
            }
        }
    }

    public static func parse(_ text: String) throws -> (header: [String], rows: [Row]) {
        var records: [(line: Int, fields: [String])] = []
        // Work on Unicode scalars: as Characters, "\r\n" is one grapheme and would hide the newline.
        var field = String.UnicodeScalarView()
        var record: [String] = []
        let quote: Unicode.Scalar = "\"", newline: Unicode.Scalar = "\n"
        var inQuotes = false
        var line = 1
        var recordLine = 1
        var chars = Array((text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text).unicodeScalars)
        if chars.last != newline { chars.append(newline) }
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if inQuotes {
                if c == quote {
                    if i + 1 < chars.count && chars[i + 1] == quote { field.append("\"" as Unicode.Scalar); i += 1 }
                    else { inQuotes = false }
                } else {
                    if c == newline { line += 1 }
                    field.append(c)
                }
            } else {
                switch c {
                case "\"": inQuotes = true
                case ",": record.append(String(field)); field = .init()
                case "\r": break
                case "\n":
                    record.append(String(field)); field = .init()
                    if !(record.count == 1 && record[0].isEmpty) { records.append((recordLine, record)) }
                    record = []
                    line += 1; recordLine = line
                default: field.append(c)
                }
            }
            i += 1
        }
        if inQuotes { throw ParseError.unterminatedQuote(line: recordLine) }
        guard let header = records.first?.fields.map({ $0.trimmingCharacters(in: .whitespaces) }) else { throw ParseError.empty }
        var rows: [Row] = []
        for r in records.dropFirst() {
            guard r.fields.count == header.count else {
                throw ParseError.wrongFieldCount(line: r.line, expected: header.count, found: r.fields.count)
            }
            rows.append(Row(line: r.line, fields: Dictionary(uniqueKeysWithValues: zip(header, r.fields))))
        }
        return (header, rows)
    }
}
