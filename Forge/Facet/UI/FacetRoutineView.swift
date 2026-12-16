import SwiftUI
import UIKit

struct FacetRoutineView: View {
    @Environment(FacetRoutineStore.self) private var routine
    @State private var newTitle = ""
    @State private var newMoment: FacetRoutineItem.Moment = .day
    @State private var showReset = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    header
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }

                ForEach(FacetRoutineItem.Moment.allCases) { moment in
                    let items = routine.items.filter { $0.moment == moment }
                    if !items.isEmpty {
                        Section {
                            ForEach(items) { item in
                                itemRow(item)
                                    .listRowBackground(FacetTheme.card)
                                    .swipeActions {
                                        Button(role: .destructive) {
                                            routine.remove(item)
                                        } label: {
                                            Label("Retirer", systemImage: "trash")
                                        }
                                    }
                            }
                        } header: {
                            Label(moment.label, systemImage: moment.icon)
                        }
                    }
                }

                Section("Ajouter une habitude") {
                    TextField("Ex. : 10 min de marche", text: $newTitle)
                        .listRowBackground(FacetTheme.card)
                    Picker("Moment", selection: $newMoment) {
                        ForEach(FacetRoutineItem.Moment.allCases) { m in
                            Text(m.label).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(FacetTheme.card)
                    Button {
                        routine.add(title: newTitle, moment: newMoment)
                        newTitle = ""
                    } label: {
                        Label("Ajouter", systemImage: "plus.circle.fill")
                    }
                    .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                    .listRowBackground(FacetTheme.card)
                }

                Section("Rappels") {
                    Toggle("Rappel quotidien", isOn: Binding(
                        get: { routine.remindersOn },
                        set: { routine.setReminders(on: $0) }))
                        .listRowBackground(FacetTheme.card)
                    if routine.remindersOn {
                        DatePicker("Heure", selection: Binding(
                            get: { reminderDate },
                            set: { d in
                                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                                routine.setReminderTime(hour: c.hour ?? 8, minute: c.minute ?? 0)
                            }), displayedComponents: .hourAndMinute)
                            .listRowBackground(FacetTheme.card)
                    }
                    Toggle("Rappel de scan le dimanche", isOn: Binding(
                        get: { routine.weeklyScanReminder },
                        set: { routine.setWeeklyScanReminder($0) }))
                        .listRowBackground(FacetTheme.card)
                }

                Section {
                    Button("Remettre la routine par défaut", role: .destructive) {
                        showReset = true
                    }
                    .listRowBackground(FacetTheme.card)
                }
            }
            .scrollContentBackground(.hidden)
            .facetBackground()
            .navigationTitle("Routine")
            .toolbar { ToolbarItem(placement: .topBarLeading) { FacetCloseButton() } }
            .tint(FacetTheme.cyan)
            .confirmationDialog("Remettre la routine par défaut ?", isPresented: $showReset, titleVisibility: .visible) {
                Button("Remettre par défaut", role: .destructive) { routine.resetToDefault() }
            }
        }
    }

    private var reminderDate: Date {
        var c = DateComponents()
        c.hour = routine.reminderHour
        c.minute = routine.reminderMinute
        return Calendar.current.date(from: c) ?? Date()
    }

    private var header: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: max(0.001, routine.todayProgress))
                    .stroke(FacetTheme.accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(duration: 0.4), value: routine.todayProgress)
                Text("\(Int(routine.todayProgress * 100))%")
                    .font(.headline.weight(.heavy))
            }
            .frame(width: 84, height: 84)

            VStack(alignment: .leading, spacing: 6) {
                Text("Aujourd'hui")
                    .font(.title3.weight(.bold))
                HStack(spacing: 6) {
                    Text("🔥")
                    Text(routine.streak == 0 ? "Pas encore de série" : "\(routine.streak) jour\(routine.streak > 1 ? "s" : "") d'affilée")
                        .font(.subheadline.weight(.semibold))
                }
                Text("Une journée compte si tu fais au moins 70 % de ta routine.")
                    .font(.caption)
                    .foregroundStyle(FacetTheme.textDim)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(FacetTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .foregroundStyle(.white)
    }

    private func itemRow(_ item: FacetRoutineItem) -> some View {
        let done = routine.isDone(item)
        return Button {
            withAnimation(.snappy) { routine.toggle(item) }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(done ? FacetTheme.cyan : FacetTheme.textDim)
                Image(systemName: item.icon)
                    .frame(width: 24)
                    .foregroundStyle(FacetTheme.textDim)
                Text(item.title)
                    .strikethrough(done, color: FacetTheme.textDim)
                    .foregroundStyle(done ? FacetTheme.textDim : Color.white)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
