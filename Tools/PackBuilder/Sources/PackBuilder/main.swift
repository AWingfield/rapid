import ContentKit
import Foundation

// PackBuilder: Content/items.csv in, validated JSON packs out.
// Usage: PackBuilder [--csv Content/items.csv] [--out Content/packs] [--version-file Content/DECK_VERSION] [--check]
// --check writes nothing and fails if the packs on disk are out of date.

var csvPath = "Content/items.csv"
var outPath = "Content/packs"
var versionPath = "Content/DECK_VERSION"
var checkOnly = false

var args = CommandLine.arguments.dropFirst().makeIterator()
while let a = args.next() {
    switch a {
    case "--csv": csvPath = args.next() ?? csvPath
    case "--out": outPath = args.next() ?? outPath
    case "--version-file": versionPath = args.next() ?? versionPath
    case "--check": checkOnly = true
    default:
        FileHandle.standardError.write(Data("Unknown argument: \(a)\n".utf8)); exit(2)
    }
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8)); exit(1)
}

guard let text = try? String(contentsOfFile: csvPath, encoding: .utf8) else { fail("Can't read \(csvPath)") }
guard let versionText = try? String(contentsOfFile: versionPath, encoding: .utf8),
      let version = Int(versionText.trimmingCharacters(in: .whitespacesAndNewlines)) else {
    fail("Can't read a whole number from \(versionPath)")
}

let cards: [ContentKit.DeckCard]
switch DeckValidator.build(csv: text) {
case .success(let c): cards = c
case .failure(let errors):
    fail("PackBuilder found \(errors.issues.count) problem(s). Nothing was written.\n\(errors)")
}

let files: [String: Data]
do { files = try PackWriter.files(cards: cards, deckVersion: version) } catch { fail("Couldn't encode packs: \(error)") }

let outURL = URL(fileURLWithPath: outPath)
if checkOnly {
    var stale: [String] = []
    for (name, data) in files.sorted(by: { $0.key < $1.key }) {
        if (try? Data(contentsOf: outURL.appendingPathComponent(name))) != data { stale.append(name) }
    }
    if !stale.isEmpty { fail("Packs are out of date: \(stale.joined(separator: ", ")). Run PackBuilder.") }
    print("Deck OK: \(cards.count) cards. Packs are up to date.")
} else {
    do {
        try FileManager.default.createDirectory(at: outURL, withIntermediateDirectories: true)
        for (name, data) in files { try data.write(to: outURL.appendingPathComponent(name)) }
    } catch { fail("Couldn't write packs: \(error)") }
    print("Deck OK: \(cards.count) cards, deck version \(version). Wrote \(files.count) files to \(outPath).")
}
