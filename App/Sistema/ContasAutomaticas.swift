import FinancasCore
import Foundation

/// Ao virar o mês, copia as contas fixas para o mês atual. A regra está em `prepararContasFixas`.
@MainActor
enum ContasAutomaticas {
    static let chave = "contasAutomaticas"
    private static let chaveMes = "ultimoMesPreparado"

    static func preparar(_ loja: Loja) {
        let preferencias = UserDefaults.standard
        let atual = Dia.hoje.mesAno
        let gravado = preferencias.integer(forKey: chaveMes)
        guard gravado != atual.codigo else { return }
        let ligadas = preferencias.object(forKey: chave) as? Bool ?? true
        if ligadas {
            let ultimo = gravado == 0 ? nil : MesAno(codigo: gravado)
            // Se não gravou, o mês não é marcado: tenta de novo na próxima abertura.
            guard loja.alterar({ $0.prepararContasFixas(ate: atual, desde: ultimo) }) else { return }
        }
        preferencias.set(atual.codigo, forKey: chaveMes)
    }

    /// Depois de restaurar um backup, o mês atual pode estar sem as contas.
    static func recomecar(_ loja: Loja) {
        UserDefaults.standard.removeObject(forKey: chaveMes)
        preparar(loja)
    }
}
