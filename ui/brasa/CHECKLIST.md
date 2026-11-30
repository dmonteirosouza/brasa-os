# Brasa OS — checklist de implementação e validação

Atualizado em 2026-11-29. `[x]` significa implementado e conferido; etapas que
precisam de impressão real permanecem abertas até esse teste acontecer.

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
- [ ] Validar as etapas acompanhando uma impressão real (não iniciar sem solicitação).

## Próximas revisões

- [ ] Avaliação do toque/legibilidade pelo operador durante uso normal.
- [ ] Integrar o mesmo padrão visual aos demais menus nativos.
