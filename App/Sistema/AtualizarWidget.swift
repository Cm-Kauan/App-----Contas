import FinancasCore
import WidgetKit

@MainActor
enum AtualizarWidget {
    private static var ultimo: ResumoCompartilhado?

    static func enviar(_ dados: DadosFinanceiros) {
        let r = dados.resumo(de: Dia.hoje.mesAno)
        let novo = ResumoCompartilhado(mes: r.mes.codigo, nomeDoMes: r.mes.nome, disponivel: Dinheiro.formatar(r.disponivel),
                                       entradas: Dinheiro.formatar(r.entradas), saidas: Dinheiro.formatar(r.saidas),
                                       negativo: r.disponivel < 0)
        guard novo != ultimo, novo.gravar() else { return }
        ultimo = novo
        WidgetCenter.shared.reloadAllTimelines()
    }
}
