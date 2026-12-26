#!/usr/bin/env bash
# Installer for the Linux Basecamp development bundle. See INSTALAR.md.
set -euo pipefail
umask 077
fail() { printf '%s\n' "$*" >&2; exit 1; }
[[ $(uname -s) == Linux && $(uname -m) == x86_64 ]] || fail 'Requer Linux x86_64.'
(( EUID != 0 )) || fail 'Execute na sua conta normal, sem sudo.'
here=$(cd -- "$(dirname -- "$0")" && pwd -P)
cache=${PALACE_DOWNLOADS:-"$here/deps"}
dest=${PALACE_DESTINO:-"${HOME:?}/.local/share/logos-palace"}
case "${1:-}" in
  --baixar) ;;
  '') [[ $dest == /* && $dest != *[[:space:]:]* ]] ||
        fail 'O Basecamp requer um caminho absoluto sem espaços ou dois-pontos. Defina PALACE_DESTINO conforme INSTALAR.md.'
      [[ ! -e "$dest" && ! -L "$dest" ]] ||
        fail "A instalação já existe. Para abrir, execute \"$dest/abrir\". Nenhum dado foi substituído." ;;
  *) fail 'Uso: bash install-palace-linux.sh [--baixar]' ;;
esac
for tool in sha256sum tar gzip mktemp awk; do
  command -v "$tool" >/dev/null || fail "Instale $tool para continuar."
done
mkdir -p -- "$cache"
verify() {
  local hash
  hash=$(sha256sum <"$1")
  [[ ${hash%% *} == "$2" ]] || fail "SHA-256 divergente em $1. Confira a origem e obtenha uma cópia íntegra."
}
fetch() {
  local file="$cache/$1" tmp
  printf 'Conferindo %s…\n' "$1"
  if [[ ! -f "$file" ]]; then
    command -v curl >/dev/null || fail 'O download precisa de curl.'
    tmp=$(mktemp "$cache/.download-XXXXXXXX")
    curl --proto '=https' --proto-redir '=https' --fail --location --retry 3 --progress-bar \
      "https://github.com/$3" --output "$tmp" || fail "Falha ao baixar $1. Verifique a rede e tente novamente."
    verify "$tmp" "$2"
    mv -T -- "$tmp" "$file"
  else
    verify "$file" "$2"
  fi
}
fetch basecamp 08e9af082260db53103d12c39631eaff27544fb6b208e1c0cb57dc45370706c5 3esmit/logos-basecamp/releases/download/0.2.4-alpha.1/logos-basecamp-0.2.4-alpha.1-x86_64.AppImage
fetch lgpm.tgz d4c8ed7b3e3c3fad8927423a8a68083d774498463355d1ec4b705d07c1f30801 logos-co/logos-package-manager/releases/download/0.3.1/lgpm-x86_64-linux.tar.gz
fetch logos_control_ui.lgx 8029f8f0e2edf6819d57455bb508f340fd5ce0b8e71bef13ac44e4e2f8b833df 3esmit/logos-control/releases/download/logos_control_ui-v0.1.0/logos_control_ui-0.1.0.lgx
fetch delivery_module.lgx 1946cd6e023e626472a8aa490a93715c37ba49cec71898955f62924ca618f6c7 3esmit/logos-delivery-module/releases/download/delivery_module-v0.2.0/delivery_module-0.2.0.lgx
fetch lez_core.lgx dab3218a6c2f4e2a33d753f9dccc334f10e64ecbeb4a3ce74a5c5688a3063f3e 3esmit/logos-execution-zone-module/releases/download/lez_core-v0.4.0-alpha.3/lez_core-0.4.0-alpha.3.lgx
fetch storage_module.lgx ca39c63b24426a707b7585872efa83d0404f9f829adf812938626217821af09a 3esmit/logos-storage-module/releases/download/storage_module-v2.3.0/storage_module-2.3.0.lgx
if [[ ${1:-} == --baixar ]]; then
  printf 'Dependências verificadas em %s\n' "$cache"
  exit 0
fi
mkdir -p -- "$(dirname -- "$dest")"
work=$(mktemp -d "$(dirname -- "$dest")/.palace-XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work"/{app/profile/{modules,plugins},tools,lgx}
for name in logos-palace_vm-module-lib.lgx logos-palace_core-module-lib.lgx logos-logos_palace_ui-module.lgx; do
  hash=$(awk -v name="$name" '$2 == name { print $1 }' "$here/lgx/SHA256SUMS")
  [[ $hash =~ ^[0-9a-f]{64}$ ]] || fail "Sem hash para $name."
  cp -- "$here/lgx/$name" "$work/lgx/"
  verify "$work/lgx/$name" "$hash"
done
cp -- "$cache"/{logos_control_ui,delivery_module,lez_core,storage_module}.lgx "$work/lgx/"
printf 'Extraindo Basecamp e o gerenciador de pacotes…\n'
install -m700 "$cache/basecamp" "$work/basecamp"
tar -xzf "$cache/lgpm.tgz" -C "$work/tools" lgpm-x86_64.AppImage
(cd "$work/tools"; chmod 700 lgpm-x86_64.AppImage; ./lgpm-x86_64.AppImage --appimage-extract >/dev/null)
(cd "$work/app"; ../basecamp --appimage-extract >/dev/null)
profile="$work/app/profile"
"$work/tools/squashfs-root/AppRun" --modules-dir "$profile/modules" --ui-plugins-dir "$profile/plugins" \
  --allow-unsigned install --dir "$work/lgx"
for module in modules/{palace_core,palace_vm,lez_core,delivery_module,storage_module} plugins/{logos_control_ui,logos_palace_ui}; do
  [[ -s "$profile/$module/manifest.json" ]] || fail "Módulo ausente após instalação de $module."
done
cat >"$work/app/abrir" <<'LAUNCH'
#!/bin/bash
set -eu
umask 077
app=$(cd -- "$(dirname -- "$0")" && pwd -P)
unset QT_LOAD_TESTABILITY QML_INSPECTOR_HOST QML_INSPECTOR_PORT RISC0_DEV_MODE
export PALACE_LEZ_PROFILE=release
exec "$app/squashfs-root/AppRun" --user-dir "$app/profile"
LAUNCH
chmod 700 "$work/app/abrir"
mv -T -- "$work/app" "$dest"
printf 'Basecamp instalado. Para abrir, execute\n"%s/abrir"\n' "$dest"
printf 'O Palace precisa de um ambiente LEZ compatível e de pares alcançáveis. Leia INSTALAR.md.\n'
