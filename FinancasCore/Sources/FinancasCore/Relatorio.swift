import Foundation

/// Períodos do calendário: o 1º trimestre é sempre de janeiro a março.
public enum Periodo: Int, CaseIterable, Identifiable, Sendable {
    case mes = 1, trimestre = 3, semestre = 6, ano = 12

    public var id: Int { rawValue }

    public var nome: String {
        switch self {
        case .mes: return "Mês"
        case .trimestre: return "Trimestre"
        case .semestre: return "Semestre"
        case .ano: return "Ano"
        }
    }

    /// Todos os meses do período que contém `mes`.
    public func meses(com mes: MesAno) -> [MesAno] {
        let inicio = MesAno(ano: mes.ano, mes: (mes.mes - 1) / rawValue * rawValue + 1)
        return (0..<rawValue).map { inicio.somando($0) }
    }

    /// "Setembro de 2026", "3º trimestre de 2026", "2º semestre de 2026" ou "2026".
    public func titulo(com mes: MesAno) -> String {
        switch self {
        case .mes: return mes.nomeComAno
        case .trimestre, .semestre: return "\((mes.mes - 1) / rawValue + 1)º \(nome.lowercased()) de \(mes.ano)"
        case .ano: return String(mes.ano)
        }
    }
}

public struct Relatorio: Hashable, Sendable {
    /// Um resumo por mês, na ordem. São os mesmos números da tela Resumo.
    public let meses: [ResumoMes]
    /// Contas fixas, gastos e parcelas do cartão. Investimentos não têm categoria e ficam em `investimentos`.
    public let categorias: [GastoPorCategoria]

    public var entradas: Int { meses.somar(\.entradas) }
    public var saidas: Int { meses.somar(\.saidas) }
    public var investimentos: Int { meses.somar(\.investimentos) }
    public var resultado: Int { entradas - saidas }
    public var vazio: Bool { meses.allSatisfy(\.vazio) }
}

/// Um lançamento que faz parte do total de uma categoria.
public struct ItemDaCategoria: Identifiable, Hashable, Sendable {
    public let id: String
    public let nome: String
    public let dia: Dia
    public let detalhe: String
    public let valor: Int
}

public struct FaturasDoMes: Identifiable, Hashable, Sendable {
    public let mes: MesAno
    public let total: Int
    public var id: Int { mes.codigo }
}

extension DadosFinanceiros {
    public func relatorio(de meses: [MesAno]) -> Relatorio {
        var somas = [UUID: GastoPorCategoria]()
        for g in meses.flatMap({ saidasPorCategoria(em: $0) }) {
            somas[g.id] = GastoPorCategoria(categoria: g.categoria, total: g.total + (somas[g.id]?.total ?? 0))
        }
        return Relatorio(meses: meses.map { resumo(de: $0) },
                         categorias: somas.values.sorted { ($1.total, $0.categoria.ordem) < ($0.total, $1.categoria.ordem) })
    }

    /// Exatamente os lançamentos que formam o total da categoria no relatório, do mais novo ao mais antigo.
    public func itens(da categoriaPedida: UUID, em meses: [MesAno]) -> [ItemDaCategoria] {
        // `categoria(_:)` leva para "Outros" os itens de uma categoria que não existe mais, como nos totais.
        func pertence(_ id: UUID) -> Bool { categoria(id).id == categoriaPedida }
        var itens = [ItemDaCategoria]()
        for mes in meses {
            itens += contasFixas(em: mes).filter { pertence($0.categoria) }.map {
                ItemDaCategoria(id: "\($0.id)", nome: $0.nome, dia: $0.vencimento, detalhe: "Conta fixa", valor: $0.valor)
            }
            itens += gastosVariaveis(em: mes).filter { pertence($0.categoria) }.map {
                ItemDaCategoria(id: "\($0.id)", nome: $0.nome, dia: $0.dia, detalhe: $0.forma.nome, valor: $0.valor)
            }
            itens += parcelas(em: mes).filter { pertence($0.compra.categoria) }.map { p in
                let cartao = cartoes.first { $0.id == p.compra.cartao }
                return ItemDaCategoria(id: p.id, nome: p.compra.nome, dia: cartao?.vencimento(em: mes) ?? mes.ultimoDia,
                                       detalhe: "\(cartao?.apelido ?? "Cartão") · \(p.texto)", valor: p.valor)
            }
        }
        return itens.sorted { ($1.dia, $0.nome) < ($0.dia, $1.nome) }
    }

    /// Quanto as próximas faturas já têm de parcelas compradas. Traz só os meses com valor.
    public func faturasComprometidas(depoisDe mes: MesAno) -> [FaturasDoMes] {
        (1...Cartao.maximoDeParcelas).map { n in
            FaturasDoMes(mes: mes.somando(n), total: parcelas(em: mes.somando(n)).somar(\.valor))
        }
        .filter { $0.total > 0 }
    }
}
