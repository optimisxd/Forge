import SwiftUI
import UIKit

enum Theme {
    static let accent = Color(red: 1.0, green: 0.42, blue: 0.16)
    static let accent2 = Color(red: 1.0, green: 0.72, blue: 0.2)
    static let bg = Color(red: 0.035, green: 0.035, blue: 0.045)
    static let card = Color(red: 0.09, green: 0.09, blue: 0.105)
    static let card2 = Color(red: 0.15, green: 0.15, blue: 0.17)
    static let stroke = Color.white.opacity(0.06)
    static let good = Color(red: 0.3, green: 0.85, blue: 0.5)
    static let bad = Color(red: 1.0, green: 0.38, blue: 0.38)
    static let gradient = LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing)

    /// Couleurs des routines (index stocké dans WorkoutTemplate.colorIndex)
    static let routineColors: [Color] = [
        Color(red: 1.0, green: 0.42, blue: 0.16),   // orange
        Color(red: 0.25, green: 0.6, blue: 1.0),    // bleu
        Color(red: 0.62, green: 0.4, blue: 1.0),    // violet
        Color(red: 0.2, green: 0.82, blue: 0.62),   // vert d'eau
        Color(red: 1.0, green: 0.36, blue: 0.5),    // rose
        Color(red: 1.0, green: 0.78, blue: 0.2),    // jaune
    ]

    static func routine(_ i: Int) -> Color { routineColors[((i % routineColors.count) + routineColors.count) % routineColors.count] }

    static func muscle(_ m: MuscleGroup) -> Color {
        switch m {
        case .chest: return Color(red: 1.0, green: 0.42, blue: 0.16)
        case .shoulders: return Color(red: 1.0, green: 0.6, blue: 0.2)
        case .triceps: return Color(red: 1.0, green: 0.36, blue: 0.5)
        case .back: return Color(red: 0.25, green: 0.6, blue: 1.0)
        case .biceps: return Color(red: 0.4, green: 0.75, blue: 1.0)
        case .forearms: return Color(red: 0.45, green: 0.55, blue: 0.95)
        case .quads, .hamstrings: return Color(red: 0.62, green: 0.4, blue: 1.0)
        case .glutes, .calves: return Color(red: 0.75, green: 0.5, blue: 1.0)
        case .abs: return Color(red: 0.2, green: 0.82, blue: 0.62)
        case .cardio: return Color(red: 1.0, green: 0.3, blue: 0.35)
        case .fullBody: return Color(red: 1.0, green: 0.78, blue: 0.2)
        }
    }
}

// MARK: - Exercise icons

enum ExerciseSymbol {
    /// Symbole SF selon le mouvement (mots-clés du nom), sinon selon le muscle
    static func symbol(name: String, muscle: MuscleGroup) -> String {
        let n = name.lowercased()
        let rules: [(String, String)] = [
            ("basket", "figure.basketball"),
            ("boxe", "figure.boxing"),
            ("course", "figure.run"),
            ("vélo", "figure.outdoor.cycle"),
            ("rameur", "figure.rower"),
            ("elliptique", "figure.elliptical"),
            ("marche", "figure.walk"),
            ("corde", "figure.jumprope"),
            ("gainage", "figure.core.training"),
            ("planche", "figure.core.training"),
            ("relevé", "figure.core.training"),
            ("crunch", "figure.core.training"),
            ("ab wheel", "figure.core.training"),
            ("russian", "figure.core.training"),
            ("mountain", "figure.highintensity.intervaltraining"),
            ("burpee", "figure.highintensity.intervaltraining"),
            ("pompes", "figure.strengthtraining.functional"),
            ("dips", "figure.strengthtraining.functional"),
            ("traction", "figure.climbing"),
            ("tirage", "arrow.down.to.line"),
            ("rowing", "figure.rower"),
            ("face pull", "figure.rower"),
            ("pull-over", "arrow.down.to.line"),
            ("shrug", "arrow.up.and.down"),
            ("soulevé", "figure.strengthtraining.traditional"),
            ("squat", "figure.strengthtraining.traditional"),
            ("presse", "figure.strengthtraining.traditional"),
            ("fente", "figure.step.training"),
            ("step-up", "figure.step.training"),
            ("leg", "figure.step.training"),
            ("mollets", "figure.stairs"),
            ("hip thrust", "figure.cooldown"),
            ("glute", "figure.cooldown"),
            ("good morning", "figure.flexibility"),
            ("hyperext", "figure.flexibility"),
            ("élévation", "figure.arms.open"),
            ("oiseau", "figure.arms.open"),
            ("reverse pec", "figure.arms.open"),
            ("écarté", "arrow.left.and.right"),
            ("pec deck", "arrow.left.and.right"),
            ("développé", "figure.strengthtraining.traditional"),
            ("arnold", "figure.strengthtraining.traditional"),
            ("curl poignet", "hand.raised.fill"),
            ("poignets", "hand.raised.fill"),
            ("farmer", "figure.walk"),
            ("curl", "dumbbell.fill"),
            ("extension", "dumbbell.fill"),
            ("barre au front", "dumbbell.fill"),
            ("kickback", "dumbbell.fill"),
            ("swing", "figure.cross.training"),
            ("épaulé", "figure.cross.training"),
            ("thruster", "figure.cross.training"),
        ]
        for (k, s) in rules where n.contains(k) { return s }
        return muscle.icon
    }
}

