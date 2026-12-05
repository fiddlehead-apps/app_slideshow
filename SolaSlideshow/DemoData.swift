#if DEBUG
import Foundation

/// Sample slideshows for App Store screenshots, made from the images in the app's
/// Documents/Demo/<folder> (copy them into the simulator's app container first). They are
/// added as folders, so they play from there without a copy, like most people's slideshows.
/// Only in debug builds, and only with the launch argument `-demoData YES` on an empty list.
/// `-demoFolder <path>` reads the images from <path>/<folder> instead (Mac screenshots).
enum DemoData {
    static func seedIfRequested(_ library: Library) {
        guard UserDefaults.standard.bool(forKey: "demoData"), library.list(hidden: false).isEmpty,
              let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let base = UserDefaults.standard.string(forKey: "demoFolder").map { URL(filePath: $0, directoryHint: .isDirectory) }
            ?? docs.appendingPathComponent("Demo", isDirectory: true)
        let de = Locale.current.language.languageCode?.identifier == "de"
        // Saved one after another, so the last one ends up on top.
        let sets = [("Abend", de ? "Abendlicht" : "Evening light"),
                    ("Sommer", de ? "Sommer am See" : "Summer by the lake"),
                    ("Landschaften", de ? "Landschaften" : "Landscapes")]
        Task {
            for (folder, name) in sets {
                let dir = base.appendingPathComponent(folder, isDirectory: true)
                let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
                guard !files.isEmpty else { continue }
                library.add(Images.items(fromFiles: files), name: name, origin: .folder(dir))
                // Apart in time, so they stay in this order in the list.
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }
}
#endif
