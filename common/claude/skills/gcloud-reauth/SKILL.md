---
name: gcloud-reauth
description: Log in to gcloud again when its credentials expire, by relaying the login URL to the user and feeding back the code they paste. Use as soon as a gcloud command, or a tool using gcloud or Application Default Credentials, fails with "Reauthentication failed", "cannot prompt during non-interactive execution", "RefreshError", "invalid_grant" or "Reauthentication is needed".
---

# gcloud reauthentication

The user's Google Workspace forces a daily gcloud reauth, on purpose, and
the user often works from their phone over Remote Control. A non-interactive
session cannot answer gcloud's prompt, so this skill runs the browserless
login in a detached tmux session named `gcloud-auth`, shared by every session
on the host.

When one of the errors above appears, do not retry the command, work around
it or ask what to do. Follow these steps right away. `gcloud-reauth.sh` is in
this skill's base directory, shown when the skill loads.

1. Pick the login. Use `start` when the gcloud CLI failed. Use
   `start --adc` when a client library or tool reading Application Default
   Credentials failed, for example Python `google-auth` or Terraform.

   ```bash
   <skill dir>/gcloud-reauth.sh start          # or: start --adc
   ```

2. It prints the login URL. Post the whole URL to the user in one message,
   and ask them to sign in and paste the verification code.

   If it exits 3, another session already started a login and the user has
   that URL. Do not post a second one. Run `<skill dir>/gcloud-reauth.sh wait`,
   then rerun the failed command. If that command still fails with a different
   login, for example ADC after a CLI login, start that one.

3. When the user pastes the code, send it on stdin:

   ```bash
   printf '%s\n' '<code>' | <skill dir>/gcloud-reauth.sh code
   ```

   The code is a one-time secret. Never echo it, repeat it in a message, or
   print the tmux pane; the script prints only `OK` or gcloud's error lines.

4. On `OK`, rerun the failed command. On `FAILED` (an expired or mistyped
   code), go back to step 1 and post the new URL.

Both logins were checked on gcloud 596.0.1 with a deliberately invalid code:
the URL appears, the code reaches gcloud, and the error comes back. A
successful login ends with exit code 0, which is what `code` reports as
`OK`.
