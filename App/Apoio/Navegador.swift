import FinancasCore
import Observation

enum Area: String, CaseIterable { case financeiro = "Financeiro", tarefas = "Tarefas" }
enum Aba: String, Hashable { case resumo, entradas, contas, gastos, mais }

/// Onde a pessoa está no app: área, aba e mês escolhido.
@MainActor
@Observable
final class Navegador {
    /// Compartilhado com o atalho "Falar lançamento", que roda fora das telas.
    static let unico = Navegador()

    var area = Area.financeiro
    var aba = Aba.resumo
    var mes = Dia.hoje.mesAno
    /// Quando preenchido, a tela de voz abre.
    var voz: PedidoDeVoz?
    /// Pedido do atalho. A gravação só começa com o app desbloqueado.
    var gravarQuandoPuder = false

    /// Data sugerida em um lançamento novo: hoje, se for o mês atual; senão, o dia 1º do mês escolhido.
    var diaSugerido: Dia { mes == Dia.hoje.mesAno ? .hoje : mes.primeiroDia }
}
