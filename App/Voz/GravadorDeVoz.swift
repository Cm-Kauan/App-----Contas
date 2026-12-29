import AVFoundation
import Observation

/// Grava a fala em um arquivo temporário. O arquivo é apagado logo depois da transcrição.
@MainActor
@Observable
final class GravadorDeVoz {
    enum Falha: LocalizedError {
        case semPermissao, naoComecou

        var errorDescription: String? {
            switch self {
            case .semPermissao: return "O app não tem permissão para usar o microfone. Libere em Ajustes do iPhone > Apps > \(AppInfo.nome) > Microfone."
            case .naoComecou: return "Não foi possível começar a gravação. Encerre ligações ou outros apps que usam o microfone e tente de novo."
            }
        }
    }

    static let duracaoMaxima: TimeInterval = 180

    private(set) var segundos: TimeInterval = 0
    /// Volume recente, de 0 a 1, para desenhar a onda.
    private(set) var niveis = [Double](repeating: 0, count: 32)
    /// Ficou `true` quando a gravação parou sozinha (tempo máximo ou ligação).
    private(set) var parouSozinho = false

    @ObservationIgnored private var gravador: AVAudioRecorder?
    @ObservationIgnored private var medicao: Task<Void, Never>?

    func comecar() async throws {
        guard await AVAudioApplication.requestRecordPermission() else { throw Falha.semPermissao }
        try Task.checkCancellation()
        let sessao = AVAudioSession.sharedInstance()
        try sessao.setCategory(.record, mode: .default)
        try sessao.setActive(true)

        let endereco = FileManager.default.temporaryDirectory.appending(path: "fala-\(UUID().uuidString).wav")
        let g = try AVAudioRecorder(url: endereco, settings: [
            AVFormatIDKey: Int(kAudioFormatLinearPCM), AVSampleRateKey: 16_000, AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
        ])
        g.isMeteringEnabled = true
        guard g.record(forDuration: Self.duracaoMaxima) else { throw Falha.naoComecou }
        gravador = g
        medicao = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(80))
                guard !Task.isCancelled, let self else { return }
                self.medir()
            }
        }
    }

    private func medir() {
        guard let gravador, !parouSozinho else { return }
        guard gravador.isRecording else {
            parouSozinho = true
            return
        }
        segundos = gravador.currentTime
        gravador.updateMeters()
        // De -50 dB (silêncio) a 0 dB (alto) para 0...1.
        let nivel = min(max((Double(gravador.averagePower(forChannel: 0)) + 50) / 50, 0), 1)
        niveis = niveis.dropFirst() + [nivel]
    }

    /// Termina e devolve o arquivo gravado.
    func terminar() -> URL? {
        let endereco = gravador?.url
        encerrar()
        return endereco
    }

    func cancelar() {
        let endereco = gravador?.url
        encerrar()
        if let endereco { try? FileManager.default.removeItem(at: endereco) }
    }

    private func encerrar() {
        medicao?.cancel()
        medicao = nil
        gravador?.stop()
        gravador = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
