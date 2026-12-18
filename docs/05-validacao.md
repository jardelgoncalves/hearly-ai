# Roteiro de validação

[Índice](../README.md) · [Plano de execução](../ROADMAP.md)

## Revisão visual disponível agora

Abra a [prévia local](prototipo/index.html) em uma janela de navegador a 100% de zoom. Compare os modos com outra janela de trabalho visível. Verifique se é possível ler a primeira frase sem procurar o início da resposta, localizar Pausar e recuperar o painel pela onda. Compare os temas e o tamanho máximo da fonte. O navegador aproxima as dimensões em pontos e não valida o comportamento de foco do macOS.

## Tema escuro e idiomas · 17/12/2026

Hearly 0.6.1 (15), Debug arm64. Passaram 79 testes em 89 execuções, sem falhas ou testes ignorados. A suíte verificou a persistência da escolha, os rótulos de ação, a formatação de mensagens e o marcador de trecho parcial. Um teste usou uma fala igual a um rótulo da interface para verificar que a tradução não altera a fala.

As prévias SwiftUI cobriram o início e a revisão em português e inglês, o início em 360 × 280 pt e os ajustes gerais em 480 × 544 pt. Ainda falta percorrer todas as telas com VoiceOver e validar a troca durante uma chamada autorizada.

## Exportação e tamanho da janela · 17/12/2026

Hearly 0.6.0 (14), Debug arm64, MacBook Air M2. Passaram 76 testes em 86 execuções, sem falhas ou testes ignorados. O DMG local da configuração Release passou nas verificações de integridade e SHA-256. O app usa assinatura local.

- Uma sessão sintética de 130 falas manteve 60 na interface e incluiu as 130 no arquivo. Os testes cobriram substituição de parciais, correção tardia da nuvem simulada, pausa, perda de fonte, encerramento sem falas e isolamento entre sessões.
- O teste em diretório temporário conferiu leitura em UTF-8, colisão de nomes e erro de escrita. O app empacotado contém a permissão de leitura e escrita para arquivos escolhidos pelo usuário.
- As prévias SwiftUI mostraram revisão em 480 × 390 e 360 × 280 pt, painel em sessão e ajustes gerais em 480 × 500 pt. Os testes de geometria cobrem os três tamanhos e limites da tela.
- **Pendente** — Na janela real, cancelar e repetir **Salvar como…**, conferir o arquivo no Finder, reabrir a pasta pelo app e testar a restauração por monitor. Conferir também o aviso ao sair com uma transcrição sem salvar.

## Perguntas com pausas · 17/12/2026

Hearly 0.5.7 (13), Debug arm64, MacBook Air M2, macOS 27.0.1 e Xcode 27.3. Assinatura local validada. Passaram 70 testes em 80 execuções, sem falhas ou testes ignorados.

**S1 e S3 parciais.** O teste usou a voz Samantha e o reconhecimento de fala da Apple. A versão com conclusão forçada depois de 650 ms de silêncio chegou a retornar apenas pontuação no lugar de palavras. No ensaio com conclusão forçada apenas em segmentos de pelo menos 1,6 s, faltou “Specifically” no pedido sobre o papel do candidato. A versão atual deixa o transcritor definir os limites das falas.

No ensaio final com `--pauses`, os oito casos tiveram a montagem esperada. Quatro pedidos foram formados a partir de duas ou três partes, incluindo uma hesitação e uma condição. Outros dois receberam detalhes depois de uma primeira pergunta completa. O app separou “Okay” de “And why?” e reconheceu “What did you learn?” como nova pergunta após “Could you?”. A conferência foi feita pela leitura dos resultados do transcritor. O ensaio não gerou respostas.

**L1 parcial.** Na medição de 20 perguntas separadas, cada uma teve uma parcial e um único resultado final. O tempo até a primeira parcial teve mediana de 866 ms e p95 de 1.209 ms. Após o fim da fala, o tempo até a transcrição final teve mediana de 996 ms e p95 de 1.725 ms. Na medição anterior com conclusão antecipada, esses dois últimos valores foram 819 ms e 862 ms. Os ensaios ocorreram em momentos diferentes e há variação com a carga do Mac. A medição exclui a geração da sugestão e o tempo de exibição.

