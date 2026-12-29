import Foundation

struct Track: Identifiable, Codable, Hashable {
    let videoId: String
    var title: String
    var channel: String
    var thumbnailURL: String
    var durationSeconds: Int?

    var id: String { videoId }

    var durationText: String {
        guard let s = durationSeconds else { return "" }
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, sec)
            : String(format: "%d:%02d", m, sec)
    }
}

struct Playlist: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var tracks: [Track] = []
}
