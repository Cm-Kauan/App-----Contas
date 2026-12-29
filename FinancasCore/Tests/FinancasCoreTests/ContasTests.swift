import Foundation
import Testing
@testable import FinancasCore

private let setembro = MesAno(ano: 2026, mes: 9)
private let agosto = MesAno(ano: 2026, mes: 8)

@Suite("Datas e dinheiro")
struct BaseTests {
    @Test func mesesViramOAno() {
        #expect(MesAno(ano: 2026, mes: 12).proximo == MesAno(ano: 2027, mes: 1))
        #expect(MesAno(ano: 2026, mes: 1).anterior == MesAno(ano: 2025, mes: 12))
        #expect(MesAno(ano: 2026, mes: 11).distancia(ate: MesAno(ano: 2027, mes: 2)) == 3)
        #expect(MesAno(codigo: 202609) == setembro)
    }

    @Test func diasSomados() {
        #expect(MesAno(ano: 2026, mes: 12).dia(30).somando(dias: 5) == MesAno(ano: 2027, mes: 1).dia(4))
        #expect(MesAno(ano: 2028, mes: 3).dia(1).somando(dias: -1) == MesAno(ano: 2028, mes: 2).dia(29))
        #expect(Dia(codigo: 20260915).texto == "15/09/2026")
        #expect(Dia(validando: 2026, 2, 30) == nil)
    }

    @Test func dataDoSistemaIdaEVolta() {
        let d = setembro.dia(1)
        #expect(Dia(d.data()) == d)
        #expect(Dia(d.data(hora: 0)) == d)
        #expect(Dia(d.data(hora: 23, minuto: 59)) == d)
    }

    @Test func formatoBrasileiro() {
        #expect(Dinheiro.formatar(123_456) == "R$ 1.234,56")
        #expect(Dinheiro.formatar(0) == "R$ 0,00")
        #expect(Dinheiro.formatar(5) == "R$ 0,05")
        #expect(Dinheiro.formatar(100_000_000) == "R$ 1.000.000,00")
        #expect(Dinheiro.formatar(-500) == "−R$ 5,00")
    }

    @Test(arguments: [("50", 5000), ("50,9", 5090), ("R$ 50,90", 5090), ("50.90", 5090), ("1.234,56", 123_456),
                      ("1.200", 120_000), ("1.234.567", 123_456_700)])
    func leituraDeValores(texto: String, centavos: Int) {
        #expect(Dinheiro.interpretar(texto) == centavos)
    }

    @Test(arguments: ["", "abc", "1,2,3", "12.34.5", "1,234"])
    func leituraRecusaInvalidos(texto: String) {
        #expect(Dinheiro.interpretar(texto) == nil)
    }

    @Test func porcentagens() {
        #expect(Porcentagem.texto(parte: 1, total: 8) == "12,5%")
        #expect(Porcentagem.texto(parte: 1, total: 2) == "50%")
        #expect(Porcentagem.texto(parte: 1, total: 0) == nil)
    }
}

@Suite("Resumo do mês")
struct ResumoTests {
    // Obrigatório 1
    @Test func disponivelDoMes() {
        let d = DadosFinanceiros(
            entradas: [Entrada(nome: "Salário", valor: 250_000, dia: setembro.dia(5), recebido: true),
                       Entrada(nome: "Freelance", valor: 81_400, dia: setembro.dia(20))],
            contasFixas: [ContaFixa(nome: "Internet", valor: 10_000, mes: setembro, diaVencimento: 10, pago: true),
                          ContaFixa(nome: "Aluguel", valor: 65_690, mes: setembro, diaVencimento: 5)],
            gastos: [Gasto(nome: "Mercado", valor: 206_060, dia: setembro.dia(8))])
        let r = d.resumo(de: setembro)
        #expect(r.entradas == 331_400)
        #expect(r.fixas == 75_690)
        #expect(r.variaveis == 206_060)
        #expect(Dinheiro.formatar(r.saidas) == "R$ 2.817,50")
        #expect(Dinheiro.formatar(r.disponivel) == "R$ 496,50")
        #expect(r.recebido == 250_000 && r.aReceber == 81_400)
        #expect(r.fixasPagas == 10_000 && r.fixasPendentes == 65_690)
    }

