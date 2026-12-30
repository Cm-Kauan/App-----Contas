import SwiftUI

struct AjustesTela: View {
    @Environment(\.dismiss) private var fechar

    var body: some View {
        NavigationStack {
            List {
                Group {
                    Section { NavigationLink { CategoriasTela() } label: { Label("Categorias", systemImage: "tag") } }
                    ContasAutomaticasSecao()
                    BackupAutomaticoSecao()
                    BackupSecao()
                    SegurancaSecao()
                    PreferenciasDeAvisos()
                    Section { LabeledContent("Versão", value: AppInfo.versao) } header: { Text(AppInfo.nome) } footer: {
                        Text("Seus dados ficam só neste iPhone. Apagar o app apaga os dados: faça backups.")
                    }
                }
                .listRowBackground(Cor.cartao)
            }
            .listaDoApp()
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fechar") { fechar() } } }
        }
        .tint(Cor.destaque)
        .avisoDeErro(naFolha: true)
    }
}
