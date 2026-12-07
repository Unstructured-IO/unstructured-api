# Pinned document-processing environment

`system-deps.Dockerfile` builds a `runtime` target with the product's existing
Wolfi package set and Pandoc, and a `ci` target that adds Docker CLI, make, curl
and jq. The product uses the runtime digest; both CI test jobs use the CI digest.
The publisher builds CI from the exact runtime digest it just published and
constrains installed runtime packages against upgrades. The product does not install APKs. Pulling the
published base by digest preserves every installed package and OCR data file,
including transitive dependencies, even when Wolfi removes the source APKs.
The installed package inventory is `/usr/local/share/system-deps/packages.txt`.

Wolfi's public APK repository [retains non-latest versions for six months](https://github.com/wolfi-dev/.github/blob/main/profile/README.md).
Keep published `system-deps-*` tags in Quay permanently; do not apply an expiration
policy to them. Confirm that these tags are anonymously pullable, as fork CI
uses no registry credentials.

## Initial publication

Merge [the publisher PR](https://github.com/Unstructured-IO/unstructured-api/pull/603)
first. Its push to `main` automatically publishes the multiarchitecture base
using the existing Quay robot secrets. Copy the paired immutable references from
the **Publish system dependencies** workflow's job summary: the runtime reference
into the product's `SYSTEM_DEPS_IMAGE` default, and the CI reference into both
`container.image` values in CI. Then push
the consumer PR after retargeting it to `main`. No local registry credentials
are needed.

The bootstrap references intentionally fail `scripts/check-system-deps.sh`
until that public digest is available. Do not merge the bootstrap references.

## Deliberate upgrades

Update the Wolfi base digest, explicit APK versions, uv digest, tessdata and
configuration commits, or Pandoc release in `system-deps.Dockerfile`. Publishing
is restricted to `main` pushes affecting this definition or the publisher
workflow, and manual runs on `main`. It uses the same Quay robot secrets as the
product publisher. Its summary records both new multiarchitecture digest references. Tags include
the source commit, run ID and attempt to identify one publication pair.

Update the product's runtime reference and both CI references together in an
upgrade PR. `check-system-deps.sh` requires digest references with the matching
source commit, publish run ID and attempt; it rejects mixed publication pairs. Run unit and Docker smoke tests before merging an upgrade; review
any document-output differences rather than regenerating expectations blindly.
If source APKs have expired, select and test new available package versions when
publishing the next upgrade; existing digest consumers continue to work.

Ordinary PRs pull the published CI image and build only the product image from
the published runtime image. The
product's Python/model layers use the GitHub Actions build cache. No image is
pushed and no registry secret is required during PR CI. Test Python environments
are isolated from the shipped environment, and Python downloads are disabled so
uv must use the Python interpreter provided by the base.
