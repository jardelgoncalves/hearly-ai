# Plano de execução

[Índice](README.md) · [Critérios de validação](docs/05-validacao.md)

O build 0.6.1 prioriza transcrição e sugestões nativas no macOS 26 ou posterior. A validação interativa J1–J4 e A0–A3 continua parcial. As etapas 3 e 4 têm implementações locais com validação pendente em conversa. A etapa 5 inclui tradução, seleção de perguntas, perfis múltiplos, importação revisável e atalhos globais. A etapa 6 começou com testes de continuidade, latência e recuperação.

| Etapa | Entrega verificável | Condição para avançar |
| --- | --- | --- |
| 1. Janela nativa | Criar projeto Xcode e app de barra de menus, painel reutilizável em SwiftUI, aparência e estados com simuladores. | Compilar, abrir pelo ícone, mover, alternar tamanho, pausar e reabrir sem foco inesperado, sem pedir acesso a áudio. Testes J1–J4. |
| 2. Captura local | Selecionar fonte, tratar permissões, medir sinal e parar os fluxos, ainda sem provedor. | Confirmar origem, silêncio, revogação e encerramento sem arquivos de áudio. Testes A0–A3. |
| 3. Transcrição | Revisar provedor, custos e retenção. Implementar credencial, confirmação de envio, falas parciais e finais. | Reproduzir uma gravação própria. Não duplicar frases e não reenviar áudio antigo após queda. Testes T1–T3 e P1. |
| 4. Primeiro uso completo | Perfil editável, decisão de quando sugerir, geração incremental, três estilos, ação manual e cancelamento. | Fazer uma entrevista simulada com perguntas de seguimento e uma interrupção. Passar S1–S4, P1–P2 e medir latência. |
| 5. Conforto de uso | Tradução, microfone opcional, perfis múltiplos, importação revisável, atalhos e refinamentos de texto. | Validar cada recurso separadamente. Conferir origem da voz, conflitos de atalhos e acessibilidade. Testes E1–E3. |
| 6. Uso prolongado | Medir consumo, estabilizar fluxo longo, preparar build local. Avaliar histórico optativo e consumo dos modelos locais. | Completar treino de 45 minutos, revisar falhas, memória, custos e encerramento. Teste L1. |

## Primeiro bloco de implementação

- [x] Criar o projeto macOS e um alvo de testes. Registrar os comandos de build e teste no README quando existirem.
- [x] Criar um item de barra com reabertura pelo Finder e comando de saída.
- [x] Exibir um único painel com o exemplo de [interface](docs/02-interface.md) e a sessão inicialmente inativa.
- [x] Ligar os comandos de barra e painel ao mesmo estado simulado. Testar cliques repetidos e pausa.
- [ ] Conferir tema, foco, recorte e retorno ao monitor principal. Registrar evidência de J1–J4.

Ao final de cada bloco, registrar versão do macOS, equipamento, build, casos executados, resultados e pendências. Usar apenas dados fictícios ou gravações próprias nos exemplos versionados. Não marcar uma integração como pronta com base em simulação.

## Segundo bloco de implementação

- [x] Iniciar com o som do Mac como fonte padrão, sem precisar escolher um app.
- [x] Escolher uma aplicação pelo seletor do macOS, validar a identificação da fonte e pedir confirmação antes de iniciar.
- [x] Medir nível, pico, ausência de sinal e descontinuidades. Processar apenas áudio em memória, sem microfone ou provedor.
- [x] Tratar pausa, troca de fonte, eventos tardios, cancelamento e falhas. Cobrir o ciclo com uma fonte de teste.
- [ ] Realizar A0–A3 com fontes reais e áudio autorizado, incluindo revogação, captura global, seleção por aplicativo e retomada após pausa. Anotar o resultado antes de considerar a captura validada.

## Terceiro bloco de implementação

