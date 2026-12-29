import SwiftUI

// Design "Onda": chiaro editoriale, serif corsivo, arancio bruciato.
enum Onda {
    static let bg = Color(red: 0.973, green: 0.961, blue: 0.937)
    static let panel = Color(red: 0.937, green: 0.918, blue: 0.882)
    static let ink = Color(red: 0.110, green: 0.102, blue: 0.094)
    static let muted = Color(red: 0.478, green: 0.455, blue: 0.427)
    static let accent = Color(red: 0.718, green: 0.322, blue: 0.055)
    static let line = Color(red: 0.110, green: 0.102, blue: 0.094).opacity(0.12)

    static func serif(_ size: CGFloat, italic: Bool = false) -> Font {
        let base = Font.system(size: size, weight: .semibold, design: .serif)
        return italic ? base.italic() : base
    }
    static func mono(_ size: CGFloat = 11) -> Font {
        .system(size: size, weight: .medium, design: .monospaced)
    }
}

struct ContentView: View {
    @EnvironmentObject var player: PlayerController
    @State private var selection: Section = .home

    enum Section: String, CaseIterable, Identifiable {
        case home = "Home"
        case search = "Cerca"
        case library = "La tua libreria"
        case settings = "Impostazioni"
        var id: String { rawValue }
        var icon: String {
            switch self {
            case .home: return "house"
            case .search: return "magnifyingglass"
            case .library: return "music.note.list"
            case .settings: return "gearshape"
            }
        }
    }

    var body: some View {
        Group {
            #if os(macOS)
            NavigationSplitView {
                sidebar.navigationSplitViewColumnWidth(min: 210, ideal: 230, max: 260)
            } detail: {
                detail
            }
            #else
            TabView(selection: $selection) {
                HomeView().tabItem { Label("Home", systemImage: "house") }.tag(Section.home)
                SearchView().tabItem { Label("Cerca", systemImage: "magnifyingglass") }.tag(Section.search)
                LibraryView().tabItem { Label("Libreria", systemImage: "music.note.list") }.tag(Section.library)
                SettingsView().tabItem { Label("Impostazioni", systemImage: "gearshape") }.tag(Section.settings)
            }
            #endif
        }
        .tint(Onda.accent)
        .background(Onda.bg)
        .safeAreaInset(edge: .bottom) {
            if player.current != nil { BottomPlayerView() }
        }
    }

    #if os(macOS)
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Circle().fill(Onda.accent).frame(width: 8, height: 8)
                Text("Onda").font(.system(size: 17, weight: .bold)).foregroundStyle(Onda.ink)
            }
            .padding(.horizontal, 18).padding(.vertical, 16)

            ForEach(Section.allCases) { section in
                Button { selection = section } label: {
                    HStack(spacing: 12) {
                        Image(systemName: section.icon).frame(width: 18)
                        Text(section.rawValue)
                        Spacer()
                    }
                    .font(.system(size: 14, weight: selection == section ? .semibold : .regular))
                    .foregroundStyle(selection == section ? Onda.ink : Onda.muted)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(selection == section ? Onda.panel : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 10)
            }
            Spacer()
            Divider().overlay(Onda.line)
            Text("CATALOGO YOUTUBE").font(Onda.mono(10)).foregroundStyle(Onda.muted).padding(18)
        }
        .background(Onda.bg)
    }

    @ViewBuilder
    private var detail: some View {
        switch selection {
        case .home: HomeView()
        case .search: SearchView()
        case .library: LibraryView()
        case .settings: SettingsView()
        }
    }
    #endif
}

struct PageHeader: View {
    let kicker: String
    let title: String
    let italic: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(kicker).font(Onda.mono()).foregroundStyle(Onda.accent)
            (Text(title).font(Onda.serif(38)) + Text(italic).font(Onda.serif(38, italic: true)))
                .foregroundStyle(Onda.ink)
            if let subtitle {
                Text(subtitle).foregroundStyle(Onda.muted)
            }
        }
    }
}

// MARK: - Home

