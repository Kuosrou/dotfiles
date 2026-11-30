#!/usr/bin/env bash

set -uo pipefail

# ---------------------------------------------------------------------------
# 1) KDE Connect
# ---------------------------------------------------------------------------
instalar_kdeconnect() {
  echo "==> Instalando paquetes de KDE Connect"
  sudo pacman -S --needed --noconfirm kdeconnect sshfs dolphin kio-extras

  echo "==> Abriendo puertos de KDE Connect en ufw"
  if command -v ufw >/dev/null 2>&1; then
    sudo ufw allow 1714:1764/tcp
    sudo ufw allow 1714:1764/udp
    sudo ufw reload
  else
    echo "ufw no está instalado, se omite."
  fi

  echo "==> Reiniciando KDE Connect"
  killall kdeconnectd 2>/dev/null || true

  echo "KDE Connect listo."
}

# ---------------------------------------------------------------------------
# 2) Zsh y herramientas
# ---------------------------------------------------------------------------
instalar_zsh() {
  # Carpeta donde está este script (el repo clonado)
  local DOTFILES
  DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  local BACKUP_DIR
  BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"

  cd "$DOTFILES"

  # Mueve a backup lo que ya exista en destino
  backup() {
    local target="$1"
    if [[ -e "$target" || -L "$target" ]]; then
      mkdir -p "$BACKUP_DIR"
      mv "$target" "$BACKUP_DIR/"
      echo "  backup: $target -> $BACKUP_DIR/"
    fi
  }

  echo "==> Instalando requisitos de zsh"
  sudo pacman -S --needed zsh git neovim fzf fd bat eza zoxide starship yazi fastfetch wl-clipboard
  sudo pacman -S --needed ttf-jetbrains-mono-nerd

  echo "==> Copiando archivos de zsh"
  local f
  for f in .zshenv .zshrc; do
    backup "$HOME/$f"
    cp "$f" "$HOME/"
  done

  echo "==> Copiando configuración de las herramientas"
  mkdir -p "$HOME/.config"
  local item
  for item in .config/starship.toml .config/fastfetch .config/yazi; do
    backup "$HOME/$item"
    cp -r "$item" "$HOME/.config/"
  done

  echo "==> Cambiando la shell a zsh"
  chsh -s "$(which zsh)"

  echo
  echo "Zsh listo. Reinicia sesión."
  [[ -d "$BACKUP_DIR" ]] && echo "Backups en: $BACKUP_DIR"
  return 0
}

# ---------------------------------------------------------------------------
# 3) Apps por defecto
# ---------------------------------------------------------------------------
instalar_apps_defecto() {
  echo "==> Instalando paquetes necesarios"
  sudo pacman -S --needed --noconfirm \
    archlinux-xdg-menu shared-mime-info kde-cli-tools xdg-utils \
    dolphin kio-extras gwenview mpv firefox kimageformats libavif

  local DOLPHIN="org.kde.dolphin.desktop"
  local GWENVIEW="org.kde.gwenview.desktop"
  local MPV="mpv.desktop"
  local FIREFOX="firefox.desktop"

  echo "==> Carpetas -> Dolphin"
  xdg-mime default "$DOLPHIN" inode/directory

  echo "==> Imágenes (todos los formatos) -> Gwenview"
  local m
  for m in $(grep '^image/' /usr/share/mime/types); do
    xdg-mime default "$GWENVIEW" "$m"
  done

  echo "==> Vídeos (todos los formatos) -> mpv"
  for m in $(grep '^video/' /usr/share/mime/types); do
    xdg-mime default "$MPV" "$m"
  done

  echo "==> PDF -> Firefox"
  xdg-mime default "$FIREFOX" application/pdf

  echo "==> Actualizando caché de menús y asociaciones"
  XDG_MENU_PREFIX=arch- kbuildsycoca6 --noincremental
  update-desktop-database ~/.local/share/applications 2>/dev/null || true

  echo "Apps por defecto listas. Reinicia la sesión."
}

# ---------------------------------------------------------------------------
# Ejecuta una tarea aislada: si falla, no tumba el menú
# ---------------------------------------------------------------------------
ejecutar() {
  local nombre="$1" funcion="$2" rc
  echo
  echo "################ $nombre ################"
  (
    set -euo pipefail
    "$funcion"
  )
  rc=$?
  if [[ $rc -ne 0 ]]; then
    echo "!! '$nombre' terminó con errores (código $rc)."
  fi
  return 0
}

# ---------------------------------------------------------------------------
# Menú
# ---------------------------------------------------------------------------
mostrar_menu() {
  cat <<'EOF'

==============================
        INSTALADOR
==============================
  1) Zsh y herramientas
  2) KDE Connect
  3) Apps por defecto
  a) Todo
  0) Salir
------------------------------
Puedes elegir varias separadas por espacios (ej: 1 3)
EOF
}

main() {
  local opciones op
  while true; do
    mostrar_menu
    read -rp "¿Qué quieres hacer? " -a opciones || break

    [[ ${#opciones[@]} -eq 0 ]] && continue

    for op in "${opciones[@]}"; do
      case "$op" in
      1) ejecutar "Zsh" instalar_zsh ;;
      2) ejecutar "KDE Connect" instalar_kdeconnect ;;
      3) ejecutar "Apps por defecto" instalar_apps_defecto ;;
      a | A)
        ejecutar "Zsh" instalar_zsh
        ejecutar "KDE Connect" instalar_kdeconnect
        ejecutar "Apps por defecto" instalar_apps_defecto
        ;;
      0 | q | Q)
        echo "Saliendo."
        exit 0
        ;;
      *) echo "Opción no válida: $op" ;;
      esac
    done

    echo
    read -rp "Pulsa Enter para volver al menú..." _ || break
  done
}

main
