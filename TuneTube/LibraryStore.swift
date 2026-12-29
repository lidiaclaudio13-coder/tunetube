import Foundation

/// Libreria locale: preferiti, playlist, recenti. JSON in Application Support.
/// Nessun account, nessun server, costo zero.
@MainActor
final class LibraryStore: ObservableObject {
    @Published var favorites: [Track] = [] { didSet { save() } }
    @Published var playlists: [Playlist] = [] { didSet { save() } }
    @Published var recents: [Track] = [] { didSet { save() } }

    private struct Snapshot: Codable {
        var favorites: [Track]
        var playlists: [Playlist]
        var recents: [Track]
    }

    private var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("library.json")
    }

    private var isLoading = false

    init() {
        isLoading = true
        if let data = try? Data(contentsOf: fileURL),
           let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) {
            favorites = snapshot.favorites
            playlists = snapshot.playlists
            recents = snapshot.recents
        }
        isLoading = false
    }

    private func save() {
        guard !isLoading else { return }
        let snapshot = Snapshot(favorites: favorites, playlists: playlists, recents: recents)
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    func isFavorite(_ track: Track) -> Bool {
        favorites.contains { $0.videoId == track.videoId }
    }

    func toggleFavorite(_ track: Track) {
        if isFavorite(track) {
            favorites.removeAll { $0.videoId == track.videoId }
        } else {
            favorites.insert(track, at: 0)
        }
    }

    func addRecent(_ track: Track) {
        recents.removeAll { $0.videoId == track.videoId }
        recents.insert(track, at: 0)
        if recents.count > 50 { recents = Array(recents.prefix(50)) }
    }

    func createPlaylist(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        playlists.append(Playlist(name: trimmed))
    }

    func deletePlaylist(_ playlist: Playlist) {
        playlists.removeAll { $0.id == playlist.id }
    }

    func add(_ track: Track, to playlist: Playlist) {
        guard let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
        if !playlists[index].tracks.contains(where: { $0.videoId == track.videoId }) {
            playlists[index].tracks.append(track)
        }
    }

    func remove(_ track: Track, from playlist: Playlist) {
        guard let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
        playlists[index].tracks.removeAll { $0.videoId == track.videoId }
    }
}