    // Obrigatório 7
    @Test func mesVazioEAnteriorZerado() {
        var d = DadosFinanceiros()
        #expect(d.resumo(de: setembro).vazio)
        #expect(d.variacaoDasSaidas(em: setembro) == nil)
        #expect(d.textoDaComparacao(em: setembro) == nil)
        #expect(d.evolucao(de: setembro).count == 30)
        #expect(d.evolucao(de: setembro).allSatisfy { $0.entradas == 0 && $0.saidas == 0 })
        #expect(d.alertas(hoje: setembro.dia(1)).isEmpty)
        #expect(d.previaDaReplicacao(de: setembro).vazia)
        d.gastos = [Gasto(nome: "Uber", valor: 2000, dia: setembro.dia(1))]
        #expect(d.textoDaComparacao(em: setembro) == nil)
    }

    @Test func comparacaoComMesAnterior() {
        var d = DadosFinanceiros(gastos: [Gasto(nome: "A", valor: 10_000, dia: agosto.dia(3)),
                                          Gasto(nome: "B", valor: 11_100, dia: setembro.dia(3))])
        #expect(d.textoDaComparacao(em: setembro) == "11% mais que Agosto")
        d.gastos[1].valor = 7_500
        #expect(d.textoDaComparacao(em: setembro) == "25% menos que Agosto")
        d.gastos[1].valor = 10_000
        #expect(d.textoDaComparacao(em: setembro) == "Praticamente igual a Agosto")
    }

    @Test func evolucaoTerminaNosTotais() {
        let cartao = Cartao(apelido: "Azul", diaFechamento: 3, diaVencimento: 10)
        let compra = Gasto(nome: "Tênis", valor: 30_000, dia: agosto.dia(20), forma: .credito, cartao: cartao.id, parcelas: 3)
            .normalizado(cartoes: [cartao])
        let d = DadosFinanceiros(
            entradas: [Entrada(nome: "Salário", valor: 100_000, dia: setembro.dia(5))],
            contasFixas: [ContaFixa(nome: "Luz", valor: 9_000, mes: setembro, diaVencimento: 31)],
            gastos: [compra, Gasto(nome: "Pão", valor: 500, dia: setembro.dia(1))], cartoes: [cartao],
            investimentos: [Investimento(nome: "Tesouro", valor: 5_000, dia: setembro.dia(15))])
        let pontos = d.evolucao(de: setembro)
        let r = d.resumo(de: setembro)
        #expect(pontos.last?.entradas == r.entradas)
        #expect(pontos.last?.saidas == r.saidas)
        #expect(r.saidas == 9_000 + 10_000 + 500 + 5_000)
        #expect(pontos[8].saidas == 500 && pontos[9].saidas == 10_500)
    }

    // Obrigatório 5
    @Test func vencimentoNoDia31() {
        func vence(_ ano: Int, _ mes: Int) -> Int {
            ContaFixa(nome: "Luz", valor: 1, mes: MesAno(ano: ano, mes: mes), diaVencimento: 31).vencimento.dia
        }
        #expect(vence(2026, 1) == 31)
        #expect(vence(2026, 2) == 28)
        #expect(vence(2028, 2) == 29)
        #expect(vence(2026, 4) == 30)
    }

    @Test func limitesEAlertas() {
        var categorias = Categoria.iniciais
        categorias[0].limite = 10_000
        categorias[1].limite = 10_000
        categorias[4].limite = 10_000
        let d = DadosFinanceiros(
            categorias: categorias,
            contasFixas: [ContaFixa(nome: "Luz", valor: 5_000, mes: setembro, diaVencimento: 12),
                          ContaFixa(nome: "Água", valor: 5_000, mes: setembro, diaVencimento: 8),
                          ContaFixa(nome: "Longe", valor: 5_000, mes: setembro, diaVencimento: 30),
                          ContaFixa(nome: "Paga", valor: 5_000, mes: setembro, diaVencimento: 11, pago: true)],
            gastos: [Gasto(nome: "Mercado", valor: 8_000, categoria: categorias[0].id, dia: setembro.dia(2)),
                     Gasto(nome: "Uber", valor: 12_000, categoria: categorias[1].id, dia: setembro.dia(2)),
                     Gasto(nome: "Bar", valor: 7_999, categoria: categorias[4].id, dia: setembro.dia(2))])
        let usos = d.usoDosLimites(em: setembro)
        #expect(usos.map(\.situacao) == [.atencao, .estourado, .tranquilo])
        #expect(usos.map(\.porcentagem) == [80, 120, 79])
        let a = d.alertas(hoje: setembro.dia(10))
        #expect(a.map(\.titulo) == ["Limite de Alimentação", "Limite de Transporte", "Água", "Luz"])
        #expect(a[2].urgente && !a[3].urgente)
    }

