#!/usr/bin/env bash
# Check that the workflows install one aqua, and restore aqua's install for that aqua.
#
# aqua's version is written into every workflow that installs it (aqua_version), and into
# the key of every step restoring the install cache-aqua.yaml makes. Renovate raises both,
# but nothing else ties them: a key left at the old version still restores the old aqua,
# and every job then installs the new one as if there were no cache, without failing.
set -euo pipefail

cd .github/workflows

failed=0

# file:line:version, one per line.
aqua_versions=$(grep -n -H -E '^ +aqua_version: ' -- *.yaml | sed -E 's/^([^:]+:[0-9]+): +aqua_version: +([^ #]+).*/\1:\2/' || true)
key_versions=$(grep -n -H -E '^ +key: aqua-root-' -- *.yaml | grep -v 'steps\.key\.outputs\.key' | sed -E 's/^([^:]+:[0-9]+):.*-(v[^-][^ ]*)$/\1:\2/' || true)

if [ -z "$aqua_versions" ]; then
	echo "::error::no aqua_version found in .github/workflows"
	failed=1
fi
if [ -z "$key_versions" ]; then
	echo "::error::no key restoring aqua's install (key: aqua-root-...) found in .github/workflows"
	failed=1
fi
if [ "$failed" -ne 0 ]; then
	exit 1
fi

# The version most places name is taken as the one meant, so that what is reported is the
# few places left behind rather than everything else.
want=$(printf '%s\n%s\n' "$aqua_versions" "$key_versions" | awk -F: '{print $3}' | sort | uniq -c | sort -rn | awk 'NR == 1 {print $2}')

while IFS=: read -r file line version; do
	if [ "$version" != "$want" ]; then
		echo "::error file=.github/workflows/$file,line=$line::aqua_version is $version, and the other workflows install $want"
		failed=1
	fi
done <<<"$aqua_versions"

while IFS=: read -r file line version; do
	if [ "$version" != "$want" ]; then
		echo "::error file=.github/workflows/$file,line=$line::this key restores aqua $version, and the workflows install $want"
		failed=1
	fi
done <<<"$key_versions"

if [ "$failed" -eq 0 ]; then
	echo "aqua $want: $(wc -l <<<"$aqua_versions" | tr -d ' ') aqua_version and $(wc -l <<<"$key_versions" | tr -d ' ') keys"
fi
exit "$failed"
