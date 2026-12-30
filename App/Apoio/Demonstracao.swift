#if targetEnvironment(simulator)
import FinancasCore
import Foundation
import SwiftUI

/// Dados fictícios para tirar fotos das telas no simulador do GitHub. Não existe no app do iPhone.
@MainActor
enum Demonstracao {
    static var ativa: Bool { ProcessInfo.processInfo.arguments.contains("-demonstracao") }

    /// Lê `-chave valor` dos argumentos de abertura.
    static func argumento(_ chave: String) -> String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-" + chave), i + 1 < a.count else { return nil }
        return a[i + 1]
    }

    static func posicionar(_ n: Navegador) {
        if let aba = argumento("aba").flatMap(Aba.init(rawValue:)) { n.aba = aba }
        if argumento("area") == "tarefas" { n.area = .tarefas }
        if let frase = argumento("frase") { n.voz = .texto(frase) }
    }

    /// Telas que normalmente abrem com um toque, para poderem ser fotografadas.
    @ViewBuilder static func telaExtra(_ nome: String) -> some View {
        switch nome {
        case "cartoes": NavigationStack { CartoesTela() }
        case "limites": NavigationStack { LimitesTela() }
        case "metas": NavigationStack { MetasTela() }
        case "ajustes": AjustesTela()
        case "relatorio": RelatorioFolha(mes: Dia.hoje.mesAno, periodo: .trimestre)
        case "relatorioano": RelatorioFolha(mes: Dia.hoje.mesAno, periodo: .ano)
        case "sino": AlertasTela()
        case "replicar": ReplicarTela(mes: Dia.hoje.mesAno)
        case "gravar": VozTela(pedido: .gravar)
        case "novogasto": GastoFormulario(edicao: Edicao(Gasto(nome: "Mercado", valor: 5_090, dia: .hoje, forma: .credito, parcelas: 3), novo: true))
        default: EmptyView()
        }
    }

    static func loja() throws -> Loja {
        // "-gravar sim" usa o banco de verdade do simulador, para testar se os dados sobrevivem ao fechar o app.
        let loja = try Loja(soNaMemoria: argumento("gravar") == nil)
        if argumento("vazio") == nil { loja.alterar { $0 = exemplo() } }
        return loja
    }

    static func exemplo() -> DadosFinanceiros {
        let hoje = Dia.hoje
        let mes = hoje.mesAno
        var categorias = Categoria.iniciais
        categorias[0].limite = 90_000
        categorias[1].limite = 25_000
        categorias[4].limite = 40_000
        let id = categorias.map(\.id)
        let cartao = Cartao(apelido: "Cartão roxo", diaFechamento: 3, diaVencimento: 10)
        let compra = Gasto(nome: "Fone de ouvido", valor: 29_990, categoria: id[4], dia: mes.anterior.dia(20),
                           forma: .credito, cartao: cartao.id, parcelas: 3).normalizado(cartoes: [cartao])
        return DadosFinanceiros(
            categorias: categorias,
            entradas: [
                Entrada(nome: "Salário", valor: 420_000, dia: mes.dia(5), recebido: true),
                Entrada(nome: "Freelance de site", valor: 85_000, dia: mes.dia(20)),
                Entrada(nome: "Salário", valor: 420_000, dia: mes.anterior.dia(5), recebido: true),
            ],
            contasFixas: [
                ContaFixa(nome: "Aluguel", valor: 120_000, mes: mes, diaVencimento: 5, categoria: id[2], pago: true),
                ContaFixa(nome: "Internet", valor: 9_990, mes: mes, diaVencimento: min(hoje.dia + 2, 28), categoria: id[2]),
                ContaFixa(nome: "Academia", valor: 11_990, mes: mes, diaVencimento: 31, categoria: id[3]),
            ],
            gastos: [
                Gasto(nome: "Mercado do mês", valor: 64_235, categoria: id[0], dia: mes.dia(3), forma: .debito),
                Gasto(nome: "Uber", valor: 2_790, categoria: id[1], dia: mes.dia(4)),
                Gasto(nome: "Gasolina", valor: 23_000, categoria: id[1], dia: mes.dia(7), forma: .debito),
                Gasto(nome: "Cinema", valor: 6_400, categoria: id[4], dia: mes.dia(9), forma: .dinheiro),
                Gasto(nome: "Padaria", valor: 3_250, categoria: id[0], dia: mes.dia(10)),
                Gasto(nome: "Mercado", valor: 205_000, categoria: id[0], dia: mes.anterior.dia(8)),
                compra,
            ],
            cartoes: [cartao],
            metas: [Meta(nome: "Viagem de férias", alvo: 500_000, guardado: 180_000, prazo: mes.somando(8).dia(15))],
            investimentos: [Investimento(nome: "Tesouro Selic", valor: 30_000, dia: mes.dia(6))],
            tarefas: [Tarefa(titulo: "Pagar o IPVA", dia: hoje.somando(dias: 3)),
                      Tarefa(titulo: "Pedir segunda via da luz", dia: hoje),
                      Tarefa(titulo: "Organizar recibos", concluida: true)])
    }
}
#endif
