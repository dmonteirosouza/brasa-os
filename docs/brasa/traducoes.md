# Contribuir com traduções / Contribute translations

Os textos do painel do Brasa ficam nos arquivos Lua de [português](../../ui/brasa/helix-plugin/brasa/locales/pt.lua) e [inglês](../../ui/brasa/helix-plugin/brasa/locales/en.lua). Edite o texto à direita de cada chave e mantenha as chaves e campos como `%s` e `%d`. Para adicionar um idioma, copie um catálogo e inclua a opção no seletor de idioma e no assistente.

The Brasa panel text lives in the Lua catalogs for [Portuguese](../../ui/brasa/helix-plugin/brasa/locales/pt.lua) and [English](../../ui/brasa/helix-plugin/brasa/locales/en.lua). Edit the text on the right of each key and keep the keys and placeholders such as `%s` and `%d`. To add a language, copy a catalog and add the option to both the language selector and the setup wizard.

Execute os testes antes de enviar a tradução. Abra as telas alteradas nos temas claro e escuro para conferir o espaço dos rótulos e botões.

Run the tests before submitting the translation. Open the changed screens in the light and dark themes to check the space available for labels and buttons.

```sh
python3 ui/brasa/tests/check_package.py
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_ui.lua
```
