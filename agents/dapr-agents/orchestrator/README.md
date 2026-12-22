# Dapr Agents Orchestrator Quickstart - Event Coordinator

This quickstart demonstrates how to build an **orchestrator agent** using [Dapr Agents](https://github.com/dapr/dapr-agents) that coordinates a team of specialist agents built with different AI frameworks. The Event Coordinator discovers available agents via the shared registry and delegates tasks to plan a complete event.

## What This Quickstart Demonstrates

- **Multi-Agent Orchestration**: A coordinator that discovers and delegates to specialist agents
- **Framework-Agnostic**: Orchestrates agents built with CrewAI, OpenAI Agents, ADK, Strands, LangGraph, Pydantic AI, Claude Agents, and Dapr Agents
- **Agent Registry**: Dynamic agent discovery via a shared Dapr state store
- **Pub/Sub Communication**: Task delegation via Dapr pub/sub messaging
- **Durable Workflows**: Full execution plan persisted across steps

## Prerequisites

1. [Diagrid CLI](https://docs.diagrid.io/references/diagrid/diagrid-cli-intro/) installed
2. [Python 3.12–3.13](https://www.python.org/downloads/)
3. [uv](https://docs.astral.sh/uv/getting-started/installation/) installed
4. An [OpenAI API key](https://platform.openai.com/api-keys)
5. An [Anthropic API key](https://console.anthropic.com/settings/keys) — only for the Claude photography agent
6. All 8 specialist agents running (see [Running the Full Team](#running-the-full-team) below)

## Setup

Install [uv](https://docs.astral.sh/uv/getting-started/installation/) if you don't have it already, then install the dependencies:

```bash
cd agents/dapr-agents/orchestrator

# uv creates and manages the virtual environment for you
uv sync
```

### Configure the LLM Provider

Update `resources/llm-provider.yaml` with your OpenAI API key:

```yaml
metadata:
  - name: key
    value: "YOUR_OPENAI_API_KEY"
```

Export your `OPENAI_API_KEY` for adk and the catering/other agents, and `ANTHROPIC_API_KEY` for the Claude photography agent:

**macOS/Linux (bash/zsh):**

```bash
export OPENAI_API_KEY=""
export ANTHROPIC_API_KEY=""
```

**Windows (PowerShell):**

```powershell
$env:OPENAI_API_KEY = ""
$env:ANTHROPIC_API_KEY = ""
```

> **Note on the LangGraph agent.** The `schedule-planner` defaults to an offline canned model, which
> would answer every delegated scheduling task identically. This scenario needs a real provider, so it
> sets `DIAGRID_QUICKSTART_MODEL=openai`. The combined dev file already does that for you: there is
> nothing extra to export beyond the keys above. See
> [Using a real LLM provider](../../langgraph/README.md#using-a-real-llm-provider).

## Running the Full Team

The orchestrator requires the specialist agents to be running and registered. Log in, then create a project and one agent for each app in `dev-multi-agent-orchestration.yaml`. `diagrid dev run` doesn't start without them:

```bash
diagrid login
diagrid project create multi-agent-orchestration --deploy-managed-kv --deploy-managed-pubsub --wait
diagrid agent create entertainment-planner --project multi-agent-orchestration --wait
diagrid agent create venue-scout --project multi-agent-orchestration --wait
diagrid agent create invitations-manager --project multi-agent-orchestration --wait
diagrid agent create event-coordinator --project multi-agent-orchestration --wait
diagrid agent create schedule-planner --project multi-agent-orchestration --wait
diagrid agent create catering-coordinator --project multi-agent-orchestration --wait
diagrid agent create decoration-planner --project multi-agent-orchestration --wait
diagrid agent create budget-planner --project multi-agent-orchestration --wait
diagrid agent create photography-planner --project multi-agent-orchestration --wait
```

Use the combined dev file to start all 9 services at once:

```bash
uv run diagrid dev run -f dev-multi-agent-orchestration.yaml --project multi-agent-orchestration --approve
```

This starts all agents on ports 8001-8009:

| Port | App ID | Agent | Framework |
|------|--------|-------|-----------|
| 8001 | entertainment-planner | Entertainment Planner | ADK |
| 8002 | venue-scout | Venue Scout | CrewAI |
| 8003 | invitations-manager | Invitations Manager | Dapr Agents |
| 8004 | event-coordinator | Event Coordinator | Dapr Agents |
| 8005 | schedule-planner | Schedule Planner | LangGraph |
| 8006 | catering-coordinator | Catering Coordinator | OpenAI Agents |
| 8007 | decoration-planner | Decoration Planner | Pydantic AI |
| 8008 | budget-planner | Budget Analyst | Strands |
| 8009 | photography-planner | Photography Planner | Claude Agents |

## Trigger an Orchestration

Once all agents are running, send a task to the orchestrator:

Choose one of the following to trigger the endpoint:

**macOS/Linux (curl):**

```bash
curl -i -X POST http://localhost:8004/agent/run \
  -H "Content-Type: application/json" \
  -d '{"task": "Plan a company offsite in Austin for 50 people"}'
```

**Windows (PowerShell):**

```powershell
Invoke-RestMethod -Method Post -Uri 'http://localhost:8004/agent/run' -ContentType 'application/json' -Body '{"task": "Plan a company offsite in Austin for 50 people"}'
```

**VS Code REST Client (any OS):** Open [`test.http`](./test.http) and click *Send Request* above the request. Requires the [REST Client](https://marketplace.visualstudio.com/items?itemName=humao.rest-client) extension.

The orchestrator will:
1. Discover all registered agents in the shared registry
2. Create an execution plan with tasks for each specialist
3. Delegate entertainment to the Entertainment Planner (ADK)
4. Delegate venue search to the Venue Scout (CrewAI)
5. Delegate invitations to the Invitations Manager (Dapr Agents)
6. Delegate scheduling to the Schedule Planner (LangGraph)
7. Delegate catering to the Catering Coordinator (OpenAI Agents)
8. Delegate decorations to the Decoration Planner (Pydantic AI)
9. Delegate budgeting to the Budget Analyst (Strands)
10. Delegate photography to the Photography Planner (Claude Agents)
11. Synthesize all results into a comprehensive event plan

## The Event Planning Team

| Agent | Framework | Role |
|-------|-----------|------|
| Entertainment Planner | ADK | Find entertainment |
| Venue Scout | CrewAI | Find event venues |
| Invitations Manager | Dapr Agents | Send guest invitations |
| **Event Coordinator** | Dapr Agents | Orchestrate all agents |
| Schedule Planner | LangGraph | Check venue availability |
| Catering Coordinator | OpenAI Agents | Find catering options |
| Decoration Planner | Pydantic AI | Find decoration packages |
| Budget Analyst | Strands | Calculate event budgets |
| Photography Planner | Claude Agents | Find photography & videography |
