# syntax=docker/dockerfile:1
ARG RUNTIME_IMAGE=runtime
FROM cgr.dev/chainguard/wolfi-base@sha256:cc7d4006ee760d035bbfb8475cabbed324d2ee400bfce8972742a318608d31fd AS runtime

COPY --from=ghcr.io/astral-sh/uv:0.13.4@sha256:9f130421e930bfbdc563c00740466603f8723158e90297d07957c2294640262b /uv /usr/local/bin/uv

# APKs are installed only when publishing a new base. Consumers pull its digest,
# so removal of old versions from Wolfi does not affect product or CI rebuilds.
RUN apk add --no-cache \
      libxml2=2.15.0-r0 python-3.12=3.12.16-r3 python-3.12-base=3.12.16-r3 \
      glib=2.91.0-r0 mesa-gl=26.3.1-r1 mesa-libgallium=26.3.1-r1 \
      cmake=4.5.1-r0 bash=5.3-r15 coreutils=9.12-r8 libmagic=5.48-r5 \
      wget=1.25.0-r21 git=2.56.1-r4 openjpeg=2.5.4-r4 \
      poppler=26.12.0-r0 poppler-utils=26.12.0-r0 poppler-glib=26.12.0-r0 \
      libreoffice-26.8=26.8.3.1-r0 tesseract=5.5.2-r8 \
      font-ubuntu=1.001-r2 fontconfig=2.18.4-r0 && \
    ln -sf /usr/bin/python3.12 /usr/bin/python3 && \
    ln -sf /usr/bin/python3.12 /usr/bin/python && \
    ln -sf /usr/lib/libreoffice/program/soffice.bin /usr/bin/libreoffice && \
    ln -sf /usr/lib/libreoffice/program/soffice.bin /usr/bin/soffice && \
    chmod +x /usr/lib/libreoffice/program/soffice.bin && \
    fc-cache -f && \
    mkdir -p /usr/local/share/system-deps && \
    apk info -v | sort > /usr/local/share/system-deps/packages.txt

ARG TESSDATA_COMMIT=ced78752cc61322fb554c280d13360b35b8684e4
ARG TESSCONFIGS_COMMIT=3decf1c8252ba6dbeef0bf908f4b0aab7f18d113
RUN mkdir -p /usr/local/share/tessdata /tmp/tessdata /tmp/tessconfigs && \
    wget --timeout=300 --tries=3 -O /tmp/tessdata.tar.gz \
      https://codeload.github.com/tesseract-ocr/tessdata/tar.gz/${TESSDATA_COMMIT} && \
    tar -xzf /tmp/tessdata.tar.gz --strip-components=1 -C /tmp/tessdata && \
    cp /tmp/tessdata/*.traineddata /usr/local/share/tessdata && \
    wget --timeout=300 --tries=3 -O /tmp/tessconfigs.tar.gz \
      https://codeload.github.com/tesseract-ocr/tessconfigs/tar.gz/${TESSCONFIGS_COMMIT} && \
    tar -xzf /tmp/tessconfigs.tar.gz --strip-components=1 -C /tmp/tessconfigs && \
    cp -r /tmp/tessconfigs/configs /tmp/tessconfigs/tessconfigs /usr/local/share/tessdata/ && \
    rm -rf /tmp/tessdata* /tmp/tessconfigs*

ARG PANDOC_VERSION=3.9
RUN ARCH=$(uname -m) && \
    if [ "$ARCH" = "x86_64" ]; then PANDOC_ARCH=amd64; else PANDOC_ARCH=arm64; fi && \
    wget -q "https://github.com/jgm/pandoc/releases/download/${PANDOC_VERSION}/pandoc-${PANDOC_VERSION}-linux-${PANDOC_ARCH}.tar.gz" -O /tmp/pandoc.tar.gz && \
    tar -xzf /tmp/pandoc.tar.gz -C /tmp && \
    cp /tmp/pandoc-${PANDOC_VERSION}/bin/pandoc /usr/local/bin/ && \
    rm -rf /tmp/pandoc*

ENV TESSDATA_PREFIX=/usr/local/share/tessdata \
    UV_PYTHON_DOWNLOADS=never \
    UV_LINK_MODE=copy

# The published CI target extends the exact published runtime digest.
FROM ${RUNTIME_IMAGE} AS ci
ARG RUNTIME_IMAGE
LABEL io.unstructured.system-deps.runtime="${RUNTIME_IMAGE}"
# Constrain every runtime package so CI tools cannot upgrade its dependencies.
RUN set -- && \
    while IFS=: read -r key value; do \
      case "$key" in \
        P) package=$value ;; \
        V) set -- "$@" "${package}=${value}" ;; \
      esac; \
    done < /lib/apk/db/installed && \
    apk add --no-cache "$@" docker-cli=29.10.1-r0 make=4.4.1-r16 \
      curl=8.23.0-r5 jq=1.8.2-r5 && \
    apk info -v | sort > /usr/local/share/system-deps/packages.txt
