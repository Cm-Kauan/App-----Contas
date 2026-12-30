import Charts
import FinancasCore
import SwiftUI

/// "Disponível para gastar": rosca com o saldo no centro. A legenda traz os valores, então
/// a informação nunca depende só da cor.
struct CartelaDisponivel: View {
    private struct Fatia: Identifiable {
        let nome: String
        let valor: Int
        let cor: Color
        var id: String { nome }
    }

    let resumo: ResumoMes
    let comparacao: String?
    let variacao: Int?

    var body: some View {
        let saidas = [
            Fatia(nome: "Contas fixas", valor: resumo.fixas, cor: Cor.graficoAzul),
            Fatia(nome: "Gastos variáveis", valor: resumo.variaveis, cor: Cor.graficoLaranja),
            Fatia(nome: "Faturas do cartão", valor: resumo.faturas, cor: Cor.graficoRoxo),
            Fatia(nome: "Investimentos", valor: resumo.investimentos, cor: Cor.graficoOuro),
        ].filter { $0.valor > 0 }
        let livre = Fatia(nome: "Disponível", valor: max(resumo.disponivel, 0), cor: Cor.graficoNeutro)

        Cartela {
            Text("Disponível para gastar").font(.headline).accessibilityAddTraits(.isHeader)

            Chart(saidas + [livre]) { f in
                // Double aqui serve só para desenhar o tamanho da fatia, nunca para fazer conta.
                SectorMark(angle: .value(f.nome, Double(f.valor)), innerRadius: .ratio(0.74), angularInset: 1.5)
                    .cornerRadius(4)
                    .foregroundStyle(f.cor)
            }
            .chartLegend(.hidden)
            .frame(height: 210)
            .overlay {
                VStack(spacing: 2) {
                    Text(Dinheiro.formatar(resumo.disponivel))
                        .font(.title2.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                        .foregroundStyle(resumo.disponivel < 0 ? Cor.saida : .primary)
                    Text(resumo.disponivel < 0 ? "Saídas acima das entradas" : "disponível")
                        .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: 140)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Disponível para gastar em \(resumo.mes.nome): \(Dinheiro.formatar(resumo.disponivel))")

            ViewThatFits(in: .horizontal) {
                HStack { totais }
                VStack(alignment: .leading, spacing: 8) { totais }
            }

            if let comparacao {
                Label("Saídas: \(comparacao)", systemImage: icone).font(.subheadline).foregroundStyle(.secondary)
            }

            Divider()
            ForEach(saidas) { f in
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 3).fill(f.cor).frame(width: 12, height: 12).accessibilityHidden(true)
                    Text(f.nome)
                    Spacer()
                    Text(Dinheiro.formatar(f.valor)).monospacedDigit().lineLimit(1).fixedSize()
                }
                .font(.subheadline)
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder private var totais: some View {
        total("Entradas", resumo.entradas, "arrow.down.circle.fill", Cor.entrada)
        total("Saídas", resumo.saidas, "arrow.up.circle.fill", Cor.saida)
    }

    private var icone: String {
        guard let variacao, variacao != 0 else { return "equal" }
        return variacao > 0 ? "arrow.up.right" : "arrow.down.right"
    }

    private func total(_ nome: String, _ valor: Int, _ icone: String, _ cor: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icone).foregroundStyle(cor).font(.title3).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(nome).font(.caption).foregroundStyle(.secondary)
                Text(Dinheiro.formatar(valor)).font(.callout.weight(.semibold)).monospacedDigit().lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Entradas e saídas acumuladas por dia. Arraste o dedo para ver os valores de um dia.
struct CartelaEvolucao: View {
    let pontos: [PontoDaEvolucao]
    @State private var diaTocado: Int?

    var body: some View {
        let ponto = diaTocado.flatMap { d in pontos.first { $0.dia.dia == d } }
        Cartela {
            Text("Evolução do mês").font(.headline).accessibilityAddTraits(.isHeader)
            Text(ponto.map { "Até \($0.dia.textoCurto)" } ?? "Total do mês, acumulado por dia")
                .font(.caption).foregroundStyle(.secondary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { legenda(ponto) }
                VStack(alignment: .leading, spacing: 6) { legenda(ponto) }
            }

            Chart {
                ForEach(pontos) { p in
                    LineMark(x: .value("Dia", p.dia.dia), y: .value("Valor", reais(p.entradas)), series: .value("Tipo", "Entradas"))
                        .foregroundStyle(Cor.linhaEntrada)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.stepEnd)
                    LineMark(x: .value("Dia", p.dia.dia), y: .value("Valor", reais(p.saidas)), series: .value("Tipo", "Saídas"))
                        .foregroundStyle(Cor.linhaSaida)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round, dash: [6, 5]))
                        .interpolationMethod(.stepEnd)
                }
                if let ponto {
                    RuleMark(x: .value("Dia", ponto.dia.dia)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1))
                }
            }
            .chartXScale(domain: 1...max(pontos.count, 2))
            .chartXAxis { AxisMarks(values: [1, 5, 10, 15, 20, 25]) }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { v in
                    AxisGridLine()
                    AxisValueLabel { if let n = v.as(Double.self) { Text(ValorCurto.texto(n)) } }
                }
            }
            .chartXSelection(value: $diaTocado)
            .chartLegend(.hidden)
            .frame(height: 190)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(descricao)
        }
    }

    @ViewBuilder private func legenda(_ ponto: PontoDaEvolucao?) -> some View {
        let p = ponto ?? pontos.last
        item("Entradas", p?.entradas ?? 0, Cor.linhaEntrada, tracejada: false)
        item("Saídas", p?.saidas ?? 0, Cor.linhaSaida, tracejada: true)
    }

    private func item(_ nome: String, _ valor: Int, _ cor: Color, tracejada: Bool) -> some View {
        HStack(spacing: 6) {
            Path { $0.move(to: CGPoint(x: 0, y: 5)); $0.addLine(to: CGPoint(x: 22, y: 5)) }
                .stroke(cor, style: StrokeStyle(lineWidth: 3, dash: tracejada ? [6, 4] : []))
                .frame(width: 22, height: 10).accessibilityHidden(true)
            Text(nome).foregroundStyle(.secondary)
            Text(Dinheiro.formatar(valor)).monospacedDigit().fontWeight(.semibold)
        }
        .font(.caption)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var descricao: String {
        guard let fim = pontos.last else { return "Sem dados" }
        return "Gráfico da evolução do mês. Total de entradas \(Dinheiro.formatar(fim.entradas)) e de saídas \(Dinheiro.formatar(fim.saidas))."
    }

    /// Só para a posição no gráfico; as contas continuam em centavos.
    private func reais(_ centavos: Int) -> Double { Double(centavos) / 100 }
}

/// Valores do eixo dos gráficos: "500", "1,5 mil".
enum ValorCurto {
    static func texto(_ v: Double) -> String {
        guard v >= 1000 else { return String(Int(v)) }
        let mil = v / 1000
        return (mil == mil.rounded() ? String(Int(mil)) : String(format: "%.1f", mil).replacingOccurrences(of: ".", with: ",")) + " mil"
    }
}
