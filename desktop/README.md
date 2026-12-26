# Palace Direto para computador

Este cliente abre a mesma sala dos amigos que usam o site do Palace Direto. Ele exige internet. Os módulos para Logos Basecamp são uma distribuição separada e usam outra rede.

## Instalar e entrar

No GitHub, abra **Actions → Palace Direto desktop**, escolha uma execução concluída e baixe o arquivo correspondente ao computador na seção **Artifacts**. Extraia o ZIP. O diretório de instaladores inclui os hashes SHA-256.

| Computador | Pacote |
| --- | --- |
| Windows x64 | Instalador EXE |
| macOS em Apple Silicon | DMG arm64 |
| macOS em Intel | DMG x64 |
| Linux x64 | DEB para Debian/Ubuntu ou AppImage com permissão de execução em distribuições compatíveis |

São compilações de desenvolvimento. O pacote macOS usa assinatura local ad hoc e não passou por notarização da Apple. O Windows não possui assinatura de distribuidor. Se o sistema bloquear a instalação, abra o convite no navegador. No Linux, o AppImage pode precisar de FUSE e de suporte à sandbox do Chromium.

1. Abra o aplicativo e cole o link completo recebido, incluindo o trecho depois de `#`.
2. Selecione **Abrir sala**, escolha um apelido e entre. A primeira pessoa precisa manter a janela aberta enquanto receber os amigos.
3. Para mudar de convite, use **Palace Direto → Abrir outro convite**, **Ctrl+L** ou **⌘L**. O programa não guarda o convite. A sessão do site é mantida em memória até fechar o aplicativo.

O cliente só aceita convites de `palace-direto.adoredknoll5.chatgpt.site`. Compartilhe o link completo apenas com pessoas de confiança. Nenhum convite vem embutido. A conexão é controlada pelo serviço do Palace Direto. O uso de TURN depende das condições da rede e do serviço de retransmissão.

## Desenvolvimento

Na pasta `desktop`, com Node.js 24 e npm, execute estes comandos.

```sh
npm ci
npm test
npm run smoke
npm start
```

O teste de janela usa o Electron com a sandbox ativa e um convite aleatório. Ele interrompe a navegação antes de enviar tráfego. No Linux sem monitor, use `xvfb-run -a npm run smoke`.

Para gerar os pacotes locais em um diretório de saída limpo, execute `npm run package` e `node verify.cjs`. O diretório de saída é `dist`. A automação do GitHub cria os pacotes quando os arquivos do cliente ou do fluxo mudam. Também é possível executar o fluxo manualmente.
