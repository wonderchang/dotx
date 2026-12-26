---
name: spin-off
description: Hand a topic to a new Claude Code session opened by this host's ccrc controller. Use when the user says 另開, 開個 session 處理, 請 ccrc 開, "spin off" or similar, or, asking first, when the conversation drifts away from this session's task.
---

# Spin off a topic to a new session

The user should only have to say 另開 here and confirm with one word in the
controller. This session drafts the request and the brief; the controller
`ccrc-<host>` asks the user and starts the session.

When the topic drifts from this session's task, ask once: 「這要另開嗎？」.
Send nothing until the user says yes.

1. Draft and show the user, in one short message:
   - Name: `_<host>-<repo>-<task>` per the hub's Naming rules, with a short
     task name such as `gcp-mktplace`; `<host>` is `hostname -s`.
   - Repo, and the base: a commit or branch, an existing branch the user
     named, or the detached PR head for a review.
   - Whether this session drops the topic or keeps working on it too.
2. Write the brief for the new session:
   - the task and what done looks like;
   - the context known so far, and the relevant files, PRs and issues;
   - what to ask the user before acting;
   - reply to the user in Traditional Chinese; stay within the task, no broad
     investigation beyond it.
3. Check that `ccrc-<host>` is listed in `ListAgents`. If it is not, tell the
   user that no controller runs on this host and stop.
4. Send it with `SendMessage` to `ccrc-<host>`. The first line is
   `Spin-off request: <name>`; then say that the user asked for it in this
   session, then the draft and the brief.
5. Tell the user in one line to confirm in ccrc.
6. When the controller reports the new session's name and URL, pass them on.
   From then on, forward messages on that topic to the new session with
   `SendMessage` instead of handling them here.
