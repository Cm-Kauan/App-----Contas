import Foundation

/// Entende uma frase falada usando só regras, sem IA. Funciona em qualquer iPhone e sem internet.
///
/// Passos: 1) acha os valores; 2) corta a frase em trechos, um por valor;
/// 3) em cada trecho descobre tipo, nome, categoria e forma de pagamento.
public struct Interpretador: Sendable {
    private let categorias: [Categoria]

    public init(categorias: [Categoria] = Categoria.iniciais) {
        self.categorias = categorias
    }

    // MARK: Vocabulário (sempre sem acento)

    private static let verbosDeEntrada: Set<String> = [
        "recebi", "receber", "recebemos", "ganhei", "ganhar", "vendi", "entrou", "entraram", "caiu", "pagaram",
        "depositaram", "faturei",
    ]
    private static let verbosDeInvestimento: Set<String> = ["investi", "investir", "apliquei", "aplicar", "aportei", "aportar", "guardei"]
    private static let verbosDeGasto: Set<String> = [
        "gastei", "gastar", "gastamos", "paguei", "pagar", "pagamos", "comprei", "comprar", "compramos", "custou",
        "custaram", "deu", "foi", "foram", "torrei",
    ]
    /// Verbos que já dizem o nome do gasto.
    private static let verbosComNome: [String: String] = [
        "almocei": "Almoço", "almocamos": "Almoço", "jantei": "Jantar", "jantamos": "Jantar", "lanchei": "Lanche",
        "abasteci": "Combustível",
    ]
    private static let palavrasDeEntrada: Set<String> = [
        "salario", "freelance", "freela", "freelancer", "reembolso", "bonus", "comissao", "adiantamento", "mesada",
        "restituicao", "cashback",
    ]
    private static let palavrasDeInvestimento: Set<String> = [
        "investimento", "investimentos", "aporte", "tesouro", "cdb", "lci", "lca", "poupanca", "acoes", "fii",
        "bitcoin", "previdencia",
    ]
    private static let enchimento: Set<String> = [
        "hoje", "ontem", "anteontem", "eu", "tambem", "depois", "ai", "entao", "e", "mais", "so", "ja", "bom", "olha", "ne", "tipo",
        "agora", "cedo", "la", "me", "que", "fui", "ainda", "nisso", "tive", "total", "uns", "umas", "cada",
    ]
    private static let ligacoes: Set<String> = [
        "o", "a", "os", "as", "um", "uma", "no", "na", "nos", "nas", "num", "numa", "de", "do", "da", "dos", "das",
        "com", "em", "pro", "pra", "para", "pros", "pras", "por", "pelo", "pela", "ao", "meu", "minha", "meus", "minhas",
    ]
    private static let preposicoes: Set<String> = [
        "no", "na", "nos", "nas", "num", "numa", "de", "do", "da", "dos", "das", "com", "em", "pro", "pra", "para", "pela", "pelo",
    ]
    private static let vocabularioDeCategorias: [(String, Set<String>)] = [
        ("alimentacao", ["mercado", "supermercado", "feira", "padaria", "restaurante", "lanche", "almoco", "jantar",
                         "cafe", "ifood", "pizza", "pizzas", "hamburguer", "acougue", "comida", "pao", "leite", "sorvete", "acai",
                         "hortifruti", "lanchonete", "marmita", "bolo", "churrasco"]),
        ("transporte", ["uber", "99", "taxi", "onibus", "metro", "gasolina", "combustivel", "etanol", "estacionamento",
                        "pedagio", "passagem", "posto", "oficina", "trem", "ipva"]),
        ("moradia", ["aluguel", "condominio", "luz", "energia", "agua", "internet", "gas", "iptu", "faxina", "moveis", "reforma"]),
        ("saude", ["farmacia", "remedio", "remedios", "medico", "consulta", "dentista", "exame", "exames", "academia",
                   "hospital", "psicologo", "terapia"]),
        ("lazer", ["cinema", "bar", "show", "festa", "viagem", "jogo", "jogos", "netflix", "spotify", "cerveja", "balada",
                   "streaming", "hotel", "passeio", "teatro"]),
        ("educacao", ["curso", "faculdade", "escola", "livro", "livros", "mensalidade", "apostila", "aula", "aulas", "papelaria"]),
    ]
    private static let vocabularioDeOutros: Set<String> = ["cabelo", "roupa", "roupas", "tenis", "presente", "barbeiro", "salao"]

