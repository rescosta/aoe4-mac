// The app: checks the Mac, lists the games that have a recipe in games/, and turns each one on or off with the project's
// own setup.sh and map-game.sh, showing their output.
import SwiftUI

let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Bring to Mac"
let project = (Bundle.main.resourceURL ?? URL(fileURLWithPath: ".")).appendingPathComponent("aoe4-mac")
let steam = NSHomeDirectory() + "/Library/Application Support/Steam"

let portuguese = Locale.preferredLanguages.first?.hasPrefix("pt") ?? false
func t(_ pt: String, _ en: String) -> String { portuguese ? pt : en }

struct Check: Identifiable {
    let id: String
    let ok: Bool
    let help: String
    var link: String? = nil
}

struct Game: Identifiable {
    enum State { case missing, off, on, old }
    let id: String, name: String, played: Bool, tested: String
    let state: State
}

func steamLibraries() -> [String] {
    var libraries = [steam]
    if let vdf = try? String(contentsOfFile: steam + "/steamapps/libraryfolders.vdf", encoding: .utf8) {
        for line in vdf.split(separator: "\n") {
            let parts = line.split(separator: "\"").map(String.init).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            if parts.count == 2, parts[0] == "path" { libraries.append(parts[1]) }
        }
    }
    return libraries
}

/// The app ids that Steam starts with our tool: the CompatToolMapping block of config.vdf.
func mappedGames() -> Set<String> {
    guard let vdf = try? String(contentsOfFile: steam + "/config/config.vdf", encoding: .utf8),
          let start = vdf.range(of: "\"CompatToolMapping\"") else { return [] }
    let end = vdf.range(of: "\n\t\t\t\t}", range: start.upperBound..<vdf.endIndex)?.lowerBound ?? vdf.endIndex
    let entry = #/"(\d+)"\s*\{\s*"name"\s*"bridgeplay-proton-metalsharp-fex"/#
    return Set(vdf[start.upperBound..<end].matches(of: entry).map { String($0.1) })
}

func recipes() -> [Game] {
    let fm = FileManager.default, dir = project.appendingPathComponent("games"), libraries = steamLibraries(), on = mappedGames()
    let installed = try? String(contentsOfFile: NSHomeDirectory() + "/wine-patch/ms18/app-live/MetalSharp-Wine.app/Contents/lib/mullion/bring-to-mac", encoding: .utf8)
    let sums = (try? String(contentsOf: project.appendingPathComponent("SHA256SUMS"), encoding: .utf8)) ?? ""
    let current = installed.map { !$0.isEmpty && sums.contains($0) } ?? false
    let files = ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "game" }
    return files.compactMap { file in
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        func value(_ key: String) -> String {
            guard let line = text.split(separator: "\n").first(where: { $0.hasPrefix(key + "=") }) else { return "" }
            let raw = line.dropFirst(key.count + 1)
            return raw.hasPrefix("\"") ? String(raw.dropFirst().prefix { $0 != "\"" }) : String(raw.prefix { $0 != " " })
        }
        let id = file.deletingPathExtension().lastPathComponent
        let prefix = value("PREFIX").isEmpty ? "prefixes/" + id : value("PREFIX")
        let ready = current && fm.fileExists(atPath: NSHomeDirectory() + "/wine-patch/ms18/" + prefix + "/drive_c/WineForge/msbridge.exe")
        let here = libraries.contains { fm.fileExists(atPath: $0 + "/steamapps/common/" + value("FOLDER")) }
        return Game(id: id, name: value("NAME"), played: value("STATUS") == "played", tested: t(value("TESTED_PT"), value("TESTED")),
                    state: !here ? .missing : !on.contains(id) ? .off : ready ? .on : .old)
    }.sorted { $0.name < $1.name }
}

