#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Countdown"
DIST_APP="$ROOT_DIR/dist/$APP_NAME.app"
DESKTOP_APP="$HOME/Desktop/$APP_NAME.app"
SYSTEM_APPS_DIR="/Applications"
USER_APPS_DIR="$HOME/Applications"
INSTALL_PARENT="$SYSTEM_APPS_DIR"
CREATE_ALIAS=false

for arg in "$@"; do
    case "$arg" in
        --alias)
            CREATE_ALIAS=true
            ;;
        --no-alias)
            CREATE_ALIAS=false
            ;;
        *)
            echo "Unknown option: $arg" >&2
            echo "Usage: ./scripts/install-app.sh [--alias]" >&2
            exit 1
            ;;
    esac
done

"$ROOT_DIR/scripts/build-app.sh"

if [[ ! -d "$SYSTEM_APPS_DIR" || ! -w "$SYSTEM_APPS_DIR" ]]; then
    INSTALL_PARENT="$USER_APPS_DIR"
fi

mkdir -p "$INSTALL_PARENT"
INSTALL_DIR="$INSTALL_PARENT/$APP_NAME.app"

echo "Installing $APP_NAME.app to $INSTALL_PARENT..."
rm -rf "$INSTALL_DIR"
ditto "$DIST_APP" "$INSTALL_DIR"

if $CREATE_ALIAS; then
    if [[ -L "$DESKTOP_APP" ]]; then
        rm -f "$DESKTOP_APP"
    elif [[ -e "$DESKTOP_APP" ]]; then
        BACKUP_PATH="$DESKTOP_APP.backup-$(date +%Y%m%d-%H%M%S)"
        mv "$DESKTOP_APP" "$BACKUP_PATH"
        echo "Backed up existing Desktop app to:"
        echo "$BACKUP_PATH"
    fi

    ln -s "$INSTALL_DIR" "$DESKTOP_APP"
fi

echo "Installed app bundle at:"
echo "$INSTALL_DIR"

if [[ "$INSTALL_PARENT" == "$USER_APPS_DIR" ]]; then
    echo "Used ~/Applications because /Applications is not writable for this user."
fi