struct HomeView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                PageHeader(kicker: "SELEZIONE PERSONALE", title: "Ascolti di ",
                           italic: "mezzo inverno",
                           subtitle: "La tua musica da YouTube, senza abbonamento.")
                if !library.recents.isEmpty {
                    section(title: "Riprendi l'ascolto", tracks: library.recents)
                }
                if !library.favorites.isEmpty {
                    section(title: "Preferiti", tracks: library.favorites)
                }
                if library.recents.isEmpty && library.favorites.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Niente qui, per ora").font(Onda.serif(22))
                        Text("Cerca una canzone e premi play. I recenti e i preferiti appariranno qui.")
                            .foregroundStyle(Onda.muted)
                    }
                    .padding(.top, 24)
                }
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Onda.bg)
    }

    private func section(title: String, tracks: [Track]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased()).font(Onda.mono()).foregroundStyle(Onda.muted)
            Divider().overlay(Onda.line)
            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                TrackRow(track: track, number: index + 1)
                    .contentShape(Rectangle())
                    .onTapGesture { player.play(track, in: tracks, library: library) }
                    .contextMenu { TrackMenu(track: track) }
                Divider().overlay(Onda.line)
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
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(kicker: "CATALOGO YOUTUBE", title: "Cerca ", italic: "un brano")

                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Onda.muted)
                    TextField("Canzone, artista, album", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16))
                        .onSubmit { Task { await search() } }
                    if isSearching { ProgressView().controlSize(.small) }
                    Button("Cerca") { Task { await search() } }
                        .buttonStyle(.borderedProminent).tint(Onda.ink)
                }
                .padding(12)
                .background(Color.white.opacity(0.55))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Onda.line))
                .clipShape(RoundedRectangle(cornerRadius: 10))

                if apiKey.isEmpty {
                    Label("Prima inserisci la chiave API YouTube in Impostazioni.",
                          systemImage: "key.fill").foregroundStyle(Onda.accent)
                }
                if let errorMessage { Text(errorMessage).foregroundStyle(.red) }

                VStack(spacing: 0) {
                    ForEach(Array(results.enumerated()), id: \.element.id) { index, track in
                        TrackRow(track: track, number: index + 1)
                            .contentShape(Rectangle())
                            .onTapGesture { player.play(track, in: results, library: library) }
                            .contextMenu { TrackMenu(track: track) }
                        Divider().overlay(Onda.line)
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Onda.bg)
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
    @State private var openPlaylist: Playlist?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                PageHeader(kicker: "LIBRERIA", title: "La tua ", italic: "libreria")
                if let playlist = openPlaylist {
                    playlistDetail(playlist)
                } else {
                    favoritesSection
                    playlistsSection
                }
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Onda.bg)
        .alert("Nuova playlist", isPresented: $showNewPlaylist) {
            TextField("Nome", text: $newPlaylistName)
            Button("Crea") {
                library.createPlaylist(name: newPlaylistName)
                newPlaylistName = ""
            }
            Button("Annulla", role: .cancel) { newPlaylistName = "" }
        }
    }

    private var favoritesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("PREFERITI").font(Onda.mono()).foregroundStyle(Onda.muted)
            Divider().overlay(Onda.line)
            if library.favorites.isEmpty {
                Text("Nessun preferito. Tocca il cuore su una canzone.")
                    .foregroundStyle(Onda.muted).padding(.vertical, 8)
            }
            ForEach(Array(library.favorites.enumerated()), id: \.element.id) { index, track in
                TrackRow(track: track, number: index + 1)
                    .contentShape(Rectangle())
                    .onTapGesture { player.play(track, in: library.favorites, library: library) }
                    .contextMenu { TrackMenu(track: track) }
                Divider().overlay(Onda.line)
            }
        }
    }

    private var playlistsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("PLAYLIST SALVATE").font(Onda.mono()).foregroundStyle(Onda.muted)
                Spacer()
                Button { showNewPlaylist = true } label: { Label("Nuova", systemImage: "plus") }
                    .buttonStyle(.bordered).tint(Onda.ink)
            }
            if library.playlists.isEmpty {
                Text("Nessuna playlist.").foregroundStyle(Onda.muted)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 18)],
                      alignment: .leading, spacing: 22) {
                ForEach(library.playlists) { playlist in
                    VStack(alignment: .leading, spacing: 8) {
                        playlistCover(playlist)
                        Text(playlist.name).font(Onda.serif(18)).foregroundStyle(Onda.ink).lineLimit(1)
                        Text("\(playlist.tracks.count) brani")
                            .font(Onda.mono()).foregroundStyle(Onda.muted)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { openPlaylist = playlist }
                    .contextMenu {
                        Button(role: .destructive) { library.deletePlaylist(playlist) } label: {
                            Label("Elimina playlist", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    private func playlistCover(_ playlist: Playlist) -> some View {
        Group {
            if let first = playlist.tracks.first {
                AsyncImage(url: URL(string: first.thumbnailURL)) { image in
                    image.resizable().scaledToFill()
                } placeholder: { Onda.panel }
            } else {
                ZStack {
                    Onda.panel
                    Image(systemName: "music.note").font(.largeTitle).foregroundStyle(Onda.muted)
                }
            }
        }
        .frame(height: 150)
        .frame(maxWidth: .infinity)
        .clipped()
    }

    private func playlistDetail(_ playlist: Playlist) -> some View {
        let live = library.playlists.first { $0.id == playlist.id } ?? playlist
        return VStack(alignment: .leading, spacing: 14) {
            Button { openPlaylist = nil } label: { Label("Libreria", systemImage: "chevron.left") }
                .buttonStyle(.plain).foregroundStyle(Onda.muted)
            Text(live.name).font(Onda.serif(34)).foregroundStyle(Onda.ink)
            Text("\(live.tracks.count) BRANI").font(Onda.mono()).foregroundStyle(Onda.muted)
            if let first = live.tracks.first {
                Button { player.play(first, in: live.tracks, library: library) } label: {
                    Label("Riproduci", systemImage: "play.fill")
                        .padding(.horizontal, 18).padding(.vertical, 10)
                        .background(Onda.ink).foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            VStack(spacing: 0) {
                ForEach(Array(live.tracks.enumerated()), id: \.element.id) { index, track in
                    TrackRow(track: track, number: index + 1)
                        .contentShape(Rectangle())
                        .onTapGesture { player.play(track, in: live.tracks, library: library) }
                        .contextMenu {
                            TrackMenu(track: track)
                            Button(role: .destructive) { library.remove(track, from: live) } label: {
                                Label("Rimuovi dalla playlist", systemImage: "minus.circle")
                            }
                        }
                    Divider().overlay(Onda.line)
                }
            }
        }
    }
}

// MARK: - Impostazioni

struct SettingsView: View {
    @AppStorage("youtubeApiKey") private var apiKey = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                PageHeader(kicker: "IMPOSTAZIONI", title: "Le tue ", italic: "impostazioni")
                VStack(alignment: .leading, spacing: 10) {
                    Text("CHIAVE API YOUTUBE").font(Onda.mono()).foregroundStyle(Onda.muted)
                    TextField("Incolla la chiave API", text: $apiKey)
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .padding(12)
                        .background(Color.white.opacity(0.55))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Onda.line))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    Text("Serve per la ricerca. Quota gratuita: circa 99 ricerche nuove al giorno, le ripetute sono in cache. La chiave resta solo su questo dispositivo.")
                        .font(.caption).foregroundStyle(Onda.muted)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("LIMITI NOTI").font(Onda.mono()).foregroundStyle(Onda.muted)
                    Text("Player nativo con stream audio da YouTube: background e schermata di blocco attivi. Lo stream usa l'API interna di YouTube, fuori dai termini ufficiali: se YouTube la cambia, la riproduzione può rompersi finché non aggiorniamo il client.")
                        .font(.caption).foregroundStyle(Onda.muted)
                }
            }
            .padding(28)
            .frame(maxWidth: 640, alignment: .leading)
        }
        .background(Onda.bg)
    }
}

// MARK: - Player

struct BottomPlayerView: View {
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var library: LibraryStore

    var body: some View {
        if let track = player.current {
            VStack(spacing: 0) {
                if player.showNowPlaying {
                    AsyncImage(url: URL(string: track.thumbnailURL)) { image in
                        image.resizable().scaledToFill()
                    } placeholder: { Onda.panel }
                    .frame(height: 240)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    if player.queue.count > 1 {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("CODA").font(Onda.mono()).foregroundStyle(Onda.muted)
                                    .padding(.vertical, 10)
                                ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, queued in
                                    TrackRow(track: queued, number: index + 1,
                                             highlighted: queued.videoId == player.current?.videoId)
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            player.play(queued, in: player.queue, library: library)
                                        }
                                    Divider().overlay(Onda.line)
                                }
                            }
                            .padding(.horizontal, 20)
                        }
                        .frame(maxHeight: 230)
                    }
                    Divider().overlay(Onda.line)
                }

                HStack(spacing: 14) {
                    AsyncImage(url: URL(string: track.thumbnailURL)) { image in
                        image.resizable().scaledToFill()
                    } placeholder: { Onda.panel }
                    .frame(width: 54, height: 54)
                    .clipped()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Onda.ink).lineLimit(1)
                        Text(track.channel)
                            .font(.system(size: 12)).foregroundStyle(Onda.muted).lineLimit(1)
                    }
                    .frame(minWidth: 120, alignment: .leading)

                    Spacer()

                    Button { library.toggleFavorite(track) } label: {
                        Image(systemName: library.isFavorite(track) ? "heart.fill" : "heart")
                            .foregroundStyle(Onda.accent)
                    }
                    .buttonStyle(.plain)

                    Button { player.previous(library: library) } label: {
                        Image(systemName: "backward.fill")
                    }
                    .buttonStyle(.plain).foregroundStyle(Onda.ink)
                    .disabled(!player.hasPrevious)

                    Button { player.togglePlayPause() } label: {
                        Image(systemName: player.isLoading ? "hourglass" : (player.isPlaying ? "pause.fill" : "play.fill"))
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Onda.ink)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)

                    Button { player.next(library: library) } label: {
                        Image(systemName: "forward.fill")
                    }
                    .buttonStyle(.plain).foregroundStyle(Onda.ink)
                    .disabled(!player.hasNext)

                    Button { withAnimation { player.showNowPlaying.toggle() } } label: {
                        Image(systemName: player.showNowPlaying ? "chevron.down" : "chevron.up")
                    }
                    .buttonStyle(.plain).foregroundStyle(Onda.muted)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
            }
            .background(Onda.bg)
            .overlay(alignment: .top) { Divider().overlay(Onda.line) }
            .overlay(alignment: .top) {
                if let error = player.errorMessage {
                    Text(error)
                        .font(.caption).foregroundStyle(.white)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Color.red.opacity(0.9))
                        .clipShape(Capsule())
                        .offset(y: -34)
                }
            }
        }
    }
}

