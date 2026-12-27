#!/bin/bash
# Verify installed packages, not just defconfig selections.
set -Eeuo pipefail
config=${1:?final config is required}
shift
test -s "$config"
if (( $# == 0 )); then echo '::error::缺少固件软件包清单。'; exit 1; fi
for manifest in "$@"; do
    test -s "$manifest"
    awk '
        NR == FNR {
            if (/^CONFIG_PACKAGE_luci-(app|theme|mod|proto)-[A-Za-z0-9+-]+=y$/) {
                sub(/^CONFIG_PACKAGE_/, ""); sub(/=y$/, ""); required[$0] = 1; count++
            }
            next
        }
        $2 == "-" { version[$1] = $3 }
        END {
            required["dropbear"] = required["openssh-sftp-server"] = required["apk-openssl"] = required["mentohust"] = 1
            if (!count) { print "::error::最终配置中没有 LuCI 组件。"; failed = 1 }
            if ("opkg" in version) { print "::error::固件中仍包含 opkg。"; failed = 1 }
            if (version["vlmcsd"] != "0_svn1113-r5") {
                print "::error::vlmcsd 缺失或版本不符，实际版本：" version["vlmcsd"]
                failed = 1
            }
            for (p in required) if (!(p in version)) {
                print "::error::" FILENAME " 缺少软件包 " p
                failed = 1
            }
            if (failed) exit 1
            print FILENAME ": APK、vlmcsd、mentohust 和 " count " 个 LuCI 组件检查通过。"
        }
    ' "$config" "$manifest"
done
