# Brasa OS — checklist de implementação e validação

Atualizado em 2026-12-01. A AD5X 2 está com a imagem **v0.20.4-test.2** e a interface **0.20.4**.

`[ ]` indica trabalho pendente. `[x]` indica que o resultado descrito foi
conferido. Uma função validada em simulação mantém seu teste físico em um
item próprio. A cada versão, registrar o que foi entregue, a evidência dos
testes, o resultado na AD5X 2 e o que ficou para a versão seguinte.

## Revisão · 0.17.0 · Avisos e diagnóstico

O sino na tela Inicial abre os avisos ativos e os 48 registros mais recentes
disponíveis no histórico. Cada aviso tem orientação em português e inglês.
Diagnóstico mostra as leituras atuais em cartões e só consulta o estado da
impressora.

- [x] Conferir a versão instalada e inventariar as telas da base acessíveis na AD5X 2. O Brasa já cobre Inicial, IFS, arquivos G-code comuns, histórico, andamento, ajustes, movimento, calibração, malha, rede e preferências. As próximas seções listam a cobertura que ainda falta.
- [x] Adicionar **Avisos** ao cabeçalho e mostrar o histórico da impressora, com hora, categoria, indicação de leitura e ação recomendada.
- [x] Validar em simulação os estados de erro, pausa, reconexão, falta de filamento, problema no IFS e indisponibilidade do Klipper. Conferir que ler um aviso não altera a falha ao vivo.
- [x] Validar em simulação o diagnóstico de rede, Klipper, IFS, sensor do cabeçote, temperaturas e ventoinhas, incluindo leituras ausentes.
- [x] Conferir em testes os catálogos PT e EN, o histórico vazio ou indisponível, a navegação, a paginação e o estado offline.
- [x] Instalar a revisão na AD5X 2 e verificar o SHA-256 do backup da 0.16.2 na impressora e no Mac.
- [x] Conferir Avisos e Diagnóstico no painel físico em PT e EN, nos temas claro e escuro. Abrir a orientação de uma falha real de temperatura do bico nos dois idiomas.
- [x] Conferir o histórico real de conexão interrompida, reconexão e impressão pausada. Testar paginação, atualização, retorno à tela Inicial e persistência do estado de leitura após recarregar a interface.
- [x] Conferir a leitura ao vivo de rede, Klipper, quatro slots do IFS, sensor do cabeçote, temperaturas e ventoinhas com a impressora parada.
- [x] Conferir a integração dos avisos com pausa e retomada no cupom real da 0.18.0. A pausa apareceu como ativa e ficou no histórico depois da retomada.

## Revisão · 0.18.0 · Arquivos e fluxo de impressão

- [x] Inventariar os sete G-codes da AD5X 2 antes do teste. A análise reconheceu quatro de uma cor e um de duas cores. Dois exigiram orientação para gerar um arquivo compatível.
- [x] Instalar a revisão e verificar o backup da 0.17.0 na impressora e no Mac.
- [x] Conferir na AD5X 2 galeria por pastas, miniaturas, nomes longos, pasta vazia, prévia sem metadados e orientação para um arquivo 3MF.
- [x] Conferir a galeria, o histórico e o botão Reimprimir no painel em português com tema escuro e em inglês com tema claro.
- [x] Abrir o cupom laranja e vermelho pelo botão Reimprimir do histórico. Conferir a prévia, o mapeamento dos slots 1 e 4, a rejeição de PETG para o PLA e o bloqueio do mesmo slot para duas cores.
- [x] Testar em simulação erro de leitura, recuperação da pasta após voltar a conexão e proteção de arquivos removidos no histórico.
- [x] Confirmar no painel que o botão Excluir pede confirmação e que a impressora bloqueia a exclusão durante o trabalho.
- [x] Conferir em simulação que uma impressão cancelada ou com erro não abre o resumo de conclusão.
- [x] Validar a exclusão de um arquivo descartável no painel após a impressão e conferir a atualização da pasta.
- [x] Conferir a revisão de um arquivo PETG de uma cor. O painel manteve a cor branca do projeto, ofereceu o PETG preto do slot 2 e bloqueou os slots PLA. O teste parou na confirmação de envio.
- [x] Conferir em simulação que o seletor bloqueia slots vazios e o botão de pausa fica desabilitado durante o preparo e a troca de filamento.
- [x] Confirmar que o AD5X Universal bloqueia o slot 2 fisicamente vazio da AD5X 1. Instalar a versão 0.1.2 do plugin e validar que um slot escolhido para dois filamentos bloqueia o envio. Conferir em teste a tradução da pausa preparada no fatiador para os dois firmwares.
- [ ] Validar o seletor do Brasa com um slot fisicamente vazio e a troca manual de bobina durante uma impressão com uma cor a mais que os slots físicos.
- [x] Pausar o cupom na terceira camada e retomar pelo painel. Conferir a confirmação de cancelamento e sair sem interromper o trabalho.
- [ ] Confirmar o cancelamento de uma impressão dedicada e conferir o registro resultante no histórico.
- [x] Acompanhar pelo painel o início, a etapa de purga e a primeira camada do cupom. Confirmar a troca para o slot 4, a conclusão de oito camadas, o consumo estimado em gramas e o novo registro no histórico.
- [x] Conferir fisicamente a primeira camada e a posição da linha de purga. Na AD5X 2, o teste em PLA confirmou boa aderência e purga na frente da mesa.
- [x] Fatiar uma amostra descartável no OrcaSlicer oficial 2.5.3, confirmar o destino e o nivelamento no diálogo de impressão e exportar a placa no formato 3MF fatiado.
- [x] Validar a leitura ao vivo dos slots nas quatro AD5X e o transporte da amostra sem iniciar impressão pelo agente no Mac. A AD5X 2 recebeu o G-code do slot 4 com `LEVEL=1`, verificado no arquivo salvo. A AD5X 1 aceitou o pacote 3MF com mapeamento para o slot 3 e o sinal de nivelamento. A API da AD5X 1 lista os trabalhos recentes.
- [x] Conferir o arquivo de teste na memória interna da AD5X 1. O painel o listou como `AD5X_Validacao_Sem_Imprimir_1_181213.gcode`. O agente enviou a placa em um pacote `.gcode.3mf`.
- [x] Iniciar o mesmo cupom de PLA pelo botão **Enviar** da janela **Imprimir placa** do OrcaSlicer oficial nas duas máquinas. A AD5X 1 recebeu o pacote 3MF com A1 e a AD5X 2 recebeu o G-code com A3. O seletor de nivelamento estava ligado nas duas.
- [x] Conferir o nivelamento da AD5X 2 na mesma impressão. O G-code recebido tinha `LEVEL=1`, o painel mostrou **Nivelando mesa** e o Klipper registrou a conclusão da malha.
- [x] Acompanhar os dois cupons de 12 × 12 × 1 mm até a conclusão. A AD5X 1 concluiu com A1 e registrou cinco camadas e 100%. A AD5X 2 carregou A3 e registrou a conclusão no histórico do Moonraker.
- [x] Comparar os tempos do mesmo cupom. Na AD5X 2, o histórico registrou 11 min 33 s no total e 2 min 40 s no contador de impressão do Klipper. Na AD5X 1, o monitor registrou o trabalho ativo por pelo menos 11 min 38 s desde o envio. O operador observou cerca de um minuto. Em uma consulta posterior, a impressora já estava pronta e o contador na API estava zerado.
- [x] Corrigir o acompanhamento no AD5X Universal 0.1.3. Validar com a placa real do Orca os cinco comandos de atualização de camada para o Brasa. Testar a conversão do progresso fracionário do firmware original para a porcentagem do Orca.
- [ ] Confirmar a execução do nivelamento no painel da AD5X 1. O firmware original reporta o estado geral de impressão durante o preparo pela API.
- [ ] Conferir o contador de camadas da AD5X 2 e a porcentagem da AD5X 1 durante novos trabalhos enviados com a versão 0.1.3 do plugin.

