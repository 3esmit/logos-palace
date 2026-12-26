# Logos Palace no Basecamp para Apple Silicon

Compilação experimental para macOS arm64. Os três módulos Palace e o Basecamp de desenvolvimento não possuem assinatura de distribuição. Instale somente de uma origem de confiança. O macOS pode impedir a abertura. Não desative as proteções do sistema.

1. Extraia o arquivo do GitHub Actions e depois o arquivo `logos-palace-aarch64-darwin.tar.gz`.
2. Na pasta extraída, execute `bash Instalar.command` em um terminal sem sudo. O instalador baixa as dependências do GitHub, valida os hashes e prepara um perfil dedicado em `~/Applications/LogosPalace`. Se a pasta existir, a instalação para antes de alterá-la.
3. Para abrir, use `~/Applications/LogosPalace/Abrir.command`. Preserve a pasta `profile` e não a compartilhe. Ela pode conter chaves privadas.

O Palace nativo usa LEZ, Storage e Delivery. A instalação precisa de um operador com LEZ compatível, programa Palace publicado, catálogo Storage e par Delivery alcançável. Inicie os serviços pelo Logos Control e use o endereço `palace://` e os dados fornecidos pelo operador. Evite carteiras com fundos. A edição Palace Direto de navegador utiliza outro protocolo de convites.

## Convite do Palace Direto

Na tela inicial do Logos Palace, escolha **Palace Direto**, cole o convite HTTPS completo e clique em **Open in browser**. Essa conversa abre no navegador do sistema, sem configuração de LEZ. Compartilhe o link somente com o grupo.
