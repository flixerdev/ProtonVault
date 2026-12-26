import Foundation

/// Community data is declarative, not a shell command. Only these explicitly
/// supported values cross the network; custom commands and paths never do.
struct CommunityConfiguration: Codable, Equatable {
    let compatTool: String
    let settings: [String: String]

    static let values: [String: Set<String>] = [
        "CX_GRAPHICS_BACKEND": ["dxmt", "d3dmetal", "dxvk", "wined3d", "auto"],
        "CX_X86_EMULATOR": ["fex", "crossarch", "auto"],
        "WINEMSYNC": ["0", "1"],
        "FEX_X87REDUCEDPRECISION": ["0", "1"],
        "D3DM_ENABLE_METALFX": ["0", "1"],
        "MTL_HUD_ENABLED": ["0", "1"],
        "NOTPROTON_RETINA": ["0", "1"],
        "NOTPROTON_RETINA_DPI": ["0", "1"],
        "NOTPROTON_RAW_CONTROLLERS": ["0", "1"],
        "NOTPROTON_DISABLE_HIDRAW": ["0", "1"],
        "NOTPROTON_GAME_MODE": ["0", "1"],
        "NOTPROTON_MFXSWITCH_DEFAULT": ["0", "1"]
    ]

    static func validTool(_ tool: String) -> Bool {
        tool.isEmpty || (tool.hasPrefix("notproton-") && tool.utf8.count > 10 && tool.utf8.count <= 120 && tool.utf8.allSatisfy { (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || [45,46,95].contains($0) })
    }

    var isValid: Bool {
        Self.validTool(compatTool) && settings.allSatisfy { Self.values[$0.key]?.contains($0.value) == true }
    }

    static func capture(_ preset: Preset) -> Self {
        var settings: [String: String] = [:]
        if let options = LaunchOptionEditor(preset.launch_options) {
            for key in values.keys {
                if let value = options.value(key), values[key]?.contains(value) == true {
                    settings[key] = value
                }
            }
        }
        let tool = validTool(preset.compat_tool) ? preset.compat_tool : ""
        return Self(compatTool: tool, settings: settings)
    }

    /// Older posts only report backend and translation. Convert recognized
    /// labels into a partial starting point, never infer a compatibility tool.
    static func reported(_ backend: String) -> Self {
        let parts = backend.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        var settings: [String: String] = [:]
        if let graphics = parts.first, ["dxmt", "d3dmetal", "dxvk", "wined3d"].contains(graphics) {
            settings["CX_GRAPHICS_BACKEND"] = graphics
        }
        if parts.count == 2, ["fex", "crossarch"].contains(parts[1]) {
            settings["CX_X86_EMULATOR"] = parts[1]
        }
        return Self(compatTool: "", settings: settings)
    }

    var launchOptions: String {
        guard isValid, !settings.isEmpty else { return "" }
        return (settings.keys.sorted().map { $0 + "=" + settings[$0]! } + ["%command%"]).joined(separator: " ")
    }

    func makePreset(appid: String, game: String, title: String, installedTools: Set<String>) throws -> Preset {
        guard isValid else { throw VaultFailure(message: "This community configuration contains unsupported values.") }
        let preset = Preset(appid: appid, game_name: game, name: title,
                            launch_options: launchOptions,
                            compat_tool: installedTools.contains(compatTool) ? compatTool : "",
                            executable_name: "")
        try Vault.validatePreset(preset, appid: appid)
        return preset
    }
}
