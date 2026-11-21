#!/usr/bin/env bash
# Mac: instala a ferramenta e faz ela ligar sozinha toda vez que você entra no Mac.
# Depois disso o ícone do Dock sempre abre direto, sem Terminal.
# Rode UMA vez:  bash iniciar-com-o-mac.command   (ou dois cliques, se o Mac deixar)
set -e

if [ "$(uname)" != "Darwin" ]; then echo "Este arquivo é só para Mac."; exit 1; fi

SRC="$(cd "$(dirname "$0")" && pwd)"
APP="$HOME/.lummie-dl/app"
LABEL="com.lummie.downloader"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG="$HOME/Library/Logs/lummie-downloader.log"
PORT=8765
USER_ID="$(id -u)"

# se já tem uma cópia rodando à mão (Terminal aberto), ela ocuparia a porta
launchctl bootout "gui/$USER_ID/$LABEL" >/dev/null 2>&1 || true
if curl -s -m 2 -o /dev/null "http://127.0.0.1:$PORT/"; then
  echo "A ferramenta já está rodando em outra janela do Terminal."
  echo "Feche essa janela (ou aperte Ctrl+C nela) e rode este arquivo de novo."
  exit 1
fi

echo "1/4  Copiando a ferramenta para $APP"
mkdir -p "$APP"
# limpa a cópia anterior (menos o ambiente já instalado) e copia a versão atual
find "$APP" -mindepth 1 -maxdepth 1 ! -name .venv -exec rm -rf {} +
tar -C "$SRC" --exclude=.venv --exclude=__pycache__ --exclude='*.egg-info' -cf - . | tar -C "$APP" -xf -

echo "2/4  Instalando os componentes (na primeira vez demora alguns minutos)"
bash "$APP/start.sh" --setup-only

echo "3/4  Configurando para ligar sozinho"
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
cat > "$PLIST" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$APP/.venv/bin/lummie-dl-web</string>
    <string>--no-browser</string>
  </array>
  <key>WorkingDirectory</key><string>$APP</string>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key><string>$APP/.venv/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
  </dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>10</integer>
  <key>StandardOutPath</key><string>$LOG</string>
  <key>StandardErrorPath</key><string>$LOG</string>
</dict>
</plist>
PLISTEOF
launchctl bootstrap "gui/$USER_ID" "$PLIST" 2>/dev/null || launchctl load -w "$PLIST"

echo "4/4  Conferindo se subiu"
OK=0
for _ in $(seq 1 40); do
  if curl -s -m 2 -o /dev/null "http://127.0.0.1:$PORT/"; then OK=1; break; fi
  sleep 1
done
if [ "$OK" = 1 ]; then
  echo
  echo "Pronto! A ferramenta agora liga sozinha com o Mac."
  echo "Endereço: http://127.0.0.1:$PORT"
  echo "Se o Mac perguntar sobre acesso à pasta Downloads, clique em Permitir."
  echo "Para desligar o início automático: bash desligar-inicio-automatico.command"
  open "http://127.0.0.1:$PORT/" || true
else
  echo
  echo "A ferramenta não subiu. Últimas linhas do registro ($LOG):"
  tail -n 25 "$LOG" 2>/dev/null || true
  exit 1
fi