// MARK: - Componenti

struct TrackRow: View {
    @EnvironmentObject var library: LibraryStore
    let track: Track
    var number: Int?
    var highlighted: Bool = false

    var body: some View {
        HStack(spacing: 14) {
            if let number {
                Text(String(format: "%02d", number))
                    .font(Onda.mono(12))
                    .foregroundStyle(highlighted ? Onda.accent : Onda.muted)
                    .frame(width: 26, alignment: .leading)
            }
            AsyncImage(url: URL(string: track.thumbnailURL)) { image in
                image.resizable().scaledToFill()
            } placeholder: { Onda.panel }
            .frame(width: 48, height: 48)
            .clipped()

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(highlighted ? Onda.accent : Onda.ink)
                    .lineLimit(1)
                Text(track.channel)
                    .font(.system(size: 12.5)).foregroundStyle(Onda.muted).lineLimit(1)
            }
            Spacer()
            Button { library.toggleFavorite(track) } label: {
                Image(systemName: library.isFavorite(track) ? "heart.fill" : "heart")
                    .foregroundStyle(Onda.accent)
            }
            .buttonStyle(.plain)
            if !track.durationText.isEmpty {
                Text(track.durationText)
                    .font(Onda.mono(12)).foregroundStyle(Onda.muted)
                    .frame(width: 44, alignment: .trailing)
            }
        }
        .padding(.vertical, 9)
    }
}

struct TrackMenu: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerController
    let track: Track

    var body: some View {
        Button { library.toggleFavorite(track) } label: {
            Label(library.isFavorite(track) ? "Rimuovi dai preferiti" : "Aggiungi ai preferiti",
                  systemImage: library.isFavorite(track) ? "heart.slash" : "heart")
        }
        Button { player.enqueue(track) } label: {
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
