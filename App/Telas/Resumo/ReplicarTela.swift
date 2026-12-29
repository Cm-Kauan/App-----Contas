import FinancasCore
import SwiftUI

/// Prévia de "Replicar mês": a pessoa escolhe o que copiar antes de gravar.
struct ReplicarTela: View {
    @Environment(Loja.self) private var loja
    @Environment(Navegador.self) private var navegador
    @Environment(\.dismiss) private var fechar
    let mes: MesAno
    @State private var previa: PreviaDaReplicacao?
    @State private var escolhidos = Set<UUID>()

    var body: some View {
        NavigationStack {
            Group {
                if let previa { conteudo(previa) } else { ProgressView() }
            }
            .navigationTitle("Replicar em \(mes.proximo.nome)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { fechar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Copiar \(escolhidos.count)") { copiar() }.disabled(escolhidos.isEmpty)
                }
            }
        }
        .tint(Cor.destaque)
        .avisoDeErro(naFolha: true)
        .onAppear {
            let p = loja.dados.previaDaReplicacao(de: mes)
            previa = p
            escolhidos = Set(p.entradas.map(\.id) + p.contasFixas.map(\.id))
        }
    }

    private func conteudo(_ p: PreviaDaReplicacao) -> some View {
        List {
            if p.vazia {
                ListaVazia(icone: "doc.on.doc", titulo: "Nada para copiar",
                           explicacao: p.jaReplicados > 0
                               ? "Tudo o que há em \(mes.nome) já está em \(mes.proximo.nome)."
                               : "Cadastre entradas ou contas fixas em \(mes.nome) para copiá-las aqui.")
            } else {
                Group {
                    if !p.contasFixas.isEmpty {
                        Section("Contas fixas (como pendentes)") {
                            ForEach(p.contasFixas) { opcao($0.id, $0.nome, $0.valor, "Vence em \($0.vencimento.textoCurto)") }
                        }
                    }
                    if !p.entradas.isEmpty {
                        Section("Entradas (como a receber)") {
                            ForEach(p.entradas) { opcao($0.id, $0.nome, $0.valor, "Para \($0.dia.textoCurto)") }
                        }
                    }
                    if p.jaReplicados > 0 {
                        Section { Text("\(p.jaReplicados) já em \(mes.proximo.nome), não serão duplicados.").foregroundStyle(.secondary) }
                    }
                }
                .listRowBackground(Cor.cartao)
            }
        }
        .listaDoApp()
    }

    private func opcao(_ id: UUID, _ nome: String, _ valor: Int, _ detalhe: String) -> some View {
        Toggle(isOn: Binding(get: { escolhidos.contains(id) }, set: { if $0 { escolhidos.insert(id) } else { escolhidos.remove(id) } })) {
            VStack(alignment: .leading) {
                Text(nome)
                Text("\(Dinheiro.formatar(valor)) · \(detalhe)").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func copiar() {
        guard let previa, loja.alterar({ $0.replicar(previa, escolhidos: escolhidos) }) else { return }
        navegador.mes = mes.proximo
        fechar()
    }
}
