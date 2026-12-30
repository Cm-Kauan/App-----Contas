import FinancasCore
import SwiftUI
import UniformTypeIdentifiers

/// Arquivo pronto para o app Arquivos do iPhone.
struct ArquivoParaSalvar: FileDocument {
    static let readableContentTypes: [UTType] = [.json, .commaSeparatedText]
    let conteudo: Data

    init(_ conteudo: Data) { self.conteudo = conteudo }
    init(configuration: ReadConfiguration) throws { conteudo = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: conteudo) }
}

struct BackupSecao: View {
    private struct Exportacao {
        let arquivo: ArquivoParaSalvar
        let tipo: UTType
        let nome: String
    }

    private struct Leitura: Identifiable {
        let id = UUID()
        let resumo: ResumoDoBackup
    }

    @Environment(Loja.self) private var loja
    @AppStorage("ultimoBackup") private var ultimoBackup = 0.0
    @State private var exportacao: Exportacao?
    @State private var importando = false
    @State private var leitura: Leitura?
    @State private var aviso: String?

    var body: some View {
        Section {
            Button("Exportar backup", systemImage: "square.and.arrow.up") { exportarBackup() }
                .fileExporter(isPresented: Binding(get: { exportacao != nil }, set: { if !$0 { exportacao = nil } }),
                              document: exportacao?.arquivo, contentType: exportacao?.tipo ?? .json,
                              defaultFilename: exportacao?.nome) { resultado in
                    concluirExportacao(resultado, tipo: exportacao?.tipo)
                }
            Button("Restaurar backup", systemImage: "arrow.counterclockwise") { importando = true }
                .fileImporter(isPresented: $importando, allowedContentTypes: [.json]) { abrir($0) }
            Button("Exportar lançamentos em CSV", systemImage: "tablecells") { exportarCSV() }
        } header: {
            Text("Backup")
        } footer: {
            Text(ultimoBackup > 0
                ? "Último backup: \(Date(timeIntervalSince1970: ultimoBackup).formatted(date: .abbreviated, time: .shortened))."
                : "Você ainda não fez backup. Guarde o arquivo fora do iPhone, em uma pasta só sua: ele não tem senha.")
        }
        .sheet(item: $leitura) { ConfirmarRestauracao(resumo: $0.resumo) }
        .alert("Backup", isPresented: Binding(get: { aviso != nil }, set: { if !$0 { aviso = nil } })) {
            Button("OK") {}
        } message: {
            Text(aviso ?? "")
        }
    }

    private var dataNoNome: String {
        let d = Dia.hoje
        return "\(d.ano)-\(String(format: "%02d", d.mes))-\(String(format: "%02d", d.dia))"
    }

    private func exportarBackup() {
        do {
            exportacao = Exportacao(arquivo: ArquivoParaSalvar(try Backup.exportar(loja.dados)), tipo: .json,
                                    nome: "backup-financas-\(dataNoNome)")
        } catch {
            aviso = "Não foi possível montar o backup: \(error.localizedDescription). Tente de novo."
        }
    }

    private func exportarCSV() {
        exportacao = Exportacao(arquivo: ArquivoParaSalvar(Data(Backup.csv(loja.dados).utf8)), tipo: .commaSeparatedText,
                                nome: "lancamentos-\(dataNoNome)")
    }

    private func concluirExportacao(_ resultado: Result<URL, Error>, tipo: UTType?) {
        switch resultado {
        case .success(let endereco):
            if endereco.pathExtension.lowercased() == "json" { ultimoBackup = Date().timeIntervalSince1970 }
            aviso = "Arquivo salvo: \(endereco.lastPathComponent)"
        case .failure(let erro):
            aviso = "O arquivo não foi salvo: \(erro.localizedDescription). Escolha outra pasta e tente de novo."
        }
    }

    private func abrir(_ resultado: Result<URL, Error>) {
        do {
            let endereco = try resultado.get()
            let liberado = endereco.startAccessingSecurityScopedResource()
            defer { if liberado { endereco.stopAccessingSecurityScopedResource() } }
            leitura = Leitura(resumo: try Backup.ler(Data(contentsOf: endereco)))
        } catch let erro as ErroDeBackup {
            aviso = erro.localizedDescription
        } catch {
            aviso = "Não foi possível abrir o arquivo: \(error.localizedDescription). Confira se ele está baixado no iPhone."
        }
    }
}

/// Mostra o que há no arquivo antes de trocar qualquer dado.
struct ConfirmarRestauracao: View {
    @Environment(Loja.self) private var loja
    @Environment(\.dismiss) private var fechar
    let resumo: ResumoDoBackup
    @State private var confirmando = false

    var body: some View {
        NavigationStack {
            List {
                Group {
                    Section("Backup de \(resumo.criadoEm.formatted(date: .long, time: .shortened))") {
                        let atual = ResumoDoBackup(criadoEm: .now, dados: loja.dados).contagens
                        ForEach(Array(resumo.contagens.enumerated()), id: \.offset) { i, linha in
                            LabeledContent(linha.nome) {
                                VStack(alignment: .trailing) {
                                    Text("\(linha.quantidade) no backup").foregroundStyle(.primary)
                                    Text("\(atual[i].quantidade) no app hoje").font(.caption)
                                }
                            }
                        }
                    }
                    Section {
                        Button("Substituir meus dados", role: .destructive) { confirmando = true }
                    } footer: {
                        Text("Tudo o que está no app agora será trocado pelo conteúdo do backup. Na dúvida, cancele e exporte um backup atual antes.")
                    }
                }
                .listRowBackground(Cor.cartao)
            }
            .listaDoApp()
            .navigationTitle("Restaurar backup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { fechar() } } }
            .confirmationDialog("Substituir todos os dados?", isPresented: $confirmando, titleVisibility: .visible) {
                Button("Substituir", role: .destructive) { restaurar() }
                Button("Cancelar", role: .cancel) {}
            }
        }
        .avisoDeErro(naFolha: true)
    }

    private func restaurar() {
        guard loja.alterar({ $0 = resumo.dados }) else { return }
        // O backup automático de hoje, com os dados de antes, continua guardado.
        BackupAutomatico.comecarArquivoNovo()
        ContasAutomaticas.recomecar(loja)
        fechar()
    }
}
