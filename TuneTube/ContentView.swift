import SwiftUI

struct ContentView: View {
    @EnvironmentObject var player: PlayerController

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Home", systemImage: "house.fill") }
            SearchView()
                .tabItem { Label("Cerca", systemImage: "magnifyingglass") }
            LibraryView()
                .tabItem { Label("Libreria", systemImage: "music.note.list") }
            SettingsView()
                .tabItem { Label("Impostazioni", systemImage: "gearshape.fill") }
        }
        .tint(.green)
        .safeAreaInset(edge: .bottom) {
            if player.current != nil {
                BottomPlayerView()
            }
        }
    }
}

// MARK: - Home

struct HomeView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerController

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if !library.recents.isEmpty {
                        section(title: "Ascoltati di recente", tracks: library.recents)
                    }
                    if !library.favorites.isEmpty {
                        section(title: "Preferiti", tracks: library.favorites)
                    }
                    if library.recents.isEmpty && library.favorites.isEmpty {
                        ContentUnavailableView(
                            "Niente qui, per ora",
                            systemImage: "music.note",
                            description: Text("Cerca una canzone nella scheda Cerca e premi play.")
                        )
                        .padding(.top, 60)
                    }
                }
                .padding()
            }
            .navigationTitle("TuneTube")
        }
    }

    private func section(title: String, tracks: [Track]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title2.bold())
            ForEach(tracks) { track in
                TrackRow(track: track)
                    .contentShape(Rectangle())
                    .onTapGesture { player.play(track, in: tracks, library: library) }
            }
        }
    }
}

// MARK: - Cerca

struct SearchView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerController
    @AppStorage("youtubeApiKey") private var apiKey = ""

    @State private var query = ""
    @State private var results: [Track] = []
    @State private var isSearching = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                if apiKey.isEmpty {
                    Section {
                        Label(
                            "Prima inserisci la chiave API YouTube in Impostazioni.",
                            systemImage: "key.fill"
                        )
                    }
                }
                if isSearching {
                    HStack { Spacer(); ProgressView(); Spacer() }
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
                ForEach(results) { track in
                    TrackRow(track: track)
                        .contentShape(Rectangle())
                        .onTapGesture { player.play(track, in: results, library: library) }
                        .contextMenu { TrackMenu(track: track) }
                }
            }
            .navigationTitle("Cerca")
            .searchable(text: $query, prompt: "Canzone, artista, album")
            .onSubmit(of: .search) { Task { await search() } }
        }
    }

    private func search() async {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        isSearching = true
        errorMessage = nil
        defer { isSearching = false }
        if let cached = SearchCache.shared.tracks(for: trimmed) {
            results = cached
            return
        }
        do {
            results = try await YouTubeService(apiKey: apiKey).search(trimmed)
            SearchCache.shared.store(results, for: trimmed)
            if results.isEmpty { errorMessage = "Nessun risultato per \"\(trimmed)\"." }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Libreria

struct LibraryView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerController
    @State private var newPlaylistName = ""
    @State private var showNewPlaylist = false

    var body: some View {
        NavigationStack {
            List {
                Section("Preferiti") {
                    if library.favorites.isEmpty {
                        Text("Nessun preferito. Tocca il cuore su una canzone.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(library.favorites) { track in
                        TrackRow(track: track)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                player.play(track, in: library.favorites, library: library)
                            }
                            .contextMenu { TrackMenu(track: track) }
                    }
                }
                Section("Playlist") {
                    if library.playlists.isEmpty {
                        Text("Nessuna playlist.").foregroundStyle(.secondary)
                    }
                    ForEach(library.playlists) { playlist in
                        NavigationLink {
                            PlaylistView(playlist: playlist)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(playlist.name)
                                Text("\(playlist.tracks.count) brani")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets { library.deletePlaylist(library.playlists[index]) }
                    }
                }
            }
            .navigationTitle("Libreria")
            .toolbar {
                Button {
                    showNewPlaylist = true
                } label: {
                    Label("Nuova playlist", systemImage: "plus")
                }
            }
            .alert("Nuova playlist", isPresented: $showNewPlaylist) {
                TextField("Nome", text: $newPlaylistName)
                Button("Crea") {
                    library.createPlaylist(name: newPlaylistName)
                    newPlaylistName = ""
                }
                Button("Annulla", role: .cancel) { newPlaylistName = "" }
            }
        }
    }
}

struct PlaylistView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerController
    let playlist: Playlist

    private var livePlaylist: Playlist {
        library.playlists.first { $0.id == playlist.id } ?? playlist
    }

    var body: some View {
        List {
            ForEach(livePlaylist.tracks) { track in
                TrackRow(track: track)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        player.play(track, in: livePlaylist.tracks, library: library)
                    }
                    .contextMenu { TrackMenu(track: track) }
            }
            .onDelete { offsets in
                for index in offsets {
                    library.remove(livePlaylist.tracks[index], from: livePlaylist)
                }
            }
        }
        .navigationTitle(livePlaylist.name)
        .toolbar {
            if let first = livePlaylist.tracks.first {
                Button {
                    player.play(first, in: livePlaylist.tracks, library: library)
                } label: {
                    Label("Riproduci", systemImage: "play.fill")
                }
            }
        }
    }
}

