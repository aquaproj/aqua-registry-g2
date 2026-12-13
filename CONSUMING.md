# Using aqua-registry-g2 from other tools

aqua-registry-g2 is a registry for aqua.
See also [For non-aqua users](CONTRIBUTING.md#for-non-aqua-users).

But aqua-registry-g2 can be useful for other tools as well.
Some tools use aqua-registry and may migrate to aqua-registry-g2.

This document is for maintainers of such tools.
We write it in the hope that it helps, but we don't support other tools.
aqua-registry-g2 changes for what aqua needs, and what this document describes may change without regard to other tools.

Please see also [README.md](README.md), [CONTRIBUTING.md](CONTRIBUTING.md), and [MAINTAINING.md](MAINTAINING.md).

## How To Fetch registry.json

In aqua-registry, tools could fetch registry.yaml from the repository root or `pkgs/<package name>/registry.yaml` in the main branch of aqua-registry.

e.g. [pkgs/cli/cli/registry.yaml](https://github.com/aquaproj/aqua-registry/blob/main/pkgs/cli/cli/registry.yaml)

In aqua-registry-g2, [`registry.json` can be fetched from each package's directory per package version](README.md#a-packages-directory).

e.g. [grafana/k6 v2.3.0](https://github.com/aquaproj/aqua-registry-g2/blob/main/pkgs/60/1790772860/versions/v2.3.0/registry-1.json)

This is the main difference from aqua-registry.
A registry.yaml covers every version of a package, so a tool has to evaluate it for the version it installs: `version_constraint`, `version_overrides`, and templates such as `{{.Version}}` in the asset name.
A registry.json covers one version and is already resolved: the asset name, the format, the files in the archive, and the checksum are written as they are, so a tool reads it without evaluating anything.

A tool fetches it from the raw URL:

```
https://raw.githubusercontent.com/aquaproj/aqua-registry-g2/main/pkgs/<shard>/<id>/versions/<escaped version>/registry-1.json
```

`<id>` is the package's id, which [names.json](#how-to-resolve-a-package-name) gives for a name, and `<shard>` is the id's last two digits. The package's name is not in the path: a name changes, and an id doesn't.

`<escaped version>` is the version escaped as [README.md](README.md#escaping-a-version) describes. Nearly every version is written as it is; one that holds a slash isn't, e.g. `kustomize/v5.8.1` is `kustomize_2fv5.8.1`.

e.g. https://raw.githubusercontent.com/aquaproj/aqua-registry-g2/main/pkgs/60/1790772860/versions/v2.3.0/registry-1.json

Until 2026-10 each package was kept on a branch of its own, `pkg_<id>`, at the root of it. Those branches are deleted, so a URL naming one no longer answers.

`1` of `registry-1.json` is the major version of the registry schema. See [README.md](README.md#schema-version) for what a reader should do when a new one arrives.

### A file that is still waiting for environments

A registry.json is written once. Leaving aside what a person does -- generating a version
again, or removing one ([README.md](README.md#schema-version)) -- there is one exception. A
version published while some of its assets weren't uploaded yet records the environments
it is waiting for in `pending`, and for a few days entries for them can be added to the file
([README.md](README.md#pending-environments)):

```json
{
  "pending": {
    "until": "2026-12-13T23:42:00Z",
    "environments": [
      {"os": "linux", "arch": "amd64", "from": "3.50.2", "commands": ["flutter"]}
    ]
  }
}
```

- An environment in `environments` has no entry in `assets` yet. A tool installing the
  version there can't install it now, and may be able to later.
- Until `until`, an entry can be added for any of them, or one can be taken out of
  `environments` without an entry when its asset failed its checksum or signature. Entries already in
  `assets` don't change.
- After `until`, read the file as if it had no `pending`: nothing more is added. The one
  exception is a pull request opened before `until` and merged after it, which is rarely
  more than a day after `until`.
- A file without `pending` is like any other: ar2 doesn't add to it.

So a tool that caches registry.json can treat a file without `pending` as it did before.
One with `pending` is worth fetching again until a copy fetched a day after `until` is in
hand, which is late enough for the exception above. That is what `aqua lock update` does:
it fetches such a file again whenever the copy it has was fetched before a day after
`until`, and uses the copy for good after that.

### A package served as a template

A package that can't have its versions generated has `template-1.json` instead of
`versions/`: the definition, as one package of aqua-registry's registry.yaml, with its templates
unexpanded ([README.md](README.md#a-package-served-as-a-template)).

```
https://raw.githubusercontent.com/aquaproj/aqua-registry-g2/main/pkgs/<shard>/<id>/template-1.json
```

A tool tries `registry-1.json` of the version first, and the template only when that isn't
there; only a package served as a template has one. Two things differ from aqua-registry's
registry.yaml:

- `version_overrides` are ordered newest first, the first whose `version_constraint` the
  version meets answers, and a version none of them meets takes the first. The top level has
  no `version_constraint`: it is the base the overrides inherit from.
- Nothing about it was verified ahead of time. There is no checksum: a tool fetches and
  verifies one itself, as for any registry.yaml.

## How To List available packages

Fetch [index.json](index.json).

## How To List available versions

Fetch `versions.json` from the package's directory.

```sh
gh api 'repos/aquaproj/aqua-registry-g2/contents/pkgs/60/1790772860/versions.json' \
  --jq '.content' | base64 -d
```

```json
{
  "source": "3c910ec7e3f6eff4cfe2a4bd8528cc4b54e71715",
  "versions": [
    {
      "version": "v1.3.0",
      "published_at": "2026-09-15T14:24:34Z",
      "digest": "sha256:1b4f0e9851971998e732078544c96b36c3d01cedf7caa332359d6f1d83567014"
    }
  ]
}
```

- `version` is the release's tag, as upstream writes it rather than as the directory escapes it.
- `published_at` is when the release was published, RFC 3339 in UTC. It is what a cooldown
  asks about -- don't take a release until it has stood for some days -- and the only thing
  that orders the versions of a package whose tags aren't semver. It is empty where there is
  no release to ask, which is a package whose versions are tags.
- `digest` is the SHA-256 of the `registry-1.json` the registry serves for that version, so
  a reader that has the file can tell whether it is still the one the registry holds. It
  changes when an entry is added to a file [waiting for environments](#a-file-that-is-still-waiting-for-environments),
  once the list catches up with it.
- `source` is the sha of the `versions` tree the list was made from. It is what says whether
  the list is still the package's: compare it with that tree, which is one request.

The newest release comes first, and a version with no date comes after every version that
has one.

The list is derived, and `versions/` is what decides what the registry holds. A list that
hasn't caught up is possible, and the tree is right when they disagree.

A pull request adding a version, or adding environments to one, leaves the list alone: the
list records the sha of the `versions` tree it was made from, so two pull requests open for
one package would conflict on it. Once one merges, the list is behind until
[update-versions.yaml](.github/workflows/update-versions.yaml) brings it up to date, in a
pull request that merges itself; its schedule, twice an hour, catches a merge that started
no run. The pull requests about a package as a whole -- generating its versions again,
removing them -- write the list themselves. So a reader that must not miss a version reads
the tree.

### From the tree

Each directory in `versions/` of a package's directory is a version, [escaped](README.md#escaping-a-version).

e.g. [grafana/k6](https://github.com/aquaproj/aqua-registry-g2/tree/main/pkgs/60/1790772860/versions)

A tool can list them with GitHub's Git Trees API:

```sh
gh api 'repos/aquaproj/aqua-registry-g2/git/trees/main:pkgs/60/1790772860/versions' \
  --jq '.tree[] | select(.type == "tree") | .path'
```

The Trees API rather than the Contents API: the Contents API stops at 1,000 entries in a directory and says so only by returning fewer, which would look like a package whose newest versions aren't there. The Trees API answers up to 100,000 and says when it truncated.

A version that isn't there hasn't been generated, usually because it hasn't been yet. Mutable versions such as `latest` are never generated.
See [CONTRIBUTING.md](CONTRIBUTING.md#how-to-support-a-new-version).

## How To Resolve a package name

Fetch [names.json](names.json). It holds two tables.

```json
{
  "ids": {
    "grafana/k6": "1790772860",
    "jqlang/jq": "1790772893"
  },
  "aliases": {
    "stedolan/jq": "jqlang/jq"
  }
}
```

- `ids`: the package's name to its id. This is what a tool resolves a name with before fetching anything.
- `aliases`: a name a package used to have to the name it has now, e.g. `stedolan/jq`, the name before the repository moved, to `jqlang/jq`. `ids` answers for the name it has, so resolve through `aliases` first when a name isn't in `ids`.

One table for every name rather than a file per name, because a tool usually resolves many packages at once.

A cached copy can be used until a name isn't in it: a name it holds is a name it holds, whenever it was written, so a miss is what says the copy is older than the registry. Fetch it again then, which is also how a package added since is found.

index.json lists each package's name, id and aliases as well, but use names.json: it is the same information in the shape a name is looked up in, and it is an order of magnitude smaller.
