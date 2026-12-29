import Foundation
import Testing
@testable import FinancasCore

@Suite("Interpretador por regras")
struct InterpretadorTests {
    /// Resumo curto de cada lançamento, para comparar de um jeito fácil de ler.
    func ler(_ texto: String) -> [String] {
        Interpretador().interpretar(texto).map { "\($0.tipo.rawValue)|\($0.nome)|\($0.valor)" }
    }

    // Obrigatório 2
    @Test func fraseDoPedido() {
        let itens = Interpretador().interpretar(
            "Hoje eu gastei 50 reais no mercado, recebi um freelance de 80 reais e cortei o cabelo, 35 reais")
        #expect(itens.map(\.tipo) == [.gasto, .entrada, .gasto])
        #expect(itens.map(\.valor) == [5_000, 8_000, 3_500])
        #expect(itens.map(\.nome) == ["Mercado", "Freelance", "Corte de cabelo"])
        #expect(itens[0].categoria == Categoria.iniciais[0].id)
        #expect(Dinheiro.formatar(itens.saldoDoLote) == "−R$ 5,00")
    }

    @Test(arguments: [
        ("50 reais", 5_000), ("R$ 50,90", 5_090), ("cinquenta reais", 5_000), ("mil e duzentos", 120_000),
        ("R$50", 5_000), ("50,90", 5_090), ("mil reais", 100_000), ("dois mil e quinhentos reais", 250_000),
        ("cento e vinte e cinco reais", 12_500), ("vinte reais e cinquenta centavos", 2_050), ("3 mil", 300_000),
        ("2 mil e 500", 250_000), ("1,5 mil", 150_000), ("R$ 1.234,56", 123_456), ("cem reais", 10_000),
        ("cinquenta centavos", 50), ("mil duzentos e trinta e quatro reais", 123_400), ("trinta e cinco", 3_500),
        ("dez mil reais", 1_000_000), ("dois reais", 200),
    ])
    func valores(texto: String, centavos: Int) {
        #expect(Interpretador().valoresCitados(em: texto) == [centavos])
        #expect(Interpretador().valoresCitados(em: "gastei \(texto) no mercado") == [centavos])
    }

    @Test func semPontuacao() {
        #expect(ler("gastei 50 reais no mercado recebi 80 reais de freelance paguei 35 reais de luz")
            == ["gasto|Mercado|5000", "entrada|Freelance|8000", "gasto|Luz|3500"])
        #expect(ler("mercado 50 farmácia 30") == ["gasto|Mercado|5000", "gasto|Farmácia|3000"])
        #expect(ler("gastei 50 no mercado 30 na farmácia") == ["gasto|Mercado|5000", "gasto|Farmácia|3000"])
    }

    @Test func listaCurta() {
        #expect(ler("Mercado 50, uber 20 e farmácia 30,50.")
            == ["gasto|Mercado|5000", "gasto|Uber|2000", "gasto|Farmácia|3050"])
        #expect(ler("pão e leite 20 reais") == ["gasto|Pão e leite|2000"])
        #expect(ler("50 reais, mercado, 20 reais, uber") == ["gasto|Mercado|5000", "gasto|Uber|2000"])
    }

    @Test func tipos() {
        #expect(ler("recebi três mil de salário e investi quinhentos no tesouro direto")
            == ["entrada|Salário|300000", "investimento|Tesouro direto|50000"])
        #expect(ler("recebi 100 reais do João e 50 reais da Maria") == ["entrada|João|10000", "entrada|Maria|5000"])
        #expect(ler("ganhei 80 reais, mercado 50 reais") == ["entrada|Entrada|8000", "gasto|Mercado|5000"])
        #expect(ler("no posto gastei 200 reais") == ["gasto|Posto|20000"])
        #expect(ler("almocei 32 reais e abasteci 150") == ["gasto|Almoço|3200", "gasto|Combustível|15000"])
    }

    @Test func quantidadeNaoEhDinheiro() {
        #expect(ler("comprei duas pizzas por 80 reais") == ["gasto|Duas pizzas|8000"])
        #expect(ler("comprei 2 pizzas por 80 reais").count == 1)
        #expect(ler("no dia 15 paguei 90 reais de internet").map { $0.hasSuffix("|9000") } == [true])
        #expect(ler("fui ao mercado").isEmpty)
        #expect(ler("").isEmpty)
    }

    @Test func pagamentoEParcelas() {
        let a = Interpretador().interpretar("comprei um tênis de 300 reais no crédito em 3 vezes e paguei 20 reais de uber no pix")
        #expect(a.map(\.nome) == ["Tênis", "Uber"])
        #expect(a.map(\.valor) == [30_000, 2_000])
        #expect(a.map(\.forma) == [.credito, .pix])
        #expect(a.map(\.parcelas) == [3, 1])

        let b = Interpretador().interpretar("comprei um celular em 10x de 200 reais")
        #expect(b.map(\.valor) == [200_000])
        #expect(b.first?.parcelas == 10 && b.first?.forma == .credito && b.first?.nome == "Celular")

        let c = Interpretador().interpretar("gastei 40 reais no mercado, no cartão de débito, e 15 reais na padaria em dinheiro")
        #expect(c.map(\.forma) == [.debito, .dinheiro])
        #expect(c.map(\.nome) == ["Mercado", "Padaria"])
    }

    @Test func datas() {
        let i = Interpretador().interpretar("ontem gastei 50 reais no mercado e hoje paguei 20 reais de uber")
        #expect(i.map(\.diasAtras) == [1, 0])
        #expect(i.map(\.nome) == ["Mercado", "Uber"])
    }

    @Test func categoriaCriadaPelaPessoa() {
        let pets = Categoria(nome: "Pets", icone: "pawprint.fill", cor: "azul", ordem: 9)
        let i = Interpretador(categorias: Categoria.iniciais + [pets]).interpretar("gastei 90 reais com pets")
        #expect(i.first?.categoria == pets.id)
    }

    @Test func conferenciaDaIA() {
        let texto = "gastei 50 reais no mercado e 20 de uber"
        let certos = Interpretador().interpretar(texto)
        #expect(ConferenciaDaIA.confere(certos, texto: texto))
        var errados = certos
        errados[0].valor = 500
        #expect(!ConferenciaDaIA.confere(errados, texto: texto))
        #expect(!ConferenciaDaIA.confere([], texto: texto))
    }

    @Test func lancarLote() {
        let c = Cartao(apelido: "Roxo", diaFechamento: 25, diaVencimento: 5)
        var d = DadosFinanceiros(cartoes: [c])
        let hoje = MesAno(ano: 2026, mes: 9).dia(1)
        d.lancar([LancamentoInterpretado(tipo: .entrada, nome: "Freela", valor: 8_000),
                  LancamentoInterpretado(tipo: .gasto, nome: "Tênis", valor: 30_000, forma: .credito, parcelas: 3, diasAtras: 1),
                  LancamentoInterpretado(tipo: .investimento, nome: "CDB", valor: 100)], hoje: hoje, cartao: c.id)
        #expect(d.entradas.first?.recebido == true)
        #expect(d.gastos.first?.dia == MesAno(ano: 2026, mes: 8).dia(31))
        #expect(d.gastos.first?.primeiraFatura == MesAno(ano: 2026, mes: 10))
        #expect(d.investimentos.count == 1)
    }
}
