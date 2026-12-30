import AppKit
import ServiceManagement
import SwiftUI

@MainActor
struct MenuView: View {
    @ObservedObject var controller: SwitchController
    @State private var search = ""
    @State private var tableWidth: CGFloat?
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError = false
    let quit: () -> Void

    private let rowHeight: CGFloat = 46
    private let visibleRows = 7
    private var enabled: Bool { controller.memory.preferences.enabled }
    private var missing: [Language] {
        Language.allCases.filter { controller.catalog.preferred($0) == nil }
    }

    var body: some View {
        let rules = controller.memory.sortedRules
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let showSearch = rules.count > visibleRows
        let filtered = rules.filter {
            !showSearch || query.isEmpty || $0.app.name.localizedStandardContains(query)
                || $0.id.localizedCaseInsensitiveContains(query)
        }
        VStack(spacing: 0) {
            header
            if !missing.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text("请在系统中添加\(missing.map(\.label).joined(separator: "和"))输入法")
                    Spacer()
                    Button("键盘设置") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.link)
                }
                .font(.system(size: 12))
                .padding(.bottom, 12)
            }
            if showSearch { searchField }
            if rules.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "keyboard")
                        .font(.system(size: 26)).foregroundStyle(.secondary)
                    Text(enabled ? "切换到任意应用，开始记忆输入法" : "还没有应用记录")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 96)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    columns(count: rules.count).frame(width: tableWidth)
                    list(filtered)
                }
            }

            HStack(spacing: 6) {
                Image(systemName: !enabled ? "pause.circle" : "lock.fill")
                    .font(.system(size: 11, weight: .medium))
                Text(!enabled ? "已暂停记忆和自动切换，仍可编辑列表。"
                     : controller.warning ?? "锁定后，每次进入该应用都使用指定的输入法。")
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .padding(.vertical, 13)
            Divider()
            footer
        }
        .padding(.horizontal, 16)
        .frame(width: 376)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            loginStatus = SMAppService.mainApp.status
        }
    }

    private var header: some View {
        HStack(spacing: 7) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 36, height: 36)
                .padding(.leading, -3)
            Text("AutoSwitch")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
            Spacer()
            Toggle("自动切换", isOn: Binding(get: { enabled }, set: { controller.setEnabled($0) }))
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.system(size: 12))
                .help(enabled ? "暂停记录和切换输入法" : "继续记录和切换输入法")
                .accessibilityIdentifier("autoSwitch")
        }
        .padding(.top, 13)
        .padding(.bottom, 15)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("搜索应用", text: $search)
                .textFieldStyle(.plain)
                .accessibilityIdentifier("appSearch")
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain).accessibilityLabel("清空搜索")
            }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 9)
        .frame(height: 30)
        .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
        .padding(.bottom, 11)
    }

    private func columns(count: Int) -> some View {
        HStack(spacing: 8) {
            Text("已记录的应用 · \(count)")
            Spacer(minLength: 0)
            Text("输入法").frame(width: 104)
            Text("锁定").frame(width: 30)
        }
        .font(.system(size: 11.5, weight: .medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .padding(.bottom, 7)
    }

    private func list(_ filtered: [AppRule]) -> some View {
        let height = rowHeight * CGFloat(filtered.isEmpty ? 2 : min(visibleRows, filtered.count))
        return ScrollView {
            LazyVStack(spacing: 0) {
                if filtered.isEmpty {
                    Text("没有匹配的应用")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: height)
                }
                ForEach(filtered) { rule in
                    AppRow(rule: rule, current: rule.id == controller.memory.active?.id,
                           catalog: controller.catalog,
                           choose: { controller.choose($0, for: rule.id) },
                           toggleLock: { controller.toggleLock(rule.id) },
                           forget: { controller.forget(rule.id) })
                        .frame(height: rowHeight)
                        .overlay(alignment: .bottom) {
                            if rule.id != filtered.last?.id {
                                Divider().padding(.leading, 46).opacity(0.65)
                            }
                        }
                }
            }
            // Legacy scroll bars consume width, overlay scroll bars do not.
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { tableWidth = $0 }
        }
        .scrollDisabled(filtered.count <= visibleRows)
        .frame(height: height)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.8))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(.primary.opacity(0.08), lineWidth: 1))
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Toggle("登录时启动", isOn: Binding(
                    get: { loginStatus == .enabled },
                    set: { configureLogin($0) }
                ))
                .toggleStyle(.switch).controlSize(.small)
                .accessibilityIdentifier("startAtLogin")
                Spacer()
                Button(action: quit) {
                    Label("退出", systemImage: "power")
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("退出 AutoSwitch")
                .accessibilityIdentifier("quit")
            }
            if loginStatus == .requiresApproval || loginError {
                HStack {
                    Text(loginError ? "无法更改登录设置。" : "请允许 AutoSwitch 在登录时启动。")
                    Spacer()
                    Button("登录项设置") { SMAppService.openSystemSettingsLoginItems() }
                        .buttonStyle(.link)
                }
                .foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 12))
        .padding(.vertical, 13)
    }

    private func configureLogin(_ enabled: Bool) {
        loginError = false
        let service = SMAppService.mainApp
        do {
            if enabled {
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                } else if service.status != .enabled {
                    try service.register()
                }
            } else if service.status == .enabled {
                try service.unregister()
            }
        } catch {
            loginError = service.status != .requiresApproval
        }
        loginStatus = service.status
    }
}

