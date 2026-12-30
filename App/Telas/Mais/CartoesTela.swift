import FinancasCore
import SwiftUI

struct CartoesTela: View {
    @Environment(Loja.self) private var loja
    @Environment(Navegador.self) private var navegador
    @State private var cartao: Edicao<Cartao>?
    @State private var compra: Edicao<Gasto>?

    var body: some View {
        let faturas = loja.dados.faturas(em: navegador.mes)
        let proximas = loja.dados.faturasComprometidas(depoisDe: navegador.mes)
        List {
            if faturas.isEmpty {
                ListaVazia(icone: "creditcard", titulo: "Nenhum cartão",
                           explicacao: "Cadastre só um apelido e os dias de fechamento e vencimento. O número do cartão nunca é pedido.",
                           acao: ("Adicionar cartão", novo))
            }
            ForEach(faturas) { fatura($0) }
            if !proximas.isEmpty {
                Section {
                    ForEach(proximas) { f in
                        LabeledContent(f.mes.nomeComAno) {
                            Text(Dinheiro.formatar(f.total)).monospacedDigit().foregroundStyle(.primary)
                        }
                    }
                } header: {
                    Text("Já comprometido nas próximas faturas")
                } footer: {
                    Text("Soma de todos os cartões, só com as compras já lançadas.")
                }
                .listRowBackground(Cor.cartao)
            }
        }
        .listaDoApp()
        .navigationTitle("Cartões")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Novo cartão", systemImage: "plus", action: novo) }
        .sheet(item: $cartao) { CartaoFormulario(edicao: $0) }
        .sheet(item: $compra) { GastoFormulario(edicao: $0) }
    }

    private func fatura(_ f: Fatura) -> some View {
        Section {
            HStack(spacing: 12) {
                IconeRedondo(icone: "creditcard.fill", cor: Cor.porNome(f.cartao.cor))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Fatura de \(f.mes.nome)").font(.subheadline).foregroundStyle(.secondary)
                    Text(Dinheiro.formatar(f.total)).font(.title3.bold()).monospacedDigit()
                    Text("Vence em \(f.vencimento.textoCurto)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if f.total > 0 {
                    BotaoSituacao(feito: f.paga, textoFeito: "Paga", textoPendente: "Em aberto", item: "Fatura \(f.cartao.apelido)") {
                        loja.alterar { d in
                            if f.paga { d.faturasPagas.removeAll { $0.cartao == f.cartao.id && $0.mes == f.mes } }
                            else { d.faturasPagas.append(FaturaPaga(cartao: f.cartao.id, mes: f.mes)) }
                        }
                    }
                }
            }
            ForEach(f.parcelas) { p in
                let categoria = loja.dados.categoria(p.compra.categoria)
                LinhaDeLista(icone: categoria.icone, cor: Cor.porNome(categoria.cor), titulo: p.compra.nome,
                             detalhe: "\(p.compra.dia.textoCurto) · \(p.texto)", valor: Dinheiro.formatar(p.valor),
                             corDoValor: Cor.saida, editar: { compra = Edicao(p.compra, novo: false) }) { EmptyView() }
                    .swipeActions {
                        Button("Apagar compra", systemImage: "trash", role: .destructive) {
                            loja.alterar { $0.gastos.apagar(p.compra.id) }
                        }
                    }
            }
            Button("Adicionar compra", systemImage: "plus") {
                compra = Edicao(Gasto(nome: "", valor: 0, categoria: Categoria.iniciais[0].id, dia: .hoje,
                                      forma: .credito, cartao: f.cartao.id), novo: true)
            }
        } header: {
            HStack {
                Text(f.cartao.apelido)
                Spacer()
                Button("Editar cartão") { cartao = Edicao(f.cartao, novo: false) }
                    .font(.caption).accessibilityLabel("Editar cartão \(f.cartao.apelido)")
            }
        } footer: {
            if f.parcelas.isEmpty { Text("Nenhuma compra nesta fatura. A compra entra no mês em que a fatura vence.") }
            else if f.parcelas.contains(where: { $0.compra.parcelas > 1 }) { Text("Apagar uma compra parcelada remove todas as parcelas dela.") }
        }
        .listRowBackground(Cor.cartao)
    }

    private func novo() {
        cartao = Edicao(Cartao(apelido: "", diaFechamento: 25, diaVencimento: 5), novo: true)
    }
}

struct CartaoFormulario: View {
    @Environment(Loja.self) private var loja
    let novo: Bool
    @State private var item: Cartao

    init(edicao: Edicao<Cartao>) {
        novo = edicao.novo
        _item = State(initialValue: edicao.item)
    }

    var body: some View {
        Formulario(titulo: novo ? "Novo cartão" : "Editar cartão",
                   podeSalvar: !item.apelido.semEspacosNasPontas.isEmpty,
                   salvar: {
                       item.apelido = item.apelido.semEspacosNasPontas
                       return loja.alterar { $0.cartoes.salvar(item) }
                   },
                   apagar: novo ? nil : apagar) {
            Section {
                TextField("Apelido (ex.: Cartão roxo)", text: $item.apelido)
                dia("Dia do fechamento", $item.diaFechamento)
                dia("Dia do vencimento", $item.diaVencimento)
                Picker("Cor", selection: $item.cor) {
                    ForEach(Cor.nomes, id: \.self) { Text($0 == "indigo" ? "Índigo" : $0.capitalized).tag($0) }
                }
            } footer: {
                Text("Compras a partir do dia do fechamento vão para a fatura seguinte. Mudar os dias vale para compras novas ou editadas depois; as faturas já lançadas não mudam de mês.")
            }
            Section { Label("Não escreva o número do cartão em nenhum campo.", systemImage: "lock.shield").font(.footnote) }
        }
    }

    private func dia(_ titulo: String, _ valor: Binding<Int>) -> some View {
        Picker(titulo, selection: valor) { ForEach(1...31, id: \.self) { Text("Dia \($0)").tag($0) } }
    }

    private func apagar() -> Bool {
        let compras = loja.dados.gastos.filter { $0.cartao == item.id }.count
        guard compras == 0 else {
            loja.erro = "Este cartão tem \(compras) \(compras == 1 ? "compra" : "compras"). Apague as compras ou mude o cartão delas antes de apagar o cartão."
            return false
        }
        return loja.alterar { d in
            d.cartoes.apagar(item.id)
            d.faturasPagas.removeAll { $0.cartao == item.id }
        }
    }
}