    private static func ehVerbo(_ c: String) -> Bool {
        verbosDeEntrada.contains(c) || verbosDeInvestimento.contains(c) || verbosDeGasto.contains(c)
            || verbosComNome[c] != nil || c == "cortei"
    }

    // MARK: Leitura

    public func interpretar(_ texto: String) -> [LancamentoInterpretado] {
        let p = Texto.separar(texto)
        let valores = valoresUteis(p)
        guard !valores.isEmpty else { return [] }

        var tipoAnterior: TipoLancamento?
        var diasAtras = 0
        return trechos(p, valores).map { trecho in
            let chaves = trecho.palavras.map(\.chave)
            if chaves.contains("hoje") { diasAtras = 0 }
            if chaves.contains("ontem") { diasAtras = 1 }
            if chaves.contains("anteontem") { diasAtras = 2 }

            let (semPagamento, forma, parcelasDitas) = extrairPagamento(trecho.palavras)
            let categoria = categoria(para: chaves)
            let (tipo, porVerbo) = tipo(chaves, temCategoria: categoria != nil, anterior: tipoAnterior)
            tipoAnterior = porVerbo ? tipo : tipoAnterior
            let parcelas = max(trecho.valor.parcelas, parcelasDitas ?? 1)
            return LancamentoInterpretado(
                tipo: tipo, nome: nome(semPagamento, tipo: tipo), valor: trecho.valor.centavos,
                categoria: tipo == .gasto ? categoria ?? Categoria.idOutros : Categoria.idOutros,
                forma: forma ?? (parcelas > 1 ? .credito : .pix),
                parcelas: tipo == .gasto ? parcelas : 1, diasAtras: diasAtras)
        }
    }

    /// Valores citados no texto, em centavos. Usado para conferir a resposta da IA.
    public func valoresCitados(em texto: String) -> [Int] {
        valoresUteis(Texto.separar(texto)).map(\.centavos)
    }

    /// Descarta palpites ("2 pizzas") quando há um valor com moeda no mesmo pedaço da frase.
    private func valoresUteis(_ p: [Pedaco]) -> [ValorNoTexto] {
        let todos = LeitorDeValores.achar(p)
        func oracao(_ v: ValorNoTexto) -> Int {
            p[..<v.inicio].filter { $0.pontuacao || $0.chave == "e" || Self.ehVerbo($0.chave) }.count
        }
        let comMoeda = Set(todos.filter(\.comMoeda).map(oracao))
        return todos.filter { $0.comMoeda || !comMoeda.contains(oracao($0)) }
    }

    // MARK: Trechos

    private struct Trecho {
        var valor: ValorNoTexto
        /// Palavras antes e depois do valor, sem o valor e sem pontuação.
        var palavras: [Pedaco]
    }

    /// Divide as palavras entre os valores. A fronteira entre dois valores é a pontuação, um "e",
    /// um verbo novo ou, sem nada disso, a preposição ("50 no mercado 30 na farmácia").
    private func trechos(_ p: [Pedaco], _ valores: [ValorNoTexto]) -> [Trecho] {
        var saida = [Trecho]()
        var inicio = 0
        for (n, v) in valores.enumerated() {
            let antes = Array(p[inicio..<v.inicio])
            let limite = n + 1 < valores.count ? valores[n + 1].inicio : p.count
            let depois = Array(p[v.fim..<limite])
            let temNomeAntes = !nome(extrairPagamento(antes.filter { !$0.pontuacao }).0, tipo: .gasto, padrao: "").isEmpty
            let corte = n + 1 < valores.count
                ? fronteira(depois, temNomeAntes: temNomeAntes)
                : fimDoUltimo(depois, temNomeAntes: temNomeAntes)
            saida.append(Trecho(valor: v, palavras: (antes + depois[..<corte]).filter { !$0.pontuacao }))
            inicio = v.fim + corte
        }
        return saida
    }