    @Test func metaPorMes() {
        let m = Meta(nome: "Viagem", alvo: 100_000, guardado: 0, prazo: MesAno(ano: 2026, mes: 11).dia(30))
        #expect(m.porMes(hoje: setembro.dia(10)) == 33_334)
        #expect(m.porMes(hoje: MesAno(ano: 2027, mes: 5).dia(1)) == 100_000)
        #expect(Meta(nome: "Ok", alvo: 100, guardado: 200, prazo: setembro.dia(1)).porMes(hoje: setembro.dia(1)) == 0)
    }

    @Test func apagarCategoriaMoveParaOutros() {
        let lazer = Categoria.iniciais[4].id
        var d = DadosFinanceiros(contasFixas: [ContaFixa(nome: "Streaming", valor: 1, mes: setembro, diaVencimento: 1, categoria: lazer)],
                                 gastos: [Gasto(nome: "Cinema", valor: 1, categoria: lazer, dia: setembro.dia(1))])
        d.apagarCategoria(lazer)
        d.apagarCategoria(Categoria.idOutros)
        #expect(d.categorias.count == 6)
        #expect(d.gastos[0].categoria == Categoria.idOutros && d.contasFixas[0].categoria == Categoria.idOutros)
    }
}

@Suite("Cartão")
struct CartaoTests {
    // Obrigatório 3
    @Test func parcelasSomamOTotal() {
        #expect(Dinheiro.dividir(10_000, em: 3) == [3_334, 3_333, 3_333])
        for total in [1, 99, 100, 12_345, 999_999] {
            for n in 1...24 { #expect(Dinheiro.dividir(total, em: n).reduce(0, +) == total) }
        }
    }

    // Obrigatório 4
    @Test func faturaCerta() {
        // Fecha dia 25, vence dia 5 do mês seguinte.
        let c = Cartao(apelido: "Roxo", diaFechamento: 25, diaVencimento: 5)
        #expect(c.fatura(daCompraEm: setembro.dia(24)) == MesAno(ano: 2026, mes: 10))
        #expect(c.fatura(daCompraEm: setembro.dia(25)) == MesAno(ano: 2026, mes: 11))
        #expect(c.fatura(daCompraEm: MesAno(ano: 2026, mes: 11).dia(26)) == MesAno(ano: 2027, mes: 1))
        #expect(c.fatura(daCompraEm: MesAno(ano: 2026, mes: 12).dia(10)) == MesAno(ano: 2027, mes: 1))
        #expect(c.fatura(daCompraEm: MesAno(ano: 2026, mes: 12).dia(28)) == MesAno(ano: 2027, mes: 2))
        // Fecha dia 3, vence dia 10 do mesmo mês.
        let d = Cartao(apelido: "Azul", diaFechamento: 3, diaVencimento: 10)
        #expect(d.fatura(daCompraEm: setembro.dia(2)) == setembro)
        #expect(d.fatura(daCompraEm: setembro.dia(3)) == MesAno(ano: 2026, mes: 10))
        #expect(d.fatura(daCompraEm: MesAno(ano: 2026, mes: 12).dia(20)) == MesAno(ano: 2027, mes: 1))
        // Fechamento no dia 31 em fevereiro.
        let f = Cartao(apelido: "Fim", diaFechamento: 31, diaVencimento: 10)
        #expect(f.fatura(daCompraEm: MesAno(ano: 2026, mes: 2).dia(27)) == MesAno(ano: 2026, mes: 3))
        #expect(f.fatura(daCompraEm: MesAno(ano: 2026, mes: 2).dia(28)) == MesAno(ano: 2026, mes: 4))
    }

    @Test func compraNoCartaoContaSoNaFatura() {
        let c = Cartao(apelido: "Roxo", diaFechamento: 25, diaVencimento: 5)
        let compra = Gasto(nome: "Fone", valor: 10_000, dia: MesAno(ano: 2026, mes: 11).dia(10), forma: .credito,
                           cartao: c.id, parcelas: 3).normalizado(cartoes: [c])
        let d = DadosFinanceiros(gastos: [compra], cartoes: [c])
        let novembro = d.resumo(de: MesAno(ano: 2026, mes: 11))
        #expect(novembro.variaveis == 0 && novembro.faturas == 0)
        #expect(d.resumo(de: MesAno(ano: 2026, mes: 12)).faturas == 3_334)
        #expect(d.resumo(de: MesAno(ano: 2027, mes: 1)).faturas == 3_333)
        #expect(d.resumo(de: MesAno(ano: 2027, mes: 2)).faturas == 3_333)
        #expect(d.resumo(de: MesAno(ano: 2027, mes: 3)).faturas == 0)
        #expect(d.resumo(de: MesAno(ano: 2026, mes: 12)).variaveis == 0)
    }

    @Test func creditoSemCartaoViraGastoComum() {
        let g = Gasto(nome: "X", valor: 100, dia: setembro.dia(1), forma: .credito, cartao: UUID(), parcelas: 5)
            .normalizado(cartoes: [])
        #expect(g.cartao == nil && g.parcelas == 1 && !g.vaiParaFatura)
        #expect(DadosFinanceiros(gastos: [g]).resumo(de: setembro).variaveis == 100)
    }

    @Test func faturaAbertaApareceNoSinoAtePagar() {
        let c = Cartao(apelido: "Roxo", diaFechamento: 25, diaVencimento: 5)
        let compra = Gasto(nome: "Fone", valor: 9_000, dia: agosto.dia(10), forma: .credito, cartao: c.id).normalizado(cartoes: [c])
        var d = DadosFinanceiros(gastos: [compra], cartoes: [c])
        #expect(d.alertas(hoje: setembro.dia(1)).map(\.titulo) == ["Fatura Roxo"])
        d.faturasPagas = [FaturaPaga(cartao: c.id, mes: setembro)]
        #expect(d.alertas(hoje: setembro.dia(1)).isEmpty)
    }
}

@Suite("Replicar mês")
struct ReplicacaoTests {
    // Obrigatório 6
    @Test func replicarDuasVezesNaoDuplica() {
        var d = DadosFinanceiros(
            entradas: [Entrada(nome: "Salário", valor: 250_000, dia: setembro.dia(5), recebido: true)],
            contasFixas: [ContaFixa(nome: "Luz", valor: 9_000, mes: setembro, diaVencimento: 31, pago: true)])
        let previa = d.previaDaReplicacao(de: setembro)
        d.replicar(previa)
        d.replicar(previa)
        d.replicar(d.previaDaReplicacao(de: setembro))
        let outubro = MesAno(ano: 2026, mes: 10)
        #expect(d.entradas(em: outubro).count == 1 && d.contasFixas(em: outubro).count == 1)
        #expect(d.entradas(em: outubro)[0].recebido == false && d.contasFixas(em: outubro)[0].pago == false)
        #expect(d.previaDaReplicacao(de: setembro).jaReplicados == 2)
    }

