# Arquitetura e privacidade

[Índice](../README.md) · [Contrato de sugestões](04-sugestoes.md) · [Validação](05-validacao.md)

## Captura em 0.4.0

O padrão **Áudio do Mac** em `Core/SystemAudio.swift` usa um [tap estéreo global do Core Audio](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps). A descrição da permissão fica em `Info.plist`. O tap e o dispositivo agregado são privados, criados após a ação explícita de iniciar. O app não altera o volume nem silencia a reprodução. Ao pausar ou encerrar, libera o callback, o dispositivo e o tap. Retomar cria um fluxo novo.

O callback lê os canais PCM em memória usando a taxa informada pelo tap. O medidor é o mesmo usado no modo por aplicativo. A leitura do nível pela interface usa um bloqueio separado. Se a interface estiver lendo, o callback pode omitir a publicação do nível depois de entregar o áudio ao transcritor.

Em `SpeechBuffer`, o único consumidor troca o bloco de escrita antes de retirar o bloco anterior. Assim, o produtor pode continuar entregando áudio enquanto o conversor lê. A fila sinaliza sobrecarga se uma disputa persistir, se o bloco ultrapassar um segundo ou se o material estiver vencido. O medidor isolado dispensa essa fila.

### Modo opcional por aplicativo

O [seletor do ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit/sccontentsharingpicker) está limitado a uma aplicação. O alvo do projeto continua em macOS 15.0. A captura usa [includedApplications](https://developer.apple.com/documentation/screencapturekit/sccontentfilter/includedapplications) a partir do macOS 15.2 para validar a seleção. No macOS 15.0 e 15.1, o modo global e a simulação continuam disponíveis. Filtros ambíguos, de tela inteira ou do próprio Hearly são recusados.

- `Hearly/ApplicationAudio.swift` mantém o filtro escolhido, observa o término da aplicação e registra apenas a saída `.audio` de `SCStream`. Solicita estéreo a 48 kHz, exclui o próprio processo e deixa o microfone desligado. O macOS pode mostrar o indicador de compartilhamento. Não há saída de vídeo nem gravador.
- `Core/AudioMeter.swift` lê PCM Float32 em fila serial e usa Accelerate para somar energia e encontrar o pico absoluto. Não mistura os canais antes da medição. Combina blocos inteiros até completar pelo menos 50 ms. O medidor usa dBFS com piso de −120 dB e marca saltos de mais de 5 ms entre o fim esperado e o início do bloco seguinte. Essa contagem não identifica sozinha a causa da lacuna.
- `Core/AudioMonitor.swift` coordena indicadores, fonte, relógio e transcrição. Pausar invalida a geração atual e interrompe o fluxo. Retomar abre outro fluxo para o mesmo filtro. Se o sistema não aceitar o filtro anterior, o usuário precisa escolher novamente. Encerrar aguarda o início pendente e a parada antes de liberar outra sessão.
- `Hearly/AudioPanel.swift` distingue silêncio, ausência de amostras e picos próximos ao limite. Não aplica ganho, normalização ou supressão de ruído.

## Exportação local

`Core/TranscriptExport.swift` reúne as falas em UTF-8. `Hearly/TranscriptReview.swift` oferece a pasta `Hearly/Transcrições` em Application Support do contêiner ou o seletor do sistema com acesso de leitura e escrita para arquivos escolhidos. O caminho do destino personalizado não é salvo. A revisão bloqueia outra captura até salvar ou descartar.

## Caminho nativo no macOS 26 ou posterior

- Em **Apple · Local**, `Core/AppleSpeech.swift` consulta o modelo de inglês dos EUA do [SpeechAnalyzer](https://developer.apple.com/videos/play/wwdc2025/277/). O AssetInventory prepara o idioma antes de iniciar a fonte. A preparação pode exigir rede. O áudio não passa pelo WebSocket ou por um provedor externo.
- `Core/SpeechAudio.swift` converte o PCM para o formato indicado pelo analisador. O conversor trabalha independentemente do painel, com intervalo alvo de 20 ms e limite de 48 blocos na entrada do analisador. Se a fonte interrompe a entrega de amostras, o conversor fornece uma cauda curta de silêncio.
- O SpeechAnalyzer define as fronteiras da fala. Antecipar a conclusão a cada 650 ms de silêncio fez o transcritor omitir palavras em perguntas com pausas. O app continua entregando inclusive falas baixas. Se a fonte parar de fornecer blocos, o preenchimento com silêncio começa após 100 ms e cessa 2,5 s após o último bloco.
- `Core/Transcript.swift` mede o intervalo do fim do trecho anterior até a primeira parcial do próximo ou até o resultado final, se não houver parcial. Uma junção recebe um identificador novo, invalidando traduções e sugestões da versão anterior. A leitura travada preserva a cópia escolhida.
- Uma falha recuperável do transcritor ou uma sobrecarga interrompe a captura. O app mantém a fonte e as falas concluídas na memória até a retomada manual ou o encerramento. A retomada cria uma nova fila. Perder a fonte ou a permissão exige nova preparação.
- Ao receber o aviso de repouso do macOS, o app pausa a captura ou cancela a conexão em preparação. Não há retomada automática ao despertar.
- Resultados provisórios substituem a hipótese anterior. Cada resultado final recebe o lugar da hipótese correspondente. Pausa e encerramento cancelam as tarefas e invalidam eventos atrasados.
- `Core/InterviewCoach.swift` usa apenas o modelo local [SystemLanguageModel](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel). Uma sessão de geração recebe um perfil limitado e até seis falas finais. As respostas anteriores não entram como experiência confirmada. A indisponibilidade do modelo ou falha de geração mantém a transcrição. O perfil salvo permanece nas preferências locais até ser apagado, sem criptografia adicional do app.
- A seleção de modo é exclusiva. **Só medidor** não acumula áudio para transcrição. A chave da OpenAI é consultada apenas no modo de nuvem confirmado. Não existe troca automática do modo nativo para o externo.

### Perfis e importação

`Core/InterviewProfiles.swift` armazena os perfis e o identificador selecionado em uma entrada das preferências locais. Migra a entrada individual antiga apenas quando a coleção ainda não existe. A exclusão do último perfil remove a coleção. Os dados salvos não têm criptografia adicional do aplicativo.

O editor usa o seletor do macOS com acesso de leitura aos arquivos escolhidos. PDFKit extrai a camada textual e o leitor de TXT detecta a codificação. A revisão fica na memória. O Hearly não persiste a URL, o arquivo original ou o texto recusado. Na captura Apple, o gerador recebe somente a vaga, o nível e os fatos do perfil ativo. Ao encerrar, remove a cópia usada durante a sessão.

### Pergunta e tradução

O foco é uma fala final identificada pelo próprio turno. O contexto da sugestão termina nessa fala, mesmo quando o usuário seleciona uma pergunta anterior. Troca de estilo preserva o foco. Uma pergunta nova identificada pelo detector assume o lugar da anterior.

Em `Core/QuestionTranslation.swift`, a [TranslationSession da Apple](https://developer.apple.com/documentation/translation/translationsession) traduz somente o texto em foco de en-US para pt-BR. O perfil e as sugestões não entram na tradução. O modo usa idiomas instalados e prefere baixa latência a partir do macOS 26.4. O download é solicitado em Ajustes pelo usuário. Cada mudança de foco invalida resultados antigos. Pausar, encerrar, voltar ao painel compacto ou desativar a tradução descarta o texto traduzido. A tradução não entra no histórico do gerador.

### Treino por texto

Ao abrir o treino ou iniciar a escuta local, o app pode [preparar a sessão da Apple antecipadamente](https://developer.apple.com/documentation/foundationmodels/languagemodelsession/prewarm%28promptprefix%3A%29). Essa preparação contém somente instruções. A sessão é usada uma única vez se o estilo e as instruções coincidirem, e liberada ao pausar ou encerrar. Se o detector de idioma identificar uma resposta em português, o gerador faz no máximo mais uma tentativa local em inglês.

`Core/TextPractice.swift` cria uma conversa temporária com seu próprio `InterviewCoach` e até seis perguntas. A janela usa o perfil indicado e começa com o estilo Curta. O envio é manual. Ao fechar, limpar, mudar de perfil ou iniciar a captura, o treino descarta os dados e invalida respostas atrasadas. O teste dispensa fonte de áudio, tradução e credenciais externas.

## Caminho opcional pela OpenAI

O modo local não lê credenciais e não abre conexão. Ao confirmar **Enviar e transcrever**, o app consulta a chave nas Chaves do macOS e usa o [protocolo de transcrição em tempo real](https://developers.openai.com/api/docs/guides/realtime-transcription) da OpenAI. O endpoint é `wss://api.openai.com/v1/realtime?intent=transcription`, sem seleção de região. A conexão usa autenticação Bearer, configuração efêmera e aguarda `session.updated` antes de iniciar a fonte. O áudio segue sem currículo, nome de app ou perfil.

- `Core/SpeechAudio.swift` usa uma fila em memória limitada a um segundo. Faz a mistura mono com proteção para canais quase invertidos e converte para PCM16 a 24 kHz fora da fila de captura. O detector local de energia usa limiar aproximado de −54 dBFS, preserva 200 ms anteriores à fala e pede consolidação após 600 ms de pausa ou 20 s de áudio. Ruído contínuo e fala baixa podem afetar esses limites. Eles ainda precisam de calibração.
- `Core/RealtimeClient.swift` envia áudio em Base64 e solicita a conclusão dos turnos. O modelo é `gpt-live-transcribe` com inglês e atraso baixo. A conexão tem limite inicial de 12 s e verificação periódica. Perda de rede ou atraso excessivo interrompe a captura. Não há retransmissão automática.
- `Core/Transcript.swift` junta parciais pelo identificador da fala e substitui o texto pelo resultado final. Mantém a sessão em memória e expõe os 60 turnos recentes ao painel. A pausa descarta turnos pendentes e mantém as conclusões. Retomar cria outra conexão e uma fila vazia. Ao encerrar, o app prepara o texto para revisão e limpa os turnos.
- `Core/APIKeyStore.swift` gerencia a chave pessoal no Keychain, sem sincronização. O campo protegido não exibe a chave salva. O app não registra mensagens brutas do provedor.

Em 17/12/2026, o [preço de referência do modelo](https://developers.openai.com/api/docs/models/gpt-live-transcribe) é US$ 0,017 por minuto de áudio. Uma hora contínua enviada equivale a US$ 1,02. A [política da API](https://developers.openai.com/api/docs/guides/your-data/) lista para `/v1/realtime` retenção padrão de até 30 dias em registros de monitoramento de abuso, sem estado persistente de aplicação. A limpeza no Hearly não remove dados do provedor.

## Arquitetura de referência

Projeto macOS em Swift e SwiftUI, com AppKit para o ciclo de janelas. Alvo inicial macOS 15 ou superior, a validar no Mac de desenvolvimento e na versão mínima antes de afirmar compatibilidade. Aplicativo local de uso pessoal, sem servidor próprio ou conta Hearly. Priorizar frameworks da Apple e concorrência estruturada. Os nomes abaixo descrevem responsabilidades futuras.

| Parte | Responsabilidade |
| --- | --- |
| App / StatusItemController | Reter um único item de barra e encaminhar cliques e comandos. |
| App / PanelController | Criar uma única janela de sessão, restaurar posição e modo, tratar reabertura e monitores. |
| Features / SessionStore | Expor o estado observável na MainActor e receber intenções do painel e da barra. |
| Core / SessionCoordinator | Serializar transições em um actor. Ser dono das tarefas, dos identificadores e do cancelamento. |
| Core / AudioSource | Emitir amostras com origem, formato e instante monotônico. Não conhecer transcrição ou UI. |
| Core / Transcriber | Adaptar o fluxo de áudio e produzir eventos parciais e finais por turno. |
| Core / SuggestionProvider | Receber um contexto limitado e emitir trechos da resposta para a solicitação atual. |
| Storage | Separar preferências, perfil e credencial. Não criar banco de conversas no MVP. |

Injetar simuladores determinísticos na primeira etapa. Criar protocolos somente nas fronteiras que precisam alternar entre simulação e implementação real. O HTML da prévia não entra no binário.

## Integração nativa

- Criar um [NSStatusItem](https://developer.apple.com/documentation/appkit/nsstatusitem) com imagem template e ação própria no botão. Separar clique principal do menu contextual. Conservar uma referência pelo ciclo do app. A [barra de status](https://developer.apple.com/documentation/appkit/nsstatusbar) pode perder espaço. Tratar a reabertura do aplicativo mesmo quando o botão não está visível.
- Avaliar [LSUIElement](https://developer.apple.com/documentation/bundleresources/information-property-list/lsuielement) para omitir o Dock. O comando de saída precisa continuar disponível com o painel aberto e no menu contextual. Fechar a última janela não termina o processo.
- Hospedar SwiftUI em [NSPanel](https://developer.apple.com/documentation/appkit/nspanel) com [nonactivatingPanel](https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.struct/nonactivatingpanel) na sessão. Usar nível flutuante quando fixado e desabilitar ocultação na troca de app enquanto fixado. Exibir sem ativar o processo desnecessariamente. Reservar uma janela comum para edição de perfis e credenciais. Validar foco por teclado e VoiceOver.
- Calcular a primeira origem com o retângulo do botão em coordenadas de tela e limitar o frame à área visível do monitor. Testar a interação com Spaces e tela cheia de outro app antes de habilitar comportamento entre espaços. Uma janela flutuante pode aparecer em compartilhamentos de tela.

### Atalhos globais

`Core/Shortcuts.swift` guarda as preferências em `UserDefaults` e testa cada nova combinação antes de liberar a anterior. `HearlyModel` determina os comandos aplicáveis a cada fase e verifica o estado novamente ao executar a ação. O registro persistente fora da sessão se limita ao painel. O app libera os registros ao sair e recalcula as teclas quando o layout muda.

`Hearly/GlobalShortcuts.swift` consulta `CopySymbolicHotKeys` e usa `RegisterEventHotKey` em modo exclusivo. O manipulador recebe identificadores de atalhos registrados, ignora repetições até a soltura e dispensa o monitoramento geral do teclado. A validação cobre duplicatas internas, combinações do sistema identificadas e conflitos de registro. Atalhos locais de outros aplicativos podem coincidir sem que o sistema indique conflito.

## Fluxo e cancelamento

```mermaid
flowchart LR
  A[Áudio da fonte escolhida] --> B[Fila curta em memória]
  B --> C[Transcrição]
  C -->|parcial| P[Painel]
  C -->|final| D[Identificar pergunta]
  D --> E[Contexto limitado]
  F[Perfil selecionado] --> E
  E --> G[Geração em fluxo]
  G --> P
```

A sessão segue o ciclo `idle → preparing → listening ⇄ paused → idle`. Retomar passa novamente por `preparing`. Falhas bloqueantes levam a `blocked`, com saída para nova tentativa ou `idle`. Encerrar funciona em qualquer estado. Visibilidade, tamanho do painel e progresso da sugestão são independentes da captura.

1. Ao iniciar, criar um identificador de sessão e uma geração de captura. Ao pausar, retomar ou encerrar, invalidar a geração anterior antes de liberar recursos. Cancelar e aguardar o fechamento das tarefas e fontes. Evitar duas inicializações por clique duplo.
2. Na primeira prova nativa, testar [ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-in-macos) com filtro da fonte escolhida, `capturesAudio` ativado, [exclusão do áudio do próprio processo](https://developer.apple.com/documentation/screencapturekit/scstreamconfiguration/excludescurrentprocessaudio) e somente saída de áudio consumida. Não armazenar quadros de tela. Confirmar permissões reais no alvo. Se o filtro não isolar a fonte prometida, bloquear essa opção e avaliar outra API antes de disponibilizá-la.
3. Retirar processamento pesado da fila de captura. Converter o formato de áudio de acordo com o provedor. Limitar a fila a aproximadamente um segundo como ponto de partida. Em sobrecarga, sinalizar a lacuna e descartar material vencido. Nunca reproduzir um acúmulo de áudio depois de reconectar.
4. Consolidar eventos por identificador de turno e origem. Atualizar a fala parcial no lugar. Escolher um único responsável por marcar fim da fala, local ou no provedor. Não gerar duas vezes pelo mesmo turno final. Em uma próxima versão, manter o microfone em canal separado.
5. Identificar cada geração por sessão, geração de captura, turno e solicitação. Uma nova pergunta relevante ou ação explícita invalida a resposta em andamento. Descartar trechos tardios, inclusive depois de uma pausa. Um comentário breve não deve apagar uma resposta útil.
6. Falha de geração não derruba transcrição saudável. Se a transcrição falhar, interromper a fonte, descartar buffers, indicar o problema e solicitar reconexão. Tentativas por credencial inválida ou cota esgotada exigem ação explícita.

## Destino e duração dos dados

| Dado | Onde fica | Quando sai do Mac ou é removido |
| --- | --- | --- |
| Aparência, modo e geometria | Preferências locais | Não enviar. Restaurar padrões em Ajustes. |
| Perfil e experiência | Preferências locais do app | Usar apenas o perfil ativo na geração local. Permitir editar e apagar. |
| Chave pessoal | Keychain, sem sincronização | Usar apenas na autenticação com o provedor correspondente. Permitir substituir ou remover. |
| Amostras de áudio | Fila limitada em memória | Enviar somente ao serviço de transcrição informado. Descartar após processamento, falha, pausa ou fim. |
| Perguntas, respostas e tradução | Memória da sessão | Enviar o trecho necessário ao serviço escolhido. Conservar apenas a transcrição para revisão. Persistir em TXT apenas por escolha explícita. |
| Métricas técnicas | Memória, sem texto ou áudio | Usar tempos, contadores e códigos de erro. Nunca registrar cabeçalhos, corpo de requisição ou currículo. |

Desativar restauração automática de conteúdo sensível da janela. As políticas do provedor são independentes da limpeza local. Revisar preço, disponibilidade e retenção antes de cada troca de modelo. Somente o modo nativo oferece sugestões durante a captura. Comparar qualidade e latência usando exemplos autorizados.

No uso pessoal, a chave pertence à pessoa que opera o Mac. Não embutir segredo compartilhado no aplicativo. Se houver distribuição futura com credencial do desenvolvedor, revisar a arquitetura antes de distribuir.
