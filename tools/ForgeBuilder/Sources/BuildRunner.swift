import Foundation
import AppKit

enum BuildPhase: String, CaseIterable, Identifiable {
    case checks, pull, generate, compile, package

    var id: String { rawValue }

    var label: String {
        switch self {
        case .checks: return "Vérifications"
        case .pull: return "Mise à jour (git pull)"
        case .generate: return "Projet Xcode"
        case .compile: return "Compilation"
        case .package: return "Création de l'IPA"
        }
    }
}

struct LogLine: Identifiable {
    enum Kind { case normal, step, error, success, muted }
    let id: Int
    let text: String
    let kind: Kind
}

/// Lance ios-build.sh et lit sa sortie en direct.
final class BuildRunner: ObservableObject {
    enum State: Equatable {
        case idle, running, succeeded, failed, cancelled
    }

    @Published var state: State = .idle
    @Published var lines: [LogLine] = []
    @Published var phase: BuildPhase?
    @Published var donePhases: Set<BuildPhase> = []
    @Published var currentTarget: String?
    @Published var errors: [String] = []
    @Published var warnings = 0
    @Published var ipaPath: String?
    @Published var logPath: String?
    @Published var startDate: Date?
    @Published var endDate: Date?

    private var process: Process?
    private var buffer = ""
    private var nextID = 0
    private var cancelRequested = false

    var isRunning: Bool { state == .running }

    // MARK: Lancement

    func start(project: String, outputDir: String, pull: Bool, clean: Bool) {
        guard !isRunning else { return }
        guard let script = Bundle.main.url(forResource: "ios-build", withExtension: "sh") else {
            reset()
            append("Script ios-build.sh introuvable dans l'app. Recompile Forge Builder avec build-builder.sh.", .error)
            state = .failed
            return
        }

        reset()
        state = .running
        startDate = Date()

        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [script.path, project]
        var env = ProcessInfo.processInfo.environment
        env["OUT_DIR"] = outputDir
        env["PULL"] = pull ? "1" : "0"
        env["CLEAN"] = clean ? "1" : "0"
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        p.environment = env
        p.currentDirectoryURL = URL(fileURLWithPath: project)

        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        let reader = pipe.fileHandleForReading

        reader.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            let text = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async { self?.consume(text) }
        }

        p.terminationHandler = { [weak self] proc in
            reader.readabilityHandler = nil
            let rest = reader.readDataToEndOfFile()
            let text = String(decoding: rest, as: UTF8.self)
            let status = proc.terminationStatus
            DispatchQueue.main.async {
                guard let self else { return }
                if !text.isEmpty { self.consume(text) }
                self.finish(status: status)
            }
        }

