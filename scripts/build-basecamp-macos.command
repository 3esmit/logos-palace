#!/bin/bash
# Used by the Apple Silicon distribution. All downloads are pinned.
set -euo pipefail
umask 077
die() { printf '%s\n' "$*" >&2; exit 1; }
[[ $(uname -s) == Darwin && $(uname -m) == arm64 ]] || die 'Execute em um Mac com Apple Silicon.'
(( EUID != 0 )) || die 'Execute sem sudo.'
here=$(cd -- "$(dirname -- "$0")" && pwd -P)
dest=${PALACE_DESTINO:-"$HOME/Applications/LogosPalace"}
[[ "$dest" == /* && ! -e "$dest" && ! -L "$dest" ]] || die 'A pasta de destino deve ser absoluta e ainda não existir.'
mkdir -p "$(dirname "$dest")"
work=$(mktemp -d "$(dirname "$dest")/.palace.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work"/{lgx,app/profile/{modules,plugins}}
fetch() {
  local file="$work/$1"
  printf 'Baixando %s…\n' "$1"
  curl --proto '=https' --proto-redir '=https' --fail --location --retry 3 --progress-bar \
    "https://github.com/$3" --output "$file"
  [[ $(shasum -a 256 <"$file" | awk '{print $1}') == "$2" ]] || die "SHA-256 divergente em $1."
}
for name in logos-palace_vm-module-lib.lgx logos-palace_core-module-lib.lgx logos-logos_palace_ui-module.lgx; do
  hash=$(awk -v file="$name" '$2 == file { print $1 }' "$here/lgx/SHA256SUMS")
  cp "$here/lgx/$name" "$work/lgx/"
  [[ $(shasum -a 256 <"$work/lgx/$name" | awk '{print $1}') == "$hash" ]] || die "SHA-256 divergente em $name."
done
fetch basecamp.tar.gz 302bd35c30d1ee41513e5d973373704eaa66e8771c57cd8b3aced57ddbb47403 3esmit/logos-basecamp/releases/download/0.2.4-alpha.1/logos-basecamp-0.2.4-alpha.1-aarch64-unsigned.app.tar.gz
fetch lgpm.tar.gz ce8750707abc813b84e980d5251e5c22280dcbe6f78b8a65a2d9da081002b1d8 logos-co/logos-package-manager/releases/download/0.3.1/lgpm-aarch64-macos.tar.gz
fetch lgx/logos_control_ui.lgx 8029f8f0e2edf6819d57455bb508f340fd5ce0b8e71bef13ac44e4e2f8b833df 3esmit/logos-control/releases/download/logos_control_ui-v0.1.0/logos_control_ui-0.1.0.lgx
fetch lgx/delivery_module.lgx 1946cd6e023e626472a8aa490a93715c37ba49cec71898955f62924ca618f6c7 3esmit/logos-delivery-module/releases/download/delivery_module-v0.2.0/delivery_module-0.2.0.lgx
fetch lgx/lez_core.lgx dab3218a6c2f4e2a33d753f9dccc334f10e64ecbeb4a3ce74a5c5688a3063f3e 3esmit/logos-execution-zone-module/releases/download/lez_core-v0.4.0-alpha.3/lez_core-0.4.0-alpha.3.lgx
fetch lgx/storage_module.lgx ca39c63b24426a707b7585872efa83d0404f9f829adf812938626217821af09a 3esmit/logos-storage-module/releases/download/storage_module-v2.3.0/storage_module-2.3.0.lgx
tar -xzf "$work/basecamp.tar.gz" -C "$work/app" LogosBasecamp.app
tar -xzf "$work/lgpm.tar.gz" -C "$work" lgpm-aarch64-macos
profile="$work/app/profile"
launcher=LogosBasecamp.app/Contents/MacOS/LogosBasecamp
[[ -x "$work/app/$launcher" ]] || die 'Executável do Basecamp ausente.'
"$work/lgpm-aarch64-macos/bin/lgpm" --modules-dir "$profile/modules" --ui-plugins-dir "$profile/plugins" \
  --allow-unsigned install --dir "$work/lgx"
for module in modules/{palace_core,palace_vm,lez_core,delivery_module,storage_module} plugins/{logos_control_ui,logos_palace_ui}; do
  [[ -s "$profile/$module/manifest.json" ]] || die "Módulo ausente após instalação de $module."
done
cat >"$work/app/Abrir.command" <<'LAUNCH'
#!/bin/bash
set -eu
umask 077
app=$(cd -- "$(dirname -- "$0")" && pwd -P)
unset QT_LOAD_TESTABILITY QML_INSPECTOR_HOST QML_INSPECTOR_PORT RISC0_DEV_MODE
export PALACE_LEZ_PROFILE=release
exec "$app/LogosBasecamp.app/Contents/MacOS/LogosBasecamp" --user-dir "$app/profile"
LAUNCH
chmod 700 "$work/app/Abrir.command"
[[ ! -e "$dest" && ! -L "$dest" ]] || die 'O destino já existe.'
mv "$work/app" "$dest"
printf 'Para abrir, use %s/Abrir.command\n' "$dest"
