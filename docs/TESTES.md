# O que testar no iPhone

Em ordem, do essencial aos extras. Se algo falhar, anote o número do teste. Os `.ipa` de cada fase ficam nas
Releases do GitHub: instalar uma fase anterior ajuda a descobrir onde o erro começou.

> Use valores fictícios até o teste 3 (backup) passar.

## 0. Instalação (fase 0)
- [x] 0.1 O Sideloadly instala o `.ipa` e o app abre.
- [ ] 0.2 O nome "Meu Financeiro" e o ícone aparecem certos.
- [ ] 0.3 Feche e abra o app 5 vezes: o Resumo aparece em poucos segundos, sem ficar em uma tela branca.

## 1. Contas (fase 1)
As contas são testadas automaticamente a cada compilação. No iPhone, confira pelo item 4.1.

## 2. Lançamentos (fase 2)
- [ ] 2.1 Adicione uma entrada de R$ 3.314,00. O valor se forma pelos centavos enquanto você digita.
- [ ] 2.2 Toque em "A receber": muda para "Recebido" e o rodapé acompanha.
- [ ] 2.3 Adicione uma conta fixa de R$ 756,90 com vencimento no dia 31. Veja a data em um mês de 30 dias.
- [ ] 2.4 Adicione um gasto de R$ 2.060,60. Abra e feche o "Resumo por categoria".
- [ ] 2.5 Edite, busque e apague um item (deslize para a esquerda).
- [ ] 2.6 Troque de mês e de ano. Cada mês mostra só os seus itens.
- [ ] 2.7 **Feche o app por completo e abra de novo: os dados continuam.**
- [ ] 2.8 Crie uma categoria, use em um gasto e apague a categoria: o gasto passa para Outros.

## 3. Backup (fase 3) — importante
- [ ] 3.1 Ajustes > Exportar backup. Salve no app Arquivos.
- [ ] 3.2 Apague um item, restaure o backup e confira o resumo antes de confirmar. O item volta.
- [ ] 3.3 Tente restaurar um arquivo que não é backup: aparece uma explicação e nada muda.
- [ ] 3.4 Exporte o CSV e abra no Excel ou no Google Planilhas.
- [ ] 3.5 **Instale o `.ipa` por cima, sem apagar o app: os dados continuam.**

- [ ] 3.6 Em Ajustes, ative o backup automático e escolha uma pasta no iCloud Drive. Lance um gasto, saia do app e veja o arquivo `backup-automatico-...` na pasta.
- [ ] 3.7 Restaure esse arquivo em Ajustes > Restaurar backup.
- [ ] 3.8 Depois de instalar por cima, lance algo e saia do app: a hora do "Último" muda. Se aparecer erro, escolha a pasta de novo.

## 4. Resumo (fase 4)
- [ ] 4.1 Só com os valores dos testes 2.1, 2.3 e 2.4, o disponível é **R$ 496,50** e as saídas são **R$ 2.817,50**.
- [ ] 4.2 Com gastos no mês anterior, aparece a comparação. Sem gastos, não aparece porcentagem.
- [ ] 4.3 Arraste o dedo no gráfico "Evolução do mês".
- [ ] 4.4 Replique o mês, desmarque um item e confirme. Replique de novo: nada se repete.

- [ ] 4.5 Na virada do mês, abra o app: as contas fixas aparecem como pendentes. Apague uma, feche e abra: ela não volta.

- [ ] 4.6 Em Mais > Relatórios, troque entre mês, trimestre, semestre e ano. O relatório de um mês tem os mesmos totais do Resumo.
- [ ] 4.7 Toque em uma categoria: a soma dos lançamentos é igual ao total dela.

## 5. Cartão e planejamento (fase 5)
- [ ] 5.1 Em Mais > Cartões, cadastre um cartão.
- [ ] 5.2 Compre R$ 100,00 em 3 vezes: 33,34 + 33,33 + 33,33, em três faturas seguidas.
- [ ] 5.2b Em Cartões, "Já comprometido nas próximas faturas" mostra as parcelas seguintes.
- [ ] 5.3 A compra não aparece em Gastos variáveis, só na fatura.
- [ ] 5.4 Defina um limite e passe de 80% e de 100%: o aviso aparece no Resumo.
- [ ] 5.5 Crie uma meta e confira quanto guardar por mês. Registre um aporte.

## 6. Voz (fase 6) — função principal
- [ ] 6.1 Toque no microfone, permita o uso e diga: "Hoje eu gastei 50 reais no mercado, recebi um freelance de 80 reais e cortei o cabelo, 35 reais". Toque em **Terminei**.
- [ ] 6.2 Aparece "Entendi 3 lançamentos", com saldo do lote de **−R$ 5,00**.
- [ ] 6.3 Edite um item, remova outro e adicione mais um.
- [ ] 6.4 Toque em Cancelar: nada foi salvo. Repita e toque em **Lançar itens**: agora aparecem.
- [ ] 6.5 Leia a nota abaixo dos itens: ela diz se a transcrição foi no aparelho e se a IA foi usada.
- [ ] 6.6 Teste no modo avião, depois da primeira transcrição.
- [ ] 6.7 Teste com a Apple Intelligence desligada: continua funcionando, pelas regras.
- [ ] 6.8 Escreva a frase no campo, em vez de falar.
- [ ] 6.9 Receba uma ligação enquanto grava: o app não trava.

## 7. Tarefas, avisos e Face ID (fase 7)
- [ ] 7.1 Crie uma tarefa com lembrete para daqui a 2 minutos e bloqueie o iPhone. O lembrete chega.
- [ ] 7.2 O sino mostra contas dos próximos 7 dias e atrasadas.
- [ ] 7.3 Ative "Avisar no dia do vencimento" no sino.
- [ ] 7.4 Ajustes > Bloquear com Face ID. Saia do app e volte: ele pede o rosto.
- [ ] 7.5 Cubra a câmera: a senha do iPhone também funciona.
- [ ] 7.6 Na troca de apps, o conteúdo fica escondido, mesmo com um formulário aberto.

## 8. Acabamento (fase 8)
- [ ] 8.1 Use o modo escuro e veja todas as telas.
- [ ] 8.2 Aumente a letra em Ajustes do iPhone > Acessibilidade > Tela e Tamanho do Texto. Nada fica cortado.
- [ ] 8.3 Ligue o VoiceOver e adicione um gasto.
- [ ] 8.4 No app Atalhos, rode "Falar lançamento". O app abre já gravando. Dá para colocar no Botão de Ação.
- [ ] 8.5 Com o Face ID ativo, o atalho só grava depois de desbloquear.

## 9. Widget (fase 9) — experimental, por último
É outro arquivo. Faça um backup antes e instale por cima:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\baixar-app.ps1 -Widget
```

- [ ] 9.1 O Sideloadly instala sem erro. Se reclamar de "App Group" ou de extensão, pare aqui: o widget não funciona com a sua conta.
- [ ] 9.2 Abra o app uma vez e adicione o widget "Disponível do mês" à Tela de Início.
- [ ] 9.3 O valor é igual ao do Resumo e muda quando você lança um gasto.
- [ ] 9.4 Se o widget só mostrar "Abra o app para atualizar", o compartilhamento não foi permitido.

Para voltar à versão normal, rode `baixar-app.ps1` sem `-Widget` e instale por cima. Os dados continuam.
