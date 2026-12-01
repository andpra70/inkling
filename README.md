# Inkling 2 Mini su RTX 3060

Applicazione locale per Linux con Unsloth `llama.cpp`, ottimizzata per avviare Inkling 2 Mini su una NVIDIA RTX 3060 da 12 GB. Il server offre la UI web di `llama.cpp` e un endpoint compatibile OpenAI.

## Requisiti

- Linux x86_64, driver NVIDIA funzionante (`nvidia-smi` disponibile).
- Almeno 32 GB di RAM di sistema consigliati per il quant 4-bit con offload CPU; 24 GB possono bastare con meno contesto e senza altre applicazioni pesanti.
- Spazio libero per il modello: circa 18 GB per i pesi 4-bit; altri file sono scaricati per visione e decoding speculativo.
- `curl`, `tar`, `python3` e `python3-venv`.

La RTX 3060 non ha VRAM sufficiente a contenere da sola il modello consigliato: il runtime divide il carico tra GPU e RAM. Per il 4-bit Unsloth dichiara una richiesta complessiva di 17–18 GB, prima del margine per cache KV, contesto e sistema. Se il PC ha meno memoria disponibile, imposta `INKLING_QUANT=UD-IQ3_XXS` (circa 11,66 GB di pesi) o `UD-Q2_K_XL` (circa 9,14 GB).

## Avvio rapido

```bash
./setup.sh
./start.sh
```

Al primo avvio, `setup.sh` scarica il build CUDA portabile di Unsloth `llama.cpp` e i file del modello. Poi apri <http://127.0.0.1:8080>.

Per fermare il server premi `Ctrl+C`. Per personalizzare le impostazioni, copia `.env.example` in `.env` prima di eseguire `setup.sh`.

## Configurazione

| Variabile | Default | Descrizione |
| --- | --- | --- |
| `INKLING_QUANT` | `UD-Q4_K_XL` | Quant GGUF: qualità 4-bit raccomandata da Unsloth. |
| `INKLING_CTX` | `2048` | Finestra di contesto iniziale. Il context shift è attivo: la generazione può proseguire oltre questa finestra facendo scorrere il contesto. |
| `INKLING_GPU_LAYERS` | automatico | Con `--fit on`, il runtime sceglie l'offload in base alla memoria libera. Impostalo solo per forzare un numero massimo di layer (per esempio `20`). |
| `INKLING_HOST` | `127.0.0.1` | Indirizzo di ascolto. Mantieni il valore locale salvo necessità di accesso da altri dispositivi. |
| `INKLING_PORT` | `8080` | Porta della UI e dell'API. |
| `INKLING_SPECULATIVE` | `1` | Abilita il drafter DSpark Q8_0 per il decoding speculativo. Imposta `0` se vuoi ridurre l'uso di memoria. |

Le impostazioni di generazione seguono la guida Unsloth: temperatura `1.0`, top-p `1.0`, top-k `0`, min-p `0.0`.

## API locale

Oltre alla UI, il server espone API compatibili OpenAI su `http://127.0.0.1:8080/v1`. Esempio:

```bash
curl http://127.0.0.1:8080/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"inkling-2-mini","messages":[{"role":"user","content":"Ciao!"}],"max_tokens":256}'
```

## Note

- Il modello è distribuito con licenza Apache 2.0. I file scaricati sono conservati in `models/` e il runtime in `runtime/`.
- Il primo download richiede una connessione internet. I successivi avvii sono locali.
- Il projector vision resta in RAM (`--mmproj-offload off`) per non riservare altri 639 MB sulla RTX 3060. Le prestazioni dipendono da RAM, CPU, velocità del disco e versione/driver NVIDIA. Se il server segnala ancora memoria insufficiente, prova `INKLING_CTX=1024`, chiudi altri programmi che usano la GPU e lascia l'offload automatico; se serve, scegli una quantizzazione inferiore.
- `--context-shift` permette alla generazione di continuare quando riempie la finestra: per fare spazio, il server scarta parte del contesto più vecchio. Non conserva una cronologia infinita; per mantenere più ragionamento disponibile aumenta `INKLING_CTX`, compatibilmente con la memoria.
- Per vision, lo script include il projector F16. Se vuoi ridurre il download e usare solo testo, imposta `INKLING_VISION=0` prima di `setup.sh`.

## Riferimenti

- [Guida Unsloth: Inkling 2 Mini](https://unsloth.ai/docs/models/inkling-2-mini)
- [GGUF ufficiali Unsloth su Hugging Face](https://huggingface.co/unsloth/Inkling-2-Mini-GGUF)
- [Release Unsloth llama.cpp b12649-mix-c7059d6](https://github.com/unslothai/llama.cpp/releases/tag/b12649-mix-c7059d6)
# inkling
