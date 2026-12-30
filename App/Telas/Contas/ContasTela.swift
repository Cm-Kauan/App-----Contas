import FinancasCore
import SwiftUI

struct ContasTela: View {
    @Environment(Loja.self) private var loja
    @Environment(Navegador.self) private var navegador
    @State private var busca = ""
    @State private var editando: Edicao<ContaFixa>?

    var body: some View {
        let doMes = loja.dados.contasFixas(em: navegador.mes)
        let resumo = loja.dados.resumo(de: navegador.mes)
        let visiveis = busca.isEmpty ? doMes : doMes.filter { $0.nome.localizedStandardContains(busca) }

        VStack(spacing: 0) {
            TopoDaLista(titulo: "Contas fixas", adicionar: nova, busca: $busca)
            List {
                if doMes.isEmpty {
                    ListaVazia(icone: "calendar.badge.clock", titulo: "Nenhuma conta em \(navegador.mes.nome)",
                               explicacao: "Cadastre aluguel, luz, internet e outras contas que se repetem todo mês.",
                               acao: ("Adicionar conta", nova))
                } else if visiveis.isEmpty {
                    ContentUnavailableView.search(text: busca).listRowBackground(Color.clear)
                }
                ForEach(visiveis) { linha($0) }
            }
            .listaDoApp()
        }
        .background(Cor.fundo)
        .safeAreaInset(edge: .bottom) {
            if !doMes.isEmpty {
                Rodape(itens: [
                    ItemDoRodape(titulo: "Pago", valor: resumo.fixasPagas, icone: "checkmark.circle.fill", cor: Cor.entrada),
                    ItemDoRodape(titulo: "Pendente", valor: resumo.fixasPendentes, icone: "clock", cor: Cor.alerta),
                    ItemDoRodape(titulo: "Total", valor: resumo.fixas, icone: "sum", cor: .secondary),
                ])
            }
        }
        .sheet(item: $editando) { ContaFormulario(edicao: $0) }
    }

    private func linha(_ c: ContaFixa) -> some View {
        let categoria = loja.dados.categoria(c.categoria)
        let atrasada = !c.pago && c.vencimento < .hoje
        return LinhaDeLista(icone: categoria.icone, cor: Cor.porNome(categoria.cor), titulo: c.nome,
                            detalhe: "\(atrasada ? "Atrasada: venceu" : "Vence") em \(c.vencimento.textoCurto) · \(categoria.nome)",
                            valor: Dinheiro.formatar(c.valor), editar: { editando = Edicao(c, novo: false) }) {
            BotaoSituacao(feito: c.pago, textoFeito: "Pago", textoPendente: "Pendente", item: c.nome) {
                var mudada = c
                mudada.pago.toggle()
                loja.alterar { $0.contasFixas.salvar(mudada) }
            }
        }
        .listRowBackground(Cor.cartao)
        .swipeActions {
            Button("Apagar", systemImage: "trash", role: .destructive) { loja.alterar { $0.contasFixas.apagar(c.id) } }
        }
    }

    private func nova() {
        editando = Edicao(ContaFixa(nome: "", valor: 0, mes: navegador.mes, diaVencimento: 10), novo: true)
    }
}

struct ContaFormulario: View {
    @Environment(Loja.self) private var loja
    @AppStorage(ContasAutomaticas.chave) private var repetir = true
    let novo: Bool
    @State private var item: ContaFixa

    init(edicao: Edicao<ContaFixa>) {
        novo = edicao.novo
        _item = State(initialValue: edicao.item)
    }

    var body: some View {
        Formulario(titulo: novo ? "Nova conta fixa" : "Editar conta fixa",
                   podeSalvar: !item.nome.semEspacosNasPontas.isEmpty && item.valor > 0,
                   salvar: {
                       item.nome = item.nome.semEspacosNasPontas
                       return loja.alterar { $0.contasFixas.salvar(item) }
                   },
                   apagar: novo ? nil : { loja.alterar { $0.contasFixas.apagar(item.id) } }) {
            Section {
                TextField("Nome (ex.: Internet)", text: $item.nome)
                CampoDinheiro(titulo: "Valor", centavos: $item.valor)
                Picker("Dia do vencimento", selection: $item.diaVencimento) {
                    ForEach(1...31, id: \.self) { Text("Dia \($0)").tag($0) }
                }
                SeletorDeCategoria(categoria: $item.categoria)
                Toggle("Já paguei", isOn: $item.pago)
            } footer: {
                Text("Conta de \(item.mes.nomeComAno), com vencimento em \(item.vencimento.textoCurto)."
                    + (item.diaVencimento > 28 ? " Em meses mais curtos, vence no último dia." : "")
                    + (repetir ? " Ela se repete todo mês; para parar, apague-a no mês atual." : ""))
            }
        }
    }
}