    /// Até onde vai o texto depois de um valor, quando ainda há outro valor adiante.
    private func fronteira(_ d: [Pedaco], temNomeAntes: Bool) -> Int {
        guard let primeira = d.first else { return 0 }
        let comecaComPreposicao = Self.preposicoes.contains(primeira.chave)
        var corte = 0
        if !comecaComPreposicao {
            // "mercado 50 farmácia 30" ou "50 reais, mercado, 20 reais, uber"
            if temNomeAntes || !primeira.pontuacao { return pagamentoLogoApos(d) }
            // "ganhei 80 reais, mercado 50": colada no próximo valor, a palavra é dele.
            guard d.dropFirst().contains(where: { $0.pontuacao || $0.chave == "e" }) else { return 0 }
            corte = 1
        }
        while corte < d.count {
            let c = d[corte]
            if c.pontuacao || c.chave == "e" || (corte > 0 && Self.ehVerbo(c.chave)) { break }
            corte += 1
        }
        return corte + pagamentoLogoApos(Array(d[corte...]))
    }

    private func fimDoUltimo(_ d: [Pedaco], temNomeAntes: Bool) -> Int {
        guard let primeira = d.first else { return 0 }
        if !temNomeAntes && primeira.pontuacao { return 1 + fimDoUltimo(Array(d.dropFirst()), temNomeAntes: false) }
        var corte = 0
        while corte < d.count {
            let c = d[corte]
            if c.pontuacao || c.chave == "e" || (corte > 0 && Self.ehVerbo(c.chave)) { break }
            corte += 1
        }
        return corte + pagamentoLogoApos(Array(d[corte...]))
    }

    /// ", no crédito em 3 vezes" depois de um valor pertence a ele.
    private func pagamentoLogoApos(_ d: [Pedaco]) -> Int {
        var corte = 0
        while corte < d.count {
            var k = corte
            while k < d.count, d[k].pontuacao || d[k].chave == "e" { k += 1 }
            guard let fim = pagamento(d, k)?.fim else { break }
            corte = fim
        }
        return corte
    }

    // MARK: Forma de pagamento

    /// Reconhece "no crédito", "com cartão de débito", "em dinheiro", "em 3 vezes", "parcelado"...
    private func pagamento(_ p: [Pedaco], _ i: Int) -> (forma: FormaPagamento?, parcelas: Int?, fim: Int)? {
        var k = i
        func chave(_ n: Int) -> String { n < p.count ? p[n].chave : "" }
        let comPreposicao = ["no", "na", "em", "com", "pelo", "via", "por", "de"].contains(chave(k))
        if comPreposicao { k += 1 }
        if ["o", "meu"].contains(chave(k)) { k += 1 }

        if ["parcelado", "parcelada", "parcelei", "dividido", "dividi"].contains(chave(k)) {
            let depois = chave(k + 1) == "em" ? k + 2 : k + 1
            if let v = LeitorDeValores.parcelamento(p, depois) { return (.credito, v.quantidade, v.fim) }
            return (.credito, nil, k + 1)
        }
        if let v = LeitorDeValores.parcelamento(p, k) { return (nil, v.quantidade, v.fim) }
        if chave(k) == "a", chave(k + 1) == "vista" { return (nil, 1, k + 2) }
        if chave(k) == "cartao" {
            k += 1
            if chave(k) == "de", ["credito", "debito"].contains(chave(k + 1)) { k += 1 }
            if chave(k) == "debito" { return (.debito, nil, k + 1) }
            return (.credito, nil, chave(k) == "credito" ? k + 1 : k)
        }
        switch chave(k) {
        case "pix": return (.pix, nil, k + 1)
        case "credito": return (.credito, nil, k + 1)
        case "debito": return (.debito, nil, k + 1)
        case "dinheiro" where comPreposicao: return (.dinheiro, nil, k + 1)
        default: return nil
        }
    }

    private func extrairPagamento(_ p: [Pedaco]) -> ([Pedaco], FormaPagamento?, Int?) {
        var resto = [Pedaco]()
        var forma: FormaPagamento?
        var parcelas: Int?
        var i = 0
        while i < p.count {
            if let achado = pagamento(p, i) {
                forma = achado.forma ?? forma
                parcelas = achado.parcelas ?? parcelas
                i = achado.fim
            } else {
                resto.append(p[i])
                i += 1
            }
        }
        return (resto, forma, parcelas)
    }

    // MARK: Tipo, categoria e nome

