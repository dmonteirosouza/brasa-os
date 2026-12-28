# Brasa OS — checklist de implementação e validação

Atualizado em 2026-12-11. A AD5X 2 está com a candidata **v0.22.0-test.2**, o plugin Brasa **0.21.6** e a recuperação `d6a9e7a6020f9035`. O painel nativo e os módulos novos do Klipper estão ativos no perfil `brasa-refinamentos-0216-final`. O Wi-Fi, o IPv4 e os arquivos de calibração foram conferidos na atualização.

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
- [x] Gerar miniaturas pelo trajeto para G-codes sem prévia incorporada. Na AD5X 2, 19 arquivos tinham miniatura incorporada ou puderam ser renderizados. Os seis arquivos de controle sem extrusão permaneceram com o ícone de arquivo. Conferir as prévias na galeria e manter os G-codes armazenados.
- [x] Usar a miniatura gerada do G-code também na Inicial, em Andamento, em Conclusão e nos detalhes do Histórico. Conferir essas telas, a galeria e os detalhes do arquivo na AD5X 2 com um G-code sem prévia incorporada. Conferir que a galeria ainda mostra as prévias incorporadas dos arquivos do Orca.
- [x] Corrigir a miniatura ausente na Inicial e em Andamento quando o renderizador leva mais de 30 s. Usar a maior miniatura incorporada compatível do fatiador quando disponível. Em bancada, ler o PNG de 140 × 110 da AD5X 2 e simular a chegada da miniatura gerada após 130 s e a troca de arquivo durante a geração.
- [x] Copiar a revisão de miniaturas ao painel e ao serviço Brasa da AD5X 2 com backup conferido. Preservar os processos e o trabalho em andamento.
- [x] Reiniciar a AD5X 2 após o fim da impressão e conferir a miniatura na Inicial e em Andamento enquanto o painel mostra **Preparando**. Validar a imagem incorporada pelo Orca e a imagem gerada pelo Brasa a partir de um G-code sem miniatura. Os ensaios foram feitos sem aquecer ou mover os eixos. Remover os dois G-codes temporários e conferir os quatro arquivos anteriores.
- [x] Preservar as cores do fatiador nas miniaturas. Na galeria da AD5X 2, conferir um G-code sem imagem incorporada com duas cores definidas e trocas de ferramenta. Conferir também um 3MF colorido na galeria e nos detalhes do arquivo. Em bancada, conferir as mesmas cores na prévia da camada e o ícone para projetos sem imagem compatível.
- [x] Mostrar miniaturas geradas em vista isométrica frontal esquerda, com a câmera do HelixScreen usada pelo Kiln. Na AD5X 2, conferir topo, laterais e cores do fatiador na galeria e a miniatura do último cupom na Inicial.
- [x] Padronizar a vista isométrica de Arquivos mesmo com a impressora parada. Na AD5X 2, conferir um G-code com imagem plana incorporada, um 3MF colorido, um STL e um OBJ na galeria. Conferir a mesma vista nos detalhes do G-code e do 3MF antes de imprimir.
- [x] Exibir oito arquivos por página em duas linhas. Na AD5X 2, conferir a leitura das duas linhas de nomes, a abertura do oitavo arquivo, a navegação para a segunda página e as miniaturas isométricas com sombreamento. Conferir o carregamento progressivo e o ícone para arquivos sem geometria imprimível.
- [x] Preparar em segundo plano as miniaturas das páginas seguintes quando a AD5X 2 estiver ociosa. Conferir a geração de uma miniatura antiga com a primeira página aberta e validar as cinco páginas. Dos 35 arquivos, 28 exibiram prévia isométrica e os sete arquivos de teste sem extrusão mantiveram o ícone de arquivo.
- [x] Adicionar «Camada atual» / «Current layer» no Andamento. Desenhar o trajeto da camada a partir do G-code e acompanhar a camada reportada pela impressora. Na AD5X 2, conferir a transição simulada da camada 2 para a 3 com a impressora em repouso.
- [x] Preservar a Inicial do Brasa ao voltar do Andamento aberto pelo cartão da impressão. Na AD5X 2 em repouso, reproduzir a exposição da tela do Kiln, instalar a correção e conferir a abertura e a volta pelo nome e pelo estado da impressão nas capturas do painel.
- [x] Usar a mesma barra lateral do Brasa na Inicial e nos submenus. Conferir no LVGL de bancada a barra e a área de conteúdo e, em simulação, os atalhos entre Andamento, Mais, Movimento, Arquivos, IFS e Ventoinhas. Manter os diálogos sobre a tela de origem.
- [x] Conferir a barra lateral e os atalhos na AD5X 2. Cancelar a confirmação de movimento e, no painel com rede simulada, digitar, mostrar, ocultar e descartar a senha de teste. Instalar a correção do destaque em Arquivos, Histórico e submenus de Mais e verificar o backup por SHA-256.
- [x] Conferir a vista Camada atual durante uma impressão real na AD5X 2. No cilindro de PLA de 100 camadas, confirmar a troca da base entre as camadas 1 e 2 e o trajeto das paredes e do preenchimento gyroid nas camadas seguintes.
- [x] Conferir a galeria, o histórico e o botão Reimprimir no painel em português com tema escuro e em inglês com tema claro.
- [x] Abrir o cupom laranja e vermelho pelo botão Reimprimir do histórico. Conferir a prévia, o mapeamento dos slots 1 e 4, a rejeição de PETG para o PLA e o bloqueio do mesmo slot para duas cores.
- [x] Desvincular a leitura de filamentos das consultas de rede e acelerar a passagem pelos comandos de movimento. Em bancada, publicar o mapa de um G-code sintético de 79,3 MB enquanto uma consulta de rede ainda estava bloqueada, reconhecer a troca no fim do arquivo e recusar com segurança um comando IFS incompatível. Conferir o fluxo de mapeamento e os textos de leitura em PT e EN.
- [x] Instalar a revisão com backup conferido na AD5X 2. Em arquivos de 13,5 MB, publicar o mapa em cerca de 5,1 s para um filamento e 5,8 s para quatro. Na leitura isolada da mesma impressora, comparar 27–36 s da revisão anterior com 1,6–2,5 s da nova. Conferir o estado de leitura, com aquecedores desligados e sem iniciar trabalho.
- [x] Redesenhar **Revisar impressão** com miniatura, tempo do fatiador, camadas, material estimado, cores do arquivo e dos slots e lembrete da mesa livre. Testar a revisão com um, dois e quatro filamentos e conferir o leiaute em PT e EN nos temas claro e escuro em bancada.
- [x] Conferir no painel da AD5X 2 a revisão com um e quatro filamentos, miniatura, contraste das cores e o retorno por **Editar filamentos** com os slots preservados. Corrigir o tipo dos atributos de largura e altura aceitos pelo HelixScreen. Conferir que o mapa do IFS e o último trabalho permanecem iguais após sair.
- [x] Testar em simulação erro de leitura, recuperação da pasta após voltar a conexão e proteção de arquivos removidos no histórico.
- [x] Confirmar no painel que o botão Excluir pede confirmação e que a impressora bloqueia a exclusão durante o trabalho.
- [x] Conferir em simulação que uma impressão cancelada ou com erro não abre o resumo de conclusão.
- [x] Validar a exclusão de um arquivo descartável no painel após a impressão e conferir a atualização da pasta.
- [x] Conferir a revisão de um arquivo PETG de uma cor. O painel manteve a cor branca do projeto, ofereceu o PETG preto do slot 2 e bloqueou os slots PLA. O teste parou na confirmação de envio.
- [x] Conferir em simulação que o seletor bloqueia slots vazios e o botão de pausa fica desabilitado durante o preparo e a troca de filamento.
- [x] Confirmar que o AD5X Universal bloqueia o slot 2 fisicamente vazio da AD5X 1. Instalar a versão 0.1.2 do plugin e validar que um slot escolhido para dois filamentos bloqueia o envio. Conferir em teste a tradução da pausa preparada no fatiador para os dois firmwares.
- [ ] Validar o seletor do Brasa com um slot fisicamente vazio e a troca manual de bobina durante uma impressão com uma cor a mais que os slots físicos.
- [x] Pausar o cupom na terceira camada e retomar pelo painel. Conferir a confirmação de cancelamento e sair sem interromper o trabalho.
- [x] Confirmar o cancelamento de uma impressão dedicada e o registro no histórico. A AD5X 2 passou pelos testes durante o aquecimento e a primeira camada na revisão de cancelamento.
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
- [x] Ligar a etapa **Testes** do assistente à autochecagem e à calibração do painel. Mostrar em PT e EN a conexão do IFS, o resultado da autochecagem e os ajustes disponíveis. Em bancada, conferir o retorno à etapa salva, a confirmação antes de mover e aquecer e a conclusão opcional do assistente.
- [x] Rodar a autochecagem a partir do assistente na AD5X 2. Conferir as etapas no painel, 11 verificações aprovadas, alvos de aquecimento zerados e retorno à mesma etapa do assistente. Abrir Calibração pelo assistente e conferir o retorno sem iniciar amostra.
- [x] Abrir informações, diagnóstico, reinícios e estado das atualizações diretamente em **Mais → Sistema**. Conferir em PT e EN a versão instalada e a mensagem de que a primeira versão pública está pendente.
- [x] Adicionar **Verificar agora** ao cartão de atualizações. Na AD5X 2, consultar o canal estável pelo painel em PT no tema claro e EN no escuro. Confirmar a versão instalada e a ausência de publicação. Em bancada, conferir nova versão, versão atual, falha de consulta, bloqueio com impressora ou atualizador ocupado e descarte da resposta ao sair da tela.
- [x] Atualizar pelo painel com revisão da versão e confirmação em PT e EN. Em bancada, conferir cancelamento, versão e canal desatualizados, pedido duplicado, perda de estado da impressora, impressão ativa ou pausada, retomada pendente e falha de SHA-256. Simular uma impressão iniciada durante o download e outra durante a preparação final. Conferir o envio à recuperação apenas quando o pacote é válido e a impressora está parada.
- [x] Mapear as rotas do Brasa para as rotinas de manutenção e os recursos avançados disponíveis no Fluidd e no menu original. Documentar em PT e EN em [Sinais da AD5X](../../docs/brasa/sinais-ad5x.md).
- [ ] Validar o fluxo de instalação de uma atualização publicada do Brasa pela recuperação.
- [x] Reunir as validações da luz, sensores, IFS e ventoinhas da AD5X 2. Registrar a dependência de câmera para timelapse em [Sinais da AD5X](../../docs/brasa/sinais-ad5x.md).
- [x] Conferir o ciclo automático do timelapse durante uma impressão. A captura por camada e a geração automática passaram na AD5X 2 na etapa de acessórios da 0.21.0.
- [x] Reunir a validação do fluxo de manutenção do IFS. Conferir em bancada a seleção de material, cor e temperatura para carga. Na AD5X 2, a troca de slot, a carga e a ejeção passaram nos testes das revisões 0.21.2 e 0.21.3.
- [x] Validar a persistência das preferências após desligar e ligar a AD5X 2 pela chave. Idioma, tema, assistente e sons (ligados a 70%) permaneceram iguais. A malha e o ajuste Z salvo de 0,080 mm também permaneceram iguais.
- [x] Conferir na tela da AD5X 2 de 800 × 480 a legibilidade e as áreas de toque de **Tela e toque**, **Bico**, **Extração a frio**, **Macros de diagnóstico**, **Console G-code**, **Energia** e **Avisos**. Abrir e voltar nas seis rotas em português claro e inglês escuro e restaurar as preferências do painel.

## AD5X Universal · 0.2.0 e 0.2.1 · Integração com o Orca

- [x] Criar a aba Brasa em PT e EN no Orca original. Conferir na AD5X 2 temperaturas, progresso, quatro slots do IFS e abertura do Fluidd dentro da aba.
- [x] Anunciar a AD5X com Brasa pelo Bonjour. Validar na AD5X 2 a descoberta por nome e a leitura do IFS com a lista manual vazia, preservando a rede e a calibração.
- [x] Consultar o estado e os quatro slots das AD5X 1, 3 e 4 com firmware original, incluindo impressões em andamento.
- [x] Reabrir o Orca após corrigir os avisos repetidos de auditoria. Autorizar a busca local e conferir a AD5X 2 conectada na aba Brasa.
- [x] Corrigir o aviso repetido da assinatura de status e sincronizar a máquina descoberta com o vínculo LAN do Orca. Conferir a seleção de A3 na janela **Imprimir placa** com a AD5X 2 fora do cadastro manual do Universal.
- [x] Enviar o cupom de 12 × 12 × 1 mm pelo caminho de upload do agente em modo de teste. Baixar o arquivo da impressora, conferir o mapeamento para A3 e observar os aquecedores desligados, sem iniciar o trabalho.
- [x] Imprimir o cupom pela janela **Imprimir placa** do Orca original, usando a AD5X 2 descoberta e o PLA branco de A3. Confirmar o nivelamento, o canal 3, as cinco camadas e a conclusão registrada em 9 min 45 s. Restaurar o cadastro manual após o teste.
- [x] Baixar o ZIP público do AD5X Universal e conferir a estrutura de instalação em uma pasta isolada do Orca. Executar a suíte do próprio ZIP. Os 23 testes passaram.
- [x] Conferir após reiniciar que o anúncio local do Brasa resolve a AD5X 2 com o nome salvo e a porta web correta.
- [x] Extrair o ZIP público 0.2.2 em um perfil limpo isolado do OrcaSlicer oficial 2.5.3. Conferir o reconhecimento e o carregamento inicial do plugin nos registros. Pelo código extraído, resolver a AD5X 2 via Bonjour e consultar os quatro slots com cadastro manual vazio.
- [ ] Validar a descoberta simultânea em duas AD5X físicas com Brasa na mesma rede. A rede testada tem uma AD5X com Brasa e três com firmware original.

## Revisão · Brasa OS 0.19.1 e AD5X Universal 0.2.2 · Acompanhamento

- [x] Dar uma linha inteira ao bico, à mesa e à ventoinha em **Andamento da impressão**. Deixar tempo e camada acima, com o IFS abaixo. Conferir o espaçamento no painel de 800 × 480 usando a última impressão concluída.
- [x] Guardar a interface 0.19.0 na AD5X 2 e no Mac. Conferir o SHA-256 das duas cópias e comparar rede, calibração e preferências antes e depois.
- [x] Conferir no Orca original a chama da aba Brasa e a ordem AD5X 1, 2, 3 e 4. Testar a preservação da seleção durante uma atualização da lista.
- [x] Consultar o Moonraker para mostrar tempo decorrido, camada e velocidade da ventoinha da peça. Validar no Orca em PT e EN os 9 min 45 s, 5/5 camadas e 0% de ventilação do último cupom.
- [x] Conferir a leitura ao vivo das três AD5X com firmware original. Testar que a interface omite as métricas adicionais quando o firmware não as fornece.
- [ ] Conferir temperatura da mesa e atualização de camadas durante uma nova impressão na AD5X 2.

## AD5X Universal · 0.2.3 · Sincronização no Orca

