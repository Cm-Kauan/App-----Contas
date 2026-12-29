import FinancasCore
import Foundation
import UserNotifications

/// Notificações locais: vencimentos, tarefas e lembrete de backup. Nada passa pela internet.
@MainActor
enum Avisos {
    static let chaveVencimentos = "avisosDeVencimento"
    static let chaveBackup = "lembreteDeBackup"

    /// O iPhone guarda no máximo 64 notificações agendadas por app.
    private static let maximo = 60

    /// Pede permissão. Devolve `false` se a pessoa recusar (agora ou antes).
    static func pedirPermissao() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    private struct Aviso {
        let id: String
        let dia: Dia
        let hora: Int
        let minuto: Int
        let titulo: String
        let texto: String
    }

    /// Apaga o que estava agendado e agenda de novo, a partir dos dados atuais.
    static func reagendar(_ dados: DadosFinanceiros) async {
        let central = UNUserNotificationCenter.current()
        guard await central.notificationSettings().authorizationStatus == .authorized, !Task.isCancelled else { return }
        central.removeAllPendingNotificationRequests()

        let agora = Date()
        let hoje = Dia.hoje
        let preferencias = UserDefaults.standard
        var avisos = [Aviso]()
        // O texto não traz valores, porque pode aparecer com a tela bloqueada.
        if preferencias.bool(forKey: chaveVencimentos) {
            for c in dados.contasFixas where !c.pago && c.vencimento >= hoje {
                avisos.append(Aviso(id: "conta-\(c.id)", dia: c.vencimento, hora: 9, minuto: 0, titulo: "Conta vence hoje", texto: c.nome))
            }
            for f in dados.faturasAbertas(de: hoje, ate: hoje.somando(dias: 62)) {
                avisos.append(Aviso(id: "fatura-\(f.id)", dia: f.vencimento, hora: 9, minuto: 0, titulo: "Fatura vence hoje", texto: f.cartao.apelido))
            }
        }
        for t in dados.tarefas where !t.concluida {
            guard let l = t.lembrete else { continue }
            avisos.append(Aviso(id: "tarefa-\(t.id)", dia: l.dia, hora: l.hora, minuto: l.minuto, titulo: "Tarefa", texto: t.titulo))
        }

        let futuros = avisos.map { ($0, $0.dia.data(hora: $0.hora, minuto: $0.minuto)) }
            .filter { $0.1 > agora }.sorted { $0.1 < $1.1 }.prefix(maximo)
        for (a, _) in futuros {
            let quando = DateComponents(year: a.dia.ano, month: a.dia.mes, day: a.dia.dia, hour: a.hora, minute: a.minuto)
            await agendar(a.id, a.titulo, a.texto, UNCalendarNotificationTrigger(dateMatching: quando, repeats: false))
        }
        if preferencias.bool(forKey: chaveBackup) {
            // Todo domingo, às 10h.
            await agendar("backup", "Hora do backup", "Exporte uma cópia dos seus dados em Ajustes.",
                          UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 10, minute: 0, weekday: 1), repeats: true))
        }
    }

    private static func agendar(_ id: String, _ titulo: String, _ texto: String, _ gatilho: UNNotificationTrigger) async {
        let c = UNMutableNotificationContent()
        c.title = titulo
        c.body = texto
        c.sound = .default
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: gatilho))
    }
}

/// Faz a notificação aparecer mesmo com o app aberto.
final class RecebedorDeAvisos: NSObject, UNUserNotificationCenterDelegate {
    static let unico = RecebedorDeAvisos()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
