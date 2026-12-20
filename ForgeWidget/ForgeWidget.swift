import WidgetKit
import SwiftUI

// MARK: - Palette

enum WTheme {
    static let accent = Color(red: 1.0, green: 0.42, blue: 0.16)
    static let accent2 = Color(red: 1.0, green: 0.72, blue: 0.2)
    static let bg = Color(red: 0.06, green: 0.06, blue: 0.075)
    static let card2 = Color(red: 0.16, green: 0.16, blue: 0.18)
    static let good = Color(red: 0.3, green: 0.85, blue: 0.5)
    static let bad = Color(red: 1.0, green: 0.38, blue: 0.38)
    static let gradient = LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let routineColors: [Color] = [
        Color(red: 1.0, green: 0.42, blue: 0.16), Color(red: 0.25, green: 0.6, blue: 1.0), Color(red: 0.62, green: 0.4, blue: 1.0),
        Color(red: 0.2, green: 0.82, blue: 0.62), Color(red: 1.0, green: 0.36, blue: 0.5), Color(red: 1.0, green: 0.78, blue: 0.2),
    ]
    static func routine(_ i: Int) -> Color { routineColors[((i % routineColors.count) + routineColors.count) % routineColors.count] }

    static func num(_ v: Double, digits: Int = 1) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "fr_CH")
        f.maximumFractionDigits = digits
        return f.string(from: NSNumber(value: v)) ?? "\(v)"
    }

    static func signed(_ v: Double, _ unit: String) -> String { (v > 0 ? "+" : "") + num(v) + unit }

    static func volume(_ v: Double) -> String { v >= 1000 ? "\(num(v / 1000, digits: 1)) t" : "\(num(v, digits: 0)) kg" }

    static let weekOrder = [2, 3, 4, 5, 6, 7, 1]
    static func day(_ wd: Int) -> String { ["D", "L", "M", "M", "J", "V", "S"][max(0, min(6, wd - 1))] }
}

// MARK: - Timeline

struct ForgeEntry: TimelineEntry {
    let date: Date
    let data: WidgetData
    let hasData: Bool

    var weekday: Int { Calendar.current.component(.weekday, from: date) }
    var todayRoutines: [WidgetData.Routine] { data.plan[String(weekday)] ?? [] }
    var todayNote: String { data.dayNotes[String(weekday)] ?? "" }
    var doneToday: Bool {
        guard let d = data.lastSessionDate else { return false }
        return Calendar.current.isDate(d, inSameDayAs: date)
    }
    /// Les jours faits ne valent que pour la semaine en cours
    var doneDays: Set<Int> {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let start = cal.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        return abs(start.timeIntervalSince(data.weekStart)) < 3600 * 12 ? Set(data.weekDoneDays) : []
    }
}

struct ForgeProvider: TimelineProvider {
    func placeholder(in context: Context) -> ForgeEntry {
        ForgeEntry(date: .now, data: .placeholder, hasData: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (ForgeEntry) -> Void) {
        if context.isPreview {
            completion(ForgeEntry(date: .now, data: SharedStore.read() ?? .placeholder, hasData: true))
        } else {
            let d = SharedStore.read()
            completion(ForgeEntry(date: .now, data: d ?? WidgetData(), hasData: d != nil))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ForgeEntry>) -> Void) {
        let d = SharedStore.read()
        let data = d ?? WidgetData()
        let now = Date.now
        let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400))
        let entries = [
            ForgeEntry(date: now, data: data, hasData: d != nil),
            ForgeEntry(date: midnight, data: data, hasData: d != nil),
        ]
        let refresh = min(midnight.addingTimeInterval(60), now.addingTimeInterval(3 * 3600))
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }
}

// MARK: - Pièces communes