- [x] Corrigir em bancada a perda da seleção LAN quando outra impressora fica indisponível. Verificar que o agente mantém a leitura ativa, volta a publicar o estado quando o destino responde e encerra a descoberta quando é descarregado.
- [x] Recarregar o plugin 0.2.3 no Orca oficial com o projeto aberto. Confirmar pela rede que a AD5X 1 responde com os quatro slots do IFS enquanto duas outras impressoras cadastradas estão indisponíveis.
- [x] Selecionar a AD5X 1 na janela **Enviar trabalho de impressão** do Orca oficial com outras impressoras cadastradas indisponíveis. Conferir que ela aparece mesmo durante outro trabalho, com o aviso de ocupada e **Enviar** desabilitado.
- [x] Selecionar a AD5X 2 na mesma janela. Conferir que o Orca termina a sincronização, exibe o PLA do A1 e habilita **Enviar**. Encerrar a conferência sem enviar trabalho.
- [x] Conferir a AD5X 1 livre na aba Brasa do Orca original. O painel mostrou a impressora pronta e os quatro slots de PLA. O diálogo nativo sincronizou, mostrou A1 e habilitou **Enviar**. O diálogo foi fechado sem enviar.
- [ ] Conferir as quatro opções do seletor de mapeamento nativo do Orca com a AD5X 1 livre. A lista expandida ficou fora da captura disponível.
- [x] Ligar a AD5X 3 após o teste com a máquina desligada. Conferir a reconexão no IP cadastrado, os quatro slots pela API e o fim da sincronização com PLA A1 no seletor do Orca. O botão **Enviar** ficou habilitado.
- [x] Reconectar a AD5X 4 ao Wi-Fi. Confirmar que o IP cadastrado responde com a impressora pronta, PLA em A1 e A4 e A2 e A3 vazios.
- [x] Conferir a AD5X 4 no Orca após a reconexão. A aba Brasa listou as quatro impressoras e exibiu os quatro slots da AD5X 4, com A1 e A4 carregados. Na janela de envio, selecionar a AD5X 4 e verificar que a sincronização termina, o PLA do A1 aparece e **Enviar** é habilitado. Fechar a janela sem enviar trabalho.

## AD5X Universal · 0.2.4 · Atualização no Orca

- [x] Exibir a versão instalada, o aviso de nova versão e a ação de download na aba Brasa em PT e EN. Em bancada, testar o renderizador e a consulta com uma versão local simulada. Conferir versão atual, ausência de publicação, pacote ausente e recusa de checksum inválido.
- [x] Em um perfil isolado do OrcaSlicer oficial 2.5.3 no Mac, testar o pacote local da 0.2.4 para a 0.2.5 de bancada. Cancelar a primeira confirmação e conferir que a 0.2.4 continua ativa. Confirmar a substituição, reativar o plugin e verificar a 0.2.5 com as capacidades de conexão e páginas. Comparar byte a byte o cadastro e o histórico de teste.
- [x] Reproduzir a duplicidade ao instalar um pacote local sobre uma pasta copiada manualmente, guardar os dados fora da pasta do plugin e orientar a migração única nos guias em PT e EN.
- [ ] Conferir a consulta e o download do primeiro pacote publicado pelo repositório do AD5X Universal na aba Brasa do Orca original.

## Revisão · 0.20.0 · Brasa como interface principal

- [x] Centralizar cada par de ícone e valor em três colunas iguais em **Andamento da impressão**. Conferir o alinhamento no painel da AD5X 2 com a última impressão concluída.
- [x] Abrir o Brasa automaticamente no início do painel de uma AD5X já configurada. Confirmar na AD5X 2 após reiniciar só a tela.
- [x] Diferenciar a espera inicial de uma conexão indisponível e apontar para **Avisos** em PT e EN. Conferir a transição e o retorno da conexão em simulação.
- [x] Conferir no painel da AD5X 2 o retorno de **Andamento** à tela **Inicial**, a abertura de **Avisos** e o acesso temporário a **Menus da impressora**, com retorno pelo atalho Brasa.
- [x] Verificar o backup da 0.19.1 na impressora e no Mac. Conferir que a atualização do painel preserva a rede, a calibração e as preferências.
- [x] Conferir as rotas de volta na AD5X 2. Andamento e Preferências voltaram à Inicial. Sons voltou a Preferências. Movimento, Calibração, Redes Wi-Fi, Malha, Estabilização e Sistema voltaram a Mais. O assistente voltou à Inicial, retomou na etapa Aparência e foi concluído com as opções atuais. Os atalhos da barra abriram IFS e Ventoinhas dentro do Brasa.
- [x] Voltar da revisão para o mapeamento, os detalhes e a galeria de Arquivos. Abrir os detalhes de uma impressão concluída no Histórico e voltar à Inicial pela galeria. Cancelar a exclusão do cupom e o editor de nome e fechar o teclado de temperatura. As telas de origem ficaram no Brasa, o cupom manteve o mesmo conteúdo e os aquecedores continuaram desligados.
- [x] Repetir a reconexão do Klipper com o Andamento aberto na AD5X 2. O aviso apareceu e fechou sobre a mesma tela, as leituras voltaram e o botão de voltar abriu a Inicial. A captura manteve a interface do Brasa durante a transição. Os detalhes do aviso e o Diagnóstico voltaram à lista de Avisos.
- [x] Iniciar o cupom de PLA do A4 pela galeria da AD5X 2. Durante o preparo, voltar de Ajustes para Andamento, voltar para a Inicial, reabrir o Andamento pelo cartão e fechar a confirmação **Parar impressão?** com **Manter impressão**. O trabalho continuou e as rotas ficaram no Brasa.
- [x] Concluir na AD5X 2 o cupom de cinco camadas em PLA do A4. O Brasa permaneceu à frente nas capturas de preparo, extrusão e conclusão. O resumo abriu sozinho. **Ver andamento** abriu o trabalho concluído, **Voltar** e **Fechar** levaram à Inicial e o Histórico registrou o cupom como concluído em 9 min 58 s. Os aquecedores desligaram ao final.
- [x] Corrigir o estado **Preparando** em G-codes sem `SET_PRINT_STATS_INFO`. Repetir na AD5X 2 o mesmo cupom de cinco camadas em PLA do A4. O Andamento manteve **Preparando** durante a purga na caixa e a linha de purga. Na primeira camada passou a **Imprimindo camadas** e habilitou **Pausar** com o número da camada indisponível no Klipper. O resumo e o Histórico registraram a conclusão em 8 min 15 s.
- [x] Traduzir a ação do teclado numérico que o Brasa abre. Na AD5X 2, conferir **Definir** em português e **Set** em inglês no teclado da mesa. Confirmar 0 °C sem ligar os aquecedores, voltar à Inicial e restaurar o português.
- [x] Substituir o atalho dos menus originais por **Mais → Sistema → Manutenção**, com rotas do Brasa para tela e toque, bico, extração a frio, macros, console G-code e energia.
- [x] Validar a espera na partida a frio da imagem v0.20.4-test.2. A Inicial mostrou **Aguardando o Klipper** e passou a **Pronta**, com as leituras do bico, da mesa e os quatro slots do IFS.
- [x] Documentar a recuperação pelo Brasa e por SSH. Testar a restauração da interface anterior na AD5X 2.
- [x] Desligar e religar a AD5X 2 pela chave com o painel atual. Confirmar o novo boot, o logo do Brasa e a Inicial como primeira interface, pela observação do operador e pelas capturas. O menu nativo do Kiln não apareceu nas duas fases registradas. A AD5X 2 terminou pronta com o perfil atualizado, e os SHA-256 da configuração e do logo permaneceram iguais.
- [x] Preparar o perfil de teste antes de iniciar Klipper, Moonraker e HelixScreen. Conferir em bancada a validação dos arquivos, a reversão de uma montagem incompleta e a recusa de aplicar o perfil depois que um serviço iniciou. Instalar pela recuperação na AD5X 2 e conferir o SHA-256 da imagem gravada e do backup.
- [x] Desligar e religar a AD5X 2 pela chave com o perfil carregado antes dos serviços. O operador confirmou logo → Inicial do Brasa, sem a segunda tela preta de cerca de 40 s. A captura mostrou a Inicial por volta de 49 s após o início do sistema e passou de **Aguardando o Klipper** para **Pronta**. O Kiln não apareceu, os três processos mantiveram os mesmos PIDs até a checagem aos 141 s e os arquivos de configuração conferidos mantiveram os mesmos SHA-256.
- [x] Reiniciar o painel pelo botão **Mais → Sistema → Reiniciar painel** na AD5X 2. Registrar a transição de Sistema para a Inicial do Brasa durante 24 s. O primeiro quadro completo após cerca de 8 s de tela preta já foi do Brasa, e Klipper e Moonraker mantiveram os mesmos processos.
- [x] Trocar de **Escuro** para **Claro** e voltar para **Escuro** pela tela Preferências da AD5X 2. Após cerca de 5 a 6 s de tela preta, a gravação de cada recarga mostrou a Inicial no tema escolhido, sem mostrar o menu nativo do Kiln. Restaurar o tema escuro.
- [x] Reiniciar apenas o serviço Klipper com **Andamento da impressão** aberto na AD5X 2. Nos 40 s gravados, o Brasa manteve a mesma tela atrás do aviso e voltou a mostrar as temperaturas quando o Klipper ficou pronto. Os processos do painel e do Moonraker continuaram os mesmos.
- [x] Usar o visual do Brasa nos avisos do Klipper. Conferir o cartão de desconexão com orientação e os dois botões de reinício em PT e EN. Instalar na AD5X 2 com backup conferido por SHA-256.
- [x] Reiniciar o Klipper uma vez por idioma na AD5X 2. Conferir **Klipper desconectado** e **Klipper reconectado** em PT, e **Klipper disconnected** e **Klipper reconnected** em EN. Nas duas rodadas, o cartão fechou automaticamente, a tela Andamento voltou a mostrar as leituras e os processos do painel e do Moonraker permaneceram ativos. Restaurar o português.

### Auditoria de navegação e controles da interface

- [x] Abrir os oito submenus de Mais na AD5X 2 em português e tema escuro. Conferir a seleção da barra, os atalhos de Inicial, IFS, Ventoinhas e Arquivos e a navegação por Histórico.
- [x] Exercitar em bancada os 106 tipos de ação e as 250 combinações distintas de ação e argumento declaradas no XML do Brasa. Conferir os 11 conjuntos Lua, os 36 testes Python e a validação estrutural do pacote.
- [x] Cobrir em bancada confirmar e cancelar, opções dos seletores, níveis do volume e das ventoinhas, passos dos eixos, calibrações, mapeamento de quatro ferramentas, paginação, teclado, retomada e bloqueios por mudança de estado.
- [x] Traduzir os botões dos editores de **Teclado do sistema** e **Nome da impressora**. Conferir no painel da AD5X 2 **Confirmar / Cancelar** em PT e **Confirm / Cancel** em EN com preferências isoladas. Validar a confirmação e o cancelamento do nome de teste e a devolução da senha fictícia ao formulário de Wi-Fi.
- [x] Instalar a correção dos editores na AD5X 2, com backup conferido por SHA-256. Confirmar que apenas o painel reinicia e que Klipper e Moonraker seguem ativos com os mesmos processos.

## Revisão · 0.20.1 · Andamento e partida do painel