    @Test func escolherItensEManterODia31() {
        let janeiro = MesAno(ano: 2026, mes: 1)
        var d = DadosFinanceiros(entradas: [Entrada(nome: "Salário", valor: 1, dia: janeiro.dia(31)),
                                            Entrada(nome: "Avulso", valor: 1, dia: janeiro.dia(10))])
        let p = d.previaDaReplicacao(de: janeiro)
        d.replicar(p, escolhidos: Set(p.entradas.filter { $0.nome == "Salário" }.map(\.id)))
        d.replicar(d.previaDaReplicacao(de: janeiro.proximo))
        #expect(d.entradas(em: janeiro.proximo).map(\.dia.dia) == [28])
        #expect(d.entradas(em: MesAno(ano: 2026, mes: 3)).map(\.dia.dia) == [31])
    }

    @Test func viraOAno() {
        let dezembro = MesAno(ano: 2026, mes: 12)
        var d = DadosFinanceiros(contasFixas: [ContaFixa(nome: "Luz", valor: 1, mes: dezembro, diaVencimento: 10)])
        d.replicar(d.previaDaReplicacao(de: dezembro))
        #expect(d.contasFixas(em: MesAno(ano: 2027, mes: 1)).count == 1)
    }
}

@Suite("Contas fixas automáticas")
struct ContasAutomaticasTests {
    private let outubro = MesAno(ano: 2026, mes: 10)
    private let dezembro = MesAno(ano: 2026, mes: 12)
    private let luz = ContaFixa(nome: "Luz", valor: 9_000, mes: setembro, diaVencimento: 31, pago: true)
    private let internet = ContaFixa(nome: "Internet", valor: 10_000, mes: setembro, diaVencimento: 10)

