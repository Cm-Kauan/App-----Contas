import Foundation

public enum ErroDeBackup: Error, Equatable, LocalizedError {
    case arquivoInvalido
    case versaoMaisNova(Int)
    case dadosInvalidos(String)

    public var errorDescription: String? {
        switch self {
        case .arquivoInvalido:
            return "Este arquivo não é um backup deste app, ou está danificado. Escolha um arquivo .json exportado em Ajustes > Backup."
        case .versaoMaisNova(let v):
            return "Este backup foi feito por uma versão mais nova do app (formato \(v)). Atualize o app e tente de novo."
        case .dadosInvalidos(let motivo):
            return "O backup tem um problema: \(motivo) Nada foi alterado. Tente outro arquivo de backup."
        }
    }
}

public struct ResumoDoBackup: Hashable, Sendable {
    public let criadoEm: Date
    public let dados: DadosFinanceiros

    public init(criadoEm: Date, dados: DadosFinanceiros) {
        self.criadoEm = criadoEm
        self.dados = dados
    }

    /// Linhas prontas para mostrar antes de restaurar.
    public var contagens: [(nome: String, quantidade: Int)] {
        [("Entradas", dados.entradas.count), ("Contas fixas", dados.contasFixas.count),
         ("Gastos", dados.gastos.count), ("Cartões", dados.cartoes.count), ("Metas", dados.metas.count),
         ("Investimentos", dados.investimentos.count), ("Tarefas", dados.tarefas.count),
         ("Categorias", dados.categorias.count)]
    }
}

public enum Backup {
    static let formato = "app-financas"
    public static let versaoAtual = 1

    private struct Cabecalho: Codable {
        var formato: String
        var versao: Int
    }

    private struct Arquivo: Codable {
        var formato: String
        var versao: Int
        var criadoEm: Date
        var dados: DadosFinanceiros
    }

    public static func exportar(_ dados: DadosFinanceiros, em agora: Date = Date()) throws -> Data {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try e.encode(Arquivo(formato: formato, versao: versaoAtual, criadoEm: agora, dados: dados))
    }

    /// Lê e confere o arquivo inteiro. Não altera nada: quem chama decide se substitui os dados.
    public static func ler(_ arquivo: Data) throws -> ResumoDoBackup {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        guard let cabecalho = try? d.decode(Cabecalho.self, from: arquivo), cabecalho.formato == formato else {
            throw ErroDeBackup.arquivoInvalido
        }
        guard cabecalho.versao <= versaoAtual else { throw ErroDeBackup.versaoMaisNova(cabecalho.versao) }
        guard let lido = try? d.decode(Arquivo.self, from: arquivo) else { throw ErroDeBackup.arquivoInvalido }
        try validar(lido.dados)
        return ResumoDoBackup(criadoEm: lido.criadoEm, dados: lido.dados)
    }

    public static func validar(_ d: DadosFinanceiros) throws {
        func exigir(_ ok: Bool, _ motivo: String) throws {
            if !ok { throw ErroDeBackup.dadosInvalidos(motivo) }
        }
        func semRepetir(_ ids: [UUID], _ nome: String) throws {
            try exigir(Set(ids).count == ids.count, "há itens repetidos em \(nome).")
        }
        try semRepetir(d.categorias.map(\.id), "categorias")
        try semRepetir(d.entradas.map(\.id), "entradas")
        try semRepetir(d.contasFixas.map(\.id), "contas fixas")
        try semRepetir(d.gastos.map(\.id), "gastos")
        try semRepetir(d.cartoes.map(\.id), "cartões")
        try semRepetir(d.faturasPagas.map(\.id), "faturas")
        try semRepetir(d.metas.map(\.id), "metas")
        try semRepetir(d.investimentos.map(\.id), "investimentos")
        try semRepetir(d.tarefas.map(\.id), "tarefas")

        let valores = d.entradas.map(\.valor) + d.contasFixas.map(\.valor) + d.gastos.map(\.valor)
            + d.investimentos.map(\.valor) + d.metas.map(\.alvo)
        try exigir(valores.allSatisfy { $0 > 0 && $0 <= Dinheiro.maximo }, "há um valor zerado, negativo ou grande demais.")
        try exigir(d.metas.allSatisfy { (0...Dinheiro.maximo).contains($0.guardado) }, "há uma meta com valor guardado inválido.")
        try exigir(d.categorias.allSatisfy { $0.limite.map { (1...Dinheiro.maximo).contains($0) } ?? true },
                   "há um limite de categoria inválido.")

        let dias = d.contasFixas.map(\.diaVencimento) + d.entradas.map(\.diaPreferido)
            + d.cartoes.flatMap { [$0.diaFechamento, $0.diaVencimento] }
        try exigir(dias.allSatisfy { (1...31).contains($0) }, "há um dia de vencimento fora de 1 a 31.")
        try exigir(d.tarefas.compactMap(\.lembrete).allSatisfy { (0...23).contains($0.hora) && (0...59).contains($0.minuto) },
                   "há um lembrete com horário inválido.")
        try exigir(d.categorias.contains { $0.id == Categoria.idOutros }, "falta a categoria Outros.")

        let cartoes = Set(d.cartoes.map(\.id))
        try exigir(d.faturasPagas.allSatisfy { cartoes.contains($0.cartao) }, "há uma fatura de um cartão que não existe.")
        for g in d.gastos {
            try exigir((1...Cartao.maximoDeParcelas).contains(g.parcelas), "há uma compra com número de parcelas inválido.")
            if let c = g.cartao {
                try exigir(cartoes.contains(c), "há uma compra em um cartão que não existe.")
                try exigir(g.primeiraFatura != nil && g.forma == .credito, "há uma compra no cartão sem fatura.")
            } else {
                try exigir(g.parcelas == 1 && g.primeiraFatura == nil, "há uma compra parcelada sem cartão.")
            }
        }
    }

