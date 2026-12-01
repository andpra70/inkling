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
CTX="${INKLING_CTX:-2048}"
GPU_LAYERS="${INKLING_GPU_LAYERS:-}"
HOST="${INKLING_HOST:-127.0.0.1}"
PORT="${INKLING_PORT:-8080}"
SPECULATIVE="${INKLING_SPECULATIVE:-1}"
VISION="${INKLING_VISION:-1}"
MODEL_DIR="$ROOT_DIR/models/Inkling-2-Mini-GGUF"
SERVER="$ROOT_DIR/runtime/llama.cpp/llama-server"
MODEL="$MODEL_DIR/Inkling-2-Mini-${QUANT}.gguf"

if [[ ! -x "$SERVER" ]]; then
  echo "Runtime mancante: $SERVER. Esegui ./setup.sh" >&2
  exit 1
fi
if [[ ! -s "$MODEL" ]]; then
  echo "Modello mancante o download incompleto: $MODEL" >&2
  echo "Controlla INKLING_QUANT in .env e poi esegui ./setup.sh." >&2
  exit 1
fi
if ! command -v nvidia-smi >/dev/null 2>&1; then
  echo "nvidia-smi non trovato: installa i driver NVIDIA prima di avviare il runtime CUDA." >&2
  exit 1
fi
if ! nvidia-smi >/dev/null 2>&1; then
  echo "La GPU è configurata ma il driver NVIDIA non risponde. Esegui nvidia-smi per i dettagli; llama.cpp CUDA non può partire finché il driver non funziona." >&2
  exit 1
fi
if ! [[ "$CTX" =~ ^[0-9]+$ ]] || ! [[ "$PORT" =~ ^[0-9]+$ ]] || { [[ -n "$GPU_LAYERS" ]] && ! [[ "$GPU_LAYERS" =~ ^[0-9]+$ ]]; }; then
  echo "INKLING_CTX, INKLING_PORT e INKLING_GPU_LAYERS (se impostato) devono essere numeri interi." >&2
  exit 2
fi

if [[ "$SPECULATIVE" == "1" && ! -s "$MODEL_DIR/dspark-Inkling-2-Mini-Q8_0.gguf" ]]; then
  echo "Drafter DSpark mancante o incompleto. Ripeti ./setup.sh oppure imposta INKLING_SPECULATIVE=0 in .env." >&2
  exit 1
fi
if [[ "$VISION" == "1" && ! -s "$MODEL_DIR/mmproj-F16.gguf" ]]; then
  echo "Projector vision mancante o incompleto. Ripeti ./setup.sh oppure imposta INKLING_VISION=0 in .env." >&2
  exit 1
fi

ARGS=(--model "$MODEL" --ctx-size "$CTX" --context-shift --fit on --no-mmproj-offload
      --temp 1.0 --top-p 1.0 --top-k 0 --min-p 0.0
      --host "$HOST" --port "$PORT")
if [[ -n "$GPU_LAYERS" ]]; then ARGS+=(--n-gpu-layers "$GPU_LAYERS"); fi

if [[ "$VISION" == "1" ]]; then
  ARGS+=(--mmproj "$MODEL_DIR/mmproj-F16.gguf")
fi

if [[ "$SPECULATIVE" == "1" ]]; then
  DRAFTER="$MODEL_DIR/dspark-Inkling-2-Mini-Q8_0.gguf"
  ARGS+=(--model-draft "$DRAFTER" --spec-type draft-dspark --spec-draft-n-max 2 --n-gpu-layers-draft 99)
fi

echo "Avvio Inkling 2 Mini su http://${HOST}:${PORT} (quant ${QUANT}, contesto ${CTX}, offload GPU automatico)"
exec "$SERVER" "${ARGS[@]}"