    @Test func copiaSoContasFixasComoPendentes() {
        var d = DadosFinanceiros(entradas: [Entrada(nome: "Salário", valor: 1, dia: setembro.dia(5))], contasFixas: [luz])
        d.prepararContasFixas(ate: outubro, desde: setembro)
        #expect(d.contasFixas(em: outubro).map(\.nome) == ["Luz"])
        #expect(d.contasFixas(em: outubro)[0].pago == false && d.contasFixas(em: outubro)[0].vencimento.dia == 31)
        #expect(d.entradas(em: outubro).isEmpty)
        #expect(d.contasFixas(em: setembro) == [luz])
    }

    @Test func contaApagadaNaoVolta() {
        var d = DadosFinanceiros(contasFixas: [luz, internet])
        d.prepararContasFixas(ate: outubro, desde: setembro)
        d.contasFixas.removeAll { $0.mes == outubro && $0.nome == "Luz" }
        d.prepararContasFixas(ate: outubro, desde: outubro)
        #expect(d.contasFixas(em: outubro).map(\.nome) == ["Internet"])
        d.prepararContasFixas(ate: outubro.proximo, desde: outubro)
        #expect(d.contasFixas(em: outubro.proximo).map(\.nome) == ["Internet"])
    }

    @Test func respeitaOQueFoiReplicadoNaMao() {
        var d = DadosFinanceiros(contasFixas: [luz, internet])
        let p = d.previaDaReplicacao(de: setembro)
        d.replicar(p, escolhidos: Set(p.contasFixas.filter { $0.nome == "Luz" }.map(\.id)))
        d.prepararContasFixas(ate: outubro, desde: setembro)
        #expect(d.contasFixas(em: outubro).map(\.nome) == ["Luz"])
    }

    @Test func contaAvulsaDoMesSeguinteNaoImpedeACopia() {
        var d = DadosFinanceiros(contasFixas: [luz, ContaFixa(nome: "IPVA", valor: 1, mes: outubro, diaVencimento: 5)])
        d.prepararContasFixas(ate: outubro, desde: setembro)
        #expect(Set(d.contasFixas(em: outubro).map(\.nome)) == ["Luz", "IPVA"])
    }

    @Test func mesesSemAbrirEViradaDoAno() {
        var d = DadosFinanceiros(contasFixas: [luz])
        d.prepararContasFixas(ate: dezembro.somando(2), desde: setembro)
        #expect(d.contasFixas.count == 6)
        #expect(d.contasFixas(em: dezembro.somando(2))[0].vencimento.dia == 28)
    }

    @Test func primeiroUso() {
        var d = DadosFinanceiros(contasFixas: [luz])
        d.prepararContasFixas(ate: setembro, desde: nil)
        #expect(d.contasFixas == [luz])
        d.prepararContasFixas(ate: outubro, desde: nil)
        #expect(d.contasFixas(em: outubro).count == 1)
        var vazio = DadosFinanceiros()
        vazio.prepararContasFixas(ate: outubro, desde: nil)
        #expect(vazio.semConteudo)
    }

