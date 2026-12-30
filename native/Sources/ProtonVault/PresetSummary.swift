import Foundation
import SwiftUI

struct PresetSetting: Identifiable {
    let label: String
    let value: String
    let explicit: Bool
    var reference = false
    var id: String { label }
    var displayValue: String { value == "Unknown" ? "Not captured" : value }
    var color: Color {
        switch value {
        case "Enabled": return .green
        case "Disabled", "Not applicable": return .secondary
        case "Unknown": return .secondary
        default: return .primary
        }
    }
}

struct PresetSummary {
    let values: [String: String]
    let defaults: [String: String]
    private let referenceKeys: Set<String>
    let referenceTool: String?

    init(_ options: String, defaults: [String: String] = [:],
         referenceTool: String? = nil, referenceKeys: Set<String> = []) {
        self.referenceTool = referenceTool
        self.referenceKeys = referenceKeys
        self.defaults = defaults
        // Only recognize simple assignments before the Steam command placeholder.
        let prefix = options.components(separatedBy: "%command%").first ?? ""
        let regex = try! NSRegularExpression(pattern: #"(?<!\S)([A-Z_][A-Z0-9_]*)=(?:"([^"]*)"|'([^']*)'|([^\s"';&|]+))(?=\s|$)"#)
        var result: [String: String] = [:]
        for match in regex.matches(in: prefix, range: NSRange(prefix.startIndex..., in: prefix)) {
            guard let key = Range(match.range(at: 1), in: prefix) else { continue }
            for index in 2...4 {
                if let range = Range(match.range(at: index), in: prefix) {
                    result[String(prefix[key])] = String(prefix[range])
                    break
                }
            }
        }
        values = result
    }
    static func equivalentOptions(_ lhs: String, _ rhs: String) -> Bool {
        if lhs == rhs { return true }
        func assignments(_ text: String) -> [String: String]? {
            let pattern = #"^\s*(?:[A-Z_][A-Z0-9_]*=[A-Za-z0-9_./:+-]+\s+)+%command%\s*$"#
            guard text.range(of: pattern, options: .regularExpression) != nil else { return nil }
            let parsed = PresetSummary(text).values
            guard parsed.count == text.split(whereSeparator: { $0.isWhitespace }).count - 1 else { return nil }
            return parsed
        }
        guard let a = assignments(lhs), let b = assignments(rhs) else { return false }
        return a == b
    }
    func setting(_ label: String, _ key: String, mapping: [String: String] = [:]) -> PresetSetting {
        guard let value = values[key] ?? defaults[key] else { return .init(label: label, value: "Unknown", explicit: false) }
        return .init(label: label, value: mapping[value] ?? value, explicit: values[key] != nil,
                     reference: values[key] == nil && referenceKeys.contains(key))
    }
    func toggle(_ label: String, _ key: String, inverted: Bool = false) -> PresetSetting {
        setting(label, key, mapping: ["1": inverted ? "Disabled" : "Enabled", "0": inverted ? "Enabled" : "Disabled"])
    }
    var cpu: [PresetSetting] {
        let emulator = setting("Emulator", "CX_X86_EMULATOR", mapping: ["fex":"FEX", "crossarch":"CrossArch", "rosetta":"Rosetta", "auto":"Automatic"])
        var x87 = toggle("Reduced x87 precision", "FEX_X87REDUCEDPRECISION")
        // A FEX-only setting: under Rosetta it has no value to report, which is not the same as unknown.
        if emulator.value == "Rosetta", x87.value == "Unknown" {
            x87 = PresetSetting(label: x87.label, value: "Not applicable", explicit: true, reference: emulator.reference)
        }
        return [emulator, x87]
    }
    var graphics: [PresetSetting] {
        [setting("Backend", "CX_GRAPHICS_BACKEND", mapping: ["dxmt":"DXMT", "d3dmetal":"D3DMetal", "dxvk":"DXVK", "wined3d":"WineD3D", "auto":"Automatic"]),
         toggle("Metal HUD", "MTL_HUD_ENABLED"), toggle("DLSS → MetalFX", "D3DM_ENABLE_METALFX"),
         toggle("MSync", "WINEMSYNC"), toggle("High resolution", "NOTPROTON_RETINA"),
         toggle("Don't scale Windows DPI", "NOTPROTON_RETINA_DPI", inverted: true)]
    }
    var other: [PresetSetting] {
        [toggle("Direct controller access", "NOTPROTON_RAW_CONTROLLERS"),
         toggle("Disable hidraw", "NOTPROTON_DISABLE_HIDRAW"),
         toggle("Disable macOS Game Mode", "NOTPROTON_GAME_MODE", inverted: true),
         toggle("MFXSwitch default provider", "NOTPROTON_MFXSWITCH_DEFAULT")]
    }
    var cardSettings: [PresetSetting] {
        let graphics = self.graphics
        return [cpu[0], graphics[0], graphics[2], graphics[3], graphics[1], graphics[4]]
    }

    init(_ preset: Preset) {
        let local = Self.localDefaults(preset.compat_tool)
        self.init(preset, installed: local.isEmpty ? [:] : [preset.compat_tool: local], allowReference: false)
    }

    // Only the display path can use another build. Never persist or publish its defaults.
    init(_ preset: Preset, installed: [String: [String: String]], allowReference: Bool = true) {
        let tool = preset.compat_tool
        let captured = preset.default_snapshot ?? [:]
        let local = installed[tool] ?? [:]
        var defaults = captured.isEmpty ? local : captured
        if defaults["CX_GRAPHICS_BACKEND"] == nil, local["CX_GRAPHICS_BACKEND"] == "auto" {
            defaults["CX_GRAPHICS_BACKEND"] = "auto"
        }
        let missing = Self.runnerFamily(tool) != nil && local.isEmpty
        var referenceKeys = Set<String>()
        var referenceTool: String?
        if allowReference, missing, let family = Self.runnerFamily(tool) {
            let candidates = installed.filter { Self.runnerFamily($0.key) == family && !$0.value.isEmpty }
            if candidates.count == 1, let candidate = candidates.first {
                for (key, value) in candidate.value where defaults[key] == nil {
                    defaults[key] = value
                    referenceKeys.insert(key)
                }
                if !referenceKeys.isEmpty { referenceTool = candidate.key }
            }
        }
        self.init(preset.launch_options, defaults: defaults, referenceTool: referenceTool,
                  referenceKeys: referenceKeys)
    }

    static func runnerFamily(_ tool: String) -> String? {
        guard let suffix = tool.range(of: #"-[0-9]+$"#, options: .regularExpression) else { return nil }
        let family = String(tool[..<suffix.lowerBound])
        return ["notproton-fex", "notproton-fex-rosetta"].contains(family) ? family : nil
    }

    // Read only recognized NotProton defaults. Never execute a launch string.
    static func localDefaults(_ tool: String) -> [String: String] {
        guard tool.hasPrefix("notproton-"), !tool.contains("/"), !tool.contains("\\") else { return [:] }
        let dir = Vault.steam.appendingPathComponent("compatibilitytools.d").appendingPathComponent(tool)
        func read(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }
        guard let flavor = read(dir.appendingPathComponent("flavor"))?.trimmingCharacters(in: .whitespacesAndNewlines),
              ["fex", "rosetta"].contains(flavor),
              let build = read(dir.appendingPathComponent("build"))?.trimmingCharacters(in: .whitespacesAndNewlines),
              !build.isEmpty, build.range(of: #"^[A-Za-z0-9.-]+$"#, options: .regularExpression) != nil,
              let launcher = read(dir.appendingPathComponent("run")),
              launcher.contains("np_from_defaults()"), launcher.contains("np_defaults_file=") else { return [:] }
        let root = Vault.support.appendingPathComponent("notproton")
        let runner = root.appendingPathComponent("runners/crossover-" + build + "/CrossOver")
        let arm = flavor != "rosetta" && Vault.fm.isExecutableFile(atPath: runner.appendingPathComponent("lib/wine/aarch64-unix/wine.app/Contents/MacOS/wine").path) && Vault.fm.isExecutableFile(atPath: runner.appendingPathComponent("bin/wineserver-arm64").path)
        let metal = !arm || Vault.fm.fileExists(atPath: runner.appendingPathComponent("lib/apple_gptk/wine/aarch64-windows/d3d11.dll").path)
        let override = root.appendingPathComponent("defaults-override-" + build + "-" + flavor)
        let base = root.appendingPathComponent("defaults-" + flavor)
        let file = Vault.fm.fileExists(atPath: override.path) ? override : base
        // Known launcher fallback values, gated by the corresponding implementation.
        var result: [String: String] = [:]
        if launcher.contains("WINEMSYNC:-0") { result["WINEMSYNC"] = "0" }
        if launcher.contains("FEX_X87REDUCEDPRECISION-1"), arm { result["FEX_X87REDUCEDPRECISION"] = "1" }
        if launcher.contains("NOTPROTON_RETINA:-0") { result["NOTPROTON_RETINA"] = "0" }
        if launcher.contains("plan_logpixels()") { result["NOTPROTON_RETINA_DPI"] = "1" }
        if launcher.contains("controllers: games read them directly") { result["NOTPROTON_RAW_CONTROLLERS"] = "0" }
        if launcher.contains("controllers: hidraw disabled") { result["NOTPROTON_DISABLE_HIDRAW"] = "0" }
        if launcher.contains("game mode turned off by NOTPROTON_GAME_MODE") { result["NOTPROTON_GAME_MODE"] = "1" }
        // Unset opt-in flags are off; this describes configuration, not GPU execution.
        if launcher.contains("MTL_HUD_ENABLED=[01]") { result["MTL_HUD_ENABLED"] = "0" }
        if launcher.contains("D3DM_ENABLE_METALFX=[01]"), metal { result["D3DM_ENABLE_METALFX"] = "0" }
        if Vault.fm.fileExists(atPath: root.appendingPathComponent("plugins/60-mfxswitch.conf").path) { result["NOTPROTON_MFXSWITCH_DEFAULT"] = "0" }
        let allowed = Set(["WINEMSYNC","MTL_HUD_ENABLED","D3DM_ENABLE_METALFX","NOTPROTON_RETINA","NOTPROTON_RETINA_DPI","NOTPROTON_RAW_CONTROLLERS","NOTPROTON_DISABLE_HIDRAW","NOTPROTON_GAME_MODE","FEX_X87REDUCEDPRECISION"])
        if let contents = read(file) {
            var seen = Set<String>()
            for line in contents.split(separator: "\n") {
                let pair = line.split(separator: "=", maxSplits: 1).map(String.init)
                guard pair.count == 2, !seen.contains(pair[0]) else { continue }
                let key = pair[0], value = pair[1]
                if key == "CX_GRAPHICS_BACKEND", ["dxmt","dxvk","wined3d","d3dmetal"].contains(value), value != "d3dmetal" || metal {
                    result[key] = value; seen.insert(key)
                } else if key == "CX_X86_EMULATOR", arm, ["fex","crossarch"].contains(value) {
                    result[key] = value; seen.insert(key)
                } else if allowed.contains(key), ["0","1"].contains(value), (key != "FEX_X87REDUCEDPRECISION" || arm), (key != "D3DM_ENABLE_METALFX" || metal) {
                    result[key] = value; seen.insert(key)
                }
            }
        }
        // With no backend chosen anywhere, the launcher picks one itself.
        if result["CX_GRAPHICS_BACKEND"] == nil, launcher.contains("CX_GRAPHICS_BACKEND:-auto") { result["CX_GRAPHICS_BACKEND"] = "auto" }
        if flavor == "rosetta" { result["CX_X86_EMULATOR"] = "rosetta" }
        else if arm && result["CX_X86_EMULATOR"] == nil { result["CX_X86_EMULATOR"] = "auto" }
        return result
    }
    static func toolName(_ id: String) -> String {
        guard !id.isEmpty else { return "Default compatibility tool" }
        guard !id.contains("/"), !id.contains("\\"), id != ".", id != ".." else { return id }
        let url = Vault.steam.appendingPathComponent("compatibilitytools.d").appendingPathComponent(id).appendingPathComponent("compatibilitytool.vdf")
        return (try? Vault.read(url))?.value(["compatibilitytools", "compat_tools", id, "display_name"]) ?? id
    }
}

struct PresetSummaryView: View {
    let preset: Preset
    var resolved: PresetSummary?
    var body: some View {
        let summary = resolved ?? PresetSummary(preset)
        VStack(alignment: .leading, spacing: 12) {
            group("CPU EMULATION", symbol: "cpu", settings: summary.cpu)
            Divider()
            group("GRAPHICS & DISPLAY", symbol: "display", settings: summary.graphics)
            Divider()
            group("CONTROLLERS & OTHER", symbol: "gamecontroller", settings: summary.other)
            Divider()
            group("LAUNCH EXECUTABLE", symbol: "doc", settings: [
                .init(label: "Executable reference", value: preset.executable_name.isEmpty ? "Not captured" : preset.executable_name, explicit: !preset.executable_name.isEmpty)
            ])
            if let tool = summary.referenceTool {
                Text("Reference values come from \(tool). They were not saved with this preset.")
                    .font(.caption).foregroundStyle(.secondary)
            } else if preset.default_snapshot?.isEmpty != false {
                Text("Missing settings use available local defaults. Capture defaults in Edit to save them.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Captured defaults describe the saved configuration.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
    private func group(_ title: String, symbol: String, settings: [PresetSetting]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            VaultTileGrid(minimum: 175) {
                ForEach(settings) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.label).font(.caption).foregroundStyle(.secondary)
                        Text(item.displayValue).font(.callout.weight(.semibold))
                            .foregroundStyle(item.color)
                            .textSelection(.enabled)
                        if item.reference {
                            Text("Runner reference").font(.caption2).foregroundStyle(.secondary)
                        } else if !item.explicit && item.value != "Unknown" && item.label != "Executable reference" {
                            Text(preset.default_snapshot?.isEmpty != false ? "Current local default" : "Captured default").font(.caption2).foregroundStyle(.secondary)
                        }
                    }.padding(12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(alignment: .leading) {
                        if ["Enabled", "Disabled", "Unknown"].contains(item.value) {
                            RoundedRectangle(cornerRadius: 2).fill(item.color).frame(width: 3).padding(.vertical, 5)
                        }
                    }
                }
            }
        }
    }
}

/// Equal-width adaptive columns with a common content-driven tile height.
struct VaultTileGrid: Layout {
    var minimum: CGFloat
    var spacing: CGFloat = 10
    private func metrics(_ width: CGFloat, _ subviews: Subviews) -> (Int, CGFloat, CGFloat) {
        let columns = max(1, Int((width + spacing) / (minimum + spacing)))
        let cell = max(0, (width - CGFloat(columns - 1) * spacing) / CGFloat(columns))
        let height = subviews.map { $0.sizeThatFits(.init(width: cell, height: nil)).height }.max() ?? 0
        return (columns, cell, height)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? minimum * CGFloat(max(1, subviews.count))
        let (columns, _, height) = metrics(width, subviews)
        let rows = (subviews.count + columns - 1) / columns
        return CGSize(width: width, height: CGFloat(rows) * height + CGFloat(max(0, rows - 1)) * spacing)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (columns, cell, height) = metrics(bounds.width, subviews)
        for (index, view) in subviews.enumerated() {
            view.place(at: CGPoint(x: bounds.minX + CGFloat(index % columns) * (cell + spacing),
                                   y: bounds.minY + CGFloat(index / columns) * (height + spacing)),
                       anchor: .topLeading, proposal: .init(width: cell, height: height))
        }
    }
}
