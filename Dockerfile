FROM emscripten/emsdk:6.0.3 AS build-dawn

# emdawnwebgpu package matching the Dawn version used by llama.cpp (see llama.cpp/.github/workflows/build-wasm.yml)
ARG DAWN_TAG=v20260908.214631
RUN mkdir -p /build-dawn && cd /build-dawn && \
    curl -fsSL -o emdawn.zip "https://github.com/google/dawn/releases/download/${DAWN_TAG}/emdawnwebgpu_pkg-${DAWN_TAG}.zip" && \
    python3 -c "import zipfile; zipfile.ZipFile('emdawn.zip').extractall('.')" && \
    rm emdawn.zip

FROM emscripten/emsdk:6.0.3 AS build-dev

COPY --from=build-dawn /build-dawn /build-dawn
COPY . /work/
WORKDIR /work/
RUN make -j$(nproc) EMDAWNWEBGPU_DIR=/build-dawn/emdawnwebgpu_pkg

FROM scratch
COPY --from=build-dev /work/build/llmlet-mod.js /
COPY --from=build-dev /work/build/llmlet-mod.wasm /