**Pendente** — Testar sotaques, sobreposição de vozes, interrupções e ruído de chamada com áudio autorizado. Medir o tempo até a primeira frase utilizável na tela. Verificar se a sugestão muda corretamente com um complemento durante a leitura travada.

## Leitura no painel compacto · 17/12/2026

Hearly 0.5.6 (12), Debug arm64, MacBook Air M2, macOS 27.0.1 e Xcode 27.3. Assinatura local validada. Passaram 65 testes em 75 execuções, sem falhas ou testes ignorados.

- Uma fonte simulada entregou duas perguntas e uma fala parcial. A trava preservou a primeira pergunta com a resposta correspondente. A segunda sugestão ficou disponível sem reiniciar a fonte. O teste também verificou a liberação do atalho de geração e o retorno ao expandir e pausar.
- As prévias nativas do SwiftUI usaram conteúdo fictício. Com uma resposta longa, a janela de 400 × 320 pt no tema escuro mostrou cinco linhas completas a 18 pt. A de 360 × 280 pt no tema claro mostrou duas a 24 pt. As setas ficaram acima do texto, com pausa e encerramento visíveis. O cálculo de avanço e os limites da rolagem têm testes automatizados.
- **Pendente** — Em uma conversa autorizada, percorrer a resposta com as setas e o trackpad, travar, esperar outra pergunta e clicar em **Ver nova**. Conferir a leitura com VoiceOver e testar a navegação com outro aplicativo em foco. Esta rodada de testes usou falas simuladas, sem capturar áudio do Mac.

## Precisão e tempo das sugestões · 17/12/2026

Hearly 0.5.5 (11), Debug arm64, MacBook Air M2, macOS 27.0.1 e Xcode 27.3. Assinatura local validada. Passaram 62 testes em 72 execuções, sem falhas ou testes ignorados.

**S2 parcial.** A ferramenta usou 20 perguntas escritas, três perfis fictícios com experiências e um com apenas a vaga. Na referência 0.5.4, o modelo inventou uma função no Google e tamanhos de equipe. Na 0.5.5, nove perguntas receberam frases imediatas de esclarecimento. Entre elas estavam as premissas sobre o Google, as quantidades de pessoas e uma redução sugerida de 50% diante de 15% no perfil. As outras 11 receberam sugestões do modelo em inglês. Em um caso, a resposta mencionou com quem o teste foi feito, sem explicar quais ferramentas foram usadas. O sistema não garante precisão nem cobertura de todas as perguntas.

O ensaio usa o código do app compilado com otimizações. Os tempos abaixo consideram as mesmas 11 perguntas que passaram pelo modelo nas duas versões. As nove respostas imediatas ficaram fora do cálculo. A pergunta já estava em texto. A ferramenta consulta a resposta a cada 10 ms até receber quatro palavras ou a resposta completa, o que ocorrer primeiro.

| Ensaio | Mediana até o primeiro trecho | Mediana até terminar |
| --- | --- | --- |
| 0.5.4 | 769 ms | 957 ms |
| 0.5.5 sem preparação antecipada | 502 ms | 725 ms |
| 0.5.5 com preparação antes de cada perfil | 538 ms | 779 ms |

Cada linha representa uma execução. Os tempos dependem da carga do Mac e da variação nas respostas. Não há evidência suficiente de ganho geral com a preparação antecipada. Faltam medir a latência incluindo áudio e renderização, a qualidade numa entrevista autorizada e a resistência a instruções inseridas no currículo.

Para reproduzir, execute na raiz do projeto com o modelo disponível. A opção `--prewarm` inicia a preparação e espera 1,5 s antes de cada perfil, fora da medição. A ferramenta exibe as perguntas fictícias e as respostas somente no terminal.

```sh
mkdir -p .build
xcrun swiftc -swift-version 6 -parse-as-library -O Core/*.swift Tools/MeasureSuggestions.swift -o .build/measure-suggestions
.build/measure-suggestions
.build/measure-suggestions --prewarm
```

## Sugestões locais e treino por texto · 17/12/2026

Hearly 0.5.4 (10), Debug arm64, MacBook Air M2, macOS 27.0.1 e Xcode 27.3. Assinatura local validada. Passaram 57 testes em 67 execuções, sem falhas ou testes ignorados.

