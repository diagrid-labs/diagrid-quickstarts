# Quickstart: Workflow (Python)

In this quickstart, you'll run an order processing workflow on [Diagrid Cloud](https://docs.diagrid.io/operate/hosting/diagrid-cloud). You will learn how to:

- Provision a Diagrid project with a managed workflow engine using the Diagrid CLI.
- Run a stateful, multi-step order workflow that chains inventory checking, payment processing, and notification activities.
- Start, monitor, and inspect workflow executions using both the API and the Diagrid Console.
- Recover a workflow after the process is killed mid-run, resuming the same instance under an ID you choose.
- Make a workflow wait for a person's approval, with a timeout, and send the approval from the Diagrid CLI.

```mermaid
---
title: Order Workflow App connected to Diagrid
---
flowchart LR
  APP(Order Workflow App)
  subgraph Diagrid
    APPID(ID: durable-workflow)
    WF(Workflow Engine)
    STATE[(State Store)]
  end

  APP<-->APPID
  APPID<-->WF
  WF<-->STATE
```

## 1. Prerequisites

Before you proceed, ensure you have the following prerequisites installed.

- [Diagrid account](https://console.diagrid.io/)
- [Diagrid CLI](https://docs.diagrid.io/getting-started/install-cli)
- [Git](https://git-scm.com/downloads)
- [Python 3.12+](https://www.python.org/downloads/) & [uv](https://docs.astral.sh/uv/#installation)

## 2. Log in to Diagrid

Authenticate to Diagrid using the following command:

```bash
diagrid login
```

This command opens a new browser window where you'll be shown a confirmation code that should match the code in your terminal. Confirm the code, and if you're not logged into Diagrid, you'll be redirected to login.

Confirm your user details are correct using the following command:

```bash
diagrid whoami
```

The expected output contains the name of the organization, your user name, and the Diagrid API endpoint.

## 3. Clone Quickstart Code

Clone the quickstart code from GitHub:

```bash
git clone https://github.com/diagrid-labs/diagrid-quickstarts.git diagrid-quickstarts
```

Navigate to the quickstart directory:

**macOS/Linux:**

```bash
cd diagrid-quickstarts/workflow/python
```

**Windows:**

```powershell
cd diagrid-quickstarts\workflow\python
```

## 4. Install Dependencies

Install the dependencies for the workflow application.

```bash
uv sync --all-packages
```

## 5. Run the application with Diagrid Cloud

The `diagrid dev run` command creates your Diagrid project, provisions resources (apps, workflow engine, managed state store), configures environment variables, and launches your application connected to Diagrid Cloud.

```bash
uv run diagrid dev run -f workflow-quickstart.yaml --project workflow-quickstart --approve
```

> **Tip:** Wait a few seconds until you see application logs in the terminal to ensure the application is up and running and connected to Diagrid.

When the app is ready, the log contains lines like these:

```text
== APP - durable-workflow == INFO:WorkflowRuntime:Registering workflow 'order_processing_workflow' with runtime
== APP - durable-workflow == INFO:WorkflowRuntime:Registering workflow 'crash_recovery_workflow' with runtime
== APP - durable-workflow == INFO:WorkflowRuntime:Registering workflow 'expense_approval_workflow' with runtime
...
== APP - durable-workflow == INFO:durabletask-worker:Successfully connected to dns:<your-project-grpc-host>:443. Waiting for work items...
...
== APP - durable-workflow == INFO:     Uvicorn running on http://0.0.0.0:5001 (Press CTRL+C to quit)
```

Each `Registering workflow '<name>'` line gives the name that the workflow is registered under. `main.py` registers each workflow with `register_workflow(fn)`, so the name is the function name. Commands such as `diagrid workflow start` need this name (see step 8).

## 6. Start and inspect a workflow instance

The **Order Processing** workflow chains notification, inventory, and payment activities, see the diagram for more details.

```mermaid
---
title: Order processing workflow
---
flowchart TD
  START((Start)):::startNode
  ACT1(Notify: Order Received)
  ACT2(Reserve Inventory)
  CHOICE1{Inventory
  Sufficient?}:::decision
  ACT3(Notify:
  Insufficient Inventory)
  ACT4(Process Payment)
  ACT5(Update Inventory)
  CHOICE2{Inventory
  Update OK?}:::decision
  ACT6(Notify: Refund Order)
  ACT7(Notify: Order Completed)
  END((End)):::endNode

  START-->ACT1
  ACT1-->ACT2
  ACT2-->CHOICE1
  CHOICE1--"No"-->ACT3
  ACT3-->END
  CHOICE1--"Yes"-->ACT4
  ACT4-->ACT5
  ACT5-->CHOICE2
  CHOICE2--"Error"-->ACT6
  ACT6-->END
  CHOICE2--"Success"-->ACT7
  ACT7-->END

  classDef startNode stroke:#22613f,stroke-width:3px
  classDef endNode stroke:#8b1a1a,stroke-width:3px
  classDef decision stroke:#ed8936
```

### 6.1 Start workflow

Open a new terminal and start a new workflow by making a POST request to the `start` endpoint:

**macOS/Linux (curl):**

```bash
curl -i -X POST http://localhost:5001/workflow/start -H "Content-Type: application/json" -d '{"name":"Car", "quantity":2}'
```

**Windows (PowerShell):**

```powershell
Invoke-RestMethod -Method Post -Uri "http://localhost:5001/workflow/start" -ContentType "application/json" -Body '{"name":"Car", "quantity":2}'
```

**Any OS (VS Code REST Client):** open [`test.rest`](./test.rest) and click *Send Request* above the request. Requires the [REST Client](https://marketplace.visualstudio.com/items?itemName=humao.rest-client) extension.

The response contains the workflow instance ID:

```json
{"instanceId":"<YOUR_INSTANCE_ID>"}
```

Copy the value from the response and save it as an environment variable for subsequent calls:

**macOS/Linux:**

```bash
export INSTANCE_ID=<YOUR_INSTANCE_ID>
```

**Windows:**

```powershell
$env:INSTANCE_ID = "<YOUR_INSTANCE_ID>"
```

In the app log, `Order received` prints one time for each order. The workflow engine replays the workflow function from the start after each activity completes. The workflow function therefore logs only when `ctx.is_replaying` is false, so that a replay does not print its lines again.

### 6.2 Get workflow status

Get the workflow status by making a GET request to the `status` endpoint and providing the instance ID.

**macOS/Linux (curl):**

```bash
curl -i -X GET http://localhost:5001/workflow/status/$INSTANCE_ID
```

**Windows (PowerShell):**

```powershell
Invoke-RestMethod -Method Get -Uri "http://localhost:5001/workflow/status/$env:INSTANCE_ID" | ConvertTo-Json -Depth 3
```

**Any OS (VS Code REST Client):** open [`test.rest`](./test.rest) and click *Send Request* above the request — it reuses the instance ID from the start request automatically. Requires the [REST Client](https://marketplace.visualstudio.com/items?itemName=humao.rest-client) extension.

The response is a JSON structure that is similar to this:

```json
{
    "exists":true,
    "isWorkflowRunning":false,
    "isWorkflowCompleted":true,
    "createdAt":"<DATE_TIME>",
    "lastUpdatedAt":"<DATE_TIME>",
    "runtimeStatus":2,
    "failureDetails":null
}
```

`runtimeStatus` is the number of the workflow status in the SDK's `WorkflowStatus` enum. `2` is `COMPLETED`. The other values are `0` UNKNOWN, `1` RUNNING, `3` FAILED, `4` TERMINATED, `5` PENDING, `6` SUSPENDED and `7` STALLED. The app log shows the name too: `Workflow Runtime Status is: WorkflowStatus.COMPLETED`.

### 6.3 View in the Diagrid Console

Open the [Workflow viewer](https://console.diagrid.io/workflows/executions) in the Diagrid Console and select the workflow instance you just started to see a visual execution trace. The viewer displays each activity in sequence, its completion status, and the total workflow duration — useful for debugging long-running or failed executions.

## 7. Recover from a crash

Durable execution earns its name when a process dies mid-run. This quickstart ships a second workflow for exactly that: `crash_recovery_workflow` runs a fast activity, then a slow one that takes about 10 seconds. The app kills itself partway through that slow activity, at a point you choose. You restart the app and watch the run finish without redoing the work it had already recorded.

Two things make the demo legible. You choose the instance ID, so you can find the same run again. And the confirmation code is derived from the booking reference, so the answer after the restart is visibly the same answer.

```mermaid
---
title: Crash recovery workflow
---
flowchart TD
  START((Start)):::startNode
  ACT1(Notify: Reservation Received)
  ACT2(Commit Reservation
  ~10s)
  ACT3(Notify: Reservation Completed)
  END((End)):::endNode

  START-->ACT1
  ACT1-->ACT2
  ACT2-->ACT3
  ACT3-->END

  classDef startNode stroke:#22613f,stroke-width:3px
  classDef endNode stroke:#8b1a1a,stroke-width:3px
```

Leave the application from step 5 running.

### 7.1 Start a run under an ID you own

Open a new terminal. This request contains `kill_after_seconds`, so the app kills itself 8 seconds into the slow activity. The request waits until the crash. Then it ends with no response (curl prints `Empty reply from server`), because the process stopped before it could answer. A real crash looks the same.

> **Pick an ID you have not used before.** Re-issuing an ID attaches to the run it already names instead of starting a new one, so an ID left over from a finished run answers instantly with a correct-looking confirmation and you never see a crash at all. Every language quickstart here shares the same project (`workflow-quickstart`) and the same documented ID (`trip-42`), so if you have already walked through another language, substitute a distinct ID such as `trip-42-python` wherever the rest of this section writes `trip-42`.

**macOS/Linux (curl):**

```bash
curl -i -X POST http://localhost:5001/crash/run -H "Content-Type: application/json" -d '{"id":"trip-42", "reference":"ABC123", "kill_after_seconds": 8}'
```

**Windows (PowerShell):**

```powershell
Invoke-RestMethod -Method Post -Uri "http://localhost:5001/crash/run" -ContentType "application/json" -Body '{"id":"trip-42", "reference":"ABC123", "kill_after_seconds": 8}'
```

**Any OS (VS Code REST Client):** open [`test.rest`](./test.rest) and click *Send Request* above the *Crash Recovery: run under an ID you own, crash after 8s* request. Requires the [REST Client](https://marketplace.visualstudio.com/items?itemName=humao.rest-client) extension.

In the terminal running `diagrid dev run`, the fast activity completes and the slow one announces its window. Then the app kills itself:

```text
== APP - durable-workflow == INFO:workflow:Reservation trip-42 received for ABC123
== APP - durable-workflow == INFO:workflow:Committing reservation ABC123 over ~10s, but this process kills itself 8s into the run, as asked by kill_after_seconds. It resumes on restart.
== APP - durable-workflow == WARNING:workflow:>>> crash: killing this process 8s into the run, as asked by kill_after_seconds
```

`diagrid dev run` reports that the app exited with exit code 1, and ends the session. The workflow instance `trip-42` is unaffected. It lives in Diagrid, not in the process that stopped.

The 8 seconds start when the slow activity starts, not when the request arrives. Keep the value below `CRASH_DELAY_SECONDS` (10 by default), so that the crash happens while the slow activity runs.

#### Crash the app yourself instead

Send the request without `kill_after_seconds`. Then the app does not kill itself. The request waits for the length of the slow activity, and the app log tells you to kill the app:

```bash
curl -i -X POST http://localhost:5001/crash/run -H "Content-Type: application/json" -d '{"id":"trip-42", "reference":"ABC123"}'
```

```text
== APP - durable-workflow == INFO:workflow:Committing reservation ABC123 over ~10s. KILL THE APP NOW to test crash recovery (POST /crash/kill, or kill -9). It resumes on restart.
```

While that request waits, kill the app from a third terminal:

**macOS/Linux (curl):**

```bash
curl -i -X POST http://localhost:5001/crash/kill
```

**Windows (PowerShell):**

```powershell
Invoke-RestMethod -Method Post -Uri "http://localhost:5001/crash/kill"
```

**Any OS (VS Code REST Client):** open [`test.rest`](./test.rest) and click *Send Request* above the *Crash Recovery: kill the app* request.

> **`POST /crash/kill` is demo scaffolding. Do not copy it into a real service.**
> It is an unauthenticated endpoint that lets any caller that can reach the port
> terminate the process, and it exists here only to make a crash reproducible on
> demand. Nothing else in this quickstart depends on it.

The endpoint calls `os._exit(1)`, which skips the interpreter's shutdown paths, so the process is gone before it can answer. This request and the waiting request both end with no response. That is expected: a process that answers politely has not crashed. The rest of the walkthrough is the same for both ways to crash the app.

### 7.2 Restart the app

Start the application again with the same command as step 5:

```bash
uv run diagrid dev run -f workflow-quickstart.yaml --project workflow-quickstart --approve
```

**That is the whole recovery. You do not have to send anything.** The run does not wait for you. Diagrid keeps the interrupted activity pending while the app is down. When the worker of the restarted app connects, Diagrid gives it the pending work. The log below usually starts to scroll before you can type.

**Read the app log carefully, because this is the whole proof:**

```text
== APP - durable-workflow == INFO:workflow:Committing reservation ABC123 over ~10s. KILL THE APP NOW to test crash recovery (POST /crash/kill, or kill -9). It resumes on restart.
== APP - durable-workflow == INFO:workflow:Committed reservation ABC123. Confirmation code: BK-E0BEBD22
== APP - durable-workflow == INFO:workflow:Reservation trip-42 has completed! Reservation ABC123 confirmed. Confirmation code: BK-E0BEBD22
```

The first line tells you to kill the app. Ignore it. The restarted process has no armed self-kill, so it prints that prompt, and the run completes by itself.

`Reservation trip-42 received for ABC123` does **not** appear again. That activity had already completed and Diagrid had recorded its result, so the replay took the recorded value instead of re-running it. Only the activity that was interrupted runs a second time.

### 7.3 Collect the answer

The run recovered on its own, but the crash closed the connection that waited for its result. The request from step 7.1 stopped with the process, so its answer had nowhere to go. Send the request from step 7.1 again, without `kill_after_seconds`. It opens a new connection to the run that already finished:

**macOS/Linux (curl):**

```bash
curl -i -X POST http://localhost:5001/crash/run -H "Content-Type: application/json" -d '{"id":"trip-42", "reference":"ABC123"}'
```

**Windows (PowerShell):**

```powershell
Invoke-RestMethod -Method Post -Uri "http://localhost:5001/crash/run" -ContentType "application/json" -Body '{"id":"trip-42", "reference":"ABC123"}'
```

**Any OS (VS Code REST Client):** open [`test.rest`](./test.rest) and click *Send Request* above the *Crash Recovery: collect the answer* request.

Because the instance already exists, this call **attaches** to it instead of booking a second time, and the app logs `Attaching to existing crash-recovery workflow trip-42` to say so. It resumes nothing, because nothing was waiting: it reads back the confirmation code the recovered run recorded in step 7.2.

```text
{"id":"trip-42","result":"Reservation ABC123 confirmed. Confirmation code: BK-E0BEBD22","message":null}
```

Send it while the slow activity is still re-running and it simply blocks until the run finishes. If the wait budget elapses first, the response is a `202` carrying the instance ID. That is not a failure either: send the same request again to attach again.

### 7.4 View in the Diagrid Console

Open the [Workflow viewer](https://console.diagrid.io/workflows/executions) and select the instance named `trip-42`. The trace shows one execution, not two. `commit_reservation_activity` shows one time: it is scheduled once and completed once. Its duration includes the attempt that the crash stopped, the time the app was down, and the attempt after the restart. The workflow history records the result of each activity, not each attempt to run it.

The same history is available from the terminal:

```bash
diagrid workflow get trip-42 --project workflow-quickstart --id durable-workflow
```

> **The instance ID is a handle you own.** A durable activity is *at-least-once*, so make side-effecting work idempotent by keying off a business value, as `commit_reservation_activity` keys its confirmation code off the booking reference. To run the demo again, pick a new ID: this one now names a finished run, and re-issuing it would only attach to that.

The `CRASH_DELAY_SECONDS` environment variable sets the length of the slow activity. The default is 10. Set it lower for a shorter window, or higher for a longer run. Keep it below the wait budget of `/crash/run`. If the delay is longer than the budget, a request without `kill_after_seconds` returns a `202` before the slow activity ends. The `CRASH_WAIT_SECONDS` environment variable sets the budget. The default is 120. Increase it too if you want a delay longer than 120 seconds.

## 8. Wait for a human approval

Many processes stop until a person decides. [`approval.py`](./approval.py) holds a third workflow, `expense_approval_workflow`, that shows this human-in-the-loop pattern:

1. An activity gets today's exchange rate from a public API ([Frankfurter](https://frankfurter.dev/), no API key) and converts the expense to USD. The network call is in an activity, not in the workflow function, because the engine replays workflow code.
2. The workflow waits for an external event named `approval`. It waits up to 10 minutes, or up to `timeout_seconds` if the input sets it.
3. The workflow returns `approved` or `rejected`. If no event arrives in time, the result is `rejected`.

```mermaid
---
title: Expense approval workflow
---
flowchart TD
  START((Start)):::startNode
  ACT1(Get exchange rate)
  WAIT{{Wait for event: approval}}:::decision
  OK(Return: approved)
  NO(Return: rejected)
  END((End)):::endNode

  START-->ACT1
  ACT1-->WAIT
  WAIT--"approved: true"-->OK
  WAIT--"approved: false"-->NO
  WAIT--"timeout"-->NO
  OK-->END
  NO-->END

  classDef startNode stroke:#22613f,stroke-width:3px
  classDef endNode stroke:#8b1a1a,stroke-width:3px
  classDef decision stroke:#ed8936
```

The app from step 5 registers this workflow already. If the app is not running, start it with the step 5 command.

### 8.1 Find the workflow name

`diagrid workflow start` needs the name that the app registered the workflow under. `main.py` registers the workflow with `register_workflow(expense_approval_workflow)`, so the name is the function name, `expense_approval_workflow`. The app log prints the name when the app starts:

```text
== APP - durable-workflow == INFO:WorkflowRuntime:Registering workflow 'expense_approval_workflow' with runtime
```

If you use a name that is not registered, `diagrid workflow start` can still report `Status: success`, but the run fails at once. `diagrid workflow get <instance-id> --project workflow-quickstart --id durable-workflow` then shows the cause: `A '<name>' orchestrator was not registered.`

### 8.2 Start an expense

Open a new terminal and start a run with the instance ID `expense-1`:

```bash
diagrid workflow start expense_approval_workflow --project workflow-quickstart --id durable-workflow --instance-id expense-1 --data '{"amount": 120, "currency": "EUR"}'
```

`--id` is the app ID from step 5, and `--data` is the workflow input. Only `amount` is necessary. `currency` is EUR if you do not set it.

The app log shows the rate, the converted amount, and the wait:

```text
== APP - durable-workflow == INFO:approval:Today's EUR to USD rate: 1.0704
== APP - durable-workflow == INFO:approval:Expense expense-1: 120.0 EUR (about 128.45 USD). Waiting up to 600s for the 'approval' event.
```

The rate changes every day, so your numbers are different. In the [Workflow viewer](https://console.diagrid.io/workflows/executions), the instance `expense-1` is running and waits for an event. While it waits, no code runs in the app. You can stop the app and start it again, and the wait continues.

### 8.3 Approve the expense

Send the `approval` event to the instance:

```bash
diagrid workflow raise-event --project workflow-quickstart --id durable-workflow --instance-id expense-1 --event-name approval --data '{"approved": true}'
```

The app log shows the decision, and the run completes:

```text
== APP - durable-workflow == INFO:approval:Expense expense-1 approved: approved by the 'approval' event
```

Read the result:

```bash
diagrid workflow get expense-1 --project workflow-quickstart --id durable-workflow
```

The `output` field contains `"status": "approved"`.

To see the two other results, start a new run with a new instance ID each time:

- Rejection: send the event with `--data '{"approved": false}'`.
- Timeout: start the run with `--data '{"amount": 75, "timeout_seconds": 15}'` and do not send an event. After 15 seconds the result is `rejected`, with the reason `no 'approval' event within 15s`.

## 9. Clean Up

Press CTRL+C in the terminal that runs `diagrid dev run` to stop the application and disconnect from Diagrid Cloud.

To delete the entire project and all provisioned resources:

```bash
diagrid project delete workflow-quickstart
```

## Summary

In this quickstart you:

- Logged in to Diagrid and provisioned a managed workflow project with a single CLI command (`diagrid dev run`).
- Ran an order processing workflow that's using task chaining.
- Inspected workflow execution state using the `status` endpoint and the Diagrid Console.
- Recovered a workflow after killing the app mid-run, resuming the same instance under an ID you chose.
- Made a workflow wait for a person's approval, and sent the approval event with the Diagrid CLI.

Diagrid handled workflow state durability, activity orchestration, and retries automatically — no infrastructure to manage.

## Next steps

- Explore the [Workflow SDK guides](https://docs.diagrid.io/develop/workflows) for building workflows from scratch, understanding workflow patterns, and resiliency.
- Try the [Workflow Composer](https://docs.diagrid.io/develop/workflows/workflow-composer) to scaffold workflow projects based on diagrams, or try the [Claude skills for Dapr](https://github.com/diagrid-labs/dapr-skills) to build entire Dapr workflow applications.
- Read the full [Workflow quickstart docs](https://docs.diagrid.io/getting-started/quickstarts/workflow).
- Browse all [Diagrid quickstarts](../../README.md) in this repository.
