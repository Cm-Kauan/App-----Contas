import Charts
import FinancasCore
import SwiftUI

/// Totais por mês, trimestre, semestre ou ano, com a comparação e os lançamentos de cada categoria.
struct RelatorioTela: View {
    @Environment(Loja.self) private var loja
    @State private var periodo: Periodo
    @State private var mes: MesAno

    init(mes: MesAno, periodo: Periodo = .mes) {
        _mes = State(initialValue: mes)
        _periodo = State(initialValue: periodo)
    }

    var body: some View {
        let meses = periodo.meses(com: mes)
        let relatorio = loja.dados.relatorio(de: meses)
        let anterior = loja.dados.relatorio(de: periodo.meses(com: mes.somando(-periodo.rawValue)))

        ScrollView {
            VStack(spacing: 14) {
                Picker("Período", selection: $periodo) {
                    ForEach(Periodo.allCases) { Text($0.nome).tag($0) }
                }
                .pickerStyle(.segmented)
                navegacao
                if relatorio.vazio {
                    Cartela {
                        ContentUnavailableView("Nada registrado neste período", systemImage: "chart.bar",
                                               description: Text("Use as setas acima para ver outro período."))
                    }
                } else {
                    totais(relatorio, anterior, emAndamento: meses.contains(Dia.hoje.mesAno))
                    if periodo != .mes { CartelaMesAMes(meses: relatorio.meses, abrir: abrir) }
                    CartelaCategorias(categorias: relatorio.categorias, investimentos: relatorio.investimentos, meses: meses)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(Cor.fundo)
        .navigationTitle("Relatórios")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var navegacao: some View {
        HStack {
            Button("Período anterior", systemImage: "chevron.left") { mes = mes.somando(-periodo.rawValue) }
            Spacer()
            Text(periodo.titulo(com: mes)).font(.headline).multilineTextAlignment(.center)
            Spacer()
            Button("Próximo período", systemImage: "chevron.right") { mes = mes.somando(periodo.rawValue) }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
    }

    private func totais(_ r: Relatorio, _ anterior: Relatorio, emAndamento: Bool) -> some View {
        Cartela {
            total("Entradas", r.entradas, anterior.entradas, .primary)
            Divider()
            total("Saídas", r.saidas, anterior.saidas, .primary)
            Divider()
            total("Resultado", r.resultado, anterior.resultado, r.resultado < 0 ? Cor.saida : Cor.entrada)
            Text(emAndamento
                ? "Período em andamento: a comparação ainda é parcial. Compras parceladas contam no mês de cada fatura."
                : "Compras parceladas contam no mês de cada fatura.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func total(_ nome: String, _ valor: Int, _ antes: Int, _ cor: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ViewThatFits(in: .horizontal) {
                HStack { Text(nome); Spacer(); quantia(valor, cor) }
                VStack(alignment: .leading) { Text(nome); quantia(valor, cor) }
            }
            Text("\(periodo.nome) anterior: \(Dinheiro.formatar(antes))").font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func quantia(_ valor: Int, _ cor: Color) -> some View {
        Text(Dinheiro.formatar(valor)).font(.title3.bold()).monospacedDigit().foregroundStyle(cor).lineLimit(1).fixedSize()
    }

    private func abrir(_ escolhido: MesAno) {
        mes = escolhido
        periodo = .mes
    }
}

/// Barras de entradas e saídas. A lista abaixo traz os mesmos valores em texto; toque em um mês para abri-lo.
private struct CartelaMesAMes: View {
    let meses: [ResumoMes]
    let abrir: (MesAno) -> Void

    var body: some View {
        Cartela {
            Text("Mês a mês").font(.headline).accessibilityAddTraits(.isHeader)
            HStack(spacing: 18) {
                legenda("Entradas", Cor.linhaEntrada)
                legenda("Saídas", Cor.linhaSaida)
            }
            Chart(meses, id: \.mes) { m in
                barra(m, "Entradas", m.entradas, Cor.linhaEntrada)
                barra(m, "Saídas", m.saidas, Cor.linhaSaida)
            }
            .chartXAxis {
                AxisMarks { v in
                    // No ano cabem só as iniciais; os nomes completos estão na lista.
                    AxisValueLabel {
                        if let nome = v.as(String.self) { Text(nome.prefix(meses.count > 6 ? 1 : 3)) }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { v in
                    AxisGridLine()
                    AxisValueLabel { if let n = v.as(Double.self) { Text(ValorCurto.texto(n)) } }
                }
            }
            .chartLegend(.hidden)
            .frame(height: 190)
            .accessibilityHidden(true)

            ForEach(meses.filter { !$0.vazio }, id: \.mes) { m in
                Divider()
                Button { abrir(m.mes) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.mes.nome).font(.subheadline.weight(.semibold))
                            Text("Entradas \(Dinheiro.formatar(m.entradas))").font(.caption).foregroundStyle(.secondary)
                            Text("Saídas \(Dinheiro.formatar(m.saidas))").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(Dinheiro.formatar(m.disponivel)).font(.subheadline.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(m.disponivel < 0 ? Cor.saida : .primary)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Abre o relatório do mês")
            }
        }
    }

    private func barra(_ m: ResumoMes, _ tipo: String, _ valor: Int, _ cor: Color) -> some ChartContent {
        BarMark(x: .value("Mês", m.mes.nome), y: .value("Valor", Double(valor) / 100))
            .position(by: .value("Tipo", tipo))
            .foregroundStyle(cor)
            .cornerRadius(4)
    }

    private func legenda(_ nome: String, _ cor: Color) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(cor).frame(width: 12, height: 12)
            Text(nome).font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityHidden(true)
    }
}

/// "Para onde foi o dinheiro": barras na mesma cor, porque aqui o que importa é o tamanho. O ícone identifica a categoria.
struct CartelaCategorias: View {
    let categorias: [GastoPorCategoria]
    let investimentos: Int
    let meses: [MesAno]

    var body: some View {
        let total = categorias.reduce(0) { $0 + $1.total }
        Cartela {
            Text("Para onde foi o dinheiro").font(.headline).accessibilityAddTraits(.isHeader)
            if categorias.isEmpty { Text("Nenhum gasto com categoria.").foregroundStyle(.secondary) }
            ForEach(categorias) { g in
                NavigationLink { ItensDaCategoriaTela(categoria: g.categoria, meses: meses) } label: {
                    LinhaDeCategoria(gasto: g, total: total, maior: categorias.first?.total ?? 0)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Mostra os lançamentos")
            }
            if investimentos > 0 {
                Text("Mais \(Dinheiro.formatar(investimentos)) em investimentos, que não têm categoria.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

/// Versão curta para a tela Resumo: as cinco maiores e a soma do resto.
struct CartelaMaioresGastos: View {
    let categorias: [GastoPorCategoria]
    let abrir: () -> Void

    var body: some View {
        let total = categorias.reduce(0) { $0 + $1.total }
        let resto = categorias.dropFirst(5).reduce(0) { $0 + $1.total }
        Cartela {
            Text("Para onde foi o dinheiro").font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(categorias.prefix(5)) { LinhaDeCategoria(gasto: $0, total: total, maior: categorias.first?.total ?? 0) }
            if resto > 0 {
                Text("Demais categorias: \(Dinheiro.formatar(resto))").font(.caption).foregroundStyle(.secondary)
            }
            Button("Ver relatórios", systemImage: "chart.bar.xaxis", action: abrir).font(.subheadline.weight(.semibold))
        }
    }
}

private struct LinhaDeCategoria: View {
    let gasto: GastoPorCategoria
    let total: Int
    let maior: Int

    var body: some View {
        HStack(spacing: 12) {
            IconeRedondo(icone: gasto.categoria.icone, cor: Cor.porNome(gasto.categoria.cor))
            VStack(alignment: .leading, spacing: 5) {
                ViewThatFits(in: .horizontal) {
                    HStack { nome; Spacer(); valor }
                    VStack(alignment: .leading) { nome; valor }
                }
                GeometryReader { g in
                    Capsule().fill(Cor.graficoAzul)
                        .frame(width: max(g.size.width * Double(gasto.total) / Double(max(maior, 1)), 4))
                }
                .frame(height: 6)
                .accessibilityHidden(true)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var nome: some View { Text(gasto.categoria.nome).font(.subheadline).lineLimit(1) }

    private var valor: some View {
        HStack(spacing: 6) {
            Text(Dinheiro.formatar(gasto.total)).fontWeight(.semibold).monospacedDigit()
            Text(Porcentagem.texto(parte: gasto.total, total: total) ?? "").foregroundStyle(.secondary)
        }
        .font(.subheadline).lineLimit(1).fixedSize()
    }
}

/// Os lançamentos que formam o total de uma categoria.
struct ItensDaCategoriaTela: View {
    @Environment(Loja.self) private var loja
    let categoria: Categoria
    let meses: [MesAno]

    var body: some View {
        let itens = loja.dados.itens(da: categoria.id, em: meses)
        List {
            Section {
                ForEach(itens) { i in
                    LabeledContent {
                        Text(Dinheiro.formatar(i.valor)).monospacedDigit().foregroundStyle(.primary)
                    } label: {
                        Text(i.nome)
                        Text("\(i.dia.texto) · \(i.detalhe)")
                    }
                }
            } header: {
                Text("\(itens.count) \(itens.count == 1 ? "lançamento" : "lançamentos") · \(Dinheiro.formatar(itens.reduce(0) { $0 + $1.valor }))")
            }
            .listRowBackground(Cor.cartao)
        }
        .listaDoApp()
        .navigationTitle(categoria.nome)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Relatórios abertos a partir do Resumo.
struct RelatorioFolha: View {
    @Environment(\.dismiss) private var fechar
    let mes: MesAno
    var periodo = Periodo.mes

    var body: some View {
        NavigationStack {
            RelatorioTela(mes: mes, periodo: periodo)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fechar") { fechar() } } }
        }
        .tint(Cor.destaque)
        .avisoDeErro(naFolha: true)
    }
}
