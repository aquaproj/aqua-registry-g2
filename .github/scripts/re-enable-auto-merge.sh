#!/usr/bin/env bash
# Turn auto-merge back on for a pull request GitHub turned it off for.
#
# What GitHub says, as the reason, decides what is done first:
#
# - The base branch was updated: the branch is brought up to date, and auto-merge turned on.
# - Anything else: GitHub is asked whether the pull request can be merged, once it has
#   worked that out (or merged directly, if it never does). It usually can -- the reason was a moment after a push -- and auto-merge
#   is turned on. A catalogue that conflicts is made again by the index workflow, from
#   main, which turns auto-merge on as it opens the pull request. A version that conflicts
#   is left with a comment: its files are its package's own, so a conflict there is not a
#   moment's.
#
# A pull request GitHub keeps turning it off for is left to a person after a few tries,
# rather than turned back on for ever.
set -euo pipefail

# How many times a pull request may have auto-merge turned on, counting the time ar2 did.
readonly MAX_ENABLED=4

echo "auto-merge was turned off for #$PR: $REASON" >&2

enabled=$(gh api --paginate "repos/$GH_REPO/issues/$PR/timeline" \
	--jq '[.[] | select(.event == "auto_merge_enabled")] | length' | awk '{n += $1} END {print n + 0}')
if [ "$enabled" -ge "$MAX_ENABLED" ]; then
	gh pr comment "$PR" --body "GitHub has turned auto-merge off for this pull request $enabled times, the last time because: $REASON. It is left for a person to look at."
	exit 0
fi

# gh merges at once a pull request GitHub says is ready rather than turning auto-merge on, and
# that merge fails when another pull request merged a moment before: run 45347680445 gave up on
# #30837 with "Base branch was modified". It is tried again after a moment.
#
# GitHub also refuses to turn auto-merge on for a pull request it could merge now -- "clean
# status", or "unstable status" while a check that isn't required is still running or failed,
# this job's own among them. Run 45772762549 gave up on #35965 that way, its required checks
# all passed. Such a pull request is merged directly.
enable() {
	local out args=(--auto --squash)
	for _ in 1 2 3; do
		if out=$(gh pr merge "$PR" "${args[@]}" 2>&1); then
			echo "$out"
			return 0
		fi
		echo "$out" >&2
		case "$out" in
		*"Base branch was modified"*) ;;
		*"clean status"* | *"unstable status"*) args=(--squash) ;;
		*) return 1 ;;
		esac
		sleep 15
	done
	return 1
}

update() {
	gh api --method PUT "repos/$GH_REPO/pulls/$PR/update-branch" >/dev/null
}

if [[ $REASON == *[Bb]ase\ branch* ]]; then
	update
	enable
	exit 0
fi

# GitHub works out whether a pull request can be merged after it is asked, and says
# "unknown" until then.
state=unknown
for _ in $(seq 12); do
	state=$(gh api "repos/$GH_REPO/pulls/$PR" --jq '.mergeable_state')
	if [ "$state" != unknown ]; then
		break
	fi
	sleep 10
done
echo "mergeable_state: $state" >&2

case "$state" in
dirty)
	if [ "$HEAD_REF" = ar2_index ]; then
		GH_TOKEN=$ACTIONS_TOKEN gh workflow run index.yaml
		exit 0
	fi
	gh pr comment "$PR" --body "GitHub turned auto-merge off for this pull request because: $REASON. It conflicts with main, so it is left for a person to look at."
	;;
behind)
	update
	enable
	;;
unknown)
	# GitHub can stay at "unknown" for good: for a week from 2026-11-29 nearly every pull
	# request of ar2's did, and each of them merged at once when a person merged it by hand
	# (#43205, #47682, #57584 and more). So it is merged directly, and auto-merge is turned on
	# instead if GitHub refuses that, as it does while a required check hasn't passed.
	if gh pr merge "$PR" --squash; then
		exit 0
	fi
	echo "GitHub didn't say whether the pull request can be merged and refused to merge it; turning auto-merge on" >&2
	enable
	;;
*)
	enable
	;;
esac
