import Foundation

public enum FormaPagamento: String, Codable, CaseIterable, Sendable {
    case pix, debito, credito, dinheiro

    public var nome: String {
        switch self {
        case .pix: return "Pix"
        case .debito: return "Débito"
        case .credito: return "Crédito"
        case .dinheiro: return "Dinheiro"
        }
    }
}

public struct Categoria: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var nome: String
    /// Nome de um ícone do SF Symbols.
    public var icone: String
    /// Nome de uma cor da paleta do app.
    public var cor: String
    public var ordem: Int
    /// Limite mensal em centavos. `nil` quer dizer "sem limite".
    public var limite: Int?

    public init(id: UUID = UUID(), nome: String, icone: String, cor: String, ordem: Int, limite: Int? = nil) {
        self.id = id
        self.nome = nome
        self.icone = icone
        self.cor = cor
        self.ordem = ordem
        self.limite = limite
    }

    private static func fixo(_ n: Int) -> UUID {
        UUID(uuidString: "00000000-0000-4000-8000-00000000000\(n)")!
    }

    /// "Outros" sempre existe: recebe os itens de categorias apagadas.
    public static let idOutros = fixo(7)

    public static let iniciais: [Categoria] = [
        Categoria(id: fixo(1), nome: "Alimentação", icone: "fork.knife", cor: "laranja", ordem: 0),
        Categoria(id: fixo(2), nome: "Transporte", icone: "car.fill", cor: "azul", ordem: 1),
        Categoria(id: fixo(3), nome: "Moradia", icone: "house.fill", cor: "roxo", ordem: 2),
        Categoria(id: fixo(4), nome: "Saúde", icone: "cross.case.fill", cor: "rosa", ordem: 3),
        Categoria(id: fixo(5), nome: "Lazer", icone: "gamecontroller.fill", cor: "turquesa", ordem: 4),
        Categoria(id: fixo(6), nome: "Educação", icone: "book.fill", cor: "indigo", ordem: 5),
        Categoria(id: idOutros, nome: "Outros", icone: "square.grid.2x2.fill", cor: "cinza", ordem: 6),
    ]
}

public struct Entrada: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var nome: String
    public var valor: Int
    public var dia: Dia
    public var recebido: Bool
    /// Igual em todas as cópias feitas por "Replicar mês". É o que evita duplicar.
    public var serie: UUID
    /// Dia escolhido originalmente. Uma entrada do dia 31 volta ao 31 depois de passar por fevereiro.
    public var diaPreferido: Int

    public init(id: UUID = UUID(), nome: String, valor: Int, dia: Dia, recebido: Bool = false,
                serie: UUID = UUID(), diaPreferido: Int? = nil) {
        self.id = id
        self.nome = nome
        self.valor = valor
        self.dia = dia
        self.recebido = recebido
        self.serie = serie
        self.diaPreferido = diaPreferido ?? dia.dia
    }
}

public struct ContaFixa: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var nome: String
    public var valor: Int
    public var mes: MesAno
    /// De 1 a 31. Use `vencimento` para a data real do mês.
    public var diaVencimento: Int
    public var categoria: UUID
    public var pago: Bool
    public var serie: UUID

    public init(id: UUID = UUID(), nome: String, valor: Int, mes: MesAno, diaVencimento: Int,
                categoria: UUID = Categoria.idOutros, pago: Bool = false, serie: UUID = UUID()) {
        self.id = id
        self.nome = nome
        self.valor = valor
        self.mes = mes
        self.diaVencimento = diaVencimento
        self.categoria = categoria
        self.pago = pago
        self.serie = serie
    }

    public var vencimento: Dia { mes.dia(diaVencimento) }
}

public struct Gasto: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var nome: String
    /// Valor total da compra, mesmo quando parcelada.
    public var valor: Int
    public var categoria: UUID
    public var dia: Dia
    public var forma: FormaPagamento
    /// Preenchidos só em compras no cartão.
    public var cartao: UUID?
    public var parcelas: Int
    /// Mês de vencimento da fatura da primeira parcela. Fica gravado para que mudar o
    /// fechamento do cartão não altere faturas antigas.
    public var primeiraFatura: MesAno?

    public init(id: UUID = UUID(), nome: String, valor: Int, categoria: UUID = Categoria.idOutros, dia: Dia,
                forma: FormaPagamento = .pix, cartao: UUID? = nil, parcelas: Int = 1, primeiraFatura: MesAno? = nil) {
        self.id = id
        self.nome = nome
        self.valor = valor
        self.categoria = categoria
        self.dia = dia
        self.forma = forma
        self.cartao = cartao
        self.parcelas = parcelas
        self.primeiraFatura = primeiraFatura
    }

    /// Compras no cartão entram no mês pela fatura, não como gasto variável.
    public var vaiParaFatura: Bool { forma == .credito && cartao != nil && primeiraFatura != nil }

    /// Ajusta os campos de cartão. Sem cartão, a compra vira um gasto comum à vista.
    public func normalizado(cartoes: [Cartao]) -> Gasto {
        var g = self
        if forma == .credito, let c = cartoes.first(where: { $0.id == cartao }) {
            g.parcelas = min(max(parcelas, 1), Cartao.maximoDeParcelas)
            g.primeiraFatura = c.fatura(daCompraEm: dia)
        } else {
            g.cartao = nil
            g.parcelas = 1
            g.primeiraFatura = nil
        }
        return g
    }
}

