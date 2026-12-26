#!/bin/bash
#
# Copyright (c) 2019-2020 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part1.sh
# Description: OpenWrt DIY script part 1 (Before Update feeds)
#

set -Eeuo pipefail
trap 'echo "::error file=diy-part1.sh,line=$LINENO::添加软件源失败"' ERR

# 2026-11-17 的 feeds 把网络菜单、PCI 数据库等包移到了 QWRT 核心。
# 当前 LEDE 核心不提供这些包，固定为移除前的兼容提交。
sed -i -E \
    -e 's@^src-git(-full)? packages .*@src-git packages https://github.com/coolsnowwolf/packages.git^bdb45ca0f4b1cb38605098021012967425dcf95d@' \
    -e 's@^src-git(-full)? luci .*@src-git luci https://github.com/coolsnowwolf/luci.git^e881fed794a36dd18f282a4e227b7a1ced5679e5@' \
    feeds.conf.default
grep -Fxq 'src-git packages https://github.com/coolsnowwolf/packages.git^bdb45ca0f4b1cb38605098021012967425dcf95d' feeds.conf.default
grep -Fxq 'src-git luci https://github.com/coolsnowwolf/luci.git^e881fed794a36dd18f282a4e227b7a1ced5679e5' feeds.conf.default

# 只加载基础 packages、LuCI 和官方 iStore，不拉取完整版的第三方插件源。
sed -i -E '/^src-git(-full)? (packages|luci) /!d' feeds.conf.default
echo 'src-git istore https://github.com/linkease/istore.git^326d21c5a9246f7828db4314349fb2483faf10b0' >> feeds.conf.default