## Revisão · 0.19.0 · Configuração inicial

- [x] Implementar o assistente de idioma, tema e Wi-Fi em PT e EN, com ícones, etapas concluídas e ação **Mais tarde** em **Mais → Configuração inicial**.
- [x] Validar na tela de 800 × 480 da AD5X 2 a troca entre PT e EN, os temas claro e escuro, a seleção salva ao adiar e a retomada automática na etapa de Wi-Fi após recarregar o painel.
- [x] Validar na AD5X 2 a rede atual, a lista de redes salvas e o retorno ao assistente. Ao concluir, comparar o perfil ativo, o IPv4, os arquivos de calibração, a malha e a altura Z com os valores anteriores ao teste.
- [x] Guardar a versão 0.18.0 na AD5X 2 e no Mac e conferir o SHA-256 das duas cópias.
- [ ] Validar o primeiro início a partir de uma instalação limpa e a conexão a uma nova rede pelo assistente.
- [ ] Ligar o primeiro início às rotinas existentes de autochecagem, IFS, aquecimento, compensação de vibração, malha e ajuste de altura. Mostrar o que foi concluído antes da próxima etapa.
- [ ] Cobrir os ajustes do sistema que ainda levam aos menus originais, incluindo informações da máquina, diagnóstico, reinício e atualização. Manter ações destrutivas ou de manutenção com confirmação e indicação de consequências.
- [ ] Revisar os controles de iluminação, sensores, câmera quando instalada e macros de uso comum. Registrar quais funções são suportadas pela AD5X e quais dependem de acessórios ou de outro hardware.
- [ ] Conferir edição de materiais, temperatura de manuseio, escolha e troca de slot, carga e ejeção no fluxo completo de manutenção.
- [ ] Validar a persistência das preferências, incluindo sons, após desligar e ligar a impressora.
- [ ] Conferir na tela física de 800 × 480 a legibilidade e o tamanho de toque das telas de manutenção e mensagens.

## AD5X Universal · 0.2.0 e 0.2.1 · Integração com o Orca

- [x] Criar a aba Brasa em PT e EN no Orca original. Conferir na AD5X 2 temperaturas, progresso, quatro slots do IFS e abertura do Fluidd dentro da aba.
- [x] Anunciar a AD5X com Brasa pelo Bonjour. Validar na AD5X 2 a descoberta por nome e a leitura do IFS com a lista manual vazia, preservando a rede e a calibração.
- [x] Consultar o estado e os quatro slots das AD5X 1, 3 e 4 com firmware original, incluindo impressões em andamento.
- [x] Reabrir o Orca após corrigir os avisos repetidos de auditoria. Autorizar a busca local e conferir a AD5X 2 conectada na aba Brasa.
- [x] Corrigir o aviso repetido da assinatura de status e sincronizar a máquina descoberta com o vínculo LAN do Orca. Conferir a seleção de A3 na janela **Imprimir placa** com a AD5X 2 fora do cadastro manual do Universal.
- [x] Enviar o cupom de 12 × 12 × 1 mm pelo caminho de upload do agente em modo de teste. Baixar o arquivo da impressora, conferir o mapeamento para A3 e observar os aquecedores desligados, sem iniciar o trabalho.
- [x] Imprimir o cupom pela janela **Imprimir placa** do Orca original, usando a AD5X 2 descoberta e o PLA branco de A3. Confirmar o nivelamento, o canal 3, as cinco camadas e a conclusão registrada em 9 min 45 s. Restaurar o cadastro manual após o teste.
- [ ] Validar a descoberta com duas AD5X usando Brasa na mesma rede e a instalação pelo pacote público.

## Revisão · Brasa OS 0.19.1 e AD5X Universal 0.2.2 · Acompanhamento

- [x] Dar uma linha inteira ao bico, à mesa e à ventoinha em **Andamento da impressão**. Deixar tempo e camada acima, com o IFS abaixo. Conferir o espaçamento no painel de 800 × 480 usando a última impressão concluída.
- [x] Guardar a interface 0.19.0 na AD5X 2 e no Mac. Conferir o SHA-256 das duas cópias e comparar rede, calibração e preferências antes e depois.
- [x] Conferir no Orca original a chama da aba Brasa e a ordem AD5X 1, 2, 3 e 4. Testar a preservação da seleção durante uma atualização da lista.
- [x] Consultar o Moonraker para mostrar tempo decorrido, camada e velocidade da ventoinha da peça. Validar no Orca em PT e EN os 9 min 45 s, 5/5 camadas e 0% de ventilação do último cupom.
- [x] Conferir a leitura ao vivo das três AD5X com firmware original. Testar que a interface omite as métricas adicionais quando o firmware não as fornece.
- [ ] Conferir temperatura da mesa e atualização de camadas durante uma nova impressão na AD5X 2.

## Revisão · 0.20.0 · Brasa como interface principal

- [x] Centralizar cada par de ícone e valor em três colunas iguais em **Andamento da impressão**. Conferir o alinhamento no painel da AD5X 2 com a última impressão concluída.
- [x] Abrir o Brasa automaticamente no início do painel de uma AD5X já configurada. Confirmar na AD5X 2 após reiniciar só a tela.
- [x] Diferenciar a espera inicial de uma conexão indisponível e apontar para **Avisos** em PT e EN. Conferir a transição e o retorno da conexão em simulação.
- [x] Conferir no painel da AD5X 2 o retorno de **Andamento** à tela **Inicial**, a abertura de **Avisos** e o acesso temporário a **Menus da impressora**, com retorno pelo atalho Brasa.
- [x] Verificar o backup da 0.19.1 na impressora e no Mac. Conferir que a atualização do painel preserva a rede, a calibração e as preferências.
- [ ] Conferir todas as rotas acessíveis no uso normal, incluindo voltar, fechar um diálogo, terminar uma impressão e reconectar ao Klipper. Cada rota deve permanecer no Brasa.
- [ ] Substituir o atalho de volta aos menus originais depois que as funções necessárias estiverem acessíveis por rotas do Brasa.
- [x] Validar a espera na partida a frio da imagem v0.20.4-test.2. A Inicial mostrou **Aguardando o Klipper** e passou a **Pronta**, com as leituras do bico, da mesa e os quatro slots do IFS.
- [x] Documentar a recuperação pelo Brasa e por SSH. Testar a restauração da interface anterior na AD5X 2.
- [ ] Validar início a frio, reinício do painel, reinício do Klipper, troca de tema e retorno após desconexão. Conferir que a tela original não aparece por trás durante a operação normal.

