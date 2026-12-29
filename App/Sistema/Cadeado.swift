import LocalAuthentication
import Observation
import SwiftUI
import UIKit

/// Bloqueio por Face ID (com a senha do iPhone como alternativa) e proteção da tela de troca de apps.
///
/// A proteção usa uma janela própria, acima de tudo, porque uma camada comum ficaria
/// atrás dos formulários abertos.
@MainActor
@Observable
final class Cadeado {
    static let chave = "bloqueioAtivo"

    private(set) var bloqueado = UserDefaults.standard.bool(forKey: Cadeado.chave)
    private(set) var autenticando = false
    var mensagem: String?

    @ObservationIgnored private var janela: UIWindow?
    @ObservationIgnored private var jaPediu = false

    var ativado: Bool { UserDefaults.standard.bool(forKey: Self.chave) }

    func mudou(para fase: ScenePhase) {
        switch fase {
        case .active:
            if bloqueado {
                cobrir()
                if !jaPediu { Task { await desbloquear() } }
            } else {
                descobrir()
            }
        case .inactive:
            cobrir()
        case .background:
            if ativado { bloqueado = true }
            jaPediu = false
            mensagem = nil
            cobrir()
        @unknown default:
            break
        }
    }

    func desbloquear() async {
        guard bloqueado, !autenticando else { return }
        jaPediu = true
        if await autenticar(motivo: "Desbloquear seus dados financeiros") {
            bloqueado = false
            mensagem = nil
            if UIApplication.shared.applicationState == .active { descobrir() }
        }
    }

    /// Liga ou desliga o bloqueio. Exige autenticação nos dois casos. Devolve o estado final.
    func definir(ativo: Bool) async -> Bool {
        if await autenticar(motivo: ativo ? "Ativar o bloqueio do app" : "Desativar o bloqueio do app") {
            UserDefaults.standard.set(ativo, forKey: Self.chave)
            mensagem = nil
        }
        return ativado
    }

    private func autenticar(motivo: String) async -> Bool {
        autenticando = true
        defer { autenticando = false }
        let contexto = LAContext()
        var erro: NSError?
        // .deviceOwnerAuthentication = Face ID e, se falhar, a senha do iPhone.
        guard contexto.canEvaluatePolicy(.deviceOwnerAuthentication, error: &erro) else {
            mensagem = "Este iPhone está sem senha. Crie uma em Ajustes do iPhone > Face ID e Código e tente de novo."
            return false
        }
        do {
            return try await contexto.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: motivo)
        } catch {
            mensagem = "Não foi possível confirmar que é você. Tente de novo."
            return false
        }
    }

    // MARK: Janela de proteção

    private func cobrir() {
        guard janela == nil,
              let cena = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let nova = UIWindow(windowScene: cena)
        nova.windowLevel = .alert + 1
        let tela = UIHostingController(rootView: TelaProtegida(cadeado: self))
        tela.view.accessibilityViewIsModal = true
        nova.rootViewController = tela
        nova.isHidden = false
        janela = nova
    }

    private func descobrir() {
        janela?.isHidden = true
        janela = nil
    }
}

private struct TelaProtegida: View {
    let cadeado: Cadeado

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: cadeado.bloqueado ? "lock.fill" : "eye.slash.fill").font(.system(size: 52)).foregroundStyle(Cor.destaque)
                .accessibilityHidden(true)
            Text(AppInfo.nome).font(.title2.bold())
            if cadeado.bloqueado {
                if let mensagem = cadeado.mensagem {
                    Text(mensagem).multilineTextAlignment(.center).foregroundStyle(.secondary)
                }
                Button("Desbloquear") { Task { await cadeado.desbloquear() } }
                    .buttonStyle(.borderedProminent).controlSize(.large).tint(Cor.destaque).foregroundStyle(Cor.sobreDestaque)
                    .disabled(cadeado.autenticando)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Cor.fundo)
    }
}
