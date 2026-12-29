#if DEBUG
import DesignSystemAPI
import DesignSystemImpl
import SwiftUI

/// Данные для проверки компонентов взяты из CorporateProfile. В Release их нет.
struct DesignCatalog: View {
    @Environment(\.pulseTheme) private var theme
    @State private var section = Section.analytics

    private enum Section: String, CaseIterable {
        case analytics = "Аналитика", people = "Сотрудники", tokens = "Токены"
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: theme.metrics.space.section) {
                    PulseSectionPicker("Раздел", options: Section.allCases, selection: $section, title: \.rawValue)
                        .frame(maxWidth: .infinity)
                    switch section {
                    case .analytics: analytics
                    case .people: people
                    case .tokens: tokens
                    }
                }
                .padding(.horizontal, theme.metrics.pageInset(width: proxy.size.width))
                .padding(.bottom, theme.metrics.space.generous)
            }
            .background(theme.colors[.surface(.canvas)])
        }
        .navigationTitle("Дизайн-система")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var analytics: some View {
        PulseCardGrid {
            PulseMetricView(.metric(
                .init("Вовлечённость", icon: .engagement, tint: .pink),
                value: "77,9%", caption: "Индекс по Банку",
                chart: .rings([.init("Индекс", value: 0.7788, text: "77,9%"),
                               .init("Участие в опросе", value: 0.8889, text: "88,9%")])
            ))
            PulseMetricView(.metric(
                .init("Молодёжь", icon: .education, tint: .orange),
                value: "33%", caption: "Моложе 35 лет",
                delta: .delta("−7,1 п. п.", direction: .down, assessment: .neutral, description: "Ниже доли по Банку"),
                chart: .share(.init("Юго-Западный банк", value: 0.33, text: "33%",
                                    reference: .init("Банк", value: 0.401, text: "40,1%")))
            ))
            PulseCardView(.init("Стаж", subtitle: "Распределение по годам", icon: .time, tint: .blue)) {
                PulseChartView(.columns([
                    .init("до 1", value: 0.14, text: "14%"), .init("1–3", value: 0.22, text: "22%"),
                    .init("3–5", value: 0.15, text: "15%"), .init("5–10", value: 0.21, text: "21%"),
                    .init("10+", value: 0.28, text: "28%")
                ]))
            }
            PulseCardView(.init("Время на встречи", subtitle: "Ближайшая команда", icon: .calendar, tint: .blue)) {
                PulseChartView(.bars([
                    .init("Стратегия и планирование", value: 0.27, text: "27%",
                          reference: .init("Банк", value: 0.0569, text: "5,7%")),
                    .init("Операционное управление", value: 0.18, text: "18%",
                          reference: .init("Банк", value: 0.3241, text: "32,4%")),
                    .init("Команда и 1:1", value: 0.17, text: "17%",
                          reference: .init("Банк", value: 0.1668, text: "16,7%"))
                ]))
            }
            PulseCardView(.init("Голос сотрудников", icon: .quote, tint: .teal)) {
                PulseChartView(.stack([
                    .init("Позитив", value: 0.3885, text: "38,9%", series: .positive),
                    .init("Нейтрально", value: 0.2966, text: "29,7%", series: .neutral),
                    .init("Негатив", value: 0.3149, text: "31,5%", series: .negative)
                ]))
            }
            PulseCardView(.init("ИИ-навыки", icon: .assistant, tint: .brand)) {
                PulseChartView(.donut([
                    .init("Базовый", value: 0.2478, text: "24,8%", series: .low),
                    .init("Уверенный", value: 0.1549, text: "15,5%", series: .medium),
                    .init("Продвинутый", value: 0.0674, text: "6,7%", series: .high),
                    .init("Не оценено", value: 0.5299, text: "53%", series: .neutral)
                ]))
            }
            PulseCardView(.init("Вовлечённость по кварталам", subtitle: "2026 год", icon: .activity, tint: .red)) {
                PulseChartView(.trend([
                    .init("I квартал", value: 0.772, text: "77,2%"),
                    .init("II квартал", value: 0.775, text: "77,5%"),
                    .init("III квартал", value: 0.7788, text: "77,9%"),
                    .init("IV квартал", value: 0.7812, text: "78,1%")
                ]))
            }
            PulseEventView(.init(when: "Сегодня, 16:00", value: "814", caption: "обращений",
                                 title: "Прямая линия", detail: "Ответы готовы на 60%.", tint: .purple))
        }
    }

    private var people: some View {
        let team = [PulseAvatar(name: "Орлова Елена Викторовна"),
                    PulseAvatar(name: "Сосновская Мария Олеговна"),
                    PulseAvatar(name: "Соколова Марина Игоревна")]
        return PulseCardGrid {
            PulseCardView(.init("Сотрудники", icon: .team, tint: .indigo)) {
                PulsePersonView(.tile(team[0], detail: "Старший вице-президент · Люди и культура"))
                PulsePersonView(.row(team[1], detail: "Ведущий аналитик", access: .denied("Нет доступа")))
                PulsePersonView(.row(team[2], detail: "Руководитель смены", access: .preparing("Готовится")))
            }
            PulseCardView(.init("Ближайшая команда", icon: .family, tint: .pink)) {
                PulseAvatarStack(team)
                PulseFactView(.tile(label: "Численность", value: "26 человек", icon: .team))
                PulseFactView(.line(label: "Медианный стаж", value: "15,7 года"))
                PulseTagView(.tag("Заполнено для примера", icon: .info))
            }
            PulseCardView(.init("Обратная связь 360", subtitle: "Оценки из 10", icon: .feedback, tint: .blue)) {
                PulseChartView(.radar([
                    .init("Команда", value: 7.6, text: "7,6"), .init("Коллеги", value: 6, text: "6"),
                    .init("Руководители", value: 6, text: "6"), .init("Самооценка", value: 5.5, text: "5,5")
                ], maximum: 10))
            }
            PulseMetricView(.unavailable(.init("Доход", icon: .income, tint: .income), reason: "Нет доступа"))
        }
    }

    private var tokens: some View {
        VStack(spacing: theme.metrics.space.group) {
            PulseCardView(.init("Текст")) {
                ForEach(PulseTextStyle.allCases, id: \.self) { style in
                    VStack(alignment: .leading, spacing: theme.metrics.space.hair) {
                        Text("\(String(describing: style)) · \(Int(theme.typography[style].size)) pt")
                            .pulseFont(.caption)
                            .foregroundStyle(theme.colors[.text(.secondary)])
                        Text(sample(style)).pulseFont(style)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            PulseCardView(.init("Размеры карточек", subtitle: "Радиус, отступ внутри и расстояние между карточками")) {
                dimensions("Профиль", theme.metrics.profile)
                dimensions("Виджет", theme.metrics.widget)
                dimensions("Подробности", theme.metrics.detail)
                dimensions("Табло", theme.metrics.board)
            }
            PulseCardView(.init("Цвета")) {
                ForEach(PulseColor.Text.allCases, id: \.self) { role in
                    swatch(.text(role), name: "text.\(role)")
                }
                ForEach(PulseColor.Surface.allCases, id: \.self) { role in
                    swatch(.surface(role), name: "surface.\(role)")
                }
                ForEach(PulseColor.Series.allCases, id: \.self) { role in
                    swatch(.chart(role), name: "chart.\(role)")
                }
                ForEach(PulseColor.Tint.allCases, id: \.self) { role in
                    swatch(.tint(role), name: "tint.\(role)")
                }
            }
            PulseCardView(.init("Иконки")) {
                ForEach(PulseIcon.allCases, id: \.self) { icon in
                    Label(String(describing: icon), systemImage: theme.icons[icon]).pulseFont(.body)
                }
            }
        }
    }

    private func sample(_ style: PulseTextStyle) -> String {
        switch style {
        case .screen: "Главная"
        case .section: "Сегодня"
        case .metric, .largeMetric, .detailMetric: "92%"
        case .code: "person.2"
        default: "Вовлечённость"
        }
    }

    private func dimensions(_ name: String, _ card: PulseMetrics.Card) -> some View {
        PulseFactView(.line(label: name, value: "\(Int(card.radius)) · \(Int(card.padding)) · \(Int(card.spacing)) pt"))
    }

    private func swatch(_ role: PulseColor, name: String) -> some View {
        HStack(spacing: theme.metrics.space.row) {
            Circle().fill(theme.colors[role])
                .overlay(Circle().stroke(theme.colors[.surface(.track)]))
                .frame(width: theme.metrics.space.generous, height: theme.metrics.space.generous)
                .accessibilityHidden(true)
            Text(name).pulseFont(.code)
        }
    }
}
#endif