## Revisão · 0.20.1 · Andamento e partida do painel

- [x] Agrupar as temperaturas em um cartão e dar à ventoinha uma leitura separada. Conferir no painel de 800 × 480 os três rótulos, os valores centralizados e o fluxo de **Ajustes → Andamento** com uma impressão concluída.
- [x] Reiniciar apenas o Moonraker com a AD5X 2 parada. Conferir que Andamento permanece aberto, mostra a orientação para **Avisos** quando perde a conexão e recupera temperatura, camada, miniatura e IFS. O processo do Klipper continuou ativo.
- [x] Conferir o backup da 0.20.0 na impressora e no Mac, e comparar rede, preferências e calibração antes e depois da atualização.
- [x] Preparar a integração nativa para montar o Brasa antes da primeira atualização da tela. Conferir a aplicação do patch sobre a versão do HelixScreen usada pelo firmware e simular o fim do assistente nativo, a abertura do Brasa e a saída deliberada para os menus de recuperação.
- [x] Compilar o painel para a AD5X e executar o binário temporariamente na AD5X 2. Em dois reinícios do painel, a primeira tela completa capturada foi a Inicial do Brasa. A comparação com o painel anterior mostrou a interface da base durante cerca de três segundos. Restaurar o binário anterior e conferir a continuidade do Klipper e os dados de rede, calibração e preferências.
- [x] Validar a partida a frio com a imagem completa na AD5X 2 configurada. As capturas mostram a tela de boot do Brasa abrindo diretamente a Inicial.
- [ ] Conferir o assistente de configuração no primeiro início a partir do firmware original e o retorno pela recuperação da nova imagem.

## Revisão · 0.20.2 · Alinhamento de Andamento e Ajustes

- [x] Centralizar os ícones e textos de **Ajustes**, **Luz** e **Cancelar**. Restaurar os ícones de **Bico** e **Mesa** com margens iguais e conferir o cartão de temperaturas na AD5X 2.
- [x] Dar mais espaço ao texto do passo Z acima dos seletores. Conferir a seleção e a volta a **Andamento** no painel físico.
- [x] Verificar o backup da 0.20.1 na impressora e no Mac. Comparar rede, calibração e preferências antes e depois da atualização.

## Revisão · 0.20.3 · Ícones de leituras e ações

- [x] Restaurar o ícone de **Ventoinha** em **Andamento**, com o mesmo tamanho e espaçamento de **Bico** e **Mesa**. Conferir os três no painel de 800 × 480.
- [x] Revisar os ícones das telas Brasa. Conferir na AD5X 2 o bico e a adaptação térmica em **Ventoinhas**, os campos e o botão **Salvar** do IFS, o seletor e **Aplicar** em **Idioma**, e as ações do assistente inicial.
- [x] Corrigir o contraste do mostrador de ventoinha no tema escuro e confirmar a leitura de 0% com a impressora parada.
- [x] Conferir o backup da 0.20.2 no Mac e na AD5X 2. Comparar rede, calibração e preferências após concluir o assistente com os valores existentes.

## Revisão · 0.20.4 · Sistema e recuperação

- [x] Adicionar **Mais → Sistema** com versões, diagnóstico, reinício do painel e acesso à recuperação. Conferir no painel físico em português com tema escuro e em inglês com tema claro.
- [x] Reiniciar o painel pelo novo botão e conferir a volta ao Brasa. Confirmar que o processo do Klipper continuou ativo.
- [x] Abrir o diagnóstico e voltar a **Sistema**. Conferir a saída para **Menus da impressora** e o retorno pelo atalho Brasa. Restaurar o idioma e o tema de uso.
- [x] Conferir a confirmação de recuperação no painel. Validar em simulação o bloqueio durante impressão e aquecimento, inclusive quando o estado muda após abrir a confirmação.
- [x] Verificar o backup da 0.20.3 no Mac e na AD5X 2. Restaurar essa versão de fato, reinstalar a 0.20.4 e comparar rede, calibração e preferências.
- [x] Entrar em recuperação por **Mais → Sistema** e voltar ao Brasa na AD5X 2. O registro confirmou a inicialização da tela de recuperação. Ao retornar, conferir rede, preferências, malha padrão e altura Z salva em 0,080 mm. A conexão do Mac ficou indisponível durante a recuperação.

## Revisão · Identidade da partida

- [x] Criar a tela de boot do Brasa com a chama centralizada. Gerar a variante de recuperação com a identificação em PT e EN.
- [x] Conferir o JPEG e a escrita no framebuffer simulado em 16 e 32 bits. Conferir a variante de recuperação em 32 bits.
- [x] Atualizar o visual do instalador e da recuperação. Compilar a tela de recuperação para a AD5X e verificar a execução do binário emulado e os checksums dos pacotes v0.20.4-test.2.
- [x] Gravar a imagem v0.20.4-test.2 na AD5X 2 e comparar os SHA-256 do sistema principal e da recuperação lidos da memória com os das imagens do pacote.
- [x] Conferir na AD5X 2 a transição da nova tela de boot para a Inicial após desligar e religar pela chave. Comparar a rede, a calibração salva (malha padrão e altura Z de 0,080 mm) e as preferências com o estado anterior.
- [ ] Conferir visualmente a tela da nova imagem de recuperação na impressora e voltar ao sistema principal.

## 0.20.5 · Navegação e identidade da impressora

- [x] Fazer **Voltar** no andamento reabrir a Inicial do Brasa. Validar na AD5X 2 a partir da impressão concluída e cobrir em simulação a Inicial atrás de um painel nativo durante o trabalho.
- [x] Editar o nome em **Preferências → Nome da impressora** e no último passo de **Mais → Configuração inicial**. Conferir em português e inglês, persistir após recarregar o painel, retomar o passo salvo e restaurar o nome AD5X 2.
- [x] Usar o nome salvo no anúncio de descoberta local e manter o identificador estável. Conferir que o anúncio da AD5X 2 voltou ao nome de uso após o teste.
- [x] Validar o backup da interface 0.20.4 antes de instalar a atualização do painel.
- [x] Ocultar a estimativa no resumo quando o Moonraker não informar um tempo válido. Conferir com uma impressão concluída na AD5X 2.

## 0.21.0 · Navegação e validação física do MVP

