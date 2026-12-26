# Palace Direto

## Primeira conversa

1. Passe o mesmo arquivo **Palace-Direto.html** para cada pessoa por um canal de confiança. Cada um deve baixar o arquivo no computador e abri-lo no Chrome, Edge ou Firefox moderno. Se o mensageiro mostrar uma prévia, salve o arquivo e abra no navegador.
2. Comecem de preferência no mesmo Wi-Fi. Para tentar redes diferentes, todos podem marcar a opção de descoberta pelo Google antes de entrar. Isso consulta o serviço STUN do Google. A outra ponta pode descobrir seu endereço de rede.
3. Quem recebe o grupo escolhe um apelido, clica em **Abrir meu Palace** e depois em **Convidar**. Copie o código completo e envie pelo mensageiro privado.
4. A outra pessoa escolhe um apelido diferente, clica em **Tenho um convite**, cola o código e clica em **Gerar resposta**. Devolve o código de resposta pelo mesmo mensageiro, mantendo a janela aberta.
5. Quem abriu o Palace cola a resposta e clica em **Conectar**. Repita com um novo convite para cada pessoa. O prazo de troca é de cinco minutos. Não publique os códigos.

A sessão comporta até 16 convidados. O computador do anfitrião conecta os participantes e precisa permanecer ligado com a aba aberta. Fechar ou atualizar a aba encerra a sessão. Para reconectar, gere outro convite.

Se a conexão falhar, confira se os dois usaram a mesma versão, se o código está completo e se o navegador admite WebRTC. Redes corporativas, Wi-Fi com isolamento de clientes e alguns roteadores podem bloquear a conexão direta. A descoberta sozinha não retransmite o tráfego. Se a conexão direta falhar, use TURN conforme a seção final ou tente uma rede local confiável.

## Conversa e avatar

Clique no cenário para se mover. A mensagem enviada pela caixa normal aparece no balão e na conversa da sala. Clique em outra pessoa para sussurrar e confira o destinatário. Clique em **voltar à sala** para sair do privado. O histórico da janela é descartado ao trocar de sala. Em **Avatar**, escolha cor, rosto, chapéu e óculos. Use **Usar este visual** para publicar.

Os sussurros são cifrados entre as janelas. O anfitrião encaminha os dados e distribui as chaves públicas sem verificação independente de identidade. Use com grupos de confiança. Um anfitrião malicioso pode substituir chaves. Os participantes podem guardar o que recebem. Mensagens públicas, nomes e destinos são visíveis ao anfitrião. Não há recuperação de conversas.

## Criar e operar salas

Qualquer participante pode usar **Salas → Criar sala**, escolher um cenário e entrar. Há até 16 salas, incluindo o átrio. Quem criou a sala e o anfitrião podem usar **Gerenciar** para editar nome, cenário e regras, bloquear novas entradas, desconectar participantes ou excluir a sala. A exclusão leva os ocupantes ao átrio. O átrio permanece aberto. Bloquear uma sala preserva os ocupantes atuais.

Quando o navegador permite armazenamento local, a lista de salas, os cenários e as regras ficam salvos no perfil do anfitrião. Use o mesmo navegador, perfil e caminho do arquivo. A propriedade volta ao anfitrião quando o criador sai. Faça uma cópia dos scripts importantes antes de mover o arquivo.

## Regras de exemplo

Crie uma sala chamada Jardim. No átrio, abra **Gerenciar**, cole estas regras e salve.

```
entrada => Bem-vindo ao Palace, {nome}!
resposta oi => Olá, {nome}! Digite /jardim para passear.
portal jardim => Jardim
```

Volte ao átrio para ver a saudação. Escreva **oi** no chat público e depois **/jardim**. O portal respeita o bloqueio da sala de destino. Regras de resposta precisam coincidir com a mensagem inteira, sem distinguir maiúsculas. Sussurros não acionam regras. Cada sala aceita até 16 regras em 1.000 caracteres. A linguagem é limitada a essas três ações e não executa JavaScript ou scripts legados do The Palace.

Esta é uma edição independente para pequenas sessões. Não entra nas salas do Basecamp, não usa LEZ e não importa contas, avatares ou salas de outros clientes.

## Redes diferentes e conexão por TURN

Quando a tentativa direta falhar, solicite ao administrador de um servidor TURN de confiança o endereço, o usuário e uma senha temporária. O Palace não fornece um serviço TURN público. Não use a senha de administração nem o segredo de assinatura do servidor.

1. Antes de abrir ou entrar no Palace, expanda **Redes restritas · servidor TURN**.
2. Preencha os três campos com os dados do provedor. Para redes com UDP restrito, prefira um endereço TLS aceito pelo provedor, como `turns:relay.exemplo.org:443?transport=tcp`. O endereço mostrado é fictício.
3. Com a opção **Exigir retransmissão pelo TURN** desmarcada, o navegador tenta também as rotas diretas. Para testar exclusivamente o servidor, marque a opção nos dois computadores. Cada um usa suas próprias credenciais e a opção de descoberta do Google é ignorada nesse modo.
4. Gere um convite novo e troque os códigos normalmente. A senha não acompanha o convite. O servidor vê metadados de rede. O tráfego do canal WebRTC permanece cifrado.
5. Se não houver resposta, confira a validade das credenciais e se a rede permite o transporte indicado. Para trocar a configuração, reinicie a sessão. O anfitrião deve avisar os convidados antes de fechar a janela.

Uma verificação entre redes externas exige dois aparelhos, por exemplo um computador no Wi-Fi e outro conectado ao ponto de acesso celular. Teste o envio nos dois sentidos, a entrada em outra sala e a reconexão com novo convite. Não envie seus códigos ou credenciais para suporte.
