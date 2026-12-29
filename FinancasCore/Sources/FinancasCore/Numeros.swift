import Foundation

/// Um pedaço do texto: palavra, número ou pontuação.
struct Pedaco: Equatable {
    let original: String
    /// Minúsculo e sem acentos, para comparar.
    let chave: String

    init(_ original: String) {
        self.original = original
        self.chave = Texto.simplificar(original)
    }

    var pontuacao: Bool { [",", ".", ";", "!", "?", ":"].contains(chave) }
    var numerico: Bool { chave.first.map { ("0"..."9").contains($0) } ?? false }
}

enum Texto {
    static func simplificar(_ t: String) -> String {
        t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_BR")).lowercased()
    }

    /// Separa em pedaços. Mantém "50,90" inteiro, mas separa a vírgula de "cabelo, 35" e o "x" de "10x".
    static func separar(_ texto: String) -> [Pedaco] {
        let c = Array(texto)
        var saida = [Pedaco]()
        var i = 0
        func algarismo(_ k: Int) -> Bool { k >= 0 && k < c.count && ("0"..."9").contains(c[k]) }
        while i < c.count {
            if algarismo(i) {
                var f = i
                while algarismo(f) || (f < c.count && (c[f] == "," || c[f] == ".") && algarismo(f + 1)) { f += 1 }
                saida.append(Pedaco(String(c[i..<f])))
                i = f
            } else if (c[i] == "R" || c[i] == "r"), i + 1 < c.count, c[i + 1] == "$" {
                saida.append(Pedaco("R$"))
                i += 2
            } else if c[i].isLetter {
                var f = i
                while f < c.count, c[f].isLetter || ((c[f] == "-" || c[f] == "'") && f + 1 < c.count && c[f + 1].isLetter) { f += 1 }
                saida.append(Pedaco(String(c[i..<f])))
                i = f
            } else {
                if ",.;!?:%".contains(c[i]) { saida.append(Pedaco(String(c[i]))) }
                i += 1
            }
        }
        return saida
    }
}

/// Um valor em dinheiro achado no texto.
struct ValorNoTexto {
    var inicio: Int
    /// Posição logo depois do último pedaço do valor.
    var fim: Int
    var centavos: Int
    /// Tinha "R$", "reais", "centavos"... Sem isso, o número é só um palpite.
    var comMoeda: Bool
    var parcelas: Int = 1
}

/// Acha números e valores escritos com algarismos ou por extenso.
enum LeitorDeValores {
    static let unidades: [String: Int] = [
        "um": 1, "uma": 1, "dois": 2, "duas": 2, "tres": 3, "quatro": 4, "cinco": 5, "seis": 6, "sete": 7,
        "oito": 8, "nove": 9,
    ]
    static let dezAte19: [String: Int] = [
        "dez": 10, "onze": 11, "doze": 12, "treze": 13, "quatorze": 14, "catorze": 14, "quinze": 15,
        "dezesseis": 16, "dezessete": 17, "dezoito": 18, "dezenove": 19,
    ]
    static let dezenas: [String: Int] = [
        "vinte": 20, "trinta": 30, "quarenta": 40, "cinquenta": 50, "sessenta": 60, "setenta": 70,
        "oitenta": 80, "noventa": 90,
    ]
    static let centenas: [String: Int] = [
        "cem": 100, "cento": 100, "duzentos": 200, "duzentas": 200, "trezentos": 300, "trezentas": 300,
        "quatrocentos": 400, "quatrocentas": 400, "quinhentos": 500, "quinhentas": 500, "seiscentos": 600,
        "seiscentas": 600, "setecentos": 700, "setecentas": 700, "oitocentos": 800, "oitocentas": 800,
        "novecentos": 900, "novecentas": 900,
    ]
    static let moedas: Set<String> = ["reais", "real", "conto", "contos", "pila", "pilas", "mangos"]
    /// Depois de um número sem moeda, indicam que ele não é dinheiro.
    static let outrasUnidades: Set<String> = [
        "vez", "vezes", "x", "parcela", "parcelas", "dia", "dias", "hora", "horas", "minuto", "minutos", "mes",
        "meses", "ano", "anos", "semana", "semanas", "litro", "litros", "l", "quilo", "quilos", "kg", "km", "g",
        "gramas", "pessoas", "%", "por", "unidades", "itens", "h",
    ]
    static let mesesDoAno = Set(MesAno.nomes.map(Texto.simplificar))

    /// Número por extenso menor que mil: "cento e vinte e cinco".
    private static func extensoAte999(_ p: [Pedaco], _ i: Int) -> (valor: Int, fim: Int)? {
        guard i < p.count else { return nil }
        func depoisDoE(_ k: Int) -> Int { k < p.count && p[k].chave == "e" ? k + 1 : k }
        func palavra(_ k: Int, _ tabela: [String: Int]) -> Int? { k < p.count ? tabela[p[k].chave] : nil }

        var valor = 0
        var fim = i
        var achou = false
        if let c = palavra(i, centenas) {
            valor = c
            fim = i + 1
            achou = true
            if p[i].chave == "cem" { return (valor, fim) }
        }
        let k = achou ? depoisDoE(fim) : i
        // Depois de uma centena, o "e" é obrigatório: "duzentos cinquenta" quase sempre são dois valores.
        if achou && k == fim { return (valor, fim) }
        if let d = palavra(k, dezAte19) { return (valor + d, k + 1) }
        if let d = palavra(k, dezenas) {
            valor += d
            fim = k + 1
            achou = true
            let u = depoisDoE(fim)
            if u > fim, let un = palavra(u, unidades) { return (valor + un, u + 1) }
            return (valor, fim)
        }
        if let u = palavra(k, unidades) { return (valor + u, k + 1) }
        return achou ? (valor, fim) : nil
    }