- [x] Separar medição local e transcrição em inglês, mostrar destino e custo e pedir confirmação do envio.
- [x] Adicionar configuração da chave nas Chaves do macOS, conversão PCM e integração WebSocket com a OpenAI.
- [x] Testar reconciliação de parciais e finais, falhas, pausa, retomada e reconexão com dados sintéticos.
- [ ] Validar inclusão, substituição e remoção da chave no Mac. Executar T1–T3 e P1 com uma gravação própria e projeto autorizado. Medir tempo até a primeira parcial, revisar cortes e conferir custo.

## Quarto bloco de implementação

- [x] Tornar o modo Apple local o padrão em sistemas compatíveis. Preparar o idioma pelo macOS e conferir a transcrição com fala sintética.
- [x] Criar perfil editável, sugestões nativas em fluxo, três estilos, geração manual, pausa e cancelamento.
- [x] Manter a transcrição ao detectar indisponibilidade do Apple Intelligence. Impedir uso automático de serviços externos.
- [x] Testar sugestões do Apple Intelligence com perguntas sintetizadas e perfis fictícios. Incluir treino por texto, perguntas de seguimento e reformulações.
- [x] Verificar alguns dados de experiência e números antes de exibir a resposta. Medir a geração em 20 perguntas de texto com perfis fictícios.
- [ ] Medir latência, precisão e fidelidade ao perfil em S1–S4 com gravação própria. Revisar respostas que extrapolam os fatos.

## Quinto bloco de implementação

- [x] Traduzir a fala selecionada de inglês para português no painel expandido usando a Apple. Oferecer preparação dos idiomas nos ajustes.
- [x] Preservar a pergunta ao mudar de estilo ou pedir outra versão após um comentário breve. Permitir escolher uma fala anterior sem incluir as posteriores no pedido.
- [x] Verificar o fluxo de duas perguntas sintetizadas com transcrição e tradução reais no Mac.
- [ ] Validar nomes e termos técnicos numa gravação própria e medir o tempo entre a conclusão de cada fala e a tradução.
- [x] Migrar o perfil existente, selecionar e editar vários perfis, impedir alterações na sessão e impedir mistura de experiências entre vagas.
- [x] Extrair texto de PDF e TXT localmente. Permitir editar a seleção, acrescentar ou substituir o rascunho e cancelar antes de salvar.
- [x] Testar sugestões com dois perfis fictícios no modelo real.
- [ ] Validar o seletor nativo de arquivos, teclado, edição, exclusão e o treino por texto na janela real.
- [x] Implementar atalhos globais configuráveis com detecção de conflitos e liberação dos comandos de sessão ao encerrar.
- [x] Separar a rolagem da pergunta e da resposta no painel compacto e permitir travar a leitura enquanto a transcrição continua.
- [ ] Conferir a trava, as setas e o retorno à sugestão mais recente durante uma conversa autorizada.
- [ ] Concluir E3 com o teclado físico, outro app em foco, troca de layout e VoiceOver.
- [ ] Avaliar o microfone opcional separadamente, mantendo-o desligado por padrão.

## Exportação e janela

- [x] Revisar o texto ao encerrar e salvar um TXT na pasta do app ou em outro destino escolhido.
- [x] Aumentar a janela e oferecer três tamanhos, além do ajuste livre por modo e monitor.
- [ ] Validar o seletor, o Finder e a restauração do tamanho com dois monitores em uso real.

## Sexto bloco de implementação

- [x] Isolar a leitura do medidor da entrega de áudio ao transcritor e testar a ordem dos blocos em 45 minutos de áudio sintético acelerado.
- [x] Pausar ao receber aviso de repouso e permitir retomada manual após sobrecarga ou interrupção do transcritor nativo.
- [x] Criar uma medição reproduzível de latência usando perguntas sintetizadas em inglês.
- [x] Testar perguntas com pausas sintéticas, unir complementos e tratar hesitações e pontuação antecipada no transcritor local.
- [ ] Concluir L1 em tempo real com áudio autorizado. Comparar pausas naturais e falas contínuas, testar repouso e troca de saída, medir processador e memória e verificar a liberação dos recursos.
