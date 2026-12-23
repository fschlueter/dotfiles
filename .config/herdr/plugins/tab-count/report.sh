#!/usr/bin/env bash
# Sets the workspace token $tabs ("3 tabs") for every workspace; stateless, so any event may run it.
set -u
herdr=${HERDR_BIN_PATH:-herdr}
"$herdr" workspace list | jq -r '.result.workspaces[] | "\(.workspace_id) \(.tab_count)"' |
    while read -r id n; do
        unit="tabs"
        [[ $n == 1 ]] && unit=tab
        "$herdr" workspace report-metadata "$id" --source tab-count --token "tabs=$n $unit" >/dev/null
    done
