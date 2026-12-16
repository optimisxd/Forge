import SwiftUI
import AppKit

struct ContentView: View {
    @StateObject private var runner = BuildRunner()
    @StateObject private var mac = MacInfo()
    @StateObject private var setup = SetupModel()

    @AppStorage("projectPath") private var projectPath = ""
    @AppStorage("outputPath") private var outputPath = (NSHomeDirectory() as NSString).appendingPathComponent("Desktop")
    @AppStorage("pull") private var pull = true
    @AppStorage("clean") private var clean = false

    @State private var projectName: String?
    @State private var lastCommit = ""
    @State private var errorsOnly = false
    @State private var cloneInput = "optimisxd/Forge"
    @AppStorage("cloneParent") private var cloneParent = (NSHomeDirectory() as NSString).appendingPathComponent("Developer")

    var body: some View {
        HStack(spacing: 0) {
            ScrollView {
                sidebar
                    .padding(20)
            }
            .frame(width: 340)
            .background(Palette.panel)

            Rectangle().fill(Palette.stroke).frame(width: 1)

            logPanel
        }
        .background(Palette.bg)
        .foregroundColor(.white)
        .onAppear {
            mac.load()
            setup.refresh()
            refreshProject()
        }
        .alert("Problème", isPresented: Binding(get: { setup.lastError != nil }, set: { if !$0 { setup.lastError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(setup.lastError ?? "")
        }
        .onChange(of: projectPath) { _ in refreshProject() }
        .onChange(of: runner.state) { newState in
            if newState == .succeeded || newState == .failed { refreshProject() }
        }
    }

    // MARK: - Colonne de gauche

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            macCard
            setupCard
            projectCard
            outputCard
            optionsCard
            buildButton
            if runner.state != .idle { phasesCard }
            resultCard
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "hammer.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.black)
                .frame(width: 42, height: 42)
                .background(Palette.gradient, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("Forge Builder").font(.title2.weight(.bold))
                Text("Compile tes apps iOS sur ce Mac").font(.callout).foregroundColor(Palette.dim)
            }
        }
    }

    private var macCard: some View {
        card {
            HStack(spacing: 8) {
                badge(mac.chip.isEmpty ? "…" : mac.chip, icon: "cpu", ok: true)
                badge(mac.macOS, icon: "desktopcomputer", ok: true)
            }
            Text("App native \(mac.binaryArch) · universelle ARM + Intel")
                .font(.caption2)
                .foregroundColor(Palette.dim)
        }
    }

    // MARK: Configuration

    @ViewBuilder
    private var setupCard: some View {
        if setup.ready {
            card {
                HStack {
                    Label("Tout est prêt pour compiler", systemImage: "checkmark.seal.fill")
                        .font(.callout.weight(.semibold))
                        .foregroundColor(Palette.good)
                    Spacer()
                    Button {
                        setup.refresh()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(Palette.dim)
                    .help("Revérifier")
                }
                Text("\(setup.xcode.text) · \(setup.xcodegen.text)")
                    .font(.caption)
                    .foregroundColor(Palette.dim)
            }
        } else {
            card {
                HStack {
                    sectionTitle("Configuration", icon: "wrench.and.screwdriver")
                    Spacer()
                    Button {
                        setup.refresh()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(Palette.dim)
                    .help("Revérifier")
                }
                setupRow("Xcode", setup.xcode, action: "App Store") { setup.openXcodeInAppStore() }
                setupRow("Licence Xcode", setup.license, action: "Accepter", enabled: setup.xcode.isOK) { setup.acceptLicense() }
                setupRow("Plateforme iOS", setup.iosPlatform, action: "Télécharger", enabled: setup.license.isOK) { setup.downloadIOSPlatform() }
                setupRow("XcodeGen", setup.xcodegen, action: "Installer") { setup.installXcodeGen() }
                setupRow("Git", setup.git, action: nil) {}
                if case .missing = setup.xcode {
                    Text("Installe Xcode depuis l'App Store (gratuit, ~10 Go), ouvre-le une fois, puis clique sur ↻.")
                        .font(.caption)
                        .foregroundColor(Palette.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func setupRow(_ title: String, _ status: SetupModel.Status, action: String?, enabled: Bool = true, perform: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Group {
                switch status {
                case .ok: Image(systemName: "checkmark.circle.fill").foregroundColor(Palette.good)
                case .missing: Image(systemName: "exclamationmark.circle.fill").foregroundColor(Palette.accent)
                case .checking, .working: ProgressView().controlSize(.small)
                }
            }
            .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.callout.weight(.medium))
                Text(status.text)
                    .font(.caption)
                    .foregroundColor(Palette.dim)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            if case .missing = status, let action {
                Button(action, action: perform)
                    .controlSize(.small)
                    .disabled(!enabled)
            }
        }
    }

    private var projectCard: some View {
        card {
            sectionTitle("Projet", icon: "folder")
            if projectPath.isEmpty {
                Text("Clone ton repo depuis GitHub ci-dessous, ou choisis un dossier qui contient project.yml.")
                    .font(.callout)
                    .foregroundColor(Palette.dim)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(projectName ?? (projectPath as NSString).lastPathComponent)
                            .font(.headline)
                        if projectName == nil {
                            Text("pas de project.yml")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(Palette.bad)
                        }
                    }
                    Text(abbreviate(projectPath))
                        .font(.caption)
                        .foregroundColor(Palette.dim)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if !lastCommit.isEmpty {
                        Label(lastCommit, systemImage: "arrow.triangle.branch")
                            .font(.caption)
                            .foregroundColor(Palette.dim)
                            .lineLimit(1)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Cloner depuis GitHub").font(.caption.weight(.semibold)).foregroundColor(Palette.dim)
                HStack(spacing: 6) {
                    TextField("propriétaire/repo", text: $cloneInput)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { startClone() }
                    Button("Cloner") { startClone() }
                        .disabled(!setup.git.isOK || setup.clone.isWorking || cloneInput.isEmpty)
                }
                HStack(spacing: 4) {
                    Text("dans \(abbreviate(cloneParent))")
                        .font(.caption2)
                        .foregroundColor(Palette.dim)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Button("changer") { pickFolder(current: cloneParent) { cloneParent = $0 } }
                        .buttonStyle(.link)
                        .font(.caption2)
                }
                if !setup.clone.text.isEmpty {
                    HStack(spacing: 6) {
                        if setup.clone.isWorking { ProgressView().controlSize(.small) }
                        Text(setup.clone.text)
                            .font(.caption)
                            .foregroundColor(setup.clone.isOK ? Palette.good : (setup.clone.isWorking ? Palette.dim : Palette.bad))
                    }
                }
            }
            HStack {
                Button("Choisir un dossier…") { pickFolder(current: projectPath) { projectPath = $0 } }
                if !projectPath.isEmpty {
                    Button("Ouvrir") { NSWorkspace.shared.open(URL(fileURLWithPath: projectPath)) }
                }
            }
            .disabled(runner.isRunning)
        }
    }

    private var outputCard: some View {
        card {
            sectionTitle("IPA enregistrée dans", icon: "tray.and.arrow.down")
            Text(abbreviate(outputPath))
                .font(.callout)
                .lineLimit(1)
                .truncationMode(.middle)
            Button("Changer…") { pickFolder(current: outputPath) { outputPath = $0 } }
                .disabled(runner.isRunning)
        }
    }

    private var optionsCard: some View {
        card {
            Toggle(isOn: $pull) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Récupérer les modifs GitHub")
                    Text("git pull avant de compiler").font(.caption).foregroundColor(Palette.dim)
                }
            }
            Toggle(isOn: $clean) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Build propre")
                    Text("Repart de zéro, plus lent").font(.caption).foregroundColor(Palette.dim)
                }
            }
        }
        .toggleStyle(.switch)
        .disabled(runner.isRunning)
    }

    private var buildButton: some View {
        Button {
            if runner.isRunning {
                runner.cancel()
            } else {
                runner.start(project: projectPath, outputDir: outputPath, pull: pull, clean: clean)
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: runner.isRunning ? "stop.fill" : "hammer.fill")
                Text(runner.isRunning ? "Annuler" : "Compiler l'IPA")
            }
            .font(.headline)
            .foregroundColor(runner.isRunning ? .white : .black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(runner.isRunning ? AnyShapeStyle(Palette.bad.opacity(0.85)) : AnyShapeStyle(Palette.gradient))
            )
        }
        .buttonStyle(.plain)
        .keyboardShortcut("b", modifiers: .command)
        .disabled(!canBuild && !runner.isRunning)
        .opacity(canBuild || runner.isRunning ? 1 : 0.5)
    }

    private var phasesCard: some View {
        card {
            HStack {
                sectionTitle("Étapes", icon: "list.bullet")
                Spacer()
                elapsed
            }
            ForEach(BuildPhase.allCases.filter { $0 != .pull || pull }) { p in
                HStack(spacing: 10) {
                    phaseIcon(p).frame(width: 18)
                    Text(p.label)
                        .foregroundColor(runner.phase == p || runner.donePhases.contains(p) ? .white : Palette.dim)
                    Spacer()
                    if p == .compile, runner.phase == .compile, let t = runner.currentTarget {
                        Text(t).font(.caption).foregroundColor(Palette.dim)
                    }
                }
                .font(.callout)
            }
        }
    }

    @ViewBuilder
    private func phaseIcon(_ p: BuildPhase) -> some View {
        if runner.donePhases.contains(p) {
            Image(systemName: "checkmark.circle.fill").foregroundColor(Palette.good)
        } else if runner.phase == p {
            switch runner.state {
            case .running: ProgressView().controlSize(.small)
            case .failed: Image(systemName: "xmark.circle.fill").foregroundColor(Palette.bad)
            default: Image(systemName: "pause.circle").foregroundColor(Palette.dim)
            }
        } else {
            Image(systemName: "circle").foregroundColor(Palette.dim.opacity(0.6))
        }
    }

    private var elapsed: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let end = runner.endDate ?? context.date
            let secs = Int(end.timeIntervalSince(runner.startDate ?? end))
            Text(String(format: "%d:%02d", secs / 60, secs % 60))
                .font(.system(.callout, design: .monospaced))
                .foregroundColor(Palette.dim)
        }
    }

    @ViewBuilder
    private var resultCard: some View {
        switch runner.state {
        case .succeeded:
            card {
                Label("IPA prête", systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .foregroundColor(Palette.good)
                if let ipa = runner.ipaPath {
                    Text(abbreviate(ipa))
                        .font(.caption)
                        .foregroundColor(Palette.dim)
                        .lineLimit(2)
                        .truncationMode(.middle)
                    HStack {
                        Button("Afficher dans le Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: ipa)])
                        }
                        if FileManager.default.fileExists(atPath: "/Applications/AltServer.app") {
                            Button("Ouvrir AltServer") {
                                NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/AltServer.app"))
                            }
                        }
                    }
                }
                Text("Ensuite : iPhone branché, ⌥ Option + clic sur l'icône AltServer dans la barre des menus → Sideload .ipa… → choisis l'IPA.")
                    .font(.caption)
                    .foregroundColor(Palette.dim)
                    .fixedSize(horizontal: false, vertical: true)
                if runner.warnings > 0 {
                    Text("\(runner.warnings) avertissement\(runner.warnings > 1 ? "s" : "") (sans gravité)")
                        .font(.caption2)
                        .foregroundColor(Palette.dim)
                }
            }
        case .failed:
            card {
                Label("Échec : \(runner.errors.count) erreur\(runner.errors.count > 1 ? "s" : "")", systemImage: "xmark.octagon.fill")
                    .font(.headline)
                    .foregroundColor(Palette.bad)
                HStack {
                    Button("Copier les erreurs") {
                        let text = runner.errors.joined(separator: "\n")
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                    }
                    .disabled(runner.errors.isEmpty)
                    if let log = runner.logPath {
                        Button("Log complet") { NSWorkspace.shared.open(URL(fileURLWithPath: log)) }
                    }
                }
                Text("Colle les erreurs à Claude pour qu'il corrige le code.")
                    .font(.caption)
                    .foregroundColor(Palette.dim)
            }
        default:
            EmptyView()
        }
    }

    // MARK: - Journal

    private var logPanel: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Journal").font(.headline)
                if runner.isRunning {
                    ProgressView().controlSize(.small).padding(.leading, 4)
                }
                Spacer()
                Toggle("Erreurs seulement", isOn: $errorsOnly)
                    .toggleStyle(.checkbox)
                    .font(.callout)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Palette.panel)

            Rectangle().fill(Palette.stroke).frame(height: 1)

            if runner.lines.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "terminal")
                        .font(.system(size: 34, weight: .light))
                        .foregroundColor(Palette.dim)
                    Text("Le détail de la compilation s'affichera ici.")
                        .foregroundColor(Palette.dim)
                    Text("Raccourci : ⌘B")
                        .font(.caption)
                        .foregroundColor(Palette.dim.opacity(0.7))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 3) {
                            ForEach(visibleLines) { line in
                                logRow(line).id(line.id)
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .onChange(of: runner.lines.count) { _ in
                        if let last = visibleLines.last {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }
        }
        .background(Palette.bg)
    }

    private var canBuild: Bool {
        !projectPath.isEmpty && projectName != nil && setup.ready
    }

    private func startClone() {
        setup.cloneRepo(cloneInput, into: cloneParent) { path in
            if let path { projectPath = path }
        }
    }

    private var visibleLines: [LogLine] {
        errorsOnly ? runner.lines.filter { $0.kind == .error } : runner.lines
    }

    @ViewBuilder
    private func logRow(_ line: LogLine) -> some View {
        switch line.kind {
        case .step:
            Text("▸ " + line.text)
                .font(.system(.callout, design: .monospaced).weight(.bold))
                .foregroundColor(Palette.accent)
                .padding(.top, 8)
        case .error:
            Text(line.text)
                .font(.system(.callout, design: .monospaced))
                .foregroundColor(Palette.bad)
                .textSelection(.enabled)
        case .success:
            Text("✓ " + line.text)
                .font(.system(.callout, design: .monospaced).weight(.semibold))
                .foregroundColor(Palette.good)
                .textSelection(.enabled)
        case .muted:
            Text(line.text)
                .font(.system(.caption, design: .monospaced))
                .foregroundColor(Palette.dim)
        case .normal:
            Text(line.text)
                .font(.system(.callout, design: .monospaced))
                .foregroundColor(.white.opacity(0.85))
                .textSelection(.enabled)
        }
    }

    // MARK: - Utilitaires

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Palette.stroke, lineWidth: 1))
    }

    private func sectionTitle(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(Palette.accent)
    }

    private func badge(_ text: String, icon: String, ok: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
            Text(text).lineLimit(1)
        }
        .font(.caption.weight(.medium))
        .foregroundColor(ok ? .white.opacity(0.85) : Palette.bad)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.06), in: Capsule())
    }

    private func abbreviate(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }

    private func pickFolder(current: String, completion: (String) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choisir"
        if !current.isEmpty { panel.directoryURL = URL(fileURLWithPath: current) }
        if panel.runModal() == .OK, let url = panel.url {
            completion(url.path)
        }
    }

    private func refreshProject() {
        let path = projectPath
        guard !path.isEmpty else {
            projectName = nil
            lastCommit = ""
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            var name: String?
            let yml = (path as NSString).appendingPathComponent("project.yml")
            if let text = try? String(contentsOfFile: yml, encoding: .utf8) {
                for line in text.split(whereSeparator: \.isNewline) where line.hasPrefix("name:") {
                    name = line.dropFirst(5)
                        .trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
                    break
                }
                if name == nil || name?.isEmpty == true { name = (path as NSString).lastPathComponent }
            }
            let commit = Shell.run("/usr/bin/git", ["log", "-1", "--format=%h · %s · %cr"], in: path)
            let commitText = commit.contains("fatal") || commit.contains("xcrun") ? "" : commit
            DispatchQueue.main.async {
                projectName = name
                lastCommit = commitText
            }
        }
    }
}