- [x] Restaurar a Inicial quando o HelixScreen descarta a tela do Brasa. Simular o descarte com a conexão indisponível e reforçar os testes do primeiro início, do acesso aos menus da impressora e das telas automáticas de impressão.
- [x] Interromper e voltar a conexão do Moonraker com a AD5X 2 parada. Em **Andamento**, conferir a mensagem de dados indisponíveis e a volta da miniatura, das temperaturas e dos slots. Voltar à Inicial pelo ícone da barra do painel.
- [x] Trocar do tema escuro para o claro e voltar ao escuro na AD5X 2. As capturas da recarga mostraram a Inicial do Brasa. Abrir os menus da impressora por **Mais → Sistema** e voltar pelo atalho Brasa.
- [x] Reiniciar o Klipper com a AD5X 2 parada. Conferir a reconexão na Inicial, o ajuste Z salvo de 0,080 mm e a malha padrão. Durante o reinício, o painel exibiu o diálogo nativo de firmware desconectado em inglês.
- [x] Verificar o SHA-256 do backup do painel 0.20.5 na AD5X 2 e no Mac.
- [x] Mapear o que ainda exige os menus originais na AD5X 2. Na Inicial, pré-aquecimento por material e luz da câmara fora de uma impressão. Em **Ferramentas**, parada de emergência, reinícios, extração a frio, macros e console. Em **Configurações**, tela e toque, bico, caixa de purga, estabilização da mesa e reposição automática do filamento.
- [ ] Trazer luz da câmara e pré-aquecimento por material para a Inicial, com indicação de estado e bloqueios durante preparo, impressão e calibração.
- [ ] Trazer as demais funções de manutenção confirmadas na AD5X para o Brasa. Conferir a disponibilidade dos acessórios, a configuração de timelapse e as ações avançadas antes de incluir seus atalhos.

- [ ] Medir na AD5X 2 o tempo desde a inserção até o início da pré-carga e até o filamento parar. Registrar o comportamento de carga, ejeção e troca com os materiais que usam o IFS na prática.
- [ ] Conferir que mover, aquecer ou carregar filamento a partir de telas diferentes respeita os mesmos bloqueios durante impressão, calibração ou operação do IFS.
- [ ] Validar calibração completa e procedimentos isolados pelo painel principal. Conferir as etapas observadas, o resultado salvo e o retorno após reiniciar com alterações pendentes.
- [ ] Conferir ventoinhas automáticas e ventilação configurável durante aquecimento, impressão e resfriamento, preservando as proteções térmicas.
- [ ] Validar busca de Wi-Fi repetida, troca de rede e reconexão. Repetir com a imagem candidata o teste de reconexão automática da rede salva que já passou na AD5X 2.
- [x] Validar envio em PLA pelo Orca com a imagem v0.20.4-test.2 na AD5X 2. O painel mostrou preparo, nivelamento, miniatura e leituras de bico, mesa e ventoinha. O histórico registrou a conclusão, e o resumo mostrou camadas, tempo e material aproximado.
- [x] Reproduzir a troca indevida de processo ao abrir um 3MF legado. Incluir o perfil Universal na compatibilidade do processo e conferir no Orca que o fatiamento preserva o preenchimento, os demais ajustes e os filamentos do arquivo.
- [ ] Comparar o acabamento em PLA com o processo preservado após a migração de um 3MF legado.
- [ ] Retomar depois os testes de PETG e troca de cores. Adiados para priorizar navegação, configuração e revisão do painel.
- [ ] Investigar por que o Moonraker pode retornar estimativa zero em um G-code com tempo válido no Orca.
- [ ] Conferir a abertura de 3MF com perfis antigos no Orca oficial. Reproduzir o seletor vazio com perfil legado e verificar o envio após selecionar o AD5X Universal.
- [ ] Rever mensagens, ícones, alinhamento, estados vazios e contraste nos dois idiomas e temas. Registrar os problemas encontrados no uso normal da tela.
- [ ] Fazer backup da imagem candidata e demonstrar o retorno a uma versão anterior na unidade de teste, com os dados da máquina restaurados.

## 0.21.1 · Reinícios e parada de emergência

- [x] Adicionar **Mais → Sistema → Reiniciar serviços** em PT e EN. Verificar os bloqueios para impressão, aquecimento, movimentação do IFS e calibração e as confirmações antes de acionar cada serviço.
- [x] Reiniciar o painel, o Klipper e o Moonraker separadamente na AD5X 2. Conferir a espera e a reconexão e verificar que cada processo reiniciou de forma independente.
- [x] Incluir **STOP** na Inicial e em **Andamento**. Confirmar que cancelar mantém a máquina pronta. Acionar com a máquina parada e verificar o estado de emergência. Recuperar a conexão em **Reiniciar firmware**.
- [x] Mostrar em PT e EN a perda de conexão com Klipper ou Moonraker, a espera após um reinício e a orientação para consultar Avisos se o firmware parar. Manter o diálogo nativo de falhas ativo.
- [x] Conferir o SHA-256 do backup da interface 0.21.0 na AD5X 2 e no Mac.
- [ ] Habilitar português no diálogo nativo de falhas da próxima imagem candidata. Validar a partida em PT e EN e preservar a mensagem da placa e as ações nativas de recuperação.

## 0.21.2 · Diagnóstico de alimentação do IFS

- [x] Inventariar na AD5X 2 os sinais disponíveis sem câmera. O IFS informa slot, operação, etapa, falha e comunicação. O sensor do cabeçote informa presença do filamento.
- [x] Distinguir na Central de Avisos a carga que não chegou ao cabeçote, o recolhimento que deixou filamento no cabeçote, a falta de filamento e a perda de comunicação com o IFS. Mostrar etapa, slot quando conhecido e orientação em PT e EN.
- [x] Testar as classificações com falhas simuladas na Central de Avisos e no histórico. Manter o aviso genérico quando um tempo limite sozinho não identifica a causa.
- [x] Conferir o histórico e as leituras dos quatro slots e do sensor do cabeçote no painel físico, com a AD5X 2 parada. Preservar rede e calibração, verificar o backup da interface 0.21.1 na impressora e no Mac e confirmar que Klipper e Moonraker continuaram ativos durante a instalação.
- [x] Validar troca de PLA entre slots pelo painel da AD5X 2, com a máquina parada. O sensor do cabeçote passou de presente para ausente no recolhimento e voltou a detectar filamento na carga do novo slot. A purga terminou e o alvo do bico voltou a zero.
- [x] Conferir o recolhimento e o término da rotina Ejetar pelo painel. Na AD5X 2, o sensor do cabeçote ficou livre, e o IFS ainda indicava filamento na entrada do slot ao terminar o movimento.
- [x] Retirar a ponta após ejetar e conferir **Vazio** no painel. Solicitar carga do slot vazio e verificar que o firmware recusou antes de aquecer ou mover. Conferir a ocorrência no histórico do Brasa com o slot correto.
- [x] Conferir em simulação que o aviso ativo de perda de comunicação desaparece quando o IFS volta, preservando o histórico.
- [x] Conferir reinserção, pré-carga e carga a partir do cabeçote vazio. A AD5X 2 voltou a reconhecer os quatro slots, terminou com PLA do slot 1 no cabeçote e desligou os aquecedores.
- [x] Reprocessar as leituras das operações normais na Central de Avisos. Conferir que as transições esperadas de presença durante recolhimento e carga não geram aviso ativo.
- [ ] Conferir pausa e retomada em impressão após a atualização.
- [ ] Validar em bancada as falhas de carga e recolhimento e a falta de filamento. Conferir o registro da ocorrência no histórico e o desaparecimento do aviso ativo depois da recuperação.
- [ ] Validar o retorno da comunicação com o IFS e distinguir troca normal, parada solicitada e falha do alimentador.
- [ ] Avaliar avisos antecipados por tempo de carga por slot e avisos para aquecimento fora do esperado. Medir falsos alarmes antes de acrescentar ações automáticas.
- [ ] Avaliar um encoder para detectar filamento presente que deixou de avançar enquanto o extrusor é comandado.

