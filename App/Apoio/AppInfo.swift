import Foundation

enum AppInfo {
    /// Vem de `NOME_DO_APP`, no project.yml. É o único lugar onde o nome é definido.
    static let nome = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Finanças"
    static let versao = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
}
