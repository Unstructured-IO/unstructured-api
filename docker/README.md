# Pinned document-processing environment

`system-deps.Dockerfile` builds the Wolfi environment shared by the product
Dockerfile and both CI test jobs. The product does not install APKs. Pulling the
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
using the existing Quay robot secrets. Copy the immutable image reference from
the **Publish system dependencies** workflow's job summary into the product's
`SYSTEM_DEPS_IMAGE` default and both `container.image` references in CI, then push
the consumer PR after retargeting it to `main`. No local registry credentials
are needed.

The bootstrap references intentionally fail `scripts/check-system-deps.sh`
until that public digest is available. Do not merge the bootstrap references.

## Deliberate upgrades

Update the Wolfi base digest, explicit APK versions, uv digest, tessdata and
configuration commits, or Pandoc release in `system-deps.Dockerfile`. Publishing
is restricted to `main` pushes affecting this definition or the publisher
workflow, and manual runs on `main`. It uses the same Quay robot secrets as the
product publisher. Its summary records the new multiarchitecture digest.

Update the product's `SYSTEM_DEPS_IMAGE` default and both `container.image`
references in CI together in a follow-up upgrade PR. `check-system-deps.sh`
rejects drift. Run unit and Docker smoke tests before merging an upgrade; review
any document-output differences rather than regenerating expectations blindly.
If source APKs have expired, select and test new available package versions when
publishing the next upgrade; existing digest consumers continue to work.

Ordinary PRs pull the shared base twice and build only the product image. The
product's Python/model layers use the GitHub Actions build cache. No image is
pushed and no registry secret is required during PR CI. Test Python environments
are isolated from the shipped environment, and Python downloads are disabled so
uv must use the Python interpreter provided by the base.