func systemChecks() -> [Check] {
    let fm = FileManager.default, home = NSHomeDirectory()
    var arm: Int32 = 0, size = MemoryLayout<Int32>.size
    sysctlbyname("hw.optional.arm64", &arm, &size, nil, 0)
    let os = ProcessInfo.processInfo.operatingSystemVersion
    let tools = (try? fm.contentsOfDirectory(atPath: steam + "/compatibilitytools.d")) ?? []
    let bridge = tools.contains { $0.hasPrefix("bridgeplay-proton-winecx") }
    let installed = fm.fileExists(atPath: home + "/wine-patch/ms18/app-live/MetalSharp-Wine.app")
    let free = (try? URL(fileURLWithPath: home).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?
        .volumeAvailableCapacityForImportantUsage ?? 0
    return [
        Check(id: t("Mac com Apple Silicon e macOS 27", "Apple Silicon Mac with macOS 27"), ok: arm == 1 && os.majorVersion >= 27,
              help: t("Só foi testado no macOS 27.", "Only tested on macOS 27.")),
        Check(id: t("Steam do Mac", "Steam for Mac"), ok: fm.fileExists(atPath: steam + "/config/config.vdf"),
              help: t("Instale a Steam e entre na sua conta.", "Install Steam and log in."), link: "https://store.steampowered.com/about/"),
        Check(id: "Bridgeplay", ok: bridge,
              help: t("Instale o Bridgeplay e conclua a configuração dele.", "Install Bridgeplay and finish its setup."),
              link: "https://github.com/raymondchins/Bridgeplay/releases/latest"),
        Check(id: t("Espaço livre (12 GB)", "Free space (12 GB)"), ok: installed || free > 12_000_000_000,
              help: t("Libere espaço no disco.", "Free up some disk space.")),
    ]
}

@MainActor final class Runner: ObservableObject {
    @Published var log = ""
    @Published var step = 0
    @Published var running = false
    @Published var result: Bool?
    @Published var checks = systemChecks()
    @Published var games = recipes()
    var ready: Bool { checks.allSatisfy(\.ok) }

    func run(_ scripts: [[String]]) {
        running = true; result = nil; log = ""; step = 0
        Task {
            var ok = true
            for script in scripts where ok { ok = await launch(project, script) }
            running = false; result = ok; refresh()
        }
    }

    func refresh() { checks = systemChecks(); games = recipes() }
    func turnOn(_ game: Game) { run([["setup.sh", game.id], ["steam-tool/map-game.sh", game.id]]) }
    func turnOff(_ game: Game) { run([["steam-tool/map-game.sh", game.id, "undo"]]) }

    private func launch(_ root: URL, _ script: [String]) async -> Bool {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [root.appendingPathComponent(script[0]).path] + script.dropFirst()
        process.standardOutput = pipe; process.standardError = pipe; process.standardInput = FileHandle.nullDevice
        do { try process.run() } catch { log += "\(error.localizedDescription)\n"; return false }
        do {
            for try await line in pipe.fileHandleForReading.bytes.lines {
                log += line + "\n"
                if line.hasPrefix("== "), let n = Int(line.dropFirst(3).prefix(1)) { step = n }
            }
        } catch {}
        process.waitUntilExit()
        return process.terminationStatus == 0
    }
}

struct GameRow: View {
    let game: Game
    @ObservedObject var runner: Runner
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(game.name).font(.headline)
                    Text(game.played ? t("testado jogando", "played") : t("ainda não testado jogando", "not played yet"))
                        .font(.caption).foregroundStyle(game.played ? .green : .orange)
                }
                Text(game.tested).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            switch game.state {
            case .missing: Link(t("Instalar na Steam", "Install in Steam"), destination: URL(string: "steam://install/" + game.id)!)
            case .off: Button(t("Ligar", "Turn on")) { runner.turnOn(game) }.buttonStyle(.borderedProminent).disabled(runner.running || !runner.ready)
            case .on, .old:
                Text(game.state == .on ? t("Ligado", "On") : t("Falta atualizar", "Needs the update")).foregroundStyle(game.state == .on ? .green : .orange)
                Button(t("Atualizar", "Update")) { runner.turnOn(game) }.disabled(runner.running || !runner.ready)
                Button(t("Voltar ao Bridgeplay", "Back to Bridgeplay")) { runner.turnOff(game) }.disabled(runner.running)
            }
        }
        .padding(10).background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 8))
    }
}

struct ContentView: View {
    @StateObject private var runner = Runner()
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(appName).font(.largeTitle.bold())
            Text(t("Roda os seus jogos de Windows da Steam sem o Rosetta. Ligue um jogo aqui e clique em Jogar na Steam, como sempre.",
                   "Runs your Windows games from Steam without Rosetta. Turn a game on here and press Play in Steam, as always."))
                .fixedSize(horizontal: false, vertical: true)
            ForEach(runner.checks.filter { !$0.ok }) { check in
                HStack {
                    Image(systemName: check.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(check.ok ? .green : .orange)
                    Text(check.id)
                    if !check.ok {
                        Text(check.help).foregroundStyle(.secondary)
                        if let link = check.link { Link(t("Abrir", "Open"), destination: URL(string: link)!) }
                    }
                }
            }
            ForEach(runner.games) { game in GameRow(game: game, runner: runner) }
            HStack {
                Text(t("Na primeira vez baixa cerca de 1,6 GB. A Steam fecha e reabre no final. Saia do jogo antes.",
                       "The first time downloads about 1.6 GB. Steam quits and reopens at the end. Quit the game first."))
                    .font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button(t("Verificar de novo", "Check again")) { runner.refresh() }.disabled(runner.running)
            }
            if runner.running { ProgressView(value: Double(runner.step), total: 6) }
            if let ok = runner.result {
                Text(ok ? t("Pronto! Clique em Jogar na Steam.", "Done! Press Play in Steam.")
                        : t("Não terminou. Veja o motivo no registro abaixo.", "Not finished. See the reason in the log below."))
                    .bold().foregroundStyle(ok ? .green : .red)
            }
            ScrollView {
                Text(runner.log).font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .defaultScrollAnchor(.bottom).frame(minHeight: 140).padding(6).background(.quaternary, in: .rect(cornerRadius: 6))
            Text(t("Projeto não oficial, sem ligação com a Valve nem com os donos dos jogos.", "Unofficial: not affiliated with Valve or the owners of the games."))
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(22).frame(minWidth: 620, minHeight: 600)
    }
}

struct InstallerApp: App {
    var body: some Scene { WindowGroup(appName) { ContentView() } }
}

if CommandLine.arguments.contains("--check") {
    for c in systemChecks() { print(c.ok ? "ok     " : "missing", c.id) }
    for g in recipes() { print(g.state, g.id, g.name, g.played ? "played" : "not played", "|", g.tested) }
} else { InstallerApp.main() }
