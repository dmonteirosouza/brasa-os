# Instalar o Brasa OS na AD5X

[English](installation.en.md)

O Brasa OS está disponível em **beta** para a Flashforge Adventurer 5X. A instalação limpa por pendrive desta versão foi verificada em bancada e ainda precisa de validação na impressora. [Releases do Brasa OS](https://github.com/dmonteirosouza/brasa-os/releases) · [Compatibilidade](compatibilidade.md)

Para enviar placas do computador, instale o **AD5X Universal** no OrcaSlicer. [Guia do AD5X Universal](https://github.com/dmonteirosouza/ad5x-universal)

## Instalação por pendrive

Você vai precisar de uma **Flashforge Adventurer 5X**, um computador que abra arquivos ZIP e um **pendrive vazio em FAT32**, com pelo menos 2 GB livres para o backup. Formatar o pendrive apaga os arquivos que estiverem nele.

1. **Baixe o arquivo terminado em `-install.zip`** na release do Brasa OS.
2. **Extraia o ZIP direto no pendrive.** Abra o pendrive no Explorador de Arquivos, no Finder ou no gerenciador de arquivos do Linux. Na primeira tela do pendrive devem aparecer `flashforge_init.sh` e a pasta `ad5x-install`.
3. Com a impressora **desligada**, conecte o pendrive e ligue a impressora.
4. **Acompanhe a tela.** Mantenha a impressora ligada enquanto ela prepara o backup e instala o Brasa OS.
5. **Retire o pendrive quando a tela pedir.** Se aparecer **Switch off and on**, retire o pendrive antes de desligar e religar pela chave. Quando a configuração inicial do Brasa abrir, siga as instruções do painel e guarde o backup original criado no pendrive.

Se o instalador não abrir, confira o formato FAT32, a posição dos arquivos e se há apenas um pendrive conectado. Em caso de erro, guarde o arquivo `ad5x-install.log` do pendrive.

As validações restantes estão no [checklist do Brasa OS](../../ui/brasa/CHECKLIST.md#beta-pública-v0221-beta1).

## Atualizar uma impressora que já usa o Brasa OS

Com a impressora parada, abra **Mais → Sistema → Atualizações do Brasa OS** e toque em **Verificar agora**. A tela mostra a versão instalada e informa se há uma versão mais recente.

Quando houver uma nova versão, toque em **Revisar atualização**, confira o número e confirme em **Atualizar Brasa OS**. Mantenha a impressora ligada durante o download e o reinício, até a tela Inicial voltar.

Para instalar uma beta baixada, coloque o arquivo `-update.zip` inteiro na primeira tela do pendrive. Na impressora parada, abra **Mais → Sistema → Modo de recuperação**. Na recuperação, abra **Instalar atualização**, selecione o ZIP e siga a tela. [Detalhes sobre versões e atualização](../updates.md)

## Se o painel precisar de recuperação

Com a impressora parada, abra **Mais → Sistema**. Use **Reiniciar painel**
para recarregar a tela. Para entrar no sistema de recuperação, escolha
**Modo de recuperação** e confirme. No menu de recuperação, toque em
**Iniciar sistema** (**Boot main OS** em inglês) para voltar ao Brasa.
Se a recuperação estiver sem endereço de rede e a gravação tiver terminado,
use o mesmo botão no painel para voltar ao sistema principal.

Se a tela do Brasa não abrir e a impressora ainda estiver acessível pela rede,
o backup da interface pode ser recuperado por SSH. [Guia de recuperação para testes](../../ui/brasa/DEVELOPMENT.md)