## 0.21.3 · Progresso e validação de carga no IFS

- [x] Mostrar a etapa informada pelo IFS e o slot em operação em PT e EN. Distinguir aquecimento, corte, recolhimento, avanço, ejeção e purga.
- [x] Avisar antes da confirmação quando o slot selecionado estiver vazio. Consultar novamente na confirmação para cobrir retirada ou perda de leitura do sensor enquanto o diálogo estiver aberto.
- [x] Simular o slot vazio, a perda de leitura e a retirada durante a confirmação. Reproduzir os dados da troca e ejeção anteriores em PT e EN e conferir o bloqueio dos controles durante a operação.
- [x] Instalar a interface na AD5X 2, conferir o cabeçalho físico com os quatro slots reconhecidos, abrir e cancelar a confirmação de carga de um slot com filamento e verificar o backup da 0.21.2 na impressora e no Mac.
- [x] Conferir na tela da AD5X 2 uma troca de PLA iniciada por **Carregar**. O painel mostrou aquecimento e recolhimento do slot de origem, depois avanço e purga do slot de destino. Em **Ejetar**, mostrou a ejeção do slot e voltou ao resumo ao terminar.
- [x] Conferir no painel físico que **Carregar** no slot vazio mostra o aviso e mantém a tela do IFS. O cabeçote ficou parado e os aquecedores desligados. Nenhuma nova falha de comando foi registrada.
- [x] Conferir a retomada após reinserir o filamento. O IFS concluiu a pré-carga, o slot ficou disponível e a confirmação de carga voltou a abrir. O painel terminou em **Pronta**, com o slot inicial no bico, os quatro slots reconhecidos e os aquecedores desligados.

## 0.21.4 · Aviso de reinserção do carretel

- [x] Adicionar no código do painel nativo o aviso de reinserção e a ação **Limpar** no idioma do Brasa. Aplicar o patch ao código fixado do HelixScreen e conferir em teste isolado a escolha do idioma. Preservar o cadastro do carretel até que a ação seja solicitada e manter as verificações ao tocar.
- [x] Mover o indicador da operação para o cartão de controles enquanto o IFS está ocupado. Manter o resumo dos slots no cabeçalho quando disponível.
- [x] Instalar a interface na AD5X 2, conferir a tela em repouso e verificar o backup da 0.21.3 na impressora e no Mac.
- [x] Depois de observar o editor nativo abrir na reinserção, desligar sua abertura automática no perfil usado pelo Brasa. Verificar a preferência na impressora e nos testes de instalação. Conferir o indicador abaixo dos slots durante a ejeção física.
- [x] Conferir na captura da AD5X 2 que o indicador de pré-carga ficou visível no cartão de controles enquanto o aviso nativo apareceu acima. A tela do IFS permaneceu aberta, e a impressora voltou ao estado **Pronta**, com os quatro slots detectados e o slot original no bico.
- [ ] Compilar a próxima imagem candidata com o aviso nativo em PT e EN. Validar os dois idiomas e a ação **Limpar** com um carretel de teste.

## Planejamento · 0.22.0 · Instalação por pendrive e recuperação

A instalação física por pendrive fica para o fim do desenvolvimento, depois da matriz de impressão e da revisão do painel, antes da primeira versão pública.

- [x] Integrar o painel, a configuração inicial, o tema e os serviços do Brasa à imagem principal da AD5X. Montar a candidata v0.20.4-test.1 com a base e o sistema de recuperação da AD5X 2. Conferir em simulação a preparação a partir de dados vazios, a preservação das preferências e a segunda partida.
- [x] Verificar o ZIP de instalação v0.20.4-test.1 e copiar seu conteúdo para um volume FAT32 simulado. Conferir os dois guias, o arquivo de início e todos os checksums da pasta de instalação após copiar de volta.
- [ ] Conferir a identificação do modelo e das versões de firmware de partida aceitas. Testar a mensagem exibida quando o pacote estiver incorreto ou incompleto.
- [ ] Testar da forma que o usuário vai usar. Baixar o ZIP, extrair no pendrive, ligar uma AD5X de teste a partir do firmware original e acompanhar a tela.
- [ ] Conferir o backup criado na instalação e o que permanece salvo, incluindo dados de impressora, rede e calibração quando compatíveis.
- [ ] Testar o primeiro início, a atualização de uma versão Brasa anterior e o retorno por recuperação. Conferir o resultado de cada caminho na impressora.
- [ ] Revisar os guias em português e inglês com as mensagens reais da tela. Pedir a alguém sem experiência com firmware que siga os passos com a unidade de teste.

## Primeira versão pública

- [x] Publicar guias curtos em português e inglês. Conferir que o pacote de teste inclui os dois textos.
- [x] Conferir em disco a estrutura do ZIP a partir das imagens da base e validar os checksums. A instalação de uma imagem Brasa na impressora continua aberta na etapa 0.22.0.
- [ ] Conferir a matriz física e o resultado da instalação e recuperação com a imagem que será distribuída.
- [ ] Confirmar que o Brasa é a única interface no uso normal, desde o primeiro início.
- [ ] Preparar as notas da versão, a lista de compatibilidade e o guia de instalação. Vincular as instruções de recuperação à mesma versão.
- [ ] Publicar a primeira release com o ZIP numerado e seu SHA-256 após concluir os itens do MVP.

## Evolução após o MVP

- [ ] Avaliar notificações fora da impressora em um aplicativo compatível com Moonraker.
- [ ] Ampliar a validação do Brasa para as demais AD5X com instalação, backup e retorno por impressora.
- [ ] Documentar como contribuir com novos idiomas e conferir as traduções enviadas.

## Histórico por versão

## Base 0.1.0 concluída

- [x] Instalar interface nativa na AD5X 2: Inicial, IFS e Ventoinhas.
- [x] Exibir temperaturas e slots reais, separando seleção do slot no bico.
- [x] Bloquear carga/ejeção durante impressão e revalidar após confirmação.
- [x] Manter hotend e eletrônica automáticos; exibir ventilação adaptativa.
- [x] Preservar menus completos, créditos Kiln OS/HelixScreen e correções anteriores.
- [x] Guardar backup privado no Mac e na impressora.
- [x] Executar restauração e reinstalar Brasa OS com sucesso.

