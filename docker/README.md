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

The bootstrap references intentionally fail `scripts/check-system-deps.sh` until
a real public digest is available. Repository Actions secrets cannot be read
locally. An operator with write access to the existing
`quay.io/unstructured-io/unstructured-api` repository must run this once from the
PR checkout (no workflow dispatch is needed):

```bash
docker login quay.io
docker buildx create --use --name api-system-deps
# Docker Desktop provides emulation; Linux builders need binfmt/QEMU for arm64.
docker buildx build --platform linux/amd64,linux/arm64 \
  --file docker/system-deps.Dockerfile \
  --tag "quay.io/unstructured-io/unstructured-api:system-deps-$(git rev-parse HEAD)" \
  --metadata-file /tmp/api-system-deps-metadata.json --push .
python3 - <<'PY'
import json
from pathlib import Path

metadata = json.loads(Path('/tmp/api-system-deps-metadata.json').read_text())
ref = 'quay.io/unstructured-io/unstructured-api@' + metadata['containerimage.digest']
old = ('quay.io/unstructured-io/unstructured-api:system-deps-bootstrap-required@sha256:'
       + '0' * 64)
for name in ('Dockerfile', '.github/workflows/ci.yml'):
    path = Path(name)
    path.write_text(path.read_text().replace(old, ref))
print(ref)
PY
./scripts/check-system-deps.sh
```

Confirm an anonymous pull of the printed reference, commit the two reference
updates, and push the branch. CI then runs automatically. Do not merge the
bootstrap references.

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
