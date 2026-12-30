import FinancasCore
import SwiftUI

struct ResumoTela: View {
    @Environment(Loja.self) private var loja
    @Environment(Navegador.self) private var navegador
    @State private var replicando = false
    @State private var relatorio = false

    var body: some View {
        let mes = navegador.mes
        let resumo = loja.dados.resumo(de: mes)
        let categorias = loja.dados.saidasPorCategoria(em: mes)
        let limites = loja.dados.usoDosLimites(em: mes).filter { $0.situacao != .tranquilo }

        ScrollView {
            VStack(spacing: 14) {
                CampoDeVoz()
                if resumo.vazio {
                    Cartela {
                        ContentUnavailableView("Nada registrado em \(mes.nome)", systemImage: "leaf",
                                               description: Text("Adicione entradas, contas e gastos nas abas abaixo. O resumo aparece aqui."))
                    }
                } else {
                    CartelaDisponivel(resumo: resumo, comparacao: loja.dados.textoDaComparacao(em: mes),
                                      variacao: loja.dados.variacaoDasSaidas(em: mes))
                    ForEach(limites) { AvisoDeLimite(uso: $0) }
                    CartelaEvolucao(pontos: loja.dados.evolucao(de: mes))
                    if !categorias.isEmpty { CartelaMaioresGastos(categorias: categorias) { relatorio = true } }
                }
                Button { replicando = true } label: {
                    Label("Replicar \(mes.nome) em \(mes.proximo.nome)", systemImage: "doc.on.doc")
                        .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.bordered).buttonBorderShape(.capsule)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .scrollDismissesKeyboard(.interactively)
        #if targetEnvironment(simulator)
        .defaultScrollAnchor(Demonstracao.argumento("fim") == nil ? .top : .bottom)
        #endif
        .background(Cor.fundo)
        .sheet(isPresented: $replicando) { ReplicarTela(mes: mes) }
        .sheet(isPresented: $relatorio) { RelatorioFolha(mes: mes) }
    }
}

struct AvisoDeLimite: View {
    let uso: UsoDoLimite

    var body: some View {
        let estourou = uso.situacao == .estourado
        let cor = estourou ? Cor.saida : Cor.alerta
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(estourou ? "Limite de \(uso.categoria.nome) atingido" : "Perto do limite de \(uso.categoria.nome)")
                    .font(.subheadline.weight(.semibold))
                Text("\(uso.porcentagem)%: \(Dinheiro.formatar(uso.usado)) de \(Dinheiro.formatar(uso.limite))")
                    .font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: estourou ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill").foregroundStyle(cor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(cor.opacity(0.12), in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}
