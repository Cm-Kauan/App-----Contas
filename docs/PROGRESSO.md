# Progresso

Se a sessão cair, leia este arquivo e continue pela seção "Situação".

## Situação

| Fase | Compila e passa nos testes | `.ipa` guardado | Validado no iPhone |
|---|---|---|---|
| 0 a 7 | sim | Releases `fase-0` a `fase-7` | não |
| 8 (acabamento) | sim | Release `fase-8` | não |
| 9 (versão final) | sim | Releases `fase-9` e `ultima` | não |
| 9 (widget experimental) | sim, na branch `widget` | Release `ultima-widget` | não |

**No iPhone (29/12/2026, iOS 27.2.1):** a versão final foi instalada pelo Sideloadly e abriu. Em 30/12/2026, a 1.2 foi instalada por cima, com a renovação automática registrada no Sideloadly. Os outros testes de `docs/TESTES.md` ainda não foram feitos.

**Próximo passo:** testar no iPhone, seguindo `docs/TESTES.md`, e corrigir o que falhar.

### O que cada verificação cobre
- **Testes automáticos:** contas, faturas, parcelas, replicação, backup e interpretador. Não abrem o app.
- **Fotos no simulador do GitHub:** as telas abrem, claras, escuras e com letra grande, e os dados continuam depois de fechar o app.
- **Só o iPhone mostra:** instalação, microfone, transcrição, IA, Face ID, notificações, atalho, arquivos de backup e widget.

### Pendências conhecidas
- **Tela branca ao abrir, só no simulador:** em algumas aberturas direto na aba Mais, a foto aos 5 segundos saiu branca. Em 15 aberturas medidas foi 1 vez, e aos 20 segundos a tela estava normal. Parece lentidão do simulador, mas a causa não foi provada. Em 30/12/2026 aconteceu também no Resumo com letra grande, 1 em 26 fotos. Conferir no teste 0.3.
- O widget depende de o Sideloadly aceitar App Group com Apple ID gratuito. Se não funcionar, basta ignorar a branch: a `main` não depende dela.
- Com o widget, o valor disponível aparece na Tela de Início mesmo com o Face ID do app ativo.

## Decisões

### Regras de dinheiro
- Dinheiro é sempre `Int`, em centavos. `Double` só aparece no desenho dos gráficos.
- **Fatura:** compra no próprio dia do fechamento vai para a fatura seguinte. A compra conta no mês em que a fatura **vence**.
- Mudar o fechamento do cartão não altera compras já lançadas: o mês da primeira fatura fica gravado na compra.
- Compra no crédito sem cartão cadastrado conta como gasto comum, à vista.
- **Limites** somam contas fixas, gastos variáveis e parcelas da categoria.
- **Metas** não entram no disponível do mês; investimentos entram, como na fórmula pedida.
- Entradas lançadas por voz entram como "Recebido".
- Um cartão com compras não pode ser apagado, para não sumir com lançamentos.
- A categoria Outros é fixa: recebe os itens das categorias apagadas.

### Relatórios
- Ideias trazidas do projeto web Gestor-Financias: períodos do calendário, "Para onde foi o dinheiro" e parcelas comprometidas.
- Somam os mesmos `ResumoMes` da tela Resumo, para os números nunca divergirem. Por isso, uma compra no cartão conta no mês da fatura (no Gestor, conta no mês da compra).

### Contas fixas automáticas
- Na primeira abertura de cada mês, as contas fixas do mês anterior são copiadas como pendentes. As entradas continuam manuais, em "Replicar".
- Cada mês é preparado uma vez só, para uma conta apagada não voltar. Se o mês já foi replicado na mão, nada é acrescentado.
- Sem abrir o app no mês novo, a cópia não acontece, e o aviso de vencimento dessas contas também não.

### Backup automático
- Grava ao sair do app, em uma pasta escolhida pela pessoa, fora do app. Um arquivo por dia; ficam os 14 mais recentes.
- Depois de reinstalar ou restaurar, começa um arquivo novo, para não gravar por cima do backup bom.

### Voz
- O app grava um arquivo temporário, transcreve ao tocar em "Terminei" e apaga o áudio. É mais simples e estável que transcrever ao vivo.
- Transcrição: `SpeechTranscriber` (iOS 26, no aparelho). Reserva: `SFSpeechRecognizer`, no aparelho quando há suporte. A tela de revisão diz qual foi usado.
- **A IA nunca decide valores sozinha:** o app compara os valores dela com os que as regras acharam no texto. Se houver diferença, vale o resultado das regras.
- Data, forma de pagamento e parcelas vêm sempre das regras.

### Técnica
- Datas são guardadas como dia do calendário (20260915), sem fuso, para um gasto nunca mudar de mês.
- O app usa Swift no modo 5 e o `FinancasCore` no modo 6. O modo 6 pode encerrar o app em erros de concorrência que só aparecem no aparelho.
- O banco tem esquema versionado (`EsquemaV1`). Toda mudança exige um `EsquemaV2` com migração.
- Nenhuma biblioteca externa.
- Além do pedido: o fluxo "Fotos das telas" abre o app no simulador do GitHub, com dados fictícios, e fotografa as telas. Ajuda a achar erros, mas **não vale como teste no iPhone**.

### Compilação
- Xcode 26.6 fixado, em `macos-26`. Os testes rodam em Linux, porque as máquinas Mac do GitHub costumam ter fila. Quando uma compilação aparece como "cancelada" sem começar, é essa fila: o fluxo "Repetir compilação" tenta de novo sozinho, por até umas 15 horas. Não é preciso enviar outro commit.
- Para atualizar as fotos das telas, envie o código para a branch `fotos`. O resultado sai na Release `fotos`. As fotos do README ficam em `docs/imagens/` e são copiadas de lá à mão.

### PC
- O repositório se chama `App-----Contas` (criado à mão), e não `app-financas`. A pasta local continua `app-financas`.
- O login do GitHub CLI não funcionou. Por isso o `.ipa` é publicado pelo próprio GitHub Actions em Releases, e o script baixa de lá sem login. O envio do código usa o login que o Git já tinha.
- O Sideloadly não assina o instalador. O script baixa de `sideloadly.io` e só abre depois de o Windows Defender aprovar. O pacote do winget é de terceiros e está desatualizado (0.60 contra 0.80 no site).
- O iTunes do winget não trouxe o serviço "Apple Mobile Device"; ele é instalado pelo pacote `Apple.AppleMobileDeviceSupport`.
