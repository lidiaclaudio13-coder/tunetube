import SwiftUI
import AVFoundation
import MediaPlayer
#if os(iOS)
import UIKit
#endif

/// Player nativo sviluppato per Onda: AVPlayer + stream audio ricavato
/// dall'API interna di YouTube (InnerTube, client ANDROID_VR).
/// Vantaggi: background, schermata di blocco, controlli remoti.
/// Limite noto: fuori dai termini ufficiali YouTube e fragile, se YouTube
/// cambia l'API interna va aggiornato il client qui sotto.
@MainActor
final class PlayerController: ObservableObject {
    @Published private(set) var current: Track?
    @Published private(set) var queue: [Track] = []
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published var showNowPlaying = false
    @Published var errorMessage: String?

    private var player: AVPlayer?
    private var endObserver: NSObjectProtocol?
    private weak var library: LibraryStore?

    var hasNext: Bool {
        guard let current, let index = queue.firstIndex(of: current) else { return false }
        return index < queue.count - 1
    }
    var hasPrevious: Bool {
        guard let current, let index = queue.firstIndex(of: current) else { return false }
        return index > 0
    }

    init() {
        setupRemoteCommands()
    }

    func play(_ track: Track, in tracks: [Track], library: LibraryStore) {
        queue = tracks
        self.library = library
        library.addRecent(track)
        Task { await load(track) }
    }

    func enqueue(_ track: Track) {
        if current == nil {
            queue = [track]
            Task { await load(track) }
        } else if !queue.contains(track) {
            queue.append(track)
        }
    }

    func next(library: LibraryStore) {
        guard let current, let index = queue.firstIndex(of: current),
              index < queue.count - 1 else { return }
        let track = queue[index + 1]
        library.addRecent(track)
        Task { await load(track) }
    }

    func previous(library: LibraryStore) {
        guard let current, let index = queue.firstIndex(of: current),
              index > 0 else { return }
        let track = queue[index - 1]
        library.addRecent(track)
        Task { await load(track) }
    }

    func togglePlayPause() {
        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
        updateNowPlaying()
    }

    private func load(_ track: Track) async {
        current = track
        isLoading = true
        errorMessage = nil
        do {
            let streamURL = try await InnerTube.audioStreamURL(videoId: track.videoId)
            guard current?.videoId == track.videoId else { return }
            let item = AVPlayerItem(url: streamURL)
            if let endObserver {
                NotificationCenter.default.removeObserver(endObserver)
            }
            endObserver = NotificationCenter.default.addObserver(
                forName: AVPlayerItem.didPlayToEndTimeNotification,
                object: item, queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    guard let self, let library = self.library else { return }
                    if self.hasNext {
                        self.next(library: library)
                    } else {
                        self.isPlaying = false
                        self.updateNowPlaying()
                    }
                }
            }
            if player == nil {
                player = AVPlayer(playerItem: item)
            } else {
                player?.replaceCurrentItem(with: item)
            }
            activateAudioSession()
            player?.play()
            isPlaying = true
            updateNowPlaying()
        } catch {
            errorMessage = "Impossibile riprodurre: \(error.localizedDescription)"
            isPlaying = false
        }
        isLoading = false
    }

    private func activateAudioSession() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
    }

    private func updateNowPlaying() {
        guard let current else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: current.title,
            MPMediaItemPropertyArtist: current.channel,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let player, let item = player.currentItem {
            let duration = item.duration.seconds
            if duration.isFinite {
                info[MPMediaItemPropertyPlaybackDuration] = duration
            }
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = player.currentTime().seconds
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info

        if let url = URL(string: current.thumbnailURL) {
            Task {
                if let (data, _) = try? await URLSession.shared.data(from: url) {
                    #if os(iOS)
                    if let image = UIImage(data: data) {
                        let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                        var updated = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
                        updated[MPMediaItemPropertyArtwork] = artwork
                        MPNowPlayingInfoCenter.default().nowPlayingInfo = updated
                    }
                    #elseif os(macOS)
                    if let image = NSImage(data: data) {
                        let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                        var updated = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
                        updated[MPMediaItemPropertyArtwork] = artwork
                        MPNowPlayingInfoCenter.default().nowPlayingInfo = updated
                    }
                    #endif
                }
            }
        }
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isPlaying else { return }
                self.togglePlayPause()
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPlaying else { return }
                self.togglePlayPause()
            }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, let library = self.library else { return }
                self.next(library: library)
            }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, let library = self.library else { return }
                self.previous(library: library)
            }
            return .success
        }
    }
}

/// Client InnerTube minimo: chiede al player interno di YouTube gli stream
/// del video fingendosi il client VR Android, che restituisce URL audio
/// diretti senza firma.
enum InnerTube {
    enum InnerTubeError: LocalizedError {
        case notPlayable(String)
        case noAudioStream
        case badResponse

        var errorDescription: String? {
            switch self {
            case .notPlayable(let reason): return reason
            case .noAudioStream: return "Nessuno stream audio disponibile per questo video."
            case .badResponse: return "Risposta non valida da YouTube."
            }
        }
    }

    static func audioStreamURL(videoId: String) async throws -> URL {
        var request = URLRequest(
            url: URL(string: "https://www.youtube.com/youtubei/v1/player?prettyPrint=false")!
        )
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(
            "com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue("28", forHTTPHeaderField: "X-YouTube-Client-Name")
        request.setValue("1.60.19", forHTTPHeaderField: "X-YouTube-Client-Version")

        let body: [String: Any] = [
            "videoId": videoId,
            "context": [
                "client": [
                    "clientName": "ANDROID_VR",
                    "clientVersion": "1.60.19",
                    "deviceMake": "Oculus",
                    "deviceModel": "Quest 3",
                    "androidSdkVersion": 32,
                    "osName": "Android",
                    "osVersion": "12L",
                    "hl": "it",
                    "gl": "IT"
                ]
            ],
            "playbackContext": [
                "contentPlaybackContext": ["html5Preference": "HTML5_PREF_WANTS"]
            ],
            "racyCheckOk": true,
            "contentCheckOk": true
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw InnerTubeError.badResponse
        }

        if let status = json["playabilityStatus"] as? [String: Any],
           let state = status["status"] as? String, state != "OK" {
            let reason = status["reason"] as? String ?? "Video non riproducibile (\(state))."
            throw InnerTubeError.notPlayable(reason)
        }

        guard let streaming = json["streamingData"] as? [String: Any],
              let formats = streaming["adaptiveFormats"] as? [[String: Any]] else {
            throw InnerTubeError.noAudioStream
        }

        let audio = formats.filter {
            ($0["mimeType"] as? String)?.hasPrefix("audio/mp4") == true && $0["url"] != nil
        }
        let best = audio.max {
            (($0["bitrate"] as? Int) ?? 0) < (($1["bitrate"] as? Int) ?? 0)
        }
        guard let urlString = best?["url"] as? String,
              let url = URL(string: urlString) else {
            throw InnerTubeError.noAudioStream
        }
        return url
    }
}
