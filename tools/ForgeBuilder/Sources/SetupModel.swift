import Foundation
import AppKit

/// Vérifie et installe tout ce qu'il faut pour compiler, sans Terminal.
final class SetupModel: ObservableObject {
    enum Status: Equatable {
        case checking
        case ok(String)
        case missing(String)
        case working(String)

        var isOK: Bool { if case .ok = self { return true } else { return false } }
        var isWorking: Bool { if case .working = self { return true } else { return false } }
        var text: String {
            switch self {
            case .checking: return "Vérification…"
            case .ok(let t), .missing(let t), .working(let t): return t
            }
        }
    }

    @Published var xcode: Status = .checking
    @Published var license: Status = .checking
    @Published var iosPlatform: Status = .checking
    @Published var xcodegen: Status = .checking
    @Published var git: Status = .checking
    @Published var clone: Status = .ok("")
    @Published var lastError: String?

    var ready: Bool { xcode.isOK && license.isOK && iosPlatform.isOK && xcodegen.isOK && git.isOK }

    // MARK: Emplacements

    static var supportDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("ForgeBuilder", isDirectory: true)
    }

    static var bundledXcodeGen: URL {
        supportDir.appendingPathComponent("xcodegen/bin/xcodegen")
    }

    /// Dossier Developer de Xcode, même si xcode-select pointe sur les Command Line Tools.
    static var developerDir: String? {
        let selected = Shell.run("/usr/bin/xcode-select", ["-p"])
        if !selected.isEmpty, !selected.contains("CommandLineTools"),
           FileManager.default.fileExists(atPath: selected + "/usr/bin/xcodebuild") {
            return selected
        }
        let apps = ((try? FileManager.default.contentsOfDirectory(atPath: "/Applications")) ?? [])
            .filter { $0.hasPrefix("Xcode") && $0.hasSuffix(".app") }
            .sorted()
        for app in apps {
            let dev = "/Applications/\(app)/Contents/Developer"
            if FileManager.default.fileExists(atPath: dev + "/usr/bin/xcodebuild") { return dev }
        }
        return nil
    }

    static var toolEnvironment: [String: String] {
        var env: [String: String] = [:]
        if let dev = developerDir { env["DEVELOPER_DIR"] = dev }
        env["GIT_TERMINAL_PROMPT"] = "0"
        return env
    }

    // MARK: Vérification

    func refresh() {
        xcode = .checking
        license = .checking
        iosPlatform = .checking
        xcodegen = .checking
        git = .checking

        DispatchQueue.global(qos: .userInitiated).async {
            let env = Self.toolEnvironment
            var xcodeS: Status
            var licenseS: Status
            var iosS: Status
            var gitS: Status

            if Self.developerDir == nil {
                xcodeS = .missing("Xcode n'est pas installé")
                licenseS = .missing("Nécessite Xcode")
                iosS = .missing("Nécessite Xcode")
                gitS = .missing("Nécessite Xcode")
            } else {
                let version = Shell.run("/usr/bin/xcodebuild", ["-version"], env: env)
                let firstLine = version.split(whereSeparator: \.isNewline).first.map { String($0) } ?? ""
                if version.lowercased().contains("license") || version.lowercased().contains("agree") {
                    xcodeS = .ok("Xcode installé")
                    licenseS = .missing("Licence à accepter")
                    iosS = .missing("Accepte d'abord la licence")
                } else if firstLine.hasPrefix("Xcode") {
                    let major = Int(firstLine.split(separator: " ").dropFirst().first?.split(separator: ".").first ?? "") ?? 0
                    xcodeS = major >= 15 ? .ok(firstLine) : .missing("\(firstLine) : il faut Xcode 15+")
                    let firstLaunch = Shell.status("/usr/bin/xcodebuild", ["-checkFirstLaunchStatus"], env: env)
                    licenseS = firstLaunch == 0 ? .ok("Licence acceptée") : .missing("Premier lancement à terminer")
                    let sdks = Shell.run("/usr/bin/xcodebuild", ["-showsdks"], env: env)
                    iosS = sdks.contains("iphoneos") ? .ok("SDK iOS présent") : .missing("Plateforme iOS à télécharger")
                } else {
                    xcodeS = .missing("Xcode ne répond pas : ouvre-le une fois")
                    licenseS = .missing("—")
                    iosS = .missing("—")
                }
                let g = Shell.run("/usr/bin/git", ["--version"], env: env)
                gitS = g.hasPrefix("git version") ? .ok(g.replacingOccurrences(of: "git version", with: "Git")) : .missing("Git indisponible")
            }

            let genS: Status = {
                let candidates = [Self.bundledXcodeGen.path, "/opt/homebrew/bin/xcodegen", "/usr/local/bin/xcodegen"]
                for c in candidates where FileManager.default.isExecutableFile(atPath: c) {
                    let v = Shell.run(c, ["--version"])
                    if v.lowercased().contains("version") {
                        return .ok("XcodeGen " + (v.split(separator: " ").last.map { String($0) } ?? ""))
                    }
                }
                return .missing("XcodeGen à installer")
            }()

            DispatchQueue.main.async {
                self.xcode = xcodeS
                self.license = licenseS
                self.iosPlatform = iosS
                self.git = gitS
                self.xcodegen = genS
            }
        }
    }

    // MARK: Actions

    func openXcodeInAppStore() {
        if let url = URL(string: "macappstore://apps.apple.com/app/id497799835") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Accepte la licence et termine le premier lancement (demande le mot de passe du Mac).
    func acceptLicense() {
        guard let dev = Self.developerDir else { return }
        license = .working("Saisis ton mot de passe Mac…")
        let cmd = "DEVELOPER_DIR='\(dev)' /usr/bin/xcodebuild -license accept && DEVELOPER_DIR='\(dev)' /usr/bin/xcodebuild -runFirstLaunch"
        let script = "do shell script \"\(cmd)\" with administrator privileges"
        DispatchQueue.global(qos: .userInitiated).async {
            let out = Shell.run("/usr/bin/osascript", ["-e", script])
            DispatchQueue.main.async {
                if out.contains("User canceled") || out.contains("-128") {
                    self.license = .missing("Annulé")
                } else if out.lowercased().contains("error") {
                    self.lastError = out
                }
                self.refresh()
            }
        }
    }

    /// Télécharge la plateforme iOS de Xcode (plusieurs Go).
    func downloadIOSPlatform() {
        iosPlatform = .working("Démarrage du téléchargement…")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/xcodebuild")
        p.arguments = ["-downloadPlatform", "iOS"]
        var env = ProcessInfo.processInfo.environment
        Self.toolEnvironment.forEach { env[$0.key] = $0.value }
        p.environment = env
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] h in
            let data = h.availableData
            guard !data.isEmpty else { return }
            let text = String(decoding: data, as: UTF8.self)
            let last = text.split(whereSeparator: { $0 == "\n" || $0 == "\r" })
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .last { !$0.isEmpty }
            if let last {
                DispatchQueue.main.async { self?.iosPlatform = .working(String(last.prefix(70))) }
            }
        }
        p.terminationHandler = { [weak self] proc in
            pipe.fileHandleForReading.readabilityHandler = nil
            DispatchQueue.main.async {
                if proc.terminationStatus != 0 {
                    self?.lastError = "Le téléchargement d'iOS a échoué. Tu peux aussi le faire dans Xcode → Réglages → Composants."
                }
                self?.refresh()
            }
        }
        do { try p.run() } catch {
            iosPlatform = .missing("Impossible de lancer le téléchargement")
        }
    }

    /// Télécharge XcodeGen depuis GitHub (sans Homebrew) dans Application Support.
    /// XcodeGen 2.48+ exige macOS 14 : sur macOS 12–13 on prend la 2.47.0, avec une version plus ancienne en secours.
    func installXcodeGen() {
        xcodegen = .working("Téléchargement…")
        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        let versions = (major >= 14 ? ["latest"] : []) + ["2.47.0", "2.44.1"]

        DispatchQueue.global(qos: .userInitiated).async {
            var lastMessage = ""
            for v in versions {
                let label = v == "latest" ? "dernière version" : v
                DispatchQueue.main.async { self.xcodegen = .working("Téléchargement de XcodeGen \(label)…") }
                let result = Self.installXcodeGenVersion(v)
                if result.ok {
                    DispatchQueue.main.async { self.refresh() }
                    return
                }
                lastMessage = "XcodeGen \(label) : \(result.message)"
            }
            DispatchQueue.main.async {
                self.xcodegen = .missing("Installation impossible")
                self.lastError = lastMessage
            }
        }
    }

    /// Installe une version précise et vérifie qu'elle se lance sur ce Mac.
    private static func installXcodeGenVersion(_ version: String) -> (ok: Bool, message: String) {
        let fm = FileManager.default
        let urlString = version == "latest"
            ? "https://github.com/yonaskolb/XcodeGen/releases/latest/download/xcodegen.zip"
            : "https://github.com/yonaskolb/XcodeGen/releases/download/\(version)/xcodegen.zip"
        guard let url = URL(string: urlString) else { return (false, "URL invalide") }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            return (false, "téléchargement impossible (\(error.localizedDescription))")
        }
        guard data.count > 100_000 else { return (false, "fichier téléchargé invalide") }

        let zip = fm.temporaryDirectory.appendingPathComponent("xcodegen-\(UUID().uuidString).zip")
        do { try data.write(to: zip) } catch { return (false, "écriture impossible") }
        defer { try? fm.removeItem(at: zip) }

        let dest = supportDir
        try? fm.removeItem(at: dest.appendingPathComponent("xcodegen"))
        try? fm.createDirectory(at: dest, withIntermediateDirectories: true)
        Shell.run("/usr/bin/ditto", ["-x", "-k", zip.path, dest.path])

        var binary = bundledXcodeGen
        if !fm.fileExists(atPath: binary.path),
           let found = fm.enumerator(atPath: dest.path)?.compactMap({ $0 as? String }).first(where: { $0.hasSuffix("bin/xcodegen") }) {
            binary = dest.appendingPathComponent(found)
        }
        guard fm.fileExists(atPath: binary.path) else { return (false, "archive inattendue") }
        Shell.run("/bin/chmod", ["+x", binary.path])
        Shell.run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", dest.path])

        let out = Shell.run(binary.path, ["--version"])
        if out.lowercased().contains("version") { return (true, out) }
        try? fm.removeItem(at: dest.appendingPathComponent("xcodegen"))
        return (false, out.isEmpty ? "ne se lance pas sur ce Mac" : String(out.prefix(300)))
    }

    /// Clone un repo GitHub public. Renvoie le dossier cloné via completion.
    func cloneRepo(_ input: String, into parent: String, completion: @escaping (String?) -> Void) {
        var spec = input.trimmingCharacters(in: .whitespacesAndNewlines)
        spec = spec.replacingOccurrences(of: "https://github.com/", with: "")
            .replacingOccurrences(of: "http://github.com/", with: "")
            .replacingOccurrences(of: "github.com/", with: "")
        if spec.hasSuffix(".git") { spec = String(spec.dropLast(4)) }
        while spec.hasSuffix("/") { spec = String(spec.dropLast()) }
        let parts = spec.split(separator: "/")
        guard parts.count == 2 else {
            clone = .missing("Écris propriétaire/repo, par ex. optimisxd/Forge")
            completion(nil)
            return
        }
        let repoName = String(parts[1])
        let target = (parent as NSString).appendingPathComponent(repoName)
        if FileManager.default.fileExists(atPath: (target as NSString).appendingPathComponent("project.yml")) {
            clone = .ok("Déjà présent : \(repoName)")
            completion(target)
            return
        }
        if FileManager.default.fileExists(atPath: target) {
            clone = .missing("Le dossier \(repoName) existe déjà et n'est pas un projet")
            completion(nil)
            return
        }

        clone = .working("Clonage de \(spec)…")
        DispatchQueue.global(qos: .userInitiated).async {
            try? FileManager.default.createDirectory(atPath: parent, withIntermediateDirectories: true)
            let url = "https://github.com/\(spec).git"
            let out = Shell.run("/usr/bin/git", ["clone", url, target], env: Self.toolEnvironment)
            let ok = FileManager.default.fileExists(atPath: (target as NSString).appendingPathComponent(".git"))
            DispatchQueue.main.async {
                if ok {
                    self.clone = .ok("Cloné dans \((target as NSString).abbreviatingWithTildeInPath)")
                    completion(target)
                } else {
                    let reason = out.contains("not found") || out.contains("Authentication")
                        ? "Repo introuvable ou privé"
                        : "Clonage impossible"
                    self.clone = .missing(reason)
                    self.lastError = out
                    completion(nil)
                }
            }
        }
    }
}
