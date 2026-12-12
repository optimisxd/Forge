import SwiftUI
import SwiftData
import Charts

/// Indice de force : moyenne de tes records glissants par rapport à ta première perf, semaine par semaine
struct StrengthIndexCard: View {
    let sessions: [WorkoutSession]
    @State private var weeks = 26

    var body: some View {
        let pts = Trends.strengthIndex(sessions: sessions, weeks: weeks)
        let current = pts.last?.value ?? 0
        let monthAgo = pts.count > 4 ? pts[pts.count - 5].value : (pts.first?.value ?? 0)
        Card {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(title: "Indice de force", icon: "bolt.fill")
                Picker("", selection: $weeks) {
                    Text("12 sem.").tag(12)
                    Text("26 sem.").tag(26)
                    Text("1 an").tag(52)
                }
                .pickerStyle(.menu)
            }
            if pts.count < 2 {
                Text("Il faut au moins 2 semaines d'entraînement pour tracer l'indice.").font(.caption).foregroundStyle(.secondary)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Fmt.signed(current, unit: "%")).font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundStyle(current >= 0 ? Theme.good : Theme.bad)
                    Text("depuis tes débuts").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    DeltaLabel(value: current - monthAgo, unit: "pts")
                }
                Chart(pts) { p in
                    AreaMark(x: .value("Semaine", p.date), y: .value("%", p.value))
                        .foregroundStyle(LinearGradient(colors: [Theme.accent.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Semaine", p.date), y: .value("%", p.value))
                        .foregroundStyle(Theme.gradient)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                        .interpolationMethod(.monotone)
                    RuleMark(y: .value("Base", 0)).foregroundStyle(.white.opacity(0.2))
                }
                .chartYAxis {
                    AxisMarks { v in
                        AxisGridLine().foregroundStyle(.white.opacity(0.06))
                        AxisValueLabel { if let d = v.as(Double.self) { Text("\(Int(d)) %") } }
                    }
                }
                .frame(height: 190)
                Text("Chaque point = moyenne de tes records (1RM estimé, reps max, durée) comparés à ta toute première perf sur chaque exercice. 0 % = ton niveau de départ.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

/// Courbes de progression en % des mouvements clés (multi-séries)
struct KeyLiftsPctCard: View {
    let progress: [ExerciseProgress]

    var body: some View {
        let keys = ["Développé couché", "Tractions pronation", "Rowing barre", "Développé militaire haltères", "Squat barre", "Soulevé de terre"]
        var chosen = keys.compactMap { k in progress.first { $0.name == k && $0.points.count >= 2 } }
        if chosen.isEmpty { chosen = Array(progress.filter { $0.points.count >= 2 }.sorted { $0.points.count > $1.points.count }.prefix(4)) }
        let series = chosen.prefix(4).flatMap { Trends.pctSeries($0) }
        return Group {
            if !series.isEmpty {
                Card {
                    SectionTitle(title: "Progression en % · mouvements clés", icon: "chart.line.uptrend.xyaxis")
                    Chart(series) { p in
                        LineMark(x: .value("Date", p.date), y: .value("%", p.value))
                            .foregroundStyle(by: .value("Exercice", shortName(p.series)))
                            .interpolationMethod(.stepEnd)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))
                        PointMark(x: .value("Date", p.date), y: .value("%", p.value))
                            .foregroundStyle(by: .value("Exercice", shortName(p.series)))
                            .symbolSize(16)
                    }
                    .chartForegroundStyleScale(domain: chosen.prefix(4).map { shortName($0.name) },
                                               range: Array([Theme.accent, Color(red: 0.25, green: 0.6, blue: 1), Theme.good, Color.purple].prefix(min(4, chosen.count))))
                    .chartLegend(position: .bottom, alignment: .leading)
                    .chartYAxis {
                        AxisMarks { v in
                            AxisGridLine().foregroundStyle(.white.opacity(0.06))
                            AxisValueLabel { if let d = v.as(Double.self) { Text("+\(Int(d)) %") } }
                        }
                    }
                    .frame(height: 220)
                    HStack(spacing: 8) {
                        ForEach(Array(chosen.prefix(4))) { p in
                            VStack(spacing: 2) {
                                Text(Fmt.signed(p.best > 0 && (p.points.first?.performance ?? 0) > 0 ? (p.best - p.points[0].performance) / p.points[0].performance * 100 : 0, unit: "%", digits: 0))
                                    .font(.subheadline.bold()).foregroundStyle(Theme.good)
                                Text(shortName(p.name)).font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
    }

    private func shortName(_ n: String) -> String {
        n.replacingOccurrences(of: "Développé ", with: "Dév. ")
            .replacingOccurrences(of: " pronation", with: "")
            .replacingOccurrences(of: " haltères", with: "")
    }
}

/// Classement des progressions en % (barres horizontales vertes / rouges)
struct RankingCard: View {
    let progress: [ExerciseProgress]
    let periodLabel: String

    var body: some View {
        let list = Array(progress.filter { $0.start > 0 && abs($0.changePct) > 0.01 }.sorted { $0.changePct > $1.changePct }.prefix(12))
        return Group {
            if !list.isEmpty {
                Card {
                    SectionTitle(title: "Classement des progressions", icon: "chart.bar.fill", trailing: periodLabel)
                    Chart(list) { p in
                        BarMark(x: .value("%", p.changePct), y: .value("Exercice", p.name))
                            .foregroundStyle(p.changePct >= 0 ? Theme.good.gradient : Theme.bad.gradient)
                            .cornerRadius(4)
                            .annotation(position: p.changePct >= 0 ? .trailing : .leading) {
                                Text(Fmt.signed(p.changePct, unit: "%", digits: 0)).font(.caption2.bold()).foregroundStyle(.secondary)
                            }
                    }
                    .chartXAxis(.hidden)
                    .frame(height: CGFloat(list.count) * 30 + 10)
                }
            }
        }
    }
}

/// Volume mensuel avec variation en %
struct MonthlyVolumeCard: View {
    let sessions: [WorkoutSession]

    var body: some View {
        let months = Trends.monthlyVolumes(sessions: sessions, months: 6)
        return Group {
            if months.contains(where: { $0.volume > 0 }) {
                Card {
                    SectionTitle(title: "Volume par mois", icon: "calendar")
                    Chart(months) { m in
                        BarMark(x: .value("Mois", m.month, unit: .month), y: .value("Tonnes", m.volume / 1000))
                            .foregroundStyle(Theme.accent.gradient)
                            .cornerRadius(6)
                            .annotation(position: .top) {
                                if let c = m.changePct {
                                    Text(Fmt.signed(c, unit: "%", digits: 0)).font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(c >= 0 ? Theme.good : Theme.bad)
                                }
                            }
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .month)) { _ in
                            AxisValueLabel(format: .dateTime.month(.abbreviated))
                        }
                    }
                    .frame(height: 180)
                    Text("Tonnes soulevées (charge × reps) et variation par rapport au mois précédent.").font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// Force relative (1RM / poids de corps) au fil du temps
struct RelativeStrengthCard: View {
    let progress: [ExerciseProgress]
    let entries: [BodyEntry]

    var body: some View {
        let target = progress.first { $0.name == "Développé couché" } ?? progress.filter { $0.tracking == .weight }.max { $0.points.count < $1.points.count }
        let pts = target.map { Trends.relativeStrength($0, entries: entries) } ?? []
        return Group {
            if let t = target, pts.count >= 2 {
                Card {
                    SectionTitle(title: "Force relative", icon: "person.fill.checkmark", trailing: t.name)
                    HStack(alignment: .firstTextBaseline) {
                        Text("× \(Fmt.num(pts.last?.value ?? 0, digits: 2))").font(.title.bold())
                        Text("ton poids de corps").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        DeltaLabel(value: ((pts.last?.value ?? 0) - (pts.first?.value ?? 0)) / max(pts.first?.value ?? 1, 0.01) * 100, unit: "%")
                    }
                    Chart(pts) { p in
                        LineMark(x: .value("Date", p.date), y: .value("Ratio", p.value))
                            .foregroundStyle(.cyan)
                            .interpolationMethod(.catmullRom)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))
                        PointMark(x: .value("Date", p.date), y: .value("Ratio", p.value)).foregroundStyle(.cyan).symbolSize(20)
                        RuleMark(y: .value("1×", 1.0)).foregroundStyle(Theme.good.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 170)
                    Text("Prendre du poids sans gagner en force fait baisser ce ratio : c'est le meilleur indicateur d'une prise de masse « propre ».")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// Travail mécanique hebdo ajusté à la taille
struct WorkCard: View {
    let sessions: [WorkoutSession]
    let entries: [BodyEntry]
    let heightCm: Double

    var body: some View {
        let pts = Trends.weeklyWork(sessions: sessions, entries: entries, heightCm: heightCm, weeks: 12)
        let total = pts.reduce(0) { $0 + $1.value }
        return Group {
            if heightCm > 0 && total > 0 {
                Card {
                    SectionTitle(title: "Travail mécanique", icon: "ruler.fill", trailing: "ajusté à \(Fmt.num(heightCm / 100, digits: 2)) m")
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(Fmt.num(pts.last?.value ?? 0, digits: 0)) kJ").font(.title.bold())
                        Text("cette semaine").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Text("≈ \(Fmt.num(Mechanics.kcal(fromJoules: (pts.last?.value ?? 0) * 1000), digits: 0)) kcal").font(.caption.bold()).foregroundStyle(Theme.accent2)
                    }
                    Chart(pts) { p in
                        BarMark(x: .value("Semaine", p.date, unit: .weekOfYear), y: .value("kJ", p.value))
                            .foregroundStyle(Color.purple.gradient)
                            .cornerRadius(4)
                    }
                    .frame(height: 150)
                    Text("Charge × distance parcourue. La distance dépend de ta taille : à \(Fmt.num(heightCm / 100, digits: 2)) m, chaque rep fait \(Fmt.signed((heightCm / 175 - 1) * 100, unit: "%", digits: 0)) de chemin par rapport à 1,75 m. Les tractions et pompes comptent ton poids de corps.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }
}
