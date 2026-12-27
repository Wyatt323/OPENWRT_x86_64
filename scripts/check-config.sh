#!/bin/bash
# Check both Kconfig selections and (when available) the actual installed packages.
set -euo pipefail
requested=${1:?requested config}
generated=${2:?generated config}
manifest=${3:-}
test -s "$requested"
test -s "$generated"
failed=0
while IFS= read -r option; do
    if ! grep -Fxq "$option" "$generated"; then
        echo "::error::最终配置缺少 $option"
        failed=1
    fi
done < <(grep -E '^(CONFIG_PACKAGE_.*=y|CONFIG_SIGNATURE_CHECK=y|CONFIG_DROPBEAR_SFTPSERVER=y|# CONFIG_USE_APK is not set)$' "$requested")

packages=$(sed -n 's/^CONFIG_PACKAGE_\(.*\)=y$/\1/p' "$generated")
if [[ -n "$manifest" ]]; then
    test -s "$manifest"
    packages=$(awk '{print $1}' "$manifest")
fi
for pkg in luci-theme-mmwx luci-app-store luci-app-firewall luci-app-package-manager luci-compat \
    taskd luci-lib-taskd luci-lib-xterm opkg luci-mod-network luci-mod-system luci-mod-status \
    dropbear openssh-sftp-server rpcd jshn jsonfilter curl ca-bundle flock; do
    if ! grep -Fxq "$pkg" <<< "$packages"; then
        echo "::error::缺少组件 $pkg"
        failed=1
    fi
done
while read -r pkg; do
    # Kconfig 可单独启用插件的 INCLUDE 开关，它们不是包名；实际清单不跳过任何包。
    if [[ -z "$manifest" && "$pkg" == luci-app-*_INCLUDE_* ]]; then
        continue
    fi
    case "$pkg" in
        luci-theme-mmwx|luci-app-firewall|luci-app-store|luci-app-package-manager) ;;
        luci-theme-*|luci-app-*|apk-openssl)
            echo "::error::极简版检测到额外组件 $pkg"
            failed=1 ;;
    esac
done <<< "$packages"
exit "$failed"
