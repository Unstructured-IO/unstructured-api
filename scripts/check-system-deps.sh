#!/usr/bin/env bash
set -euo pipefail

runtime_image=$(sed -n 's/^ARG SYSTEM_DEPS_IMAGE=//p' Dockerfile)
ci_image=$(sed -n 's/^[[:space:]]*image: //p' .github/workflows/ci.yml | sort -u)
runtime_pattern='^quay\.io/unstructured-io/unstructured-api:system-deps-runtime-([a-f0-9]{40}-[0-9]+-[0-9]+)@sha256:[a-f0-9]{64}$'
ci_pattern='^quay\.io/unstructured-io/unstructured-api:system-deps-ci-([a-f0-9]{40}-[0-9]+-[0-9]+)@sha256:[a-f0-9]{64}$'

if [[ ! "$runtime_image" =~ $runtime_pattern ]]; then
    echo 'Pin the runtime digest reference from the system-dependency publish workflow summary.' >&2
    exit 1
fi
runtime_publication=${BASH_REMATCH[1]}
if [[ ! "$ci_image" =~ $ci_pattern ]]; then
    echo 'Pin both CI jobs to the CI digest reference from the publish workflow summary.' >&2
    exit 1
fi
ci_publication=${BASH_REMATCH[1]}
if [[ "$runtime_publication" != "$ci_publication" ]] || [[ $(grep -Fc "image: $ci_image" .github/workflows/ci.yml) != 2 ]]; then
    echo 'The product runtime and both CI images must come from the same publish run and attempt.' >&2
    exit 1
fi
