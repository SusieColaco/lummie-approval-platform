#!/usr/bin/env bash
# Mac: desfaz o início automático (a ferramenta deixa de ligar sozinha com o Mac).
LABEL="com.lummie.downloader"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
launchctl bootout "gui/$(id -u)/$LABEL" >/dev/null 2>&1 || launchctl unload "$PLIST" >/dev/null 2>&1 || true
rm -f "$PLIST"
echo "Início automático desligado. Os arquivos continuam em ~/.lummie-dl/app (pode apagar essa pasta se quiser)."
