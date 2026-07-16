# Oracle DBRE Agent

<p align="center">
  <img src="docs/images/readme-hero.svg" alt="Oracle DBRE Agent banner" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Oracle-12c%2B-F80000?logo=oracle&logoColor=white" alt="Oracle 12c+">
  <img src="https://img.shields.io/badge/Linux-Operational-0F172A?logo=linux&logoColor=white" alt="Linux operational">
  <img src="https://img.shields.io/badge/Bash-Automation-121011?logo=gnubash&logoColor=white" alt="Bash automation">
  <img src="https://img.shields.io/badge/Reports-HTML%20%2B%20SQL-0F766E?logo=html5&logoColor=white" alt="HTML and SQL reports">
  <img src="https://img.shields.io/badge/Mode-Recommendation%20Only-7C3AED" alt="Recommendation only">
  <img src="https://img.shields.io/badge/RAG-Local%20Optional-1D4ED8" alt="Local RAG optional">
</p>

<p align="center">
  Coleta operacional local para Oracle Database em Linux, com evidencias, score DBRE,
  relatorios HTML e SQL sugerido em modo recommendation-only.
</p>

O Oracle DBRE Agent transforma sinais tecnicos de banco e sistema operacional em uma avaliacao operacional pronta para uso por DBA, infraestrutura e stakeholders de negocio. O fluxo combina coleta shell + SQL, historico local, politicas, runbooks e contexto opcional de RAG local para gerar entregaveis objetivos, auditaveis e seguros para ambientes produtivos.

> Nenhuma acao corretiva e executada automaticamente. Toda recomendacao permanece em modo revisao e aprovacao.

## Por Que Este Projeto Se Destaca

- Reduz o tempo entre coleta de evidencias e tomada de decisao DBA.
- Separa comunicacao executiva e analise tecnica sem duplicar trabalho.
- Mantem historico local para score, tendencia e recorrencia de findings.
- Funciona de forma local-first, sem dependencia obrigatoria de internet ou IA externa.
- Preserva uma postura conservadora: sugestao sim, execucao automatica nao.

## Fluxo Operacional

<p align="center">
  <img src="docs/images/readme-workflow.svg" alt="Workflow do Oracle DBRE Agent" width="100%">
</p>

1. O coletor executa SQLs Oracle e verificacoes Linux para reunir evidencias do ambiente.
2. O analisador consolida metricas, findings, score, historico e contexto opcional de conhecimento local.
3. O agente produz relatorio executivo, plano tecnico de acao e SQL sugerido em arquivos separados.
4. Os artefatos recentes ficam em `output/latest/`, enquanto o historico alimenta tendencia e comparativos.

## Entregaveis Gerados

<p align="center">
  <img src="docs/images/readme-reports.svg" alt="Previa dos entregaveis do Oracle DBRE Agent" width="100%">
</p>

| Artefato | Publico | Objetivo | Caminho |
| --- | --- | --- | --- |
| Client Report | Cliente / Gestao | Visao executiva, risco, capacidade, backup e status geral | `output/latest/client_report.html` |
| DBA Action Plan | Analista DBA | Evidencias, runbooks, prioridade e plano tecnico | `output/latest/action_plan.html` |
| Suggested SQL | Analista DBA | SQL candidato para revisao e aprovacao | `output/latest/suggested_commands.sql` |
| Raw Evidence | Time tecnico | Arquivos `.out`, `metrics.json`, `findings.json` e `recommendations.json` | `output/latest/` |
| Historical Analytics | Time tecnico | Score diario, recorrencia e tendencia local | `analytics/history/` |

## Principais Capacidades

