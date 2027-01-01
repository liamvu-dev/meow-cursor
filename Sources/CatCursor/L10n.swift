import Foundation

/// Interface languages: English and Vietnamese only.
enum Language: String, CaseIterable, Identifiable {
    case en, vi
    var id: String { rawValue }
    var name: String { self == .en ? "English" : "Tiếng Việt" }

    static func match(_ preferred: [String]) -> Language {
        for p in preferred {
            let code = Locale.Language(identifier: p).languageCode?.identifier ?? ""
            if let l = Language(rawValue: code) { return l }
        }
        return .en
    }
    static let system = match(Locale.preferredLanguages)
}

/// Interface text lives in locales/<lang>.lproj/Localizable.strings.
enum L10n {
    static var choice: Language?
    static var language: Language { choice ?? .system }

    static let folder: URL? = {
        let places = [Bundle.main.resourceURL, URL(fileURLWithPath: "locales")]
        return places.compactMap { $0 }.first {
            FileManager.default.fileExists(atPath: file(.en, in: $0).path)
        }
    }()
    private static func file(_ l: Language, in folder: URL) -> URL {
        folder.appendingPathComponent("\(l.rawValue).lproj/Localizable.strings")
    }
    static let tables: [Language: [String: String]] = Dictionary(uniqueKeysWithValues: Language.allCases.map { l in
        (l, folder.flatMap { NSDictionary(contentsOf: file(l, in: $0)) } as? [String: String] ?? [:])
    })
    static func find(_ key: String) -> String? { tables[language]?[key] ?? tables[.en]?[key] }
}

func tr(_ key: String, _ args: String...) -> String {
    let s = L10n.find(key) ?? key
    return args.isEmpty ? s : String(format: s, arguments: args.map { $0 as NSString })
}
