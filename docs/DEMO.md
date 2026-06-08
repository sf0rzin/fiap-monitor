# Roteiro de Demonstração — Painel da Monitoria (FIAP)

> Script de ~5 minutos para a apresentação. Os **"wows"** estão marcados com 🌟.

## O pitch (30 segundos)

Hoje a monitoria opera no improviso: os chamados caem num chat do Teams onde **todos** recebem **tudo**, e o monitor precisa ir **fisicamente** até a sala — mesmo quando é só um cabo solto ou o ar-condicionado. Ligar/desligar os PCs é manual (sala a sala), defeitos só aparecem tarde ou nunca, e **já houve roubo de componentes** sem ninguém perceber.

O **Painel da Monitoria** é um módulo dentro do **próprio intranet** (mesma stack ASP.NET MVC 5, mesmo login, mesma cara) que ataca as duas dores:
- **Atendimento ao Aluno** — fila roteada por andar + chat em tempo real; o monitor resolve remoto, sem interromper a aula.
- **Salas e Equipamentos** — liga (WoL) / desliga / health check / **detecção de furto**, respeitando a rede isolada real.

---

## Antes de começar (setup)

1. **Postgres** (Docker): `docker run -d --rm --name monitoria-pg -e POSTGRES_PASSWORD=dev -e POSTGRES_DB=monitoria -p 55432:5432 postgres:16-alpine`, depois aplicar `db/migrations/0001_init.sql` e `db/seed.sql`.
2. **App** no IIS (site `Monitoria`, porta **8080** — ver `app/README.md`).
3. Abra **duas janelas**: uma para o **monitor**, outra para o **aluno** (para o chat ao vivo).

---

## Roteiro (5 minutos)

### Ato 0 — A casa (15s)
`http://localhost:8080/` → *"Isto é o intranet da FIAP — mesmo tema, mesma fonte (Gotham), mesmo login. Nosso painel vive aqui dentro, parece nativo."* Mostre os dois cards.

### Ato 1 — Atendimento ao Aluno (M1) · ~2 min
1. **A entrada do aluno:** `/Chamado/Mesa?sala=201` → *"Na mesa do professor tem este QR. O aluno aponta a câmera..."* → o formulário abre já com a sala.
2. **Abrir o chamado:** nome, sala 201, "Esqueci a senha". Enviar. *"Pronto — o aluno já está num chat com a monitoria."*
3. 🌟 **Fila por andar:** na janela do monitor → **Atendimento ao Aluno**. *"O chamado caiu SÓ na fila do monitor do andar 2. Roteamento automático por andar — os outros monitores nem veem."* Clique **Assumir**.
4. 🌟 **Chat ao vivo (SignalR):** o monitor escreve → aparece **na hora** na tela do aluno; o aluno responde → aparece no monitor. *"Tempo real, sem recarregar."*
5. 🌟 **Resolver remoto (o coração do pitch):** na sidebar, **🔑 Resetar senha**. A ação vira mensagem de sistema no chat, **dos dois lados**. *"O monitor resolveu SEM sair da sala, sem interromper a aula."* Finalize com **Resolver chamado**.

### Ato 2 — Salas e Equipamentos (M2) · ~2 min
1. **Dashboard:** **Salas e Equipamentos** → Sala 201. *"Cada PC, status, CPU/RAM/disco/temperatura."*
2. **Health real, sem instalar nada:** no terminal, `powershell agent\healthcheck.ps1 -Fixture demo\pc-fixtures\aln-201-01.json`. Recarregue. *"Veio de um script PowerShell que roda no boot via GPO — nada instalado. Validado por HMAC: payload sem assinatura é rejeitado com 401."*
3. 🌟 **Anti-furto:** `powershell agent\healthcheck.ps1 -Fixture demo\pc-fixtures\aln-201-01-furto.json` (RAM removida). Recarregue → **alerta vermelho "Possível furto: RAM..."**. *"O sistema percebeu que sumiu um pente de RAM, comparando o inventário com o baseline."*
4. 🌟 **Controle de energia:** **Desligar todos** → terminal `powershell agent\relay-sim.ps1` → recarregue: todos offline. **Ligar (WoL)** → `relay-sim` → online. *"O monitor liga/desliga a sala daqui — mas nunca fala direto com ela."*

### Ato 3 — A arquitetura de segurança (1 min) · o diferencial técnico
*"As salas são rede isolada; ninguém as alcança direto, nem nós. Então:"*
- O monitor fala **só com o intranet**.
- O intranet **autentica, autoriza (RBAC por andar) e enfileira** o comando.
- O **servidor-relay PUXA** a fila (pull-only) e executa na sala. **O relay não tem porta de entrada** — impossível invadir de fora.
- O health é validado por **HMAC** (sobre o corpo bruto) + IP do netblock FIAP.

*"Montamos tudo para simular na AWS, com as salas como subnets isoladas — dá pra provar com dois `curl` que o monitor não alcança a sala, mas o relay sim."*

---

## Perguntas & respostas (profundidade)

- **Stack:** espelhamos o intranet real — ASP.NET MVC 5 + Razor + SignalR + Postgres. Tema, fontes e logos vieram do próprio intranet.
- **Segurança:** HMAC sobre o raw body (reserializar quebra a assinatura), RBAC por andar no back, relay **pull-only** (zero inbound), auditoria append-only de tudo.
- **WoL honesto:** o magic packet é L2 e não roteia — ele **nasce no PC do professor (`.100`)** da sala. Separamos o que é protocolo real do que é orquestração simulada.
- **LGPD:** o clone do intranet (só para o visual) **nunca** commitou dado de aluno; a demo roda com dados-semente.

## Em números
**14 commits**, 2 módulos completos, 16 tabelas, infra como código (Terraform), agente zero-install, **tudo testado ponta a ponta**.