public struct Cartao: Identifiable, Hashable, Codable, Sendable {
    public static let maximoDeParcelas = 48

    public var id: UUID
    public var apelido: String
    public var diaFechamento: Int
    public var diaVencimento: Int
    public var cor: String

    public init(id: UUID = UUID(), apelido: String, diaFechamento: Int, diaVencimento: Int, cor: String = "roxo") {
        self.id = id
        self.apelido = apelido
        self.diaFechamento = diaFechamento
        self.diaVencimento = diaVencimento
        self.cor = cor
    }

    /// Mês em que vence a fatura que recebe uma compra feita neste dia.
    /// Compra no próprio dia do fechamento já vai para a fatura seguinte.
    public func fatura(daCompraEm dia: Dia) -> MesAno {
        let fechamento = dia.mesAno.dia(diaFechamento)
        let mesDoFechamento = dia < fechamento ? dia.mesAno : dia.mesAno.proximo
        return diaVencimento > diaFechamento ? mesDoFechamento : mesDoFechamento.proximo
    }

    public func vencimento(em mes: MesAno) -> Dia { mes.dia(diaVencimento) }
}

/// Marca que a fatura de um cartão, em um mês, já foi paga.
public struct FaturaPaga: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var cartao: UUID
    public var mes: MesAno

    public init(id: UUID = UUID(), cartao: UUID, mes: MesAno) {
        self.id = id
        self.cartao = cartao
        self.mes = mes
    }
}

public struct Meta: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var nome: String
    public var alvo: Int
    public var guardado: Int
    public var prazo: Dia

    public init(id: UUID = UUID(), nome: String, alvo: Int, guardado: Int = 0, prazo: Dia) {
        self.id = id
        self.nome = nome
        self.alvo = alvo
        self.guardado = guardado
        self.prazo = prazo
    }

    public var falta: Int { max(alvo - guardado, 0) }

    /// Quanto guardar em cada mês, contando o atual, para chegar ao alvo no prazo.
    /// Arredonda para cima, para nunca faltar um centavo no fim.
    public func porMes(hoje: Dia) -> Int {
        let meses = max(hoje.mesAno.distancia(ate: prazo.mesAno) + 1, 1)
        return (falta + meses - 1) / meses
    }
}

public struct Investimento: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var nome: String
    public var valor: Int
    public var dia: Dia

    public init(id: UUID = UUID(), nome: String, valor: Int, dia: Dia) {
        self.id = id
        self.nome = nome
        self.valor = valor
        self.dia = dia
    }
}

public struct Lembrete: Hashable, Codable, Sendable {
    public var dia: Dia
    public var hora: Int
    public var minuto: Int

    public init(dia: Dia, hora: Int, minuto: Int) {
        self.dia = dia
        self.hora = hora
        self.minuto = minuto
    }
}

public struct Tarefa: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var titulo: String
    public var dia: Dia?
    public var concluida: Bool
    public var lembrete: Lembrete?

    public init(id: UUID = UUID(), titulo: String, dia: Dia? = nil, concluida: Bool = false, lembrete: Lembrete? = nil) {
        self.id = id
        self.titulo = titulo
        self.dia = dia
        self.concluida = concluida
        self.lembrete = lembrete
    }
}

/// Todos os dados do app em um só lugar. As contas e o backup partem daqui.
public struct DadosFinanceiros: Hashable, Codable, Sendable {
    public var categorias: [Categoria]
    public var entradas: [Entrada]
    public var contasFixas: [ContaFixa]
    public var gastos: [Gasto]
    public var cartoes: [Cartao]
    public var faturasPagas: [FaturaPaga]
    public var metas: [Meta]
    public var investimentos: [Investimento]
    public var tarefas: [Tarefa]

    public init(categorias: [Categoria] = Categoria.iniciais, entradas: [Entrada] = [], contasFixas: [ContaFixa] = [],
                gastos: [Gasto] = [], cartoes: [Cartao] = [], faturasPagas: [FaturaPaga] = [], metas: [Meta] = [],
                investimentos: [Investimento] = [], tarefas: [Tarefa] = []) {
        self.categorias = categorias
        self.entradas = entradas
        self.contasFixas = contasFixas
        self.gastos = gastos
        self.cartoes = cartoes
        self.faturasPagas = faturasPagas
        self.metas = metas
        self.investimentos = investimentos
        self.tarefas = tarefas
    }

    /// Sem nenhum lançamento, cartão, meta ou tarefa. As categorias não contam, porque o app já vem com elas.
    public var semConteudo: Bool { self == DadosFinanceiros(categorias: categorias) }

    /// Categoria pelo id. Se ela não existir mais, devolve "Outros".
    public func categoria(_ id: UUID) -> Categoria {
        categorias.first { $0.id == id }
            ?? categorias.first { $0.id == Categoria.idOutros }
            ?? Categoria.iniciais[6]
    }
}
