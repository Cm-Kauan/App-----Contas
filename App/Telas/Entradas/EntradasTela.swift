import FinancasCore
import SwiftUI

struct EntradasTela: View {
    @Environment(Loja.self) private var loja
    @Environment(Navegador.self) private var navegador
    @State private var busca = ""
    @State private var editando: Edicao<Entrada>?

    var body: some View {
        let doMes = loja.dados.entradas(em: navegador.mes)
        let resumo = loja.dados.resumo(de: navegador.mes)
        let visiveis = busca.isEmpty ? doMes : doMes.filter { $0.nome.localizedStandardContains(busca) }

        VStack(spacing: 0) {
            TopoDaLista(titulo: "Entradas", adicionar: nova, busca: $busca)
            List {
                if doMes.isEmpty {
                    ListaVazia(icone: "arrow.down.circle", titulo: "Nenhuma entrada em \(navegador.mes.nome)",
                               explicacao: "Registre salário, freelas e outros valores que você recebe ou vai receber.",
                               acao: ("Adicionar entrada", nova))
                } else if visiveis.isEmpty {
                    ContentUnavailableView.search(text: busca).listRowBackground(Color.clear)
                }
                ForEach(visiveis) { e in linha(e, total: resumo.entradas) }
            }
            .listaDoApp()
        }
        .background(Cor.fundo)
        .safeAreaInset(edge: .bottom) {
            if !doMes.isEmpty {
                Rodape(itens: [
                    ItemDoRodape(titulo: "Recebido", valor: resumo.recebido, icone: "checkmark.circle.fill", cor: Cor.entrada),
                    ItemDoRodape(titulo: "A receber", valor: resumo.aReceber, icone: "clock", cor: Cor.alerta),
                ])
            }
        }
        .sheet(item: $editando) { EntradaFormulario(edicao: $0) }
    }

    private func linha(_ e: Entrada, total: Int) -> some View {
        let parte = Porcentagem.texto(parte: e.valor, total: total).map { " · \($0) do total" } ?? ""
        return LinhaDeLista(icone: "arrow.down", cor: Cor.entrada, titulo: e.nome, detalhe: e.dia.textoCurto + parte,
                            valor: Dinheiro.formatar(e.valor), corDoValor: Cor.entrada,
                            editar: { editando = Edicao(e, novo: false) }) {
            BotaoSituacao(feito: e.recebido, textoFeito: "Recebido", textoPendente: "A receber", item: e.nome) {
                var mudada = e
                mudada.recebido.toggle()
                loja.alterar { $0.entradas.salvar(mudada) }
            }
        }
        .listRowBackground(Cor.cartao)
        .swipeActions {
            Button("Apagar", systemImage: "trash", role: .destructive) { loja.alterar { $0.entradas.apagar(e.id) } }
        }
    }

    private func nova() {
        editando = Edicao(Entrada(nome: "", valor: 0, dia: navegador.diaSugerido), novo: true)
    }
}

/// Item aberto em um formulário, com a informação de ser novo ou já existente.
struct Edicao<Item: Identifiable>: Identifiable {
    let item: Item
    let novo: Bool
    var id: Item.ID { item.id }

    init(_ item: Item, novo: Bool) {
        self.item = item
        self.novo = novo
    }
}

struct EntradaFormulario: View {
    @Environment(Loja.self) private var loja
    let novo: Bool
    @State private var item: Entrada

    init(edicao: Edicao<Entrada>) {
        novo = edicao.novo
        _item = State(initialValue: edicao.item)
    }

    var body: some View {
        Formulario(titulo: novo ? "Nova entrada" : "Editar entrada",
                   podeSalvar: !item.nome.semEspacosNasPontas.isEmpty && item.valor > 0,
                   salvar: salvar,
                   apagar: novo ? nil : { loja.alterar { $0.entradas.apagar(item.id) } }) {
            Section {
                TextField("Nome (ex.: Salário)", text: $item.nome)
                CampoDinheiro(titulo: "Valor", centavos: $item.valor)
                DatePicker("Data", selection: $item.dia.comoData, displayedComponents: .date)
                Toggle("Já recebi", isOn: $item.recebido)
            }
        }
    }

    private func salvar() -> Bool {
        item.nome = item.nome.semEspacosNasPontas
        item.diaPreferido = item.dia.dia
        return loja.alterar { $0.entradas.salvar(item) }
    }
}