    // MARK: Backup automático

    private static let prefixoAutomatico = "backup-automatico-"

    /// Ex.: backup-automatico-2026-12-29-074512.json. Em ordem alfabética, fica também em ordem de data.
    public static func nomeAutomatico(em agora: Date, calendario: Calendar = .gregorianoLocal) -> String {
        let d = Dia(agora, calendario: calendario)
        let h = calendario.dateComponents([.hour, .minute, .second], from: agora)
        let hora = [h.hour, h.minute, h.second].map { doisDigitos($0 ?? 0) }.joined()
        return "\(prefixoAutomatico)\(d.ano)-\(doisDigitos(d.mes))-\(doisDigitos(d.dia))-\(hora).json"
    }

    /// Dos arquivos de uma pasta, quais backups automáticos antigos podem sair. Nunca inclui outros arquivos.
    public static func automaticosParaApagar(_ nomes: [String], manter: Int) -> [String] {
        let nossos = nomes.filter {
            guard $0.hasPrefix(prefixoAutomatico), $0.hasSuffix(".json") else { return false }
            let partes = $0.dropFirst(prefixoAutomatico.count).dropLast(5).split(separator: "-", omittingEmptySubsequences: false)
            return partes.map(\.count) == [4, 2, 2, 6] && partes.joined().allSatisfy { ("0"..."9").contains($0) }
        }
        return Array(nossos.sorted().dropLast(manter))
    }

    // MARK: CSV

    /// Lançamentos em CSV com ponto e vírgula, no formato que o Excel em português abre direto.
    public static func csv(_ d: DadosFinanceiros) -> String {
        var linhas: [(Dia, [String])] = []
        for e in d.entradas {
            linhas.append((e.dia, ["Entrada", e.nome, "", "", e.recebido ? "Recebido" : "A receber", "1", Dinheiro.paraPlanilha(e.valor)]))
        }
        for c in d.contasFixas {
            linhas.append((c.vencimento, ["Conta fixa", c.nome, d.categoria(c.categoria).nome, "",
                                          c.pago ? "Pago" : "Pendente", "1", Dinheiro.paraPlanilha(-c.valor)]))
        }
        for g in d.gastos {
            linhas.append((g.dia, [g.vaiParaFatura ? "Compra no cartão" : "Gasto variável", g.nome,
                                   d.categoria(g.categoria).nome, g.forma.nome, "", "\(g.parcelas)",
                                   Dinheiro.paraPlanilha(-g.valor)]))
        }
        for i in d.investimentos {
            linhas.append((i.dia, ["Investimento", i.nome, "", "", "", "1", Dinheiro.paraPlanilha(-i.valor)]))
        }
        linhas.sort { ($0.0, $0.1[1]) < ($1.0, $1.1[1]) }
        let cabecalho = "Data;Tipo;Nome;Categoria;Forma de pagamento;Situação;Parcelas;Valor"
        let corpo = linhas.map { dia, campos in
            ([dia.texto, campos[0]] + campos[1...5].map(celula) + [campos[6]]).joined(separator: ";")
        }
        // O BOM inicial faz o Excel reconhecer os acentos.
        return "\u{FEFF}" + ([cabecalho] + corpo).joined(separator: "\r\n") + "\r\n"
    }

    private static func celula(_ texto: String) -> String {
        var t = texto
        // Impede que um nome como "=1+1" seja executado como fórmula na planilha.
        if let primeiro = t.first, "=+-@\t".contains(primeiro) { t = "'" + t }
        guard t.contains(where: { $0 == ";" || $0 == "\"" || $0.isNewline }) else { return t }
        return "\"" + t.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
