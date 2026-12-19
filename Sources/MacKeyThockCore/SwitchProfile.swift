import Foundation

/// Live 3-band EQ tone shaping preset applied on the master audio output.
public enum TonePreset: String, CaseIterable, Identifiable, Sendable {
    case natural
    case thocky
    case crisp

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .natural:
            return "Natural"
        case .thocky:
            return "Thocky"
        case .crisp:
            return "Crisp"
        }
    }
}

/// Metadata describing a discovered studio or custom sound pack.
public struct SoundPackMetadata: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let author: String
    public let isCustom: Bool
    public let directoryURL: URL

    public init(
        id: String,
        name: String,
        subtitle: String,
        author: String,
        isCustom: Bool,
        directoryURL: URL
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.author = author
        self.isCustom = isCustom
        self.directoryURL = directoryURL
    }
}

/// Ordered catalog of built-in studio-recorded Mechvibes sound packs.
public enum BuiltInSoundPackCatalog {
    public struct Entry: Equatable, Sendable {
        public let id: String
        public let defaultName: String
        public let subtitle: String

        public init(id: String, defaultName: String, subtitle: String) {
            self.id = id
            self.defaultName = defaultName
            self.subtitle = subtitle
        }
    }

    public static let defaultPackID = "eg-oreo"

    public static let entries: [Entry] = [
        Entry(
            id: "eg-oreo",
            defaultName: "EG Oreo",
            subtitle: "Creamy, deep, and warm"
        ),
        Entry(
            id: "topre-purple-hybrid-pbt",
            defaultName: "Topre Purple Hybrid PBT",
            subtitle: "Deep Topre thock with PBT keycaps"
        ),
        Entry(
            id: "eg-crystal-purple",
            defaultName: "EG Crystal Purple",
            subtitle: "Balanced tactile with crisp housing"
        ),
        Entry(
            id: "cherrymx-black-pbt",
            defaultName: "Cherry MX Black PBT",
            subtitle: "Heavy linear with dark PBT resonance"
        ),
        Entry(
            id: "cherrymx-blue-pbt",
            defaultName: "Cherry MX Blue PBT",
            subtitle: "Classic crisp clicky mechanical switch"
        )
    ]
}

/// Fallback procedural switch acoustic profile (used only if no pack can be loaded).
public enum SwitchProfile: String, CaseIterable, Identifiable, Sendable {
    case thockyCream
    case tactilePurple
    case clickyBlue

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .thockyCream:
            return "Thocky Cream"
        case .tactilePurple:
            return "Tactile Purple"
        case .clickyBlue:
            return "Clicky Blue"
        }
    }

    public var subtitle: String {
        switch self {
        case .thockyCream:
            return "Deep, resonant, and smooth"
        case .tactilePurple:
            return "Balanced with clear tactile bump"
        case .clickyBlue:
            return "Bright and crisp mechanical click"
        }
    }
}

/// Functional key categories that produce distinct mechanical resonances.
public enum KeySoundClass: CaseIterable, Sendable {
    case alpha
    case space
    case returnKey
    case backspace
    case modifier
}

/// Key travel direction.
public enum StrokePhase: CaseIterable, Sendable {
    case down
    case up
}
