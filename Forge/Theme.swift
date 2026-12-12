import SwiftUI
import UIKit

enum Theme {
    static let accent = Color(red: 1.0, green: 0.42, blue: 0.16)
    static let accent2 = Color(red: 1.0, green: 0.72, blue: 0.2)
    static let card = Color(white: 0.11)
    static let card2 = Color(white: 0.16)
    static let good = Color(red: 0.3, green: 0.85, blue: 0.5)
    static let bad = Color(red: 1.0, green: 0.35, blue: 0.35)
    static let gradient = LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing)
}

enum Prefs {
    static let name = "pref.name"
    static let heightCm = "pref.heightCm"
    static let birthYear = "pref.birthYear"
    static let sex = "pref.sex"
    static let goalWeight = "pref.goalWeight"
    static let defaultRest = "pref.defaultRest"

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

    static func signed(_ v: Double, unit: String = "") -> String {
        let s = v > 0 ? "+" : ""
        return "\(s)\(num(v))\(unit.isEmpty ? "" : " " + unit)"
    }

    static func date(_ d: Date, _ style: Date.FormatStyle = .dateTime.day().month(.abbreviated).year()) -> String {
        d.formatted(style.locale(Locale(identifier: "fr_CH")))
    }

    static func weekRange(_ start: Date) -> String {
        let end = Stats.calendar.date(byAdding: .day, value: 6, to: start) ?? start
        let st = Date.FormatStyle.dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_CH"))
        return "\(start.formatted(st)) – \(end.formatted(st))"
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
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).foregroundStyle(tint) }
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            Text(value).font(.title2.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            if let subtitle {
                Text(subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct DeltaLabel: View {
    let value: Double
    var unit: String = ""
    var lowerIsBetter = false
    var body: some View {
        let good = lowerIsBetter ? value < 0 : value > 0
        let color: Color = value == 0 ? .secondary : (good ? Theme.good : Theme.bad)
        Label(Fmt.signed(value, unit: unit), systemImage: value == 0 ? "equal" : (value > 0 ? "arrow.up.right" : "arrow.down.right"))
            .font(.caption.bold())
            .foregroundStyle(color)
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
