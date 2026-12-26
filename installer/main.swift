// AoE4 Mac installer: checks the Mac, then runs the project's own setup.sh and map-aoe4.sh and shows their output.
import SwiftUI

let portuguese = Locale.preferredLanguages.first?.hasPrefix("pt") ?? false
func t(_ pt: String, _ en: String) -> String { portuguese ? pt : en }

struct Check: Identifiable {
    let id: String
    let ok: Bool
    let help: String
    var link: String? = nil
}

func systemChecks() -> [Check] {
    let fm = FileManager.default, home = NSHomeDirectory()
    let steam = home + "/Library/Application Support/Steam"
    var arm: Int32 = 0, size = MemoryLayout<Int32>.size
    sysctlbyname("hw.optional.arm64", &arm, &size, nil, 0)
    let os = ProcessInfo.processInfo.operatingSystemVersion
    var libraries = [steam]
    if let vdf = try? String(contentsOfFile: steam + "/steamapps/libraryfolders.vdf", encoding: .utf8) {
        for line in vdf.split(separator: "\n") {
            let parts = line.split(separator: "\"").map(String.init).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            if parts.count == 2, parts[0] == "path" { libraries.append(parts[1]) }
        }
    }
    let game = libraries.contains { fm.fileExists(atPath: $0 + "/steamapps/common/Age of Empires IV/RelicCardinal.exe") }
    let tools = (try? fm.contentsOfDirectory(atPath: steam + "/compatibilitytools.d")) ?? []
    let bridge = tools.contains { $0.hasPrefix("bridgeplay-proton-winecx") }
    let installed = fm.fileExists(atPath: home + "/wine-patch/ms17/app-live/MetalSharp-Wine.app")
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
        Check(id: "Age of Empires IV", ok: game,
              help: t("Instale o jogo pela Steam e abra-o uma vez.", "Install the game in Steam and open it once."), link: "steam://install/1466860"),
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
    var ready: Bool { checks.allSatisfy(\.ok) }

    func run(_ scripts: [[String]]) {
        running = true; result = nil; log = ""; step = 0
        let root = Bundle.main.resourceURL!.appendingPathComponent("aoe4-mac")
        Task {
            var ok = true
            for script in scripts where ok { ok = await launch(root, script) }
            running = false; result = ok; checks = systemChecks()
        }
    }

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

struct ContentView: View {
    @StateObject private var runner = Runner()
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Age of Empires IV").font(.largeTitle.bold())
            Text(t("Prepara a sua cópia da Steam para rodar no Mac sem o Rosetta. Só o AoE IV muda; os outros jogos ficam como estão.",
                   "Sets up your Steam copy to run on the Mac without Rosetta. Only AoE IV changes; other games stay as they are."))
                .fixedSize(horizontal: false, vertical: true)
            ForEach(runner.checks) { check in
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
            HStack {
                Button(t("Instalar", "Install")) { runner.run([["setup.sh"], ["steam-tool/map-aoe4.sh"]]) }
                    .buttonStyle(.borderedProminent).disabled(runner.running || !runner.ready)
                Button(t("Desfazer", "Undo")) { runner.run([["steam-tool/map-aoe4.sh", "undo"]]) }.disabled(runner.running)
                Button(t("Verificar de novo", "Check again")) { runner.checks = systemChecks() }.disabled(runner.running)
            }
            Text(t("Baixa cerca de 1,7 GB. A Steam fecha e reabre no final. Saia do jogo antes.",
                   "Downloads about 1.7 GB. Steam quits and reopens at the end. Quit the game first."))
                .font(.callout).foregroundStyle(.secondary)
            if runner.running { ProgressView(value: Double(runner.step), total: 8) }
            if let ok = runner.result {
                Text(ok ? t("Pronto! Se instalou, clique em Jogar na Steam e escolha a maior resolução nas opções de vídeo.", "Done! If you installed, press Play in Steam and pick the highest resolution in the graphics options.")
                        : t("Não terminou. Veja o motivo no registro abaixo.", "Not finished. See the reason in the log below."))
                    .bold().foregroundStyle(ok ? .green : .red)
            }
            ScrollView {
                Text(runner.log).font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .defaultScrollAnchor(.bottom).frame(minHeight: 140).padding(6).background(.quaternary, in: .rect(cornerRadius: 6))
            Text(t("Projeto não oficial, sem ligação com Microsoft, Relic ou Valve.", "Unofficial: not affiliated with Microsoft, Relic or Valve."))
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(22).frame(minWidth: 620, minHeight: 600)
    }
}

struct InstallerApp: App {
    var body: some Scene { WindowGroup("AoE4 Mac") { ContentView() } }
}

if CommandLine.arguments.contains("--check") {
    for c in systemChecks() { print(c.ok ? "ok     " : "missing", c.id) }
} else { InstallerApp.main() }
