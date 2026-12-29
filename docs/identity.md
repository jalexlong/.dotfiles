# Git identity

Git picks the commit author from the repo's remotes.

| Repo | Author | Email |
|---|---|---|
| Any remote on `git.nullsec.nexus` (Forgejo) | `sp3ctr` | `sp3ctr@noreply.nullsec.nexus` |
| All other repos | `J. Alex Long` | `jalexlong@proton.me` |

The names have separate jobs. `alex` is the login on my own computers.
`sp3ctr` is the name for app accounts and for nullsec.nexus. `jalexlong` is
the public GitHub account. `sp3ctr` is a persona, not an anonymous name.

## How it works

`common/.gitconfig` sets the default `[user]`. Three `includeIf` blocks then
add `common/.gitconfig-sp3ctr` (stowed as `~/.gitconfig-sp3ctr`) when a
remote URL matches Forgejo, in its `git@`, `ssh://` or `https://` form.

- `hasconfig:remote.*.url:` needs git 2.36 or later.
- The match is on any remote. This repo has a Forgejo and a GitHub remote,
  so its commits are `sp3ctr`.
- A new repo with no remote uses the default until you add the remote.
- In the `git@host:path` form, `**` alone does not match a `/`. The
  pattern is `git@git.nullsec.nexus:*/**`.

The email is Forgejo's noreply address (`NO_REPLY_ADDRESS` in Forgejo's
`app.ini`). Forgejo links these commits to the `sp3ctr` account, and no
real mailbox shows in public mirrors.

## Check a repo

```bash
git config user.name; git config user.email
```

## Change the author of an existing commit

Only for commits that are not pushed:

```bash
git commit --amend --reset-author --no-edit
```