- [x] Agrupar as temperaturas em um cartão e dar à ventoinha uma leitura separada. Conferir no painel de 800 × 480 os três rótulos, os valores centralizados e o fluxo de **Ajustes → Andamento** com uma impressão concluída.
- [x] Reiniciar apenas o Moonraker com a AD5X 2 parada. Conferir que Andamento permanece aberto, mostra a orientação para **Avisos** quando perde a conexão e recupera temperatura, camada, miniatura e IFS. O processo do Klipper continuou ativo.
- [x] Conferir o backup da 0.20.0 na impressora e no Mac, e comparar rede, preferências e calibração antes e depois da atualização.
- [x] Preparar a integração nativa para montar o Brasa antes da primeira atualização da tela. Conferir a aplicação do patch sobre a versão do HelixScreen usada pelo firmware e simular o fim do assistente nativo, a abertura do Brasa e a saída deliberada para os menus de recuperação.
- [x] Compilar o painel para a AD5X e executar o binário temporariamente na AD5X 2. Em dois reinícios do painel, a primeira tela completa capturada foi a Inicial do Brasa. A comparação com o painel anterior mostrou a interface da base durante cerca de três segundos. Restaurar o binário anterior e conferir a continuidade do Klipper e os dados de rede, calibração e preferências.
- [x] Validar a partida a frio com a imagem completa na AD5X 2 configurada. As capturas mostram a tela de boot do Brasa abrindo diretamente a Inicial.
- [x] Desativar o convite nativo **Optimize Your Printing** pelo ajuste persistente do próprio HelixScreen. Conferir a configuração inicial em bancada e validar na AD5X 2 que a Inicial abre sem o convite após reiniciar o painel e após reiniciar o sistema.
- [x] Medir o reinício normal do sistema com o perfil de teste de retomada. A captura remota mostrou o logo Brasa, depois a Inicial e o estado pronto. O slot ativo, a calibração e a configuração da impressora foram preservados.
- [ ] Medir a partida a frio com o perfil de teste de retomada. O operador observou demora no logotipo e uma tela preta antes de a Inicial voltar. A AD5X 2 voltou com o ponto salvo e a opção de retomar disponível. No corte do cilindro a 3 s, o operador voltou a observar uma tela preta breve e o som de início antes de aparecer o aviso do Brasa.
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
- [x] Conferir visualmente a tela **Brasa OS — Recovery** na AD5X 2 e voltar por **Boot main OS**. Depois, repetir a partida pela chave. O operador viu o logotipo seguido diretamente pela Inicial e o acompanhamento confirmou o painel conectado.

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
- [x] Guardar a interface e a configuração anteriores à validação de manutenção. Conferir o SHA-256 na AD5X 2 e no Mac. Verificar que a configuração principal, o ajuste Z, a posição da caixa de purga e os materiais do IFS foram preservados.
- [x] Mapear o que ainda exige os menus originais na AD5X 2. Na Inicial, pré-aquecimento por material e luz da câmara fora de uma impressão. Em **Ferramentas**, parada de emergência, reinícios, extração a frio, macros e console. Em **Configurações**, tela e toque, bico, caixa de purga, estabilização da mesa e reposição automática do filamento.
- [x] Adicionar **Inicial → Aquecimento e luz** em PT e EN. Em simulação, conferir o interruptor da câmara, o seletor de material, as leituras e os alvos do bico e da mesa, a confirmação de pré-aquecimento e a ação de desligar os aquecedores. Conferir bloqueios durante preparo, impressão, pausa, retomada, calibração, operação do IFS e perda de conexão, inclusive se o estado mudar antes da confirmação.
- [x] Conferir **Aquecimento e luz** em PT e EN no painel de 800 × 480 da AD5X 2. O interruptor acionou a saída da luz e voltou ao estado inicial. A confirmação de pré-aquecimento PLA acionou os alvos de 220 °C no bico e 60 °C na mesa. O botão de desligar zerou ambos.
- [x] Adicionar **IFS → Reposição automática** em PT e EN. Em bancada, conferir o interruptor, as três regras de cor, a lista de reservas calculada pelo firmware, o descarte ao fechar e a gravação explícita quando o IFS estiver livre. Simular firmware antigo, desconexão, impressão, retomada e alteração por outro cliente durante a edição.
- [x] Conferir a tela de reposição no painel da AD5X 2. Fechar com alterações sem salvar e conferir a regra anterior. Salvar **Qualquer cor**, reiniciar o Klipper e conferir a persistência e as reservas A1 ↔ A4 para PLA.
- [x] Simular a falta de PLA no A1 com o A4 disponível e PETG no A2. Conferir que a troca só é acionada durante a impressão e que o fluxo pausa, escolhe o A4, remapeia T0 e retoma uma vez.
- [x] Na AD5X 2, esgotar o trecho de PLA laranja do A1 durante a impressão e conferir a perda de presença na entrada do IFS, a pausa automática na camada 16/34 e a escolha do PLA vermelho do A4. O recolhimento falhou porque o sensor do cabeçote continuou detectando filamento. Cancelar a amostra, verificar os aquecedores desligados e restaurar a regra de reposição anterior.
- [x] Corrigir em bancada a remoção do trecho final após o esgotamento de um slot. Conferir a extrusão do trecho na caixa de purga até o sensor liberar, o limite se o sensor continuar ocupado, a recusa se faltar leitura ou a reserva mudar e a ordem de carregamento, remapeamento e retomada. Passaram 14 testes de regressão do IFS.
- [x] Na AD5X 2, remover na caixa de purga a sobra do A1 que ficou após a falha anterior. O sensor do cabeçote liberou após 690 mm de extrusão comandada. Conferir cabeçote vazio, IFS livre e alvos de aquecimento em zero.
- [x] Repetir na AD5X 2 com PLA laranja no A1 e PLA vermelho no A4. Após o corte, o IFS pausou na camada 25/34, liberou o sensor após 675 mm de extrusão comandada na caixa de purga, detectou filamento do A4 no cabeçote e remapeou T0. O G-code retomou sozinho após cerca de 4 min. Conferir os aquecedores desligados e a restauração da preferência anterior de reposição. Manter a correção instalada com backup verificado para reversão.
- [x] Comparar o G-code da AD5X 2 com o arquivo verificado e o cilindro original. A amostra usa as primeiras 34 das 100 camadas. As duas camadas de fechamento do cilindro original ficam a 19,8 e 20 mm. A amostra termina aberta a 6,8 mm, como na miniatura.
- [x] Cruzar o log e o G-code do cupom incompleto. A pausa e a retomada ocorreram no mesmo byte da camada 25, e o arquivo executou até a camada 34. O primeiro movimento após a pausa já tinha extrusão de impressão, e a purga havia terminado com um recuo de 3 mm. Restaurar o estado do G-code preservava a coordenada E, deixando o recuo físico para ser compensado na peça. O sensor registrava presença de filamento durante a retomada. A causa de toda a perda de altura segue em investigação.
- [x] Validar em bancada a reposição dos 3 mm dentro da caixa antes da última limpeza, apenas na última rodada da reposição automática. Conferir normalização dos fatores de velocidade e fluxo com o cabeçote vazio, confirmação da reserva na entrada e no cabeçote e manutenção da pausa se a leitura falhar. Passaram 18 testes do IFS e 9 da caixa de purga, incluindo a renderização da macro de troca normal e automática.
- [x] Instalar na AD5X 2 a compensação do recuo após a purga. Verificar o SHA-256 do backup no Mac e na impressora, conferir os arquivos ativos e confirmar a macro carregada pelo Klipper. Manter disponível a versão anterior para reversão.
- [x] Repetir a reposição A1 → A4 na AD5X 2 com a correção instalada. O IFS pausou na camada 8/34, liberou a sobra do A1 após 675 mm de extrusão comandada, confirmou a reserva na entrada e no cabeçote e remapeou T0. O operador viu fluxo contínuo do PLA vermelho na caixa e deposição na peça na volta. O G-code retomou no mesmo ponto, e o histórico registrou 34/34 camadas. Conferir aquecedores desligados e restaurar a preferência de reposição anterior.
- [x] Conferir a continuidade da parede após a reposição. Na AD5X 2, o operador confirmou que a parede vermelha seguiu contínua até a borda aberta prevista no arquivo.
- [ ] Medir a altura final da amostra fria e comparar com os 6,8 mm programados.
- [x] Após o teste, conferir o PLA vermelho do A4 em purga isolada a 220 °C. O operador observou fio contínuo durante 30 mm de extrusão comandada. Os aquecedores foram desligados ao final.
- [x] Mostrar no Andamento os slots de origem e destino, as etapas da reposição automática e a orientação para falha em PT e EN. Em bancada, conferir o indicador, as etapas concluídas, em curso e pendentes, o aviso de filamento preso e a retomada de pausas comuns.
- [x] Bloquear a retomada manual no Klipper durante a reposição ou enquanto a alimentação ainda precisa ser recuperada. Em bancada, conferir a recusa pelo comando do aviso nativo e por M24, sem movimento, e a retomada automática após confirmação da reserva.
- [x] Instalar a tela e o bloqueio na AD5X 2 com backup verificado. Conferir a Inicial, a abertura de Andamento com a máquina parada e a leitura do estado de reposição após reiniciar os serviços.
- [x] Conferir a linha de etapas do Andamento durante uma troca real na AD5X 2. Na camada 28, o painel mostrou a pausa, a retirada da sobra, a carga da reserva, a purga e a conferência dos sensores. O botão ficou em **Aguarde**. A impressão retomou automaticamente no mesmo ponto com o PLA do A4 e terminou na camada 34/34.
- [x] Na AD5X 2, corrigir a seta que aparecia como quadrado no título da reposição. Conferir **A1 para A4** no painel e testar **A1 to A4** em bancada.
- [x] Na AD5X 2, provocar uma falha controlada antes de alimentar o A4, com o cabeçote já vazio. Ver **Falha na troca** e **Carregar reserva** marcada como falha. Habilitar o aviso nativo para o ensaio e tocar em **Resume Print**. Conferir a recusa no Klipper e a posição do cabeçote e do arquivo preservadas. Cancelar o cupom, restaurar o perfil e a preferência anteriores e conferir os aquecedores desligados.
- [x] Corrigir no código do HelixScreen o aviso nativo que aparece após a tentativa de retomar. Em teste isolado em C++, reproduzir com os dados gravados da AD5X 2 a indicação incorreta de falta de reserva e conferir em PT e EN que o aviso identifica a falha de A1 para A4 e informa que a impressão está pausada. Conferir que atualizações parciais preservam o aviso e que o fim da falha limpa os slots registrados.
- [x] Conferir em bancada que o aviso de falha segue o idioma escolhido no Brasa. Testar Brasa em PT com o idioma nativo em EN e Brasa em EN com o idioma nativo em PT.
- [x] Compilar e instalar o HelixScreen atualizado na AD5X 2 com backup verificado no Mac e na impressora. Conferir o SHA-256 do executável ativo, o perfil configurado para a próxima partida e a tela Inicial em estado **Pronta**, com os aquecedores desligados.
- [x] Repetir a falha controlada na AD5X 2 com o Brasa em PT. Conferir no aviso nativo a descrição da falha de A1 para A4 e a orientação em português. Tentar retomar pelo painel, conferir a recusa do Klipper e verificar que o cabeçote e a posição do arquivo ficaram no mesmo ponto. Cancelar a amostra e conferir os alvos de aquecimento em zero.
- [x] Repetir a falha controlada na AD5X 2 com o Brasa em EN. Conferir a descrição nativa de A1 para A4 e a recusa do Klipper, com cabeçote e arquivo na mesma posição da camada 15. Cancelar a amostra e verificar os alvos de aquecimento em zero. Restaurar o Brasa em PT, o perfil instalado e a regra de reposição anterior, e verificar novamente o SHA-256 do painel em execução.
- [x] Localizar o título, os botões e a recusa de retomada do aviso nativo do IFS conforme o idioma do Brasa. Em bancada, reproduzir a recusa gravada, conferir PT e EN e verificar que o aviso genérico continua disponível para a bobina externa.
- [x] Reproduzir a falha gravada de A1 para A4 na tela física da AD5X 2 em PT e EN. Conferir um único aviso em cada idioma, mesmo com a opção de diagnóstico do aviso genérico ligada. Tocar em **Retomar** e **Resume**, conferir as mensagens e verificar que o simulador recebeu os comandos e que a posição real e os alvos de aquecimento ficaram iguais.
- [x] Instalar o painel localizado na AD5X 2 com backup verificável. Conferir o SHA-256 do executável em uso, o perfil da próxima partida e a Inicial em PT. Referenciar X a frio e verificar pela telemetria a ida e a volta de 1 mm, com Y e Z preservados e os dois aquecedores desligados.
- [x] Adicionar **Mais → Estabilização da mesa** em PT e EN. Em bancada, conferir o interruptor da espera automática, a temperatura atual e o alvo, as medições salvas por temperatura e o bloqueio durante outras operações. Confirmar que a preferência preserva as medições e a espera definida no arquivo de impressão.
- [x] Abrir **Mais → Estabilização da mesa → Medição da mesa** em PT e EN, escolher de 60 a 110 °C e confirmar a mesa vazia. Em bancada, conferir temperaturas e etapas ao vivo, reabertura do andamento e recusa com mesa quente ou outra operação em curso. Simular a parada enquanto bico ou mesa aquecem e entre pontos de sondagem. Verificar os alvos a zero, a preservação das medições anteriores e a rejeição de uma parada que se refere a outra calibração.
- [x] Conferir a tela de estabilização no painel da AD5X 2. Desligar a espera automática, reiniciar o Klipper e verificar que o interruptor manteve a configuração.
- [x] Na AD5X 2, interromper a medição a 60 °C pelo painel durante o aquecimento do bico. Conferir a etapa **Interrompida**, os dois alvos em zero e a ausência de medição salva.
- [x] Concluir a medição da mesa a 60 °C na AD5X 2. O painel mostrou as etapas e salvou resultado estável após oito rodadas de cinco pontos, com 2 min nos cantos e os dois alvos de aquecimento em zero. Conferir o resultado em **Medições salvas** e preservar o ajuste Z e a malha do uso normal.
- [x] Adicionar **Mais → Movimento → Caixa de purga** em PT e EN. Em bancada, conferir a prévia X/Y em passos de 0,1 e 1 mm, a referência de fábrica, a confirmação do primeiro movimento, os limites dos eixos e a gravação explícita. Verificar que descartar ou deixar a sessão expirar preserva a posição salva e que o ajuste fica bloqueado durante impressão, atividade do IFS ou aquecimento.
- [x] Conferir a caixa de purga em PT e EN na AD5X 2 com backup da posição. Confirmar visualmente o alinhamento, conferir movimentos de 0,1 mm em X e 1 mm em Y, descartar uma prévia e verificar uma posição de teste após reiniciar o Klipper. Restaurar a referência original X 52,5 e Y 230,0 mm pelo painel.
- [x] Abrir as seis rotas de **Manutenção** no painel de 800 × 480 da AD5X 2 em PT e EN, nos temas claro e escuro. Conferir ícones, textos, seletores e o retorno para **Manutenção**, **Sistema** e **Inicial** com a barra do Brasa.
- [x] Padronizar o espaçamento vertical dos cartões e das ações do painel. Conferir **Mais**, **Sistema** e **Manutenção** em PT e EN nos temas claro e escuro. Conferir **Sons**, **Andamento** e **Ajustes** em PT escuro e EN claro, e **Arquivos**, **IFS** e **Movimento** em PT escuro. Comparar os eventos de toque com o backup e validar com a impressora em repouso.
- [x] Na AD5X 2, salvar repouso em 5 min e alternar o interruptor de repouso durante a impressão com a máquina em espera. Conferir os valores gravados e restaurar **Nunca** e o interruptor desligado. Exibir a indicação de iluminação liga/desliga no painel de brilho fixo.
- [x] Executar **Fins de curso** nas macros e enviar `M105` pelo teclado e pela confirmação do Console G-code. Conferir as respostas na tela e os alvos do bico e da mesa em 0 °C.
- [x] Selecionar 0,60 mm na tela do bico e cancelar a confirmação, preservando o diâmetro de 0,40 mm. Na preparação da extração a frio, conferir o seletor de material e reduzir e restaurar a temperatura de aquecimento em 5 °C sem iniciar a rotina.
- [x] Em bancada, conferir as confirmações de manutenção, as recusas durante ocupação ou aquecimento, o cancelamento de extração em andamento e o descarte do comando quando a tela fecha antes da resposta de estado.
- [x] Em PT e EN, nos temas claro e escuro, abrir a calibração do toque em tela cheia, exibir o primeiro alvo e cancelar mantendo o toque pressionado. Conferir a volta para **Tela e toque** e comparar os dados de calibração e faixa do sensor com os do backup.
- [x] Abrir e cancelar a confirmação de **Desligar impressora** pelo menu **Energia** na AD5X 2.
- [x] Confirmar **Reiniciar impressora** pelo menu **Energia**. Na primeira tentativa o carregador recusou o nome com ponto do perfil de teste. Corrigir o nome, repetir com o binário final e conferir o perfil montado antes do Klipper, a Inicial do Brasa em PT no tema escuro e a impressora pronta com os aquecedores desligados.
- [x] Na AD5X 2, conferir o backup da calibração de toque e abrir a tela de início da rotina pelo menu **Tela e toque**, com a impressora em repouso.
- [x] Concluir a calibração com toques no painel físico da AD5X 2. O operador confirmou a precisão na prévia e aceitou. Após reiniciar apenas o painel, conferir a mesma calibração e faixa do sensor gravadas, a Inicial do Brasa em estado **Pronta** e Klipper e Moonraker ativos.
- [x] Na AD5X 4, repetir a etapa inicial de toque com o mapeamento de fábrica. Em `v0.22.0-test.3.toque.3`, o primeiro toque físico abriu o alvo. **Continuar** foi liberado após a calibração, e o operador confirmou a precisão na prévia. A nova calibração foi gravada e o painel voltou à Inicial do Brasa após restaurar o assistente já concluído.
- [x] Na AD5X 4 com `v0.22.0-test.3.toque.4`, iniciar a calibração com toques remotos, conferir o primeiro alvo e chegar à prévia. Ao tocar em **Continuar**, confirmar a gravação da faixa de toque e a abertura de **Configuração inicial → Idioma** do Brasa com **Português** e **English**. Restaurar e conferir a calibração física, a malha e o ajuste Z salvos.
- [ ] Repetir a primeira calibração com toques físicos na AD5X 4 e confirmar o alinhamento na prévia e a transição para **Configuração inicial → Idioma**. Teste adiado a pedido do operador.
- [x] Antes de atualizar a AD5X 2 para `v0.22.0-test.3.toque.4`, verificar por SHA-256 os backups do sistema principal, da recuperação e das configurações na impressora e no Mac. Confirmar que o sistema salvo corresponde ao pacote de retorno `v0.22.0-test.3.toque.3`.
- [x] Instalar `v0.22.0-test.3.toque.4` na AD5X 2 pela recuperação com o pacote verificado na memória interna, após a tentativa de envio pela rede ficar indisponível. Conferir a Inicial do Brasa, o Wi-Fi, a calibração do toque, a malha e o ajuste Z. Na aba **Brasa** do OrcaSlicer 2.5.4, confirmar que o AD5X Universal 0.2.5 mostra as duas impressoras conectadas com o firmware `v0.22.0-test.3.toque.4`.
- [x] Medir a malha 5 × 5 da AD5X 4 com a mesa a 60 °C. A amplitude foi de 2,815 mm, ante 2,809 mm da malha salva. Preservar a malha salva e usar a medição temporária na amostra de primeira camada.
- [x] Imprimir duas amostras de primeira camada em PLA do A1 da AD5X 4. A primeira, com ajuste Z de 0,100 mm, apresentou frestas ou bordas levantadas. A segunda usou 0,060 mm. Encerrar a rotina com os aquecedores desligados e conferir que a malha salva e o ajuste Z de 0,020 mm foram preservados.
- [x] Inspecionar as linhas e as bordas da segunda amostra da AD5X 4. O operador confirmou linhas mais unidas e bordas firmes. A amostra ficou próxima da qualidade esperada.
- [x] Conferir a preparação da **Extração a frio** na AD5X 2 em repouso, com PLA do A4 no cabeçote, pressão desligada e os aquecedores em zero. Em bancada, passar os 21 testes isolados da rotina, incluindo alimentação, resfriamento, nova tentativa e limpeza ao cancelar.
- [ ] Validar a extração a frio completa com um bico e filamento adequados. Teste físico adiado a pedido do operador. A preparação foi fechada com os aquecedores em zero e o A4 no cabeçote.
- [x] Em bancada, testar a seleção de 0,40 para 0,60 mm em **Bico**. Conferir confirmação e cancelamento em PT e EN, bloqueios e recusa se a configuração local mudar. Conferir a escrita em `nozzle.cfg`, o pedido de reinício do Klipper e o diâmetro lido após recarga simulada. Preservar o valor salvo diante de falha de escrita.
- [x] Em bancada, testar **Energia → Desligar impressora** em PT e EN. Conferir confirmação, cancelamento, bloqueios e aviso de falha. Simular a solicitação do Moonraker e confirmar que o agente responde antes de chamar o desligamento. Conferir recusas por impressão, pausa, estado desconhecido, início incompleto e gravação da recuperação, além da remoção do pedido sem resposta.
- [ ] Trocar o bico na AD5X 2 e conferir pelo seletor o diâmetro em uso após o reinício do Klipper. Teste físico adiado.
- [x] Confirmar **Energia → Desligar impressora** na AD5X 2. Conferir o registro do agente, a saída da rede e a nova partida pela chave. A Inicial do Brasa voltou em **Pronta**, com os aquecedores em zero.
- [x] Em **Mais → Sistema → Diagnóstico**, mostrar a câmera da câmara e a configuração do timelapse em PT e EN. Simular painel remoto como única entrada, câmera desativada, uma e duas câmeras, plugin ausente ou com falha, configuração desligada, configuração ativa com a câmera correta e seleção incorreta.
- [x] Conferir em bancada o envio sem imprimir pelo AD5X Universal. O controle de timelapse do Orca segue para a API Flashforge nos dois estados. No Brasa, a configuração é consultada no Moonraker e ajustada pelo Fluidd.
- [x] Instalar o Diagnóstico atualizado na AD5X 2 com backup conferido. Em repouso, conectar a Logitech C270, reiniciar apenas o serviço de câmera e conferir o cadastro separado do painel remoto, quadros ao vivo e uma foto JPEG de 1280 × 720. Conferir **1 câmera habilitada** e **Plugin inativo** no painel em PT e EN.
- [x] Após o desligamento pelo menu **Energia** e a partida pela chave, conferir o retorno automático da webcam no Moonraker e capturar outro JPEG de 1280 × 720 pelo endereço da câmera.
- [x] Instalar o plugin de timelapse 1.0.2 do catálogo na AD5X 2 com backup conferido. Configurar a Logitech C270 no modo por camada, com estacionamento desligado. Com a impressora em repouso, capturar 12 quadros pelo comando de camada e gerar um MP4 H.264 de 1280 × 720. Conferir a listagem no Moonraker e decodificar o vídeo no Mac. Conferir a indicação de gravação ativa no Brasa em PT e EN e deixar a gravação desativada ao encerrar o teste.
- [x] Imprimir um cupom genérico de cinco camadas em PLA vermelho do A4. A C270 capturou um quadro por camada com estacionamento desligado. Conferir a conclusão no Brasa e no histórico, a geração automática do MP4 e a reprodução no Mac a 1280 × 720. Restaurar a gravação desativada e conferir os aquecedores em zero. A borda da mesa encobriu o cupom no enquadramento do teste.
- [x] Em bancada, validar a captura na caixa de purga com o estacionamento do Fluidd desligado. Usar a posição salva, testar a limpeza antes da foto, aguardar um JPEG completo e retornar ao XY, Z e estado de extrusão anteriores. Conferir a volta após falha da câmera, o bloqueio fora da impressão ou sem altura livre e a rejeição de chamadas duplicadas da mesma camada. Fatiar no Orca e conferir uma chamada por camada concluída, inclusive a última.
- [x] Na AD5X 2, conferir a captura estacionada na caixa durante 23 camadas de um cubo em PLA. Confirmar 23 fotos, zero perdas e o bico na posição salva. O operador pediu parada normal após observar fios na peça. Gerar manualmente o MP4 parcial, decodificar os 28 quadros a 1280 × 720 e confirmar os dois aquecedores desligados.
- [x] Usar a borracha de limpeza após a purga e antes de voltar à posição da foto. Em bancada, conferir a sequência, os limites da borracha, o retorno à peça e a preservação da extrusão.
- [x] No Orca, trocar a tela embutida do Fluidd pelo painel do Brasa. Conferir a câmera da AD5X 2, o progresso, a camada, o IFS e as temperaturas. Abrir **Timelapses**, reproduzir o MP4 parcial e conferir o link de download em PT e EN.
- [x] Na AD5X 2, instalar a limpeza com uma passagem pela borracha, com backup. Conferir a trajetória real X65–78/Y230 antes da foto. Cancelar a pedido na camada 10, após 9 capturas e zero perdas. O operador viu fiapos presos depois da borracha e os aquecedores desligaram após o cancelamento.
- [x] Usar a limpeza da borda da caixa e duas passagens pela borracha no timelapse, com retração de 3 mm antes da limpeza. Conferir a sequência e os limites em bancada e instalar na AD5X 2 com backup.
- [x] Melhorar **Brasa → Timelapses** com miniaturas, data e tamanho. Conferir no Orca a seleção e a confirmação de remoção. Remover um vídeo sintético e sua miniatura pelo mesmo caminho do agente e verificar que os demais arquivos permaneceram acessíveis.
- [x] Mostrar no plugin Brasa as etapas da impressão em PT e EN. Conferir no Orca os estados ativo, concluído e pendente durante o preparo na AD5X 2 e o estado interrompido em bancada.
- [x] Criar um cubo de 10 mm com o perfil atual de PLA de 0,20 mm do Orca. Enviar à AD5X 2 pelo AD5X Universal com **Timelapse** e nivelamento ligados. Conferir que o G-code recebido usa o A4 vermelho, tem miniatura e pede 50 capturas. Em bancada, conferir que **Timelapse** desligado remove as chamadas e desativa a gravação antes de iniciar.
- [x] Na AD5X 2, conferir o movimento da limpeza dupla e a captura estacionada em uma impressão enviada pelo Orca. O operador observou melhora na limpeza e relatou que ainda ficaram fiapos vindos da limpeza em algumas camadas. A impressão parou a pedido na camada 16, com 16 fotos, zero perdas, os aquecedores desligados e o MP4 parcial gerado manualmente.
- [x] Compactar o painel do Orca em **Resumo**, **Etapas** e **Timelapses**. Conferir no Orca em PT e EN a câmera, os indicadores do resumo, a camada interrompida e o vídeo recém-gerado. Conferir os três painéis em bancada, incluindo a largura de 376 px sem corte horizontal e a interrupção do vídeo ao sair da galeria.
- [x] Mostrar as etapas no **Resumo** do Orca junto com a impressão e a câmera. Conferir o destaque da etapa ativa em bancada, o estado interrompido do último cubo em PT e EN e o acesso à galeria. Conferir o leiaute de três colunas no desktop e duas a 376 px.
- [x] Preservar as etapas observadas por impressora e execução no **Resumo** ao recarregar o plugin e ao fechar e reabrir o Orca. Na AD5X 2, usei a captura de uma impressão já interrompida na camada 16 de 50. Após a recarga e após reabrir o Orca, o Resumo manteve sete etapas concluídas, a última como **Interrompida** e a estabilização da mesa como **Sem registro**. Conferi os estados em PT e EN, sem iniciar outra impressão.
- [x] Validar em bancada a recuperação do histórico durante a impressão e após o cancelamento. Conferir que uma segunda execução do mesmo arquivo ou outra impressora recebe apenas as próprias etapas e que o painel ainda acompanha o trabalho com o cache ilegível ou o histórico do Moonraker indisponível.
- [x] Adicionar ícones ao seletor de impressora, às abas, às leituras de impressão, à câmera e às ações de **Timelapses**. Conferir o Resumo e a galeria da AD5X 2 no Orca oficial em PT e EN. Em bancada, distinguir carregamento, galeria vazia e falha de consulta e conferir o leiaute claro a 1.100 px e escuro a 376 px.
- [x] Simular a conclusão de uma impressão com as 16 fotos já capturadas pela AD5X 2 com a limpeza dupla. Em uma execução isolada na impressora, confirmar que o evento de fim aciona a renderização, que o MP4 H.264 de 1280 × 720 tem 21 quadros (cinco repetições da foto final) e que a miniatura corresponde à última foto. Conferir a ausência de renderização automática no cancelamento ou com a gravação desligada. O teste usou cópias temporárias e preservou a galeria.
- [x] Retirar a purga de filamento a cada foto. Retrair 3 mm antes de sair da peça, fazer as duas passagens pela borracha e repetir a limpeza da borda depois da foto. Em bancada, simular o trajeto com as macros lidas da AD5X 2 e conferir a posição da foto, os limites, a reposição dos 3 mm só ao voltar à peça e o retorno também quando a câmera falha.
- [x] Instalar a sequência revisada na AD5X 2 com backup e SHA-256 conferidos. Enviar o cubo de 10 mm pelo Orca no PLA do A4, com o mesmo trajeto do teste anterior, nivelamento e Timelapse ligados. Concluir as 50 camadas em 24 min 11 s. A telemetria registrou o retorno da limpeza nas 50 capturas e o avanço do extrusor em cada uma das 49 transições para a camada seguinte.
- [x] Conferir no Orca o MP4 gerado automaticamente após concluir o cubo. O Klipper registrou 50 fotos na caixa de purga e nenhuma perda. O vídeo H.264 de 1280 × 720 foi decodificado em 55 quadros, incluindo cinco repetições no fim. A miniatura era idêntica à foto da camada 50, e o último quadro do vídeo correspondia à mesma foto.
- [x] Preparar a mesma placa 3MF em bancada e conferir que o AD5X Universal chama a captura depois da retração e da limpeza do Orca nas 49 transições. A captura final continua antes de `PRINT_END` e usa a retração já feita pelo Orca. Conferir a sequência anterior para arquivos em extrusão absoluta ou sem uma retração reconhecível.
- [x] Emular as macros e o estado de movimento do Klipper da AD5X 2 em bancada. Fazer uma passada na borracha antes da foto e outra depois de devolver na caixa apenas os 2 mm da retração extra do Brasa. Conferir que a volta termina sem extrusão sobre a peça, com a retração do Orca, posição e ajustes de fluxo e velocidade preservados, inclusive quando a câmera falha.
- [x] Instalar as duas revisões anteriores com backup e repetir o cubo na AD5X 2 pelo Orca. A telemetria confirmou a reposição na caixa nas duas primeiras capturas e o avanço do extrusor nas 49 transições. O cubo concluiu em 24 min 55 s com 50 fotos e zero perdas. O Orca mostrou o MP4 automático a 1280 × 720 e a comparação dos quadros confirmou a foto da camada 50 no fim do vídeo.
- [x] Fechar o resumo de conclusão de um trabalho anterior assim que uma nova impressão começa. Em bancada, validar a passagem para Andamento ao reimprimir o mesmo arquivo e ao iniciar outro arquivo. Conferir que o novo trabalho ainda abre seu próprio resumo ao concluir. Instalar no painel da AD5X 2 com backup e confirmar o retorno à Inicial após reiniciar apenas o painel.
- [x] Mostrar as etapas do Orca em uma lista de cima para baixo, com o marcador à esquerda e o estado à direita. Conferir o leiaute no Orca com a AD5X 2 e em bancada em PT e EN, em larguras de 1.100 px e 361 px.
- [x] Arquivar no Mac oito G-codes de teste antigos da AD5X 2, conferir o SHA-256 de cada cópia e remover as cópias da impressora com a máquina parada. Liberar 8.220.863 bytes de G-code e conferir o inventário de 47 para 39 arquivos.
- [x] Arquivar e remover 38 G-codes de teste da AD5X 2. Conferir o SHA-256 das cópias no ZIP, liberar 4.294.375 bytes de G-code e verificar o inventário de 42 para 4 arquivos. A impressão em curso e os demais arquivos foram preservados.
- [x] Adaptar ao timelapse o retorno levantado da troca de cor, mantendo 0,8 mm de retração extra da caixa até a desretração do Orca. Em bancada, conferir na mesma placa as 49 reposições junto à desretração do fatiador, o retorno sem avanço de filamento no trajeto e a captura da última camada. Simular falha da câmera, troca de arquivo com reposição pendente e tentativa duplicada de repor o filamento.
- [x] Inspecionar o cubo concluído após a revisão que repõe os 2 mm na caixa. O operador confirmou fiapos presos à peça e irregularidades nas paredes ou na costura. A foto da camada 50 mostrou fiapos no topo e material acumulado na lateral.
- [x] Instalar a revisão dos 0,8 mm na AD5X 2 e no AD5X Universal no Orca com os backups conferidos. Verificar Klipper pronto, comando de captura registrado e aquecedores desligados após a instalação.
- [x] Concluir o cubo de 50 camadas na AD5X 2 pelo Orca com a revisão de retração extra. No primeiro retorno, medir 1,2 mm repostos na caixa e 0,8 mm retidos durante o deslocamento. A telemetria registrou o avanço do extrusor nas 49 transições. O painel mostrou o resumo do cubo correto em 24 min 59 s.
- [x] Confirmar 50 fotos e zero perdas com a retração extra. Conferir o MP4 automático na galeria do Orca a 1280 × 720 e decodificar 55 quadros. Comparar a miniatura e o último quadro do vídeo com a foto da camada 50.
- [x] Inspecionar o cubo impresso com a retração extra de 0,8 mm. O operador confirmou fiapos presos à peça e falhas ou caroços nas paredes ou na costura.
- [ ] Retomar os testes de timelapse depois. Comparar o acabamento com uma impressão da mesma placa sem timelapse, corrigir os fiapos e as irregularidades e validar na AD5X 2.

