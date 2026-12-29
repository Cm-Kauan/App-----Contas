import AppIntents

/// "Falar lançamento": pode ser usado na Siri, no app Atalhos, no Botão de Ação e na Tela Bloqueada.
struct FalarLancamento: AppIntent {
    static let title: LocalizedStringResource = "Falar lançamento"
    static let description = IntentDescription("Abre o app já gravando, para você falar gastos, entradas e investimentos.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Navegador.unico.gravarQuandoPuder = true
        return .result()
    }
}

struct AtalhosDoApp: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: FalarLancamento(),
                    phrases: ["Falar lançamento no \(.applicationName)", "Registrar gasto no \(.applicationName)"],
                    shortTitle: "Falar lançamento", systemImageName: "mic.fill")
    }
}