| Dominio | Cobertura | Valor pratico |
| --- | --- | --- |
| Disponibilidade | instancia, listener, open mode e archivelog | identifica interrupcoes e riscos operacionais imediatos |
| Backup e recuperacao | RMAN, Data Pump, idade do ultimo backup e status de logs | ajuda a proteger RPO e readiness de restore |
| Capacidade | tablespaces, datafiles, filesystem, crescimento e projecao | antecipa saturacao de espaco e necessidade de expansao |
| Performance | top SQL, full scans, candidatos a indice e queries recomendadas | acelera a triagem de gargalos sem alterar o banco automaticamente |
| Estatisticas e qualidade | stale stats, objetos invalidos e fragmentacao | melhora higiene operacional e estabilidade |
| Seguranca e governanca | profiles, runbooks, trilha de evidencia e SQL separado | reforca revisao controlada antes de qualquer mudanca |

## Estrutura Do Repositorio

<details>
<summary>Ver estrutura principal</summary>

```text
oracle-dbre-agent/
├── ai/
├── analytics/
│   └── history/
├── assets/
├── collectors/
│   └── linux/
├── config/
├── docs/
│   └── images/
├── knowledge/
│   ├── oracle/
│   └── policies/
├── output/
├── policies/
├── runbooks/
├── sql/
├── tools/
├── install.sh
└── README.md
```

</details>

## Quick Start

```bash
cd /home/oracle
unzip oracle-dbre-agent-deploy.zip
cd oracle-dbre-agent

bash install.sh
./tools/discover_linux_env.sh
./collectors/linux/collect_oracle_health.sh config/<HOST>_<SID>.env
./ai/analyze_findings.sh "$(pwd)" config/<HOST>_<SID>.env
```

Arquivos de apoio:

- Configuracao de exemplo: `config/example.env`
- Discovery de ambiente: `tools/discover_linux_env.sh`
- Coleta principal: `collectors/linux/collect_oracle_health.sh`
- Analise e relatorios: `ai/analyze_findings.sh`

## Configuracao Essencial

Os parametros mais importantes ficam em `config/<HOST>_<SID>.env`:

- Identidade do ambiente: `CLIENTE`, `AMBIENTE`, `HOSTNAME_ALVO`
- Oracle: `ORACLE_SID`, `ORACLE_HOME`, `SQLPLUS`, `LSNRCTL`
- Backup e export: `RMAN_PATH`, `DATAPUMP_PATH`, `DATAPUMP_LOG_PATH`
- Email: `EMAIL_ALERTA`, `EMAIL_ANALISTA`, `EMAIL_FROM`, `SMTP_*`
- Politicas: limites de tablespace, filesystem, backup e lock
- Opcional: `RAG_ENABLED=true` para enriquecer o plano tecnico com conhecimento local

## Modelo De Seguranca

- Recommendation only: o projeto nao executa DDL ou acao corretiva automaticamente.
- Dual report model: o cliente recebe visao executiva; o DBA recebe evidencias e SQL.
- Local-first: o fluxo principal funciona sem internet e sem IA externa.
- Evidencia preservada: cada execucao gera trilha de arquivos para auditoria e comparacao.
- Licenciamento Oracle: valide uso de AWR, ASH ou recursos licenciados antes de habilitar analises associadas.

## Publicacao Segura No GitHub

Antes do primeiro push publico, revise estes itens:

- Nao suba `config/*.env` com credenciais reais.
- Nao publique `output/` ou `analytics/history/` com dados de cliente sem sanitizacao.
- Remova pacotes, caches e evidencias sensiveis como `*.zip` e `__pycache__/`.
- Adicione um arquivo `LICENSE` apropriado para o modelo de distribuicao desejado.
- Garanta que logos, nomes de clientes e exemplos estejam anonimizados quando necessario.

## Roadmap

- Dashboard historico com graficos dos ultimos 60 dias.
- Exportacao PDF dos relatorios HTML.
- Comparativos mensais por ambiente.
- Modo multi-cliente e multi-instancia.
- Testes automatizados de parse e regressao visual.

## Licenca

Este repositorio ainda nao declara uma licenca. Antes de publicar, adicione um arquivo `LICENSE` para deixar o uso permitido explicitamente definido.

## Creditos

Mantido por Allied IT / SLAX.
# oracle-dbre-agent
