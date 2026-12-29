#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

repo_root="$(git rev-parse --show-toplevel)"
export PYTHONPATH="${repo_root}/Robot-Framework${PYTHONPATH:+:$PYTHONPATH}"

if ! command -v robocop >/dev/null 2>&1; then
    echo "WARNING: Robocop is not installed or not on PATH; cannot check Robot Framework files." >&2
    echo "Enter the repository devshell with 'nix develop' to use 'robocop-check' and 'robocop-fix'." >&2
    exit 1
fi

if (($# == 0)); then
    mapfile -d '' -t staged_files < <(
        git diff --cached --name-only --diff-filter=ACMR -z -- '*.robot' '*.resource'
    )
    if ((${#staged_files[@]} == 0)); then
        exit 0
    fi
    set -- "${staged_files[@]}"
fi

failed=0
robocop format --check "$@" || failed=1
robocop check "$@" || failed=1

if ((failed)); then
    echo >&2
    echo "In 'nix develop', run 'robocop-check' to preview changes across Robot-Framework." >&2
    echo "Run 'robocop-fix' to apply available fixes." >&2
    echo "Review and stage the changed files, then retry the commit." >&2
    exit 1
fi
