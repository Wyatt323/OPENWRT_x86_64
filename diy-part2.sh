#!/bin/bash
# Copyright (c) 2019-2020 P3TERX <https://p3terx.com>
# SPDX-License-Identifier: MIT
# Custom packages and defaults, run from the LEDE source root after installing feeds.

set -Eeuo pipefail
trap 'echo "::error file=diy-part2.sh,line=$LINENO::自定义配置失败，请检查上方日志"' ERR
export GIT_TERMINAL_PROMPT=0

test -f include/toplevel.mk
test -f feeds/luci/luci.mk

# gettext 0.22.5 的本地补丁不兼容新版 gnulib，只为此包固定兼容快照。
if [ -f package/libs/gettext-full/Makefile ] && \
   grep -Fxq 'PKG_VERSION:=0.22.5' package/libs/gettext-full/Makefile; then
    patch --batch --forward -p1 < "$(dirname "${BASH_SOURCE[0]}")/patches/lede/010-gettext-use-compatible-gnulib.patch"
fi

# LAN 地址和网关统一使用 files/etc/config/network 中的配置。
# 当前 LuCI 已使用 JS 状态页，无需修改旧 Lua 温度显示模板。
# 只取一次北京时间，跨天编译时镜像名、固件内版本和 GitHub 标签也保持一致。
release_tag=$(TZ=Asia/Shanghai date +%Y.%m.%d-%H%M)
image_date=${release_tag%-*}
mkdir -p files/usr/share/wyatt-ota
printf '%s\n' "$release_tag" > files/usr/share/wyatt-ota/version
chmod 0755 files/usr/libexec/rpcd/luci.wyatt-ota
sed -i "s/^IMG_PREFIX:=/IMG_PREFIX:=minimalist-${image_date//./}-/" include/image.mk

# 统一连接跟踪上限，避免两条互相冲突的旧设置。
mkdir -p files/etc/sysctl.d
printf '%s\n' 'net.netfilter.nf_conntrack_max=165535' > files/etc/sysctl.d/99-custom-conntrack.conf
if [ -f files/etc/shadow ]; then
    chmod 0600 files/etc/shadow
fi

# 避免 LEDE 默认脚本将软件源改为旧版本并去掉系统 opkg 的签名检查。
sed -i '/distfeeds[.]conf/d; /check_signature/d' package/lean/default-settings/files/zzz-default-settings
./scripts/feeds uninstall openvswitch ovn ovsd
sed -i 's/+PACKAGE_dnsmasq_full_ipset:kmod-ipt-ipset/+kmod-ipt-ipset/g' package/network/services/dnsmasq/Makefile

# 只安装 MMWX；不依赖 Argon 或 Bootstrap。
git init -q package/luci-theme-mmwx
git -C package/luci-theme-mmwx fetch --depth 1 https://github.com/Wyatt323/luci-theme-mmwx.git cc35d6a599c7e0b05ea37510d3d0cf16159bee28
git -C package/luci-theme-mmwx checkout -q --detach FETCH_HEAD
mkdir -p files/etc/uci-defaults
install -m 0755 package/luci-theme-mmwx/examples/99-mmwx-default files/etc/uci-defaults/99-mmwx-default