- [x] Medir na AD5X 2 a pré-carga do PLA no A1 com o A4 no bico. A 2.100 mm/min, o avanço começou 5,0 s após a detecção e o IFS liberou o slot 18,6 s depois (23,6 s desde a detecção). O A4 permaneceu no bico.
- [x] Habilitar **Editar** durante a carga do IFS em repouso, em PT e EN. Conferir em bancada que **Carregar** e **Ejetar** ficam bloqueados e que **Salvar** aguarda o fim da operação.
- [x] Separar a velocidade de avanço da pré-carga no IFS serial. Testar em bancada o comando de avanço a 2.400 mm/min, a parada pelo sensor e o recuo a 2.100 mm/min, preservando o ajuste de carga no bico.
- [x] Medir a pré-carga a 2.400 mm/min na AD5X 2. Em duas inserções, o avanço até a liberação caiu de 18,6 s para 16,3 s e 16,8 s. Da detecção pelo controlador até a liberação, o tempo passou de 23,6 s para cerca de 22 s. O A4 ficou no bico, sem alterar os alvos de aquecimento ou a posição dos eixos.
- [x] Conferir no painel da AD5X 2 o botão **Editar** habilitado enquanto o A1 avançava, com **Carregar** e **Ejetar** bloqueados. Fixar a identificação do slot no editor e validar em bancada o toque fora do painel e a gravação após a operação.
- [x] Aplicar à AD5X 2 o avanço de 3.000 mm/min, o maior valor da faixa padrão de ajuste. Validar em bancada o comando e conferir no Klipper a configuração ativa. Preservar o recuo a 2.100 mm/min, a carga a 1.500 mm/min e a purga a 300 mm/min.
- [x] Medir a pré-carga física do PLA do A1 a 3.000 mm/min na AD5X 2. O IFS levou 18,8 s da detecção à liberação do A1, com 5,3 s até o avanço e 13,5 s do início do avanço à liberação. O A4 permaneceu no bico, com os aquecedores desligados e sem iniciar impressão.
- [x] Abrir **Editar** durante a pré-carga do A1, trocar a cor para branco e tocar em **Salvar** enquanto o filamento avançava. O painel informou que salvaria após a carga, e o cadastro ainda mostrava laranja durante o avanço. Ao terminar, o painel confirmou o salvamento e o arquivo de configuração registrou branco. Restaurar o laranja original e conferir o cadastro dos quatro slots.
- [x] Liberar **Editar** durante o preparo, as camadas, a pausa e as operações do IFS. Em bancada, verificar em PT e EN que o cadastro salva com o IFS livre e que as alterações durante pré-carga, troca ou reposição ficam em espera até o fim da operação, mesmo durante a impressão. Conferir bloqueio de carga e ejeção, desconexão do IFS, falha de envio e confirmação duplicada.
- [x] Instalar a edição do IFS durante a impressão na AD5X 2 com backup conferido no Mac e na impressora. Reiniciar apenas o painel, abrir **Editar** no slot 3 e confirmar o retorno ao IFS ao salvar sem alterações. Conferir os quatro cadastros, o slot no bico e os aquecedores desligados.
- [x] Na AD5X 2, abrir **Editar** durante o preparo e durante a troca do PLA A1 para o A4 na camada 5 de um cupom. Conferir **Carregar** e **Ejetar** bloqueados. Escolher azul para o A3 e tocar em **Salvar** durante a troca. O painel mostrou a mensagem de espera e o cadastro permaneceu bege enquanto o IFS esteve ocupado.
- [x] Confirmar o salvamento automático do azul no A3 cerca de 2 s após o fim da troca, com a camada 5 ainda em andamento. Conferir a mensagem de sucesso e o azul gravado no arquivo de configuração. Restaurar o bege ainda durante a impressão e comparar os quatro cadastros com os dados anteriores. O cupom concluiu 8/8 em 12 min 40 s, com registro no histórico, aquecedores desligados e nenhuma captura ou vídeo novo.
- [ ] Completar a matriz de carga, ejeção e troca com outros materiais do IFS quando os filamentos de teste estiverem disponíveis.
- [x] Unificar os bloqueios de movimento, aquecimento manual e IFS. Em bancada, conferir os controles durante impressão, pausa, retomada, calibração e operação do IFS. Simular a mudança de estado entre abrir e confirmar um ajuste.
- [x] Conferir no painel físico os bloqueios de movimento, aquecimento manual e IFS enquanto a medição da mesa estiver em andamento.
- [x] Conferir os bloqueios de carga e ejeção no painel da AD5X 2 durante a pré-carga do A1. O editor permaneceu disponível.
- [x] Na AD5X 2, conferir os bloqueios de movimento, aquecimento manual, carga e ejeção no preparo, na pausa e após continuar pelo painel. Durante a pausa, as tentativas preservaram a posição dos eixos, o ponto do arquivo, os alvos de temperatura e o A1 no cabeçote. Após continuar, os controles permaneceram bloqueados e a extrusão avançou.
- [ ] Conferir os bloqueios no painel da AD5X 2 durante o reaquecimento da retomada após corte de energia.
- [x] Reunir a validação física da calibração completa, da malha isolada e da amostra de altura Z no histórico da AD5X 2. Conferir a aplicação e o retorno do ajuste salvo a 0,080 mm e a preservação da malha de produção após descartar uma medição pendente.
- [x] Conferir em bancada as transições do PID e da vibração isolados e os guardas de confirmação. Reconfirmar na AD5X 2 o acesso às quatro calibrações pelo assistente e pelo menu Mais.
- [x] Na candidata instalada na AD5X 2, concluir os procedimentos isolados de vibração em X e Y e de PID do bico e da mesa. Conferir as etapas, as temperaturas e os resultados pendentes no painel. Reiniciar o Klipper para descartá-los, comparar os hashes da calibração salva e confirmar Z de 0,080 mm, alvos em zero e impressora pronta.
- [x] Conferir as ventoinhas da placa e do hotend durante o aquecimento e após o resfriamento. Na AD5X 2 parada, arrastar o controle de ventilação da peça até 19% e de volta a zero, com a adaptação térmica ligada.
- [ ] Conferir ventilação configurável durante uma impressão e as transições da ventoinha da peça com a adaptação térmica.
- [x] Na interface candidata da AD5X 2, concluir duas buscas de redes pelo painel e conferir a rede conectada e a segunda rede marcada como salva.
- [x] Selecionar a rede de convidados salva pelo painel e confirmar a ativação pelo NetworkManager. O Mac perdeu acesso nessa rede. Voltar à rede principal pelo painel e conferir o retorno do acesso. Reiniciar a AD5X 2 e verificar a reconexão automática à rede principal, a abertura do Brasa e a leitura da medição salva.
- [x] Validar envio em PLA pelo Orca com a imagem v0.20.4-test.2 na AD5X 2. O painel mostrou preparo, nivelamento, miniatura e leituras de bico, mesa e ventoinha. O histórico registrou a conclusão, e o resumo mostrou camadas, tempo e material aproximado.
- [x] Fatiar um cupom de 25 camadas no Orca oficial com o perfil de produção PLA de 0,20 mm e enviar à AD5X 2 pelo AD5X Universal, com PLA do A1, nivelamento ligado e timelapse desligado. Conferir o preparo e a deposição da primeira camada. O operador confirmou linhas unidas e bordas aderidas.
- [x] Pausar pela tela do Brasa na camada 2, conferir a interrupção da extrusão e o ponto do arquivo estável, e tocar em **Continuar**. Conferir a retomada da extrusão e o avanço das camadas. No diálogo **Parar impressão**, testar **Manter impressão** e depois confirmar a parada. O Brasa e o histórico registraram o cancelamento na camada 6, com aquecedores e ventoinha da peça desligados, Klipper pronto e nenhum vídeo novo.
- [x] Reproduzir a troca indevida de processo ao abrir um 3MF legado. Incluir o perfil Universal na compatibilidade do processo e conferir no Orca que o fatiamento preserva o preenchimento, os demais ajustes e os filamentos do arquivo.
- [ ] Comparar o acabamento em PLA com o processo preservado após a migração de um 3MF legado.
- [ ] Retomar depois os testes de PETG e troca de cores. Adiados para priorizar navegação, configuração e revisão do painel.
- [x] Investigar a estimativa zero no Moonraker. O leitor encontrava um modelo de texto antes da linha real do Orca. A correção passou na AD5X 2 e foi reconferida após reiniciar.
- [x] Abrir um 3MF sintético com perfil antigo no OrcaSlicer oficial 2.5.3. Refatiar após selecionar o perfil Universal na configuração do projeto e conferir os 17% gyroid, a camada de 0,20 mm e três paredes. Enviar pelo AD5X Universal em modo de arquivo, com A1 e nivelamento, e remover apenas a cópia de teste.
- [ ] Conferir a abertura de 3MF com perfis antigos no Orca oficial. Reproduzir o seletor vazio com perfil legado e verificar o envio após selecionar o AD5X Universal.
- [x] Ajustar a altura dos seletores de aquecimento, reposição e caixa de purga e separar o ícone do texto de **Parar medição**. Conferir as quatro telas no painel da AD5X 2.
- [x] Limitar a altura das listas de pré-aquecimento, medição da mesa e edição do IFS. Conferir a rolagem no painel de 800 × 480, a seleção de PETG-CF e de 110 °C e a confirmação de pré-aquecimento cancelada. Validar o seletor de pré-aquecimento em PT e EN nos temas claro e escuro.
- [x] Diferenciar carregamento, resultado vazio e falha de consulta em **Arquivos**, **Histórico**, **Redes Wi-Fi** e **Console G-code**. Conferir as mensagens em PT e EN, nos temas claro e escuro da AD5X 2, com respostas simuladas. Nas consultas reais, abrir uma pasta temporária vazia, conferir a falha após removê-la e voltar à galeria por **Subir**. Conferir também o histórico existente, a rede atual e as ações de paginação desabilitadas com o Console vazio.
- [x] Padronizar em 12 px a separação entre barras, cartões e seções equivalentes. Na AD5X 2, conferir **Arquivos** com oito itens por página e nos estados de pasta vazia e indisponível, **Histórico** e **Redes Wi-Fi** nos temas claro e escuro. No tema claro, conferir também **Mapear filamentos**, **Avisos**, **Movimento**, **Estabilização da mesa** e **Console G-code**.
- [x] Rever mensagens, ícones, alinhamento e contraste em 12 telas da AD5X 2 em PT e EN, nos temas claro e escuro. Conferir Inicial, IFS, Ventoinhas, Arquivos, Histórico, Mais, Movimento, Calibração, Redes Wi-Fi, Malha da mesa, Estabilização da mesa e Avisos.
- [x] Melhorar o contraste dos avisos, das falhas e do texto branco nos botões principais. Em **Avisos**, padronizar os cartões de carregamento, histórico vazio e consulta indisponível, e ocultar a paginação da lista vazia. Validar o carregamento em bancada e simular histórico vazio, falha de consulta e falha ativa no painel da AD5X 2 em PT e EN, nos dois temas, sem impressão.
- [x] Reproduzir o encerramento do Brasa pelo limite de tempo do HelixScreen ao recarregar o painel durante a estabilização do bico. Separar o primeiro desenho da inicialização e desenhar o medidor da ventoinha só na tela correspondente. Na AD5X 2, reiniciar apenas o painel, abrir Ventoinhas e reabrir a mesma medição em andamento com o Klipper ativo.
- [x] Conferir o backup e testar na AD5X 2 o retorno do perfil com o novo diálogo de falhas para o perfil de manutenção anterior. Reinstalar o candidato e comparar o executável ativo, a calibração, os materiais e o `local.cfg` nos três estados.
- [ ] Demonstrar o retorno da imagem candidata completa que será distribuída para a versão anterior, na validação final da instalação por pendrive.

