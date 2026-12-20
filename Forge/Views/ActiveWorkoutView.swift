import SwiftUI
import SwiftData

struct ActiveWorkoutView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Bindable var session: WorkoutSession
    @Query(filter: #Predicate<WorkoutSession> { $0.isActive == false }, sort: \WorkoutSession.startDate, order: .reverse)
    private var history: [WorkoutSession]
    @AppStorage(Prefs.defaultRest) private var defaultRest = 90
    @Query private var library: [Exercise]

    @State private var now = Date()
    @State private var restEnd: Date?
    @State private var restTotal = 90
    @State private var restExercise = ""
    @State private var toast: String?
    @State private var showPicker = false
    @State private var confirmFinish = false
    @State private var confirmDiscard = false
    @State private var hold = HoldTimer.shared

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var allSets: [SetEntry] { session.exercises.flatMap(\.sets).filter { !$0.isWarmup } }
    private var progress: Double {
        let total = allSets.count
        return total == 0 ? 0 : Double(allSets.filter(\.isDone).count) / Double(total)
    }

    /// Change dès que quelque chose d'affiché dans la Dynamic Island change.
    private var liveKey: String {
        let next = session.sortedExercises
            .flatMap { $0.sortedSets }
            .first { !$0.isDone && !$0.isWarmup }
        return [
            "\(allSets.filter(\.isDone).count)/\(allSets.count)",
            "\(Int(restEnd?.timeIntervalSince1970 ?? 0))",
            "\(Int(hold.startDate?.timeIntervalSince1970 ?? 0))-\(hold.target)",
            "\(next?.weight ?? 0)x\(next?.reps ?? 0)",
            "\(session.exercises.count)"
        ].joined(separator: "|")
    }

    private func syncLive() {
        LiveWorkout.shared.sync(session: session, restEnd: restEnd,
                                holdStart: hold.startDate, holdTarget: hold.isActive ? hold.target : 0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    statsHeader
                    let list = session.sortedExercises
                    ForEach(list) { entry in
                        ExerciseCard(
                            entry: entry,
                            equipment: library.first { $0.uuid == entry.exerciseID }?.equipment,
                            supersetLabel: supersetLabel(entry, in: list),
                            last: Stats.lastSets(for: entry.exerciseID, in: history),
                            onSetDone: { setDone(entry, in: list) },
                            onRemove: { remove(entry) },
                            onMove: { delta in move(entry, by: delta) }
                        )
                    }
                    Button { showPicker = true } label: {
                        Label("Ajouter un exercice", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(SecondaryButtonStyle())

                    Card {
                        SectionTitle(title: "Notes de séance", icon: "note.text")
                        TextField("Sensations, sommeil, douleurs…", text: $session.notes, axis: .vertical)
                            .lineLimit(2...6)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 120)
            }
            .scrollDismissesKeyboard(.interactively)
            .screenBackground()
            .safeAreaInset(edge: .bottom) { bottomBar }
            .overlay(alignment: .top) { toastView }
            .navigationTitle(session.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button { router.showWorkout = false } label: { Label("Réduire", systemImage: "chevron.down") }
                        Button(role: .destructive) { confirmDiscard = true } label: { Label("Abandonner la séance", systemImage: "trash") }
                    } label: {
                        Image(systemName: "chevron.down.circle.fill").font(.title3).foregroundStyle(.secondary)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { confirmFinish = true } label: {
                        Text("Terminer").font(.subheadline.bold()).foregroundStyle(.black)
                            .padding(.horizontal, 14).padding(.vertical, 6)
                            .background(Theme.gradient, in: Capsule())
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { hideKeyboard() }
                }
            }
            .sheet(isPresented: $showPicker) {
                ExercisePickerView { picked in
                    WorkoutFactory.addExercises(picked, to: session, history: history, defaultRest: defaultRest)
                    try? context.save()
                }
            }
            .confirmationDialog("Terminer la séance ?", isPresented: $confirmFinish, titleVisibility: .visible) {
                Button("Terminer et enregistrer") {
                    restEnd = nil
                    let s = session
                    let ctx = context
                    router.showWorkout = false
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        WorkoutFactory.finish(s, context: ctx)
                    }
                }
            } message: {
                Text("Les séries non validées (sans ✓) seront retirées.")
            }
            .confirmationDialog("Abandonner la séance ?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Abandonner", role: .destructive) {
                    NotificationManager.shared.cancelRest()
                    hold.cancel()
                    LiveWorkout.shared.end()
                    let s = session
                    let ctx = context
                    router.showWorkout = false
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        ctx.delete(s)
                        try? ctx.save()
                    }
                }
            } message: {
                Text("Rien ne sera enregistré.")
            }
            .onReceive(ticker) { t in
                now = t
                hold.tick(t)
                if let end = restEnd, t >= end {
                    restEnd = nil
                    haptic(.warning)
                }
            }
            .onAppear { syncLive() }
            .onChange(of: liveKey) { syncLive() }
        }
    }

    // MARK: Header

    private var statsHeader: some View {
        VStack(spacing: 12) {
            HStack(spacing: 0) {
                headerStat(Fmt.clock(now.timeIntervalSince(session.startDate)), "Durée")
                Divider().frame(height: 30).overlay(Theme.stroke)
                headerStat(Fmt.volume(session.volume), "Volume")
                Divider().frame(height: 30).overlay(Theme.stroke)
                headerStat("\(allSets.filter(\.isDone).count)/\(allSets.count)", "Séries")
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.card2)
                    Capsule().fill(Theme.gradient).frame(width: max(6, geo.size.width * progress))
                }
            }
            .frame(height: 6)
            .animation(.easeOut, value: progress)
        }
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.stroke))
    }

    private func headerStat(_ value: String, _ title: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Rest bar

    @ViewBuilder
    private var bottomBar: some View {
        if hold.isActive {
            HoldTimerBar()
        } else if let end = restEnd {
            let remaining = max(0, end.timeIntervalSince(now))
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().stroke(Theme.card2, lineWidth: 5)
                        Circle()
                            .trim(from: 0, to: restTotal > 0 ? remaining / Double(restTotal) : 0)
                            .stroke(Theme.gradient, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 1), value: remaining)
                        Image(systemName: "timer").font(.caption.bold())
                    }
                    .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Repos · \(restExercise)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        Text(Fmt.clock(remaining)).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                    }
                    Spacer()
                    Button { adjustRest(-15) } label: { Text("−15").bold().frame(width: 48, height: 40).background(Theme.card2, in: Capsule()) }
                    Button { adjustRest(15) } label: { Text("+15").bold().frame(width: 48, height: 40).background(Theme.card2, in: Capsule()) }
                    Button {
                        restEnd = nil
                        NotificationManager.shared.cancelRest()
                    } label: {
                        Image(systemName: "forward.fill").frame(width: 44, height: 40).background(Theme.accent, in: Capsule()).foregroundStyle(.black)
                    }
                }
                .buttonStyle(.plain)
            }
            .padding(14)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .padding(.horizontal, 10)
            .padding(.bottom, 4)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast {
            Text(toast)
                .font(.subheadline.bold())
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    // MARK: Logic

    private func supersetLabel(_ entry: SessionExercise, in list: [SessionExercise]) -> String? {
        guard entry.supersetGroup > 0 else { return nil }
        let groups = Array(Set(list.map(\.supersetGroup).filter { $0 > 0 })).sorted()
        let idx = groups.firstIndex(of: entry.supersetGroup) ?? 0
        let letters = ["A", "B", "C", "D", "E", "F", "G", "H"]
        return "Superset \(letters[min(idx, letters.count - 1)])"
    }

    private func setDone(_ entry: SessionExercise, in list: [SessionExercise]) {
        haptic(.success)
        if entry.supersetGroup > 0 {
            let group = list.filter { $0.supersetGroup == entry.supersetGroup }
            if let i = group.firstIndex(where: { $0.id == entry.id }), i < group.count - 1 {
                showToast("→ Enchaîne : \(group[i + 1].exerciseName)")
                return
            }
            // dernier du superset : repos du dernier, sinon du premier
            let secs = group.map(\.restSeconds).max() ?? defaultRest
            startRest(seconds: secs, name: group.first?.exerciseName ?? entry.exerciseName)
            return
        }
        startRest(seconds: entry.restSeconds, name: entry.exerciseName)
    }

    private func startRest(seconds: Int, name: String) {
        guard seconds > 0 else { return }
        withAnimation {
            restTotal = seconds
            restExercise = name
            restEnd = Date.now.addingTimeInterval(TimeInterval(seconds))
        }
        NotificationManager.shared.scheduleRest(seconds: seconds, exercise: name)
    }

    private func adjustRest(_ delta: Int) {
        guard let end = restEnd else { return }
        let newEnd = end.addingTimeInterval(TimeInterval(delta))
        restTotal = max(1, restTotal + delta)
        let remaining = Int(newEnd.timeIntervalSinceNow)
        if remaining <= 0 {
            restEnd = nil
            NotificationManager.shared.cancelRest()
        } else {
            restEnd = newEnd
            NotificationManager.shared.scheduleRest(seconds: remaining, exercise: restExercise)
        }
    }

    private func showToast(_ text: String) {
        withAnimation { toast = text }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            withAnimation { if toast == text { toast = nil } }
        }
    }

    private func remove(_ entry: SessionExercise) {
        context.delete(entry)
        try? context.save()
    }

    private func move(_ entry: SessionExercise, by delta: Int) {
        var list = session.sortedExercises
        guard let i = list.firstIndex(where: { $0.id == entry.id }) else { return }
        let j = i + delta
        guard j >= 0, j < list.count else { return }
        list.swapAt(i, j)
        for (k, e) in list.enumerated() { e.order = k }
        try? context.save()
    }
}

