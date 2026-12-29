import FinancasCore
import SwiftUI

// MARK: Limites

struct LimitesTela: View {
    @Environment(Loja.self) private var loja
    @Environment(Navegador.self) private var navegador
    @State private var editando: Categoria?

    var body: some View {
        let gastos = loja.dados.saidasPorCategoria(em: navegador.mes)
        List {
            Section {
                ForEach(loja.dados.categorias) { c in
                    let usado = gastos.first { $0.id == c.id }?.total ?? 0
                    Button { editando = c } label: { linha(c, usado: usado) }.buttonStyle(.plain)
                }
            } footer: {
                Text("Conta tudo o que saiu na categoria em \(navegador.mes.nome): contas fixas, gastos variáveis e parcelas do cartão. Toque para definir o limite.")
            }
            .listRowBackground(Cor.cartao)
        }
        .listaDoApp()
        .navigationTitle("Limites por categoria")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editando) { LimiteFormulario(categoria: $0) }
    }

    private func linha(_ c: Categoria, usado: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                IconeRedondo(icone: c.icone, cor: Cor.porNome(c.cor))
                VStack(alignment: .leading) {
                    Text(c.nome)
                    Text(c.limite.map { "\(Dinheiro.formatar(usado)) de \(Dinheiro.formatar($0))" } ?? "Sem limite · \(Dinheiro.formatar(usado)) no mês")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            if let limite = c.limite {
                let uso = UsoDoLimite(categoria: c, usado: usado, limite: limite)
                let (texto, icone, cor): (String, String, Color) = switch uso.situacao {
                case .tranquilo: ("\(uso.porcentagem)% usado", "checkmark.circle", Cor.entrada)
                case .atencao: ("\(uso.porcentagem)% usado: perto do limite", "exclamationmark.triangle.fill", Cor.alerta)
                case .estourado: ("\(uso.porcentagem)% usado: limite atingido", "exclamationmark.octagon.fill", Cor.saida)
                }
                ProgressView(value: Double(min(usado, limite)), total: Double(limite)).tint(cor)
                Label(texto, systemImage: icone).font(.caption.weight(.medium)).foregroundStyle(cor)
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Toque duas vezes para mudar o limite")
    }
}

struct LimiteFormulario: View {
    @Environment(Loja.self) private var loja
    let categoria: Categoria
    @State private var limite: Int

    init(categoria: Categoria) {
        self.categoria = categoria
        _limite = State(initialValue: categoria.limite ?? 0)
    }

    var body: some View {
        Formulario(titulo: "Limite de \(categoria.nome)", podeSalvar: true, salvar: {
            loja.alterar { d in
                guard let i = d.categorias.firstIndex(where: { $0.id == categoria.id }) else { return }
                d.categorias[i].limite = limite > 0 ? limite : nil
            }
        }) {
            Section {
                CampoDinheiro(titulo: "Limite por mês", centavos: $limite)
            } footer: {
                Text("Deixe em branco para não ter limite.")
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: Metas

struct MetasTela: View {
    @Environment(Loja.self) private var loja
    @State private var editando: Edicao<Meta>?

    var body: some View {
        List {
            if loja.dados.metas.isEmpty {
                ListaVazia(icone: "target", titulo: "Nenhuma meta",
                           explicacao: "Diga quanto quer juntar e até quando. O app calcula quanto guardar por mês.",
                           acao: ("Criar meta", nova))
            }
            Section {
                ForEach(loja.dados.metas.sorted { $0.prazo < $1.prazo }) { m in
                    Button { editando = Edicao(m, novo: false) } label: { linha(m) }.buttonStyle(.plain)
                }
            } footer: {
                if !loja.dados.metas.isEmpty {
                    Text("As metas servem para planejar: o valor guardado não é descontado do disponível do mês.")
                }
            }
            .listRowBackground(Cor.cartao)
        }
        .listaDoApp()
        .navigationTitle("Metas de economia")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Nova meta", systemImage: "plus", action: nova) }
        .sheet(item: $editando) { MetaFormulario(edicao: $0) }
    }

    private func linha(_ m: Meta) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(m.nome).font(.body.weight(.semibold))
                Spacer()
                Text(Porcentagem.texto(parte: min(m.guardado, m.alvo), total: m.alvo) ?? "0%").font(.callout).monospacedDigit()
            }
            ProgressView(value: Double(min(m.guardado, m.alvo)), total: Double(max(m.alvo, 1))).tint(Cor.entrada)
            Text("\(Dinheiro.formatar(m.guardado)) de \(Dinheiro.formatar(m.alvo)) · até \(m.prazo.texto)")
                .font(.caption).foregroundStyle(.secondary)
            if m.falta == 0 {
                Label("Meta alcançada", systemImage: "checkmark.seal.fill").font(.subheadline).foregroundStyle(Cor.entrada)
            } else if m.prazo < .hoje {
                Label("Prazo vencido: faltam \(Dinheiro.formatar(m.falta))", systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline).foregroundStyle(Cor.alerta)
            } else {
                Label("Guarde \(Dinheiro.formatar(m.porMes(hoje: .hoje))) por mês", systemImage: "calendar").font(.subheadline)
            }
        }
        .padding(.vertical, 6)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Toque duas vezes para editar")
    }

    private func nova() {
        editando = Edicao(Meta(nome: "", alvo: 0, prazo: Dia.hoje.mesAno.somando(6).ultimoDia), novo: true)
    }
}

struct MetaFormulario: View {
    @Environment(Loja.self) private var loja
    let novo: Bool
    @State private var item: Meta

    init(edicao: Edicao<Meta>) {
        novo = edicao.novo
        _item = State(initialValue: edicao.item)
    }

    var body: some View {
        Formulario(titulo: novo ? "Nova meta" : "Editar meta",
                   podeSalvar: !item.nome.semEspacosNasPontas.isEmpty && item.alvo > 0,
                   salvar: {
                       item.nome = item.nome.semEspacosNasPontas
                       return loja.alterar { $0.metas.salvar(item) }
                   },
                   apagar: novo ? nil : { loja.alterar { $0.metas.apagar(item.id) } }) {
            Section {
                TextField("Nome (ex.: Viagem)", text: $item.nome)
                CampoDinheiro(titulo: "Valor alvo", centavos: $item.alvo)
                CampoDinheiro(titulo: "Já guardado", centavos: $item.guardado)
                DatePicker("Prazo", selection: $item.prazo.comoData, displayedComponents: .date)
            } footer: {
                if item.falta > 0 { Text("Guarde \(Dinheiro.formatar(item.porMes(hoje: .hoje))) por mês, contando este mês.") }
            }
        }
    }
}

// MARK: Investimentos

struct InvestimentosTela: View {
    @Environment(Loja.self) private var loja
    @Environment(Navegador.self) private var navegador
    @State private var editando: Edicao<Investimento>?

    var body: some View {
        let doMes = loja.dados.investimentos(em: navegador.mes)
        List {
            if doMes.isEmpty {
                ListaVazia(icone: "chart.line.uptrend.xyaxis", titulo: "Nenhum aporte em \(navegador.mes.nome)",
                           explicacao: "Registre quanto você investiu. O app não mostra cotações nem faz recomendações.",
                           acao: ("Adicionar aporte", novo))
            }
            Section {
                ForEach(doMes) { i in
                    LinhaDeLista(icone: "chart.line.uptrend.xyaxis", cor: Cor.porNome("verde"), titulo: i.nome,
                                 detalhe: i.dia.textoCurto, valor: Dinheiro.formatar(i.valor),
                                 editar: { editando = Edicao(i, novo: false) }) { EmptyView() }
                        .swipeActions {
                            Button("Apagar", systemImage: "trash", role: .destructive) { loja.alterar { $0.investimentos.apagar(i.id) } }
                        }
                }
            } footer: {
                if !doMes.isEmpty {
                    Text("Total do mês: \(Dinheiro.formatar(loja.dados.resumo(de: navegador.mes).investimentos)). Aportes são descontados do disponível.")
                }
            }
            .listRowBackground(Cor.cartao)
        }
        .listaDoApp()
        .navigationTitle("Investimentos")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Novo aporte", systemImage: "plus", action: novo) }
        .sheet(item: $editando) { InvestimentoFormulario(edicao: $0) }
    }

    private func novo() {
        editando = Edicao(Investimento(nome: "", valor: 0, dia: navegador.diaSugerido), novo: true)
    }
}

struct InvestimentoFormulario: View {
    @Environment(Loja.self) private var loja
    let novo: Bool
    @State private var item: Investimento

    init(edicao: Edicao<Investimento>) {
        novo = edicao.novo
        _item = State(initialValue: edicao.item)
    }

    var body: some View {
        Formulario(titulo: novo ? "Novo aporte" : "Editar aporte",
                   podeSalvar: !item.nome.semEspacosNasPontas.isEmpty && item.valor > 0,
                   salvar: {
                       item.nome = item.nome.semEspacosNasPontas
                       return loja.alterar { $0.investimentos.salvar(item) }
                   },
                   apagar: novo ? nil : { loja.alterar { $0.investimentos.apagar(item.id) } }) {
            Section {
                TextField("Nome (ex.: Tesouro Selic)", text: $item.nome)
                CampoDinheiro(titulo: "Valor", centavos: $item.valor)
                DatePicker("Data", selection: $item.dia.comoData, displayedComponents: .date)
            }
        }
    }
}