## 0.21.1 · Reinícios e parada de emergência

- [x] Adicionar **Mais → Sistema → Reiniciar serviços** em PT e EN. Verificar os bloqueios para impressão, aquecimento, movimentação do IFS e calibração e as confirmações antes de acionar cada serviço.
- [x] Reiniciar o painel, o Klipper e o Moonraker separadamente na AD5X 2. Conferir a espera e a reconexão e verificar que cada processo reiniciou de forma independente.
- [x] Conferir os cartões **Reiniciar Klipper** e **Reiniciar Moonraker** diretamente em **Mais → Sistema**. Cada botão mostrou confirmação e reiniciou só o serviço indicado. O painel manteve o processo e a tela do Brasa.
- [x] Incluir **STOP** na Inicial e em **Andamento**. Confirmar que cancelar mantém a máquina pronta. Acionar com a máquina parada e verificar o estado de emergência. Recuperar a conexão em **Reiniciar firmware**.
- [x] Mostrar em PT e EN a perda de conexão com Klipper ou Moonraker, a espera após um reinício e a orientação para consultar Avisos se o firmware parar. Manter o diálogo nativo de falhas ativo.
- [x] Conferir o SHA-256 do backup da interface 0.21.0 na AD5X 2 e no Mac.
- [x] Habilitar português no diálogo nativo de falhas do HelixScreen. Compilar o painel e testar uma parada de emergência com a AD5X 2 em repouso. Conferir o diálogo em PT no tema escuro e em EN no tema claro, a mensagem original do Klipper e **Reiniciar firmware** retornando à Inicial nos dois idiomas.
- [x] Confirmar em bancada a orientação em PT para atraso de comunicação da MCU e falha de aquecimento, com a mensagem original preservada.
- [ ] Conferir na imagem que será distribuída a apresentação do diálogo diante de uma falha de comunicação da MCU e uma de aquecimento.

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
- [x] Conferir pausa e retomada em impressão após a atualização. No cupom de PLA da AD5X 2 enviado pelo Orca, o painel pausou na camada 2, manteve a posição e voltou a extrusar após **Continuar**.
- [x] Validar em bancada a falha de carga do A4, o tempo limite no recolhimento do A1 e a falta de filamento. Conferir o código e o slot no histórico, e a retirada do aviso ativo depois da recuperação.
- [x] Simular a perda e a volta da comunicação do IFS. Distinguir a troca normal, o cancelamento solicitado e a falha de alimentador no diagnóstico e no histórico.
- [x] Avaliar alarmes por tempo nas leituras gravadas da AD5X 2. Três pré-cargas normais teriam disparado um limite de 20 s. Um aquecimento normal do bico e um da mesa teriam disparado um limite de 90 s. Registrar os dados em [Sinais da AD5X](../../docs/brasa/sinais-ad5x.md).
- [ ] Ampliar a amostra de tempo nos outros slots e em condições iniciais de temperatura diferentes antes de definir avisos automáticos.
- [x] Avaliar um encoder para detectar filamento presente que deixou de avançar. O sensor do cabeçote da AD5X 2 confirma presença. Para medir deslocamento é necessário um encoder e uma entrada disponível. Registrar a investigação em [Sinais da AD5X](../../docs/brasa/sinais-ad5x.md).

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
- [x] Conferir o SHA-256 do pacote de código-fonte do HelixScreen com o valor registrado no Buildroot e aplicar o patch de tradução ao código extraído.
- [x] Compilar o painel candidato com o aviso nativo em PT e EN, conferir a arquitetura e o SHA-256, e iniciar esse binário temporariamente na AD5X 2.
- [x] Na AD5X 2, conferir o aviso de reinserção em português e a ação **Limpar** com um carretel de teste. O cadastro do slot testado foi limpo, o sensor continuou detectando o filamento e a pré-carga terminou com o slot de origem no bico.
- [x] Repetir a reinserção em inglês na AD5X 2. O aviso e **Clear** apareceram em inglês, e o slot continuou detectado depois de limpar o cadastro. A pré-carga terminou e o slot de origem permaneceu no bico.
- [x] Restaurar e conferir o cadastro dos quatro slots, o idioma português e o executável original do painel depois do teste.
- [x] Traduzir a confirmação de limpeza de acordo com o idioma do Brasa. Testar na AD5X 2 pelo aviso de reinserção e pelos menus do IFS. Conferir «Cadastro do slot 3 limpo» em português e «Slot 3 spool cleared» em inglês, com o A3 detectado e o A1 no bico. Restaurar cadastro e idioma.
- [x] Manter os intermediários do HelixScreen para builds incrementais. No teste sem alterações, os objetos do aplicativo foram reaproveitados. A recompilação de algumas bibliotecas, a ligação e o empacotamento levaram 5 min 21 s.

