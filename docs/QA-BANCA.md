# Q&A da banca — Project Ampulex

Respostas curtas e afiadas para as perguntas que a banca tende a fazer. A regra:
**responder em uma frase, depois aprofundar só se pedirem.**

---

### "Como vocês autenticam o monitor?"
Reaproveitamos a sessão do **próprio intranet** (login Entra/SSO que a FIAP já usa — os cookies de auth já existem). O painel vive dentro do intranet, então herda a identidade. A autorização é **RBAC por andar**: o monitor do 2º andar só vê e age nas salas do 2º andar. No protótipo isso é um stub; em produção é o SSO institucional.

### "Vocês instalam um agente em cada PC? Quem mantém isso?"
**Não instalamos nada.** Esse é o ponto. Usamos **WinRM nativo** — o mesmo recurso que uma GPO já habilita no parque Windows. O "agente" mora no **servidor de controle**, não na ponta. Zero manutenção em N máquinas, zero superfície nova no endpoint.

### "Se nada roda no PC, como vocês leem a saúde dele?"
O servidor de controle entra por WinRM e roda `Get-CimInstance` (CPU, RAM, disco, uptime). É leitura sob demanda — entra, lê, sai. A máquina não hospeda nada nosso.

### "A rede dos labs é isolada. Como vocês alcançam as salas?"
Exatamente como a FIAP já faz: **um servidor que tem o caminho** até os labs. Só ele alcança a sala (no nosso modelo, garantido por Security Group / na FIAP, pela topologia + ACL). O monitor e a internet **nunca** falam com a sala — só o servidor de controle, e em modo **pull**.

### "Wake-on-LAN não cruza rede roteada. Como vocês ligam as máquinas?"
Verdade — o magic packet é L2 e não atravessa o L3. Por isso o WoL **nasce dentro da sala**: o **PC do professor**, que fica ligado o dia todo, é o emissor, acionado por WinRM a partir do servidor. Sem hardware novo. Na demo AWS (onde não existe WoL), simulamos a energia fielmente pela API da nuvem e deixamos isso explícito.

### "E replay? Alguém não pode reenviar um health falso?"
O corpo é assinado por **HMAC-SHA256** sobre os bytes brutos (reserializar quebra a assinatura) e validado contra uma **allowlist de IP**. Geramos `nonce` + `timestamp` em cada reporte; a **validação anti-replay** (rejeitar nonce repetido / janela de tempo) está desenhada e é o próximo incremento — está honestamente documentada em `DESAFIOS-PRODUCAO.md`.

### "O servidor de controle não vira um alvo gordo?"
Ele é o nó mais protegido: **sem inbound da internet** (só admin), roda como **conta de serviço local** (não SYSTEM, não admin de domínio), e tem permissão **mínima** — na AWS, só liga/desliga instâncias com a tag `controlavel=true`; não toca o resto. Em produção, WinRM sobre HTTPS/Kerberos. E **todo comando é auditado**.

### "Por que não comprar uma ferramenta pronta (Intune/SCCM/Tanium)?"
Três motivos: (1) **custo de licença** por endpoint para um problema que a infra existente já resolve; (2) essas ferramentas são genéricas — não cobrem a **dor específica da monitoria** (roteamento de chamado por andar, chat com o aluno, fluxo de furto); (3) a nossa é **leve e embutida no intranet** que os monitores já usam. Reaproveita, não substitui.

### "Escala para quantas salas?"
O modelo é **pull-only** com um worker por domínio de controle (por andar/prédio). Escala horizontal: mais salas = mais workers, sem gargalo central. O limite prático é WinRM concorrente, que é paralelizável. O banco e a fila aguentam ordens de magnitude além do parque da FIAP.

### "E a LGPD?"
O clone do intranet (só para o visual) **nunca** versionou dado de aluno — captura e cookies ficam fora do git. Dado pessoal só aparece no fluxo de chamado, com finalidade clara e auditoria. A telemetria das máquinas não é dado pessoal.

### "Quanto custa rodar?"
A **demo** na AWS é alguns dólares por dia (desligável). Em **produção** roda na infra que a FIAP **já tem**: um servidor de gerência Windows + o WinRM que já vem no parque. Custo incremental perto de zero.

### "Por que o servidor de controle é Windows e não Linux?"
Porque ele fala **WinRM nativo** com um parque Windows — é a estação de gerência natural de uma casa Windows/AD. WinRM a partir de Linux é frágil (sem cliente WSMan maduro). A escolha é a mais realista para a FIAP, não a mais exótica.

### "O que foi o maior aprendizado técnico?"
Um detalhe de produção que só aparece na prática: NTLM de saída rodando como **SYSTEM** falha (`0x8009030d`). A correção — rodar o worker como **conta de serviço dedicada** — é também a prática correta de segurança (least-privilege, não LocalSystem). Achamos e resolvemos no ambiente real.