    /// Lê um número a partir da posição. O valor volta em centavos: "mil e duzentos" -> 120000.
    static func numero(_ p: [Pedaco], _ i: Int) -> (centavos: Int, fim: Int)? {
        guard i < p.count else { return nil }
        var base: Int
        var fim: Int
        if p[i].numerico {
            guard let v = Dinheiro.interpretar(p[i].original) else { return nil }
            base = v
            fim = i + 1
        } else if p[i].chave == "mil" {
            base = 100
            fim = i
        } else if let e = extensoAte999(p, i) {
            base = e.valor * 100
            fim = e.fim
        } else {
            return nil
        }
        guard base <= Dinheiro.maximo else { return nil }

        if fim < p.count, p[fim].chave == "mil" {
            base *= 1000
            fim += 1
            // "dois mil e quinhentos", "2 mil e 500", "mil duzentos e trinta"
            let k = fim < p.count && p[fim].chave == "e" ? fim + 1 : fim
            if k < p.count {
                if p[k].numerico {
                    if k > fim, let v = Dinheiro.interpretar(p[k].original), v < 100_000,
                       !(k + 1 < p.count && p[k + 1].chave == "mil") {
                        base += v
                        fim = k + 1
                    }
                } else if let resto = extensoAte999(p, k), !(resto.fim < p.count && p[resto.fim].chave == "mil") {
                    base += resto.valor * 100
                    fim = resto.fim
                }
            }
        }
        return base <= Dinheiro.maximo ? (base, fim) : nil
    }

    static func achar(_ p: [Pedaco]) -> [ValorNoTexto] {
        var achados = [ValorNoTexto]()
        var i = 0
        while i < p.count {
            let comSimbolo = p[i].chave == "r$"
            let inicio = i
            guard let n = numero(p, comSimbolo ? i + 1 : i) else {
                i += 1
                continue
            }
            var valor = ValorNoTexto(inicio: inicio, fim: n.fim, centavos: n.centavos, comMoeda: comSimbolo)
            let seguinte = n.fim < p.count ? p[n.fim].chave : ""

            if seguinte == "centavos" || seguinte == "centavo" {
                valor.centavos = n.centavos / 100
                valor.fim += 1
                valor.comMoeda = true
            } else {
                if moedas.contains(seguinte) {
                    valor.fim += 1
                    valor.comMoeda = true
                }
                // "vinte reais e cinquenta centavos"
                if valor.comMoeda {
                    let k = valor.fim < p.count && p[valor.fim].chave == "e" ? valor.fim + 1 : valor.fim
                    if let c = numero(p, k), c.centavos < 10_000, c.fim < p.count, p[c.fim].chave.hasPrefix("centavo") {
                        valor.centavos += c.centavos / 100
                        valor.fim = c.fim + 1
                    }
                }
            }

            // "10x de 200 reais", "três vezes de cinquenta": o valor dito é o da parcela.
            if !valor.comMoeda, let vezes = parcelamento(p, i), vezes.fim < p.count, p[vezes.fim].chave == "de" {
                let k = p.indices.contains(vezes.fim + 1) && p[vezes.fim + 1].chave == "r$" ? vezes.fim + 2 : vezes.fim + 1
                if let parcela = numero(p, k), parcela.centavos * vezes.quantidade <= Dinheiro.maximo {
                    let temMoeda = parcela.fim < p.count && moedas.contains(p[parcela.fim].chave)
                    achados.append(ValorNoTexto(inicio: inicio, fim: parcela.fim + (temMoeda ? 1 : 0),
                                                centavos: parcela.centavos * vezes.quantidade, comMoeda: true,
                                                parcelas: vezes.quantidade))
                    i = achados.last!.fim
                    continue
                }
            }

            if valor.centavos > 0, valor.comMoeda || pareceDinheiro(p, valor, seguinte: seguinte) {
                achados.append(valor)
            }
            i = max(valor.fim, i + 1)
        }
        return achados
    }

    /// "3x", "3 vezes", "três parcelas".
    static func parcelamento(_ p: [Pedaco], _ i: Int) -> (quantidade: Int, fim: Int)? {
        guard let n = numero(p, i), n.centavos % 100 == 0, n.fim < p.count,
              ["x", "vezes", "vez", "parcelas", "parcela"].contains(p[n.fim].chave) else { return nil }
        let q = n.centavos / 100
        return (1...Cartao.maximoDeParcelas).contains(q) ? (q, n.fim + 1) : nil
    }

    private static func pareceDinheiro(_ p: [Pedaco], _ v: ValorNoTexto, seguinte: String) -> Bool {
        if outrasUnidades.contains(seguinte) { return false }
        if v.inicio > 0, ["dia", "as", "numero"].contains(p[v.inicio - 1].chave) { return false }
        if seguinte == "de", v.fim + 1 < p.count, mesesDoAno.contains(p[v.fim + 1].chave) { return false }
        // "duas pizzas", "um lanche": números pequenos por extenso são quantidade, não preço.
        if !p[v.inicio].numerico && v.centavos < 1000 { return false }
        return true
    }
}
