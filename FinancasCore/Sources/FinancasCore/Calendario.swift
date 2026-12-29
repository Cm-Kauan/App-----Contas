import Foundation

/// Um mês de um ano (ex.: setembro de 2026). Não guarda dia nem fuso horário.
public struct MesAno: Hashable, Comparable, Sendable, Codable {
    public let ano: Int
    public let mes: Int

    /// Aceita meses fora de 1...12 e ajusta o ano: `MesAno(ano: 2026, mes: 13)` vira janeiro de 2027.
    public init(ano: Int, mes: Int) {
        let total = ano * 12 + (mes - 1)
        self.ano = Int((Double(total) / 12).rounded(.down))
        self.mes = total - self.ano * 12 + 1
    }

    /// Número único usado para gravar no banco (ex.: 202609).
    public var codigo: Int { ano * 100 + mes }

    public init(codigo: Int) {
        self.init(ano: codigo / 100, mes: codigo % 100)
    }

    public static func < (a: MesAno, b: MesAno) -> Bool { a.codigo < b.codigo }

    public func somando(_ meses: Int) -> MesAno { MesAno(ano: ano, mes: mes + meses) }
    public var proximo: MesAno { somando(1) }
    public var anterior: MesAno { somando(-1) }

    /// Quantos meses faltam deste até o outro (negativo se o outro já passou).
    public func distancia(ate outro: MesAno) -> Int {
        (outro.ano * 12 + outro.mes) - (ano * 12 + mes)
    }

    public var quantidadeDeDias: Int {
        switch mes {
        case 2: return (ano % 4 == 0 && ano % 100 != 0) || ano % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    /// O dia pedido neste mês. Dia 31 em um mês mais curto vira o último dia dele.
    public func dia(_ numero: Int) -> Dia {
        Dia(ano: ano, mes: mes, dia: min(max(numero, 1), quantidadeDeDias))
    }

    public var primeiroDia: Dia { dia(1) }
    public var ultimoDia: Dia { dia(31) }

    public static let nomes = [
        "Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho",
        "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro",
    ]

    public var nome: String { Self.nomes[mes - 1] }
    public var nomeComAno: String { "\(nome) de \(ano)" }

    public init(from decoder: Decoder) throws {
        let texto = try decoder.singleValueContainer().decode(String.self)
        let partes = texto.split(separator: "-").compactMap { Int($0) }
        guard partes.count == 2, (1900...2200).contains(partes[0]), (1...12).contains(partes[1]) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Mês inválido: \(texto)"))
        }
        self.init(ano: partes[0], mes: partes[1])
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode("\(ano)-\(doisDigitos(mes))")
    }
}

/// Um dia do calendário, sem hora nem fuso. Assim um gasto do dia 1º nunca "pula" de mês em uma viagem.
public struct Dia: Hashable, Comparable, Sendable, Codable {
    public let ano: Int
    public let mes: Int
    public let dia: Int

    init(ano: Int, mes: Int, dia: Int) {
        self.ano = ano
        self.mes = mes
        self.dia = dia
    }

    /// Só cria o dia se ele existir de verdade (30 de fevereiro devolve `nil`).
    public init?(validando ano: Int, _ mes: Int, _ dia: Int) {
        guard (1900...2200).contains(ano), (1...12).contains(mes),
              (1...MesAno(ano: ano, mes: mes).quantidadeDeDias).contains(dia) else { return nil }
        self.init(ano: ano, mes: mes, dia: dia)
    }

    public init(_ data: Date, calendario: Calendar = .gregorianoLocal) {
        let c = calendario.dateComponents([.year, .month, .day], from: data)
        self.init(ano: c.year ?? 2000, mes: c.month ?? 1, dia: c.day ?? 1)
    }

    /// Número único usado para gravar no banco (ex.: 20260915).
    public var codigo: Int { ano * 10_000 + mes * 100 + dia }

    public init(codigo: Int) {
        self = MesAno(ano: codigo / 10_000, mes: (codigo / 100) % 100).dia(codigo % 100)
    }

    public static func < (a: Dia, b: Dia) -> Bool { a.codigo < b.codigo }

    public var mesAno: MesAno { MesAno(ano: ano, mes: mes) }

    /// Data do sistema correspondente. O padrão é meio-dia, longe das mudanças de horário de verão.
    public func data(hora: Int = 12, minuto: Int = 0, calendario: Calendar = .gregorianoLocal) -> Date {
        let c = DateComponents(year: ano, month: mes, day: dia, hour: hora, minute: minuto)
        return calendario.date(from: c) ?? Date(timeIntervalSince1970: 0)
    }

    public func somando(dias: Int) -> Dia {
        var mesAtual = mesAno
        var numero = dia + dias
        while numero < 1 {
            mesAtual = mesAtual.anterior
            numero += mesAtual.quantidadeDeDias
        }
        while numero > mesAtual.quantidadeDeDias {
            numero -= mesAtual.quantidadeDeDias
            mesAtual = mesAtual.proximo
        }
        return mesAtual.dia(numero)
    }

    /// Formato brasileiro: 15/09/2026.
    public var texto: String { "\(doisDigitos(dia))/\(doisDigitos(mes))/\(ano)" }
    public var textoCurto: String { "\(doisDigitos(dia))/\(doisDigitos(mes))" }

    public init(from decoder: Decoder) throws {
        let texto = try decoder.singleValueContainer().decode(String.self)
        let p = texto.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let valido = Dia(validando: p[0], p[1], p[2]) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Data inválida: \(texto)"))
        }
        self = valido
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode("\(ano)-\(doisDigitos(mes))-\(doisDigitos(dia))")
    }
}

func doisDigitos(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

extension Calendar {
    public static var gregorianoLocal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }
}
