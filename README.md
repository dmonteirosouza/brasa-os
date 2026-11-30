# Brasa OS

[Read in English](README.en.md)

Brasa OS é um sistema aberto para a **Flashforge Adventurer 5X (AD5X)**. O projeto desenvolve uma interface tátil própria e integra os controles da impressora, o sistema de filamentos IFS e o monitoramento de impressão. O foco desta etapa é deixar os fluxos que o operador usa todos os dias acessíveis no painel da máquina.

## O que está disponível

- **Painel da impressão.** Temperaturas, miniatura, etapas de preparo, andamento e estimativas de material em gramas.
- **IFS e arquivos.** Quatro slots com cores e estado do filamento, arquivos locais com miniaturas e mapeamento dos slots na hora de imprimir.
- **Manutenção.** Movimento dos eixos, visualização da malha, calibração completa ou isolada e comparação de amostras para a primeira camada.
- **Preferências.** Temas claro e escuro, português e inglês, volume selecionado em uma lista e interruptor para sons de impressão.
- **Wi-Fi.** Rede conectada, busca de redes, perfis salvos e informações de conexão no painel.

O [AD5X Universal](https://github.com/dmonteirosouza/ad5x-universal) é um plugin separado para enviar trabalhos pelo OrcaSlicer oficial. Ele também atende máquinas com o firmware original da Flashforge.

## Instalação e validação

A interface Brasa 0.16.1 é validada em uma AD5X de teste. O pacote da interface roda sobre uma instalação AD5X compatível com Klipper, Moonraker e HelixScreen. Os scripts de instalação guardam uma cópia da interface anterior para recuperação.

- [Guia técnico da interface, instalação e restauração](ui/brasa/README.md)
- [Checklist de funcionalidades e testes na impressora](ui/brasa/CHECKLIST.md)
- [Documentação da plataforma, instalação de base e recuperação](docs/install.md)

## Desenvolvimento

A interface usa componentes nativos XML/Lua do HelixScreen. Ao desenhar uma preferência, use um seletor para escolher entre opções e um switch para ligar ou desligar. Mantenha os rótulos em português e inglês e confira os controles na tela de 800 × 480.

```sh
python3 ui/brasa/tests/check_package.py
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_ui.lua
```

Execute os comandos na raiz do repositório. Consulte [CONTRIBUTING.md](CONTRIBUTING.md) para o fluxo de desenvolvimento.

## Origem e licença

Brasa OS é mantido por Danilo Monteiro e colaboradores. O repositório deriva do [Kiln OS](https://github.com/djvalic/kiln-os), de djvalic e colaboradores. A base Buildroot, Klipper, Moonraker, Fluidd e HelixScreen mantém suas respectivas licenças e atribuições. A documentação histórica da base continua disponível em [docs](docs).

[Licença GPL-3.0](LICENSE)
