import Foundation

/// Funções para dinheiro. O valor é SEMPRE um `Int` em centavos: R$ 12,34 é 1234.
public enum Dinheiro {
    /// Maior valor aceito em um lançamento: R$ 999.999.999,99.
    public static let maximo = 99_999_999_999

    /// 123456 -> "R$ 1.234,56". Negativos usam o sinal de menos tipográfico: "−R$ 5,00".
    public static func formatar(_ centavos: Int) -> String {
        (centavos < 0 ? "−" : "") + "R$ " + semSimbolo(centavos.magnitude)
    }

    /// 123456 -> "1.234,56" (sem R$ e sem sinal).
    public static func semSimbolo(_ centavos: UInt) -> String {
        let reais = String(centavos / 100)
        var agrupado = ""
        for (i, c) in reais.enumerated() {
            if i > 0 && (reais.count - i) % 3 == 0 { agrupado.append(".") }
            agrupado.append(c)
        }
        return agrupado + "," + doisDigitos(Int(centavos % 100))
    }

    /// Número simples para planilhas: 123456 -> "1234,56".
    public static func paraPlanilha(_ centavos: Int) -> String {
        let m = centavos.magnitude
        return (centavos < 0 ? "-" : "") + "\(m / 100)," + doisDigitos(Int(m % 100))
    }

    /// Lê um número escrito com algarismos: "50", "50,9", "1.234,56", "R$ 50,90". Devolve centavos.
    public static func interpretar(_ texto: String) -> Int? {
        var t = texto.replacingOccurrences(of: "R$", with: "", options: .caseInsensitive)
        t = t.filter { !$0.isWhitespace }
        guard !t.isEmpty, t.allSatisfy({ ("0"..."9").contains($0) || $0 == "," || $0 == "." }) else { return nil }

        var inteiro = t
        var decimal = ""
        if let virgula = t.lastIndex(of: ",") {
            inteiro = String(t[..<virgula])
            decimal = String(t[t.index(after: virgula)...])
            guard !inteiro.contains(",") else { return nil }
        } else if let ponto = t.lastIndex(of: "."), t.distance(from: ponto, to: t.endIndex) <= 3 {
            // "50.90": ponto como decimal. "1.200" (três casas) é separador de milhar.
            inteiro = String(t[..<ponto])
            decimal = String(t[t.index(after: ponto)...])
        }
        guard decimal.count <= 2, !decimal.contains(".") else { return nil }

        let grupos = inteiro.split(separator: ".", omittingEmptySubsequences: false)
        if grupos.count > 1 {
            guard (1...3).contains(grupos[0].count), grupos.dropFirst().allSatisfy({ $0.count == 3 }) else { return nil }
        }
        let algarismos = grupos.joined()
        guard algarismos.count <= 12, let reais = Int(algarismos) else { return nil }
        let centavos = Int(decimal.padding(toLength: 2, withPad: "0", startingAt: 0)) ?? 0
        return reais * 100 + centavos
    }

    /// Divide um total em parcelas cuja soma é exatamente o total.
    /// Os centavos que sobram vão para as primeiras parcelas.
    public static func dividir(_ total: Int, em quantidade: Int) -> [Int] {
        guard quantidade > 0 else { return [] }
        let base = total / quantidade
        let sobra = total % quantidade
        return (0..<quantidade).map { base + ($0 < sobra ? 1 : 0) }
    }
}

public enum Porcentagem {
    /// Percentual com uma casa: parte 1, total 8 -> "12,5%". Devolve `nil` se o total for zero.
    public static func texto(parte: Int, total: Int) -> String? {
        guard total > 0 else { return nil }
        let decimos = arredondar(parte * 1000, total)
        return decimos % 10 == 0 ? "\(decimos / 10)%" : "\(decimos / 10),\(abs(decimos % 10))%"
    }

    /// Divisão de inteiros arredondada para o mais próximo.
    static func arredondar(_ numerador: Int, _ divisor: Int) -> Int {
        let sinal = numerador < 0 ? -1 : 1
        return sinal * ((abs(numerador) * 2 + divisor) / (divisor * 2))
    }
}
