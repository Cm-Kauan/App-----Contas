import Foundation

/// Prévia de "Replicar mês": o que vai ser copiado e o que já está no mês seguinte.
public struct PreviaDaReplicacao: Hashable, Sendable {
    public let destino: MesAno
    public let entradas: [Entrada]
    public let contasFixas: [ContaFixa]
    public let jaReplicados: Int

    public var vazia: Bool { entradas.isEmpty && contasFixas.isEmpty }
}

extension DadosFinanceiros {
    /// Os itens da prévia já são as cópias prontas: "a receber", "pendente" e com a data do mês seguinte.
    public func previaDaReplicacao(de mes: MesAno) -> PreviaDaReplicacao {
        let destino = mes.proximo
        let seriesDeEntradas = Set(entradas(em: destino).map(\.serie))
        let seriesDeContas = Set(contasFixas(em: destino).map(\.serie))

        let origemEntradas = entradas(em: mes)
        let origemContas = contasFixas(em: mes)
        let novasEntradas = origemEntradas.filter { !seriesDeEntradas.contains($0.serie) }.map {
            Entrada(nome: $0.nome, valor: $0.valor, dia: destino.dia($0.diaPreferido), recebido: false,
                    serie: $0.serie, diaPreferido: $0.diaPreferido)
        }
        let novasContas = origemContas.filter { !seriesDeContas.contains($0.serie) }.map {
            ContaFixa(nome: $0.nome, valor: $0.valor, mes: destino, diaVencimento: $0.diaVencimento,
                      categoria: $0.categoria, pago: false, serie: $0.serie)
        }
        let repetidos = origemEntradas.count + origemContas.count - novasEntradas.count - novasContas.count
        return PreviaDaReplicacao(destino: destino, entradas: novasEntradas, contasFixas: novasContas,
                                  jaReplicados: repetidos)
    }

    /// Acrescenta os itens escolhidos, ignorando os que já estiverem no mês de destino.
    public mutating func replicar(_ previa: PreviaDaReplicacao, escolhidos: Set<UUID>? = nil) {
        for e in previa.entradas where escolhidos?.contains(e.id) ?? true {
            if !entradas.contains(where: { $0.serie == e.serie && $0.dia.mesAno == previa.destino }) { entradas.append(e) }
        }
        for c in previa.contasFixas where escolhidos?.contains(c.id) ?? true {
            if !contasFixas.contains(where: { $0.serie == c.serie && $0.mes == previa.destino }) { contasFixas.append(c) }
        }
    }
}
