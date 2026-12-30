import SwiftUI

struct ContasAutomaticasSecao: View {
    @AppStorage(ContasAutomaticas.chave) private var ligadas = true

    var body: some View {
        Section {
            Toggle("Repetir contas fixas todo mês", isOn: $ligadas)
        } header: {
            Text("Contas fixas")
        } footer: {
            Text("Na primeira abertura de cada mês, as contas do mês anterior entram como pendentes. Se você já replicou o mês, nada é acrescentado.")
        }
    }
}

struct BackupAutomaticoSecao: View {
    @Environment(Loja.self) private var loja
    @AppStorage(BackupAutomatico.chaveNomeDaPasta) private var pasta = ""
    @AppStorage(BackupAutomatico.chaveUltimo) private var ultimo = 0.0
    @AppStorage(BackupAutomatico.chaveErro) private var erro = ""
    @State private var escolhendo = false
    @State private var falha: String?

    var body: some View {
        Section {
            Button(pasta.isEmpty ? "Ativar backup automático" : "Trocar pasta", systemImage: "folder") { escolhendo = true }
                .fileImporter(isPresented: $escolhendo, allowedContentTypes: [.folder]) { usar($0) }
            if !pasta.isEmpty {
                LabeledContent("Pasta", value: pasta)
                Button("Desligar backup automático", systemImage: "xmark.circle", role: .destructive) { BackupAutomatico.desligar() }
            }
        } header: {
            Text("Backup automático")
        } footer: {
            Text(explicacao)
        }
    }

    private var explicacao: String {
        if let falha { return falha }
        if pasta.isEmpty {
            return "Escolha uma pasta no iCloud Drive ou em No Meu iPhone, fora da pasta do app. O app salva uma cópia sempre que você sai dele. O arquivo não tem senha."
        }
        if !erro.isEmpty { return "O último backup falhou: \(erro) Escolha a pasta de novo." }
        guard ultimo > 0 else { return "O primeiro backup será feito quando houver lançamentos." }
        let quando = Date(timeIntervalSince1970: ultimo).formatted(date: .abbreviated, time: .shortened)
        return "Último: \(quando). Um arquivo por dia; ficam os 14 mais recentes. Para voltar a um deles, use Restaurar backup."
    }

    private func usar(_ resultado: Result<URL, Error>) {
        do {
            try BackupAutomatico.escolher(resultado.get())
            falha = nil
            Task { await BackupAutomatico.salvar(loja) }
        } catch {
            falha = "Não foi possível usar esta pasta: \(error.localizedDescription) Escolha outra."
        }
    }
}