## Revisão 0.2.0 — solicitação atual

- [x] Centralizar a imagem da chama no botão e conferir na tela física capturada.
- [x] Mostrar SSID real no cabeçalho/detalhes sem varredura de redes.
- [x] Substituir entradas abertas do IFS por seletores de material, cor e temperatura.
- [x] Mostrar miniatura real do arquivo, com indicação quando não existe prévia.
- [x] Mostrar etapa atual e acompanhamento da preparação pelos eventos do firmware.
- [x] Criar seletor Português/English persistente e catálogos separados extensíveis.
- [x] Testar traduções completas, seletores, dados ausentes, desconexões e guardas.
- [x] Fazer backup da versão 0.1.0 antes de atualizar a AD5X 2.
- [x] Instalar e conferir navegação, miniatura, SSID e troca de idioma na AD5X 2.
- [x] Conferir rollback e documentar como voltar à versão 0.1.0 ou à interface original.
- [x] Validar as etapas em impressão real autorizada na revisão 0.6.

## Revisão 0.3.0

O teste físico da ventoinha aplicou 25% pela barra e voltou a 0%. A escolha de cor
foi conferida como rascunho, com o PETG preto do slot 2 preservado.

- [x] Refazer Inicial, IFS e Ventoinhas com a hierarquia da proposta visual.
- [x] Dar espaço ao cabeçalho, alinhar a conexão e padronizar margens dos cartões.
- [x] Usar rolagem circular no nome do arquivo e exibi-lo também no andamento.
- [x] Usar carretéis coloridos e escolhas com amostras e nomes na paleta IFS.
- [x] Separar ventilação solicitada e aplicada com slider e mostrador circular.
- [x] Confirmar aparência, rolagem e navegação no painel físico da AD5X 2.
- [x] Conferir na AD5X 2 o acesso às funções nativas pelo botão Mais.
- [x] Validar o comando do slider com a impressora fria e restaurar a velocidade inicial.
- [x] Guardar e testar retorno à versão 0.2.
- [x] Acompanhar uma impressão real para validar as transições, Pausar e Continuar na revisão 0.6.

## Revisão 0.4.0

