import AVFoundation
import Foundation
import Speech

/// Transforma o áudio em texto. Tenta primeiro o reconhecimento novo do iOS 26, que roda no aparelho.
/// Se ele não servir, usa o anterior, também no aparelho quando houver suporte.
enum Transcritor {
    struct Resultado: Sendable {
        let texto: String
        let noAparelho: Bool
    }

    enum Falha: LocalizedError {
        case semPermissao, indisponivel, nadaEntendido

        var errorDescription: String? {
            switch self {
            case .semPermissao: return "O app não tem permissão para reconhecer fala. Libere em Ajustes do iPhone > Apps > \(AppInfo.nome) > Reconhecimento de Fala."
            case .indisponivel: return "O reconhecimento de voz em português não está disponível agora. Conecte-se à internet para baixar o idioma e tente de novo, ou escreva os lançamentos."
            case .nadaEntendido: return "Não consegui ouvir nenhuma palavra. Fale mais perto do microfone e tente de novo."
            }
        }
    }

    private static let idioma = Locale(identifier: "pt_BR")

    static func transcrever(_ arquivo: URL) async throws -> Resultado {
        var texto = ""
        var noAparelho = true
        do {
            texto = try await reconhecimentoNovo(arquivo)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            texto = ""
        }
        if texto.semEspacosNasPontas.isEmpty {
            try Task.checkCancellation()
            (texto, noAparelho) = try await reconhecimentoAnterior(arquivo)
        }
        let limpo = texto.semEspacosNasPontas
        guard !limpo.isEmpty else { throw Falha.nadaEntendido }
        return Resultado(texto: limpo, noAparelho: noAparelho)
    }

    /// Baixa o idioma com antecedência, para a primeira gravação não demorar. Erros aqui não importam.
    static func prepararIdioma() async {
        guard SpeechTranscriber.isAvailable,
              let local = await SpeechTranscriber.supportedLocale(equivalentTo: idioma) else { return }
        let modulo = SpeechTranscriber(locale: local, preset: .transcription)
        try? await AssetInventory.assetInstallationRequest(supporting: [modulo])?.downloadAndInstall()
    }

    private static func reconhecimentoNovo(_ arquivo: URL) async throws -> String {
        guard SpeechTranscriber.isAvailable,
              let local = await SpeechTranscriber.supportedLocale(equivalentTo: idioma) else { throw Falha.indisponivel }
        let modulo = SpeechTranscriber(locale: local, preset: .transcription)
        if let pedido = try await AssetInventory.assetInstallationRequest(supporting: [modulo]) {
            try await pedido.downloadAndInstall()
        }
        let analisador = SpeechAnalyzer(modules: [modulo])
        async let partes: String = {
            var tudo = ""
            for try await parte in modulo.results { tudo += String(parte.text.characters) }
            return tudo
        }()
        let audio = try AVAudioFile(forReading: arquivo)
        if let fim = try await analisador.analyzeSequence(from: audio) {
            try await analisador.finalizeAndFinish(through: fim)
        } else {
            await analisador.cancelAndFinishNow()
        }
        return try await partes
    }

    private static func reconhecimentoAnterior(_ arquivo: URL) async throws -> (String, Bool) {
        let permissao = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) }
        }
        guard permissao == .authorized else { throw Falha.semPermissao }
        guard let reconhecedor = SFSpeechRecognizer(locale: idioma), reconhecedor.isAvailable else { throw Falha.indisponivel }
        let noAparelho = reconhecedor.supportsOnDeviceRecognition
        let pedido = SFSpeechURLRecognitionRequest(url: arquivo)
        pedido.requiresOnDeviceRecognition = noAparelho
        pedido.shouldReportPartialResults = false
        pedido.addsPunctuation = true

        let resposta = RespostaUnica()
        let texto: String = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { c in
                resposta.guardar(c)
                resposta.tarefa = reconhecedor.recognitionTask(with: pedido) { resultado, erro in
                    if let resultado, resultado.isFinal {
                        resposta.responder(.success(resultado.bestTranscription.formattedString))
                    } else if let erro {
                        // 1110 = "nenhuma fala detectada".
                        let semFala = (erro as NSError).code == 1110
                        resposta.responder(.failure(semFala ? Falha.nadaEntendido : Falha.indisponivel))
                    }
                }
            }
        } onCancel: {
            resposta.tarefa?.cancel()
            resposta.responder(.failure(CancellationError()))
        }
        return (texto, noAparelho)
    }

    /// O reconhecedor antigo pode avisar mais de uma vez. Esta classe garante uma única resposta.
    private final class RespostaUnica: @unchecked Sendable {
        private let trava = NSLock()
        private var continuacao: CheckedContinuation<String, Error>?
        private var antecipada: Result<String, Error>?
        var tarefa: SFSpeechRecognitionTask?

        func guardar(_ c: CheckedContinuation<String, Error>) {
            trava.lock()
            let pronta = antecipada
            if pronta == nil { continuacao = c }
            trava.unlock()
            if let pronta { c.resume(with: pronta) }
        }

        func responder(_ r: Result<String, Error>) {
            trava.lock()
            let c = continuacao
            continuacao = nil
            if c == nil && antecipada == nil { antecipada = r }
            trava.unlock()
            c?.resume(with: r)
        }
    }
}