    private func tipo(_ chaves: [String], temCategoria: Bool, anterior: TipoLancamento?) -> (TipoLancamento, porVerbo: Bool) {
        // O último verbo é o que está ligado ao valor: "recebi o salário e gastei 50".
        for c in chaves.reversed() {
            if Self.verbosDeEntrada.contains(c) { return (.entrada, true) }
            if Self.verbosDeInvestimento.contains(c) { return (.investimento, true) }
            if Self.verbosComNome[c] != nil || c == "cortei" { return (.gasto, true) }
            if Self.verbosDeGasto.contains(c), !["deu", "foi", "foram"].contains(c) { return (.gasto, true) }
        }
        if chaves.contains(where: Self.palavrasDeInvestimento.contains) { return (.investimento, false) }
        if chaves.contains(where: Self.palavrasDeEntrada.contains) { return (.entrada, false) }
        if temCategoria { return (.gasto, false) }
        return (anterior ?? .gasto, false)
    }

    private func categoria(para chaves: [String]) -> UUID? {
        let palavras = Set(chaves)
        // Primeiro o nome de uma categoria do próprio usuário ("Pets", "Casa nova").
        for c in categorias where c.id != Categoria.idOutros {
            let nome = Texto.separar(c.nome).map(\.chave)
            if !nome.isEmpty, palavras.isSuperset(of: nome) { return c.id }
        }
        if palavras.contains("almocei") || palavras.contains("jantei") || palavras.contains("lanchei") {
            return idDaCategoria("alimentacao")
        }
        if palavras.contains("abasteci") { return idDaCategoria("transporte") }
        for (nome, vocabulario) in Self.vocabularioDeCategorias where !palavras.isDisjoint(with: vocabulario) {
            if let id = idDaCategoria(nome) { return id }
        }
        return palavras.isDisjoint(with: Self.vocabularioDeOutros) ? nil : Categoria.idOutros
    }

    private func idDaCategoria(_ nome: String) -> UUID? {
        guard let padrao = Categoria.iniciais.first(where: { Texto.simplificar($0.nome) == nome }) else { return nil }
        // Pelo id fixo, para continuar valendo se a pessoa mudar o nome da categoria.
        return categorias.first { $0.id == padrao.id }?.id
    }

    private func nome(_ palavras: [Pedaco], tipo: TipoLancamento, padrao: String? = nil) -> String {
        let chaves = palavras.map(\.chave)
        if chaves.contains("cortei"), chaves.contains("cabelo") { return "Corte de cabelo" }

        // Depois do último verbo genérico; se não sobrar nada, o que veio antes dele.
        let verbo = chaves.lastIndex { Self.verbosDeEntrada.contains($0) || Self.verbosDeInvestimento.contains($0) || Self.verbosDeGasto.contains($0) }
        var partes = [palavras]
        if let verbo { partes = [Array(palavras[(verbo + 1)...]), Array(palavras[..<verbo])] }
        for parte in partes {
            let limpa = aparar(parte.filter { !Self.ehVerbo($0.chave) })
            if !limpa.isEmpty {
                let texto = limpa.map(\.original).joined(separator: " ")
                return texto.prefix(1).uppercased() + texto.dropFirst()
            }
        }
        if let v = chaves.compactMap({ Self.verbosComNome[$0] }).last { return v }
        return padrao ?? tipo.nome
    }

    /// Tira artigos, preposições e palavras de enchimento das pontas, mantendo as do meio ("conta de luz").
    private func aparar(_ palavras: [Pedaco]) -> [Pedaco] {
        func sobra(_ p: Pedaco) -> Bool { Self.enchimento.contains(p.chave) || Self.ligacoes.contains(p.chave) }
        var r = palavras[...]
        while let f = r.first, sobra(f) { r = r.dropFirst() }
        while let l = r.last, sobra(l) { r = r.dropLast() }
        return Array(r)
    }
}

/// Confere a resposta da IA antes de mostrá-la. A IA pode errar um valor; o texto falado, não.
public enum ConferenciaDaIA {
    /// Verdadeiro quando os valores da IA são exatamente os que aparecem no texto.
    public static func confere(_ itens: [LancamentoInterpretado], texto: String) -> Bool {
        let citados = Interpretador().valoresCitados(em: texto).sorted()
        return !itens.isEmpty && itens.map(\.valor).sorted() == citados
    }
}
