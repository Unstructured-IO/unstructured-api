#!/usr/bin/env bash
set -euo pipefail

image=$(sed -n 's/^ARG SYSTEM_DEPS_IMAGE=//p' Dockerfile)
if [[ ! "$image" =~ ^quay\.io/unstructured-io/unstructured-api(@sha256:|:[^@]+@sha256:)[a-f0-9]{64}$ ]] || [[ "$image" == *bootstrap-required* ]]; then
    echo 'Pin the public digest from the system-dependency publish workflow summary before enabling CI.' >&2
    exit 1
fi
if [[ $(grep -Fc "image: $image" .github/workflows/ci.yml) != 2 ]]; then
    echo 'Both CI test jobs must use the same system-dependency digest as Dockerfile.' >&2
    exit 1
fi
