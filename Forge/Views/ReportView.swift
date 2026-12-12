import SwiftUI
import SwiftData
import Charts

struct ReportView: View {
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \WorkoutTemplate.colorIndex) private var templates: [WorkoutTemplate]
    @Query(sort: \BodyEntry.date, order: .reverse) private var bodyEntries: [BodyEntry]
    @State private var weekStart = Stats.startOfWeek(.now)
    @State private var trendMetric = 0
    @State private var mode = 0

    private var isCurrentWeek: Bool { weekStart >= Stats.startOfWeek(.now) }

    var body: some View {
        let planned = Stats.plannedPerWeek(templates: templates)
        let report = Stats.report(weekStart: weekStart, sessions: sessions, body: bodyEntries, planned: planned)
        let prevStart = Stats.calendar.date(byAdding: .weekOfYear, value: -1, to: weekStart) ?? weekStart
        let prev = Stats.report(weekStart: prevStart, sessions: sessions, body: bodyEntries, planned: planned)

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Vue", selection: $mode) {
                        Text("Bilan de la semaine").tag(0)
                        Text("Historique").tag(1)
                    }
                    .pickerStyle(.segmented)
                    if mode == 1 {
                        HistoryList()
                    } else {
                    weekHeader
                    verdictCard(report, prev)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        StatCard(title: "Séances", value: "\(report.sessions.count)\(planned > 0 ? " / \(planned)" : "")",
                                 subtitle: delta(Double(report.sessions.count), Double(prev.sessions.count), unit: ""), icon: "calendar")
                        StatCard(title: "Volume", value: Fmt.volume(report.volume),
                                 subtitle: deltaPct(report.volume, prev.volume), icon: "scalemass")
                        StatCard(title: "Séries", value: "\(report.sets)",
                                 subtitle: delta(Double(report.sets), Double(prev.sets), unit: ""), icon: "square.stack.3d.up")
                        StatCard(title: "Temps", value: Fmt.duration(report.duration),
                                 subtitle: "\(report.reps) reps", icon: "clock")
                        StatCard(title: "Poids", value: report.weightEnd.map { Fmt.kg($0) } ?? "—",
                                 subtitle: report.weightDelta.map { "\(Fmt.signed($0, unit: "kg")) cette semaine" } ?? "pas de pesée", icon: "figure.arms.open", tint: .cyan)
                        StatCard(title: "Records", value: "\(report.prs.count)", subtitle: "nouveaux PR", icon: "trophy.fill", tint: .yellow)
                    }

                    if !report.prs.isEmpty {
                        Card {
                            Label("Records battus", systemImage: "trophy.fill").font(.headline).foregroundStyle(.yellow)
                            ForEach(report.prs) { pr in
                                HStack(spacing: 12) {
                                    ExerciseIcon(name: pr.name, muscle: pr.muscle, size: 34)
                                    VStack(alignment: .leading) {
                                        Text(pr.name).font(.subheadline.bold())
                                        Text("\(Stats.perfText(pr.previous, pr.tracking)) → \(Stats.perfText(pr.value, pr.tracking))").font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    DeltaLabel(value: pr.value - pr.previous, unit: pr.tracking == .weight ? "kg" : "")
                                }
                            }
                        }
                    }

                    if !report.muscleSets.isEmpty {
                        Card {
                            Text("Séries par muscle").font(.headline)
                            Text("Repère : 10–20 séries par muscle et par semaine pour l'hypertrophie.").font(.caption).foregroundStyle(.secondary)
                            Chart(report.muscleSets) { m in
                                BarMark(x: .value("Séries", m.sets), y: .value("Muscle", m.muscle.rawValue))
                                    .foregroundStyle(m.sets >= 10 ? Theme.accent : Theme.accent.opacity(0.5))
                                    .annotation(position: .trailing) {
                                        Text("\(m.sets)").font(.caption2).foregroundStyle(.secondary)
                                    }
                                RuleMark(x: .value("Cible", 10))
                                    .foregroundStyle(Theme.good.opacity(0.6))
                                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            }
                            .frame(height: CGFloat(max(120, report.muscleSets.count * 30)))
                        }
                    }

                    trendCard

                    recordsCard

                    if !report.sessions.isEmpty {
                        Card {
                            Text("Séances de la semaine").font(.headline)
                            ForEach(report.sessions) { s in
                                NavigationLink {
                                    SessionDetailView(session: s)
                                } label: {
                                    SessionRow(session: s).foregroundStyle(.primary)
                                }
                                .buttonStyle(.plain)
                                if s.id != report.sessions.last?.id { Divider() }
                            }
                        }
                    }

                    ShareLink(item: shareText(report, prev)) {
                        Label("Partager le bilan", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity).padding().background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                    }
                    }
                }
                .padding()
            }
            .screenBackground()
            .navigationTitle("Bilan")
        }
    }

    // MARK: Parts

    private var weekHeader: some View {
        HStack {
            Button { shift(-1) } label: { Image(systemName: "chevron.left").font(.headline).frame(width: 40, height: 40).background(Theme.card, in: Circle()) }
            Spacer()
            VStack(spacing: 2) {
                Text(isCurrentWeek ? "Cette semaine" : "Semaine \(Stats.calendar.component(.weekOfYear, from: weekStart))").font(.headline)
                Text(Fmt.weekRange(weekStart)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button { shift(1) } label: { Image(systemName: "chevron.right").font(.headline).frame(width: 40, height: 40).background(Theme.card, in: Circle()) }
                .disabled(isCurrentWeek)
                .opacity(isCurrentWeek ? 0.3 : 1)
        }
        .buttonStyle(.plain)
    }

    private func verdictCard(_ r: WeekReport, _ p: WeekReport) -> some View {
        let (emoji, title, text) = verdict(r, p)
        return Card {
            HStack(alignment: .top, spacing: 12) {
                Text(emoji).font(.system(size: 40))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text(text).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var trendCard: some View {
        let weeks = Stats.weeklyVolumes(sessions: sessions, weeks: 12)
        return Card {
            HStack {
                Text("Tendance 12 semaines").font(.headline)
                Spacer()
                Picker("", selection: $trendMetric) {
                    Text("Volume").tag(0)
                    Text("Séances").tag(1)
                    Text("Séries").tag(2)
                }
                .pickerStyle(.menu)
            }
            Chart(weeks) { w in
                let v: Double = trendMetric == 0 ? w.volume / 1000 : (trendMetric == 1 ? Double(w.sessions) : Double(w.sets))
                BarMark(x: .value("Semaine", w.weekStart, unit: .weekOfYear), y: .value("Valeur", v))
                    .foregroundStyle(Stats.startOfWeek(w.weekStart) == weekStart ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Theme.accent.opacity(0.45)))
                    .cornerRadius(4)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .weekOfYear, count: 2)) { _ in
                    AxisValueLabel(format: .dateTime.day().month(.narrow))
                }
            }
            .frame(height: 180)
            Text(trendMetric == 0 ? "Volume en tonnes (charge × reps, hors échauffement)" : (trendMetric == 1 ? "Nombre de séances" : "Séries de travail"))
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var recordsCard: some View {
        let records = Stats.allTimeRecords(sessions: sessions)
        if !records.isEmpty {
            Card {
                Text("Meilleurs 1RM estimés").font(.headline)
                ForEach(records.prefix(8)) { r in
                    HStack {
                        Text(r.name).font(.subheadline).lineLimit(1)
                        Spacer()
                        Text(Fmt.kg(r.e1RM)).font(.subheadline.bold()).monospacedDigit()
                    }
                }
                Text("Formule d'Epley : charge × (1 + reps / 30)").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Logic

    private func shift(_ weeks: Int) {
        if let d = Stats.calendar.date(byAdding: .weekOfYear, value: weeks, to: weekStart) {
            weekStart = min(d, Stats.startOfWeek(.now))
        }
    }

    private func delta(_ a: Double, _ b: Double, unit: String) -> String {
        let d = a - b
        return d == 0 ? "= sem. dernière" : "\(Fmt.signed(d, unit: unit)) vs sem. dernière"
    }

    private func deltaPct(_ a: Double, _ b: Double) -> String {
        guard b > 0 else { return a > 0 ? "première semaine" : "—" }
        return "\(Fmt.signed((a - b) / b * 100, unit: "%")) vs sem. dernière"
    }

    private func verdict(_ r: WeekReport, _ p: WeekReport) -> (String, String, String) {
        let done = r.sessions.count
        let planned = r.planned
        if done == 0 {
            return isCurrentWeek
                ? ("🕐", "Semaine pas encore lancée", "Aucune séance pour l'instant. Ta prochaine séance prévue est dans l'onglet Accueil.")
                : ("😶", "Semaine blanche", "Aucune séance enregistrée. Une semaine off peut servir de décharge — l'important c'est de reprendre.")
        }
        var parts: [String] = []
        if planned > 0 { parts.append("\(done)/\(planned) séances prévues") }
        if p.volume > 0 {
            let pct = (r.volume - p.volume) / p.volume * 100
            parts.append("volume \(Fmt.signed(pct, unit: "%"))")
        }
        if !r.prs.isEmpty { parts.append("\(r.prs.count) record\(r.prs.count > 1 ? "s" : "")") }
        let body = parts.joined(separator: " · ") + "."
        if planned > 0 && done >= planned && !r.prs.isEmpty { return ("🔥", "Semaine parfaite", body) }
        if planned > 0 && done >= planned { return ("💪", "Programme respecté", body) }
        if !r.prs.isEmpty { return ("📈", "Tu progresses", body) }
        if planned > 0 && done < planned && !isCurrentWeek { return ("⚠️", "Séances manquées", body) }
        return ("✅", "Ça avance", body)
    }

    private func shareText(_ r: WeekReport, _ p: WeekReport) -> String {
        var t = "Bilan Forge — \(Fmt.weekRange(r.start))\n"
        t += "• Séances : \(r.sessions.count)\(r.planned > 0 ? "/\(r.planned)" : "")\n"
        t += "• Volume : \(Fmt.volume(r.volume)) (\(deltaPct(r.volume, p.volume)))\n"
        t += "• Séries : \(r.sets) · Reps : \(r.reps) · Temps : \(Fmt.duration(r.duration))\n"
        if let w = r.weightEnd { t += "• Poids : \(Fmt.kg(w))\(r.weightDelta.map { " (\(Fmt.signed($0, unit: "kg")))" } ?? "")\n" }
        for pr in r.prs { t += "🏆 \(pr.name) : \(Stats.perfText(pr.value, pr.tracking))\n" }
        return t
    }
}