struct WSparkline: View {
    let values: [Double]
    var color: Color = WTheme.accent
    var body: some View {
        GeometryReader { geo in
            let minV = values.min() ?? 0
            let maxV = values.max() ?? 1
            let range = max(maxV - minV, 0.0001)
            Path { p in
                for (i, v) in values.enumerated() {
                    let x = values.count > 1 ? geo.size.width * CGFloat(i) / CGFloat(values.count - 1) : 0
                    let y = geo.size.height * (1 - CGFloat((v - minV) / range))
                    if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
    }
}

struct RoutineIcon: View {
    let symbol: String
    let colorIndex: Int
    var size: CGFloat = 36
    var body: some View {
        let c = WTheme.routine(colorIndex)
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(LinearGradient(colors: [c, c.opacity(0.65)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(Image(systemName: symbol).font(.system(size: size * 0.45, weight: .bold)).foregroundStyle(.black.opacity(0.8)))
            .frame(width: size, height: size)
    }
}

struct WeekDots: View {
    let entry: ForgeEntry
    var size: CGFloat = 18
    var body: some View {
        HStack(spacing: 4) {
            ForEach(WTheme.weekOrder, id: \.self) { wd in
                let r = entry.data.plan[String(wd)]?.first
                let done = entry.doneDays.contains(wd)
                VStack(spacing: 3) {
                    Text(WTheme.day(wd)).font(.system(size: 9, weight: .bold)).foregroundStyle(wd == entry.weekday ? .white : .secondary)
                    Circle()
                        .fill(done ? AnyShapeStyle(WTheme.good) : (r != nil ? AnyShapeStyle(WTheme.routine(r!.colorIndex).opacity(0.3)) : AnyShapeStyle(WTheme.card2)))
                        .overlay(Circle().stroke(wd == entry.weekday ? Color.white : .clear, lineWidth: 1.2))
                        .overlay {
                            if done { Image(systemName: "checkmark").font(.system(size: size * 0.45, weight: .heavy)).foregroundStyle(.black) }
                        }
                        .frame(width: size, height: size)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

struct NoDataView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "dumbbell.fill").font(.title2).foregroundStyle(WTheme.accent)
            Text("Ouvre Forge pour charger tes données").font(.caption).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
    }
}

extension View {
    func widgetBG() -> some View {
        containerBackground(for: .widget) {
            LinearGradient(colors: [WTheme.bg, Color.black], startPoint: .top, endPoint: .bottom)
        }
    }
}

// MARK: - Widget "Aujourd'hui"

struct TodayView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ForgeEntry

    var body: some View {
        if !entry.hasData {
            NoDataView()
        } else {
            switch family {
            case .accessoryInline:
                if let r = entry.todayRoutines.first {
                    Label(entry.doneToday ? "\(r.name) ✓" : r.name, systemImage: r.symbol)
                } else {
                    Label("Repos", systemImage: "moon.zzz.fill")
                }
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    if let r = entry.todayRoutines.first {
                        Label(r.name, systemImage: r.symbol).font(.headline).widgetAccentable()
                        Text("\(r.exercises.count) exos · \(r.sets) séries").font(.caption)
                        Text(entry.doneToday ? "Séance faite ✓" : (r.exercises.first ?? "")).font(.caption2).foregroundStyle(.secondary)
                    } else {
                        Label("Repos", systemImage: "moon.zzz.fill").font(.headline).widgetAccentable()
                        Text(entry.todayNote.isEmpty ? "Récupération" : entry.todayNote).font(.caption).lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .systemSmall:
                small
            default:
                medium
            }
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("AUJOURD'HUI").font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
                Spacer()
                if entry.doneToday { Image(systemName: "checkmark.circle.fill").foregroundStyle(WTheme.good) }
            }
            if let r = entry.todayRoutines.first {
                RoutineIcon(symbol: r.symbol, colorIndex: r.colorIndex, size: 40)
                Spacer(minLength: 0)
                Text(r.name).font(.headline).lineLimit(2).minimumScaleFactor(0.8)
                Text("\(r.exercises.count) exos · \(r.sets) séries").font(.caption2).foregroundStyle(.secondary)
            } else {
                Image(systemName: "moon.zzz.fill").font(.title).foregroundStyle(.indigo)
                Spacer(minLength: 0)
                Text("Repos").font(.headline)
                Text(entry.todayNote.isEmpty ? "Récupère bien" : entry.todayNote).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("AUJOURD'HUI").font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
                if let r = entry.todayRoutines.first {
                    HStack(spacing: 10) {
                        RoutineIcon(symbol: r.symbol, colorIndex: r.colorIndex, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.name).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                            Text(entry.doneToday ? "Fait ✓" : "\(r.sets) séries").font(.caption).foregroundStyle(entry.doneToday ? WTheme.good : .secondary)
                        }
                    }
                    Spacer(minLength: 0)
                    WeekDots(entry: entry, size: 16)
                } else {
                    HStack(spacing: 10) {
                        Image(systemName: "moon.zzz.fill").font(.title).foregroundStyle(.indigo)
                        Text("Repos").font(.title3.bold())
                    }
                    Text(entry.todayNote.isEmpty ? "Récupère bien" : entry.todayNote).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    Spacer(minLength: 0)
                    WeekDots(entry: entry, size: 16)
                }
            }
            if let r = entry.todayRoutines.first {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(r.exercises.prefix(5).enumerated()), id: \.offset) { i, name in
                        HStack(spacing: 6) {
                            Circle().fill(WTheme.routine(r.colorIndex)).frame(width: 5, height: 5)
                            Text(name).font(.caption2).lineLimit(1)
                        }
                    }
                    if r.exercises.count > 5 {
                        Text("+\(r.exercises.count - 5) autres").font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ForgeToday", provider: ForgeProvider()) { entry in
            TodayView(entry: entry).widgetBG()
        }
        .configurationDisplayName("Séance du jour")
        .description("Ta routine du jour et ta semaine.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - Widget "Semaine"

struct WeekView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ForgeEntry

    private var progress: Double {
        entry.data.weekPlanned > 0 ? min(1, Double(entry.doneDays.count == 0 ? 0 : entry.data.weekSessions) / Double(entry.data.weekPlanned)) : 0
    }

    var body: some View {
        if !entry.hasData {
            NoDataView()
        } else if family == .accessoryCircular {
            Gauge(value: progress) {
                Image(systemName: "dumbbell.fill")
            } currentValueLabel: {
                Text("\(entry.doneDays.isEmpty ? 0 : entry.data.weekSessions)/\(entry.data.weekPlanned)")
            }
            .gaugeStyle(.accessoryCircular)
        } else if family == .systemSmall {
            VStack(spacing: 8) {
                ZStack {
                    Circle().stroke(WTheme.card2, lineWidth: 9)
                    Circle().trim(from: 0, to: progress)
                        .stroke(WTheme.gradient, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text("\(entry.doneDays.isEmpty ? 0 : entry.data.weekSessions)").font(.title.bold())
                        Text("sur \(entry.data.weekPlanned)").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 84, height: 84)
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").foregroundStyle(.orange)
                    Text("\(entry.data.streak) sem.").font(.caption.bold())
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(entry.data.planName.isEmpty ? "Cette semaine" : entry.data.planName).font(.caption.bold()).lineLimit(1)
                    Spacer()
                    Image(systemName: "flame.fill").foregroundStyle(.orange).font(.caption)
                    Text("\(entry.data.streak) sem.").font(.caption.bold())
                }
                WeekDots(entry: entry, size: 22)
                HStack {
                    stat("\(entry.doneDays.isEmpty ? 0 : entry.data.weekSessions)/\(entry.data.weekPlanned)", "Séances")
                    stat(WTheme.volume(entry.doneDays.isEmpty ? 0 : entry.data.weekVolume), "Volume")
                    stat("\(entry.doneDays.isEmpty ? 0 : entry.data.weekSets)", "Séries")
                    stat(entry.data.lastWeight.map { WTheme.num($0) + " kg" } ?? "—", "Poids")
                }
            }
        }
    }

    private func stat(_ v: String, _ t: String) -> some View {
        VStack(spacing: 1) {
            Text(v).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.6)
            Text(t).font(.system(size: 9)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct WeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ForgeWeek", provider: ForgeProvider()) { entry in
            WeekView(entry: entry).widgetBG()
        }
        .configurationDisplayName("Ma semaine")
        .description("Séances faites, volume, série de semaines.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

// MARK: - Widget "Progression"

struct ProgressWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ForgeEntry

    var body: some View {
        if !entry.hasData {
            NoDataView()
        } else if family == .systemLarge {
            large
        } else {
            medium
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 0) {
                Text("PROGRESSION · 12 SEM.").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                Text(WTheme.signed(entry.data.avgProgress, " %")).font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(entry.data.avgProgress >= 0 ? WTheme.good : WTheme.bad)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("Niv. \(entry.data.level)").font(.caption.bold()).foregroundStyle(WTheme.accent)
                Text(entry.data.levelTitle).font(.caption2).foregroundStyle(.secondary)
                ProgressView(value: entry.data.levelProgress).tint(WTheme.accent).frame(width: 60)
            }
        }
    }

    private func liftRow(_ l: WidgetData.Lift) -> some View {
        HStack(spacing: 8) {
            Text(l.name).font(.caption).lineLimit(1)
            Spacer(minLength: 4)
            if l.spark.count >= 2 {
                WSparkline(values: l.spark, color: l.changePct >= 0 ? WTheme.good : WTheme.bad).frame(width: 40, height: 14)
            }
            Text(l.value).font(.caption.bold()).monospacedDigit().lineLimit(1)
            Text(WTheme.signed(l.changePct, "%")).font(.caption2.bold())
                .foregroundStyle(l.changePct >= 0 ? WTheme.good : WTheme.bad)
                .frame(width: 44, alignment: .trailing)
        }
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            ForEach(Array(entry.data.lifts.prefix(2).enumerated()), id: \.offset) { _, l in liftRow(l) }
        }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            Divider()
            Text("MOUVEMENTS CLÉS").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
            ForEach(Array(entry.data.lifts.enumerated()), id: \.offset) { _, l in liftRow(l) }
            Divider()
            HStack {
                Text("VOLUME · 8 SEMAINES").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                Spacer()
                Text(WTheme.volume(entry.data.weekVolume)).font(.caption.bold())
            }
            GeometryReader { geo in
                let maxV = max(entry.data.weeklyVolumes.max() ?? 1, 1)
                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(Array(entry.data.weeklyVolumes.enumerated()), id: \.offset) { i, v in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(i == entry.data.weeklyVolumes.count - 1 ? AnyShapeStyle(WTheme.gradient) : AnyShapeStyle(WTheme.accent.opacity(0.4)))
                            .frame(height: max(3, geo.size.height * CGFloat(v / maxV)))
                    }
                }
            }
            .frame(maxHeight: .infinity)
            HStack(spacing: 12) {
                Label("\(entry.data.streak) sem.", systemImage: "flame.fill").foregroundStyle(.orange)
                if let w = entry.data.lastWeight {
                    Label(WTheme.num(w) + " kg", systemImage: "scalemass.fill").foregroundStyle(.cyan)
                }
                if let d = entry.data.weightDelta30 {
                    Text(WTheme.signed(d, " kg / 30 j")).foregroundStyle(.secondary)
                }
            }
            .font(.caption2.bold())
        }
    }
}

struct ProgressWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ForgeProgress", provider: ForgeProvider()) { entry in
            ProgressWidgetView(entry: entry).widgetBG()
        }
        .configurationDisplayName("Progression")
        .description("Ta progression en %, tes mouvements clés et ton niveau.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

// MARK: - Bundle

@main
struct ForgeWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        WeekWidget()
        ProgressWidget()
        WorkoutLiveActivity()
    }
}
