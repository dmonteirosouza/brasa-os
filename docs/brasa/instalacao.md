# Instalar o Brasa OS na AD5X

[English](installation.en.md)

O instalador público está em preparação. Quando a primeira versão estiver pronta, você encontrará um ZIP com o número da versão na página de versões do projeto. [Versões do Brasa OS](https://github.com/dmonteirosouza/brasa-os/releases)

## Instalação por pendrive

Você vai precisar de uma **Flashforge Adventurer 5X** e de um **pendrive vazio em FAT32**, de preferência com pelo menos 2 GB livres para o backup. Formatar o pendrive apaga o que estiver nele.

1. **Baixe o ZIP** da versão do Brasa OS.
2. **Extraia o conteúdo no pendrive.** Os arquivos da instalação devem aparecer assim que você abrir o pendrive.
3. Com a impressora **desligada**, conecte o pendrive e ligue a impressora.
4. **Acompanhe a tela.** Mantenha a impressora ligada enquanto ela prepara o backup e instala o Brasa OS.
5. **Retire o pendrive quando a tela pedir.** Depois, siga a configuração inicial na tela do Brasa.

O ZIP será publicado depois de testar a instalação e a recuperação em uma AD5X e confirmar que ela abre diretamente na interface Brasa. [Checklist do MVP](../../ui/brasa/CHECKLIST.md#primeira-versão-pública)

## Se o painel precisar de recuperação

Com a impressora parada, abra **Mais → Sistema**. Use **Reiniciar painel**
para recarregar a tela. Para entrar no sistema de recuperação, escolha
**Modo de recuperação** e confirme. No menu de recuperação, **Boot main OS**
volta para o Brasa.

Se a tela do Brasa não abrir e a impressora ainda estiver acessível pela rede,
o backup da interface pode ser recuperado por SSH. [Guia de recuperação para testes](../../ui/brasa/DEVELOPMENT.md)