// MARK: - Exercise card

struct ExerciseCard: View {
    @Environment(\.modelContext) private var context
    @Bindable var entry: SessionExercise
    let equipment: Equipment?
    let supersetLabel: String?
    let last: [SetEntry]
    var onSetDone: () -> Void
    var onRemove: () -> Void
    var onMove: (Int) -> Void

    var body: some View {
        let sets = entry.sortedSets
        let lastWorking = last.filter { !$0.isWarmup }
        let tracking = entry.tracking
        let allDone = !sets.isEmpty && sets.allSatisfy(\.isDone)

        VStack(alignment: .leading, spacing: 12) {
            if let supersetLabel {
                Pill(text: supersetLabel, color: Theme.accent.opacity(0.18), textColor: Theme.accent, icon: "link")
            }
            HStack(spacing: 12) {
                ExerciseIcon(name: entry.exerciseName, muscle: entry.muscle, size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.exerciseName).font(.headline).lineLimit(2)
                    HStack(spacing: 6) {
                        if entry.targetReps > 0 || entry.repsMax > 0 || tracking == .bodyweight {
                            Text("Objectif \(Targets.text(min: entry.targetReps, max: entry.repsMax, tracking: tracking))")
                        }
                        if entry.restSeconds > 0 {
                            Text("· repos \(Fmt.clock(TimeInterval(entry.restSeconds)))")
                        }
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if allDone {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.good).font(.title3)
                }
                menu
            }

            if !entry.notes.isEmpty {
                Label(entry.notes, systemImage: "info.circle").font(.caption).foregroundStyle(.secondary)
            }
            if let advice = Coach.advice(name: entry.exerciseName, tracking: tracking, targetReps: entry.targetReps, repsMax: entry.repsMax, last: last) {
                Label(advice, systemImage: "sparkles")
                    .font(.caption.bold())
                    .foregroundStyle(Theme.accent2)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            }

            if tracking == .weight, isBarbell, let w = sets.first(where: { !$0.isDone && !$0.isWarmup })?.weight ?? sets.last?.weight, w > 20 {
                let plates = Calculators.plates(target: w, bar: 20, available: [25, 20, 15, 10, 5, 2.5, 1.25]).perSide
                HStack(spacing: 6) {
                    Image(systemName: "circle.circle.fill").foregroundStyle(.blue)
                    Text("\(Fmt.num(w)) kg = barre + ").foregroundStyle(.secondary)
                    ForEach(Array(plates.enumerated()), id: \.offset) { _, p in
                        Text(Fmt.num(p, digits: 2))
                            .font(.caption2.bold())
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(BarbellDrawing.color(p).opacity(0.85), in: Capsule())
                            .foregroundStyle(p == 5 || p == 15 ? Color.black : Color.white)
                    }
                    Text("/ côté").foregroundStyle(.secondary)
                }
                .font(.caption)
            }

            // En-têtes de colonnes
            HStack(spacing: 8) {
                Text("SÉRIE").frame(width: 38)
                Text("PRÉC.").frame(width: 64)
                if tracking.showsValue { Text(tracking.valueLabel.uppercased()).frame(maxWidth: .infinity) }
                Text(tracking.countLabel.uppercased()).frame(maxWidth: .infinity)
                Color.clear.frame(width: 40, height: 1)
            }
            .font(.caption2.bold())
            .foregroundStyle(.secondary)

            ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                let workingIndex = sets.prefix(index).filter { !$0.isWarmup }.count
                SetRow(
                    set: set,
                    label: set.isWarmup ? "É" : "\(workingIndex + 1)",
                    previous: set.isWarmup ? nil : (workingIndex < lastWorking.count ? lastWorking[workingIndex] : nil),
                    tracking: tracking,
                    onDone: onSetDone,
                    exerciseName: entry.exerciseName
                )
                .contextMenu {
                    Menu("RPE (effort ressenti)") {
                        ForEach([6.0, 7.0, 7.5, 8.0, 8.5, 9.0, 9.5, 10.0], id: \.self) { r in
                            Button("RPE \(Fmt.num(r)) · \(rpeText(r))") { set.rpe = r }
                        }
                        Button("Effacer") { set.rpe = nil }
                    }
                    Button { set.isWarmup.toggle() } label: { Label(set.isWarmup ? "Série de travail" : "Échauffement", systemImage: "flame") }
                    Button(role: .destructive) {
                        context.delete(set)
                        try? context.save()
                    } label: { Label("Supprimer la série", systemImage: "trash") }
                }
            }

            HStack(spacing: 10) {
                Button { addSet(warmup: false) } label: {
                    Label("Série", systemImage: "plus").frame(maxWidth: .infinity).padding(.vertical, 9)
                        .background(Theme.card2, in: RoundedRectangle(cornerRadius: 10))
                }
                if tracking == .weight {
                    Button { addSet(warmup: true) } label: {
                        Label("Échauff.", systemImage: "flame").frame(maxWidth: .infinity).padding(.vertical, 9)
                            .background(Color.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.yellow)
                    }
                }
                if let lastSet = sets.last, !lastSet.isDone || sets.count > 1 {
                    Button {
                        context.delete(lastSet)
                        try? context.save()
                    } label: {
                        Image(systemName: "minus").frame(width: 44).padding(.vertical, 9)
                            .background(Theme.card2, in: RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .font(.subheadline.bold())
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(supersetLabel != nil ? Theme.accent.opacity(0.35) : Theme.stroke, lineWidth: supersetLabel != nil ? 1.5 : 1)
        )
    }

    private var menu: some View {
        Menu {
            Menu("Temps de repos") {
                ForEach([0, 30, 45, 60, 75, 90, 120, 150, 180, 240], id: \.self) { s in
                    Button(s == 0 ? "Aucun" : Fmt.clock(TimeInterval(s))) { entry.restSeconds = s }
                }
            }
            if entry.tracking == .weight {
                Button { generateWarmup() } label: { Label("Générer l'échauffement", systemImage: "flame.fill") }
            }
            Button { onMove(-1) } label: { Label("Monter", systemImage: "arrow.up") }
            Button { onMove(1) } label: { Label("Descendre", systemImage: "arrow.down") }
            Button(role: .destructive) { onRemove() } label: { Label("Retirer l'exercice", systemImage: "trash") }
        } label: {
            Image(systemName: "ellipsis")
                .font(.headline)
                .foregroundStyle(.secondary)
                .frame(width: 34, height: 34)
                .background(Theme.card2, in: Circle())
        }
    }

    private var isBarbell: Bool {
        if let equipment { return equipment == .barbell || equipment == .smith }
        let n = entry.exerciseName.lowercased()
        return n.contains("barre") || n.contains("squat") || n.contains("soulevé") || n == "développé couché"
    }

    private func rpeText(_ r: Double) -> String {
        switch r {
        case 10: return "échec"
        case 9.5: return "peut-être 1 de plus"
        case 9: return "1 en réserve"
        case 8.5: return "1–2 en réserve"
        case 8: return "2 en réserve"
        case 7.5: return "2–3 en réserve"
        case 7: return "3 en réserve"
        default: return "facile"
        }
    }

    private func generateWarmup() {
        let sorted = entry.sortedSets
        for s in sorted where s.isWarmup && !s.isDone { context.delete(s) }
        let working = sorted.filter { !$0.isWarmup }
        let work = working.first?.weight ?? 0
        guard work > 0 else { return }
        let plan = Calculators.warmup(workWeight: work, bar: isBarbell ? 20 : 0)
        let shift = plan.count
        for s in working { s.order += shift }
        for (i, w) in plan.enumerated() {
            entry.sets.append(SetEntry(order: i, weight: w.0, reps: w.1, isWarmup: true))
        }
        try? context.save()
    }

    private func addSet(warmup: Bool) {
        let sorted = entry.sortedSets
        let last = sorted.last { $0.isWarmup == warmup } ?? sorted.last
        let order = (sorted.map(\.order).max() ?? -1) + 1
        let new = SetEntry(order: order, weight: last?.weight ?? 0, reps: last?.reps ?? 10, isWarmup: warmup)
        if warmup {
            for s in sorted { s.order += 1 }
            new.order = 0
            new.weight = ((sorted.first { !$0.isWarmup }?.weight ?? 0) * 0.5).rounded()
        }
        entry.sets.append(new)
        try? context.save()
    }
}

struct SetRow: View {
    @Bindable var set: SetEntry
    let label: String
    let previous: SetEntry?
    let tracking: Tracking
    var onDone: () -> Void
    var exerciseName: String = ""
    @State private var hold = HoldTimer.shared

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.subheadline.bold())
                .frame(width: 38, height: 34)
                .background(set.isWarmup ? Color.yellow.opacity(0.18) : Theme.card2, in: RoundedRectangle(cornerRadius: 9))
                .foregroundStyle(set.isWarmup ? .yellow : .primary)
                .overlay(alignment: .bottomTrailing) {
                    if let r = set.rpe {
                        Text(Fmt.num(r))
                            .font(.system(size: 8, weight: .heavy))
                            .padding(.horizontal, 3).padding(.vertical, 1)
                            .background(Theme.accent, in: Capsule())
                            .foregroundStyle(.black)
                            .offset(x: 4, y: 4)
                    }
                }

            Button {
                if let p = previous {
                    set.weight = p.weight
                    set.reps = p.reps
                }
            } label: {
                Text(previous.map { Stats.setText($0, tracking) } ?? "—")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 64)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .buttonStyle(.plain)

            if tracking.showsValue {
                field(TextField("0", value: $set.weight, format: .number).keyboardType(.decimalPad))
            }
            field(TextField("0", value: $set.reps, format: .number).keyboardType(.numberPad))

            if tracking == .time && !set.isDone {
                Button {
                    hideKeyboard()
                    if hold.isTiming(set) {
                        hold.stopAndSave()
                    } else {
                        hold.start(set: set, target: set.reps, exercise: exerciseName, onDone: onDone)
                    }
                } label: {
                    Image(systemName: hold.isTiming(set) ? "stop.fill" : "play.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(.black)
                        .frame(width: 34, height: 34)
                        .background(Theme.gradient, in: RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .disabled(hold.isActive && !hold.isTiming(set))
                .opacity(hold.isActive && !hold.isTiming(set) ? 0.4 : 1)
            }

            Button {
                withAnimation(.snappy) { set.isDone.toggle() }
                if set.isDone {
                    hideKeyboard()
                    onDone()
                }
            } label: {
                Image(systemName: "checkmark")
                    .font(.headline)
                    .foregroundStyle(set.isDone ? .black : .secondary)
                    .frame(width: 40, height: 34)
                    .background(set.isDone ? AnyShapeStyle(Theme.good) : AnyShapeStyle(Theme.card2), in: RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
        }
        .padding(4)
        .background(set.isDone ? Theme.good.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: 12))
    }

    private func field<V: View>(_ v: V) -> some View {
        v
            .multilineTextAlignment(.center)
            .font(.body.bold().monospacedDigit())
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .background(Theme.card2, in: RoundedRectangle(cornerRadius: 9))
    }
}

// MARK: - Picker

struct ExercisePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var search = ""
    @State private var muscle: MuscleGroup?
    @State private var selected: [UUID] = []
    @State private var showNew = false
    var onPick: ([Exercise]) -> Void

    private var filtered: [Exercise] {
        exercises.filter { e in
            (muscle == nil || e.muscle == muscle) &&
            (search.isEmpty || e.name.localizedStandardContains(search))
        }
        .sorted { ($0.isFavorite ? 0 : 1, $0.name) < ($1.isFavorite ? 0 : 1, $1.name) }
    }

    private func toggleSelection(_ id: UUID) {
        if let i = selected.firstIndex(of: id) {
            selected.remove(at: i)
        } else {
            selected.append(id)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    MuscleFilterBar(selection: $muscle)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                ForEach(filtered) { e in
                    Button {
                        toggleSelection(e.uuid)
                    } label: {
                        HStack(spacing: 12) {
                            ExerciseIcon(name: e.name, muscle: e.muscle, size: 38)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 4) {
                                    Text(e.name).foregroundStyle(.primary)
                                    if e.isFavorite { Image(systemName: "star.fill").font(.caption2).foregroundStyle(.yellow) }
                                }
                                Text("\(e.muscleRaw) · \(e.equipmentRaw)").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let i = selected.firstIndex(of: e.uuid) {
                                Text("\(i + 1)").font(.caption.bold()).foregroundStyle(.black)
                                    .frame(width: 26, height: 26).background(Theme.accent, in: Circle())
                            } else {
                                Circle().stroke(Theme.card2, lineWidth: 2).frame(width: 26, height: 26)
                            }
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .screenBackground()
            .searchable(text: $search, prompt: "Rechercher un exercice")
            .navigationTitle("Exercices")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter (\(selected.count))") {
                        let picked = selected.compactMap { id in exercises.first { $0.uuid == id } }
                        onPick(picked)
                        dismiss()
                    }
                    .bold()
                    .disabled(selected.isEmpty)
                }
                ToolbarItem(placement: .bottomBar) {
                    Button { showNew = true } label: { Label("Créer un exercice", systemImage: "plus") }
                }
            }
            .sheet(isPresented: $showNew) { ExerciseEditView(exercise: nil) }
        }
    }
}

struct MuscleFilterBar: View {
    @Binding var selection: MuscleGroup?
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Tous", color: Theme.accent, selected: selection == nil) { selection = nil }
                ForEach(MuscleGroup.allCases) { m in
                    chip(m.rawValue, color: Theme.muscle(m), selected: selection == m) { selection = (selection == m ? nil : m) }
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
        }
    }

    private func chip(_ title: String, color: Color, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.bold())
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(selected ? color : Theme.card2, in: Capsule())
                .foregroundStyle(selected ? Color.black : Color.primary)
        }
        .buttonStyle(.plain)
    }
}
