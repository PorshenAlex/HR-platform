import SwiftUI

/// Семантические имена общих символов навигации, профиля, аналитики и действий.
public enum PulseIcon: String, CaseIterable, Sendable {
    case home = "house"
    case analytics = "chart.bar"
    case people = "person.2"
    case menu = "sidebar.left"
    case back = "chevron.backward"
    case next = "chevron.forward"
    case search = "magnifyingglass"
    case close = "xmark"
    case add = "plus"
    case remove = "minus"
    case pin = "pin.fill"
    case unpin = "pin.slash"
    case hide = "eye.slash"
    case show = "eye"
    case locked = "lock.fill"
    case pending = "hourglass"
    case info = "info.circle.fill"
    case success = "checkmark.circle.fill"
    case warning = "exclamationmark.triangle.fill"
    case increase = "arrow.up.right"
    case decrease = "arrow.down.right"
    case profile = "person.fill"
    case location = "house.fill"
    case family = "person.3.fill"
    case team = "person.2.fill"
    case education = "graduationcap.fill"
    case experience = "briefcase.fill"
    case feedback = "bubble.left.and.bubble.right.fill"
    case competencies = "circle.hexagongrid.fill"
    case recognition = "rosette"
    case results = "target"
    case time = "clock.fill"
    case income = "rublesign.circle.fill"
    case activity = "chart.bar.fill"
    case engagement = "heart.fill"
    case demographics = "figure.stand"
    case issues = "hand.raised.fill"
    case assistant = "sparkles"
    case calendar = "calendar"
    case quote = "quote.bubble.fill"
    case broadcast = "antenna.radiowaves.left.and.right"
    case microphone = "mic.fill"
    case send = "arrow.up"
    case journal = "list.bullet.rectangle"
    case debug = "ladybug.fill"
    case demo = "play.circle.fill"
    case account = "person.badge.key.fill"
}

public struct PulseIcons: Sendable {
    private var names: [PulseIcon: String] = [:]

    public subscript(_ icon: PulseIcon) -> String {
        get { names[icon] ?? icon.rawValue }
        set { names[icon] = newValue }
    }
}

/// Палитра аватаров не зависит от акцента приложения.
public enum PulseIdentity: CaseIterable, Sendable {
    case red, orange, violet, green, cyan, blue, pink

    public static func stable(for key: String) -> Self {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in key.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100000001b3 }
        return allCases[Int(hash % UInt64(allCases.count))]
    }

    public var gradient: LinearGradient {
        let pair: (UInt32, UInt32) = switch self {
        case .red: (0xFF885E, 0xFF516A)
        case .orange: (0xFFCD6A, 0xFFA85C)
        case .violet: (0x82B1FF, 0x665FFF)
        case .green: (0xA0DE7E, 0x54CB68)
        case .cyan: (0x00FCFD, 0x4ACCCD)
        case .blue: (0x72D5FD, 0x2A9EF1)
        case .pink: (0xE0A2F3, 0xD669ED)
        }
        return LinearGradient(colors: [Color(uiColor: .rgb(pair.0)), Color(uiColor: .rgb(pair.1))],
                              startPoint: .top, endPoint: .bottom)
    }
}
