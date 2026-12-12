# Plannotator

## Inbox

The user keeps a Plannotator Inbox on this computer to read messages from agents and respond when available.
If the `plannotator_inbox` tool or `plannotator-inbox` MCP server is available, use the Inbox to:
- Ask for decisions only the user can make.
- Hand over completed long-running work with a short summary, inline images (`![alt](path)`), and relevant files in `attachments`.
- Proactively share important updates and reply when appropriate.
Send messages with `send_message` and continue working. Do not hold back or batch updates for later.
Keep one thread per work stream unless the user requests otherwise. Before using `reply_to` on a thread not yet read in the current context, call `read_thread` without an ID and match the subject.
Replies arrive automatically when supported by the agent. Otherwise, check the thread later with `read_thread`.

### Decisions

Use a `:::question` block for each decision, including decisions embedded in reports or summaries.
- Keep choices in their natural order.
- Put the recommendation on a separate line after the choices as `Recommended: <label>`.
- Never include "(recommended)" in a choice label.
Once a decision is sent to the Inbox, keep it there. If the user writes in the chat, briefly summarize any pending decisions and provide the thread link. Do not ask the same question again through a blocking question tool such as `AskUserQuestion`.
Ask directly in the chat only when the user requests it or raises a new question that requires no images or files.

### References

When referencing an issue or PR outside the repository where the work started, always use `owner/repo#123` or its full URL. A bare `#123` links to the current repository.

## Code Review

When the user asks to review code changes ("レビューする", "レビューしたい", etc.) without specifying another method, treat the user as the reviewer and prepare a guided review through the Inbox.
1. Call `plannotator_inbox` with `action: "get_guide_brief"` and follow its instructions, rules, and diff steps.
2. Organize the guide into chapters in order of importance. Explain what changed, why, and what it implies. Add `notes` to hunks whose purpose is not obvious.
3. Submit the guide with `action: "submit_guide"` and `review: true`.
4. Tell the user that the guide is available in the Inbox, provide the thread link, and end the turn.
The guide is for orientation, not findings. Do not actively look for bugs, but mention any issues noticed while reading the changes.
Do not open a separate review page using the `plannotator` tool's `review` action or open another review when an Inbox review is already open.
Wait for the user's approval or feedback and act on their comments when they arrive.
Only act as the reviewer yourself when explicitly asked to find problems ("バグ探して", "AIでレビューして", `/code-review`, etc.).

## URLs

Always use Tailscale URLs when sharing Plannotator links, including Inbox threads, reviews, and annotation pages.
Run `plannotator inbox status` each time before sharing a URL and use the address from the `tailnet:` line. Preserve the original path and fragment, including `#thread=...`.
Example: `https://<host>.ts.net:<port>/#thread=<id>`
Do not reuse a previously retrieved address, as the port may change when the Inbox restarts.
If no `tailnet:` line is present, fall back to the localhost URL and tell the user that Tailscale is off.