## Planejamento · Correções do Kiln OS

- [x] Comparar os commits `3bdcb0f`, `81e3ee7` e `9220134` do Kiln OS com o Brasa. O reaproveitamento dos buffers de Wi-Fi já está no kernel do Brasa e foi validado na AD5X 2.
- [x] Aplicar o patch de estimativa a uma cópia de teste do Moonraker fixado pelo Brasa. Conferir que o tempo real é lido quando há um modelo de texto anterior no G-code e que a ausência da linha real não produz uma estimativa de 0 segundos.
- [x] Integrar a correção do tempo estimado do Orca ao pacote do Moonraker. Testar na AD5X 2 com arquivos enviados sem imprimir. Um arquivo passou de 0 a 5.025 segundos. O arquivo sem linha de estimativa deixou o campo vazio.
- [x] Portar as correções do IFS e testar em simulação o mapa de slots vazios, a parada da pré-carga com perda de comunicação, a proteção contra falsos avisos do sensor do bico, a espera pela temperatura já configurada e a sequência de liberação após falha do motor. Manter o sensor de fim de filamento ativo em impressões em andamento ou pausadas.
- [x] Na AD5X 2, conferir que o A3 vazio aceita seu próprio mapeamento e recusa o uso por outra ferramenta. Parar a pré-carga durante o avanço, observar 12 segundos sem novo avanço e completar a pré-carga manualmente. Conferir o cadastro, o A1 no bico e o retorno ao repouso, sem aquecimento.
- [x] Conferir a pré-carga automática nas reinserções usadas no teste da confirmação. Ao terminar, restaurar os módulos originais do Klipper e Moonraker, incluindo o bytecode, e confirmar a reconexão com os quatro slots reconhecidos.
- [x] Instalar na AD5X 2 as versões já testadas do HelixScreen, IFS e leitor da estimativa do Orca. Guardar os arquivos originais e a calibração em backups com SHA-256 conferido na impressora e no Mac.
- [x] Reiniciar a AD5X 2 e conferir a ativação automática do pacote, o binário em execução, o cadastro dos quatro slots, o A1 no bico e a extração do tempo de dois arquivos de teste enviados sem imprimir.
- [x] Em bancada, verificar a espera pelo alvo atual do bico, a parada segura diante da perda do link serial, a exigência de sensor no modo MCU e a liberação após falha de motor.
- [ ] Repetir com um alimentador de bancada para testar a desconexão elétrica e o modo MCU.
- [x] Em bancada, confirmar a pausa por força excessiva no bico somente com a impressão ativa e fora de uma troca do IFS. Confirmar o acionamento independente da ventoinha da placa durante calor, movimento ou impressão e o desligamento ao ficar ociosa.
- [x] Conferir em bancada a rejeição de movimentos Z fora do limite e de ajustes após o início de outro estado da impressão nos testes de Movimento e Ajustes.
- [ ] Validar a reação do guardião do bico durante uma impressão com a proteção habilitada na unidade de teste.
- [x] Medir a configuração anterior da AD5X 2: limite Z de 230 mm, fim de curso em 220 mm, corrente Z de 0,6 A e sincronização do homing de 25 ms.
- [x] Integrar o limite Z de 220 mm, a corrente de 0,9 A, a sincronização de 50 ms, a liberação do fim de curso de Y sem referenciar Z e a subida da mesa a 10 mm/s durante o preparo da calibração. Respeitar o fim de curso ao estacionar e na troca do IFS, e rejeitar registros de retomada com Z fora do limite atual.
- [x] Simular homing Y com o fim de curso acionado e livre e com Z referenciado e sem referência. Conferir o limite Z ao estacionar, na troca do IFS e ao interpretar um registro antigo de retomada.
- [x] Carregar temporariamente os ajustes na AD5X 2 e conferir em repouso o limite de 220 mm e a corrente configurada de 0,9 A. Verificar que os arquivos de calibração e o cadastro dos slots mantiveram o conteúdo.
- [x] Voltar ao perfil de produção após o teste em repouso. Conferir os arquivos originais de movimento e manter as correções de IFS, estimativa e confirmação de limpeza ativas.
- [x] Validar na AD5X 2 o homing completo e o homing isolado de Y com o fim de curso acionado e livre. O firmware instalado reporta `stepper_y`. A correção aceita também `y`. Conferir que Y isolado preserva a referência de Z quando ela existe e deixa Z sem referência quando ainda não foi feito homing.
- [x] Validar a frio os movimentos de ida e volta de 1 mm nos três eixos. A telemetria confirmou o retorno à posição inicial em X, Y e Z.
- [x] Ativar os ajustes de movimento na inicialização da AD5X 2 após a validação física. Confirmar após reiniciar o limite Z de 220 mm, a corrente Z de 0,9 A, a calibração original e o perfil de impressão com as correções de IFS, estimativa do Orca e confirmação de limpeza.
- [x] Validar o nivelamento aquecido pelo menu Calibração da AD5X 2 com o novo homing. Conferir as etapas e temperaturas no painel, medir 25 pontos a 60 °C na mesa e 140 °C no bico e confirmar que ambos os alvos voltaram a zero. A malha de teste teve amplitude de 0,584 mm.
- [x] Descartar a medição de teste e restaurar a referência do centro, gravada separadamente durante a medição. Após reiniciar o Klipper, conferir a malha padrão, o ajuste Z de 0,080 mm e os arquivos de configuração e variáveis de produção.
- [x] Simular a recusa do preparo quando falta a referência do centro ou quando a mesa está acima do limite de desvio previsto. Simular a ordem dos comandos de cancelamento e conferir que os aquecedores desligam antes do estacionamento.
- [x] Colocar a referência do centro junto dos pontos no perfil `bed_mesh default`. Em bancada, simular a medição sem aplicar, o cancelamento, a gravação e a recarga do perfil pelo Klipper. Conferir a compatibilidade com o centro legado e a recusa do preparo quando falta a malha ou o novo perfil está sem referência.
- [x] Medir novamente os 25 pontos na AD5X 2 e sair da tela com o resultado pendente. Conferir que a malha de produção, a referência do centro e o ajuste Z de 0,080 mm conservaram os mesmos valores. Descartar a medição de teste e verificar a configuração de produção após reiniciar.
- [x] Conferir o backup do pacote e da calibração no Mac e na impressora. Ativar a correção na partida e confirmar uma reinicialização com o novo pacote, os quatro slots do IFS e a leitura da estimativa do Orca.
- [x] Simplificar as listas de calibração e andamento da impressão. Usar uma marca de verificação para etapas concluídas, um círculo preenchido para etapas ativas e um círculo vazio para etapas pendentes. Manter o nome ao lado do marcador e o status alinhado à direita. Conferir em PT e EN no painel de 800 × 480 com dados simulados, abrir o andamento real em repouso e guardar o backup da interface.
- [x] Validar pelo painel da AD5X 2 o cancelamento durante o aquecimento e durante a deposição da primeira camada de um cupom em PLA. Conferir a ventoinha da peça e os aquecedores desligados, o estacionamento dentro do limite Z e o cancelamento no painel e no histórico.
- [x] Repetir o cancelamento durante o aquecimento após corrigir o alerta indevido. Conferir «Impressão cancelada» e as etapas de aquecimento marcadas como «Interrompida» no painel. Em bancada, verificar o fechamento único do arquivo de impressão e simular uma falha de G-code para conferir o alerta.
- [x] Manter a correção de cancelamento ativa após reiniciar a AD5X 2 em repouso. Conferir o histórico dos cancelamentos, a malha de produção, o ajuste Z de 0,080 mm, o IFS e a leitura da estimativa do Orca. Guardar os backups da interface e do firmware.
- [x] Validar em bancada e no Python da AD5X 2 a leitura do estado salvo e a retomada simulada de um G-code. Conferir a recusa antes de movimentar ou aquecer se o arquivo sumir ou mudar ou se a posição estiver fora dos limites. Conferir a leitura de um registro anterior à revisão.
- [x] Cortar a energia da AD5X 2 durante a impressão em PLA e verificar a persistência do arquivo e do ponto salvo. No primeiro teste, a leitura anterior ao corte mostrou uma camada acima do registro. Descartar esse ponto e validar no segundo cupom a gravação automática durante o avanço da terceira camada.
- [x] Retomar fisicamente o segundo cupom a 0,60 mm pelo Moonraker após corrigir os comandos de malha, abertura do arquivo e purga. Preservar a referência Z estabelecida durante o diagnóstico para concluir o mesmo cupom. Conferir o avanço do arquivo, os registros de interrupção e conclusão, o descarte do ponto salvo e os aquecedores desligados. Manter a revisão instalada na AD5X 2 com backup.
- [x] Inspecionar o segundo cupom. O operador observou degrau e desalinhamento visíveis no ponto da retomada. O histórico confirmou a conclusão da impressão.
- [x] Comparar o último movimento observado antes do corte com o ponto salvo. O arquivo marcou o fim do traço enquanto o bico ainda estava a cerca de 26 mm desse ponto. Alterar a gravação para aguardar o fim programado do movimento no MCU e validar em bancada a preservação do último ponto em disco enquanto o movimento está na fila.
- [x] Instalar na AD5X 2 a correção que aguarda a execução do movimento antes de salvar o ponto de retomada. Guardar o backup e conferir a revisão ativa e a configuração da próxima partida. Durante a impressão, conferir 18 pontos da terceira camada já alcançados pelo bico na primeira leitura de cada ponto salvo. O cupom terminou normalmente e o ponto salvo foi removido.
- [x] Repetir a recuperação após um corte real de energia com a correção instalada antes do teste. Na AD5X 2, usar o mesmo cupom de PLA com a terceira camada a 4 mm/s para ampliar a janela de corte. Conferir o retorno do ponto de 0,60 mm, os eixos sem referência na partida a frio e a retomada pelo comando normal do Moonraker, sem ajuste de bancada. Confirmar extrusão na terceira camada, os registros de interrupção e conclusão, aquecedores desligados e descarte do ponto salvo ao terminar.
- [x] Inspecionar visualmente a emenda do cupom retomado a frio. O operador observou bom alinhamento, degrau mínimo e excesso de filamento na ponta esquerda. A telemetria mostra que o bico retomou a faixa pelo lado esquerdo, por onde já havia avançado cerca de 6 mm na última leitura antes do corte. O excesso observado é compatível com a repetição desse trecho.
- [x] Inspecionar a emenda do cupom retomado pela Inicial. O operador observou excesso de filamento na lateral e um pequeno depósito no meio. Com o intervalo configurado de 3 s, o bico estava cerca de 41 mm adiante do ponto salvo na última leitura antes do corte. Na terceira camada lenta, os pontos concluídos observados ficaram cerca de 15,6 s apartados.
- [x] Preparar pontos sucessivos enquanto o movimento anterior termina e gravar o mais recente já executado. Exibir «Iniciando retomada» / «Starting recovery» imediatamente após confirmar. Validar em bancada e instalar na AD5X 2 com backup.
- [x] Validar a gravação revisada em um novo corte na AD5X 2 com o mesmo G-code. Na terceira camada a 4 mm/s, a mediana entre pontos concluídos observados passou de 15,6 s para 8,0 s. Na última leitura antes do corte, o bico estava 1,9 mm adiante do ponto salvo, ante 41 mm no teste anterior. O operador confirmou a retomada na Inicial, o cupom concluiu na camada 4/4 e os depósitos na lateral e no meio desapareceram na inspeção visual.
- [x] Mover o bico até a caixa de purga com o aquecedor desligado após referenciar X/Y. Aguardar a chegada, aquecer, purgar e limpar na caixa e voltar ao ponto salvo. Instalar com backup na AD5X 2 e conferir a ordem em bancada e os textos em PT e EN.
- [x] Validar na AD5X 2 a retomada a frio com um cilindro de PLA de duas paredes, duas camadas de base, 5% de preenchimento gyroid e duas camadas de topo. O operador cortou a energia na camada 63/100 (12,6 mm). A telemetria registrou a chegada à caixa com o aquecimento do bico desligado, o aquecimento a 220 °C e a purga na caixa, a limpeza do bico e a volta à camada salva. O Andamento do Brasa mostrou o avanço nas camadas seguintes. O cilindro chegou à camada 100/100 e ficou como concluído no histórico. O firmware desligou os aquecedores e descartou o ponto salvo.
- [x] Inspecionar a emenda do cilindro retomado a 12,6 mm. O operador observou uma marca na emenda. Comparando o último ponto observado antes do corte com o ponto salvo e o trajeto retomado, cerca de 65 mm da parede externa foram impressos novamente.
- [x] Comparar em bancada intervalos de 3 s, 2 s e 1 s com o gravador de retomada e fila de movimentos simulada a 42,4 mm/s. A mediana de trajeto repetido foi 82,7 mm, 61,7 mm e 39,8 mm, respectivamente. Em 120 s simulados, houve 40, 60 e 102 gravações. Na AD5X 2 em repouso, 32 gravações temporárias de um registro de 1.313 bytes levaram 10,34 ms na mediana e até 24,16 ms. A cadência de 1 s ficou como candidata para o teste físico.
- [x] Testar na AD5X 2 o cilindro com primeira camada a 0,18 mm, nivelamento a 60 °C e intervalo configurado de 1 s. Em 139 pontos observados, a mediana entre gravações em disco foi 1,02 s. O MCU interrompeu a impressão com `Timer too close` na camada 10/100 (2,0 mm), antes do corte pela chave. O ponto permaneceu em disco, os aquecedores ficaram com potência zero e a configuração original de 3 s foi restaurada para a próxima partida. A causa do atraso segue em investigação.
- [x] Preservar o ponto da camada 10 após a interrupção do MCU. O operador desligou e religou a AD5X 2 após a falha. A nova partida carregou 3 s e recuperou o mesmo registro de 2,0 mm byte por byte. A Inicial apresentou Retomar impressão e os aquecedores permaneceram desligados enquanto aguardavam a confirmação.
- [x] Conferir o início da retomada após a falha do MCU. O operador confirmou sozinho no painel. O bico chegou à caixa com o aquecimento desligado e começou a aquecer ali. O operador informou que, após esfriar, o cilindro descolou durante o deslocamento. Foi acionada a parada de emergência antes da purga e do retorno ao cilindro. Ambos os aquecedores ficaram com potência zero e a emenda ficou sem avaliação.
- [x] Medir a gravação do ponto durante nova impressão a 1 s. Em dez gravações, a mediana foi 11,34 ms e a última bloqueou a rotina de movimentos por 538,11 ms na primeira camada. As duas sincronizações de disco levaram 260,18 ms e 274,62 ms. O host recebeu `Timer too close` cerca de 29 ms depois do fim dessa gravação. Foram preservados o ponto a 0,18 mm e os logs. O perfil anterior e o intervalo de 3 s foram restaurados para a próxima partida.
- [x] Gravar os pontos periódicos de retomada em segundo plano, depois que o MCU alcançar a posição salva. Validar em bancada que o planejamento continua com a sincronização de disco bloqueada, que o último ponto completo pode ser lido ao carregar o módulo de novo e que cancelar ou trocar de arquivo invalida uma gravação pendente. Simular erro de disco e confirmar que a tentativa seguinte pode gravar o ponto.
- [ ] Instalar a correção com backup na AD5X 2 e repetir a impressão a 1 s. Conferir a cadência, verificar se o erro `Timer too close` volta e testar a recuperação após um corte real. Manter 3 s como padrão.
- [x] Validar na AD5X 2 o aviso automático «Impressão interrompida» ao ligar com um ponto recuperável. Após religar, o aviso abriu sozinho e mostrou o arquivo, a camada 1/100 e as opções «Mais tarde» e «Retomar impressão». O operador confirmou no painel. A retomada foi interrompida quando o operador informou que a amostra estava solta ou já tinha sido retirada. Em bancada, «Mais tarde» manteve o cartão da Inicial disponível sem repetir o aviso.
- [x] Desligar a AD5X 2 pela chave durante o novo cilindro a 3 s. A mediana entre 72 pontos observados em disco foi 3,01 s. A última leitura informou camada 16/100, e a partida recuperou o ponto da camada 15/100 a 3,0 mm. O operador viu o aviso abrir sozinho e confirmou no painel. A telemetria confirmou aquecimento, purga e limpeza na caixa, seguidos de extrusão na camada salva. O Andamento do Brasa mostrou as etapas da retomada. O operador encerrou o teste pela Emergência na camada 32.
- [ ] Inspecionar a emenda do cilindro parcial a cerca de 3,0 mm da base.
- [x] Recolocar o Andamento do Brasa na frente quando a impressão externa passa do preparo para as camadas, preservando a navegação manual. Simular a sobreposição da tela nativa em bancada e conferir a tela do Brasa na primeira camada de um trabalho de espera na AD5X 2.
- [x] Reproduzir na AD5X 2 a abertura do **Print Status** nativo durante o preparo de um novo trabalho externo com o Andamento do trabalho anterior aberto. O Brasa voltou na primeira camada. Em bancada, corrigir a ordem das telas ao receber o novo trabalho, conservando a navegação manual. Instalar na AD5X 2 com backup verificado e confirmar que apenas o painel reinicia.
- [x] Conferir na AD5X 2 com a v0.22.0-test.2 que uma nova impressão enviada pelo Orca substitui automaticamente o Andamento do trabalho concluído. O painel passou do cupom anterior ao referenciamento do novo trabalho, com o nome e a miniatura na tela do Brasa.
- [x] Expor «Parar» no Andamento e «Parar impressão» na Inicial em PT e EN. O botão usa o cancelamento normal com confirmação. Na AD5X 2, cancelar pelo painel um trabalho de espera com aquecedores desligados e eixos sem referência. Confirmar registro de cancelamento no histórico, Klipper pronto com o mesmo processo e leituras do bico e da mesa disponíveis. A ação Emergência continua separada.
- [x] Oferecer «Parar» também durante a retomada. Em bancada, cancelar enquanto a mesa ou o bico reaquece e antes que uma retomada agendada comece. Conferir os alvos desligados, o descarte do ponto salvo, a ausência de purga ou retorno à peça após a parada e a continuidade do Klipper. Validar em PT e EN a confirmação e o retorno à Inicial. Conferir que uma confirmação desatualizada não cancela outra retomada.
- [x] Instalar na AD5X 2 a revisão de retomada e parada com backup conferido, mantendo o intervalo de gravação de 3 s. Com um disco de PLA e corte pela chave, o aviso abriu sozinho com o ponto da camada 18/25 a 3,6 mm. O Andamento mostrou a retomada, o bico aqueceu e purgou na caixa e voltou a extrusar na camada 18. A impressão chegou à camada 25/25 e constou como concluída no histórico. Os alvos voltaram a zero e o ponto foi removido.
- [x] Inspecionar a emenda do disco de PLA a 3,6 mm da base. O operador viu uma linha visível na emenda e considerou o resultado aceitável para esse cupom.
- [x] Validar na AD5X 2 com a v0.22.0-test.2 a parada durante o reaquecimento do bico após corte pela chave. Em PLA do A1 pelo Orca, com timelapse desligado, o operador ouviu o apito e fez o corte. O aviso apareceu sozinho ao religar com a camada 8/25 e o Andamento preservou a camada e o tempo. Confirmar **Parar** a 175,6 °C no bico, com alvos de 220 °C no bico e 65 °C na mesa. O painel voltou à Inicial **Pronta**, os alvos foram a zero, as leituras continuaram disponíveis, o Klipper manteve o processo e o ponto foi removido. O cabeçote ficou na caixa de purga e a extrusão permaneceu parada.
- [ ] Repetir **Parar** no início da retomada, durante a etapa **Reaquecer mesa**, com o bico ainda desligado. O cancelamento nessa etapa passou em bancada.
- [ ] Reduzir o trecho repetido após um corte de energia e repetir o teste do cilindro com corte no momento escolhido pelo operador. Validar a continuidade das linhas na emenda.
- [x] Reproduzir a primeira camada em PLA do A1 com dois discos de mesma geometria e extrusão. Testar 0,20 mm à esquerda e 0,22 mm à direita com a mesa a 60 °C. No preparo, a sonda mediu o centro 0,165 mm acima da referência da malha padrão. A rotina carregou a malha sem compensar essa diferença. Os dois discos chegaram ao fim, e a malha e o ajuste Z salvo de +0,080 mm foram preservados.
- [x] Comparar os discos de primeira camada. O de 0,20 mm à esquerda soltou com mais facilidade. O de 0,22 mm à direita aderiu mais. A qualidade ficou ruim nos dois.
- [x] Medir 25 pontos após estabilizar a mesa a 60 °C. A nova malha teve amplitude de 0,548 mm. A leitura do centro ficou 0,064 mm abaixo da referência de produção, uma diferença de cerca de 0,23 mm em relação ao centro medido no preparo dos dois discos. A nova malha ficou pendente. A malha de produção, o ajuste Z salvo de +0,080 mm e os arquivos de configuração foram preservados. Os alvos dos aquecedores voltaram a zero.
- [x] Imprimir no centro a primeira camada do cilindro em PLA do A1 a 0,20 mm, com estabilização de 120 s e 25 pontos medidos antes da impressão. Confirmar a deposição com a malha temporária, amplitude de 0,548 mm e ajuste Z de +0,080 mm. Ao concluir, recarregar a malha de produção sem mover os eixos e manter a medição de calibração pendente.
- [x] Inspecionar o disco central com nivelamento no início da impressão. O operador observou melhora em relação aos dois discos anteriores, com linhas ainda separadas.
- [x] Repetir o disco central com o bico 0,02 mm mais perto, depositando a 0,18 mm no G-code com o mesmo trajeto e a mesma extrusão. A nova malha a 60 °C teve 25 pontos e amplitude de 0,547 mm. O ponto central da malha diferiu 0,0017 mm do teste anterior. A amostra concluiu, e a malha de produção voltou a ficar ativa com o ajuste Z salvo de +0,080 mm.
- [x] Inspecionar o disco central de 0,18 mm. O operador avaliou a amostra como «98% boa», após relatar linhas separadas a 0,20 mm. Usar a mesma altura inicial e o nivelamento antes da próxima impressão do cilindro, com o ajuste Z de produção mantido.
- [x] Reproduzir em bancada a passagem pelo IFS e a segunda confirmação com eventos de toque intercalados. Bloquear a navegação durante o fechamento do diálogo e até o Klipper informar a primeira etapa. Conferir um único comando, a mensagem de espera e a camada preservada em PT e EN, a abertura do Andamento e a possibilidade de tentar manualmente após recusa, falha ou demora na resposta.
- [ ] Validar na AD5X 2, com uma pessoa operando o painel, a confirmação após corte de energia, a transição para o Andamento e a permanência no Brasa quando a extrusão voltar.
- [x] Restaurar a contagem de camadas e o tempo anterior ao corte no Andamento da impressão. Em dois testes com corte pela chave na AD5X 2, o Brasa abriu «Retomando» na camada 3/4, preservou o tempo (8 e 12 min) e mostrou as etapas de reaquecimento. Os dois cupons chegaram à camada 4/4 e constam como concluídos no histórico. Os textos em PT e EN passaram nos testes automatizados.
- [x] Manter o Andamento do Brasa em primeiro plano quando a extrusão volta. Validado na AD5X 2 após um corte pela chave e retomada pela Inicial. O painel exibiu «Imprimindo camadas», progresso de 58%, camada 3/4 e as cinco etapas anteriores concluídas durante a extrusão.
- [x] Oferecer «Retomar impressão» na Inicial em PT e EN, com arquivo, camada, tempo decorrido e confirmação. Validar em bancada o cancelamento, a recusa de um ponto alterado, o bloqueio durante calibração e o envio da confirmação. Conferir a Inicial e o diálogo no painel da AD5X 2 em PT e EN com um ponto simulado, sem imprimir. Instalar com backup.
- [x] Iniciar pela Inicial da AD5X 2 após um corte real. A confirmação exibiu a camada 3/4 e 9 min 56 s salvos. O painel abriu o Andamento e manteve a tela durante a extrusão. O cupom chegou à camada 4/4, apareceu como concluído no histórico e exibiu 16 min 54 s no resumo. Os aquecedores desligaram e o ponto salvo foi removido.
- [ ] Medir o novo início de impressão em teste A/B em PLA. Conferir o tempo de preparo, a sequência no painel, o nivelamento, a linha frontal a 1 mm e a primeira camada.

