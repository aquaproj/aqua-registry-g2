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
  files, and one from any other `ar2_` branch touches no package. A pull request that
  changes or removes a `registry-*.json` already published is labelled
  `replaces-published`, and ar2 doesn't turn auto-merge on for it, so it waits for a person:
  merging it, or turning auto-merge on for it, is what says the change was read and is
  meant. The checks don't read whether auto-merge is on, so it can be turned on before they
  finish. The exception is a pull request that changes only the environments a file was
  [waiting for](README.md#pending-environments) -- adding their entries, or taking one out
  of `pending` -- and leaves every entry already published as it was: it isn't labelled
  `replaces-published`, and merges itself unless an entry it adds has to be looked at, which
  labels it `needs-review` instead. When every package had a branch of its own, a pull
  request couldn't reach another package; on `main` that is this check.
- A package's definition may be deleted only once nothing it served is left beside it, and a
  new package directory may not take an id, a name or an alias the registry already holds
  ([check-packages.sh](.github/scripts/check-packages.sh)).
- Each package's definition is validated, and every `registry-*.json` added or changed is
  checked with `ar2 test` on a machine of each environment it describes -- of its OS and
  architecture, except darwin, whose two architectures share an arm64 Mac, since nothing
  checked is run.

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
package would conflict on it. A merge adding a version leaves the list behind, and
[update-versions.yaml](.github/workflows/update-versions.yaml) brings it up to date for the
packages the merge touched, with `ar2 update-versions`, in one pull request from
`ar2_versions` that merges itself. So normally there is nothing to do.

The list is derived from `versions/`, so there is nothing to fix by hand either. A list that
fell behind anyway -- a run of the workflow that failed -- is made again by naming the
package's id:

```sh
gh workflow run update-versions.yaml -f packages="<id> <id>"
```

The pull requests about a package as a whole -- `ar2 regenerate`, `ar2 tidy`, a removal --
are still one per package, from `ar2_<id>`, and write the list themselves.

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

A release whose assets arrive one by one -- or outside GitHub, where ar2 can't see when the
upload finished -- is often generated before every environment is there. ar2 publishes the
environments it could get and records the others in the file's `pending`, with a deadline
three days after the version was generated
([README.md](README.md#pending-environments)). None of it needs a person until the
deadline, except a checksum or signature that failed:

- The version's pull request merges itself. Its body lists the pending environments and
  the deadline ("These environments aren't available yet; ar2 retries them until ..."),
  and they aren't a reason to wait for a person. Anything else is, as before: a signature
  the version before had, an asset named unlike the others.
- A run tries every version with environments pending, about once an hour each, apart from
  the order and whatever else the run does. An environment it can get is added in a pull
  request that changes that version's `registry-1.json` and nothing else, and merges
  itself. One pull request per version: an environment that
  arrives while it is open is added to it. Its entries are checked against the
  environment's entry in the version named in `from`, as a new version's are against the
  version before it, so the same things stop it for a person.
- The next version counts an environment pending in the one before it as one it had. If it
  can't get it either, it records it as pending as well, rather than stopping for a person.

What reaches a person is the package's issue labelled `missing-environment`:

- An environment still pending at the deadline. The issue says it wasn't available by then
  and why, from one last try: no asset, an asset of another architecture, an archive
  without the command. The file keeps its `pending`, which nothing reads any more, and
  nothing tries the environment again. Either upstream stopped building it -- close the
  issue -- or the asset is named differently now, which is the definition to
  [fix](skills/fix-definition/SKILL.md) and the version to
  [generate again](skills/regenerate-versions/SKILL.md).
- An environment whose asset turned up but failed its checksum or signature, after ar2 has
  given an upload still in progress an hour to finish. That is what tampering would look
  like, so ar2 stops waiting for it at once: it goes to the issue
  with the reason, and a pull request that merges itself takes it out of `environments`.
- A version that merged after its deadline -- one that waited for a person -- has every
  environment it still has pending put in the issue by the next run, without trying again.

A pull request adding an environment that is still open at the deadline stays open, and its
environment isn't put in the issue: the pull request is what is in front of a person. One
waiting for a person stopped for a reason a new version would stop for, and is read the
same way.

An environment the version before didn't have, a version filled in long after its release,
and a check that failed at generation are not recorded, and are handled as before.

## The issues ar2 opens

A run opens one issue per package for the environments a version was published without,
labelled `missing-environment` -- for an environment that was
[pending](#pending-environments), once its deadline passes, or at once if its asset
turned up and failed its checksum or signature -- one for the versions a check of the
release's integrity stopped, labelled `integrity`, and one for the versions that failed three runs in a row for a
reason that should pass on another try -- a server error, a rate limit -- labelled
`transient-failure`, and comments on it again rather than opening another. Each
says what it is about in a record the rendered issue doesn't show.

The close-issues job of [hourly.yaml](.github/workflows/hourly.yaml) runs `ar2 close-issues` every hour,
not on each merge, since a run spends a REST call per version its issues name. It closes an issue once every environment it names is
in the version's `registry.json` again -- `ar2 regenerate` puts it back -- or the version is no
longer served, and every version it names as stopped or failing is served. An issue from before the
records stays open until a person closes it.

## The state

The order runs work through: how many turns each package has had, its stars, and the
versions the registry was found to hold. It lives in this repository's container registry
(`ghcr.io`) rather than in a branch, so writing it isn't a commit and doesn't need review.

`ar2 init` builds it and pushes it there. A run writes it back, and adds whatever
aqua-registry has gained since, so `ar2 init` is not part of ordinary operation -- it is
for the first time, or for rebuilding one that was lost. A run that finds no state builds
it from scratch.

Reading it needs no workflow, since it writes nothing:

```sh
ar2 state --repository aquaproj/aqua-registry-g2
ar2 state --repository aquaproj/aqua-registry-g2 <package name>...
```

Without a name it says how far the registry has got, which every run also writes into its
job summary. With one it answers the question an issue asks -- why has this package not
been generated -- with the things that decide it: how many turns it has had, how far behind
the order that leaves it, whether it already holds every version the last sweep saw, and
whether its history has ever been walked. A name the order doesn't hold says so, which is
itself the answer.

## How To Update ar2

[skills/update-ar2](skills/update-ar2/SKILL.md).

Renovate raises the pin and autofix.ci records the checksums. A bump by hand does both in one
commit.

## How To Update the schema of registry.json

[skills/update-schema](skills/update-schema/SKILL.md).

What the schema version promises a reader is in [README.md](README.md#schema-version).
Nothing here has been done yet: there is one schema, and the skill is what to build the first
time.