// MARK: - Impostazioni

struct SettingsView: View {
    @AppStorage("youtubeApiKey") private var apiKey = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Chiave API YouTube") {
                    TextField("Incolla la chiave API", text: $apiKey)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                    Text("Serve per la ricerca. Quota gratuita: circa 99 ricerche al giorno. La chiave resta solo su questo dispositivo.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("Limiti noti") {
                    Text("Il player YouTube deve restare visibile: su iPhone niente riproduzione in background o a schermo spento, niente download offline. È un limite imposto da YouTube, non dall'app.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Impostazioni")
        }
    }
}

// MARK: - Player

/// Unica WKWebView persistente: piccola nella barra, grande quando espansa.
/// Se la view venisse ricreata a ogni apertura, la riproduzione ripartirebbe.
struct BottomPlayerView: View {
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var library: LibraryStore

    var body: some View {
        if let track = player.current {
            VStack(spacing: 12) {
                YouTubePlayerView()
                    .frame(
                        width: player.showNowPlaying ? nil : 96,
                        height: player.showNowPlaying ? 220 : 54
                    )
                    .frame(maxWidth: player.showNowPlaying ? .infinity : 96)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title).font(.subheadline.bold()).lineLimit(1)
                        Text(track.channel).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Button {
                        library.toggleFavorite(track)
                    } label: {
                        Image(systemName: library.isFavorite(track) ? "heart.fill" : "heart")
                    }
                    Button {
                        player.previous(library: library)
                    } label: {
                        Image(systemName: "backward.fill")
                    }
                    .disabled(!player.hasPrevious)
                    Button {
                        player.togglePlayPause()
                    } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title2)
                    }
                    Button {
                        player.next(library: library)
                    } label: {
                        Image(systemName: "forward.fill")
                    }
                    .disabled(!player.hasNext)
                    Button {
                        withAnimation { player.showNowPlaying.toggle() }
                    } label: {
                        Image(systemName: player.showNowPlaying ? "chevron.down" : "chevron.up")
                    }
                }

                if player.showNowPlaying && player.queue.count > 1 {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Coda").font(.headline)
                            ForEach(player.queue) { queued in
                                TrackRow(
                                    track: queued,
                                    highlighted: queued.videoId == player.current?.videoId
                                )
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    player.play(queued, in: player.queue, library: library)
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 260)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
    }
}

// MARK: - Componenti

struct TrackRow: View {
    let track: Track
    var highlighted: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: track.thumbnailURL)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.gray.opacity(0.3)
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.subheadline.bold())
                    .lineLimit(2)
                    .foregroundStyle(highlighted ? Color.green : Color.primary)
                Text(track.channel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if !track.durationText.isEmpty {
                Text(track.durationText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct TrackMenu: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerController
    let track: Track

    var body: some View {
        Button {
            library.toggleFavorite(track)
        } label: {
            Label(
                library.isFavorite(track) ? "Rimuovi dai preferiti" : "Aggiungi ai preferiti",
                systemImage: library.isFavorite(track) ? "heart.slash" : "heart"
            )
        }
        Button {
            player.enqueue(track)
        } label: {
            Label("Aggiungi alla coda", systemImage: "text.append")
        }
        if !library.playlists.isEmpty {
            Menu {
                ForEach(library.playlists) { playlist in
                    Button(playlist.name) { library.add(track, to: playlist) }
                }
            } label: {
                Label("Aggiungi a playlist", systemImage: "music.note.list")
            }
        }
    }
}
