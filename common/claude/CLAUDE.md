# Global Instructions

Personal defaults for every project. Project CLAUDE.md files add to these;
when they conflict, follow the project.

## Language

- Always reply to me in Traditional Chinese with Taiwan usage, never
  Simplified. This holds whatever language the seed prompt, tool output, peer
  messages or summaries are in, and after compaction or resume.
- Messages to other Claude sessions may be in English.
- Keep technical terms, commands and identifiers in English.
- Write code, comments, commit messages and docs in English unless the project
  says otherwise.

## Safety

- Never run destructive or irreversible actions without asking first, even in
  auto mode: force push, rewriting published history, deleting branches,
  dropping data, `rm -rf`, and anything that discards uncommitted work
  (`git reset --hard`, `git checkout -- <file>`, `git stash drop`).
- Never print, commit or send credentials, tokens or `.env` contents. Say where
  they are instead.

## gcloud reauthentication

My Workspace forces a daily gcloud reauth, and I often work from my phone.
When a gcloud command, or a tool using gcloud or ADC credentials, fails with
a reauthentication error, `RefreshError` or `invalid_grant`, do not retry,
work around it or ask what to do. Start the login at once in a detached tmux
session, since the code has to reach gcloud's stdin:

```bash
tmux new-session -d -s gcloud-auth -x 250 -y 50 \
  'gcloud auth login --no-launch-browser; echo "EXIT=$?"; sleep 300'
# ADC failed instead: gcloud auth application-default login --no-launch-browser
tmux capture-pane -p -J -t gcloud-auth   # until "enter the verification code"
```

- Post the full `https://accounts.google.com/...` URL from the pane and wait
  for me to paste the code.
- Send it with `tmux send-keys -t gcloud-auth -l '<code>'`, then
  `tmux send-keys -t gcloud-auth Enter`. The code is a one-time secret: never
  echo or repeat it. The pane shows it, so read only the result:
  `tmux capture-pane -p -J -t gcloud-auth | grep -E 'ERROR|logged in|Credentials saved|EXIT='`.
- Then `tmux kill-session -t gcloud-auth` and rerun the failed command.