        do {
            try p.run()
            process = p
        } catch {
            append("Impossible de lancer le script : \(error.localizedDescription)", .error)
            state = .failed
            endDate = Date()
        }
    }

    func cancel() {
        guard let p = process, p.isRunning else { return }
        cancelRequested = true
        append("Annulation…", .muted)
        let pid = p.processIdentifier
        for child in Self.descendants(of: pid).reversed() {
            kill(child, SIGTERM)
        }
        p.terminate()
    }

    // MARK: Lecture de la sortie

    private func consume(_ text: String) {
        buffer += text
        while let range = buffer.range(of: "\n") {
            let line = String(buffer[buffer.startIndex..<range.lowerBound])
            buffer.removeSubrange(buffer.startIndex..<range.upperBound)
            handle(line)
        }
    }

    private func handle(_ raw: String) {
        let line = raw.trimmingCharacters(in: .whitespaces)
        guard !line.isEmpty else { return }

        if line.hasPrefix("##STEP ") {
            let key = String(line.dropFirst(7))
            if let current = phase { donePhases.insert(current) }
            phase = BuildPhase(rawValue: key)
            if let phase { append(phase.label, .step) }
        } else if line.hasPrefix("##ERR ") {
            let msg = String(line.dropFirst(6))
            let pretty = Self.prettyError(msg)
            if !errors.contains(pretty) {
                errors.append(pretty)
                append(pretty, .error)
            }
        } else if line.hasPrefix("##FAIL ") {
            let msg = String(line.dropFirst(7))
            if !errors.contains(msg) { errors.append(msg) }
            append(msg, .error)
        } else if line.hasPrefix("##TARGET ") {
            let t = String(line.dropFirst(9))
            currentTarget = t
            append("Cible \(t)", .muted)
        } else if line.hasPrefix("##WARN ") {
            warnings = Int(line.dropFirst(7)) ?? 0
        } else if line.hasPrefix("##LOG ") {
            logPath = String(line.dropFirst(6))
        } else if line.hasPrefix("##IPA ") {
            ipaPath = String(line.dropFirst(6))
        } else if line.hasPrefix("** BUILD SUCCEEDED") {
            append("Compilation réussie", .success)
        } else if line.hasPrefix("** BUILD FAILED") {
            append("Compilation échouée", .error)
        } else if line.hasPrefix("IPA prête") {
            append(line, .success)
        } else {
            append(line, .normal)
        }
    }

    private func finish(status: Int32) {
        endDate = Date()
        process = nil
        if cancelRequested {
            state = .cancelled
            append("Compilation annulée", .muted)
        } else if status == 0, ipaPath != nil {
            if let current = phase { donePhases.insert(current) }
            phase = nil
            state = .succeeded
        } else {
            state = .failed
            if errors.isEmpty { append("Le script s'est arrêté (code \(status)).", .error) }
        }
    }

    private func append(_ text: String, _ kind: LogLine.Kind) {
        lines.append(LogLine(id: nextID, text: text, kind: kind))
        nextID += 1
        if lines.count > 5000 { lines.removeFirst(1000) }
    }

    private func reset() {
        lines = []
        phase = nil
        donePhases = []
        currentTarget = nil
        errors = []
        warnings = 0
        ipaPath = nil
        logPath = nil
        startDate = nil
        endDate = nil
        buffer = ""
        cancelRequested = false
    }

    // MARK: Utilitaires

    /// "/chemin/Fichier.swift:12:5: error: message" → "Fichier.swift:12 — message"
    static func prettyError(_ raw: String) -> String {
        guard let r = raw.range(of: ": error: ") else {
            return raw.replacingOccurrences(of: "error: ", with: "")
        }
        let location = String(raw[raw.startIndex..<r.lowerBound])
        let message = String(raw[r.upperBound...])
        let parts = location.split(separator: ":")
        guard let first = parts.first else { return message }
        let file = URL(fileURLWithPath: String(first)).lastPathComponent
        if parts.count > 1 {
            return "\(file):\(parts[1]) — \(message)"
        }
        return "\(file) — \(message)"
    }

    static func descendants(of pid: Int32) -> [Int32] {
        let out = Shell.run("/usr/bin/pgrep", ["-P", String(pid)])
        let kids = out.split(whereSeparator: \.isNewline).compactMap { Int32($0) }
        return kids + kids.flatMap { descendants(of: $0) }
    }
}

enum Shell {
    /// Lance une commande et renvoie sa sortie (stdout + stderr).
    @discardableResult
    static func run(_ path: String, _ args: [String], in directory: String? = nil) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        p.environment = env
        if let directory { p.currentDirectoryURL = URL(fileURLWithPath: directory) }
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        do { try p.run() } catch { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Infos sur le Mac et les outils installés.
final class MacInfo: ObservableObject {
    @Published var chip = ""
    @Published var macOS = ""
    @Published var xcode = "…"
    @Published var xcodeOK = true
    @Published var xcodegen = "…"
    @Published var xcodegenOK = true

    var binaryArch: String {
        #if arch(arm64)
        return "arm64"
        #else
        return "x86_64"
        #endif
    }

    func load() {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        macOS = "macOS \(v.majorVersion).\(v.minorVersion)"
        DispatchQueue.global(qos: .userInitiated).async {
            let translated = Shell.run("/usr/sbin/sysctl", ["-n", "sysctl.proc_translated"]) == "1"
            let arm = Shell.run("/usr/sbin/sysctl", ["-n", "hw.optional.arm64"]) == "1" || translated
            let chip = arm ? "Apple Silicon" : "Intel"

            var xcode = Shell.run("/usr/bin/xcodebuild", ["-version"])
                .split(whereSeparator: \.isNewline).first.map { String($0) } ?? ""
            if !xcode.hasPrefix("Xcode") {
                // xcode-select pointe peut-être sur les Command Line Tools
                if let app = (try? FileManager.default.contentsOfDirectory(atPath: "/Applications"))?
                    .filter({ $0.hasPrefix("Xcode") && $0.hasSuffix(".app") }).sorted().first {
                    xcode = Shell.run("/Applications/\(app)/Contents/Developer/usr/bin/xcodebuild", ["-version"])
                        .split(whereSeparator: \.isNewline).first.map { String($0) } ?? ""
                }
            }
            let xcodeOK = xcode.hasPrefix("Xcode")

            let gen = Shell.run("/usr/bin/env", ["xcodegen", "--version"])
            let genOK = gen.lowercased().contains("version")
            let genText = genOK ? "XcodeGen " + (gen.split(separator: " ").last.map { String($0) } ?? "") : "XcodeGen absent"

            DispatchQueue.main.async {
                self.chip = chip
                self.xcode = xcodeOK ? xcode : "Xcode introuvable"
                self.xcodeOK = xcodeOK
                self.xcodegen = genText
                self.xcodegenOK = genOK
            }
        }
    }
}
