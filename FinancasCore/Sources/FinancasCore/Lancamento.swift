import Foundation

public enum TipoLancamento: String, Codable, CaseIterable, Sendable {
    case gasto, entrada, investimento

    public var nome: String {
        switch self {
        case .gasto: return "Gasto"
        case .entrada: return "Entrada"
        case .investimento: return "Investimento"
        }
    }
}

/// Um lançamento entendido a partir da fala. É o formato comum da IA e do interpretador por regras.
public struct LancamentoInterpretado: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var tipo: TipoLancamento
    public var nome: String
    public var valor: Int
    /// Só usada em gastos.
    public var categoria: UUID
    public var forma: FormaPagamento
    public var parcelas: Int
    /// 0 = hoje, 1 = ontem, 2 = anteontem.
    public var diasAtras: Int

    public init(id: UUID = UUID(), tipo: TipoLancamento, nome: String, valor: Int,
                categoria: UUID = Categoria.idOutros, forma: FormaPagamento = .pix,
                parcelas: Int = 1, diasAtras: Int = 0) {
        self.id = id
        self.tipo = tipo
        self.nome = nome
        self.valor = valor
        self.categoria = categoria
        self.forma = forma
        self.parcelas = parcelas
        self.diasAtras = diasAtras
    }
}

extension Array where Element == LancamentoInterpretado {
    /// Entradas menos gastos e investimentos.
    public var saldoDoLote: Int { reduce(0) { $0 + ($1.tipo == .entrada ? $1.valor : -$1.valor) } }
}

extension DadosFinanceiros {
    /// Transforma os lançamentos revisados em registros. Só é chamada pelo botão "Lançar itens".
    /// Compras no crédito vão para `cartao`; sem cartão, viram gastos comuns.
    public mutating func lancar(_ itens: [LancamentoInterpretado], hoje: Dia, cartao: UUID?) {
        for i in itens where i.valor > 0 {
            let dia = hoje.somando(dias: -max(i.diasAtras, 0))
            switch i.tipo {
            case .entrada:
                entradas.append(Entrada(nome: i.nome, valor: i.valor, dia: dia, recebido: true))
            case .investimento:
                investimentos.append(Investimento(nome: i.nome, valor: i.valor, dia: dia))
            case .gasto:
                let g = Gasto(nome: i.nome, valor: i.valor, categoria: i.categoria, dia: dia, forma: i.forma,
                              cartao: i.forma == .credito ? cartao : nil, parcelas: i.parcelas)
                gastos.append(g.normalizado(cartoes: cartoes))
            }
        }
    }
}
