# Brasa OS

[English](README.en.md)

Brasa OS é um sistema para a **Flashforge Adventurer 5X**. Na tela da impressora, você acompanha a impressão, escolhe os filamentos, consulta avisos com orientações, ajusta a máquina e configura rede, idioma, tema e sons.

## Comece aqui

O **Brasa OS** é instalado na impressora. O **AD5X Universal** é instalado no computador, dentro do OrcaSlicer, para escolher a impressora e os slots de filamento ao enviar uma placa. [Instale o AD5X Universal no Windows, macOS ou Linux](https://github.com/dmonteirosouza/ad5x-universal#instalar-no-windows-macos-ou-linux)

## Instalar o Brasa OS na impressora

A versão pública disponível é **beta**, para a Flashforge Adventurer 5X. A instalação limpa por pendrive com este pacote ainda precisa de validação física. [Compatibilidade e validações](docs/brasa/compatibilidade.md)

1. **Primeira instalação.** Baixe o arquivo que termina em `-install.zip`. Você vai usar um pendrive FAT32 vazio com pelo menos 2 GB livres para o backup. [Baixe o Brasa OS](https://github.com/dmonteirosouza/brasa-os/releases)
2. **Prepare o pendrive.** Extraia o ZIP dentro dele. Ao abrir o pendrive, você deve ver `flashforge_init.sh` e a pasta `ad5x-install`.
3. **Instale na impressora.** Com a AD5X desligada, encaixe o pendrive, ligue e siga a tela. Mantenha a impressora ligada durante o backup e a gravação. [Passo a passo da instalação](docs/brasa/instalacao.md)

Se você já usa o Brasa OS, veja como usar `-update.zip` ou atualizar pelo painel. [Como atualizar e recuperar o sistema](docs/brasa/instalacao.md#atualizar-uma-impressora-que-já-usa-o-brasa-os)

## Telas do Brasa OS

![Painel do Brasa OS com os controles da ventoinha da peça e o estado das ventoinhas automáticas](docs/brasa/images/ventoinhas.png)

![Menu de recuperação do Brasa OS com opções para iniciar o sistema, instalar, fazer backup e restaurar](docs/brasa/images/recuperacao.png)

*Capturas de bancada com dados de demonstração.*

## Acompanhar o projeto

- [O que já funciona e o que falta validar](ui/brasa/CHECKLIST.md)
- [Área de desenvolvimento](ui/brasa/DEVELOPMENT.md)
- [Compatibilidade](docs/brasa/compatibilidade.md)
- [Contribuir com traduções](docs/brasa/traducoes.md)

Brasa OS é mantido por Danilo Monteiro e colaboradores e nasceu a partir do Kiln OS, de djvalic e colaboradores. [Projeto original](https://github.com/djvalic/kiln-os) · [Licença GPL-3.0](LICENSE)
