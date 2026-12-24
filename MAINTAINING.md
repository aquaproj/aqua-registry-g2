# Maintainer Guide

For outside contributors, see [CONTRIBUTING.md](CONTRIBUTING.md).

Almost nothing here is written by hand. [ar2](https://github.com/aquaproj/ar2) generates
it and opens pull requests, and CI decides what merges. So the work is running the right
tool and reading what it produced, and this document is which tool and what to read. What
the repository holds and how it is laid out is in [README.md](README.md).

## Everything that writes runs in GitHub Actions

The `require_sign` ruleset covers every branch and no actor bypasses it. ar2 commits
through the Git Data API, and GitHub signs such a commit only when the caller is a GitHub
App installation or GitHub Actions. The App keys are in the `ar2` and `index`
environments, so a laptop can't produce a commit this repository accepts.

Every ar2 command that writes is therefore run by dispatching a workflow. What is worth
running locally is the part that only reads:

```sh
ar2 regenerate <package name> --dry-run   # which versions would change
ar2 test                                  # check generated files against the releases
ar2 validate-index                        # check index.json says what aqua reads it for
```

One more rule shapes the rest. A pull request and its checks are required on `main`, which
holds every package, and nothing bypasses that. `main` cannot be deleted or rewritten either.

One App, because one of the things a run does is something `GITHUB_TOKEN` can't.
`AR2_PR_*` commits to the head branches and opens the pull requests, because a pull request
opened with `GITHUB_TOKEN` gets its checks in an approval-required state and would never
auto-merge. It is a bypass actor for nothing, so the checks still decide what merges.

Until 2026-10 each package was kept on an orphan branch of its own, `pkg_<id>`, and a second
App, `AR2_BRANCH_*`, created them past the rulesets guarding them. The branches, the
rulesets and the App are gone ([#695](https://github.com/aquaproj/aqua-registry-g2/issues/695)).

## The checks on a pull request into main

[test.yaml](.github/workflows/test.yaml) calls [wc_main.yaml](.github/workflows/wc_main.yaml)
and one job decides the merge: `status-check-main` fails when the call didn't pass, so jobs
can be added to the reusable workflow without touching the ruleset.

What a pull request does to the packages is [wc_packages.yaml](.github/workflows/wc_packages.yaml),
called from there:

- [plan-packages.sh](.github/scripts/plan-packages.sh) works out which packages the pull
  request touches, and refuses what no pull request may do. A package's pull request from
  `ar2_<id>`, `ar2_<id>_<version>` or `ar2_<id>__needs-definition` touches that package's
  directory and nothing else, the one from `ar2_versions` touches nothing but `versions.json`
  files, and one from any other `ar2_` branch touches no package. A pull request
  ar2 labels `replaces-published`
  ([when it does](https://github.com/aquaproj/ar2/blob/main/docs/generating-a-version.md#when-something-goes-wrong))
  waits for a person: merging it, or turning auto-merge on for it, is what says the change
  was read and is meant. The checks don't read whether auto-merge is on, so it can be turned
  on before they finish. When every package had a branch of its own, a pull request couldn't
  reach another package; on `main` that is this check.
- A package's definition may be deleted only once nothing it served is left beside it, and a
  new package directory may not take an id, a name or an alias the registry already holds
  ([check-packages.sh](.github/scripts/check-packages.sh)).
- Each package's definition is validated, and every `registry-*.json` added or changed is
  checked with `ar2 test` on a machine of each environment it describes -- of its OS and
  architecture, except darwin, whose entries are checked on Linux, since nothing checked is
  run and GitHub is short of macOS machines. A pull request with a dmg or a pkg, which only
  macOS can open, or with a template has its darwin entries checked on a Mac.

Everything checks out only what it reads. `pkgs/` is most of the repository and none of
what the other checks look at.

[actionlint.yaml](.github/workflows/actionlint.yaml) is apart from it on purpose. What it
reads is the workflows themselves, so it has to answer when they are what is broken -- a
reusable workflow that won't parse takes every job calling it with it. It holds one job,
which is therefore the check the ruleset requires, and it installs no aqua: the action
carries actionlint.

## How To Add packages

[skills/add-package](skills/add-package/SKILL.md).

For a package aqua-registry doesn't have, which otherwise has no way into the order at all. A
request for one aqua-registry already has needs nothing: the order reaches it.

## How To Serve a package as a template

For a package whose versions can't be generated: no list of versions anywhere, or assets that
can't be downloaded in time to verify them. See
[README.md](README.md#a-package-served-as-a-template) for what it means.

1. Write its `registry.yaml` in a pull request, with `template:` (`reason`, and `test_versions`
   or `skip_test`). Write it the way this registry writes definitions: no `version_constraint`
   at the top, and `version_overrides` newest first. A definition copied from aqua-registry
   has to be turned round.
2. A new package needs a directory, `pkgs/<last two digits of id>/<id>/`. Its id is the second
   it is minted, as ar2 mints one: `date +%s`. The checks refuse an id, a name or an alias the
   registry already holds.
3. The checks install each of `test_versions` on a machine of every environment, and refuse a
   template package that has versions, or a pull request writing `template-1.json` by hand.
4. Once it merges, the next `ar2 index` renders `template-1.json` into the catalogue's pull
   request, which merges itself. A package in `ignored_packages` has to be taken out of it in
   the same pull request: ar2 renders no template for an ignored package.

Taking a package from a template to generated versions isn't supported yet: the checks refuse
a definition that stops being a template.

When ar2 is updated to an aqua whose definition has a field template-1 doesn't list, ar2's
tests stop at it (`pkg/g2/template_fields.txt`). A field whose absence changes nothing an
older aqua resolves, such as a description, can join template-1. One that changes what is
resolved needs `template-2.json`.

## How To Support a new version

[skills/generate-versions](skills/generate-versions/SKILL.md).

Or wait: a run dispatches the next one, so the registry generates what it is missing without
anybody asking.

## How To Fix registry.yaml

[skills/fix-definition](skills/fix-definition/SKILL.md).

A package's definition is the one file in this registry a person writes. Everything generated
from it follows, so two things usually follow an edit as well.

## How To Fix registry.json

[skills/regenerate-versions](skills/regenerate-versions/SKILL.md).

Never by hand: fix the definition, then generate the affected versions again. It replaces what
the registry already serves, so nothing about it is automatic.

The same skill finishes a pull request of versions waiting for a definition, which is the other
way round: those versions aren't in the registry at all, and what generates them is the
definition written on that pull request's own branch.

## How To Fix versions.json

ar2 opens a pull request per version, and none of them writes the package's list: the list
records the sha of the `versions` tree it was made from, so two pull requests open for one
package would conflict on it. The pull request of `ar2 regenerate` doesn't write it either: it
waits for a person, and the list's pull request would merge first and conflict with it. A merge
adding a version or generating one again leaves the list behind, and
[update-versions.yaml](.github/workflows/update-versions.yaml) brings it up to date, checking
every package with `ar2 update-versions`, in one pull request from
`ar2_versions` that merges itself. So normally there is nothing to do.

The list is derived from `versions/`, so there is nothing to fix by hand either. A list that
fell behind anyway -- a run of the workflow that failed -- is made again by naming the
package's id:

```sh
gh workflow run update-versions.yaml -f packages="<id> <id>"
```

Of the pull requests about a package as a whole, only a removal's touches the list: it takes
the versions out, and the list with them.

## How To Fix index.json

[skills/refresh-index](skills/refresh-index/SKILL.md).

The schedule reconciles the catalogue twice an hour, and what it reconciles is both the
packages the catalogue is missing and the entries that are out of date: every definition is
read and every entry compared against what its definition says now. Naming a package narrows
the work rather than what is noticed.

A definition merging asks for the reconciliation itself: [index.yaml](.github/workflows/index.yaml)
runs on a push to `main` that changes a `pkgs/*/*/registry.yaml`. So the catalogue follows a
definition by about a minute, and the schedule is what catches a merge that didn't ask.

## How To Fix names.json

Not directly. It is rendered from the entries in `index.json`, in the commit that writes them
-- [index.yaml](.github/workflows/index.yaml) writes both files together -- so a missing
alias is a missing `aliases` entry in the package's `registry.yaml`:

1. [skills/fix-definition](skills/fix-definition/SKILL.md), to add the alias.
2. [skills/refresh-index](skills/refresh-index/SKILL.md), to read the entry out of the
   definition again.

A transfer GitHub reports needs none of this: see
[skills/rename-package](skills/rename-package/SKILL.md).

## How To Rename a package

[skills/rename-package](skills/rename-package/SKILL.md).

Usually nothing: a run notices a repository that answers to another name and renames the
package itself. The other case is a rename GitHub can't see.

The package's directory doesn't move, because it is named after the package's id rather than
after the package. What moves is the definition in it, which is the only thing that says which
package the directory holds, and the entry the catalogue lists it under.

## How To Ignore a package

[skills/ignore-package](skills/ignore-package/SKILL.md).

A package the registry doesn't take on, with the reason it doesn't. Not the same as removing
one, which takes away what was published.

## How To Remove a package

[skills/remove-package](skills/remove-package/SKILL.md).

Not something this registry does, beyond malware and a package aqua can't install at all. When
it is decided it is three things at once, and one command does all of them.

The definition stays, ignored. It can be deleted afterwards, once the generated files and any
`template-1.json` are gone from the package's directory; the checks refuse deleting it before.

## How To Review pull requests

[skills/review-pull-request](skills/review-pull-request/SKILL.md).

Most merge themselves. One waiting for a person is one ar2 couldn't answer for, or one a person
asked for, and its body says which.

That includes a version published without some of its environments because their assets
weren't uploaded yet, and the pull requests that add them afterwards: see
[Pending environments](#pending-environments).

## Pending environments

A release whose assets arrive one by one is often generated before every environment is
there. What ar2 does then -- publishes the environments it could get, records the others in
the file's `pending` ([README.md](README.md#pending-environments)), and tries them again until
a deadline -- is in
[ar2's documentation](https://github.com/aquaproj/ar2/blob/main/docs/generating-a-version.md#environments-a-version-is-waiting-for).

What reaches a person is the package's issue labelled `missing-environment`. For an
environment still pending at the deadline, it says why, from one last try: no asset, an asset
of another architecture, an archive without the command. Either upstream stopped building it
-- close the issue -- or the asset is named differently now, which is the definition to
[fix](skills/fix-definition/SKILL.md) and the version to
[generate again](skills/regenerate-versions/SKILL.md).

## The issues ar2 opens

A run opens one issue per package for each kind of problem it couldn't settle --
`missing-environment`, `integrity` and `transient-failure` -- and comments on it again rather
than opening another. What each is about, and when `ar2 close-issues` closes it, is in
[ar2's documentation](https://github.com/aquaproj/ar2/blob/main/docs/generating-a-version.md#the-issues).

The close-issues job of [hourly.yaml](.github/workflows/hourly.yaml) runs `ar2 close-issues`
every hour, not on each merge, since a run spends a REST call per version its issues name.

## The state

It holds the order runs work through, and what each package was last found to hold. What
it records and how a run uses it is in
[ar2's documentation](https://github.com/aquaproj/ar2/blob/main/docs/when-versions-are-generated.md#the-state).
It lives in this repository's container registry (`ghcr.io`) rather than in a branch, so
writing it isn't a commit and doesn't need review.

`ar2 init` builds it and pushes it there. A run writes it back, and adds whatever
aqua-registry has gained since, so `ar2 init` is not part of ordinary operation -- it is
for the first time, or for rebuilding one that was lost: rebuilding loses every package's
turns and records
([what the state holds](https://github.com/aquaproj/ar2/blob/main/docs/when-versions-are-generated.md#the-state)).
A run that finds no state builds it from scratch.

Reading it needs no workflow, since it writes nothing:

```sh
ar2 state --repository aquaproj/aqua-registry-g2
ar2 state --repository aquaproj/aqua-registry-g2 <package name>...
```

Without a name it says how far the registry has got, which every run also writes into its
job summary. With one it answers the question an issue asks -- why has this package not
been generated. What each line means is in
[ar2's documentation](https://github.com/aquaproj/ar2/blob/main/docs/when-versions-are-generated.md#reading-ar2-state).

## How To Update ar2

[skills/update-ar2](skills/update-ar2/SKILL.md).

Renovate raises the pin and autofix.ci records the checksums. A bump by hand does both in one
commit.

## How To Update the schema of registry.json

[skills/update-schema](skills/update-schema/SKILL.md).

What the schema version promises a reader is in [README.md](README.md#schema-version).
Nothing here has been done yet: there is one schema, and the skill is what to build the first
time.
