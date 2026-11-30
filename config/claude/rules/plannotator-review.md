## Code review requests

When the person says they want to review code changes ("レビューする", "レビューしたい", etc.) without naming another method, the person is the reviewer. Prepare a guided review that helps them read the change, and send it to the Plannotator Inbox:

1. Call `plannotator_inbox` with `action: "get_guide_brief"` and follow its method, rules and diff steps.
2. Write the guide as orientation, not as findings: chapters in order of importance, each saying what changed, why, and what it implies, with `notes` on hunks whose reason is not obvious. Do not hunt for bugs; mention one only if you happen to notice it while reading.
3. Send it with `action: "submit_guide"` and `review: true`, so the person reads it beside the full diff, comments on lines, and replies with Approve or feedback.

Do not open a separate review page with the `plannotator` tool's `review` action, and never open a second one when an Inbox review is already open. Tell the person in the chat that the guide is in the Inbox and give the thread link, then end your turn and wait for their reply. Act on their comments when they come back.

Only when the person explicitly asks you to find problems yourself ("バグ探して", "AIでレビューして", a `/code-review` command), review the code as the reviewer instead.
