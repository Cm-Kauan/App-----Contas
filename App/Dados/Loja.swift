import FinancasCore
import Foundation
import Observation
import SwiftData

/// Guarda os dados em memória e no banco. Todas as telas leem `dados` e mudam por `alterar`.
@MainActor
@Observable
final class Loja {
    private(set) var dados = DadosFinanceiros()
    /// Mensagem do último erro, mostrada pela tela principal.
    var erro: String?
    /// Quantas folhas (sheets) estão abertas; decide quem mostra o erro.
    var folhasAbertas = 0

    @ObservationIgnored private let contexto: ModelContext

    init(soNaMemoria: Bool = false) throws {
        let esquema = Schema(versionedSchema: EsquemaAtual.self)
        let configuracao = ModelConfiguration(schema: esquema, isStoredInMemoryOnly: soNaMemoria, cloudKitDatabase: .none)
        let banco = try ModelContainer(for: esquema, migrationPlan: PlanoDeMigracao.self, configurations: configuracao)
        contexto = ModelContext(banco)
        contexto.autosaveEnabled = false
        dados = try carregar()
        if dados.categorias.isEmpty { alterar { $0.categorias = Categoria.iniciais } }
    }

    /// Única porta de escrita. Recebe uma função que altera uma cópia dos dados; se gravar der certo,
    /// a cópia vira a versão oficial. Se der errado, nada muda e a pessoa é avisada.
    @discardableResult
    func alterar(_ mudanca: (inout DadosFinanceiros) -> Void) -> Bool {
        var novos = dados
        mudanca(&novos)
        guard novos != dados else { return true }
        do {
            try gravar(novos)
            dados = novos
            return true
        } catch {
            contexto.rollback()
            erro = "Não foi possível salvar. Confira se há espaço livre no iPhone e tente de novo. (\(error.localizedDescription))"
            return false
        }
    }

    private func carregar() throws -> DadosFinanceiros {
        DadosFinanceiros(
            categorias: try ler(EsquemaAtual.RegistroCategoria.self).sorted { $0.ordem < $1.ordem },
            entradas: try ler(EsquemaAtual.RegistroEntrada.self),
            contasFixas: try ler(EsquemaAtual.RegistroContaFixa.self),
            gastos: try ler(EsquemaAtual.RegistroGasto.self),
            cartoes: try ler(EsquemaAtual.RegistroCartao.self).sorted { $0.apelido < $1.apelido },
            faturasPagas: try ler(EsquemaAtual.RegistroFaturaPaga.self),
            metas: try ler(EsquemaAtual.RegistroMeta.self),
            investimentos: try ler(EsquemaAtual.RegistroInvestimento.self),
            tarefas: try ler(EsquemaAtual.RegistroTarefa.self))
    }

    private func ler<R: Registro>(_ tipo: R.Type) throws -> [R.Valor] {
        try contexto.fetch(FetchDescriptor<R>()).map(\.valor)
    }

    private func gravar(_ novos: DadosFinanceiros) throws {
        try sincronizar(EsquemaAtual.RegistroCategoria.self, dados.categorias, novos.categorias)
        try sincronizar(EsquemaAtual.RegistroEntrada.self, dados.entradas, novos.entradas)
        try sincronizar(EsquemaAtual.RegistroContaFixa.self, dados.contasFixas, novos.contasFixas)
        try sincronizar(EsquemaAtual.RegistroGasto.self, dados.gastos, novos.gastos)
        try sincronizar(EsquemaAtual.RegistroCartao.self, dados.cartoes, novos.cartoes)
        try sincronizar(EsquemaAtual.RegistroFaturaPaga.self, dados.faturasPagas, novos.faturasPagas)
        try sincronizar(EsquemaAtual.RegistroMeta.self, dados.metas, novos.metas)
        try sincronizar(EsquemaAtual.RegistroInvestimento.self, dados.investimentos, novos.investimentos)
        try sincronizar(EsquemaAtual.RegistroTarefa.self, dados.tarefas, novos.tarefas)
        try contexto.save()
    }

    /// Compara as listas pelo id: cria o que é novo, atualiza o que mudou e apaga o que saiu.
    private func sincronizar<R: Registro>(_ tipo: R.Type, _ antes: [R.Valor], _ depois: [R.Valor]) throws {
        guard antes != depois else { return }
        var registros = Dictionary(try contexto.fetch(FetchDescriptor<R>()).map { ($0.chave, $0) },
                                   uniquingKeysWith: { primeiro, _ in primeiro })
        for valor in depois {
            if let existente = registros.removeValue(forKey: valor.id) {
                if existente.valor != valor { existente.aplicar(valor) }
            } else {
                contexto.insert(R(valor))
            }
        }
        for sobrou in registros.values { contexto.delete(sobrou) }
    }
}

extension Array where Element: Identifiable {
    /// Substitui o item de mesmo id ou acrescenta no fim.
    mutating func salvar(_ item: Element) {
        if let i = firstIndex(where: { $0.id == item.id }) { self[i] = item } else { append(item) }
    }

    mutating func apagar(_ id: Element.ID) { removeAll { $0.id == id } }
}
