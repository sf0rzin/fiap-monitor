# Arquitetura — Project Ampulex

Documento técnico de referência. Para o panorama e os diagramas de fluxo, ver o [README](../README.md).

## 1. Princípio central: isolamento + pull-only

As salas de aula são uma **rede isolada** (`10.3.SALA.MAQUINA`). Nem o monitor nem a internet têm rota até elas. Só o **servidor de controle** alcança a sala, e a comunicação é sempre iniciada por ele (**pull**): o back nunca abre conexão para a sala, e o servidor de controle nunca expõe porta de entrada.

Toda ação destrutiva (ligar/desligar) percorre: `monitor → intranet (autoriza + enfileira) → servidor de controle (puxa + executa) → sala`. Cada etapa é auditada.

## 2. Domínio

```mermaid
erDiagram
    ANDAR ||--o{ SALA : tem
    SALA ||--o{ MAQUINA : contem
    MAQUINA ||--|| HEALTH_SNAPSHOT_ATUAL : estado
    MAQUINA ||--o{ INVENTARIO_COMPONENTE : baseline
    MAQUINA ||--o{ COMANDO_MAQUINA : alvo
    SALA ||--o{ CHAMADO : origem
    CHAMADO ||--|| CONVERSA : chat
    SERVIDOR_RELAY ||--o{ RELAY_SALA : atende
    SALA ||--o{ RELAY_SALA : por
```

- **andar / sala / maquina** — estrutura física. `maquina` carrega `ip`, `mac`, `papel` (professor/aluno), `numero_na_sala`, `patrimonio`.
- **health_snapshot_atual** — último estado de cada máquina (online, cpu/mem/disco/temp, uptime, usuário, alerta). Histórico em `health_snapshot`.
- **inventario_componente** — baseline esperado de peças por máquina; o diff contra o reporte detecta furto.
- **comando_maquina** — fila de comandos (`wol`/`shutdown`/`reboot`) com `status`, `servidor_relay_id` (escopo) e `deadline_at`.
- **servidor_relay / relay_sala** — quais servidores atendem quais salas (escopo da fila).
- **chamado / conversa / categoria_problema** — módulo de atendimento (M1).
- **auditoria** — log append-only de todas as decisões e execuções.
- **allowlist_rede** — CIDRs autorizados a reportar saúde.

## 3. API (endpoints relevantes)

| Método | Rota | Auth | Função |
|---|---|---|---|
| `POST` | `/Health/Report` | HMAC-SHA256 + allowlist de IP | Ingestão de saúde + diff de furto |
| `GET` | `/Relay/Fila` | `X-Relay-Secret` + `X-Relay-Id` | Servidor puxa comandos pendentes (marca enviado) |
| `POST` | `/Relay/Ack` | `X-Relay-Secret` | Confirma execução; reflete energia + audita |
| `GET` | `/Salas`, `/Salas/Detalhe/{n}` | sessão + RBAC por andar | Painel das salas do andar |
| `POST` | `/Salas/{Ligar,Desligar}/{n}` | sessão + RBAC | Comando para a sala inteira |
| `POST` | `/Salas/{Ligar,Desligar}Maquina/{n}?pc=` | sessão + RBAC | Comando por máquina |
| `*` | `/Atendimento`, `/Chamado/*`, `ChatHub` | sessão | Fila, chamado, chat SignalR (M1) |

## 4. Plano de controle (agentless)

O **servidor de controle** (`Monitoria.ControlWorker`, .NET 8, em um nó Windows) é o único que alcança a sala. Dois laços:

- **Saúde (30s)** — para cada PC: `Invoke-Command`/`Get-CimInstance` via WinRM nativo coleta CPU/RAM/disco/uptime/inventário; o worker assina (HMAC) e faz `POST /Health/Report`. O "agente" deixou de viver no endpoint e passou a viver no servidor.
- **Comandos (5s)** — `GET /Relay/Fila` (escopado por relay); `shutdown` via WinRM; `wol` via Wake-on-LAN emitido pelo PC do professor (na demo AWS, via API de energia da nuvem, já que EC2 não honra magic packet); `POST /Relay/Ack`.

Por que WinRM a partir de **Windows**: é o cliente nativo e robusto para um parque Windows/AD; WinRM a partir de Linux é frágil. O worker roda como **conta de serviço local** — nunca como `SYSTEM`, pois NTLM de saída como LocalSystem falha (`0x8009030d`); uma conta de serviço dedicada é também a prática correta de least-privilege.

**SDK compartilhado** — `Monitoria.SalaControl` (.NET Standard 2.0, zero dependências) define os DTOs e o HMAC, e é referenciada tanto pelo intranet (net48) quanto pelo worker (net8). A serialização (System.Text.Json) fica no worker, mantendo a lib pura para não pesar no carregamento de assemblies do MVC.

## 5. Segurança

- **HMAC-SHA256** sobre o corpo bruto do health (reserializar quebra a assinatura) + allowlist de IP de origem.
- **RBAC por andar** — o monitor só age nas salas do seu andar; coordenador vê todos.
- **Isolamento de rede** — Security Groups garantem que só o servidor de controle alcança a sala.
- **Least-privilege** — na demo AWS, a role do controle só pode `Start/StopInstances` em instâncias com a tag `controlavel=true`.
- **Auditoria** append-only de toda decisão e execução.
- *Próximo incremento:* validação anti-replay (nonce + janela de tempo) — hoje o `nonce`/`ts` são gerados mas ainda não validados.

## 6. Infraestrutura (Terraform, `sa-east-1`)

```mermaid
flowchart TB
    Internet -->|HTTPS| CF[CloudFront]
    CF --> Web["EC2 Windows — IIS<br/>Intranet + Painel"]
    Web <-->|5432| DBx["EC2 Linux — PostgreSQL"]
    Ctl["EC2 Windows — Servidor de controle<br/>worker .NET 8"] -. pull .-> Web
    subgraph VPC["VPC 10.0.0.0/16 + 10.3.0.0/16 (salas)"]
        Web
        DBx
        Ctl
        subgraph SalaNet["Subnet isolada 10.3.22.x (sem internet)"]
            P["PC professor .100"]
            A["PCs aluno .101 / .102"]
        end
    end
    Ctl ==>|WinRM| SalaNet
```

- **VPC** com bloco secundário `10.3.0.0/16` espelhando o endereçamento real das salas; subnets de sala **sem rota para internet**.
- **Security Groups:** `web` (80/443/RDP público), `control` (sem inbound público; alcança a sala), `sala` (só aceita do `control`).
- **EC2:** web (Windows/IIS), db (Linux/Postgres), control (Windows), PCs de sala (Windows).
- **Deploy via SSM** (a AMI Windows não traz AWS CLI → binários descem por URL pré-assinada do S3). Scripts em `infra/deploy/`.
- **CloudFront** na borda: HTTPS + domínio que passa o filtro de rede do campus.
