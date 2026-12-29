import FinancasCore
import Foundation
import UIKit

/// Grava uma cópia dos dados em uma pasta escolhida pela pessoa, sempre que ela sai do app.
///
/// A pasta fica fora do app (iCloud Drive ou No Meu iPhone), porque apagar o app apaga tudo o que está dentro dele.
/// Cada dia tem um arquivo, atualizado ao longo do dia. Ficam guardados os 14 mais recentes.
@MainActor
enum BackupAutomatico {
    static let chaveNomeDaPasta = "backupAutomaticoPasta"
    static let chaveUltimo = "backupAutomaticoUltimo"
    static let chaveErro = "backupAutomaticoErro"
    private static let chavePasta = "backupAutomaticoMarcador"
    private static let chaveArquivo = "backupAutomaticoArquivo"
    private static let chaveDia = "backupAutomaticoDia"
    private nonisolated static let quantosGuardar = 14

    /// O que já foi gravado desde que o app abriu. Evita regravar sem mudanças.
    private static var gravados: DadosFinanceiros?
    private static var salvando = false
    private static var tarefa = UIBackgroundTaskIdentifier.invalid

    static func escolher(_ pasta: URL) throws {
        let liberado = pasta.startAccessingSecurityScopedResource()
        defer { if liberado { pasta.stopAccessingSecurityScopedResource() } }
        let marcador = try pasta.bookmarkData()
        desligar()
        UserDefaults.standard.set(marcador, forKey: chavePasta)
        UserDefaults.standard.set(pasta.lastPathComponent, forKey: chaveNomeDaPasta)
    }

    /// Para de gravar. Os arquivos que já estão na pasta continuam lá.
    static func desligar() {
        for chave in [chavePasta, chaveNomeDaPasta, chaveUltimo, chaveErro] { UserDefaults.standard.removeObject(forKey: chave) }
        comecarArquivoNovo()
    }

    /// O próximo backup não substitui o arquivo de hoje.
    static func comecarArquivoNovo() {
        UserDefaults.standard.removeObject(forKey: chaveArquivo)
        gravados = nil
    }

    static func salvar(_ loja: Loja) async {
        let preferencias = UserDefaults.standard
        let dados = loja.dados
        // Um app vazio, recém-instalado, não tem o que guardar.
        guard let marcador = preferencias.data(forKey: chavePasta), !dados.semConteudo, dados != gravados, !salvando else { return }
        salvando = true
        // Pede ao iPhone alguns segundos para terminar, mesmo com o app já fora da tela.
        tarefa = UIApplication.shared.beginBackgroundTask { MainActor.assumeIsolated { encerrarTarefa() } }
        defer {
            salvando = false
            encerrarTarefa()
        }
        do {
            let conteudo = try Backup.exportar(dados)
            let nome = arquivoDeHoje()
            let renovado = try await Task.detached { try gravar(conteudo, nome: nome, marcador: marcador) }.value
            // A pasta pode ter sido trocada ou desligada durante a gravação.
            guard preferencias.data(forKey: chavePasta) == marcador else { return }
            if let renovado { preferencias.set(renovado, forKey: chavePasta) }
            gravados = dados
            preferencias.set(Date().timeIntervalSince1970, forKey: chaveUltimo)
            preferencias.removeObject(forKey: chaveErro)
        } catch {
            guard preferencias.data(forKey: chavePasta) == marcador else { return }
            // Avisa na primeira falha. Depois, o problema continua visível em Ajustes.
            if preferencias.string(forKey: chaveErro) == nil {
                loja.erro = "O backup automático não foi salvo. Seus dados continuam no app. Em Ajustes, escolha a pasta de novo. (\(error.localizedDescription))"
            }
            preferencias.set(error.localizedDescription, forKey: chaveErro)
        }
    }

    private static func arquivoDeHoje() -> String {
        let preferencias = UserDefaults.standard
        let hoje = Dia.hoje.codigo
        if preferencias.integer(forKey: chaveDia) == hoje, let nome = preferencias.string(forKey: chaveArquivo) { return nome }
        let nome = Backup.nomeAutomatico(em: Date())
        preferencias.set(nome, forKey: chaveArquivo)
        preferencias.set(hoje, forKey: chaveDia)
        return nome
    }

    private static func encerrarTarefa() {
        guard tarefa != .invalid else { return }
        UIApplication.shared.endBackgroundTask(tarefa)
        tarefa = .invalid
    }

    /// Roda fora da tela principal, porque o iCloud pode demorar. Devolve o acesso renovado, se o antigo venceu.
    private nonisolated static func gravar(_ conteudo: Data, nome: String, marcador: Data) throws -> Data? {
        var vencido = false
        let pasta = try URL(resolvingBookmarkData: marcador, bookmarkDataIsStale: &vencido)
        let liberado = pasta.startAccessingSecurityScopedResource()
        defer { if liberado { pasta.stopAccessingSecurityScopedResource() } }

        var erroDeAcesso: NSError?
        var erroAoGravar: Error?
        NSFileCoordinator().coordinate(writingItemAt: pasta.appending(path: nome), options: .forReplacing, error: &erroDeAcesso) { destino in
            do { try conteudo.write(to: destino, options: .atomic) } catch { erroAoGravar = error }
        }
        if let erro = erroDeAcesso ?? erroAoGravar { throw erro }

        // A limpeza é secundária: se falhar, o backup de hoje já está salvo.
        let nomes = (try? FileManager.default.contentsOfDirectory(atPath: pasta.path(percentEncoded: false))) ?? []
        for antigo in Backup.automaticosParaApagar(nomes, manter: quantosGuardar) {
            try? FileManager.default.removeItem(at: pasta.appending(path: antigo))
        }
        guard vencido else { return nil }
        return try? pasta.bookmarkData()
    }
}