- [x] Reduzir na AD5X 2 a consulta de inserção do IFS de 5 s para 1 s e configurar a pré-carga de 1.200 para 1.500 mm/min.
- A medição física da espera e do puxamento ficou aberta. Acompanhe o teste na [validação física do MVP](#planejamento--0210--validação-física-do-mvp).
- [x] Acrescentar feedback de preparação e pré-carga na tela IFS.
- [x] Validar Claro e Escuro após a recarga da interface e conferir o acesso ao idioma em Preferências.
- [x] Aplicar o padrão visual Brasa ao painel de andamento e à tela de preferências.
- [x] Testar retorno da interface à 0.3 e conferir a cópia do `local.cfg` para retorno independente do IFS.

## Revisão 0.5.0

- [x] Configurar e conferir na AD5X 2 a consulta a cada 0,5 s e a pré-carga a 1.800 mm/min.
- [x] Diferenciar o slot vazio com um cartão âmbar, círculo cinza e texto “Vazio” na Inicial e no IFS.
- [x] Conferir em teste a transição vazio/ocupado, a cor cadastrada e a distinção entre vazio e IFS desconectado.
- [x] Revisar o painel de Conexão com SSID, IPv4 e estado ao vivo e conferir na AD5X 2.
- [x] Conferir as cores dos slots no painel com um slot fisicamente vazio.
- O operador testou a pré-carga. A medição continua no plano de validação física.

## Revisão 0.6.0

- [x] Reservar uma linha por informação no cartão IFS e distinguir slot presente sem tipo cadastrado.
- [x] Conferir no painel da AD5X 2 PLA branco no slot 1, PETG preto no slot 2 e o cartão vazio do slot 4.
- [x] Atualizar o agente do Orca para ler a presença diretamente do IFS e conferir A1 no seletor.
- [x] Listar os G-code salvos e oferecer mapeamento por cor do projeto e material do slot.
- [x] Guardar e verificar a cópia da interface 0.5.
- [x] Iniciar pelo Brasa o G-code PETG salvo e conferir miniatura e aquecimento da mesa e do bico.
- [x] Conferir a purga, estabilização, altura Z, limpeza, nivelamento e camadas.
- [x] Confirmar Pausar e Continuar na camada 3 da impressão PETG.
- [x] Confirmar o encerramento do teste PETG no slot 2, com 25 de 25 camadas e estado concluído.
- [x] Corrigir a estimativa durante o preparo e testar o cálculo a partir das camadas.
- [x] Validar em impressão real a troca entre duas cores com slots escolhidos na tela Arquivos na revisão 0.7.

## Revisão 0.7.0

- [x] Transformar Arquivos em uma galeria paginada de cartões com miniaturas.
- [x] Exibir prévia ampliada, tempo do fatiador e camadas antes de oferecer a seleção de slots.
- [x] Abrir uma etapa visual por cor só ao tocar em Imprimir, com destaque para a cor correspondente e revisão dos slots.
- [x] Registrar e conferir PLA laranja no slot 1 e PLA vermelho no slot 4 da AD5X 2.
- [x] Guardar e conferir o backup da versão 0.6.
- [x] Iniciar pelo Brasa o cupom de duas cores e confirmar o mapeamento 1 e 4 ativo na impressora.
- [x] Conferir a troca do slot 1 para o 4 na camada 5 e a conclusão das 8 camadas, sem erro registrado no IFS.
- [x] Instalar e conferir o ajuste final dos nomes longos na galeria e a navegação entre páginas.


## Revisão 0.8.0

- [x] Mostrar o peso estimado na prévia. Usar gramas ou quilogramas de acordo com a quantidade.
- [x] Exibir o material estimado no resumo de conclusão a partir do consumo informado pelo firmware e dos dados do fatiador.
- [x] Fixar os títulos da galeria em duas linhas, com reticências para nomes longos e sem barra de rolagem.
- [x] Mostrar todas as cores do projeto no mesmo painel e permitir selecionar ou desmarcar os slots em qualquer ordem.
- [x] Confirmar o arquivo, a mesa e os slots na nova tela de início.
- [x] Criar as telas Brasa de andamento, ajustes e conclusão, com miniaturas, etapas, valores ao vivo e ações de impressão.
- [x] Cobrir em testes o mapeamento, o cálculo de peso, o início e fim de trabalho e os limites dos ajustes.
- [x] Guardar o backup da 0.7 e a cópia privada dos parâmetros da AD5X 2.
- [x] Configurar e verificar pré-carga a 2.100 mm/min e alimentação normal a 1.500 mm/min na AD5X 2.
- A medição com a configuração de pré-carga em uso continua no plano de validação física.
- [x] Repetir o cupom de duas cores na AD5X 2. Confirmar a troca do slot 1 (PLA laranja) para o 4 (PLA vermelho) na camada 5 e a conclusão das 8 camadas.
- [x] Conferir 0,62 g na prévia e 1,28 g no relatório de conclusão, com miniatura e tempos total e do fatiador.
- [x] Conferir o ajuste de velocidade durante a impressão ao aplicar 105% e voltar a 100%.
- [x] Conferir o cartão com nome longo na galeria ao avançar e voltar de página.
- [x] Comparar a duração observada da troca completa com o cupom anterior. As duas trocas ficaram em aproximadamente 1 min 20 s, sem redução mensurável nessa amostra.

## Revisão 0.9.0

- [x] Separar tempo e camada em linhas próprias no cartão Inicial e em Andamento.
- [x] Usar rótulos e ícones que cabem no botão em impressão ativa, pausa e reimpressão.
- [x] Verificar a estimativa restante e a camada em teste de impressão simulada.
- [x] Conferir o texto e o acesso à seleção de filamentos por Reimprimir na AD5X 2.
- [x] Integrar o Histórico de impressões e os detalhes dos registros à tela Arquivos.
- [x] Conferir a paginação, as miniaturas e os estados reais de conclusão e interrupção na AD5X 2.
- [x] Validar os casos sem estimativa, sem consumo, com arquivo indisponível e sem registros.
- [x] Guardar e conferir a cópia da interface 0.8.

## Revisão 0.10.0

- [x] Criar o menu Mais no padrão Brasa com acesso à malha, conexão, preferências e menus da impressora.
- [x] Mostrar os pontos medidos da malha ativa e dos perfis salvos, com coordenadas, dimensões da área e variação total em milímetros.
- [x] Testar a orientação do mapa, a seleção de perfis e os estados sem dados ou sem conexão.
- [x] Conferir no painel da AD5X 2 a malha adaptativa de 3 × 3, o perfil salvo de 5 × 5 e a atualização dos dados.
- [x] Conferir o acesso aos menus nativos e o retorno ao Brasa pelo atalho.
- [x] Guardar e conferir o backup da interface 0.9.


## Revisão 0.11.0

- [x] Adicionar Movimento, Calibração e Redes Wi-Fi ao menu Mais do Brasa.
- [x] Mostrar posições dos eixos, passos manuais e ações de referenciamento e soltura.
- [x] Reaproveitar a API de calibração do Kiln para mesa, PID, vibração, altura Z e aplicação dos resultados.
- [x] Conferir no painel as telas de Movimento e Calibração e a confirmação que antecede cada operação.
- [x] Validar em testes os limites de deslocamento, o bloqueio durante impressão e os comandos de calibração e ajuste Z.
- [x] Conferir uma busca real de redes, o indicador de conexão e a máscara do teclado de senha no painel.
- [x] Conferir que a API de Wi-Fi recusa chamadas de outro endereço na LAN.
- [x] Validar com um serviço D-Bus isolado na AD5X 2 a ativação, a persistência após sucesso e a reversão da tentativa recusada.
- [x] Guardar e verificar a cópia da interface 0.10.
- [x] Referenciar X, Y e Z na AD5X 2 e confirmar, pela telemetria do Klipper, um movimento de 1 mm em cada sentido de cada eixo com retorno à coordenada inicial.
- [x] Executar o nivelamento aquecido pelo menu Calibração na AD5X 2. A rotina concluiu a malha de 5 × 5 pontos e desligou os aquecedores. O resultado ficou disponível para salvar.
- [x] Conectar a uma segunda rede pelo painel e voltar à rede principal na AD5X 2. O teste de troca foi confirmado pelo usuário. O acesso remoto voltou com o IPv4 original.
- [x] Confirmar após uma reinicialização real que a AD5X 2 volta à rede Wi-Fi salva sem pedir senha e que o Klipper fica pronto.

## Revisão 0.12.0

- [x] Padronizar os cartões de Movimento, Calibração, Redes Wi-Fi, Malha da mesa e Detalhes da conexão com ícones, espaçamento e estados coerentes com o Brasa.
- [x] Mostrar progresso e traduzir as etapas do nivelamento em português e inglês.
- [x] Mostrar intensidade do sinal, proteção da rede e conexão atual no seletor Wi-Fi.
- [x] Conferir Movimento, Calibração, Malha da mesa, Redes Wi-Fi e Detalhes da conexão na AD5X 2.
- [x] Ampliar o tempo de espera da busca manual e confirmar que o Brasa lista as redes encontradas sem interromper a conexão atual.
- [x] Guardar e conferir o backup da interface 0.11 na AD5X 2 e na cópia local privada.

## Revisão 0.13.0

- [x] Adicionar um olho para mostrar ou ocultar a senha digitada, com máscara inicial e retorno automático à máscara.
- [x] Usar os perfis existentes de Wi-Fi para reconectar e indicar as redes salvas no seletor.
- [x] Mostrar a rede de destino e o estado da conexão enquanto o NetworkManager trabalha.
- [x] Conferir no painel da AD5X 2 o editor com texto de teste, a revelação e a máscara automática.
- [x] Reconectar a partir do seletor a Monteiro (Convidado), conferir os estados de conexão e de obtenção de IP, e voltar a Monteiro usando os dois perfis salvos. O IPv4 permaneceu igual nas duas redes.
- [x] Guardar e conferir o backup da interface 0.12 e dos componentes Wi-Fi na AD5X 2 e na cópia local privada.

## Revisão 0.14.0

- [x] Adicionar calibração completa com PID, malha, vibração e altura Z, mantendo as quatro opções individuais.
- [x] Mostrar o andamento da sequência e as etapas de cada calibração, com estados concluído, em andamento, a fazer e a cargo do usuário.
- [x] Testar em simulação a sequência, as confirmações da altura Z, a interrupção por falha ou saída do painel e o salvamento explícito.
- [x] Conferir no painel da AD5X 2 o menu, a confirmação da rotina completa e a linha do tempo do último nivelamento.
- [x] Guardar e conferir o backup da interface 0.13 na AD5X 2 e na cópia local privada.
- [x] Executar a rotina completa na AD5X 2 com a mesa livre e filamento para a amostra.

## Revisão 0.14.1

- [x] Corrigir o ícone de estado e o espaçamento do seletor de passo em Movimento.
- [x] Centralizar os ícones dos cartões e da linha do tempo de Calibração.
- [x] Formatar posições e incrementos de Z com o separador decimal do idioma.
- [x] Conferir Movimento, Calibração e as etapas do nivelamento em português e inglês no painel da AD5X 2. Testar o toque em 1 mm e restaurar Português.
- [x] Guardar e conferir o backup da interface 0.14.

### Teste da calibração completa na AD5X 2

- [x] Conferir no painel a linha do tempo do nivelamento isolado. As quatro calibrações isoladas usam a mesma tela de etapas.
- [x] Iniciar a rotina completa pelo Brasa e conferir no painel os eixos referenciados, o PID do bico em andamento e as etapas seguintes.
- [x] Concluir o PID do bico e da mesa e verificar a transição automática para o nivelamento. Durante a medição, o painel mostrou aquecimento, limpeza e referência do eixo Z concluídos, e a finalização a fazer.
- [x] Concluir o nivelamento aquecido e verificar a transição automática para vibração. A rotina mediu uma malha de 5 × 5 pontos e iniciou a medição no eixo X.
- [x] Concluir a medição de vibração em X e Y e verificar a transição automática para altura Z. O Kiln registrou MZV a 57,4 Hz em X e 50,6 Hz em Y.
- [x] Conferir no painel a impressão da amostra de PLA, a pausa para confirmar a altura e a confirmação de mesa limpa.
- [x] Conferir a sequência a 100% no painel, com os ajustes de calibração disponíveis para aplicação.
- [x] Validar a qualidade da primeira camada em uma nova amostra. A amostra a 0,100 mm apresentou falhas. O usuário aprovou a segunda amostra a 0,080 mm e retirou as amostras.

## Revisão 0.14.2

- [x] Mostrar leitura real e alvo de bico e mesa durante a calibração completa, o PID, o nivelamento e o ajuste de altura Z.
- [x] Corrigir os sinais e o espaçamento dos botões de ajuste da altura Z em português e inglês.
- [x] Conferir no painel da AD5X 2 as temperaturas medidas e os alvos durante o aquecimento do ajuste Z.
- [x] Conferir os sinais de menos e mais e as temperaturas ao vivo durante uma nova amostra na AD5X 2.
- [x] Exibir Confirmar altura após a impressão da amostra e evitar o envio duplicado da confirmação de mesa limpa.
- [x] Identificar a sobreposição da linha de purga normal com a área da amostra de altura Z na AD5X 2.
- [x] Imprimir a amostra de comparação a 0,080 mm sem executar a linha de purga normal. A configuração de purga das impressões voltou ao valor original.
- [x] Confirmar com o usuário que a segunda amostra a 0,080 mm ficou uniforme e sem sobreposição. Conferir pela telemetria altura salva a 0,080 mm e aquecedores desligados.
- [x] Preparar a macro que evita a linha de purga normal durante a calibração de altura Z. Guardar a versão anterior e preservar os resultados pendentes até a próxima inicialização do Klipper.
- [x] Conferir na AD5X 2 que a sessão concluída passou para Aplicar e reiniciar, com a mensagem antiga de mesa limpa descartada.
- [x] Guardar e conferir o backup da interface 0.14.1 na AD5X 2 e na cópia local privada.

## Revisão 0.15

- [x] Oferecer Nova amostra em português e inglês para repetir a primeira camada pelo painel, tanto na calibração isolada quanto na completa.
- [x] Mostrar o número da amostra e a altura Z atual. Limitar a repetição às cinco posições que o Kiln reserva na mesa.
- [x] Bloquear toques duplicados durante a preparação da próxima amostra e separar os alvos de toque de Confirmar Z e Mesa limpa.
- [x] Testar em simulação a repetição no ajuste isolado e na calibração completa, incluindo toques simultâneos, reconexão e limite de posições.
- [x] Instalar a interface 0.15 na AD5X 2. Conferir o resultado de altura Z a 0,080 mm e a opção Aplicar e reiniciar no painel.
- [x] Guardar e conferir o backup da interface 0.14.2 na AD5X 2 e na cópia local privada.
- [x] Aplicar o PID, a malha e a compensação de vibração na AD5X 2. Conferir os valores ativos e a macro de purga após o reinício do Klipper.
- [x] Validar fisicamente Nova amostra no ajuste isolado. Com PLA do slot 4, imprimir a primeira amostra a 0,100 mm e repetir pelo botão a 0,080 mm. Conferir as duas posições distintas na mesma sessão.
- [x] Confirmar 0,080 mm pelo painel e verificar os aquecedores desligados e a etapa de retirada das amostras.
- [x] Confirmar com o usuário que a mesa foi limpa e a segunda amostra ficou uniforme e sem faixa de purga sobreposta. Conferir o ajuste a 100%, o Z persistido em 0,080 mm e a ausência de resultados pendentes.

## Revisão 0.15.1

- [x] Traduzir os botões dos diálogos do Brasa para português e inglês. Usar destaque de alerta para interromper uma impressão e uma ação única em Sobre.
- [x] Refinar o ícone, a largura e os espaçamentos de Nova amostra. Mostrar a retirada no plural quando houver mais de uma amostra.
- [x] Testar em simulação a abertura e os rótulos nos dois idiomas, o fechamento sem executar comandos e a proteção contra toque duplicado.
- [x] Conferir no painel da AD5X 2 os diálogos de calibração completa, ajuste Z e Sobre. Cancelar pelo botão e pelo fundo e verificar que a impressora ficou parada, com aquecedores desligados.
- [x] Instalar a interface 0.15.1 na AD5X 2 e conferir o backup da versão anterior na impressora e na cópia local privada.

## Revisão 0.16.0 — Sons

- [x] Adicionar Sons a Mais › Preferências, com liga/desliga, volume e teste do alto-falante em português e inglês.
- [x] Validar no simulador os limites do volume, o bloqueio de comandos sem conexão e o teste condicionado ao volume e ao estado do som.
- [x] Instalar a interface na AD5X 2 e validar pelo painel o liga/desliga, o ajuste de 70% para 65% e de volta para 70%, e o disparo do som de teste. Conferir o volume e o estado persistidos no Klipper.
- [x] Conferir a integridade do backup 0.15.1 na impressora e na cópia privada do Mac.
- [x] Avançar na validação do Wi-Fi salvo. A rotina de inicialização recriou, em uma área temporária, as duas redes distintas conhecidas pelo NetworkManager, ambas habilitadas para conexão automática. A reconexão após uma reinicialização real continua no checklist da 0.11.

## Revisão 0.16.1 — Controles e documentação

- [x] Usar um switch nativo para os sons e um seletor para o volume, incluindo o valor já salvo quando estiver fora da escala de 5%.
- [x] Validar em simulação a seleção, o switch, a persistência do valor, os limites e a interface sem conexão.
- [x] Validar os controles na AD5X 2 e preservar a interface 0.16.0 para restauração. O switch desligou e religou os alertas. O seletor alterou o volume de 75% para 80% e restaurou os 75% com persistência.
- [x] Publicar o AD5X Universal e migrar o repositório do Brasa OS, preservando a atribuição ao projeto original e os READMEs em português e inglês.

## Revisão 0.16.2 — Controle deslizante de volume

- [x] Usar um controle deslizante de 0 a 100% com valor ao vivo, gravação ao soltar e restauração do valor anterior ao cancelar o toque.
- [x] Validar o gesto no painel da AD5X 2. O valor persistido continuou em 75% durante o arraste. O Klipper gravou 51% ao soltar e gravou os 75% novamente no gesto de retorno.
