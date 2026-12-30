import FinancasCore
import SwiftUI

struct MaisTela: View {
    @Environment(Loja.self) private var loja
    @Environment(Navegador.self) private var navegador

    var body: some View {
        let resumo = loja.dados.resumo(de: navegador.mes)
        NavigationStack {
            List {
                Group {
                    Section("Em \(navegador.mes.nome)") {
                        NavigationLink { CartoesTela() } label: {
                            atalho("Cartões", "creditcard.fill", "roxo", "Faturas: \(Dinheiro.formatar(resumo.faturas))")
                        }
                        NavigationLink { InvestimentosTela() } label: {
                            atalho("Investimentos", "chart.line.uptrend.xyaxis", "verde", "Aportes: \(Dinheiro.formatar(resumo.investimentos))")
                        }
                        NavigationLink { LimitesTela() } label: {
                            atalho("Limites por categoria", "gauge.with.needle", "laranja", "Avisos em 80% e 100%")
                        }
                    }
                    Section("Análise") {
                        NavigationLink { RelatorioTela(mes: navegador.mes, periodo: .trimestre) } label: {
                            atalho("Relatórios", "chart.bar.xaxis", "indigo", "Trimestre, semestre e ano")
                        }
                    }
                    Section("Planejamento") {
                        NavigationLink { MetasTela() } label: {
                            atalho("Metas de economia", "target", "azul", loja.dados.metas.isEmpty ? "Crie sua primeira meta" : "\(loja.dados.metas.count) em andamento")
                        }
                    }
                }
                .listRowBackground(Cor.cartao)
            }
            .listaDoApp()
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func atalho(_ titulo: String, _ icone: String, _ cor: String, _ detalhe: String) -> some View {
        HStack(spacing: 12) {
            IconeRedondo(icone: icone, cor: Cor.porNome(cor))
            VStack(alignment: .leading) {
                Text(titulo)
                Text(detalhe).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