private struct AppRow: View {
    let rule: AppRule
    let current: Bool
    let catalog: SourceCatalog
    let choose: (Language) -> Void
    let toggleLock: () -> Void
    let forget: () -> Void

    @State private var hoveringLock = false
    @Environment(\.colorScheme) private var scheme
    private var lockLabel: String { rule.locked ? "解锁" : "锁定" }
    private var emphasis: Color {
        scheme == .dark ? Color(red: 0.52, green: 0.77, blue: 1)
                        : Color(red: 0.04, green: 0.34, blue: 0.77)
    }
    private var selectionFill: Color {
        guard scheme == .dark else { return .white }
        return rule.locked ? Color(red: 0.12, green: 0.24, blue: 0.39) : Color(white: 0.36)
    }

    var body: some View {
        HStack(spacing: 8) {
            AppIcon(id: rule.id)
            VStack(alignment: .leading, spacing: 1) {
                Text(rule.app.name)
                    .font(.system(size: 13, weight: .medium))
                    .minimumScaleFactor(0.9)
                    .lineLimit(1).truncationMode(.tail)
                if current {
                    Text("当前应用")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(emphasis)
                }
            }
            .help("\(rule.app.name) · \(rule.id)")
            Spacer(minLength: 0)
            languages
            Button(action: toggleLock) {
                Image(systemName: rule.locked ? "lock.fill" : "lock.open")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(rule.locked ? emphasis : Color.secondary)
                    .frame(width: 30, height: 28)
                    .background(
                        rule.locked ? Color.blue.opacity(hoveringLock ? 0.2 : 0.1)
                                    : Color.primary.opacity(hoveringLock ? 0.08 : 0),
                        in: RoundedRectangle(cornerRadius: 8)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hoveringLock = $0 }
            .help(rule.locked ? "解锁后自动记忆输入法" : "锁定为\(rule.source.language.label)")
            .accessibilityLabel("\(lockLabel)\(rule.app.name)的输入法")
            .accessibilityValue(rule.locked ? "已锁定" : "未锁定")
            .accessibilityIdentifier("lock.\(rule.id)")
        }
        .padding(.horizontal, 10)
        .contentShape(Rectangle())
        .contextMenu {
            Button("\(lockLabel)输入法", action: toggleLock)
            Divider()
            Button("移除记录", role: .destructive, action: forget).disabled(rule.locked)
        }
    }

    private var languages: some View {
        HStack(spacing: 0) {
            ForEach(Language.allCases, id: \.self) { language in
                let selected = language == rule.source.language
                let unavailable = catalog.preferred(language) == nil
                Button { choose(language) } label: {
                    Text(language.label)
                        .font(.system(size: 12, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? (rule.locked ? emphasis : .primary) : Color.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(selectionFill)
                                    .shadow(color: .black.opacity(0.12), radius: 1.5, y: 0.6)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(LanguageButtonStyle())
                .disabled(rule.locked || unavailable)
                .help(rule.locked ? "请先解锁再修改" :
                        (unavailable ? "请先在系统中添加\(language.label)输入法" : "为\(rule.app.name)选择\(language.label)"))
                .accessibilityLabel("\(rule.app.name)使用\(language.label)")
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("\(language.rawValue).\(rule.id)")
            }
        }
        .padding(2)
        .frame(width: 104, height: 28)
        .background(.primary.opacity(scheme == .dark ? 0.1 : 0.07),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

// Keep the saved language legible even when a lock disables both buttons.
private struct LanguageButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.65 : 1)
    }
}

private struct AppIcon: View {
    let id: String
    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable()
            } else {
                Image(systemName: "app.dashed").resizable().foregroundStyle(.secondary)
            }
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
        .task(id: id) {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                image = NSWorkspace.shared.icon(forFile: url.path)
            }
        }
    }
}
