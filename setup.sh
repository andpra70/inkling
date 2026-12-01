#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi

QUANT="${INKLING_QUANT:-UD-Q4_K_XL}"
VISION="${INKLING_VISION:-1}"
RELEASE="b12649-mix-c7059d6"
RUNTIME_DIR="$ROOT_DIR/runtime/llama.cpp"
MODEL_DIR="$ROOT_DIR/models/Inkling-2-Mini-GGUF"
ARCHIVE="$ROOT_DIR/runtime/llama-linux-cuda12.tar.gz"
BASE_URL="https://github.com/unslothai/llama.cpp/releases/download/${RELEASE}"

case "$QUANT" in
  UD-IQ1_S|UD-IQ1_M|UD-IQ2_XXS|UD-Q2_K_XL|UD-IQ3_XXS|UD-Q3_K_XL|UD-IQ4_XS|UD-Q4_K_M|UD-Q4_K_XL|UD-Q8_K_XL) ;;
  *) echo "Quant non riconosciuto: $QUANT" >&2; exit 2 ;;
esac

command -v curl >/dev/null || { echo "Installa curl." >&2; exit 1; }
command -v tar >/dev/null || { echo "Installa tar." >&2; exit 1; }
command -v python3 >/dev/null || { echo "Installa Python 3." >&2; exit 1; }
command -v nvidia-smi >/dev/null || { echo "nvidia-smi non trovato. Installa i driver NVIDIA e verifica la GPU." >&2; exit 1; }
if ! nvidia-smi >/dev/null 2>&1; then
  echo "nvidia-smi non riesce a comunicare con il driver NVIDIA." >&2
  echo "Controlla il driver con: nvidia-smi" >&2
  exit 1
fi

mkdir -p "$ROOT_DIR/runtime" "$MODEL_DIR"

if [[ ! -x "$RUNTIME_DIR/llama-server" ]]; then
  echo "Scarico Unsloth llama.cpp ${RELEASE} (CUDA 12)..."
  curl -fL --retry 3 "$BASE_URL/app-${RELEASE}-linux-x64-cuda12-portable.tar.gz" -o "$ARCHIVE"
  mkdir -p "$RUNTIME_DIR"
  tar -xzf "$ARCHIVE" -C "$RUNTIME_DIR"
  rm -f "$ARCHIVE"
fi

VENV_DIR="$ROOT_DIR/.venv"
if [[ ! -x "$VENV_DIR/bin/python" ]]; then
  echo "Creo un ambiente Python locale..."
  if ! python3 -m venv "$VENV_DIR"; then
    echo "Non è possibile creare l'ambiente Python. Installa python3-venv (su Debian/Ubuntu: sudo apt install python3-venv) e ripeti ./setup.sh." >&2
    exit 1
  fi
fi

HF="$VENV_DIR/bin/hf"
if [[ ! -x "$HF" ]] || ! "$VENV_DIR/bin/python" -c 'import huggingface_hub' >/dev/null 2>&1; then
  echo "Installo huggingface_hub nell'ambiente locale del progetto..."
  "$VENV_DIR/bin/python" -m pip install --upgrade pip huggingface_hub
fi

FILES=("Inkling-2-Mini-${QUANT}.gguf" "dspark-Inkling-2-Mini-Q8_0.gguf")
if [[ "$VISION" == "1" ]]; then FILES+=("mmproj-F16.gguf"); fi

echo "Scarico i file modello (${QUANT})..."
"$HF" download unsloth/Inkling-2-Mini-GGUF "${FILES[@]}" --local-dir "$MODEL_DIR"

for file in "${FILES[@]}"; do
  if [[ ! -s "$MODEL_DIR/$file" ]]; then
    echo "Download incompleto: manca $MODEL_DIR/$file. Controlla rete e spazio disco, poi ripeti ./setup.sh." >&2
    exit 1
  fi
done

echo "Setup completato. Avvia il modello con ./start.sh"
