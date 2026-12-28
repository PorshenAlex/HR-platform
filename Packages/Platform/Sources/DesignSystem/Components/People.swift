import DesignSystemCore
import SwiftUI

public struct PulseAvatar {
    public let name: String
    public let photo: Image?
    public let identity: PulseIdentity
    public let initials: String

    public init(name: String, photo: Image? = nil, identity: PulseIdentity? = nil) {
        self.name = name
        self.photo = photo
        self.initials = String(name.split(whereSeparator: \.isWhitespace).prefix(2).compactMap(\.first)).uppercased()
        self.identity = identity ?? .stable(for: initials)
    }
}

public struct PulseAvatarView: View {
    public enum Shape { case circle, rounded }
    @Environment(\.pulseTheme) private var theme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.colorSchemeContrast) private var contrast
    private let avatar: PulseAvatar
    private let side: CGFloat?
    private let shape: Shape

    public init(_ avatar: PulseAvatar, side: CGFloat? = nil, shape: Shape = .circle) {
        self.avatar = avatar
        self.side = side
        self.shape = shape
    }

    public var body: some View {
        let size = side ?? theme.metrics.avatarSide
        let outline = RoundedRectangle(cornerRadius: size * (shape == .circle ? 0.5 : theme.metrics.avatarCornerRatio),
                                       style: shape == .circle ? .circular : .continuous)
        Group {
            if let photo = avatar.photo {
                photo.resizable().scaledToFill()
            } else {
                avatar.identity.gradient
                    .overlay {
                        if contrast == .increased { theme.colors[.surface(.accent)] }
                    }
                    .overlay {
                        Text(avatar.initials)
                            .font(theme.typography.initials(side: size, weight: weight))
                            .foregroundStyle(theme.colors[.text(.onAccent)])
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(outline)
        .overlay(outline.strokeBorder(theme.colors[.text(.onAccent)].opacity(0.28), lineWidth: theme.metrics.avatarOutline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(avatar.name))
        .accessibilityAddTraits(.isImage)
    }
}

public struct PulseAvatarStack: View {
    @Environment(\.pulseTheme) private var theme
    private let avatars: [PulseAvatar]

    public init(_ avatars: [PulseAvatar]) { self.avatars = avatars }

    public var body: some View {
        let metrics = theme.metrics
        let side = metrics.avatarStackSide
        HStack(spacing: -metrics.avatarOverlap) {
            ForEach(avatars.indices, id: \.self) { index in
                PulseAvatarView(avatars[index], side: side)
                    .mask {
                        Circle().overlay(alignment: .leading) {
                            if index > 0 {
                                Circle().inset(by: -metrics.avatarCut)
                                    .offset(x: metrics.avatarOverlap - side)
                                    .blendMode(.destinationOut)
                            }
                        }.compositingGroup()
                    }
                    .zIndex(-Double(index))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(avatars.map(\.name).joined(separator: ", ")))
        .accessibilityHidden(avatars.isEmpty)
    }
}

public struct PulsePersonView: View {
    public enum Access {
        case available
        case denied(String)
        case preparing(String)

        var note: (icon: PulseIcon, text: String)? {
            switch self {
            case .available: nil
            case .denied(let text): (.locked, text)
            case .preparing(let text): (.pending, text)
            }
        }
    }

    public enum Configuration {
        case row(PulseAvatar, detail: String, access: Access = .available)
        case tile(PulseAvatar, detail: String, access: Access = .available)
    }

    @Environment(\.pulseTheme) private var theme
    @Environment(\.dynamicTypeSize) private var type
    private let configuration: Configuration

    public init(_ configuration: Configuration) { self.configuration = configuration }

    public var body: some View {
        switch configuration {
        case let .row(avatar, detail, access): person(avatar, detail, access, tile: false)
        case let .tile(avatar, detail, access): person(avatar, detail, access, tile: true)
        }
    }

    private func person(_ avatar: PulseAvatar, _ detail: String, _ access: Access, tile: Bool) -> some View {
        let metrics = theme.metrics
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: metrics.space.related))
            : AnyLayout(HStackLayout(spacing: metrics.space.row))
        return layout {
            PulseAvatarView(avatar, side: tile ? metrics.tileAvatarSide : metrics.avatarSide)
            VStack(alignment: .leading, spacing: metrics.space.hair) {
                Text(avatar.name).pulseFont(tile ? .headline : .bodyMedium)
                Text(detail).pulseFont(tile ? .subheadline : .footnote)
                    .foregroundStyle(theme.colors[.text(.secondary)])
                if let note = access.note {
                    Label(note.text, systemImage: theme.icons[note.icon])
                        .pulseFont(.caption)
                        .foregroundStyle(theme.colors[.text(.secondary)])
                }
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: metrics.target, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(avatar.name))
        .accessibilityValue(Text([detail, access.note?.text].compactMap { $0 }.joined(separator: ", ")))
    }
}
