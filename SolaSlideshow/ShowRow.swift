import SwiftUI

/// One saved slideshow in a list: thumbnail, name, status, and a "…" menu with rename,
/// hide or unhide, and delete.
struct ShowRow: View {
    let show: Show
    let library: Library
    /// Rows in the hidden list offer "Unhide" instead of "Hide".
    var inHidden = false
    var onOpen: (Show) -> Void
    /// Hides the slideshow after Face ID. Only used on visible rows.
    var onHide: ((Show) -> Void)?

    @State private var renaming = false
    @State private var newName = ""
    @State private var askDeleteCopy = false
    @State private var askDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 2) {
                mainArea
                Menu {
                    menuItems
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(minWidth: 44, minHeight: 44)
                        .foregroundStyle(Color.muted)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("More actions for \(show.name)"))
            }
            .frame(minHeight: 76)
            if show.copy, show.bytes > 0 { copyLine }
        }
        .confirmationDialog(show.hasReference ? Text("Delete the copy of “\(show.name)”?") : Text("Delete “\(show.name)”?"),
                            isPresented: $askDeleteCopy, titleVisibility: .visible) {
            Button(role: .destructive) {
                Task { await library.deleteCopy(show.id) }
            } label: {
                show.hasReference ? Text("Delete copy") : Text("Delete slideshow")
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(library.deletingCopyMeans(show))
        }
        .confirmationDialog(Text("Delete “\(show.name)”?"), isPresented: $askDelete, titleVisibility: .visible) {
            Button("Delete slideshow", role: .destructive) {
                Task { await library.delete(show.id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(library.deletingMeans(show))
        }
        .alert("Rename slideshow", isPresented: $renaming) {
            TextField("Slideshow name", text: $newName)
                .submitLabel(.done)
            Button("Cancel", role: .cancel) {}
            Button("Save") { library.rename(show.id, to: newName) }
        }
        .contextMenu { menuItems }
    }

    /// The actions of the "…" menu, also offered on a long press.
    @ViewBuilder private var menuItems: some View {
        Button { newName = show.name; renaming = true } label: { Label("Rename", systemImage: "pencil") }
        if show.copy, show.done, show.hasReference {
            Button {
                Task {
                    if let error = await library.updateCopy(show.id) { library.report(library.explain(error, for: show), for: show) }
                }
            } label: {
                Label("Update copy", systemImage: "arrow.clockwise")
            }
        }
        if inHidden {
            Button {
                withAnimation { library.setHidden(show.id, false) }
            } label: {
                Label("Unhide", systemImage: "eye")
            }
        } else if let onHide {
            Button { onHide(show) } label: { Label("Hide", systemImage: "eye.slash") }
        }
        Button(role: .destructive) { askDelete = true } label: { Label("Delete", systemImage: "trash") }
    }

    @ViewBuilder private var mainArea: some View {
        let content = HStack(spacing: 14) {
            Group {
                if let t = library.thumb(for: show) {
                    Image(uiImage: t).resizable().scaledToFill()
                } else {
                    Color.line
                }
            }
            .frame(width: 56, height: 56)
            .clipShape(.rect(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 3) {
                Text(show.name)
                    .font(.system(size: 17, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundStyle(Color.ink)
                let sub = subtitle
                Text(sub.text)
                    .font(.system(size: 14))
                    .foregroundStyle(sub.live ? Color.accent : Color.muted)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .padding(.trailing, 6)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onOpen(show) }

        content.onTapGesture { onOpen(show) }
    }

    /// How much room the saved copy takes, and the way to get rid of it.
    private var copyLine: some View {
        HStack(spacing: 12) {
            Text("Copy on this device: \(Format.bytes(show.bytes))", comment: "The placeholder is a size like “86 MB”")
                .font(.system(size: 14))
                .foregroundStyle(Color.muted)
            Button { askDeleteCopy = true } label: {
                Text("Delete copy")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.accent)
                    .frame(minHeight: 36)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete the copy of \(show.name)")
        }
        // In line with the name, next to the picture.
        .padding(.leading, 70)
        .padding(.bottom, 6)
    }

    private var subtitle: (text: String, live: Bool) {
        if let s = library.saving, s.id == show.id { return (String(localized: "Saving \(s.saved) of \(s.total)"), true) }
        if library.queued.contains(show.id) { return (String(localized: "Waiting to be saved"), true) }
        if library.isDownloading(show) { return (String(localized: "Loading from iCloud: \(show.saved) of \(show.count)"), true) }
        // Single photos or files whose copying was cut short: the rest can't be fetched anymore.
        if show.copy, !show.done, !show.hasReference {
            return (String(localized: "Only \(show.saved) of \(show.count) images were saved."), false)
        }
        let images = show.playsFromCopy ? show.saved : show.count
        var bits = [String(localized: "\(images) images"), ShowSettings.intervalLabel(show.settings.interval)]
        if show.settings.shuffle { bits.append(String(localized: "shuffled", comment: "Slideshow plays in random order")) }
        switch show.settings.orientation {
        case .all: break
        case .portrait: bits.append(String(localized: "portrait only", comment: "Part of a slideshow summary: shows only portrait images"))
        case .landscape: bits.append(String(localized: "landscape only", comment: "Part of a slideshow summary: shows only landscape images"))
        }
        let separator = String(localized: "summary.separator", defaultValue: ", ",
                               comment: "Separates the parts of a slideshow summary like “8 images, 5 s, shuffled”")
        return (bits.joined(separator: separator), false)
    }
}
