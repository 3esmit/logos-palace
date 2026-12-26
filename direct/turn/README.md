# Retransmissão TURN do Palace Direto

Este kit é para quem opera um servidor Linux dedicado. Os visitantes não precisam instalar o coturn, digitar senha do serviço ou abrir portas. O servidor do site emite uma credencial temporária para o navegador e o coturn verifica a assinatura.

## Infraestrutura

Use um servidor Debian com IPv4 público fixo e registro DNS A próprio, sem proxy HTTP no nome do TURN. O serviço exige acesso a sockets TCP e UDP. Uma hospedagem somente HTTP não executa o coturn. Tráfego, servidor e domínio podem gerar custos.

No firewall da máquina e do provedor, preserve o acesso administrativo e permita somente as portas necessárias.

| Uso | Portas de entrada |
| --- | --- |
| Navegador para TURN por TCP | 3478/TCP se usar `turn:` |
| Navegador para TURN com TLS | 5349/TCP se usar `turns:` |
| Retransmissão WebRTC | 49160 a 49359/UDP |

Permita a saída UDP para os participantes. Bloqueie destinos internos, redes de administração e serviços de metadados também no firewall de saída. Use uma máquina sem outros serviços de rede ou credenciais de nuvem. Se houver NAT 1:1, preserve todas as portas do intervalo UDP e confirme que o roteador permite comunicação entre clientes do mesmo retransmissor pelo IPv4 público.

## Preparação no servidor

O roteiro pressupõe uma máquina nova. Não substitua um serviço TURN existente. Copie os arquivos deste diretório para o servidor e execute no próprio diretório.

```bash
sudo apt-get update
sudo systemctl mask coturn.service
sudo apt-get install coturn python3
sudo install -d -m 0750 -o root -g turnserver /etc/palace-turn
sudo install -m 0644 palace-turn.service /etc/systemd/system/palace-turn.service
```

A máscara evita a inicialização automática da configuração padrão do pacote. O serviço dedicado vai usar exclusivamente o arquivo gerado pelo kit.

Escolha um segredo aleatório de 32 bytes em um gerenciador de segredos e mantenha a representação hexadecimal de 64 caracteres minúsculos. Cadastre a sequência literal como segredo de execução `TURN_SECRET` no backend. Forneça essa mesma sequência quando o gerador pedir por entrada oculta. Não coloque o segredo em arquivos do site, histórico do terminal, URL, logs ou mensagens.

### Com TLS

Obtenha uma cadeia de certificados válida para o nome DNS e uma chave correspondente. Instale cópias legíveis apenas pelo administrador e pelo grupo do coturn. Substitua os nomes e o IPv4 de exemplo pelos valores reais.

```bash
sudo install -m 0640 -o root -g turnserver /caminho/fullchain.pem /etc/palace-turn/fullchain.pem
sudo install -m 0640 -o root -g turnserver /caminho/privkey.pem /etc/palace-turn/privkey.pem
sudo python3 configure.py turn.exemplo.org "$IP_PUBLICO" --tls
```

Configure a renovação para atualizar as duas cópias e reiniciar o serviço. Por padrão o coturn também cria um listener TCP simples. Se for usar TLS, mantenha a porta 3478 fechada no firewall.

### Sem TLS

Como alternativa, execute `sudo python3 configure.py turn.exemplo.org "$IP_PUBLICO"` sem a opção de TLS. Essa opção não protege o transporte entre navegador e TURN por TLS. O canal de dados WebRTC tem sua própria cifra.

Nos dois modos, acrescente `--local "$IP_LOCAL"` se a interface tiver um IPv4 local diferente do público. O gerador não substitui uma configuração existente.

## Ativação

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now palace-turn.service
sudo systemctl is-active palace-turn.service
```

Defina no backend a variável `TURN_URL` com o endereço impresso pelo gerador. Use o mesmo relógio UTC sincronizado no serviço e no backend. O usuário deve ser formado pela expiração Unix em segundos, dois-pontos e um identificador aleatório. A senha é o HMAC-SHA1 do usuário em UTF-8, com a sequência literal do segredo em UTF-8 e o resultado binário em Base64 padrão. Essa lógica é exclusiva do backend.

Limite a emissão de credenciais por participante e por sessão já autorizada. Recuse solicitações públicas sem convite válido e nunca as armazene em cache. Considere o prazo de renovação durante sessões longas. O coturn limita a 32 alocações por usuário, 128 no total e 128 KiB/s por alocação em cada sentido. Monitore o consumo e configure alertas no provedor. Restrições no coturn não substituem limites de emissão no backend.

## Verificação

Execute `python3 -B test_config.py` para conferir geração, restrições de endereço e recusa de parâmetros inválidos. Verifique a conexão de duas máquinas em redes diferentes com retransmissão obrigatória. Nas estatísticas do WebRTC, confira se o par escolhido contém um candidato do tipo `relay` e se há tráfego nos dois sentidos. Teste também um convite expirado e o encerramento da sessão. Guarde relatórios sem credenciais e sem endereços pessoais.

Para desligar a instalação dedicada, execute `sudo systemctl disable --now palace-turn.service`, feche as portas e revogue o segredo também no backend. O kit não configura DNS, firewall, certificados ou servidor público automaticamente.
