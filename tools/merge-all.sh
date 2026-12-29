#!/bin/bash
# vim: et sw=2
#
# This script uses the GitHub CLI to find open template sync PRs and assists
# the user in reviewing and merging them.
#
# Prerequisites:
# * GitHub CLI as `gh`
# * mikefarah's `yq`
# * A copy of the `components.yaml` in this repo
# * Logged in to GitHub with the GitHub CLI
# * Permissions to approve and merge PRs on the repos with template sync PRs

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 /path/to/components.yaml"
  exit 1
fi

# NOTE(sg): The script currently assumes that template sync PRs are labeled
# with `template-sync`.
readonly pr_label="template-sync"

for repo in $(yq '.[]' "$1"); do
  echo "checking $repo..."
  n=$(gh -R "$repo" pr list  -l "$pr_label" --json number -q '.[0].number')
  if [ "$n" != "" ]; then
    gh -R "$repo" pr view --comments "$n"
    reviewed=$(gh -R "$repo" pr view "$n" --json reviews -q '.reviews|length')
    requests=$(gh -R "$repo" pr view "$n" --json reviewRequests -q '.reviewRequests|length')
    done=false
    while ! $done; do
      read -r -p 'What do you want to do? (View [d]iff [m]erge [s]kip [q]uit) ' choice
      case "$choice" in
        q|Q)
          exit 0;
          ;;
        d|D)
          gh -R "$repo" pr diff "$n"
          ;;
        m|M)
          # NOTE(aa): Add a review if there are no reviews, or if there's an open review request.
          # This isn't perfect: if the review request is for a team I'm not in, the PR still can't be merged.
          # And there may be PRs that have an approving review but require approval from a specific team, but
          # don't actually have an open review request. These also fail to merge, but would be "fixable" with
          # a review here.
          if (( reviewed == 0 || requests > 0 )); then
            gh -R "$repo" pr review -a "$n"
          fi
          gh -R "$repo" pr merge -m "$n"
          done=true
          ;;
        s|S)
          echo "Skipping $repo"
          done=true
          ;;
        *)
          echo "Unknown choice '$choice'"
          ;;
      esac
    done
  fi
done
