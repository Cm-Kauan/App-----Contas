import Foundation

/// Uma parcela de uma compra no cartão, dentro da fatura de um mês.
public struct Parcela: Identifiable, Hashable, Sendable {
    public let compra: Gasto
    public let numero: Int
    public let valor: Int
    public let mes: MesAno

    public var id: String { "\(compra.id)-\(numero)" }
    public var texto: String { compra.parcelas == 1 ? "À vista" : "Parcela \(numero) de \(compra.parcelas)" }
}

public struct Fatura: Identifiable, Hashable, Sendable {
    public let cartao: Cartao
    public let mes: MesAno
    public let parcelas: [Parcela]
    public let paga: Bool

    public var id: String { "\(cartao.id)-\(mes.codigo)" }
    public var total: Int { parcelas.reduce(0) { $0 + $1.valor } }
    public var vencimento: Dia { cartao.vencimento(em: mes) }
}

public struct ResumoMes: Hashable, Sendable {
    public let mes: MesAno
    public let recebido: Int
    public let aReceber: Int
    public let fixasPagas: Int
    public let fixasPendentes: Int
    public let variaveis: Int
    public let faturas: Int
    public let investimentos: Int

    public var entradas: Int { recebido + aReceber }
    public var fixas: Int { fixasPagas + fixasPendentes }
    public var saidas: Int { fixas + variaveis + faturas + investimentos }
    public var disponivel: Int { entradas - saidas }
    public var vazio: Bool { entradas == 0 && saidas == 0 }
}

public struct GastoPorCategoria: Identifiable, Hashable, Sendable {
    public let categoria: Categoria
    public let total: Int
    public var id: UUID { categoria.id }
}

public struct PontoDaEvolucao: Identifiable, Hashable, Sendable {
    public let dia: Dia
    public let entradas: Int
    public let saidas: Int
    public var id: Int { dia.codigo }
}

public enum SituacaoDoLimite: Sendable { case tranquilo, atencao, estourado }

public struct UsoDoLimite: Identifiable, Hashable, Sendable {
    public let categoria: Categoria
    public let usado: Int
    public let limite: Int

    public init(categoria: Categoria, usado: Int, limite: Int) {
        self.categoria = categoria
        self.usado = usado
        self.limite = limite
    }

    public var id: UUID { categoria.id }
    public var porcentagem: Int { limite > 0 ? usado * 100 / limite : 0 }
    public var situacao: SituacaoDoLimite {
        if usado >= limite { return .estourado }
        return usado * 100 >= limite * 80 ? .atencao : .tranquilo
    }
}

extension DadosFinanceiros {
    // MARK: Itens do mês

    public func entradas(em mes: MesAno) -> [Entrada] {
        entradas.filter { $0.dia.mesAno == mes }.sorted { ($0.dia, $0.nome) < ($1.dia, $1.nome) }
    }

    public func contasFixas(em mes: MesAno) -> [ContaFixa] {
        contasFixas.filter { $0.mes == mes }.sorted { ($0.vencimento, $0.nome) < ($1.vencimento, $1.nome) }
    }

    /// Gastos variáveis do mês, sem as compras que entram pela fatura do cartão.
    public func gastosVariaveis(em mes: MesAno) -> [Gasto] {
        gastos.filter { !$0.vaiParaFatura && $0.dia.mesAno == mes }.sorted { ($1.dia, $0.nome) < ($0.dia, $1.nome) }
    }

    public func investimentos(em mes: MesAno) -> [Investimento] {
        investimentos.filter { $0.dia.mesAno == mes }.sorted { ($1.dia, $0.nome) < ($0.dia, $1.nome) }
    }

    // MARK: Cartão

    public func parcelas(em mes: MesAno, cartao: UUID? = nil) -> [Parcela] {
        gastos.compactMap { compra -> Parcela? in
            guard compra.vaiParaFatura, cartao == nil || compra.cartao == cartao,
                  let primeira = compra.primeiraFatura else { return nil }
            let indice = primeira.distancia(ate: mes)
            guard indice >= 0, indice < compra.parcelas else { return nil }
            let valores = Dinheiro.dividir(compra.valor, em: compra.parcelas)
            return Parcela(compra: compra, numero: indice + 1, valor: valores[indice], mes: mes)
        }
        .sorted { ($0.compra.dia, $0.compra.nome) < ($1.compra.dia, $1.compra.nome) }
    }

    public func fatura(de cartao: Cartao, em mes: MesAno) -> Fatura {
        Fatura(cartao: cartao, mes: mes, parcelas: parcelas(em: mes, cartao: cartao.id),
               paga: faturasPagas.contains { $0.cartao == cartao.id && $0.mes == mes })
    }

    public func faturas(em mes: MesAno) -> [Fatura] { cartoes.map { fatura(de: $0, em: mes) } }

    // MARK: Contas do mês

