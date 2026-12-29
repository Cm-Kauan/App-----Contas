import FinancasCore
import SwiftUI

struct GastosTela: View {
    @Environment(Loja.self) private var loja
    @Environment(Navegador.self) private var navegador
    @State private var busca = ""
    @State private var editando: Edicao<Gasto>?
    @AppStorage("resumoPorCategoriaAberto") private var resumoAberto = true

    var body: some View {
        let doMes = loja.dados.gastosVariaveis(em: navegador.mes)
        let resumo = loja.dados.resumo(de: navegador.mes)
        let visiveis = busca.isEmpty ? doMes : doMes.filter { $0.nome.localizedStandardContains(busca) }

        VStack(spacing: 0) {
            TopoDaLista(titulo: "Gastos variáveis", adicionar: novo, busca: $busca)
            List {
                if doMes.isEmpty {
                    ListaVazia(icone: "cart", titulo: "Nenhum gasto em \(navegador.mes.nome)",
                               explicacao: "Registre compras do dia a dia, como mercado, transporte e lazer.",
                               acao: ("Adicionar gasto", novo))
                } else if visiveis.isEmpty {
                    ContentUnavailableView.search(text: busca).listRowBackground(Color.clear)
                }
                if !doMes.isEmpty && busca.isEmpty { porCategoria(total: resumo.variaveis) }
                if !visiveis.isEmpty {
                    Section("Lançamentos") { ForEach(visiveis) { linha($0) } }
                }
                if resumo.faturas > 0 {
                    Section {
                        LabeledContent("Faturas do cartão", value: Dinheiro.formatar(resumo.faturas))
                    } footer: {
                        Text("Compras no crédito contam no mês pela fatura. Veja os detalhes em Mais > Cartões.")
                    }
                    .listRowBackground(Cor.cartao)
                }
            }
            .listaDoApp()
        }
        .background(Cor.fundo)
        .safeAreaInset(edge: .bottom) {
            if !doMes.isEmpty {
                Rodape(itens: [ItemDoRodape(titulo: "Total de gastos variáveis", valor: resumo.variaveis,
                                            icone: "arrow.up", cor: Cor.saida)])
            }
        }
        .sheet(item: $editando) { GastoFormulario(edicao: $0) }
    }

    private func porCategoria(total: Int) -> some View {
        Section {
            DisclosureGroup("Resumo por categoria", isExpanded: $resumoAberto) {
                ForEach(loja.dados.variaveisPorCategoria(em: navegador.mes)) { g in
                    let cor = Cor.porNome(g.categoria.cor)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(g.categoria.nome, systemImage: g.categoria.icone).foregroundStyle(cor)
                            Spacer()
                            Text(Dinheiro.formatar(g.total)).monospacedDigit()
                        }
                        .font(.subheadline)
                        ProgressView(value: Double(g.total), total: Double(max(total, 1))).tint(cor)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(g.categoria.nome), \(Dinheiro.formatar(g.total)), \(Porcentagem.texto(parte: g.total, total: total) ?? "0%") dos gastos")
                }
            }
            .font(.headline)
        }
        .listRowBackground(Cor.cartao)
    }

    private func linha(_ g: Gasto) -> some View {
        let categoria = loja.dados.categoria(g.categoria)
        return LinhaDeLista(icone: categoria.icone, cor: Cor.porNome(categoria.cor), titulo: g.nome,
                            detalhe: "\(g.dia.textoCurto) · \(categoria.nome) · \(g.forma.nome)",
                            valor: Dinheiro.formatar(g.valor), corDoValor: Cor.saida,
                            editar: { editando = Edicao(g, novo: false) }) { EmptyView() }
            .listRowBackground(Cor.cartao)
            .swipeActions {
                Button("Apagar", systemImage: "trash", role: .destructive) { loja.alterar { $0.gastos.apagar(g.id) } }
            }
    }

    private func novo() {
        editando = Edicao(Gasto(nome: "", valor: 0, categoria: Categoria.iniciais[0].id, dia: navegador.diaSugerido), novo: true)
    }
}

struct GastoFormulario: View {
    @Environment(Loja.self) private var loja
    let novo: Bool
    @State private var item: Gasto

    init(edicao: Edicao<Gasto>) {
        novo = edicao.novo
        _item = State(initialValue: edicao.item)
    }

    var body: some View {
        let cartoes = loja.dados.cartoes
        Formulario(titulo: novo ? "Novo gasto" : "Editar gasto",
                   podeSalvar: !item.nome.semEspacosNasPontas.isEmpty && item.valor > 0,
                   salvar: {
                       item.nome = item.nome.semEspacosNasPontas
                       let pronto = item.normalizado(cartoes: loja.dados.cartoes)
                       return loja.alterar { $0.gastos.salvar(pronto) }
                   },
                   apagar: novo ? nil : { loja.alterar { $0.gastos.apagar(item.id) } }) {
            Section {
                TextField("Nome (ex.: Mercado)", text: $item.nome)
                CampoDinheiro(titulo: item.parcelas > 1 ? "Valor total" : "Valor", centavos: $item.valor)
                SeletorDeCategoria(categoria: $item.categoria)
                DatePicker("Data", selection: $item.dia.comoData, displayedComponents: .date)
            }
            Section {
                Picker("Forma de pagamento", selection: $item.forma) {
                    ForEach(FormaPagamento.allCases, id: \.self) { Text($0.nome).tag($0) }
                }
                if item.forma == .credito && !cartoes.isEmpty {
                    Picker("Cartão", selection: $item.cartao) {
                        ForEach(cartoes) { Text($0.apelido).tag(Optional($0.id)) }
                    }
                    Stepper(item.parcelas == 1 ? "À vista" : "\(item.parcelas) parcelas", value: $item.parcelas,
                            in: 1...Cartao.maximoDeParcelas)
                }
            } footer: {
                Text(explicacao)
            }
        }
        .onChange(of: item.forma, initial: true) { _, forma in
            if forma == .credito && !cartoes.contains(where: { $0.id == item.cartao }) { item.cartao = cartoes.first?.id }
        }
        .onChange(of: loja.dados.categorias, initial: true) { _, categorias in
            if !categorias.contains(where: { $0.id == item.categoria }) { item.categoria = Categoria.idOutros }
        }
    }

    private var explicacao: String {
        guard item.forma == .credito else { return "" }
        guard let fatura = item.normalizado(cartoes: loja.dados.cartoes).primeiraFatura else {
            return "Nenhum cartão cadastrado: esta compra conta como gasto do mês. Cadastre um cartão em Mais > Cartões."
        }
        guard item.parcelas > 1 else { return "Entra na fatura de \(fatura.nomeComAno)." }
        let valores = Dinheiro.dividir(item.valor, em: item.parcelas)
        return "Primeira parcela de \(Dinheiro.formatar(valores.first ?? 0)) na fatura de \(fatura.nomeComAno)."
    }
}
