# Progresso

Se a sessão cair, leia este arquivo e continue pela seção "Situação".

## Situação

| Fase | Código | Compila no GitHub | Validado no iPhone |
|---|---|---|---|
| 0 a 8 | escrito, em commits locais | aguardando o repositório | não |
| 9 (widget) | não começou | — | — |

**Próximo passo:** com o repositório criado, publicar uma fase por vez e criar as tags.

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

### PC
- O repositório se chama `App-----Contas` (criado à mão), e não `app-financas`. A pasta local continua `app-financas`.
- O login do GitHub CLI não funcionou. Por isso o `.ipa` é publicado pelo próprio GitHub Actions em Releases, e o script baixa de lá sem login. O envio do código usa o login que o Git já tinha.
- O Sideloadly não assina o instalador. O script baixa de `sideloadly.io` e só abre depois de o Windows Defender aprovar. O pacote do winget é de terceiros e está desatualizado (0.60 contra 0.80 no site).
- O iTunes do winget não trouxe o serviço "Apple Mobile Device"; ele é instalado pelo pacote `Apple.AppleMobileDeviceSupport`.
