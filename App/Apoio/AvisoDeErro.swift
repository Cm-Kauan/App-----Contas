import SwiftUI

extension View {
    /// Mostra `loja.erro`. Como um alerta só aparece sobre a tela da frente, cada folha
    /// (sheet) anota o seu nível e só a mais alta mostra o aviso.
    func avisoDeErro(naFolha: Bool) -> some View { modifier(AvisoDeErro(naFolha: naFolha)) }
}

private struct AvisoDeErro: ViewModifier {
    @Environment(Loja.self) private var loja
    let naFolha: Bool
    @State private var nivel = 0

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard naFolha, nivel == 0 else { return }
                loja.folhasAbertas += 1
                nivel = loja.folhasAbertas
            }
            .onDisappear {
                guard naFolha, nivel > 0 else { return }
                loja.folhasAbertas -= 1
                nivel = 0
            }
            .alert("Algo deu errado",
                   isPresented: Binding(get: { loja.erro != nil && loja.folhasAbertas == nivel }, set: { if !$0 { loja.erro = nil } })) {
                Button("OK") {}
            } message: {
                Text(loja.erro ?? "")
            }
    }
}
