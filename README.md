# Meu Financeiro

App de finanças pessoais para iPhone, em português do Brasil. Você fala "gastei 50 no mercado e recebi 80 de um freela", confere o que ele entendeu e lança tudo de uma vez.

- **Privado:** sem servidor, sem login e sem propaganda. Os dados ficam só no iPhone, a menos que você escolha guardar o backup no iCloud Drive.
- **Mês a mês:** entradas, contas fixas, gastos variáveis e quanto ainda dá para gastar.
- **Cartão de crédito:** cada parcela entra na fatura do mês certo. O número do cartão nunca é pedido.
- **Relatórios:** mês, trimestre, semestre e ano, com comparação e gastos por categoria.
- **Planejamento:** limites por categoria, metas de economia e registro de investimentos.
- **Também tem:** tarefas com lembrete, avisos de vencimento, Face ID, contas fixas que se repetem sozinhas, backup automático e exportação em CSV.

Precisa de iPhone com **iOS 26 ou mais novo**. A separação por IA usa a Apple Intelligence (iPhone 15 Pro em diante); nos outros, o app usa regras próprias.

## Instalar

O app não está na App Store. Ele é instalado pelo computador, com um Apple ID gratuito, e precisa ser renovado a cada 7 dias. Os dados são mantidos quando você instala por cima.

1. Baixe o `.ipa` mais recente em [Releases](../../releases).
2. Em um PC com Windows, instale o iTunes e o iCloud **do site da Apple** (não os da Microsoft Store) e o [Sideloadly](https://sideloadly.io).
3. Conecte o iPhone, arraste o `.ipa` para o Sideloadly, digite o seu Apple ID e clique em Start.
4. No iPhone, confie no seu Apple ID e ative o Modo de Desenvolvedor.

O passo a passo completo, com os erros comuns, está em [docs/INSTALAR-NO-IPHONE.md](docs/INSTALAR-NO-IPHONE.md).

> Apagar o app apaga os dados. Ative o backup automático em Ajustes.

## Para quem vai mexer no código

O app é compilado no GitHub Actions: não é preciso ter um Mac.

| Pasta | O que tem |
|---|---|
| `FinancasCore/` | Todas as contas e o interpretador de frases, com testes. Roda no Windows |
| `App/` | Telas em SwiftUI, banco SwiftData, voz, notificações e Face ID |
| `project.yml` | Descrição do projeto. O nome do app fica em `NOME_DO_APP` |
| `scripts/` | Preparar o PC, rodar os testes e baixar o app |
| `docs/` | Instalação, roteiro de testes, decisões e guia do código |

```powershell
powershell -ExecutionPolicy Bypass -File scripts\preparar-pc.ps1   # instala o necessário
powershell -ExecutionPolicy Bypass -File scripts\testar.ps1        # testa as contas no Windows
powershell -ExecutionPolicy Bypass -File scripts\baixar-app.ps1    # baixa o .ipa mais recente
```

Comece por [docs/REVISAO.md](docs/REVISAO.md).