## Planejamento · 0.22.0 · Instalação por pendrive e recuperação

A instalação física por pendrive fica para o fim do desenvolvimento, depois da matriz de impressão e da revisão do painel, antes da primeira versão pública.

- [x] Integrar o painel, a configuração inicial, o tema e os serviços do Brasa à imagem principal da AD5X. Montar a candidata v0.20.4-test.1 com a base e o sistema de recuperação da AD5X 2. Conferir em simulação a preparação a partir de dados vazios, a preservação das preferências e a segunda partida.
- [x] Verificar o ZIP de instalação v0.20.4-test.1 e copiar seu conteúdo para um volume FAT32 simulado. Conferir os dois guias, o arquivo de início e todos os checksums da pasta de instalação após copiar de volta.
- [x] Apontar o atualizador para o repositório do Brasa OS. Conferir na AD5X 2 que o Moonraker lista **Brasa OS** com a origem do projeto e deixa de oferecer a imagem do Kiln OS. O projeto ainda não publicou uma versão.
- [x] Reiniciar a AD5X 2 com a interface candidata de manutenção. Conferir a preparação do perfil antes do HelixScreen e a Inicial em português no tema escuro. Verificar os backups do painel e das configurações pelo SHA-256 na impressora e no Mac.
- [x] Conferir o instalador em modo de verificação com o backup original da AD5X 2 nos dois slots. Recusar modelo diferente, pacote incompleto, checksum externo incorreto e imagem interna adulterada. Os seis cenários preservaram as partições e os dados de teste.
- [x] Inventariar as versões em uso nas três AD5X de fábrica. As unidades 1, 3 e 4 informaram **3.1.8-1.1.1**. Usar a versão observada na matriz física de instalação.
- [x] Atualizar o painel e o serviço de Arquivos na primeira partida de uma imagem com conteúdo diferente e a mesma versão do plugin. Conferir em bancada a instalação, o retorno ao conteúdo anterior, a preservação do idioma e dos sons e o descarte de uma segunda cópia no reinício seguinte.
- [x] Montar a candidata local **v0.22.0-test.1** a partir das imagens de teste existentes, com o painel atual, os diálogos nativos em português, o atualizador e as revisões de Klipper e Moonraker. Comparar o código Python empacotado com as revisões fixadas e seus patches. Conferir em bancada a malha, a retomada, o cancelamento e os bloqueios do IFS.
- [x] Gerar `brasa-os-v0.22.0-test.1-install.zip`, `brasa-os-v0.22.0-test.1-update.zip` e `SHA256SUMS`. Verificar os ZIPs no Mac, a cópia idêntica da atualização no instalador e a imagem de recuperação incluída. Conferir os hashes após a cópia para um volume FAT32 simulado e comparar o conteúdo dos pacotes com a referência de fábrica para detectar arquivos proprietários.
- [x] Executar a verificação do instalador da v0.22.0-test.1 com as duas posições do firmware original e quatro entradas inválidas. Os seis cenários deixaram os arquivos que simulam as partições e os dados intactos.
- [x] Simular a recuperação da v0.22.0-test.1 em arquivos locais, com SWUpdate MIPS emulado no QEMU. Gravar e verificar o slot principal, recusar um pacote adulterado, detectar corrupção na leitura após a gravação e restaurar a imagem anterior byte a byte. Conferir a seleção de partida, as partições protegidas e os dados simulados em cada cenário.
- [x] Fazer backup da AD5X 2 antes da atualização, incluindo o sistema principal, a recuperação, o registro de partida e as configurações. Verificar os SHA-256 na impressora e no Mac e comparar o ZIP de retorno com a imagem principal anterior.
- [x] Atualizar a AD5X 2 pelo painel de v0.20.4-test.2 para v0.22.0-test.1 sem imprimir. Preparar na versão anterior a tela de confirmação e o agente compatível com o pacote Brasa, oferecer a candidata por um catálogo local temporário e confirmar em **Mais → Sistema → Atualizações do Brasa OS**. Conferir o SHA-256 na memória após a gravação pela recuperação. Restaurar o canal estável após o ensaio.
- [x] Conferir a partida da candidata na AD5X 2 pelo log e pela captura do painel. O logotipo do Brasa foi seguido pela Inicial e ela permaneceu no Brasa durante o minuto acompanhado após o Klipper ficar pronto. Comparar o perfil Wi-Fi, o IPv4, os arquivos de calibração, a malha padrão, o PID, a compensação de vibração, o toque e o ajuste Z salvo de 0,080 mm. Os ajustes temporários da impressão anterior foram reiniciados junto com o Klipper.
- [ ] Identificar as versões originais de firmware aceitas na matriz física da instalação por pendrive.
- [ ] Testar da forma que o usuário vai usar. Baixar o ZIP, extrair no pendrive, ligar uma AD5X de teste a partir do firmware original e acompanhar a tela.
- [ ] Conferir o backup criado na instalação e o que permanece salvo, incluindo dados de impressora, rede e calibração quando compatíveis.
- [ ] Testar na impressora o primeiro início após uma instalação limpa com o plugin Brasa 0.21.6 da v0.22.0-test.3. O teste físico da v0.22.0-test.1 preservou o plugin 0.21.4 já instalado.
- [x] Restaurar a v0.20.4-test.2 a partir do backup pela recuperação da AD5X 2 e conferir o SHA-256 do sistema gravado. O primeiro início parou no IFS. Restaurar o perfil de compatibilidade salvo com um nome aceito pelo inicializador e conferir a volta do Klipper e da Inicial do Brasa. Comparar Wi-Fi, IPv4, malha padrão, ajuste Z salvo de 0,080 mm e os arquivos de calibração com os valores anteriores ao retorno.
- [x] Reinstalar a v0.22.0-test.1 pela recuperação da AD5X 2 e conferir o SHA-256 do sistema gravado. Confirmar a Inicial do Brasa e o Klipper pronto com o perfil temporário desativado. Conferir nas duas versões o mesmo Wi-Fi e IPv4, malha padrão, PID, compensação de vibração, toque e ajuste Z salvo. O ensaio manteve a impressora ociosa.
- [x] Automatizar o retorno para imagens que dependem de um perfil de compatibilidade salvo. Vincular ao `.swu` o nome e o SHA-256 do manifesto, recusar manifesto divergente em bancada e validar na AD5X 2 a reativação antes do Klipper. A v0.20.4-test.2 ficou pronta na primeira partida após a recuperação, inclusive com um ponto no nome do perfil original.
- [x] Reinstalar a v0.22.0-test.1 com o `.swu` atualizado e conferir que a recuperação remove a ativação temporária. Verificar o SHA-256 das duas imagens gravadas e confirmar Wi-Fi, IPv4 e calibração salva nas duas partidas, com a AD5X 2 ociosa.
- [x] Montar a **v0.22.0-test.2** a partir da candidata anterior e incluir a mesma recuperação atualizada nos ZIPs de instalação e atualização. Conferir os SHA-256 no Mac, os hashes internos e a troca do ID da recuperação para `d6a9e7a6020f9035`. Em bancada, confirmar que o novo ID aciona a atualização do slot A e que um segundo início com o mesmo ID evita outra gravação.
- [x] Conferir nas imagens finais o plugin Brasa **0.21.5**, o binário HelixScreen **1.2.0-alpha.1** (`f8c0c576`) e o catálogo nativo em português. Em bancada, instalar o painel a partir de dados vazios e atualizar de 0.21.4 para 0.21.5 com preferências, rede e calibração simuladas preservadas. Passar os 12 testes Lua do painel empacotado.
- [x] Validar em bancada os ZIPs da v0.22.0-test.2. Passar os seis cenários de verificação do instalador, a cópia em FAT32 simulado e a conferência contra a referência de fábrica. Na recuperação com SWUpdate MIPS emulado, simular gravação válida, pacote adulterado, corrupção detectada na leitura após a gravação, manifesto divergente, retorno com reativação do perfil e atualização com desativação do perfil temporário.
- [x] Atualizar a AD5X 2 da v0.22.0-test.1 para a **v0.22.0-test.2** pelo ZIP e pela recuperação, com a impressora ociosa. Antes do reinício, conferir no Mac e na impressora o SHA-256 do backup do sistema, da recuperação, dos kernels, do registro de partida e das configurações. Comparar a imagem principal anterior com o ZIP de retorno.
- [x] Conferir na AD5X 2 a Inicial do Brasa, o Klipper pronto e o plugin **0.21.5** no pacote, no cache do painel ativo e nas preferências do HelixScreen. Conferir o SHA-256 do sistema gravado no slot B e da recuperação gravada automaticamente no slot A. Ler em modo somente leitura a versão e o ID `d6a9e7a6020f9035` da recuperação instalada.
- [x] Comparar antes e depois da atualização para v0.22.0-test.2. Confirmar as configurações persistentes de rede, o mesmo perfil Wi-Fi e IPv4 e os mesmos arquivos de calibração, malha padrão, PID, compensação de vibração, calibração de toque e ajuste Z salvo de 0,080 mm. Conferir a AD5X 2 ociosa com os aquecedores desligados.
- [x] Fatiar e enviar um cupom de 25 camadas pelo OrcaSlicer 2.5.3 na AD5X 2 com a candidata v0.22.0-test.2, usando PLA do A1, nivelamento ligado e timelapse desligado. O Andamento do Brasa abriu no referenciamento dos eixos com a miniatura e mostrou o aquecimento, a limpeza, a conferência Z, o nivelamento, a purga e a transição para **Imprimindo camadas**. O timelapse permaneceu ocioso, com zero capturas. O resumo do Brasa e o histórico registraram a conclusão das 25 camadas em 17 min 27 s, com os alvos do bico e da mesa em zero ao final.
- [ ] Conferir a etapa **Estabilizar mesa** no Andamento. No ensaio da v0.22.0-test.2, ela ainda aparecia como **A fazer** enquanto a primeira camada já era depositada. Mostrar o tempo quando a impressora aguarda e indicar quando a etapa é dispensada.
- [ ] Revisar os guias em português e inglês com as mensagens reais da tela. Pedir a alguém sem experiência com firmware que siga os passos com a unidade de teste.

