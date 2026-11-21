#!/usr/bin/env bash
# Instala (na primeira vez), atualiza e abre a interface web do LUMMIE Media Downloader.
# Use --lan para o modo celular (aceita aparelhos da mesma rede Wi-Fi).
set -e
cd "$(dirname "$0")"

# --setup-only: instala e atualiza tudo, mas não abre a ferramenta (usado pelo instalador de início automático)
SETUP_ONLY=0
if [ "${1:-}" = "--setup-only" ]; then SETUP_ONLY=1; shift; fi

# Mac: o Terminal aberto por duplo clique às vezes não enxerga as pastas do Homebrew
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

# escolhe um Python 3.10 ou mais novo (o python3 antigo que vem no Mac é 3.9 e não serve)
PY=""
for candidate in python3.13 python3.12 python3.11 python3.10 python3; do
  if command -v "$candidate" >/dev/null 2>&1 && "$candidate" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)'; then
    PY="$candidate"; break
  fi
done
if [ -z "$PY" ]; then
  echo "Não encontrei o Python 3.10 ou mais novo."
  echo "Mac: brew install python   |   Ubuntu: sudo apt install python3 python3-venv"
  exit 1
fi

if ! command -v ffmpeg >/dev/null; then
  echo "ffmpeg não encontrado. Mac: brew install ffmpeg | Ubuntu: sudo apt install ffmpeg"; exit 1
fi

# refaz o ambiente se foi criado com um Python antigo
if [ -d .venv ] && ! .venv/bin/python -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' 2>/dev/null; then
  echo "Recriando o ambiente com um Python mais novo..."; rm -rf .venv
fi
if [ ! -d .venv ]; then
  "$PY" -m venv .venv || { echo "Não consegui criar o ambiente. Ubuntu: sudo apt install python3-venv"; exit 1; }
fi
. .venv/bin/activate

echo "Instalando e atualizando os componentes (pode demorar na primeira vez)..."
pip install -q -e ".[transcribe]"
# as plataformas mudam toda hora: manter o yt-dlp em dia evita a maioria dos "parou de funcionar"
pip install -q -U "yt-dlp[default,deno]" || echo "Aviso: não consegui atualizar o yt-dlp (sem internet?). Seguindo com o que está instalado."

# mostra no terminal só se algo estiver errado
lummie-dl --doctor --brief || true

if [ "$SETUP_ONLY" = 1 ]; then
  echo "Instalação pronta."
  exit 0
fi

# no Mac, impede o computador de suspender enquanto a ferramenta está aberta
if command -v caffeinate >/dev/null; then
  exec caffeinate -i lummie-dl-web "$@"
fi
exec lummie-dl-web "$@"
