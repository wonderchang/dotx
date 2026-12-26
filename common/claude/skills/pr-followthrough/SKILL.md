---
name: pr-followthrough
description: See a pull request this session opened or pushed to through CI, merge and the workflows that run after merge (such as terraform apply), then continue with the next planned step. Use right after opening a PR or pushing to one this session owns, so the user does not have to report "merged and applied".
---

# Follow a PR through to done

The user merges PRs and approves deployments; this session notices on its
own, from GitHub, instead of waiting to be told. The built-in `/steward`
stops at merge; this skill also covers what runs after it.

Never merge, approve a PR, or approve a deployment yourself.

Watch with a background Bash command (`run_in_background`) whose loop exits
when something needs action; its exit wakes this session. Re-arm it after
handling the event. Poll every 60 s while checks run, every 300 s while the
PR waits for review or merge. Tolerate transient `gh` failures (`|| true`).

1. CI. Wait until no check is pending:

   ```bash
   sleep 60   # checks of a fresh push take a moment to register
   while :; do
     s=$(gh pr checks "$PR" --json bucket --jq '[.[].bucket] | unique | join(",")' 2>&1) || true
     case "$s" in *"no checks reported"*) s=none; break ;; esac
     [[ "$s" =~ ^[a-z,]+$ && "$s" != *pending* ]] && break
     sleep 60
   done; echo "checks: $s"
   ```

   `none` means the repo runs no checks on this PR; go on to step 2. On
   `fail`: read the failing log (`gh run view <id> --log-failed`), fix, push,
   and watch again. Tell the user only if you cannot fix it.

2. Merge. Wait until the PR leaves `OPEN`:

   ```bash
   until st=$(gh pr view "$PR" --json state --jq .state 2>/dev/null) \
         && [ "$st" != OPEN ]; do sleep 300; done; echo "state: $st"
   ```

   `CLOSED` without merge: stop and tell the user.

3. After merge. Watch the runs of the merge commit until they are all
   `completed`, or one is `waiting`, or none has appeared after 5 minutes:

   ```bash
   sha=$(gh pr view "$PR" --json mergeCommit --jq .mergeCommit.oid)
   for i in $(seq 1 1000); do
     r=$(gh run list --commit "$sha" --json status --jq '[.[].status] | unique | join(",")' 2>/dev/null) || r=""
     [ "$r" = completed ] && break
     [[ "$r" == *waiting* ]] && [ "${seen_waiting:-}" != 1 ] && break
     [ -z "$r" ] && [ "$i" -ge 5 ] && { r=none; break; }
     sleep 60
   done; echo "runs: $r"
   ```

   `waiting` is a run waiting for the user's environment approval: say so
   once, then re-arm with `seen_waiting=1` set at the top of the command so
   it waits for `completed` without reminding again. `none` means nothing
   runs after merge on this repo.

4. Check every run's conclusion
   (`gh run list --commit "$sha" --json workflowName,conclusion`), then verify
   the change itself: the resource, the deployed version, the endpoint.
   Continue with the planned next step, for example prepare prod after
   staging, or report that the task is done.
