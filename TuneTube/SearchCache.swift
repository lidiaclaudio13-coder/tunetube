import Foundation

/// Cache locale delle ricerche: stessa query = zero quota consumata.
/// I risultati restano validi 7 giorni, poi la ricerca viene rifatta.
@MainActor
final class SearchCache {
    static let shared = SearchCache()

    private struct Entry: Codable {
        var date: Date
        var tracks: [Track]
    }

    private var entries: [String: Entry] = [:]
    private let maxAge: TimeInterval = 7 * 24 * 3600

    private var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("search-cache.json")
    }

    private init() {
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode([String: Entry].self, from: data) {
            entries = decoded
        }
    }

    func tracks(for query: String) -> [Track]? {
        let key = normalize(query)
        guard let entry = entries[key],
              Date().timeIntervalSince(entry.date) < maxAge else { return nil }
        return entry.tracks
    }

    func store(_ tracks: [Track], for query: String) {
        entries[normalize(query)] = Entry(date: Date(), tracks: tracks)
        // Tieni la cache leggera: massimo 200 ricerche salvate.
        if entries.count > 200 {
            let sorted = entries.sorted { $0.value.date > $1.value.date }
            entries = Dictionary(uniqueKeysWithValues: Array(sorted.prefix(200)))
        }
        if let data = try? JSONEncoder().encode(entries) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    private func normalize(_ query: String) -> String {
        query.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
