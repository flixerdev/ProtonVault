import SwiftUI

struct VaultActionStyle: ButtonStyle {
    var primary = false
    var accent: Color = .accentColor
    var foreground: Color? = nil
    var neutralFill: Color = Color.primary.opacity(0.06)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold))
            .padding(.horizontal, 13)
            .frame(minHeight: 36)
            .foregroundStyle(primary && enabled ? Color.white : (foreground ?? Color.primary))
            .background(primary && enabled ? accent : neutralFill, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(primary ? 0 : 0.09)))
            .overlay(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(hovered && enabled ? 0.05 : 0)))
            .opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.42)
            .scaleEffect(configuration.isPressed && enabled && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.13), value: configuration.isPressed)
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: hovered)
    }
}

struct VaultTabBar: View {
    @Binding var selection: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var tabs = ["Presets", "Configuration", "Game Info", "Notes"]
    var icons = ["square.stack.3d.up", "slider.horizontal.3", "info.circle", "note.text"]
    var height: CGFloat = 36
    @State private var hovered: Int?
    var body: some View {
        GeometryReader { proxy in
            let gap: CGFloat = 5
            let width = max(0, (proxy.size.width - gap * CGFloat(tabs.count - 1)) / CGFloat(tabs.count))
            let selected = tabs.firstIndex(of: selection) ?? 0
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.accentColor)
                    .frame(width: width, height: height)
                    .offset(x: CGFloat(selected) * (width + gap))
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: selected)
                    .allowsHitTesting(false)
                HStack(spacing: gap) {
                    ForEach(tabs.indices, id: \.self) { i in
                        Button { selection = tabs[i] } label: {
                            HStack(spacing: 6) {
                                if icons.indices.contains(i) { Image(systemName: icons[i]) }
                                Text(tabs[i])
                            }
                                .font(.callout.weight(.medium))
                                .foregroundStyle(selected == i ? Color.white : Color.primary)
                                .lineLimit(1)
                                .frame(width: width, height: height)
                                .background(hovered == i && selected != i ? Color.primary.opacity(0.06) : .clear,
                                            in: RoundedRectangle(cornerRadius: 8))
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                            .onHover { hovered = $0 ? i : nil }
                            .accessibilityLabel(tabs[i])
                            .accessibilityAddTraits(selected == i ? .isSelected : [])
                    }
                }
            }
        }.frame(height: height).padding(4)
            .background(VaultTheme.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.09)))
    }
}

struct TabContentFade: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false
    func body(content: Content) -> some View {
        content.opacity(reduceMotion || visible ? 1 : 0.90)
            .onAppear { withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) { visible = true } }
    }
}

/// Only the incoming page animates; the previous page is removed immediately.
struct QuickPageAppearance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false
    func body(content: Content) -> some View {
        content.opacity(reduceMotion || visible ? 1 : 0.9)
            .offset(y: reduceMotion || visible ? 0 : 4)
            .onAppear {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) { visible = true }
            }
    }
}


struct VaultNavigationStyle: ButtonStyle {
    let selected: Bool
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(selected ? Color.accentColor : Color.primary.opacity(hovered ? 0.07 : 0),
                        in: RoundedRectangle(cornerRadius: 9))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .onHover { hovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: hovered)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: selected)
    }
}


struct VaultSearchField: View {
    let prompt: String
    @Binding var text: String
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(prompt, text: $text).textFieldStyle(.plain).focused($focused)
            if !text.isEmpty {
                Button {
                    text = ""
                    focused = true
                } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 26, height: 26).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Clear search")
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 10).frame(height: 34)
        .background(VaultTheme.surface, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(focused ? Color.accentColor : VaultTheme.stroke))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: focused)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: text.isEmpty)
    }
}
