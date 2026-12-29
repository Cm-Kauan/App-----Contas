import Foundation

public struct Alerta: Identifiable, Hashable, Sendable {
    public enum Tipo: Sendable { case conta, fatura, entrada, limite, tarefa }

    public let id: String
    public let tipo: Tipo
    public let titulo: String
    public let detalhe: String
    public let dia: Dia?
    public let urgente: Bool
}

extension DadosFinanceiros {
    /// O que aparece no sino: atrasados, os próximos 7 dias e limites em 80% ou mais.
    public func alertas(hoje: Dia, dias: Int = 7) -> [Alerta] {
        let fim = hoje.somando(dias: dias)
        let inicio = hoje.somando(dias: -60)
        var lista = [Alerta]()

        func quando(_ dia: Dia, _ verbo: String) -> String {
            if dia < hoje { return "Atrasado desde \(dia.textoCurto)" }
            if dia == hoje { return "\(verbo) hoje" }
            if dia == hoje.somando(dias: 1) { return "\(verbo) amanhã" }
            return verbo == "Para" ? "Para \(dia.textoCurto)" : "\(verbo) em \(dia.textoCurto)"
        }

        for c in contasFixas where !c.pago && c.vencimento >= inicio && c.vencimento <= fim {
            lista.append(Alerta(id: "conta-\(c.id)", tipo: .conta, titulo: c.nome,
                                detalhe: "\(Dinheiro.formatar(c.valor)) · \(quando(c.vencimento, "Vence"))",
                                dia: c.vencimento, urgente: c.vencimento <= hoje))
        }
        for f in faturasAbertas(de: inicio, ate: fim) {
            lista.append(Alerta(id: "fatura-\(f.id)", tipo: .fatura, titulo: "Fatura \(f.cartao.apelido)",
                                detalhe: "\(Dinheiro.formatar(f.total)) · \(quando(f.vencimento, "Vence"))",
                                dia: f.vencimento, urgente: f.vencimento <= hoje))
        }
        for e in entradas where !e.recebido && e.dia >= inicio && e.dia <= fim {
            lista.append(Alerta(id: "entrada-\(e.id)", tipo: .entrada, titulo: e.nome,
                                detalhe: "\(Dinheiro.formatar(e.valor)) · \(quando(e.dia, "A receber"))",
                                dia: e.dia, urgente: false))
        }
        for t in tarefas where !t.concluida {
            guard let dia = t.dia, dia >= inicio, dia <= fim else { continue }
            lista.append(Alerta(id: "tarefa-\(t.id)", tipo: .tarefa, titulo: t.titulo,
                                detalhe: quando(dia, "Para"), dia: dia, urgente: dia <= hoje))
        }
        lista.sort { ($0.dia ?? hoje, $0.titulo) < ($1.dia ?? hoje, $1.titulo) }

        let limites = usoDosLimites(em: hoje.mesAno).filter { $0.situacao != .tranquilo }.map { u in
            Alerta(id: "limite-\(u.id)", tipo: .limite, titulo: "Limite de \(u.categoria.nome)",
                   detalhe: "\(u.porcentagem)% usado: \(Dinheiro.formatar(u.usado)) de \(Dinheiro.formatar(u.limite))",
                   dia: nil, urgente: u.situacao == .estourado)
        }
        return limites + lista
    }

    /// Faturas com valor, não pagas, que vencem entre as duas datas.
    public func faturasAbertas(de inicio: Dia, ate fim: Dia) -> [Fatura] {
        guard inicio <= fim else { return [] }
        return (0...inicio.mesAno.distancia(ate: fim.mesAno))
            .flatMap { faturas(em: inicio.mesAno.somando($0)) }
            .filter { !$0.paga && $0.total > 0 && $0.vencimento >= inicio && $0.vencimento <= fim }
    }
}
