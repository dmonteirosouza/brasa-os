# Sinais e acessórios da AD5X

[English](signals-ad5x.en.md)

| Função | Evidência na AD5X 2 |
| --- | --- |
| Luz da câmara | O interruptor do Brasa altera a saída da luz. |
| Ventoinhas | O Brasa lê a ventoinha da peça, a do hotend e a da placa. A ventoinha da peça tem ajuste manual. |
| Alimentador IFS | O Klipper informa ligação, slot, operação, etapa e falha do IFS. O sensor do cabeçote informa presença de filamento. |
| Câmera e timelapse | A webcam USB Logitech C270 forneceu imagem ao vivo e fotos ao Moonraker. |

## Rotinas de manutenção

| Rotina | Caminho no Brasa |
| --- | --- |
| Referenciar e mover eixos, desligar motores | Mais → Movimento |
| Aquecer, desligar os aquecedores e controlar a luz | Inicial → Aquecimento e luz |
| Carga, ejeção e troca de slot | IFS |
| Ajustar a caixa de purga e conferir a posição | Mais → Movimento → Caixa de purga |
| Conferir componentes, ajustar PID, medir malha e vibração ou ajustar Z | Mais → Calibração |
| Versão instalada, reinício de serviços e retorno por recuperação | Mais → Sistema |

Abra **Mais → Sistema → Diagnóstico** para ver se há uma câmera habilitada e se o timelapse está ativo. Para escolher a câmera que vai gravar, abra **Fluidd → Configurações → Timelapse** e selecione a câmera da impressora. A entrada `screen` mostra o painel remoto. [Configuração do timelapse](https://github.com/djvalic/kiln-timelapse#use)

Para tirar uma foto ao concluir cada camada com o bico na caixa de purga, habilite o plugin `brasa-timelapse` com o plugin `timelapse` instalado. No Orca, escolha **Imprimir placa** e ligue **Timelapse** na janela de envio. O AD5X Universal coloca as chamadas por camada no arquivo. O Brasa usa a posição da caixa salva em **Mais → Movimento → Caixa de purga**.

Para um perfil manual, selecione o modo por camada no Fluidd, ligue a gravação e a geração automática e deixe o estacionamento do Fluidd desligado.

No perfil da impressora no Orca, acrescente este trecho ao **G-code antes da mudança de camada**.

```gcode
{if layer_num > 0}
BRASA_TIMELAPSE_FRAME
{endif}
```

No **G-code de fim da máquina**, coloque `BRASA_TIMELAPSE_FRAME` antes de `PRINT_END` para fotografar a última camada. Use uma única chamada de captura por camada no perfil. Aponte a câmera para o centro da mesa, acima da borda da chapa. Depois da impressão, abra **Brasa → Timelapses** no Orca para assistir ou baixar o vídeo. O MP4 fica salvo na impressora, na pasta `/home/klipper/printer_data/timelapse/`.

## Filamento presente sem avanço

O IFS original tem um sensor Hall por slot que lê uma roda movida pelo filamento. No modo serial, a leitura já vem no campo `stall` da resposta `F21`. A proteção experimental compara esse sinal com a posição comandada do extrusor. Depois de observar avanço no slot ativo, o Brasa pausa se a roda permanecer parada por três leituras e o extrusor pedir pelo menos 35 mm líquidos de filamento. O aviso indica o slot e a retomada é manual. Sem leituras válidas ou com o IFS ocupado, a contagem recomeça.

Em bancada, a função é habilitada com `motion_guard: True` na seção `[ifs]` do `local.cfg`. O limite de extrusão `motion_guard_distance` começa em 35 mm e o limiar de mudança `motion_guard_delta` começa em 48 unidades da leitura de 12 bits. São valores de bancada a calibrar na máquina antes da ativação. O sensor acompanha o avanço no IFS. Se o filamento se mover ali e ainda assim faltar material na saída do bico, essa proteção pode não detectar a falha. [Protocolo do IFS](../ifs-protocol.md#commands)

## Notificações

O Moonraker pode enviar notificações de início, pausa, retomada, conclusão, erro e cancelamento para um destino configurado pelo operador. Para um aviso específico do IFS, seria preciso acionar o notificador no evento da falha. A validação atual usa o histórico e os avisos locais do Brasa. [Moonraker · Notificador](https://moonraker.readthedocs.io/en/latest/configuration/#notifier)

## Tempos de referência na AD5X 2

Três pré-cargas normais do PLA no A1 levaram de 21,8 a 23,6 s da detecção pelo controlador até a liberação. Um aviso fixo a 20 s teria disparado nas três. Em outra captura, o bico chegou a 2 °C do alvo de 220 °C em 94,9 s partindo de 36 °C e em 53,2 s partindo de 140 °C. A mesa levou 137,3 s para chegar a 2 °C do alvo de 65 °C partindo de 40,5 °C. Um aviso fixo a 90 s teria sinalizado um aquecimento normal do bico e o aquecimento normal da mesa.

Uma avaliação de avisos antecipados precisa considerar o slot e a etapa do IFS, a temperatura de partida e o alvo de cada aquecedor. Os dados atuais servem de referência para a AD5X 2. Uma amostra maior é necessária antes de configurar limiares automáticos.