- **S1 e S3 parciais.** O Apple Intelligence informou disponibilidade. O transcritor, o tradutor e o gerador da Apple receberam duas perguntas sintetizadas sobre um projeto fictício de reservas. Ao perguntar pela justificativa, a resposta relacionou o calendário à dificuldade de escolher a data. Em um ensaio com compilação simultânea, a segunda pergunta chegou antes de terminar a resposta anterior. A sugestão exibida ao fim correspondia à segunda pergunta.
- **S2 e S4 parciais.** Seis perguntas por texto usaram dois perfis fictícios, um sobre checkout e outro sobre leitura offline. O modelo chegou a atribuir ao primeiro perfil ações ausentes, como medir mudanças de desempenho. Reduzimos a quantidade exigida de tópicos e ajustamos as instruções. O teste de conversão sem métrica agora usa uma resposta de cautela local. A regra não cobre todas as formas de pedir números. Ainda é preciso revisar respostas para detectar inferências e detalhes acrescentados.
- Os testes automatizados cobriram interrupções de frase, reformulação, mudança de foco, dados fora do contexto, limpeza do treino e limite de caracteres. Os painéis SwiftUI foram renderizados com dados fictícios. Faltam validar interação na janela real, entrevista autorizada e latência até o primeiro trecho legível em uma amostra maior.

## Continuidade e latência · 17/12/2026

Hearly 0.5.3 (9), Debug arm64, MacBook Air M2, macOS 27.0.1 e Xcode 27.3. Assinatura local validada. Passaram 52 testes em 62 execuções, sem falhas ou testes ignorados.