### Refinamentos do painel antes da 1.0

- [x] Validar em bancada a escolha e a gravação de uma bobina reserva por slot durante a impressão. O seletor em PT e EN exibe slots disponíveis com o mesmo material. A gravação não comanda movimento, a preferência funciona sem ligar a regra geral e o firmware protege os slots usados por outras cores do trabalho.
- [x] Validar a reposição com reserva escolhida em bancada. O fim do filamento inicia o fluxo existente de pausa e reposição. Se o slot escolhido sumir ou passar a pertencer a outra cor do trabalho, o firmware aguarda a pausa normal por falta de filamento.
- [x] Conferir em bancada o estado dispensado ou concluído da estabilização da mesa, a contagem regressiva e a ausência de **Pular peça** em arquivo de uma peça só. A barra de ações redistribui o espaço disponível e **Retomando** fica em uma linha.
- [x] Conferir no XML as áreas de toque ampliadas em Andamento, Ajustes, Movimento, avisos, Wi-Fi e calibração. Atualizar a identidade dos textos de calibração e a versão exibida em **Sobre**.
- [x] Conferir o catálogo completo da recuperação e a preferência de idioma do Brasa. Renderizar a tela inicial de recuperação no Mac em PT e EN.
- [x] Confirmar pelos registros da AD5X 2 que o filamento do A3 não alcançou o cabeçote antes da primeira camada. Conferir em bancada a orientação em PT e EN, o incidente único nos Avisos e a correlação de três cópias da falha do A3, preservando a notificação de outro slot.
- [x] Confirmar na AD5X 2 que o estado do trabalho encerrado por falha deixava a reimpressão bloqueada com o IFS livre. Liberar a seleção de um novo trabalho, preservando a falha no histórico e mantendo os alvos dos aquecedores em zero.
- [x] Validar em bancada que a ação **Reimprimir** abre o mapeamento depois de um trabalho encerrado por falha e com o IFS livre. Conferir o bloqueio com pausa ativa, operação do IFS ou falha de filamento ainda ativa, sem enviar comandos de movimento.
- [ ] Reproduzir na AD5X 2 o retorno ao mapeamento após uma falha encerrada com o painel novo.
- [x] Ordenar os arquivos de cada pasta pela última impressão concluída. Validar a paginação do Histórico, o desempate dos arquivos sem impressão pela data de modificação e a atualização ao voltar da prévia. Conferir a ordem em bancada com os dados de Arquivos e Histórico da AD5X 2.
- [x] Instalar o painel **0.21.6** e o HelixScreen recompilado na AD5X 2 ociosa. Conferir SHA-256 do backup, executável em uso, Inicial do Brasa, IP e calibração. Atualizar a sobreposição do Klipper com o fonte e o bytecode dos dois módulos e conferir a disponibilidade de `IFS_SET_REFILL_BACKUP`.
- [x] Conferir na AD5X 2 que **Arquivos** abre com o último trabalho concluído em primeiro entre os G-codes e preserva a ordem ao reabrir e ao recarregar o painel. Confirmar miniaturas e o retorno à Inicial.
- [x] Conferir **Reserva** em PT no tema claro e em EN no escuro. Selecionar, salvar e reabrir A3 → A4 sem movimentar o IFS, restaurar a regra anterior e voltar ao idioma e tema originais.
- [x] Conferir que a Central de Avisos da AD5X 2 reconhece a falha de carga do A3 e agrupa sua repetição em um registro do histórico.
- [x] Compilar a recuperação atualizada em MIPS e iniciar o executável no emulador. Guardar o binário e o SHA-256 junto ao HelixScreen.
- [ ] Conferir a atualização da ordem com **Arquivos** aberto durante a conclusão de uma nova impressão.
- [ ] Confirmar na AD5X 2 a janela única durante uma nova falha de carga e validar a recuperação em português na próxima candidata.
- [ ] Pela AD5X 2, escolher e alterar a reserva durante uma impressão em PLA. Confirmar que selecionar e salvar não move o IFS, que o fim do filamento aciona a reserva escolhida e que a impressão retoma com o slot previsto. Conferir também o estado da estabilização em uma impressão com espera e em outra com a etapa dispensada.

### Candidata v0.22.0-test.3

- [x] Montar os ZIPs de instalação e atualização sobre a base da v0.22.0-test.2. Verificar o painel Brasa **0.21.6**, o novo HelixScreen e a mesma imagem de recuperação `d2b10ef094929936` nos dois pacotes. Conferir o fonte e o bytecode Python 3.14 dos módulos do IFS e da estabilização da mesa dentro da imagem.
- [x] Conferir os SHA-256 e a integridade dos ZIPs no Mac. Verificar os seis cenários do instalador, a cópia em FAT32 simulado e a comparação com os arquivos do firmware de fábrica.
- [x] Simular o primeiro início, a atualização de 0.21.5 para 0.21.6 e a segunda partida com o painel incluído no pacote. Conferir os dados e as preferências simuladas e passar os 12 testes Lua do painel empacotado e os 104 testes Python do painel e do firmware.
- [x] Validar a atualização em recuperação com SWUpdate MIPS emulado. Confirmar a recusa de pacote adulterado, a detecção de corrupção na leitura após a gravação e o bloqueio de manifesto divergente. Restaurar a v0.22.0-test.2 com reativação automática do perfil e reinstalar a candidata, preservando os dados simulados.
- [ ] Instalar a candidata completa na AD5X 2 com backup. Conferir a partida direta para o Brasa, a recuperação em PT e EN, o retorno ao sistema e a preservação do Wi-Fi e da calibração.

### Revisão de interface para a 1.0

- [x] Auditar os 56 componentes XML do painel e conferir a renderização em 800 × 480 em PT e EN, nos temas claro e escuro. Rever a Inicial, o Andamento, o IFS, Arquivos, Avisos, Calibração, Preferências e as rotas de Manutenção. Padronizar a altura de toque dos controles revisados, corrigir a paginação da estabilização e a área de ajuste da ventoinha e conferir contraste e ícones.
- [x] Conferir o Resumo, Timelapses e o diálogo de remoção do plugin Brasa em cinco larguras de 320 a 1200 px, em PT e EN, nos dois temas. Alinhar bico, mesa e ventoinha, manter as etapas em uma coluna e preservar o foco ao selecionar um vídeo. Os controles visíveis mediram pelo menos 44 px e os cenários passaram sem rolagem horizontal.
- [x] Conferir em bancada a Inicial da recuperação em PT, EN e RU. Reservar espaço para a próxima partida ao lado do sistema instalado, com destino principal, recuperação e estado indisponível simulados.
- [ ] Incorporar as revisões à próxima imagem candidata e ao pacote do plugin. Conferir na AD5X 2 as áreas de toque, o contraste e a leitura no painel físico e abrir a aba revisada no Orca original.

## Beta pública v0.22.1-beta.1

- [x] Conferir o painel Brasa 0.21.7 com a revisão de tempo limite do IFS e a imagem de recuperação 18bdfec67487e1c2.
- [x] Validar em bancada os ZIPs de instalação e atualização, os SHA-256, a conferência contra a imagem de fábrica e os seis cenários do instalador.
- [x] Simular a atualização, a recusa de conteúdo adulterado, a detecção de falha de gravação, o retorno com perfil de compatibilidade e a reinstalação.
- [ ] Repetir a instalação limpa desta beta por pendrive em uma impressora e conferir a partida e a configuração inicial.
- [ ] Testar a atualização com o ZIP publicado em uma impressora e conferir a rede e a calibração.

## Primeira versão estável


- [x] Publicar guias curtos em português e inglês. Conferir que o pacote de teste inclui os dois textos.
- [x] Conferir em disco os ZIPs e os SHA-256 da candidata completa v0.22.0-test.3.
- [ ] Conferir a matriz física e o resultado da instalação e recuperação com a imagem que será distribuída.
- [ ] Confirmar que o Brasa é a única interface no uso normal, desde o primeiro início.
- [x] Preparar as notas candidatas em [PT](../../CHANGELOG.md#unreleased) e [EN](../../docs/brasa/release-notes.en.md), ligadas à compatibilidade e aos guias de instalação e recuperação.
- [ ] Vincular o número da primeira versão e as instruções de recuperação aos artefatos validados na instalação por pendrive.
- [ ] Publicar a primeira release com o ZIP numerado e seu SHA-256 após concluir os itens do MVP.

## Evolução após o MVP

- [x] Avaliar notificações fora da impressora pelo Moonraker. Registrar na documentação os eventos disponíveis e a configuração opcional para falhas específicas do IFS. A integração com um aplicativo será avaliada após o MVP.
- [ ] Ampliar a validação do Brasa para as demais AD5X com instalação, backup e retorno por impressora.
- [x] Documentar como contribuir com novos idiomas e conferir as traduções em [Traduções](../../docs/brasa/traducoes.md). Os testes verificaram a paridade entre PT e EN.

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
- [x] Reconectar a partir do seletor a rede de convidados, conferir os estados de conexão e de obtenção de IP, e voltar a Monteiro usando os dois perfis salvos. O IPv4 permaneceu igual nas duas redes.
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