struct ExerciseIcon: View {
    let name: String
    let muscle: MuscleGroup
    var size: CGFloat = 40

    var body: some View {
        let c = Theme.muscle(muscle)
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(c.opacity(0.16))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                    .stroke(c.opacity(0.35), lineWidth: 1)
            )
            .overlay(
                Image(systemName: ExerciseSymbol.symbol(name: name, muscle: muscle))
                    .font(.system(size: size * 0.46, weight: .semibold))
                    .foregroundStyle(c)
            )
            .frame(width: size, height: size)
    }
}

struct RoutineBadge: View {
    let symbol: String
    let colorIndex: Int
    var size: CGFloat = 44

    var body: some View {
        let c = Theme.routine(colorIndex)
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(LinearGradient(colors: [c, c.opacity(0.65)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(Image(systemName: symbol).font(.system(size: size * 0.45, weight: .bold)).foregroundStyle(.black.opacity(0.8)))
            .frame(width: size, height: size)
    }
}

// MARK: - Prefs

enum Prefs {
    static let name = "pref.name"
    static let heightCm = "pref.heightCm"
    static let birthYear = "pref.birthYear"
    static let sex = "pref.sex"
    static let goalWeight = "pref.goalWeight"
    static let defaultRest = "pref.defaultRest"
    static let planName = "plan.name"
    static let planGoal = "plan.goal"
    static func dayNote(_ weekday: Int) -> String { "plan.dayNote.\(weekday)" }

    static let notifTraining = "notif.training"
    static let notifTrainingTime = "notif.trainingTime"
    static let notifReport = "notif.report"
    static let notifReportDay = "notif.reportDay"
    static let notifReportTime = "notif.reportTime"
    static let notifWeigh = "notif.weigh"
    static let notifWeighDay = "notif.weighDay"
    static let notifWeighTime = "notif.weighTime"
    static let notifInactivity = "notif.inactivity"
    static let notifInactivityDays = "notif.inactivityDays"
    static let notifRest = "notif.rest"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            name: "",
            heightCm: 0.0,
            birthYear: 0,
            sex: "H",
            goalWeight: 0.0,
            defaultRest: 90,
            planName: "",
            planGoal: "",
            notifTraining: true,
            notifTrainingTime: 17 * 60,
            notifReport: true,
            notifReportDay: 1,
            notifReportTime: 19 * 60,
            notifWeigh: true,
            notifWeighDay: 2,
            notifWeighTime: 8 * 60,
            notifInactivity: true,
            notifInactivityDays: 3,
            notifRest: true
        ])
    }
}

// MARK: - Formatting