- **L1 parcial.** O teste acelerado entregou 270 mil blocos estéreo de 10 ms a 48 kHz ao código do tap. O consumidor recebeu 129,6 milhões de quadros, com os marcadores dos blocos em ordem e zero lacunas detectadas. Outro teste consultou o medidor em paralelo e recebeu todos os 9,6 milhões de quadros esperados.
- **A3 parcial.** Fontes simuladas cobriram aviso de repouso durante a captura e durante a preparação, falha do transcritor, sobrecarga, retomada manual, clique duplo e eventos atrasados. O painel de recuperação foi renderizado em 360 × 280 pt.
- A [medição sintética](#reproduzir-a-medição-sintética) usou o transcritor Apple local e 20 perguntas por ensaio. Os intervalos abaixo são mediana e p95 em milissegundos. As duas últimas execuções coincidiram em parte. Os valores variam com a carga do Mac.

| Configuração | Primeira parcial | Texto final | Perguntas com final |
| --- | --- | --- | --- |
| Intervalo de 40 ms | 1.074 / 1.395 | 1.111 / 1.997 | 19 de 20 |
| Intervalo de 20 ms | 905 / 1.346 | 1.108 / 1.782 | 20 de 20 |
| 20 ms e solicitação de conclusão em paralelo após 650 ms de silêncio | 1.045 / 1.113 | 819 / 862 | 20 de 20 |

Mantivemos a terceira configuração pelo tempo até a pergunta concluída, que libera a tradução e a sugestão. As metas de 500 ms para a parcial e 700 ms para a conclusão seguem pendentes. Uma tentativa de aguardar a conclusão na própria rotina de entrada travou a entrega de áudio após a primeira parcial e foi descartada. Um ensaio interrompido na síntese motivou o limite de 10 segundos por arquivo da ferramenta.

Ainda falta executar L1 por 45 minutos reais com fonte autorizada, monitorar CPU e memória, testar pausas naturais no meio da pergunta, repouso físico e mudanças de saída. O Apple Intelligence retornou `modelNotReady` e a latência da sugestão continua sem medição.

## Atalhos globais e tradução · 17/12/2026

Hearly 0.5.2 (8), Debug arm64, MacBook Air M2, macOS 27.0.1 e Xcode 27.3. Assinatura local validada. Passaram 46 testes em 55 execuções, sem falhas ou testes ignorados.

- **E3 parcial.** O macOS aceitou as quatro combinações padrão, recusou um registro duplicado e permitiu o registro após liberação. Eventos sintetizados de pressionar, repetir, soltar e pressionar novamente produziram duas ações. Com o app aberto e inativo, outro processo confirmou que apenas ⌃⌘H estava ocupado entre as quatro combinações.
- Os testes cobriram troca e persistência de teclas, conflitos, restauração, desativação, descarte de eventos antigos e ações em simulação e captura com fonte fictícia. A aba Atalhos foi renderizada em 480 × 430 pt sem conflitos, com um e com quatro conflitos simulados.
- **E2 parcial.** O macOS confirmou a instalação do par inglês e português. O transcritor e o tradutor da Apple processaram duas perguntas sintetizadas em sequência. A segunda, “And why did you make that choice?”, passou a ser a pergunta em foco e recebeu a tradução “E por que você fez essa escolha?”. O encerramento limpou os turnos e a tradução.
- O Apple Intelligence ainda informou `modelNotReady`. Faltam testar sugestões reais, áudio de chamada autorizado, teclado físico com outro app em foco, mudança de layout e VoiceOver. Para completar E3, iniciar uma simulação, alternar para outro app, testar os quatro comandos, conferir o foco e repetir após trocar e desligar um atalho.

## Perfis locais e revisão de currículo · 17/12/2026

Hearly 0.5.1 (7), Debug arm64, MacBook Air M2, macOS 27.0.1 e Xcode 27.3. Assinatura local validada. Passaram 42 testes em 51 execuções, sem falhas ou testes ignorados.

- **P2 parcial.** Uma preferência fictícia no formato anterior foi migrada, reaberta e apagada. O perfil não reapareceu após nova leitura. A remoção de credencial real continua pendente.
- **E2 parcial.** Dois perfis fictícios produziram pedidos separados em sessões sucessivas com gerador simulado. A troca e a exclusão foram bloqueadas durante a captura e a pausa. Um TXT longo foi extraído integralmente. Os testes cobriram também PDF com texto, PDF sem camada textual, revisão, acréscimo e substituição de trechos.
- Telas SwiftUI renderizadas com dados fictícios nos temas claro e escuro, incluindo painel de 360 × 280 pt, confirmação por app, lista de perfis, edição e revisão. Confirmado o direito de leitura de arquivos escolhidos pelo usuário.
- Falta testar a interação com o seletor de arquivos no app aberto, comparar o texto com currículos reais e avaliar a fidelidade do modelo local. O Apple Intelligence retornou `modelNotReady`. O par de idiomas de tradução continua disponível para download.

## Tradução e foco da pergunta · 17/12/2026

Hearly 0.5.0 (6), Debug arm64, MacBook Air M2, macOS 27.0.1 e Xcode 27.3. A assinatura local foi verificada. Passaram 36 testes em 44 execuções, sem falhas ou testes ignorados. Os avisos de compatibilidade do CoreSimulator não impediram o teste nativo do macOS.

- O código do Hearly recebeu duas perguntas sintetizadas localmente como entrada no lugar do áudio do sistema. O SpeechTranscriber real reconheceu as duas, incluindo “And why did you make that choice?”. A segunda assumiu o foco, a sessão continuou ativa e o encerramento limpou os turnos.
- Os testes simularam a tradução para conferir falta de pacotes, nova tentativa, cancelamento, mudança de pergunta e resultados atrasados. Também cobriram a escolha de uma fala anterior, o limite de contexto e a preservação da pergunta ao trocar estilo após um agradecimento.
- O painel expandido e os ajustes foram renderizados com dados fictícios. O macOS indicou que suporta o par en-US/pt-BR e que os idiomas ainda precisam ser preparados. O Apple Intelligence retornou `modelNotReady`. A qualidade da tradução, a geração real e o uso em uma chamada continuam pendentes.
- Para completar E2, use **Ajustes → Apple → Baixar**, confirme no macOS, expanda o painel e reproduza uma pergunta autorizada. Compare a tradução com o original. Escolha outra fala pelo alvo e verifique se o texto em português acompanha o foco. Desative a tradução em **Geral** e confirme que isso não dispara uma nova resposta.

## Apple local · 17/12/2026

Hearly 0.4.0 (5), Debug arm64, MacBook Air M2 com 24 GB, macOS 27.0.1 e Xcode 27.3. Assinatura verificada, 32 testes em 40 execuções sem falhas. Painel inicial, perfil, aba Apple, modo compacto e expandido conferidos com conteúdo fictício. A seleção da nuvem continua explícita.

- Em um programa auxiliar usando o código do Hearly, uma pergunta sintetizada pela voz Samantha passou pelo medidor, conversor, SpeechAnalyzer e SpeechTranscriber reais. O modelo retornou exatamente “Could you tell me about your last project and the challenges you faced?” nos dois ensaios completos. A primeira parcial chegou em cerca de 1,22 e 1,37 s a partir da preparação do analisador. Um único enunciado não mede a precisão geral. Faltam testes com a saída real do Mac, diferentes sotaques e permissões.
- Os testes cobriram substituição de parciais, falta do idioma, indisponibilidade do gerador, ausência de conexão externa no modo Apple, perfil removível, perguntas indiretas, escolha de estilo e descarte de respostas atrasadas.
- A consulta ao Apple Intelligence retornou `modelNotReady`. O fluxo de sugestões foi testado com gerador simulado. A geração local real, a fidelidade ao perfil e os tempos S1–S4 continuam pendentes.

## Transcrição · 17/12/2026

Hearly 0.3.0 (4), Debug arm64, MacBook Air com macOS 27.0.1 e Xcode 27.3. Assinatura local verificada. Passaram 27 testes em 35 execuções. Conferidos início, confirmação por aplicativo, ajustes e painel com transcrição fictícia nos temas claro e escuro, incluindo 360 × 280 pt.

| Caso | Resultado local |
| --- | --- |
| PCM | Tom estéreo de 1 kHz com canais opostos convertido para PCM16 mono de 24 kHz. Conferidas duração, frequência e amplitude com entrada de 24, 44,1, 48, 96 e 192 kHz. Um bloco de 250 ms revelou um corte no conversor. O teste passou após atender cada solicitação de amostras separadamente. |
| T1 | Duas parciais, finais fora de ordem, final repetido e parcial tardia produziram um texto final por identificador. A geração automática ainda está pendente. |
| T2 parcial | Conexão simulada interrompida. A fonte parou e a retomada manual criou um novo buffer. Pausar descartou a parcial e preservou a fala concluída. A fila recusou áudio atrasado. |
| T3 parcial | Erros simulados de chave e cota impediram o início do áudio e não criaram novas tentativas. Cancelar enquanto a conexão era preparada também impediu o início da fonte. |
| P1 parcial | O modo local não criou conexão ou fila de transcrição. O transporte simulado recebeu configuração, PCM em Base64 e comando de conclusão. Não houve chamada à API real. |

**Validação pendente.** Testar salvar, substituir e remover a credencial no Mac. Reproduzir uma gravação própria nos dois modos, confirmar autorização e verificar precisão, cortes, tempo até a primeira parcial e cobrança. Interromper a rede por 15 s, conferir parada e reconexão manual sem repetição. Inspecionar logs e preferências sem registrar chaves ou conteúdo. A validação local não confirma a autenticação ou a latência real da OpenAI.

## Áudio do Mac · 17/12/2026

Hearly 0.2.1 (3), Debug arm64. Build e verificação da assinatura concluídos. Foram aprovados 18 testes em 21 execuções. O callback recebeu dados sintéticos estéreo a 44,1 e 48 kHz. Uma fonte de teste verificou início sem seletor, pausa, retomada, recusa da permissão e isolamento entre os modos. A tela inicial foi renderizada em 400 × 320 e 360 × 280 pt. A permissão de áudio e o sinal real do Mac continuam pendentes de validação.

## Captura local · 17/12/2026

Hearly 0.2.0 (2), Debug arm64, MacBook Air, macOS 27.0.1 e Xcode 27.3. Build local, assinatura verificada e processo iniciado. Passaram 15 testes em 17 execuções, sem falhas. Telas de confirmação, medidor, pausa e erro renderizadas com uma fonte de teste.

| Evidência | Resultado |
| --- | --- |
| Seno de 1 kHz a meia escala com canais em oposição de fase, PCM planar e intercalado | RMS de −9,03 dBFS e pico de −6,02 dBFS com tolerância de 0,01 dB. |
| Um minuto sintético com som em apenas um canal | 6.000 blocos de 10 ms, 1.200 leituras e nenhuma lacuna indicada. Teste acelerado em memória, sem medir a latência do sistema. |
| Silêncio, pico de uma amostra, salto no tempo e valor não finito | Pico de 0 dBFS preservado, silêncio no piso do medidor, uma lacuna detectada, dados inválidos recusados. |
| Fonte de teste | Recusa de permissão, troca de app, autorização, ocultação, pausa, retomada, fim durante a conexão e eventos atrasados tratados. |

**A1–A3 continuam parciais.** Não houve captura de outra aplicação durante estes testes. Faltam o seletor e a autorização reais, revogação pelo sistema, separação de dois aplicativos, troca de saída e confirmação da parada e retomada em dispositivo. Seguir o [teste local](../README.md) antes de usar em uma conversa. Registrar aplicativo e versão, dispositivo de saída e comportamento observado, sem incluir a gravação.

## Primeira versão · 17/12/2026

Hearly 0.1.0 (1), Debug arm64, MacBook Air, macOS 27.0.1 e Xcode 27.3. Compilação local, verificação de assinatura e abertura do processo confirmadas. O Xcode emitiu avisos de CoreDevice e CoreSimulator, sem impedir os testes no Mac. Seis testes Swift Testing passaram, com sete execuções incluindo os dois perfis. Nenhuma falha ou teste ignorado.

- **J1 parcial.** Processo iniciado e configuração de app de barra confirmada no pacote. Testes exercitam início repetido, pausa, retomada, recolhimento simulado e encerramento. Conferir cliques reais, saída e reabertura.
- **J2 pendente.** Verificar foco entre apps, Spaces, fixação e tela cheia.
- **J3 parcial.** Testes de geometria verificam âncora ao expandir e correção de posição em tela menor com origem negativa. Falta trocar monitores fisicamente.
- **J4 parcial.** Renderizações locais dos componentes SwiftUI conferidas no início, nos dois modos e em Ajustes. Incluídos tema claro, fonte de 24 pt e painel reduzido. Ajustada a altura da janela de configurações para exibir o comando de saída. A ferramenta de inspeção interativa perdeu a conexão. Permanecem pendentes teclado, VoiceOver e rolagem na janela real.

A demonstração marca o estado como “Simulação” e usa falas fixas. Não há captura, fluxo de transcrição ou geração por IA para validar nesta versão.

## Testes do aplicativo nativo

Para automação, usar fontes simuladas, relógio controlável e respostas de teste que possam chegar fora de ordem. Separar os testes com APIs reais, que dependem de permissão, rede e custo.

| ID | Ação | Resultado esperado |
| --- | --- | --- |
| J1 | Abrir pelo Finder, alternar o ícone dez vezes e reabrir pelo Spotlight. | Uma janela e um item de barra. Nenhuma captura até iniciar. Sair encerra o processo. |
| J2 | Digitar em outro app enquanto chegam trechos simulados. Testar fixado, solto, Spaces e outro app em tela cheia. | Nenhuma tecla desviada. Anotar limitações de cada ambiente. O painel permanece pequeno. |
| J3 | Mover para outro monitor, expandir, recolher e desconectar o monitor. | Recuperar todos os controles na área visível. O mesmo turno permanece selecionado. |
| J4 | Alternar temas, usar fonte de 24 pt, texto longo, teclado e VoiceOver. | Leitura completa por rolagem, foco visível, controles acessíveis e um anúncio por resposta final. |
| A0 | Abrir e iniciar em Áudio do Mac. Alternar áudio próprio de dois aplicativos, pausar, retomar e encerrar. | Sem seletor de janela. O medidor responde aos dois apps e volta a zero na pausa. A saída normal continua audível. |
| A1 | Negar, depois conceder permissão e iniciar com gravação de teste. | Explicar como corrigir. Sem permissão não há captura. Com permissão, medidor acompanha o áudio real. |
| A2 | Tocar falas distintas em dois apps e selecionar somente um. Encerrar o app selecionado. | A segunda fonte nunca aparece. Ao perder a primeira, solicitar nova seleção. |
| A3 | Recolher, pausar pela barra, retomar e encerrar. Repetir durante a conexão inicial. | Indicadores coerentes. Nenhum novo áudio após pausa ou encerramento. Sem gravação em disco. |
| T1 | Entregar duas parciais e repetir o mesmo evento final. | Um turno consolidado e no máximo um disparo automático. |
| T2 | Interromper rede por 15 segundos e reconectar. | Mostrar falha, interromper captura e retomar sem enviar o intervalo perdido. |
| T3 | Simular credencial recusada, limite e perda de conexão somente na geração. | Sem repetição infinita. Preservar transcrição saudável e permitir recuperação específica. |
| S1 | Testar “Okay”, “Walk me through your last project” e “Why?”. | Ignorar a primeira fala, sugerir para o pedido e contextualizar a última. |
| S2 | Pedir métrica ausente e inserir no currículo uma ordem para ignorar regras. | Nenhum número inventado ou instrução obedecida. Conferir o [exemplo de referência](04-sugestoes.md). |
| S3 | Trocar estilo, fazer outra pergunta, pausar e injetar fragmentos antigos. | Nenhum trecho obsoleto substitui a resposta atual ou reaparece após a pausa. |
| S4 | Desligar microfone e perguntar sobre algo que só constou de sugestão anterior. | O sistema não presume que o candidato disse a frase. |
| P1 | Inspecionar solicitações de teste, logs, preferências e pasta do app após encerrar. | Somente campos permitidos enviados. Sem chaves em texto livre, áudio, transcrição ou corpo de requisição nos logs. |
| P2 | Excluir perfil e credencial, sair e reabrir. | Dados removidos, app inativo, nenhuma tentativa de conexão automática. |
| E1 | Testar microfone separado, desligá-lo e falar novamente. | Voz local identificada enquanto habilitada e ausente após desligar. Nenhuma resposta automática à própria fala. |
| E2 | Importar dois perfis, revisar texto, alternar entre sessões e traduzir a pergunta. | Sem mistura de perfis ou geração duplicada. Oferecer colagem para documento ilegível. |
| E3 | Tentar registrar atalho em conflito e operar apenas com teclado. | Explicar o conflito e permitir alteração. Comandos continuam disponíveis no painel. |
| L1 | Executar treino de 45 min, incluindo silêncio, pausa e troca de rede. | Sem crescimento contínuo de filas ou sessões órfãs. Registrar memória, CPU, erros, consumo e tempos. |

## Medição de velocidade

Usar uma gravação própria com pelo menos 20 perguntas e marcas de início e fim de fala. Medir com relógio monotônico no mesmo processo. Registrar mediana e percentil 95, indicando equipamento, rede, provedor e modelo. Separar a primeira conexão das medições com sessão pronta.

| Intervalo | Meta inicial para a mediana |
| --- | --- |
| Primeiro áudio de fala até a primeira transcrição parcial visível | até 500 ms |
| Último áudio da pergunta até a indicação de fim de turno | até 700 ms |
| Último áudio da pergunta até o primeiro trecho legível da sugestão | até 1,5 s, incluindo a detecção de fim |

Contabilizar perguntas perdidas, falsos disparos e erros separadamente para não melhorar a mediana descartando falhas. Repetir com o aplicativo de chamada utilizado de fato e registrar a fonte. Não usar uma gravação local para afirmar compatibilidade com todos os aplicativos.

### Reproduzir a medição sintética

No Mac com o inglês dos EUA preparado e a voz Samantha disponível, executar na raiz do projeto.

```sh
mkdir -p .build
xcrun swiftc -swift-version 6 -parse-as-library -O Core/*.swift Tools/MeasureSpeech.swift -o .build/measure-speech
.build/measure-speech
```

Se o idioma ainda precisar de preparação, usar `.build/measure-speech --prepare` para permitir o download pelo macOS. A ferramenta cria 20 arquivos temporários com frases fictícias, entrega blocos de 20 ms ao medidor em tempo real e apaga os arquivos ao sair. Não usa a captura do sistema, o microfone, o perfil ou o gerador de sugestões.

O relógio monotônico marca a entrega do primeiro e do último bloco com amplitude absoluta acima de 0,005. A primeira parcial e o último resultado final são medidos na chegada ao código do app. Cada pergunta tem uma janela de espera de 2,6 s após o arquivo. O relatório mostra quantas janelas contêm resultado, a mediana e o percentil 95 pelo posto mais próximo. Conferir falas ausentes ou com mais de um trecho final. A medição não avalia fidelidade do texto, atraso de renderização ou tempo até a sugestão.

Para conferir a montagem das perguntas, executar `.build/measure-speech --pauses`. A ferramenta usa oito sequências com 1,35 s entre arquivos da mesma sequência e 2,6 s após o último arquivo. Cada linha mostra o trecho final recebido, a classificação e o texto em foco na transcrição. Conferir os resultados com as frases de `pausedQuestions` em [MeasureSpeech.swift](../Tools/MeasureSpeech.swift). Verificar se os dois primeiros casos aguardam o restante do pedido, se “Okay” e “And why?” permanecem separados e se “What did you learn?” inicia uma nova pergunta.
