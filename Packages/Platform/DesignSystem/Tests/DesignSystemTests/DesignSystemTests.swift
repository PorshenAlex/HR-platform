import DesignSystemAPI
import SwiftUI
import Testing
import UIKit

@MainActor
struct DesignSystemTests {
    @Test func paletteFollowsTraitsAndDistinguishesFillFromText() {
        let colors = PulseTheme().colors
        let light = UITraitCollection(userInterfaceStyle: .light)
        let dark = UITraitCollection(userInterfaceStyle: .dark)
        let high = light.modifyingTraits { $0.accessibilityContrast = .high }
        let canvas = colors.uiColor(.surface(.canvas))
        let fill = colors.uiColor(.surface(.accent))
        let secondary = colors.uiColor(.text(.secondary))
        #expect(canvas.resolvedColor(with: light) != canvas.resolvedColor(with: dark))
        #expect(fill.resolvedColor(with: light) == fill.resolvedColor(with: dark))
        #expect(secondary.resolvedColor(with: light) != secondary.resolvedColor(with: high))
        for traits in [light, dark, high] {
            let paper = brightness(colors.uiColor(.surface(.card)).resolvedColor(with: traits))
            for role in [PulseColor.Text.accent, .positive, .warning, .negative] {
                let ink = brightness(colors.uiColor(.text(role)).resolvedColor(with: traits))
                #expect((max(paper, ink) + 0.05) / (min(paper, ink) + 0.05) >= 4.5)
            }
        }
    }

    private func brightness(_ color: UIColor) -> CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: nil)
        func linear(_ c: CGFloat) -> CGFloat { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    @Test func themeOverridesAreLocalAndDerivedRolesFollowTheAccent() {
        let base = PulseTheme()
        var custom = base
        custom.colors.set(.orange, for: .tint(.brand))
        custom.icons[.people] = "person.3"
        custom.metrics.widget.padding = 30
        custom.typography[.headline] = .init(20, relativeTo: .headline)
        #expect(custom.colors.uiColor(.chart(.main)) == UIColor.orange)
        #expect(base.colors.uiColor(.chart(.main)) != UIColor.orange)
        #expect(base.icons[.people] == "person.2")
        #expect(base.metrics.widget.padding == 20)
        #expect(base.typography[.headline].size == 17)
    }

    @Test func typographyScalesAndBecomesHeavier() {
        let regular = UITraitCollection {
            $0.preferredContentSizeCategory = .large
            $0.legibilityWeight = .regular
        }
        let large = regular.modifyingTraits { $0.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge }
        let bold = regular.modifyingTraits { $0.legibilityWeight = .bold }
        for style in PulseTextStyle.allCases {
            let token = PulseTheme().typography[style]
            let normal = token.uiFont(for: regular)
            #expect(token.uiFont(for: large).pointSize > normal.pointSize)
            #expect(token.uiFont(for: bold).fontDescriptor != normal.fontDescriptor)
        }
    }

    @Test func gridReflowsForAvailableWidthAndDynamicType() {
        let layout = PulseTheme().metrics
        #expect(layout.columns(width: 390, type: .large) == 1)
        #expect(layout.columns(width: 820, type: .large) == 3)
        #expect(layout.columns(width: 820, type: .xxLarge) == 2)
        #expect(layout.columns(width: 1194, type: .accessibility1) == 2)
        #expect(layout.columns(width: 1194, type: .accessibility5) == 1)
    }

    @Test func symbolsAndIdentity() {
        for icon in PulseIcon.allCases {
            #expect(UIImage(systemName: PulseTheme().icons[icon]) != nil)
        }
        let person = PulseAvatar(name: "  Орлова   Елена Викторовна")
        #expect(person.initials == "ОЕ")
        #expect(person.identity == PulseIdentity.stable(for: "ОЕ"))
    }

    @Test func chartDataAndSpokenValues() {
        let row = PulseDatum("Команда", value: 0.3, text: "30%", reference: .init("Банк", value: 0.4, text: "40%"))
        #expect(row.spokenValue == "30%, Банк 40%")
        #expect(PulseChart.rings([row]).isValid)
        #expect(PulseChart.bars([row, row]).rows.count == 2)
        #expect(!PulseChart.bars([row], maximum: 0.35).isValid)
        #expect(!PulseChart.radar([row, row], maximum: 1).isValid)
        #expect(!PulseChart.columns([]).isValid)
        #expect(!PulseChart.donut([.init("Нет", value: 0, text: "0")]).isValid)
        #expect(PulseChart.bars([.init("Нет", value: 0, text: "0")]).isValid)
        for value in [Double.nan, .infinity, -.infinity, -1, 1.2] {
            #expect(!PulseChart.share(.init("Доля", value: value, text: "—")).isValid)
        }
        #expect(!PulseChart.trend([.init("Первый", value: .nan, text: "—")]).isValid)
        #expect(PulseChart.trend([.init("Первый", value: -5, text: "−5")]).isValid)
    }
}
