import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

@main
struct SolaSlideshowApp: App {
    init() {
        #if DEBUG
        DemoData.seedIfRequested(Library.shared)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

struct RootView: View {
    /// Shared by all windows; each window has its own player.
    private let library = Library.shared
    @State private var player = Player(library: .shared)
    @Environment(\.scenePhase) private var scenePhase

    @State private var message: StartView.Message?
    @State private var waiting: StartView.Waiting?
    @State private var scanTask: Task<Void, Never>?
    @State private var showHelp = false
    /// This window's hidden session: true while the hidden list is open, which only happens
    /// after Face ID. Going back or leaving the app ends it.
    @State private var hiddenOpen = false
    /// An authentication prompt is open; a second request waits for nothing and is dropped.
    @State private var unlocking = false
    /// Goes up when the app goes to the background, so a Face ID success that arrives
    /// afterwards opens or hides nothing.
    @State private var lockGeneration = 0
    @State private var askPasscode = false
    @State private var importing = false
    @State private var importFolder = true
    @State private var pickingPhotos = false
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var pickingAlbum = false
    @State private var albumAccessLimited = false

    var body: some View {
        ZStack {
            NavigationStack {
                StartView(library: library, player: player, message: $message, waiting: waiting,
                          onPick: pick, onStopWaiting: stopWaiting, onOpen: openSaved, onHelp: openHelp,
                          onHidden: openHidden, onHide: hide)
                    .navigationDestination(isPresented: $hiddenOpen) {
                        HiddenView(library: library, message: message, waiting: waiting,
                                   onStopWaiting: stopWaiting, onOpen: openSaved)
                    }
            }
            .accessibilityHidden(player.isOpen)

            // Above the list, so closing a slideshow started in the hidden list goes back there.
            if player.isOpen {
                PlayerView(player: player, onPick: pick)
                    .transition(.opacity)
                    .zIndex(1)
            }

            // Keeps the hidden list and a hidden slideshow out of the app switcher.
            if coversHiddenContent {
                Color.black.ignoresSafeArea().zIndex(2)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: player.isOpen)
        .fontDesign(.rounded)
        .tint(Color.accent)
        .sheet(isPresented: $showHelp) {
            HelpView(library: library)
        }
        .alert("Hidden slideshows need a passcode", isPresented: $askPasscode) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Set a passcode in Settings to hide slideshows or see hidden ones. Slideshows hidden earlier, or on your other devices, show up again once a passcode is set.")
        }
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: importFolder ? [.folder] : [.image],
                      allowsMultipleSelection: !importFolder) { result in
            handleImport(result)
        }
        .sheet(isPresented: $pickingAlbum) {
            AlbumPicker(limited: albumAccessLimited) { album in
                pickingAlbum = false
                openAlbum(album)
            }
        }
        .photosPicker(isPresented: $pickingPhotos, selection: $photoSelection, matching: .images,
                      preferredItemEncoding: .current)
        .onChange(of: photoSelection) { _, items in
            guard !items.isEmpty else { return }
            photoSelection = []
            begin(items.map { .photo($0) }, origin: .picked)
        }
        .onChange(of: scenePhase) { _, phase in
            // Leaving the app closes everything hidden; getting back goes through Face ID.
            // Only the background counts: the Face ID prompt itself makes the app inactive.
            // On the Mac a window on another desktop is in the background too, so there
            // only hiding the app or minimizing a window counts (below).
            #if !targetEnvironment(macCatalyst)
            if phase == .background { lockHidden() }
            #endif
            if phase == .active { Task { await library.cloud.syncNow() } }
        }
        #if targetEnvironment(macCatalyst)
        // AppKit's notifications reach a Catalyst app's default center. They don't say which
        // window was minimized, so minimizing any window closes hidden content in all of them.
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("NSApplicationDidHideNotification"))) { _ in
            lockHidden()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("NSWindowDidMiniaturizeNotification"))) { _ in
            lockHidden()
        }
        #endif
        // A slideshow hidden while it plays here, from another window or another device,
        // closes unless this window's hidden list is open.
        .onChange(of: playsHiddenWhileLocked) { _, locked in
            if locked { player.close() }
        }
        // A message about a hidden slideshow waits in the hidden list until it was seen there.
        .onChange(of: hiddenOpen) { _, open in
            if !open { library.hiddenNotice = nil }
        }
        .onAppear {
            player.onFailure = { text in message = .init(text: text, isError: true) }
        }
        #if DEBUG
        // App Store screenshots: `-demoScreen settings` opens the top slideshow with its
        // settings once the demo slideshows are there (see DemoData), `-demoScreen play` only
        // plays it. On the Mac, `-demoWindow 720x830` sets the window size in points.
        .task {
            #if targetEnvironment(macCatalyst)
            if let size = UserDefaults.standard.string(forKey: "demoWindow")?.split(separator: "x").compactMap({ Double($0) }),
               size.count == 2,
               let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
                scene.requestGeometryUpdate(.Mac(systemFrame: CGRect(x: 200, y: 120, width: size[0], height: size[1])))
            }
            #endif
            let screen = UserDefaults.standard.string(forKey: "demoScreen")
            guard screen == "settings" || screen == "play" else { return }
            while library.list(hidden: false).isEmpty || library.isBusy {
                try? await Task.sleep(for: .milliseconds(300))
            }
            guard let top = library.list(hidden: false).first else { return }
            openSaved(top)
            // A folder is read first; the player opens once that is done.
            for _ in 0..<50 where !player.isOpen { try? await Task.sleep(for: .milliseconds(200)) }
            try? await Task.sleep(for: .seconds(1))
            if screen == "settings" { player.sheetOpen = true }
        }
        #endif
    }

    /// Closes the hidden list and a hidden slideshow that is playing, and drops a Face ID
    /// success that is still on its way.
    private func lockHidden() {
        lockGeneration += 1
        if playsHidden { player.close() }
        hiddenOpen = false
    }

    /// The player shows a hidden slideshow.
    private var playsHidden: Bool {
        guard player.isOpen, let id = player.showID else { return false }
        return library.show(id)?.hidden == true
    }

    private var playsHiddenWhileLocked: Bool { playsHidden && !hiddenOpen }

    private var showsHiddenContent: Bool { hiddenOpen || playsHidden }

    /// On iPhone and iPad the app switcher shows a snapshot of the inactive app, so the cover
    /// goes up as soon as the app isn't active. On the Mac, switching to another app keeps the
    /// window visible and must not cover it; only minimizing or hiding does.
    private var coversHiddenContent: Bool {
        guard showsHiddenContent else { return false }
        #if targetEnvironment(macCatalyst)
        return scenePhase == .background
        #else
        return scenePhase != .active
        #endif
    }

    private func openHelp() {
        showHelp = true
    }

    // MARK: Hidden slideshows

    /// Asks for Face ID, Touch ID or the passcode, one prompt at a time. Runs `then` only on
    /// success, and only if the app hasn't gone to the background meanwhile. Without a passcode
    /// it explains why nothing happens; cancelling stays silent.
    private func authenticate(_ reason: String, then: @escaping () -> Void) {
        guard !unlocking else { return }
        unlocking = true
        let generation = lockGeneration
        Task {
            let outcome = await Unlock.run(reason: reason)
            unlocking = false
            switch outcome {
            case .unlocked:
                guard generation == lockGeneration else { return }
                then()
            case .unavailable:
                askPasscode = true
            case .cancelled:
                break
            }
        }
    }

    /// The Hidden row on the start screen: Face ID every time, whether or not anything is hidden.
    private func openHidden() {
        authenticate(String(localized: "Show hidden slideshows")) {
            message = nil
            library.notice = nil
            hiddenOpen = true
        }
    }

    /// Hide in a slideshow's "…" menu: Face ID every time, then the slideshow moves to Hidden.
    private func hide(_ show: Show) {
        authenticate(String(localized: "Hide a slideshow", comment: "Reason shown in the Face ID / Touch ID prompt")) {
            withAnimation { library.setHidden(show.id, true) }
            message = .init(text: String(localized: "Slideshow hidden. Find it under Hidden."))
        }
    }

    // MARK: Picking

    private func pick(_ kind: PickKind) {
        guard waiting == nil else { return }
        if player.isOpen { player.close() }
        message = nil
        library.notice = nil
        switch kind {
        case .folder:
            importFolder = true
            importing = true
        case .files:
            importFolder = false
            importing = true
        case .album:
            Task {
                switch await PhotoAlbums.access(ask: true) {
                case .full:
                    albumAccessLimited = false
                    pickingAlbum = true
                case .limited:
                    albumAccessLimited = true
                    pickingAlbum = true
                case .denied:
                    message = .init(text: PhotoAlbums.noAccessText, isError: true)
                }
            }
        case .photos:
            pickingPhotos = true
        }
    }

    private func openAlbum(_ album: PhotoAlbum) {
        guard waiting == nil else { return }
        message = nil
        waiting = opening(album: true)
        scanTask = Task {
            let items = await PhotoAlbums.items(inAlbum: album.id) ?? []
            guard !Task.isCancelled else { return }
            waiting = nil
            if items.isEmpty {
                message = .init(text: String(localized: "That album has no photos."), isError: true)
            } else {
                begin(items, origin: .album(album.id), name: album.title)
            }
        }
    }

    /// The note on the start screen while a folder or album is read.
    private func opening(album: Bool) -> StartView.Waiting {
        if album {
            return .init(title: String(localized: "Opening your album…"),
                         text: String(localized: "Photos that are only in iCloud are downloaded while the slideshow plays."),
                         since: Date())
        }
        return .init(title: String(localized: "Opening your folder…"),
                     text: library.cloud.isOn
                        ? String(localized: "Your device reads every file in the folder before the slideshow can start. Big folders or photos that are only in iCloud Drive can take a moment.")
                        : String(localized: "Your device reads every file in the folder before the slideshow can start. Big folders or photos that are only in iCloud Drive can take a moment. Nothing is uploaded."),
                     since: Date())
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        // A pick that doesn't reach the app (on the Mac, for example when the sandbox refuses
        // access) says so instead of doing nothing.
        guard case .success(let urls) = result, !urls.isEmpty else {
            if case .failure(let error) = result, (error as? CocoaError)?.code == .userCancelled { return }
            message = .init(text: String(localized: "What you chose couldn’t be opened. Please try again.",
                                         comment: "Error on the start screen when the folder or files picked in Files don’t reach the app"),
                            isError: true)
            return
        }
        if importFolder {
            let folder = urls[0]
            let access = FolderAccess(folder)
            waiting = opening(album: false)
            scanTask = Task {
                let items = await Images.scan(folder: folder, access: access)
                guard !Task.isCancelled else { return }
                waiting = nil
                if items.isEmpty {
                    message = .init(text: String(localized: "That folder has no images. Choose a folder with JPG, PNG, HEIC or WebP files."), isError: true)
                } else {
                    begin(items, origin: .folder(folder), name: folder.lastPathComponent)
                }
            }
        } else {
            let items = Images.items(fromFiles: urls)
            if items.isEmpty {
                message = .init(text: String(localized: "None of the selected files are images."), isError: true)
            } else {
                begin(items, origin: .picked)
            }
        }
    }

    private func stopWaiting() {
        scanTask?.cancel()
        scanTask = nil
        waiting = nil
    }

    // MARK: Playing

    private func begin(_ items: [SourceItem], origin: Library.Origin, name: String? = nil) {
        message = nil
        let today = Date().formatted(.dateTime.day().month(.abbreviated))
        let label = name.flatMap { $0.isEmpty ? nil : $0 }
            ?? String(localized: "Photos, \(today)", comment: "Default name for a slideshow of picked images")
        let show = library.add(items, name: label, origin: origin)
        player.start(.items(items), label: show.name, showID: show.id, settings: show.settings)
    }

    private func openSaved(_ show: Show) {
        // A quick second tap or a double click opens it only once.
        guard !player.isOpen, waiting == nil, let s = library.show(show.id) else { return }
        guard s.playsFromCopy else {
            openSource(of: s)
            return
        }
        guard s.saved > 0 else {
            message = .init(text: String(localized: "None of this slideshow’s images are on this device yet."), isError: true)
            return
        }
        message = nil
        library.markPlayed(s.id)
        player.start(.stored(id: s.id, count: s.saved), label: s.name, showID: s.id, settings: s.settings)
    }

    /// Plays a slideshow straight from its folder or album, with what is in there now.
    private func openSource(of s: Show) {
        guard waiting == nil else { return }
        message = nil
        waiting = opening(album: s.album != nil)
        scanTask = Task {
            let result = await library.source(of: s.id, ask: true)
            guard !Task.isCancelled else { return }
            waiting = nil
            switch result {
            case .success(let items) where !items.isEmpty:
                library.opened(s.id, items)
                // The slideshow as it is now: its name or settings may have changed meanwhile.
                let now = library.show(s.id) ?? s
                player.start(.items(items), label: now.name, showID: now.id, settings: now.settings)
            case .success:
                message = .init(text: s.album != nil
                                ? String(localized: "That album has no photos.")
                                : String(localized: "That folder has no images. Choose a folder with JPG, PNG, HEIC or WebP files."), isError: true)
            case .failure(let error):
                message = .init(text: library.explain(error, for: s), isError: true)
            }
        }
    }
}
