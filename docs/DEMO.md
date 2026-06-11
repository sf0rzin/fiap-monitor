# Roteiro de Demonstração — Project Ampulex (FIAP)

Script de ~5 minutos. Os momentos de maior impacto estão marcados com **[WOW]**.

## O pitch (30 segundos)

Hoje a monitoria opera no improviso: os chamados caem num chat do Teams onde **todos** recebem **tudo**, e o monitor precisa ir **fisicamente** até a sala — mesmo quando é só um cabo solto. Ligar/desligar os PCs é manual, sala a sala; defeitos aparecem tarde ou nunca; e **já houve furto de componentes** sem ninguém perceber.

**Project Ampulex** é um painel dentro do **próprio intranet** (mesma stack, mesmo login, mesma cara) que ataca as duas dores — e controla as máquinas como a vespa-joia controla seu hospedeiro: **com precisão e sem instalar nada nelas.**

## Antes de começar

- Ambiente **já no ar na AWS**. URL da demo (passa o filtro do campus): **https://d2b6d3fit1ofv7.cloudfront.net/**
- Abra **duas janelas** (monitor e aluno) para o chat ao vivo.
- Deixe o **console da AWS (EC2)** aberto numa aba — é a prova de que a energia é real.
- Furto: terminal pronto com `bash infra/deploy/furto.sh on` / `off`.

---

## Roteiro (5 minutos)

### Ato 0 — A casa (15s)
Abra a URL. *"Isto é o intranet da FIAP — mesmo tema, mesma fonte, mesmo login. O Ampulex vive aqui dentro, parece nativo."* Mostre os dois itens da Monitoria no dashboard.

### Ato 1 — Atendimento ao Aluno (M1) · ~1m30
1. **Entrada do aluno:** `/Chamado/Mesa?sala=201` → *"Na mesa do professor tem este QR. O aluno aponta a câmera"* → o formulário abre já com a sala.
2. **Abrir o chamado:** nome, "Esqueci a senha", enviar. *"O aluno já está num chat com a monitoria."*
3. **[WOW] Fila por andar:** janela do monitor → **Atendimento ao Aluno** → *"O chamado caiu SÓ na fila do monitor do andar 2. Os outros nem veem."* Clique **Assumir**.
4. **[WOW] Chat ao vivo (SignalR):** monitor escreve → aparece na hora no aluno, e vice-versa.
5. **[WOW] Resolver remoto:** na sidebar, **Resetar senha** → vira mensagem de sistema nos dois lados. *"Resolvido SEM sair da sala, sem interromper a aula."* Finalize com **Resolver**.

### Ato 2 — Salas e Equipamentos (M2), agentless · ~2m  (o coração)
1. **Painel da sala 202:** **Salas e Equipamentos** → **Sala 202**. *"Três PCs Windows reais. CPU, RAM, disco — ao vivo."*
2. **[WOW] Saúde sem instalar nada:** *"Nada roda nesses PCs. O servidor de controle entra por WinRM nativo — o mesmo que uma GPO habilita — lê a saúde e sai. O agente saiu da ponta e foi pro servidor."*
3. **[WOW] Desligar de verdade:** na linha de um aluno, **Desligar**. Vá ao **console da AWS** → a instância vai para **`stopped`**. *"Não é um status fake no banco — a máquina desligou de verdade, via `shutdown` por WinRM. O professor continua ligado; só o aluno desligou."*
4. **[WOW] Ligar:** **Ligar** → no console, `stopped → running` em segundos. *"Na FIAP, esse mesmo gatilho dispara o Wake-on-LAN a partir do PC do professor, que fica ligado o dia todo. Aqui na nuvem, onde não há WoL, a energia é fiel pela API da AWS."*
5. **[WOW] Furto:** no terminal, `bash infra/deploy/furto.sh on`. Em ~30s, recarregue o painel → **alerta vermelho "Possível furto: RAM..."**. *"O sistema percebeu que sumiu um pente, comparando o inventário lido via WinRM com o baseline."* (Depois: `furto.sh off`.)

### Ato 3 — A arquitetura (1m) · o diferencial técnico
*"As salas são rede isolada; ninguém as alcança direto, nem nós."*
- O monitor fala **só com o intranet**.
- O intranet **autentica, autoriza (RBAC por andar) e enfileira** o comando.
- O **servidor de controle PUXA** a fila (pull-only) e executa na sala. **Sem porta de entrada** — impossível invadir de fora.
- Permissão **mínima**: só liga/desliga as máquinas marcadas; nunca toca o resto da infra.
- Todo health é assinado por **HMAC**; toda ação é **auditada**.

*"Resumindo o argumento: a FIAP não precisa instalar nada nem comprar nada — é orquestrar o que ela já tem. Absurdamente fácil de adotar."*

---

## Perguntas da banca
Respostas afiadas em [`QA-BANCA.md`](QA-BANCA.md) (autenticação, anti-replay, escala, custo, "por que não comprar pronto", LGPD).

## Em números
Dois módulos completos, controle **agentless** de um parque Windows real, rede isolada com least-privilege, infra como código (Terraform), SDK compartilhado entre intranet e servidor — **tudo verificado ponta a ponta na AWS.**
