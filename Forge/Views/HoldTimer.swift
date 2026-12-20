import SwiftUI
import UIKit
import Observation
import AudioToolbox

/// Minuteur des exercices chronométrés (planche, gainage…) : décompte de 3 s puis chrono.
@Observable
final class HoldTimer {
    static let shared = HoldTimer()
    static let prepSeconds: TimeInterval = 3

    enum Phase: Equatable {
        case idle
        case prep(until: Date)
        case running(start: Date)
    }

    private(set) var phase: Phase = .idle
    private(set) var target = 0
    private(set) var exercise = ""
    private var set: SetEntry?
    private var onDone: (() -> Void)?
    private var targetAnnounced = false

    var isActive: Bool { phase != .idle }

    func isTiming(_ s: SetEntry) -> Bool { isActive && set?.id == s.id }

    /// Début réel du chrono (après le décompte)
    var startDate: Date? {
        switch phase {
        case .idle: return nil
        case .prep(let until): return until
        case .running(let start): return start
        }
    }

    func start(set: SetEntry, target: Int, exercise: String, onDone: @escaping () -> Void) {
        self.set = set
        self.target = max(0, target)
        self.exercise = exercise
        self.onDone = onDone
        targetAnnounced = false
        let until = Date.now.addingTimeInterval(Self.prepSeconds)
        phase = .prep(until: until)
        NotificationManager.shared.cancelRest()
        if self.target > 0 {
            NotificationManager.shared.scheduleHold(seconds: Int(Self.prepSeconds) + self.target, exercise: exercise)
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    /// Appelé chaque seconde par l'écran de séance : fin du décompte, temps cible atteint.
    func tick(_ now: Date) {
        switch phase {
        case .prep(let until) where now >= until:
            phase = .running(start: until)
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            AudioServicesPlaySystemSound(1057)
        case .running(let start):
            if target > 0, !targetAnnounced, now.timeIntervalSince(start) >= TimeInterval(target) {
                targetAnnounced = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                AudioServicesPlaySystemSound(1025)
            }
        default:
            break
        }
    }

    func elapsed(at now: Date) -> TimeInterval {
        if case .running(let start) = phase { return max(0, now.timeIntervalSince(start)) }
        return 0
    }

    func prepRemaining(at now: Date) -> Int {
        if case .prep(let until) = phase { return max(1, Int(ceil(until.timeIntervalSince(now)))) }
        return 0
    }

    /// Arrête et valide la série avec le temps réellement tenu.
    func stopAndSave() {
        let secs = Int(elapsed(at: .now).rounded())
        let s = set
        let done = onDone
        reset()
        guard let s else { return }
        if secs > 0 { s.reps = secs }
        withAnimation(.snappy) { s.isDone = true }
        done?()
    }

    func cancel() {
        reset()
    }

    private func reset() {
        phase = .idle
        set = nil
        onDone = nil
        NotificationManager.shared.cancelHold()
    }
}

/// Barre du minuteur, affichée en bas de l'écran de séance.
struct HoldTimerBar: View {
    @State private var timer = HoldTimer.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { context in
            let now = context.date
            let elapsed = timer.elapsed(at: now)
            let target = Double(timer.target)
            let prep = timer.prepRemaining(at: now)
            VStack(spacing: 12) {
                HStack {
                    Label(timer.exercise, systemImage: "stopwatch.fill")
                        .font(.subheadline.bold())
                        .lineLimit(1)
                    Spacer()
                    if timer.target > 0 {
                        Text("Objectif \(timer.target) s")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 16) {
                    ZStack {
                        Circle().stroke(Theme.card2, lineWidth: 7)
                        Circle()
                            .trim(from: 0, to: target > 0 ? min(1, elapsed / target) : 0)
                            .stroke(elapsed >= target && target > 0 ? AnyShapeStyle(Theme.good) : AnyShapeStyle(Theme.gradient),
                                    style: StrokeStyle(lineWidth: 7, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        if prep > 0 {
                            Text("\(prep)")
                                .font(.system(size: 34, weight: .heavy, design: .rounded))
                                .foregroundStyle(Theme.accent2)
                        } else {
                            Image(systemName: elapsed >= target && target > 0 ? "checkmark" : "flame.fill")
                                .font(.title3.bold())
                                .foregroundStyle(elapsed >= target && target > 0 ? Theme.good : Theme.accent)
                        }
                    }
                    .frame(width: 74, height: 74)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(prep > 0 ? "Prépare-toi…" : (elapsed >= target && target > 0 ? "Objectif atteint, continue !" : "Tiens bon"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(Fmt.clock(elapsed))
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    Spacer()
                }
                HStack(spacing: 10) {
                    Button {
                        timer.cancel()
                    } label: {
                        Text("Annuler").bold().frame(maxWidth: .infinity).frame(height: 44)
                            .background(Theme.card2, in: Capsule())
                    }
                    Button {
                        timer.stopAndSave()
                    } label: {
                        Label("Stop et valider", systemImage: "checkmark")
                            .bold().frame(maxWidth: .infinity).frame(height: 44)
                            .background(Theme.gradient, in: Capsule())
                            .foregroundStyle(.black)
                    }
                    .disabled(prep > 0)
                    .opacity(prep > 0 ? 0.5 : 1)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal, 10)
        .padding(.bottom, 4)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
