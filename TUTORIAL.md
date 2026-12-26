# Seu primeiro encontro no Palace

Com um convite do **Palace Direto**, você e seus amigos podem conversar pelo navegador ou pelo aplicativo. Basta ter internet e escolher um apelido. A primeira pessoa a entrar recebe o grupo e precisa manter a janela aberta.

| O que você recebeu? | Como entrar |
| --- | --- |
| Link HTTPS do Palace Direto com `#` | Abra no navegador ou cole no aplicativo **Palace Direto**. |
| Endereço `palace://` de um operador | Use **Join Palace** no Logos Basecamp com os dados do operador. |
| Código `palace-room:` | No Basecamp, entre no Palace e na sala de origem indicados por quem enviou o código. Abra **Rooms → Enter room code**. |
| Arquivo `Palace-Direto.html` | Essa edição troca códigos entre os participantes. Siga o [guia do arquivo HTML](https://github.com/3esmit/logos-palace/blob/main/direct/COMECAR.md). |

## 1. Entre pelo link e convide alguém

1. Abra o link completo recebido de alguém de confiança. Verifique se começa com `https://palace-direto.adoredknoll5.chatgpt.site/#` e se há uma sequência de caracteres depois de `#`.
2. Digite um apelido diferente dos demais e clique em **Entrar na sala**. Você começa no **Átrio**.
3. Se você foi a primeira pessoa a entrar, clique em **Convidar → Copiar link**. Envie esse mesmo link em privado aos amigos. Até 16 convidados podem participar.
4. Aguarde os apelidos aparecerem na lista e envie uma mensagem. Cada pessoa deve ver o próprio avatar e os demais participantes da sala.

O endereço sem a parte depois de `#` exibe **Acesso por convite**. Peça o link inteiro a quem já tem acesso. O botão **Copiar link** compartilha o convite do grupo atual. Não publique o convite em issues, capturas de tela ou comentários do GitHub.

## 2. Converse e personalize seu avatar

- **Andar** — clique em um ponto livre da cena.
- **Falar na sala** — escreva na caixa de conversa e pressione **Enter**.
- **Sussurrar** — clique no avatar ou no nome de outra pessoa. Confira o destinatário na faixa com o cadeado antes de enviar. Clique em **voltar à sala ×** para retomar a conversa pública.
- **Mudar o visual** — clique em **Avatar**, escolha rosto, cor, chapéu e óculos. Confira a prévia e clique em **Usar este visual**. Peça a um amigo que confirme se os dois acessórios apareceram juntos.

Os sussurros são cifrados entre os participantes. O anfitrião distribui as chaves públicas e os apelidos não têm verificação independente. Use o convite com pessoas de confiança. A troca de sala limpa a conversa da tela. Não há histórico central para recuperar.

## 3. Crie duas salas e experimente um portal

Qualquer participante pode criar salas. O limite é de 16, contando o Átrio.

1. Abra **Salas → Criar sala**. Dê o nome **Praia**, escolha um cenário e clique em **Criar e entrar**.
2. Repita o processo para criar uma sala chamada **Café**. Fique no Café.
3. Clique em **Gerenciar**. Cole as três linhas abaixo em **Script da sala** e clique em **Salvar alterações**.

```text
entrada => Boas-vindas, {nome}!
resposta oi => Olá, {nome}! Digite /praia para ir à Praia.
portal praia => Praia
```

4. Peça a alguém que entre em **Salas → Café**. A saudação deve incluir o apelido de quem acabou de entrar.
5. Na conversa pública do Café, envie apenas `oi`. Todos na sala devem ver a resposta automática.
6. Digite `/praia`. Você deve chegar à sala Praia. O comando move apenas quem o enviou.

Em **Gerenciar**, o criador da sala e o anfitrião podem mudar o cenário, bloquear novas entradas, desconectar participantes ou excluir a sala. O bloqueio preserva quem já está dentro. A exclusão devolve os ocupantes ao Átrio, que permanece aberto. Se o criador sair, o anfitrião assume a sala. Guarde uma cópia das regras importantes.

## 4. Instale o aplicativo se preferir

Abra [Releases do Logos Palace](https://github.com/3esmit/logos-palace/releases) e procure a pré-release **Desktop**. Em **Assets**, escolha o pacote do seu computador. Os arquivos **Source code** contêm o código-fonte.

| Computador | Pacote Palace Direto | Como abrir |
| --- | --- | --- |
| Windows x64 | `win-x64.exe` | Execute o instalador e abra Palace Direto. |
| Mac com chip Apple | `mac-arm64.dmg` | Abra a imagem e arraste o aplicativo para Aplicativos. |
| Mac com processador Intel | `mac-x64.dmg` | Abra a imagem e arraste o aplicativo para Aplicativos. |
| Debian ou Ubuntu x64 | `linux-amd64.deb` | Abra no instalador de aplicativos da distribuição. |
| Outras distribuições Linux x64 compatíveis | `linux-x86_64.AppImage` | Nas propriedades do arquivo, permita a execução e abra-o. Pode exigir FUSE. |

Os nomes da tabela são os finais dos arquivos. Para conferir o download antes de abrir, baixe também `SHA256SUMS`. Na pasta do download, substitua `ARQUIVO` pelo nome completo do pacote e compare o resultado com a linha correspondente.

| Sistema | Comando |
| --- | --- |
| Windows PowerShell | `Get-FileHash .\ARQUIVO -Algorithm SHA256` |
| macOS | `shasum -a 256 ARQUIVO` |
| Linux | `sha256sum ARQUIVO` |

Se o hash divergir, descarte o arquivo e baixe-o novamente. São pacotes experimentais, sem assinatura de distribuidor no Windows e sem notarização da Apple. Se o sistema impedir a abertura, mantenha as proteções ativas e use o navegador.

No aplicativo, cole o convite completo e selecione **Abrir sala**. Para abrir outro convite, use **Ctrl+L** ou **⌘L**. Guarde o link em local privado, pois o aplicativo não o salva.

## 5. Use o Logos Basecamp

Os pacotes do Basecamp incluem um instalador para um perfil separado. Baixe o arquivo correspondente na mesma release, extraia-o e leia `INSTALAR.md`. Na pasta extraída, execute o instalador sem `sudo`. Ele baixa e confere as dependências.

| Sistema e arquivo | Instalar | Iniciar |
| --- | --- | --- |
| Linux x64 · `logos-palace-x86_64-linux.tar.gz` | `bash install-palace-linux.sh` | `~/.local/share/logos-palace/abrir` |
| Mac com chip Apple · `logos-palace-aarch64-darwin.tar.gz` | `bash Instalar.command` | `~/Applications/LogosPalace/Abrir.command` |

**Para conversar com quem usa o link HTTPS**, abra Logos Palace, selecione **Palace Direto · Web invitation**, cole o convite completo e clique em **Open in browser**. A sala abre no navegador do sistema.

**Para participar da rede nativa**, peça ao operador o endereço do Palace, o ambiente LEZ, o catálogo Storage e um par Delivery acessível. Siga o guia do pacote para configurar os serviços no Logos Control. Abra **Join Palace** e confira se um colega aparece em **Users**. Use versões compatíveis e preserve as chaves do perfil. Não use carteiras com fundos.

Após o registro, abra **Rooms** com **Ctrl+G** em Atrium ou Lounge. Escolha um nome e um tema e use **Create room**. Em **Share room → Copy code**, copie o código para um colega que esteja na mesma sala de origem. Salas comunitárias compartilham o canal público da sala de origem. Para uma mensagem privada, use **Whisper**.

## Se alguém não conseguir entrar

| Sintoma | O que fazer |
| --- | --- |
| A tela mostra **Acesso por convite** | Copie novamente o link, incluindo tudo depois de `#`. |
| A conexão demora | Mantenha as duas janelas abertas. O Palace Direto tenta WebRTC direto ou TURN e, se a entrada falhar, tenta HTTPS automaticamente. |
| Um amigo aparece conectado, mas você não o vê | Abra **Salas** e confira se estão na mesma sala. Verifique o bloqueio de novas entradas. |
| O anfitrião fechou ou atualizou a janela | A sessão termina. Voltem pelo mesmo link. Após uma queda, a liberação pode levar cerca de 100 segundos. |
| A regra não responde | Confira o nome do destino. Use uma regra por linha e envie a mensagem inteira na conversa pública da sala que contém a regra. |

Na conversa por link, a indicação **via TURN** ou **via HTTPS** informa o caminho escolhido. O serviço comunitário de [Evan Brass](https://turn.evan-brass.net/) oferece TURN. No caminho HTTPS, o site mantém pacotes cifrados temporariamente até a confirmação ou limpeza da sessão. Provedores de rede e participantes podem ver endereços de rede. A disponibilidade depende desses serviços.
