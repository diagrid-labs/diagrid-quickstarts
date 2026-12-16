"""
Human approval example: an expense workflow that waits for a person to decide.

1. An activity gets today's exchange rate from a public API and converts the
   expense amount to USD.
2. The workflow waits for an external event named "approval". It waits up to
   `timeout_seconds` (10 minutes when the input does not say).
3. The workflow returns "approved" or "rejected". No event in time means "rejected".

main.py registers the workflow with `register_workflow(expense_approval_workflow)`,
so its registered name is the function name: `expense_approval_workflow`. That is
the name `diagrid workflow start` needs. The app log prints it at startup:

    INFO:WorkflowRuntime:Registering workflow 'expense_approval_workflow' with runtime

Start a run and approve it with the Diagrid CLI (README section 8):

    diagrid workflow start expense_approval_workflow --project workflow-quickstart \
      --id durable-workflow --instance-id expense-1 --data '{"amount": 120, "currency": "EUR"}'
    diagrid workflow raise-event --project workflow-quickstart --id durable-workflow \
      --instance-id expense-1 --event-name approval --data '{"approved": true}'
"""

import json
import logging
import urllib.parse
import urllib.request
from datetime import timedelta
from types import SimpleNamespace

from dapr.ext.workflow import DaprWorkflowContext, RetryPolicy, WorkflowActivityContext

logger = logging.getLogger(__name__)

# The name of the external event the workflow waits for. Event names are not case-sensitive.
APPROVAL_EVENT = "approval"
DEFAULT_TIMEOUT_SECONDS = 600

# A public exchange-rate API that needs no API key.
RATE_API_URL = "https://api.frankfurter.dev/v1/latest"

# A network call can fail for a moment. The engine tries the activity again, up to 3 times.
RATE_RETRY_POLICY = RetryPolicy(
    first_retry_interval=timedelta(seconds=2),
    max_number_of_attempts=3,
    backoff_coefficient=2,
)


def _as_dict(value) -> dict:
    """Return workflow input or event data as a dict.

    The Diagrid CLI can deliver `--data` as a JSON string, not as a JSON object, so
    accept both. The result depends only on the input, so it is safe in workflow code.
    """
    if value is None:
        return {}
    if isinstance(value, str):
        return json.loads(value) if value.strip() else {}
    if isinstance(value, SimpleNamespace):
        return vars(value)
    return dict(value)


def fetch_exchange_rate_activity(ctx: WorkflowActivityContext, currency: str) -> float:
    """Return today's rate from `currency` to USD.

    Network calls belong in an activity, not in the workflow function: the engine
    replays workflow code, and a replay must not call the API again. The engine
    records the rate that this activity returns, and a replay uses that value.
    """
    if currency == "USD":
        return 1.0
    query = urllib.parse.urlencode({"base": currency, "symbols": "USD"})
    request = urllib.request.Request(
        f"{RATE_API_URL}?{query}", headers={"Accept": "application/json"}
    )
    with urllib.request.urlopen(request, timeout=10) as response:
        rate = json.load(response)["rates"]["USD"]
    logger.info(f"Today's {currency} to USD rate: {rate}")
    return rate


def expense_approval_workflow(ctx: DaprWorkflowContext, expense):
    """Convert an expense to USD, wait for a person to approve it, and return the decision.

    Input: {"amount": 120, "currency": "EUR", "timeout_seconds": 600}
    Only `amount` is necessary. `currency` is EUR when the input does not say.
    """
    expense = _as_dict(expense)
    if "amount" not in expense:
        raise ValueError('The input needs an "amount", for example {"amount": 120}')
    amount = float(expense["amount"])
    currency = str(expense.get("currency", "EUR")).upper()
    timeout_seconds = int(expense.get("timeout_seconds", DEFAULT_TIMEOUT_SECONDS))

    rate = yield ctx.call_activity(
        fetch_exchange_rate_activity, input=currency, retry_policy=RATE_RETRY_POLICY
    )
    amount_usd = round(amount * rate, 2)

    # The engine replays this function after each step, so log only when the context is
    # not replaying. Otherwise each line prints again on every replay.
    if not ctx.is_replaying:
        logger.info(
            f"Expense {ctx.instance_id}: {amount} {currency} (about {amount_usd} USD). "
            f"Waiting up to {timeout_seconds}s for the '{APPROVAL_EVENT}' event."
        )

    # The workflow stops here until the event arrives or the timeout ends. While it waits,
    # no code runs in the app. You can stop and start the app, and the wait continues.
    try:
        decision = yield ctx.wait_for_external_event(
            APPROVAL_EVENT, timeout=timedelta(seconds=timeout_seconds)
        )
        approved = bool(_as_dict(decision).get("approved", False))
        status = "approved" if approved else "rejected"
        reason = f"{status} by the '{APPROVAL_EVENT}' event"
    except TimeoutError:
        status = "rejected"
        reason = f"no '{APPROVAL_EVENT}' event within {timeout_seconds}s"

    if not ctx.is_replaying:
        logger.info(f"Expense {ctx.instance_id} {status}: {reason}")

    return {
        "status": status,
        "reason": reason,
        "amount": amount,
        "currency": currency,
        "amountUsd": amount_usd,
    }
