# Copyright (c) 2026, NVIDIA CORPORATION.  All rights reserved.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# Idempotent Cloud Agent bootstrap for a CPU-only NeMo Curator dev environment.
# Installs system build/runtime deps, uv, and the CPU dependency set (extras +
# test/dev/linting groups) into a locked .venv. GPU/CUDA extras are intentionally
# excluded because Cloud Agent VMs are CPU-only.

set -euo pipefail

# Pin uv to the version the repo standardizes on (see docker/Dockerfile, uv-pre-commit).
UV_VERSION="0.12.1"
# fasttext / mecab / nemo build C/C++ extensions against the system CPython 3.12,
# so the interpreter and its dev headers must match.
PYTHON_BIN="/usr/bin/python3.12"

SUDO=""
if [ "$(id -u)" -ne 0 ]; then
  if command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
  fi
fi

# System packages missing from the default base image:
#   python3.12-dev  -> Python.h for building fasttext and other C extensions
#   build-essential -> g++/libstdc++ headers for the same C++ extensions
#   ffmpeg          -> exercised by audio/video CPU stages and their tests
#   libmagic1       -> libmagic runtime used by python-magic
if command -v apt-get >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  $SUDO apt-get update -qq
  $SUDO apt-get install -y --no-install-recommends \
    build-essential \
    python3.12-dev \
    ffmpeg \
    libmagic1 \
    curl \
    git
fi

# Install uv if it is not already available on PATH.
if ! command -v uv >/dev/null 2>&1; then
  curl -LsSf "https://astral.sh/uv/${UV_VERSION}/install.sh" | sh
fi
# uv installs to ~/.local/bin, which is not always on PATH in non-interactive shells.
export PATH="${HOME}/.local/bin:${PATH}"

cd "$(dirname "$0")/.."

# CPU dependency set. Mirrors tests/L0_Unit_Test_CPU.sh so the local env matches CI,
# plus the dev and linting groups for interactive work (jupyter, pre-commit, ruff).
uv sync \
  --no-progress \
  --link-mode copy \
  --locked \
  --python "${PYTHON_BIN}" \
  --extra audio_cpu \
  --extra sdg_cpu \
  --extra text_cpu \
  --extra video_cpu \
  --extra lance \
  --extra cv2 \
  --group test \
  --group dev \
  --group linting

echo "NeMo Curator CPU dev environment ready. Activate with: source .venv/bin/activate"
