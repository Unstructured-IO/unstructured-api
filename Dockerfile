# syntax=docker/dockerfile:1
# Publish docker/system-deps.Dockerfile before updating this immutable reference.
ARG SYSTEM_DEPS_IMAGE=quay.io/unstructured-io/unstructured-api:system-deps-runtime-bootstrap-required@sha256:0000000000000000000000000000000000000000000000000000000000000000
FROM ${SYSTEM_DEPS_IMAGE}

# NB_USER and NB_UID support mybinder.org.
ARG NB_USER=notebook-user
ARG NB_UID=1000
ARG PIPELINE_PACKAGE
ARG PYTHON_VERSION="3.12"
ENV PYTHON=python${PYTHON_VERSION}

USER root
RUN addgroup --gid ${NB_UID} ${NB_USER} && \
    adduser --disabled-password --gecos "" --uid ${NB_UID} -G ${NB_USER} ${NB_USER}

ENV USER=${NB_USER}
ENV HOME=/home/${NB_USER}
COPY --chown=${NB_USER} scripts/initialize-libreoffice.sh ${HOME}/initialize-libreoffice.sh

USER ${NB_USER}
WORKDIR ${HOME}

# Initialize libreoffice config as non-root user (required for soffice to work properly)
# See: https://github.com/Unstructured-IO/unstructured/issues/3105
RUN ./initialize-libreoffice.sh && rm initialize-libreoffice.sh

ENV PYTHONPATH="${PYTHONPATH}:${HOME}"
ENV PATH="/home/${NB_USER}/.local/bin:${PATH}"
ENV TESSDATA_PREFIX=/usr/local/share/tessdata
ENV UV_COMPILE_BYTECODE=1
ENV UV_LINK_MODE=copy
ENV UV_PROJECT_ENVIRONMENT="${HOME}/.local"

COPY --chown=${NB_USER}:${NB_USER} pyproject.toml pyproject.toml
COPY --chown=${NB_USER}:${NB_USER} uv.lock uv.lock
RUN uv sync --no-dev --no-install-project --locked

RUN ${PYTHON} -c "from unstructured.nlp.tokenize import _load_spacy_model; _load_spacy_model()" && \
    ${PYTHON} -c "from unstructured.partition.model_init import initialize; initialize()" && \
    ${PYTHON} -c "from unstructured_inference.models.tables import UnstructuredTableTransformerModel; model = UnstructuredTableTransformerModel(); model.initialize('microsoft/table-transformer-structure-recognition')"

# Replace PyPI opencv wheels (which bundle vulnerable ffmpeg 5.1.x with 14 CVEs)
# with a source-built opencv-contrib-python-headless wheel compiled with
# WITH_FFMPEG=OFF + ENABLE_CONTRIB=1 + ENABLE_HEADLESS=1.
#
# The contrib-headless variant is a strict superset of the cv2 API exposed by
# opencv-python, opencv-python-headless, and opencv-contrib-python, so a
# single wheel can replace any of them. Because the wheel's metadata name
# only matches opencv-contrib-python-headless, any other variant has to be
# uninstalled first - `uv pip install --reinstall-package` would silently
# no-op for the non-matching names. We uninstall each variant individually
# with `|| true` to tolerate variants that aren't present (our lockfile
# currently only resolves opencv-python, but this stays robust if transitive
# deps change).
#
# See: https://github.com/opencv/opencv-python/issues/1212
#
# Note: uv.lock resolves opencv packages to 4.13.0.92, but our wheel is pinned
# to 4.12.0.88 because 4.13.0.92 has no sdist on PyPI — the upstream
# Unstructured-IO/unstructured GHA workflow (build-opencv-wheels.yml)
# compiles from source and requires an sdist. Bump this when a newer version
# publishes an sdist.
ARG OPENCV_WHEEL_TAG=opencv-4.12.0.88
ARG OPENCV_WHEEL_VERSION=4.12.0.88
# SHA-256 hashes of the wheels published in the upstream
# Unstructured-IO/unstructured release. Update these when bumping
# OPENCV_WHEEL_VERSION.
ARG OPENCV_SHA256_aarch64=498fbb787dbfe7d6bc853ddad4ea1154e8fbefbfafd05aafb417f576e27850d5
ARG OPENCV_SHA256_x86_64=50545ffc1efabf06cd70894b65a7fbca56786f560f452bf67a42c1bbd7a85961
RUN ARCH=$(uname -m) && \
    WHEEL="opencv_contrib_python_headless-${OPENCV_WHEEL_VERSION}-cp312-cp312-linux_${ARCH}.whl" && \
    wget -q -O /tmp/"${WHEEL}" \
      "https://github.com/Unstructured-IO/unstructured/releases/download/${OPENCV_WHEEL_TAG}/${WHEEL}" && \
    EXPECTED=$(eval echo "\$OPENCV_SHA256_${ARCH}") && \
    echo "${EXPECTED}  /tmp/${WHEEL}" | sha256sum -c - && \
    for pkg in opencv-python opencv-python-headless opencv-contrib-python opencv-contrib-python-headless; do \
      uv pip uninstall "$pkg" 2>/dev/null || true; \
    done && \
    uv pip install --no-deps /tmp/"${WHEEL}" && \
    rm /tmp/"${WHEEL}" && \
    # `uv pip uninstall` only drops the package from site-packages; the wheel
    # cache under ~/.cache/uv still holds the extracted opencv-python archive
    # (including its bundled `.libs/libavcodec.so.59.*` + friends). Scanners
    # see those files and still flag the 14 ffmpeg CVEs even though nothing
    # links against them at runtime. Wipe the cache so the image layer no
    # longer contains the vulnerable libs. Safe because UV_LINK_MODE=copy
    # ensures installed files are independent copies, not cache hardlinks.
    uv cache clean

COPY --chown=${NB_USER}:${NB_USER} CHANGELOG.md CHANGELOG.md
COPY --chown=${NB_USER}:${NB_USER} logger_config.yaml logger_config.yaml
COPY --chown=${NB_USER}:${NB_USER} prepline_${PIPELINE_PACKAGE}/ prepline_${PIPELINE_PACKAGE}/
COPY --chown=${NB_USER}:${NB_USER} exploration-notebooks exploration-notebooks
COPY --chown=${NB_USER}:${NB_USER} scripts/app-start.sh scripts/app-start.sh

ENTRYPOINT ["scripts/app-start.sh"]
# Expose a default port of 8000. Note: The EXPOSE instruction does not actually publish the port,
# but some tooling will inspect containers and perform work contingent on networking support declared.

EXPOSE 8000