    @Test func relogioErradoNaoCriaContas() {
        var d = DadosFinanceiros(contasFixas: [luz])
        d.prepararContasFixas(ate: MesAno(ano: 2090, mes: 1), desde: setembro)
        d.prepararContasFixas(ate: agosto, desde: setembro)
        #expect(d.contasFixas == [luz])
    }
}

@Suite("Backup")
struct BackupTests {
    static func completo() -> DadosFinanceiros {
        let c = Cartao(apelido: "Roxo", diaFechamento: 25, diaVencimento: 5)
        return DadosFinanceiros(
            entradas: [Entrada(nome: "Salário \"extra\"; açaí", valor: 331_400, dia: setembro.dia(5), recebido: true)],
            contasFixas: [ContaFixa(nome: "Luz", valor: 9_000, mes: setembro, diaVencimento: 31)],
            gastos: [Gasto(nome: "=1+1", valor: 1_050, dia: setembro.dia(8)),
                     Gasto(nome: "Fone", valor: 10_000, dia: setembro.dia(8), forma: .credito, cartao: c.id, parcelas: 3)
                         .normalizado(cartoes: [c])],
            cartoes: [c], faturasPagas: [FaturaPaga(cartao: c.id, mes: setembro)],
            metas: [Meta(nome: "Viagem", alvo: 100_000, guardado: 10, prazo: setembro.dia(30))],
            investimentos: [Investimento(nome: "Tesouro", valor: 5_000, dia: setembro.dia(1))],
            tarefas: [Tarefa(titulo: "Ligar", dia: setembro.dia(2), lembrete: Lembrete(dia: setembro.dia(2), hora: 9, minuto: 30)),
                      Tarefa(titulo: "Sem data", concluida: true)])
    }

    // Obrigatório 8
    @Test func idaEVolta() throws {
        let d = Self.completo()
        let lido = try Backup.ler(Backup.exportar(d))
        #expect(lido.dados == d)
    }

    @Test func recusaArquivosRuins() throws {
        #expect(throws: ErroDeBackup.arquivoInvalido) { try Backup.ler(Data("oi".utf8)) }
        #expect(throws: ErroDeBackup.arquivoInvalido) { try Backup.ler(Data(#"{"formato":"outro","versao":1}"#.utf8)) }
        #expect(throws: ErroDeBackup.versaoMaisNova(99)) {
            try Backup.ler(Data(#"{"formato":"app-financas","versao":99}"#.utf8))
        }
        var d = Self.completo()
        d.entradas[0].valor = -1
        #expect(throws: ErroDeBackup.self) { try Backup.ler(Backup.exportar(d)) }
        d = Self.completo()
        d.cartoes = []
        #expect(throws: ErroDeBackup.self) { try Backup.ler(Backup.exportar(d)) }
        d = Self.completo()
        d.contasFixas.append(d.contasFixas[0])
        #expect(throws: ErroDeBackup.self) { try Backup.ler(Backup.exportar(d)) }
    }

    @Test func nomesDoBackupAutomatico() throws {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = try #require(TimeZone(identifier: "America/Sao_Paulo"))
        let quando = setembro.dia(5).data(hora: 7, minuto: 4, calendario: c)
        #expect(Backup.nomeAutomatico(em: quando, calendario: c) == "backup-automatico-2026-09-05-070400.json")
    }

    @Test func limpezaSoApagaBackupsAutomaticosAntigos() {
        let nossos = (1...4).map { "backup-automatico-2026-09-0\($0)-070400.json" }
        let outros = ["backup-financas-2026-01-01.json", "backup-automatico-importante.json", "foto.png",
                      "backup-automatico-2026-01-01-070400 2.json", "backup-automatico-2020-ab-cd-efghij.json"]
        #expect(Backup.automaticosParaApagar(outros + nossos.reversed(), manter: 3) == [nossos[0]])
        #expect(Backup.automaticosParaApagar(outros + nossos, manter: 14).isEmpty)
    }

    @Test func csvSeguro() {
        let linhas = Backup.csv(Self.completo()).components(separatedBy: "\r\n")
        #expect(linhas.count == 7)
        #expect(linhas[0].hasSuffix("Situação;Parcelas;Valor"))
        #expect(linhas.contains { $0.contains("\"Salário \"\"extra\"\"; açaí\"") && $0.hasSuffix("3314,00") })
        #expect(linhas.contains { $0.contains(";'=1+1;") && $0.hasSuffix(";-10,50") })
        #expect(linhas.contains { $0.contains("Compra no cartão;Fone") && $0.hasSuffix(";3;-100,00") })
    }
}
