#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="${BUILD_DIR:-${SCRIPT_DIR}/build}"

: "${CUDA_PATH:=/usr/local/cuda}"
: "${CUDA_ROOT:=${CUDA_PATH}}"
: "${MACA_PATH:=/opt/maca}"
: "${CUCC_PATH:=${MACA_PATH}/tools/cu-bridge}"
: "${MACA_CLANG_PATH:=${MACA_PATH}/mxgpu_llvm/bin}"

export CUDA_PATH
export CUDA_ROOT
export CUCC_PATH
export MACA_PATH
export MACA_CLANG_PATH
export PATH="${CUDA_PATH}/bin:${MACA_CLANG_PATH}:${MACA_PATH}/bin:${CUCC_PATH}/tools:${CUCC_PATH}/bin:${PATH}"
export LD_LIBRARY_PATH="${MACA_PATH}/lib:${MACA_CLANG_PATH%/bin}/lib:${LD_LIBRARY_PATH:-}"
export CMAKE_CUDA_COMPILER_TOOLKIT_ROOT="${MACA_PATH}"

CUDA_COMPILER="${MMSEQS_CUDA_COMPILER:-cucc}"
if ! command -v "${CUDA_COMPILER}" >/dev/null 2>&1; then
    if command -v mxcc >/dev/null 2>&1; then
        CUDA_COMPILER="mxcc"
    else
        echo "Error: neither '${MMSEQS_CUDA_COMPILER:-cucc}' nor 'mxcc' found in PATH." >&2
        exit 1
    fi
fi

IMPLICIT_LINK_DIRS="${MACA_PATH}/lib"
if [ -d "${MACA_PATH}/lib64" ]; then
    IMPLICIT_LINK_DIRS="${IMPLICIT_LINK_DIRS};${MACA_PATH}/lib64"
fi

mkdir -p "${BUILD_DIR}"
cd "${BUILD_DIR}"

cmake \
  -DCMAKE_BUILD_TYPE=RELEASE \
  -DCMAKE_INSTALL_PREFIX=. \
  -DENABLE_CUDA=1 \
  -DCMAKE_CUDA_COMPILER="${CUDA_COMPILER}" \
  -DCMAKE_CUDA_ARCHITECTURES=OFF \
  -DCMAKE_CUDA_IMPLICIT_LINK_DIRECTORIES="${IMPLICIT_LINK_DIRS}" \
  -DCUDA_TOOLKIT_ROOT_DIR="${MACA_PATH}" \
  -DCMAKE_CUDA_COMPILER_WORKS=1 \
  -DCMAKE_CUDA_COMPILER_TOOLKIT_ROOT="${MACA_PATH}" \
  -DCMAKE_CUDA_ABI_COMPILED=ON \
  -DCUDAToolkit_INCLUDE_DIR="${MACA_PATH}/include;${CUCC_PATH}/include" \
  -DCUDAToolkit_ROOT="${MACA_PATH}" \
  -D_CMAKE_CUDA_WHOLE_FLAG="" \
  -D_CMAKE_CUDA_RDC_FLAG="" \
  -DCMAKE_CUDA_COMPILE_OBJECT='<CMAKE_CUDA_COMPILER> <DEFINES> <INCLUDES> <FLAGS> -c <SOURCE> -o <OBJECT>' \
  -DCMAKE_CUDA_FLAGS="-I${CUCC_PATH}/include -I${MACA_PATH}/include/mcr -I${MACA_PATH}/include -std=c++17" \
  -DCMAKE_CXX_FLAGS="-I${CUCC_PATH}/include -I${MACA_PATH}/include/mcr -I${MACA_PATH}/include -std=c++17" \
  -DCMAKE_EXE_LINKER_FLAGS="" \
  -DCMAKE_CXX_STANDARD=17 \
  "${SCRIPT_DIR}"
