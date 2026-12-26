# Logos Palace no Basecamp para Linux x86_64

Compilação experimental. O pacote inclui os três módulos Palace sem assinatura. Baixe de uma fonte confiável. Os hashes detectam corrupção, mas não autenticam o autor do pacote. Não use carteiras com fundos ou senhas de outros serviços.

## Instalação

Use uma sessão gráfica Linux x86_64 com Bash, coreutils, curl, tar, gzip e awk. Reserve 3 GB livres para os arquivos temporários e a instalação. Os downloads externos pelo GitHub somam cerca de 490 MiB.

Na pasta do arquivo baixado, abra o terminal e execute sem sudo.

```bash
tar -xzf palace-linux-x86_64.tar.gz
cd palace-linux
bash install-palace-linux.sh
```

Para iniciar o Basecamp agora ou depois, execute

```bash
"$HOME/.local/share/logos-palace/abrir"
```

O inicializador do Basecamp precisa de um caminho de instalação sem espaços ou dois-pontos. Se a pasta pessoal contiver esses caracteres, escolha um caminho absoluto privado e gravável com `PALACE_DESTINO=/caminho/privado/palace bash install-palace-linux.sh`. Execute o arquivo `abrir` dentro desse diretório.

O instalador extrai os AppImages localmente, sem exigir FUSE. Instala o Palace, o Control, o Delivery, o Storage e o LEZ Core em um perfil dedicado. Se já existir uma instalação nesse caminho, o instalador para sem substituí-la. A pasta `~/.local/share/logos-palace/profile` pode conter dados privados e chaves. Preserve-a e nunca compartilhe essa pasta.

Para preparar a instalação sem rede, execute `bash install-palace-linux.sh --baixar` antes de sair da rede. Leve a pasta extraída inteira, inclusive `deps`, para a máquina de destino e execute `bash install-palace-linux.sh` nela. Cada dependência é conferida por SHA-256. Se houver divergência, confira a origem e obtenha novamente o arquivo indicado.

## Entrar em um Palace

1. Combine com o operador o ambiente LEZ, o endereço `palace://`, o catálogo Storage e o endereço de um par Delivery alcançável. Todos precisam usar versões compatíveis do Core e o mesmo ambiente.
2. No Basecamp, abra Logos Control e configure Storage e LEZ conforme o operador. Inicie os nós.
3. Abra Logos Palace, escolha a entrada em um Palace existente, forneça o endereço, o catálogo e seus dados locais. Configure Delivery com o par indicado.
4. Confira a sincronização e a presença de outro participante. Em Rooms, escolha uma sala ou use o código fornecido pelo criador. Esse código isolado não substitui o convite do Palace.

## Limites do ambiente

O instalador usa o perfil LEZ de lançamento. Ele não configura um sequenciador, não publica os programas de rede nem cria uma rede pública. Para criar um Palace, o operador precisa fornecer LEZ com o programa Palace correspondente, transferência autenticada compatível com a carteira e histórico acessível ao Core. Precisa também manter os recursos Storage disponíveis e divulgar um par alcançável.

A versão LEZ usada no ensaio local precisou de um adaptador de histórico e apresentou sincronização degradada. Esse ambiente de desenvolvimento e seu adaptador ficam fora do instalador. Se o histórico ou o programa esperado estiver indisponível, criar ou entrar pode falhar. A operação pela internet pública continua sem validação.

## Convite do Palace Direto

Na tela inicial do Logos Palace, escolha **Palace Direto**, cole o convite HTTPS completo e clique em **Open in browser**. Essa conversa abre no navegador do sistema, sem configuração de LEZ. Se o ambiente não tiver um portal de desktop, abra o convite diretamente no navegador. Compartilhe o link somente com o grupo.
