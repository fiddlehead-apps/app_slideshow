import SwiftUI

struct HelpView: View {
    let library: Library

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    section("What it does",
                            "Sola Slideshow plays every image in a folder or a Photos album – or photos you pick – full screen.")
                    section("Start a slideshow",
                            "Tap **Choose folder** and pick a folder in Files, for example in iCloud Drive or On My iPhone. Every image in it and in its subfolders plays in name order. **Choose album** plays every photo of an album in Photos, in the album’s order. With **Pick photos or files** you choose single images from Photos or Files instead.")
                    section("While it plays",
                            "Tap the right edge or swipe left for the next image, tap the left edge or swipe right for the previous one. A tap in the middle shows or hides the controls. The screen stays on as long as the slideshow runs.")
                    section("Settings",
                            "The slider button at the bottom left opens the settings: time per image, image format (all images, or only portrait or only landscape ones), shuffle, fill screen (crops the edges instead of showing the whole image), fading between images, and whether the progress bar runs along the bottom edge. Each slideshow remembers its own settings.")
                    section("Your slideshows",
                            "Every slideshow you start appears on the start screen and plays again with one tap. A folder or an album plays straight from Files or Photos, so it always shows what is in there now. Choosing the same folder or album again opens its slideshow instead of adding a second one, unless that slideshow is hidden. Tap **…** next to a slideshow to rename, hide or delete it.")
                    section("Copies",
                            "Turn on **Keep a copy on this device** in a slideshow’s settings and the app saves its images at screen size. The slideshow then plays without the folder or album, also offline, and shows the images as they were when the copy was made. Photos and files you pick one by one are always saved this way, because they can’t be opened again later. The list shows how much space each copy takes; **Delete copy** frees it, and **Update copy** in the settings makes it again from what is in the folder or album now.")
                    section("Hidden slideshows",
                            "To keep a slideshow out of your list, tap **…** and choose **Hide**. Hidden slideshows are under **Hidden** at the bottom of the start screen. Hiding and opening them asks for Face ID, Touch ID or your passcode every time, and leaving the app closes them. Someone who knows your passcode can open them too.")
                    section("Private",
                            "Images stay on this device unless you turn on iCloud sync. Nothing goes to a server of ours, there is no account and nothing is tracked.")

                    VStack(alignment: .leading, spacing: 10) {
                        section("iCloud",
                                "Off unless you turn it on. Then the slideshows that have a copy, and the settings for new slideshows, sync through your private iCloud database to your devices with the same Apple Account. A slideshow without a copy stays on the device that has its folder or album. The copies count toward your iCloud storage.")
                        CloudSyncToggle(sync: library.cloud)
                            .font(.system(size: 16))
                            .tint(Color.switchOn)
                    }

                    Text("Version \(Self.version)")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.muted)
                        .padding(.top, 8)
                }
                .frame(maxWidth: 560, alignment: .leading)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
            }
            .background(Color.bg)
            .navigationTitle("How it works")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func section(_ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Color.ink)
            Text(text)
                .font(.system(size: 16))
                .lineSpacing(3)
                .foregroundStyle(Color.ink.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }
}