    public func resumo(de mes: MesAno) -> ResumoMes {
        let e = entradas(em: mes)
        let f = contasFixas(em: mes)
        return ResumoMes(
            mes: mes,
            recebido: e.filter(\.recebido).somar(\.valor),
            aReceber: e.filter { !$0.recebido }.somar(\.valor),
            fixasPagas: f.filter(\.pago).somar(\.valor),
            fixasPendentes: f.filter { !$0.pago }.somar(\.valor),
            variaveis: gastosVariaveis(em: mes).somar(\.valor),
            faturas: parcelas(em: mes).somar(\.valor),
            investimentos: investimentos(em: mes).somar(\.valor))
    }

    /// Diferença percentual das saídas em relação ao mês anterior. `nil` se o anterior for zero.
    public func variacaoDasSaidas(em mes: MesAno) -> Int? {
        let anterior = resumo(de: mes.anterior).saidas
        guard anterior > 0 else { return nil }
        return Porcentagem.arredondar((resumo(de: mes).saidas - anterior) * 100, anterior)
    }

    /// "11% mais que Agosto". `nil` quando não há como comparar.
    public func textoDaComparacao(em mes: MesAno) -> String? {
        guard let v = variacaoDasSaidas(em: mes) else { return nil }
        let nome = mes.anterior.nome
        if v == 0 { return "Praticamente igual a \(nome)" }
        return "\(abs(v))% \(v > 0 ? "mais" : "menos") que \(nome)"
    }

    /// Entradas e saídas acumuladas, dia a dia. Contas fixas e faturas contam no vencimento.
    public func evolucao(de mes: MesAno) -> [PontoDaEvolucao] {
        var entraram = [Int: Int]()
        var sairam = [Int: Int]()
        for e in entradas(em: mes) { entraram[e.dia.dia, default: 0] += e.valor }
        for c in contasFixas(em: mes) { sairam[c.vencimento.dia, default: 0] += c.valor }
        for g in gastosVariaveis(em: mes) { sairam[g.dia.dia, default: 0] += g.valor }
        for i in investimentos(em: mes) { sairam[i.dia.dia, default: 0] += i.valor }
        for p in parcelas(em: mes) {
            let vencimento = cartoes.first { $0.id == p.compra.cartao }?.vencimento(em: mes) ?? mes.ultimoDia
            sairam[vencimento.dia, default: 0] += p.valor
        }
        var totalEntradas = 0
        var totalSaidas = 0
        return (1...mes.quantidadeDeDias).map { d in
            totalEntradas += entraram[d] ?? 0
            totalSaidas += sairam[d] ?? 0
            return PontoDaEvolucao(dia: mes.dia(d), entradas: totalEntradas, saidas: totalSaidas)
        }
    }

    // MARK: Categorias, limites

    /// Gastos variáveis do mês somados por categoria, do maior para o menor.
    public func variaveisPorCategoria(em mes: MesAno) -> [GastoPorCategoria] {
        agrupar(gastosVariaveis(em: mes).map { ($0.categoria, $0.valor) })
    }

    /// Tudo o que saiu em cada categoria: contas fixas, variáveis e parcelas do cartão.
    public func saidasPorCategoria(em mes: MesAno) -> [GastoPorCategoria] {
        agrupar(contasFixas(em: mes).map { ($0.categoria, $0.valor) }
            + gastosVariaveis(em: mes).map { ($0.categoria, $0.valor) }
            + parcelas(em: mes).map { ($0.compra.categoria, $0.valor) })
    }

    private func agrupar(_ itens: [(UUID, Int)]) -> [GastoPorCategoria] {
        var somas = [UUID: Int]()
        for (id, valor) in itens { somas[categoria(id).id, default: 0] += valor }
        return somas.map { GastoPorCategoria(categoria: categoria($0.key), total: $0.value) }
            .sorted { ($1.total, $0.categoria.ordem) < ($0.total, $1.categoria.ordem) }
    }

    public func usoDosLimites(em mes: MesAno) -> [UsoDoLimite] {
        let saidas = saidasPorCategoria(em: mes)
        return categorias.sorted { $0.ordem < $1.ordem }.compactMap { c in
            guard let limite = c.limite, limite > 0 else { return nil }
            return UsoDoLimite(categoria: c, usado: saidas.first { $0.id == c.id }?.total ?? 0, limite: limite)
        }
    }

    // MARK: Alterações com regra

    /// Apaga uma categoria e passa os itens dela para "Outros". "Outros" não pode ser apagada.
    public mutating func apagarCategoria(_ id: UUID) {
        guard id != Categoria.idOutros else { return }
        categorias.removeAll { $0.id == id }
        for i in gastos.indices where gastos[i].categoria == id { gastos[i].categoria = Categoria.idOutros }
        for i in contasFixas.indices where contasFixas[i].categoria == id { contasFixas[i].categoria = Categoria.idOutros }
    }
}

extension Sequence {
    func somar(_ campo: (Element) -> Int) -> Int { reduce(0) { $0 + campo($1) } }
}