enum Fmt {
    static func num(_ v: Double, digits: Int = 1) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "fr_CH")
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = digits
        return f.string(from: NSNumber(value: v)) ?? "\(v)"
    }

    static func kg(_ v: Double) -> String { "\(num(v)) kg" }

    static func volume(_ v: Double) -> String {
        v >= 1000 ? "\(num(v / 1000, digits: 2)) t" : "\(num(v, digits: 0)) kg"
    }

    static func duration(_ t: TimeInterval) -> String {
        let m = Int(t) / 60
        let h = m / 60
        return h > 0 ? "\(h) h \(String(format: "%02d", m % 60))" : "\(m) min"
    }

    static func clock(_ t: TimeInterval) -> String {
        let s = max(0, Int(t))
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }

    static func signed(_ v: Double, unit: String = "", digits: Int = 1) -> String {
        let s = v > 0 ? "+" : ""
        return "\(s)\(num(v, digits: digits))\(unit.isEmpty ? "" : (unit == "%" ? "" : " ") + unit)"
    }

    static func date(_ d: Date, _ style: Date.FormatStyle = .dateTime.day().month(.abbreviated).year()) -> String {
        d.formatted(style.locale(Locale(identifier: "fr_CH")))
    }

    static func shortDate(_ d: Date) -> String {
        d.formatted(Date.FormatStyle.dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_CH")))
    }

    static func relative(_ d: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(d) { return "aujourd'hui" }
        if cal.isDateInYesterday(d) { return "hier" }
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: .now)).day ?? 0
        return days < 7 ? "il y a \(days) j" : shortDate(d)
    }

    static func weekRange(_ start: Date) -> String {
        let end = Stats.calendar.date(byAdding: .day, value: 6, to: start) ?? start
        return "\(shortDate(start)) – \(shortDate(end))"
    }

    static func parse(_ s: String) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        return t.isEmpty ? nil : Double(t)
    }
}

// MARK: - Reusable UI

struct StatCard: View {
    let title: String
    let value: String
    var subtitle: String? = nil
    var icon: String? = nil
    var tint: Color = Theme.accent

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption.bold())
                        .foregroundStyle(tint)
                        .frame(width: 22, height: 22)
                        .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
                }
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            Text(value).font(.title3.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            if let subtitle {
                Text(subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.stroke))
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.stroke))
    }
}

struct SectionTitle: View {
    let title: String
    var icon: String? = nil
    var trailing: String? = nil
    var body: some View {
        HStack(spacing: 8) {
            if let icon { Image(systemName: icon).foregroundStyle(Theme.accent) }
            Text(title).font(.headline)
            Spacer()
            if let trailing { Text(trailing).font(.caption).foregroundStyle(.secondary) }
        }
    }
}

struct DeltaLabel: View {
    let value: Double
    var unit: String = ""
    var lowerIsBetter = false
    var body: some View {
        let good = lowerIsBetter ? value < 0 : value > 0
        let color: Color = abs(value) < 0.05 ? .secondary : (good ? Theme.good : Theme.bad)
        HStack(spacing: 3) {
            Image(systemName: abs(value) < 0.05 ? "equal" : (value > 0 ? "arrow.up.right" : "arrow.down.right"))
            Text(Fmt.signed(value, unit: unit))
        }
        .font(.caption.bold())
        .foregroundStyle(color)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(color.opacity(0.12), in: Capsule())
    }
}

struct Pill: View {
    let text: String
    var color: Color = Theme.card2
    var textColor: Color = .primary
    var icon: String? = nil
    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon) }
            Text(text)
        }
        .font(.caption.bold())
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(color, in: Capsule())
        .foregroundStyle(textColor)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.black)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Theme.gradient, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.bold())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.stroke))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

/// Mini courbe sans axes
struct Sparkline: View {
    let values: [Double]
    var color: Color = Theme.accent

    var body: some View {
        GeometryReader { geo in
            let minV = values.min() ?? 0
            let maxV = values.max() ?? 1
            let range = max(maxV - minV, 0.0001)
            Path { p in
                for (i, v) in values.enumerated() {
                    let x = values.count > 1 ? geo.size.width * CGFloat(i) / CGFloat(values.count - 1) : geo.size.width / 2
                    let y = geo.size.height * (1 - CGFloat((v - minV) / range))
                    if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
    }
}

func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

func haptic(_ type: UINotificationFeedbackGenerator.FeedbackType = .success) {
    UINotificationFeedbackGenerator().notificationOccurred(type)
}

extension Binding where Value == Int {
    /// Minutes depuis minuit <-> Date (pour DatePicker heure)
    var asTime: Binding<Date> {
        Binding<Date>(
            get: {
                let cal = Calendar.current
                return cal.date(bySettingHour: wrappedValue / 60, minute: wrappedValue % 60, second: 0, of: .now) ?? .now
            },
            set: { newDate in
                let c = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            }
        )
    }
}
