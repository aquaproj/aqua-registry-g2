---
name: review-pull-request
description: Read a pull request ar2 opened in aqua-registry-g2 and decide whether it can merge, which means working out which case it stopped for, what CI has already established, and what only a person can catch. Use when a pull request is waiting for a person, when asked why one hasn't merged itself, and when asked to review the registry's open pull requests.
---

# Review a pull request from ar2

Most of them merge themselves. A run generates `versions/<escaped version>/registry-1.json`
for each version a package is missing, opens one pull request per version, and turns on
auto-merge -- and does the same for a version that gains environments it was
[waiting for](#environments-the-version-is-still-waiting-for); CI downloads every asset the
files describe, on a machine of the environment each entry is for, and opens it. A pull
request that merges without anyone reading it is the normal case, and the trust in it
comes from that check rather than from anyone's judgement.

So a pull request waiting for a human is a pull request ar2 decided it could not answer
for -- or one a person asked for, which `ar2 regenerate` opens and never auto-merges. Its
body says which case it is. This is what to do about each.

## What not to check

CI has already established, for every entry in the pull request:

- the asset exists, downloads, and its checksum is the one recorded
- the archive opens, and `files[].src` names something inside it
- every signature the entry claims has been verified with the tool the entry names
- an entry for `linux/amd64` was checked on a Linux amd64 machine, and so on for the
  six environments, except that darwin entries are checked on the Linux amd64 machine too:
  nothing checked is run, and macOS machines are the scarce ones. Only a pull request with a
  dmg or a pkg, which Linux can't open, or with a template has them checked on a Mac

None of that needs reading again. The generated files are indented, so a diff says which
field moved, but what CI established about them isn't learned again by reading them.

## The version is verifiable with less than the one before it

> These versions can be verified with less than the version before them

The release stopped carrying a signature that the previous version had. That is also
what an attacker publishing a release would look like from here, which is why it stops.

Check upstream: a project that moved from cosign to attestations, or retired a key, says
so in its release notes or its workflow. A project that says nothing about it is the
case this exists for.

## The version covers a platform the one before it didn't, with an asset named unlike the others

> These versions cover platforms the version before them didn't, with an asset named unlike the others

The asset names are read from the release, so an asset placed on a platform it wasn't on
before is either a build the release started publishing, or another program of the release.
Another program is named differently before the os, arch and version --
`gh-action-yaml-gen-darwin-amd64` beside `gh-action-linux-amd64` -- and that is what stops
the pull request. If it is another program, `all_assets_filter` is what leaves it out: see
below. If it is a build of the package under an odd name, it merges as it is.

A platform gained with an asset named like the version's others doesn't stop anything: the
pull request lists it under "These versions cover platforms the version before them
didn't" and merges itself. Of 206 pull requests left for review for a gained platform
alone, none had a wrong entry for it.

## `files[].src` and environments left out

When the path the definition gives isn't in the archive, ar2 looks for the file of that name
that is an executable -- read from the file's own header, ELF, Mach-O or PE, or a script
naming its interpreter -- and records where it is. Exactly one such file is the command
wherever it is, so that merges itself and doesn't arrive here.

None, or several, is an environment the definition can't be read against. It is left out of
the version, and the package's issue labelled `missing-environment` says which and why; so
does an environment whose assets nothing in their names tells apart. The version's other
environments merge without it. What to fix is the definition -- `files`, or a filter -- and
then [generate the version again](../regenerate-versions/SKILL.md).

A version where no environment could be read against the definition is a pull request of
its own instead, which is the next section.

## Environments the version is still waiting for

> These environments aren't available yet; ar2 retries them until <until>

Right after a release, the assets of some environments often aren't uploaded yet. The
version is published with the environments ar2 could get, and the others are recorded in
the file's `pending` with that deadline
([README.md](../../README.md#pending-environments)). They are not a reason to stop: a
pull request whose only difference from the version before is these environments merges
itself. If it is waiting for a person, it is for another reason, and that reason's section
applies.

Until the deadline, ar2 tries them again, and each one it gets arrives in a pull request
that changes nothing but that version's `registry-1.json`: it adds the environment's
entry, takes it out of `pending`, and leaves every entry already there as it was. It isn't
labelled `replaces-published`, since it only adds to the file, and it merges itself. So
does one that takes an environment out of `pending` without an entry, which is the case of
a failed checksum or signature below.

Its entries are compared with the environment's entry in the version `pending` names as
`from`, the way a new version's are compared with the version before it, so one that waits
for a person has one of the reasons in this skill -- a signature `from` had, an asset named
unlike the others -- and is read as that section says, with `from` as the version before.

Nothing about a pending environment needs a person before the deadline, except a failed
checksum or signature (below). Regenerating the version writes a file without `pending`,
which stops ar2 waiting for it. Closing the version's own pull request delays the
environments it does have as well: generated again, its deadline counts from then. The
deadline does the asking.

An environment still pending at the deadline goes to the package's issue labelled
`missing-environment`, which says it wasn't available by the deadline and why, from one
last try. That is where to look:

- No asset, and upstream no longer builds the environment: close the issue.
- No asset, or the wrong one, because the asset is named differently now: the definition is
  what to fix, then [generate the version again](../regenerate-versions/SKILL.md), which
  writes the file without `pending`.
- A checksum or signature that failed: it went to the issue at once rather than at the
  deadline, since that is what tampering would look like. Read it as a failed integrity
  check, not as a late upload.

A pull request adding an environment that is still open at the deadline is not closed, and
its environment isn't put in the issue: the pull request is the hand-over.

## The pull request is versions waiting for a definition

> Generated by ar2, and waiting for the definition to say more

Labelled `needs-definition`, and the one kind of pull request here that can't merge as it
stands: the entry names a file the archive doesn't hold anywhere inside it, so what it says
isn't true, and the checks say so.

It holds the versions of one era of the release and no others, on the branch
`ar2_<id>__needs-definition`. The versions the same run generated that were right have pull
requests of their own, which merged without waiting for these.

What they need is the definition to describe that era — a `version_overrides` entry with its
own `files` — and the definition goes on this branch rather than straight onto `main`, so that
the versions and what makes them true arrive together. Then
[generate them again from it](../regenerate-versions/SKILL.md#what-is-waiting-for-a-definition)
and let the checks decide.

Closing it says the versions aren't worth a definition. Nothing opens it again: the run that
finds them next sees the package already has versions waiting only while the pull request is
open, so a later run will offer them again — decide once and, if the answer is no twice,
[ignore the package](../ignore-package/SKILL.md) or leave the era alone.

## The archive couldn't be opened

No machine in the matrix has a tool for the format. The checksum is still recorded, so
the entry is complete; what is missing is the confirmation that the files are where the
entry says. Rare, and a reason to look at the format rather than the package.

## A version_constraint couldn't be turned into a boundary

> These version_constraints of the definition couldn't be turned into boundaries, so
> the overrides are carried over in the order aqua-registry had them

This is the common one, and the only one where the thing to check is the definition
rather than the release.

aqua-registry lists its overrides oldest first, each bounded above, and reads them top
down. This registry reads them the other way: the conversion reverses the list and
gives each entry the lower bound of the range it covers, so that an entry means the same
thing read from either end. A constraint that names versions rather than bounding them
— `Version in ["v0.3.6", "v0.4.0"]`, or `semver("<= 0.1.7") or Version == "v0.2.1"` —
can't give the entry above it a bound, so nothing can be derived and the list is carried
over in the order it had.

Carried over, the order still resolves the same way, because both registries read their
overrides in order and take the first match. The pull request is asking for that to be
confirmed rather than reporting a problem.

Four steps:

1. Read the constraints the body names.
2. Open `registry.yaml` in the package's directory and check its overrides are
   aqua-registry's, in aqua-registry's order. The top-level `version_constraint` is
   gone, which is expected: there is none here, and it was `"false"` there.
3. For each version the body lists, work out which override matches first in that
   order, and confirm aqua-registry picks the same one.
4. Check the last override is a catch-all — `version_constraint: "true"`.

### Why the last entry matters

A version matching no override takes `version_overrides[0]`.

When the conversion succeeded that is the newest definition, which is the sensible
answer for a tag that isn't a version at all. When it didn't, the list is in
aqua-registry's order, so the first entry is the *oldest* definition — and a version
falling through to it would be resolved by a definition written for releases years
older.

It is unreachable as long as the list ends in a catch-all, which aqua-registry's lists
do. Step 4 is checking that it does.

## The pull request replaces what the registry already serves

> Generated again by `ar2 regenerate`, from the package's definition.

Not a version being added: a version being replaced. Somebody found a definition wrong
and fixed it, and these are the files that were generated under the old one.

Auto-merge is never on for these, whatever the files look like, because what CI
establishes is the same as always — the assets download, the checksums match, the
archives open, the signatures verify — and none of that says replacing the old file was
right. Only the versions whose file actually changed are in it. It is labelled
`replaces-published`, and it lands only when a person merges it or turns auto-merge on for
it, which is the conclusion of that reading.

What to check is the definition rather than the release: read the change that prompted
it in the package's directory, and confirm the new files are what that change should
produce. The pull request's diff shows what moved in each version; the old file stays in
`main`'s history either way.

If that definition change also touched what the catalogue holds -- the description, the
link, the search words, the aliases -- `ar2 index <package>` brings the entry along.
Nothing else notices: the reconciliation asks which packages the catalogue is missing,
and a package whose description changed isn't missing.

## What CI cannot catch

The asset names are not read from the definition. aqua-registry's `asset` is dropped
and the naming is inferred from the release's own asset list, so that an upstream
renaming doesn't have to be chased in a template. The inference can choose wrongly when
a release carries more than one program.

`openai/codex` publishes about 180 assets for a dozen programs in one release, and the
inference chose `bwrap-x86_64-unknown-linux-musl.tar.gz` for Linux — bubblewrap, which
that release also ships. The check caught it, but through its consequence: the archive
held no `codex`, so `files[].src` didn't resolve. An asset that is the wrong build of
the right program would pass everything.

`all_assets_filter` in the package's `registry.yaml` is what narrows the list the
inference sees, and `asset_filters` says it per version, for a package where which asset
is the command changed over its history -- `codex` was `codex-<triple>` until 0.133 and
`codex-package-<triple>` after it, which one filter can't say. Neither is read from the
release, so both are written by hand.

So when a pull request is waiting on `files[].src`, and the asset it names belongs to
something other than the package, the filter is what to fix. It is in the definition, and
the fix is [fixing the definition](../fix-definition/SKILL.md) followed
by generating the versions again. A package the registry hasn't taken over yet has its
definition in the pull request itself, converted from aqua-registry, where the filter came
from that repository's `scaffold.yaml`; there it is the pull request that is wrong and
fixing it is a commit onto the same branch.
