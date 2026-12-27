#!/bin/bash
# Warn when defconfig drops requested packages; require the main LuCI features.
set -Eeuo pipefail
requested="${1:?requested config is required}"
generated="${2:?generated config is required}"
test -f "$requested"
test -f "$generated"

failed=0
for opt in PACKAGE_dropbear DROPBEAR_SFTPSERVER PACKAGE_openssh-sftp-server; do
    if ! grep -Fxq "CONFIG_${opt}=y" "$generated"; then
        echo "::error::缺少 SFTP 配置：$opt"
        failed=1
    fi
done
if ! grep -Fxq 'CONFIG_USE_APK=y' "$generated" || ! grep -Fxq 'CONFIG_PACKAGE_apk-openssl=y' "$generated" ||
   grep -Eq '^CONFIG_PACKAGE_opkg=[ym]$' "$generated"; then
    echo '::error::APK 测试需要 USE_APK 和 apk-openssl，且不能选中 opkg。'
    failed=1
fi

while IFS= read -r option; do
    if grep -Fxq "$option" "$generated"; then continue; fi
    package=${option#CONFIG_PACKAGE_}
    package=${package%=y}
    # 下划线开关（如 diskman_INCLUDE_lsblk）不是独立的 LuCI 软件包。
    if [[ $package =~ ^luci-(app|theme|mod|proto)-[a-zA-Z0-9+-]+$ ||
          $package =~ ^(pciids|rpcd|jshn|curl|ca-bundle|flock|mentohust|vlmcsd)$ ]]; then
        echo "::error::关键组件 $package 未进入最终配置。"
        failed=1
    else
        echo "::warning::make defconfig 未保留 ${option}，请检查包名、依赖和目标平台。"
    fi
done < <(grep -E '^CONFIG_PACKAGE_[A-Za-z0-9_+-]+=y$' "$requested" | sort -u)
exit "$failed"
