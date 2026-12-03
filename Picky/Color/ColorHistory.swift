import AppKit

/// The last picked colors, newest first, kept between launches.
/// Each color keeps its source color space, so it can be re-formatted exactly
/// in any format and profile later.
@MainActor
final class ColorHistory: ObservableObject {
    static let limit = 20

    @Published private(set) var colors: [PickedColor] = []

    private let defaults: UserDefaults
    private let key = "history"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    /// Adds a color to the front. Picking a color that is already in the
    /// history moves it to the front instead of duplicating it.
    func add(_ color: PickedColor) {
        colors.removeAll { $0 == color }
        colors.insert(color, at: 0)
        if colors.count > Self.limit {
            colors.removeLast(colors.count - Self.limit)
        }
        save()
    }

    func clear() {
        colors.removeAll()
        save()
    }

    // MARK: - Persistence

    /// Color spaces are stored once (as ICC data) and referenced by index.
    private struct Stored: Codable {
        struct Entry: Codable {
            var red: Double
            var green: Double
            var blue: Double
            var space: Int
        }

        var spaces: [Data]
        var entries: [Entry]
    }

    private func save() {
        var spaces: [Data] = []
        let entries = colors.compactMap { color -> Stored.Entry? in
            guard let icc = color.colorSpace.copyICCData() as Data? else { return nil }
            let index =
                spaces.firstIndex(of: icc)
                ?? {
                    spaces.append(icc)
                    return spaces.count - 1
                }()
            return .init(red: color.red, green: color.green, blue: color.blue, space: index)
        }
        if let data = try? JSONEncoder().encode(Stored(spaces: spaces, entries: entries)) {
            defaults.set(data, forKey: key)
        }
    }

    private func load() {
        guard let data = defaults.data(forKey: key),
            let stored = try? JSONDecoder().decode(Stored.self, from: data)
        else { return }
        let spaces = stored.spaces.map { CGColorSpace(iccData: $0 as CFData) }
        colors = stored.entries.prefix(Self.limit).compactMap { entry in
            guard spaces.indices.contains(entry.space), let space = spaces[entry.space] else { return nil }
            return PickedColor(red: entry.red, green: entry.green, blue: entry.blue, colorSpace: space)
        }
    }
}
