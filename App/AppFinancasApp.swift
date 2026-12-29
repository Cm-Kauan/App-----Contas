import SwiftUI
import UserNotifications

@main
struct AppFinancasApp: App {
    @State private var abertura = Abertura()
    @State private var cadeado = Cadeado()
    @Environment(\.scenePhase) private var fase

    init() {
        UNUserNotificationCenter.current().delegate = RecebedorDeAvisos.unico
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch abertura.resultado {
                case .success(let loja):
                    Raiz().environment(loja).environment(abertura.navegador).environment(cadeado).tint(Cor.destaque)
                case .failure(let erro):
                    FalhaAoAbrir(erro: erro) { abertura = Abertura() }
                }
            }
            // Segunda proteção: com o app bloqueado, nem o conteúdo por baixo da janela é desenhado.
            .opacity(cadeado.bloqueado ? 0 : 1)
            .onChange(of: fase, initial: true) { _, nova in cadeado.mudou(para: nova) }
        }
    }
}

/// Tenta abrir o banco. Se falhar, os dados NÃO são apagados: a tela explica o que fazer.
@MainActor
struct Abertura {
    let resultado: Result<Loja, Error>
    let navegador = Navegador.unico

    init() {
        #if targetEnvironment(simulator)
        if Demonstracao.ativa {
            resultado = Result { try Demonstracao.loja() }
            Demonstracao.posicionar(navegador)
            return
        }
        #endif
        resultado = Result { try Loja() }
    }
}

struct FalhaAoAbrir: View {
    let erro: Error
    let tentar: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Não foi possível abrir seus dados", systemImage: "externaldrive.badge.exclamationmark")
        } description: {
            Text("Seus dados não foram apagados. Libere espaço no iPhone, feche o app e abra de novo. Se continuar, instale por cima a versão mais recente, sem apagar o app.\n\nDetalhe técnico: \(erro.localizedDescription)")
        } actions: {
            Button("Tentar de novo", action: tentar).buttonStyle(.borderedProminent)
        }
    }
}
