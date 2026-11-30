## Plannotator URLs

When you show the person a Plannotator URL (an Inbox thread, a review, an annotate page), give the Tailscale address, not `http://localhost:<port>`. Get the Inbox's address from the `tailnet:` line of `plannotator inbox status` and keep the path and `#thread=...` part, e.g. `https://<host>.ts.net:<port>/#thread=<id>`. Read it again each time: the port can change when the Inbox restarts. Only when no `tailnet:` line is shown, fall back to the localhost URL and say Tailscale is off.
