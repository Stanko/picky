import SwiftUI

struct AboutView: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            Text("Picky")
                .font(.title2.weight(.semibold))
            Text("Version \(version)")
                .foregroundStyle(.secondary)
            VStack(spacing: 2) {
                Text("Made by Stanko")
                Link("https://muffinman.io", destination: URL(string: "https://muffinman.io")!)
                Link("https://github.com/Stanko/picky", destination: URL(string: "https://github.com/Stanko/picky")!)
            }
            .padding(.top, 8)
        }
        .padding(32)
        .frame(width: SettingsRootView.width)
        .fixedSize()
    }
}
