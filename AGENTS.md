# AGENTS.md

aqua-registry-g2 is a registry aqua reads as JSON rather than as YAML it has to evaluate.
Almost nothing in it is written by hand: [ar2](https://github.com/aquaproj/ar2) generates it
and opens pull requests, and CI decides what merges.

## Before writing anything

Don't run an `ar2` command that writes. ar2 commits through GitHub's API, which signs a commit
only for an App installation or Actions, and a ruleset covering every branch refuses an unsigned
one -- so the same command that works in a workflow fails from here, after it has already
created a head branch. A change is `gh workflow run <workflow> -f ...` and then reading the pull
request it opens;
[MAINTAINING.md](MAINTAINING.md#everything-that-writes-runs-in-github-actions) says which
workflow.

The `ar2` commands that only read can be run directly: `ar2 state`,
`ar2 regenerate --dry-run`, `ar2 test`, `ar2 validate-index`.

Editing files by hand is the other half, and it is ordinary git: a package's `registry.yaml`
(`pkgs/<shard>/<id>/registry.yaml`) is written that way, and so is anything else on `main`. It
needs a pull request -- `main` requires one -- and the commit has to be signed, which it is when
git is configured to sign.

## ar2's behaviour is documented in ar2

What ar2 does -- what it generates, when a pull request waits for a person, when it opens or
closes an issue -- is documented in [ar2's docs/](https://github.com/aquaproj/ar2/tree/main/docs).
Don't restate it in this repository's documents or skills: link there. What this repository's
workflows and scripts decide -- when a command runs, what the checks refuse -- is written here.

## Where things are

- [README.md](README.md): what the repository holds and how it is laid out.
- [docs/why.md](docs/why.md): why there is a second generation -- the problems aqua-registry
  had and what this registry does about each.
- [MAINTAINING.md](MAINTAINING.md): what a maintainer does, with the premises each procedure
  rests on.
- [skills/](skills): one procedure each, as a skill.
- [skills/review-pull-request](skills/review-pull-request/SKILL.md): how to read a pull request
  ar2 opened, and what CI has already established about it.
- [skills/check-pull-requests](skills/check-pull-requests/SKILL.md): the pass over every
  open pull request that needs a person or has stopped, once or on an interval with `/loop`.
- [CONTRIBUTING.md](CONTRIBUTING.md): for outside contributors. This repository takes issues
  and not pull requests.
