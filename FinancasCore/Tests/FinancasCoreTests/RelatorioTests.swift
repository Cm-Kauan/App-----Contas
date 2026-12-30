import Foundation
import Testing
@testable import FinancasCore

@Suite("Relatórios")
struct RelatorioTests {
    private let agosto = MesAno(ano: 2026, mes: 8)
    private let setembro = MesAno(ano: 2026, mes: 9)
    private let outubro = MesAno(ano: 2026, mes: 10)

    private func dados() -> DadosFinanceiros {
        let c = Cartao(apelido: "Roxo", diaFechamento: 25, diaVencimento: 5)
        let id = Categoria.iniciais.map(\.id)
        return DadosFinanceiros(
            entradas: [Entrada(nome: "Salário", valor: 300_000, dia: agosto.dia(5)), Entrada(nome: "Salário", valor: 310_000, dia: setembro.dia(5))],
            contasFixas: [ContaFixa(nome: "Aluguel", valor: 90_000, mes: setembro, diaVencimento: 10, categoria: id[2])],
            gastos: [Gasto(nome: "Mercado", valor: 40_000, categoria: id[0], dia: agosto.dia(3)),
                     Gasto(nome: "Feira", valor: 5_000, categoria: id[0], dia: setembro.dia(3)),
                     Gasto(nome: "Órfão", valor: 700, categoria: UUID(), dia: setembro.dia(4)),
                     // Faturas de setembro, outubro e novembro.
                     Gasto(nome: "Jantar", valor: 10_000, categoria: id[0], dia: agosto.dia(10), forma: .credito, cartao: c.id, parcelas: 3)
                         .normalizado(cartoes: [c])],
            cartoes: [c], investimentos: [Investimento(nome: "Tesouro", valor: 20_000, dia: setembro.dia(1))])
    }

    @Test func periodosDoCalendario() {
        #expect(Periodo.trimestre.meses(com: agosto).map(\.mes) == [7, 8, 9])
        #expect(Periodo.semestre.meses(com: agosto).map(\.mes) == Array(7...12))
        #expect(Periodo.ano.meses(com: agosto).map(\.mes) == Array(1...12))
        #expect(Periodo.mes.meses(com: agosto) == [agosto])
        #expect(Periodo.trimestre.meses(com: MesAno(ano: 2026, mes: 12)).map(\.codigo) == [202610, 202611, 202612])
        #expect(Periodo.trimestre.titulo(com: agosto) == "3º trimestre de 2026")
        #expect(Periodo.semestre.titulo(com: MesAno(ano: 2026, mes: 6)) == "1º semestre de 2026")
        #expect(Periodo.ano.titulo(com: agosto) == "2026" && Periodo.mes.titulo(com: agosto) == "Agosto de 2026")
    }

    @Test func totaisIguaisAosDoResumo() {
        let d = dados()
        let r = d.relatorio(de: Periodo.trimestre.meses(com: setembro))
        #expect(r.entradas == 610_000)
        #expect(r.saidas == 40_000 + 90_000 + 5_000 + 700 + 3_334 + 20_000)
        #expect(r.resultado == r.entradas - r.saidas)
        #expect(r.meses[2] == d.resumo(de: setembro))
        #expect(r.categorias.map(\.total).reduce(0, +) + r.investimentos == r.saidas)
        #expect(r.categorias.map(\.categoria.nome) == ["Moradia", "Alimentação", "Outros"])
        #expect(DadosFinanceiros().relatorio(de: [setembro]).vazio)
    }

    @Test func itensFormamOTotalDaCategoria() {
        let d = dados()
        let meses = Periodo.ano.meses(com: setembro)
        let r = d.relatorio(de: meses)
        for g in r.categorias {
            let itens = d.itens(da: g.id, em: meses)
            #expect(itens.map(\.valor).reduce(0, +) == g.total)
            #expect(Set(itens.map(\.id)).count == itens.count)
        }
        #expect(d.itens(da: Categoria.idOutros, em: meses).map(\.nome) == ["Órfão"])
        #expect(d.itens(da: Categoria.iniciais[0].id, em: [setembro]).map(\.detalhe) == ["Roxo · Parcela 1 de 3", "Pix"])
    }

    @Test func parcelasComprometidas() {
        let d = dados()
        #expect(d.faturasComprometidas(depoisDe: agosto).map(\.total) == [3_334, 3_333, 3_333])
        #expect(d.faturasComprometidas(depoisDe: outubro) == [FaturasDoMes(mes: outubro.proximo, total: 3_333)])
        #expect(d.faturasComprometidas(depoisDe: outubro.proximo).isEmpty)
    }
}
