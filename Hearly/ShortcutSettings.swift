import SwiftUI

struct ShortcutSettings: View {
    let shortcuts: Shortcuts

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Atalhos globais").font(.title3.bold())
                Spacer()
                Button("Restaurar padrões") { shortcuts.restoreDefaults() }
            }
            Text("Use os atalhos mesmo com outro app em foco. Só o painel tem atalho fora de uma sessão.")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(SessionCommand.allCases, id: \.self) { command in
                        if command != .panel { Divider() }
                        row(command)
                    }
                }
                .padding(.horizontal, 12)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: shortcuts.issues.isEmpty ? 180 : .infinity)
            if let notice = shortcuts.notice {
                Label(notice, systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("⌃ Control     ⌥ Option     ⇧ Shift     ⌘ Command")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func binding<Value>(_ action: SessionCommand, _ path: WritableKeyPath<Shortcut, Value>) -> Binding<Value> {
        Binding(get: { shortcuts[action][keyPath: path] }, set: { value in
            var edit = shortcuts[action]
            edit[keyPath: path] = value
            shortcuts.change(action, to: edit)
        })
    }

    private func row(_ command: SessionCommand) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Toggle(command.title, isOn: binding(command, \.enabled))
                    .toggleStyle(.switch).controlSize(.small).labelsHidden()
                    .accessibilityLabel(command.title)
                Text(command.title).lineLimit(1)
                Spacer(minLength: 0)
                Picker("Modificadores", selection: binding(command, \.modifiers)) {
                    ForEach(Shortcut.Modifiers.allCases, id: \.self) { flags in
                        Text(flags.rawValue).tag(flags).accessibilityLabel(flags.name)
                    }
                }.labelsHidden().frame(width: 94)
                    .help(shortcuts[command].modifiers.name)
                    .accessibilityLabel("Modificadores para " + command.title)
                Picker("Tecla", selection: binding(command, \.key)) {
                    ForEach(Shortcut.keys, id: \.self) { Text($0).tag($0) }
                }.labelsHidden().frame(width: 58)
                    .accessibilityLabel("Tecla para " + command.title)
            }.frame(minHeight: 44)
            if let issue = shortcuts.issues[command] {
                HStack {
                    Text(issue.message).font(.caption).foregroundStyle(.orange)
                    Spacer()
                    Button("Tentar de novo") { shortcuts.change(command, to: shortcuts[command]) }
                        .controlSize(.small)
                }.padding(.bottom, 6)
            }
        }
    }
}
