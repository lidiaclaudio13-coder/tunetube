import Foundation

enum YouTubeError: LocalizedError {
    case missingKey
    case http(Int, String)
    case decoding

    var errorDescription: String? {
        switch self {
        case .missingKey:
            return "Manca la chiave API YouTube. Inseriscila in Impostazioni."
        case .http(let code, let message):
            return "YouTube ha risposto \(code): \(message)"
        case .decoding:
            return "Risposta YouTube non leggibile."
        }
    }
}

/// Ricerca tramite YouTube Data API v3 ufficiale.
/// Costo quota: search.list = 100 unita', videos.list = 1 unita'.
/// Quota gratuita giornaliera: 10.000 unita' = circa 99 ricerche/giorno.
struct YouTubeService {
    let apiKey: String

    func search(_ query: String) async throws -> [Track] {
        guard !apiKey.trimmingCharacters(in: .whitespaces).isEmpty else {
            throw YouTubeError.missingKey
        }
        var components = URLComponents(string: "https://www.googleapis.com/youtube/v3/search")!
        components.queryItems = [
            URLQueryItem(name: "part", value: "snippet"),
            URLQueryItem(name: "type", value: "video"),
            URLQueryItem(name: "videoEmbeddable", value: "true"),
            URLQueryItem(name: "videoSyndicated", value: "true"),
            URLQueryItem(name: "maxResults", value: "25"),
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "key", value: apiKey)
        ]
        let response: SearchResponse = try await get(components.url!)
        var tracks = response.items.compactMap { item -> Track? in
            guard let videoId = item.id.videoId else { return nil }
            let thumb = item.snippet.thumbnails.high?.url
                ?? item.snippet.thumbnails.medium?.url
                ?? item.snippet.thumbnails.default?.url
                ?? ""
            return Track(
                videoId: videoId,
                title: item.snippet.title.decodedHTMLEntities,
                channel: item.snippet.channelTitle.decodedHTMLEntities,
                thumbnailURL: thumb,
                durationSeconds: nil
            )
        }
        let durations = try await durations(for: tracks.map(\.videoId))
        for i in tracks.indices {
            tracks[i].durationSeconds = durations[tracks[i].videoId]
        }
        return tracks
    }

    private func durations(for ids: [String]) async throws -> [String: Int] {
        guard !ids.isEmpty else { return [:] }
        var components = URLComponents(string: "https://www.googleapis.com/youtube/v3/videos")!
        components.queryItems = [
            URLQueryItem(name: "part", value: "contentDetails"),
            URLQueryItem(name: "id", value: ids.joined(separator: ",")),
            URLQueryItem(name: "key", value: apiKey)
        ]
        let response: VideosResponse = try await get(components.url!)
        var result: [String: Int] = [:]
        for item in response.items {
            if let seconds = Self.parseISO8601Duration(item.contentDetails.duration) {
                result[item.id] = seconds
            }
        }
        return result
    }

    private func get<T: Decodable>(_ url: URL) async throws -> T {
        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw YouTubeError.http(http.statusCode, String(body.prefix(300)))
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw YouTubeError.decoding
        }
    }

    /// "PT3M25S" -> 205, "PT1H2M3S" -> 3723
    static func parseISO8601Duration(_ value: String) -> Int? {
        var total = 0
        var number = ""
        var matched = false
        for ch in value {
            if ch.isNumber {
                number.append(ch)
            } else if let n = Int(number) {
                switch ch {
                case "H": total += n * 3600; matched = true
                case "M": total += n * 60; matched = true
                case "S": total += n; matched = true
                default: break
                }
                number = ""
            }
        }
        return matched ? total : nil
    }
}

private struct SearchResponse: Decodable {
    struct Item: Decodable {
        struct ID: Decodable { let videoId: String? }
        struct Snippet: Decodable {
            struct Thumbnails: Decodable {
                struct Thumb: Decodable { let url: String }
                let `default`: Thumb?
                let medium: Thumb?
                let high: Thumb?
            }
            let title: String
            let channelTitle: String
            let thumbnails: Thumbnails
        }
        let id: ID
        let snippet: Snippet
    }
    let items: [Item]
}

private struct VideosResponse: Decodable {
    struct Item: Decodable {
        struct ContentDetails: Decodable { let duration: String }
        let id: String
        let contentDetails: ContentDetails
    }
    let items: [Item]
}

extension String {
    var decodedHTMLEntities: String {
        var result = self
        let entities = [
            "&amp;": "&", "&quot;": "\"", "&#39;": "'", "&apos;": "'",
            "&lt;": "<", "&gt;": ">", "&nbsp;": " "
        ]
        for (entity, replacement) in entities {
            result = result.replacingOccurrences(of: entity, with: replacement)
        }
        return result
    }
}
