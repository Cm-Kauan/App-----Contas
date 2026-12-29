import SwiftUI

/// O que a tela de voz deve fazer ao abrir.
enum PedidoDeVoz: Identifiable {
    case gravar
    case texto(String)

    var id: String {
        switch self {
        case .gravar: return "gravar"
        case .texto(let t): return t
        }
    }
}

/// Campo principal do app: falar ou escrever os lançamentos.
struct CampoDeVoz: View {
    @Environment(Navegador.self) private var navegador
    @State private var texto = ""
    @FocusState private var escrevendo: Bool

    var body: some View {
        HStack(spacing: 10) {
            TextField("Fale seus gastos, entradas e investimentos", text: $texto, axis: .vertical)
                .lineLimit(1...4)
                .focused($escrevendo)
                .submitLabel(.done)
                .onChange(of: texto) { _, novo in
                    // Em campo de várias linhas, o botão do teclado insere uma quebra: usamos como "enviar".
                    if novo.contains("\n") {
                        texto = novo.replacingOccurrences(of: "\n", with: " ")
                        enviar()
                    }
                }
            if texto.semEspacosNasPontas.isEmpty {
                botao("Gravar lançamentos", "mic.fill") { escrevendo = false; navegador.voz = .gravar }
            } else {
                botao("Entender o texto", "arrow.up", acao: enviar)
            }
        }
        .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 8)
        .background(Cor.cartao, in: .rect(cornerRadius: 30))
        .overlay { RoundedRectangle(cornerRadius: 30).strokeBorder(Cor.destaque.opacity(0.35)) }
    }

    private func botao(_ nome: String, _ icone: String, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            Image(systemName: icone).font(.title3.weight(.semibold)).foregroundStyle(Cor.sobreDestaque)
                .frame(width: 46, height: 46).background(Cor.destaque, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nome)
    }

    private func enviar() {
        let pronto = texto.semEspacosNasPontas
        guard !pronto.isEmpty else { return }
        escrevendo = false
        texto = ""
        navegador.voz = .texto(pronto)
    }
}
