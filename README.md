# Agent Relay for Windows

Show a real handoff between ChatGPT/Dot and Claude Code on a local monitor. It displays the outgoing brief, Claude Code’s session-start event when available, and the actual reply. The moving indicator represents a message in transit, not a view into model reasoning.

## Requirements

- Windows and PowerShell 7.
- Claude Code installed and signed in through Anthropic’s normal sign-in flow.
- A brief, saved as a UTF-8 text file. For Dot, use a connected Windows session or save the approved brief manually. This project does not log in to, scrape, or automatically wake ChatGPT/Dot.

## Run

From the repository in PowerShell:

```powershell
.\relay.ps1 -PromptFile .\examples\review.txt -OpenPanel
```

The command makes one Claude Code request using your current CLI authentication; it may use your plan allowance or billed API usage, depending on configuration. Only send text you have permission to share with Anthropic. The sample contains no personal information. The script does not invoke Claude tools, connect MCP servers, publish code, or retry an unsuccessful model request.

## What you see

1. Dot prepares a concrete brief. The script opens the panel and launches Claude Code with that brief.
2. A session start is shown only when it appears in Claude Code’s event stream. This does not establish that the model read the message.
3. The final response is taken from the CLI’s structured result and written to the local journal. Dot, or you, can read it and record the next decision in your own workflow.

Open `runtime/RELEVO-EN-VIVO.html` again if you close the tab. It refreshes while a request is pending. The JSON journal also lives in `runtime/` and is ignored by Git by default. The panel is a local file, not an internet server. A different device needs a remote desktop connection you control or a separate, access-controlled deployment.

## Limits and safety

- One process at a time on the current Windows desktop session. Start a new run to send a new brief. A run uses the output directory you selected and replaces the last panel/journal in that directory; use a unique directory if you want to keep separate exchanges.
- No background agent when idle, no unconditional retries, and no claim that either subscription can wake the other’s chat.
- The brief is data sent to Claude. Treat Claude’s response as a proposal; the script never executes instructions from the response.
- Public repo: never commit runtime journals, personal prompts, credentials, or customer data. If you pass a custom output directory, keep it outside the checkout or ignore it explicitly.
- The software is an original small adapter inspired by [Claude Code’s CLI](https://code.claude.com/docs/en/cli-reference), [Temporal’s activity model](https://docs.temporal.io/activities), and [Windows task concurrency](https://learn.microsoft.com/en-us/windows/win32/taskschd/taskschedulerschema-multipleinstancespolicy-settingstype-element). It does not vendor these products.

MIT license.

