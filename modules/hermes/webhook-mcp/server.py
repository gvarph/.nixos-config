"""Hermes's own webhook subscriptions as MCP tools: a narrow wrapper over `hermes webhook`.

Only these subcommands and flags are reachable; --script, --route-profile and --mirror-to-session are not.
"""
import os
import subprocess

from mcp.server.mcpserver import MCPServer

HERMES = os.environ["HERMES_BIN"]
mcp = MCPServer("hermes-webhooks")


def hermes(*args: str) -> str:
    # Argument list, never a shell; the CLI validates names and options itself.
    r = subprocess.run([HERMES, "webhook", *args], capture_output=True, text=True, timeout=60)
    out = (r.stdout + r.stderr).strip()
    return out if r.returncode == 0 else f"exit {r.returncode}: {out}"


@mcp.tool()
def webhook_list() -> str:
    """List your dynamic webhook subscriptions (name, URL, events, delivery)."""
    return hermes("list")


@mcp.tool()
def webhook_subscribe(
    name: str,
    prompt: str = "",
    deliver: str = "log",
    chat_id: str = "",
    description: str = "",
    events: str = "",
    skills: str = "",
    secret: str = "",
    cron_job: str = "",
    deliver_only: bool = False,
) -> str:
    """Create or update a webhook route at http://127.0.0.1:8644/webhooks/<name> (loopback only).

    prompt: template with {dot.notation} refs into the JSON payload, e.g. "{title}: {message}".
    deliver: log, discord, telegram, ...; chat_id picks the target chat for that platform.
    events: comma-separated event types to accept (empty = all). skills: comma-separated skills to load.
    secret: auto-generated if empty; returned in the output. Senders authenticate with it via
      X-Gitlab-Token: <secret> (plain token), or HMAC (X-Hub-Signature-256, X-Webhook-Signature-V2).
      For changedetection.io notifications use the Apprise URL
      json://127.0.0.1:8644/webhooks/<name>?+X-Gitlab-Token=<secret>
    cron_job: fire this existing cron job (id or name) per event instead of a fresh run.
    deliver_only: send the rendered prompt as the message, no agent run; needs a real deliver target.
    """
    args = ["subscribe", name, "--deliver", deliver]
    for flag, value in (("--prompt", prompt), ("--deliver-chat-id", chat_id), ("--description", description),
                        ("--events", events), ("--skills", skills), ("--secret", secret), ("--cron-job", cron_job)):
        if value:
            args += [flag, value]
    if deliver_only:
        args.append("--deliver-only")
    return hermes(*args)


@mcp.tool()
def webhook_remove(name: str) -> str:
    """Remove a dynamic webhook subscription."""
    return hermes("remove", name)


@mcp.tool()
def webhook_test(name: str, payload: str = "") -> str:
    """POST a correctly signed test event to a route. payload: JSON string (default: a test payload)."""
    return hermes("test", name, *(["--payload", payload] if payload else []))


@mcp.tool()
def webhook_help(subcommand: str = "subscribe") -> str:
    """CLI help for list, subscribe, remove or test. Flags not exposed as tool arguments are unavailable."""
    if subcommand not in ("list", "subscribe", "remove", "test"):
        return "subcommand must be one of: list, subscribe, remove, test"
    return hermes(subcommand, "--help")


if __name__ == "__main__":
    mcp.run("streamable-http", host="127.0.0.1", port=int(os.environ.get("PORT", "8440")))
