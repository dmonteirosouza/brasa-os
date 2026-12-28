# Compatibilidade do Brasa OS

[English](compatibility.en.md)

| Item | O que foi conferido |
| --- | --- |
| Impressora | Flashforge Adventurer 5X. A AD5X 2 é a unidade de teste do Brasa. |
| Firmware de partida | O instalador verifica o modelo, o estado do firmware original, a disposição das partições, o kernel e o espaço disponível. A verificação sem gravação passou com o backup original da unidade de teste nos dois slots. |
| Rede e painel | Wi-Fi, tela de 800 × 480 e interface Brasa em português e inglês. |
| Ventoinhas e sensores | Luz da câmara, temperaturas, ventoinhas e presença de filamento foram verificadas na AD5X 2. |
| Câmera e timelapse | Dependem de uma câmera disponível ao sistema. A visualização remota da tela no Fluidd é separada da câmera da câmara. |
| OrcaSlicer | A integração usa o plugin AD5X Universal no OrcaSlicer oficial. Seu código está disponível no repositório do plugin. [AD5X Universal](https://github.com/dmonteirosouza/ad5x-universal) |

A instalação física por pendrive, a matriz de impressão e a recuperação da imagem pública fazem parte da validação do MVP. [Checklist](../../ui/brasa/CHECKLIST.md) · [Guia de instalação e recuperação](instalacao.md) · [Sinais e acessórios](sinais-ad5x.md)
