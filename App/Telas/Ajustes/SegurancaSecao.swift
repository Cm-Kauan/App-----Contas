import SwiftUI

struct SegurancaSecao: View {
    @Environment(Cadeado.self) private var cadeado
    @AppStorage(Cadeado.chave) private var ativo = false

    var body: some View {
        Section {
            Toggle("Bloquear com Face ID", isOn: Binding(get: { ativo }, set: { novo in Task { _ = await cadeado.definir(ativo: novo) } }))
                .disabled(cadeado.autenticando)
        } header: {
            Text("Segurança")
        } footer: {
            Text(cadeado.mensagem ?? "Se o Face ID falhar, use a senha do iPhone. O conteúdo já fica escondido na troca de apps, mesmo com o bloqueio desligado.")
        }
    }
}
