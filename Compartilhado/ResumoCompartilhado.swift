import Foundation

/// O pouco que o widget precisa saber. O app grava; o widget só lê.
struct ResumoCompartilhado: Codable, Equatable {
    var mes: Int
    var nomeDoMes: String
    var disponivel: String
    var entradas: String
    var saidas: String
    var negativo: Bool

    private static let arquivo = "resumo-do-mes.json"

    static func ler() -> ResumoCompartilhado? {
        guard let pasta = GrupoCompartilhado.pasta,
              let dados = try? Data(contentsOf: pasta.appending(path: arquivo)) else { return nil }
        return try? JSONDecoder().decode(ResumoCompartilhado.self, from: dados)
    }

    /// Devolve `false` quando o grupo não existe (Apple ID gratuito sem App Group, por exemplo).
    @discardableResult
    func gravar() -> Bool {
        guard let pasta = GrupoCompartilhado.pasta, let dados = try? JSONEncoder().encode(self) else { return false }
        return (try? dados.write(to: pasta.appending(path: Self.arquivo), options: .atomic)) != nil
    }
}

/// Pasta comum ao app e ao widget (App Group).
///
/// Ao reassinar com um Apple ID gratuito, o Sideloadly pode trocar o nome do grupo. Por isso, além do
/// nome original, procuramos os grupos listados no perfil de instalação que vem dentro do app.
enum GrupoCompartilhado {
    static let original = "group.com.cmkauan.appfinancas"

    static let pasta: URL? = ([original] + gruposDoPerfil()).lazy
        .compactMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }.first

    private static func gruposDoPerfil() -> [String] {
        guard let endereco = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let dados = try? Data(contentsOf: endereco),
              let inicio = dados.range(of: Data("<?xml".utf8)),
              let fim = dados.range(of: Data("</plist>".utf8), in: inicio.lowerBound..<dados.endIndex),
              let perfil = try? PropertyListSerialization.propertyList(from: dados[inicio.lowerBound..<fim.upperBound], format: nil) as? [String: Any],
              let direitos = perfil["Entitlements"] as? [String: Any] else { return [] }
        return direitos["com.apple.security.application-groups"] as? [String] ?? []
    }
}
