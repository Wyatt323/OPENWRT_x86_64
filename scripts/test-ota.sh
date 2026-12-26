#!/bin/bash
# Offline smoke test. Requires jq, flock, sha256sum and OpenWrt jshn (including jshn.sh).
set -euo pipefail
cd "$(dirname "$0")/.."
plugin=files/usr/libexec/rpcd/luci.wyatt-ota
jshn_sh=${JSHN_SH:-/usr/share/libubox/jshn.sh}
for tool in jq flock jsonfilter sha256sum jshn; do command -v "$tool" >/dev/null; done
test -r "$jshn_sh"
export fixture
fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT
export PATH="$fixture:$PATH"

# Never run the installed sysupgrade, read the host's version, or contact GitHub.
sed -e "s|/usr/share/libubox/jshn.sh|$jshn_sh|g" \
    -e "s|/var/run/wyatt-ota-minimalist|$fixture/work|g" \
    -e "s|/usr/share/wyatt-ota/version|$fixture/version|g" \
    -e "s|/sys/firmware/efi|$fixture/efi|g" \
    -e "s|/etc/openwrt_release|$fixture/release|g" \
    -e "s|/proc/mounts|$fixture/mounts|g" \
    -e "s|/proc/meminfo|$fixture/meminfo|g" \
    -e "s|/sbin/sysupgrade|$fixture/upgrade-stub|g" "$plugin" > "$fixture/ota"
if grep -q '/sbin/sysupgrade' "$fixture/ota"; then exit 1; fi
cat > "$fixture/curl" <<'STUB'
#!/bin/sh
while [ "$1" != -o ]; do shift; done
case "$3" in
    https://api.github.com/repos/Wyatt323/OPENWRT_x86_64/releases?per_page=50) cp "$fixture/list" "$2" ;;
    https://api.github.com/repos/Wyatt323/OPENWRT_x86_64/releases/tags/minimalist-2026.12.07-0849) cp "$fixture/github" "$2" ;;
    https://github.com/Wyatt323/OPENWRT_x86_64/releases/download/minimalist-2026.12.07-0849/minimalist-*) cp "$fixture/payload" "$2" ;;
    *) exit 1 ;;
esac
STUB
cat > "$fixture/upgrade-stub" <<'STUB'
#!/bin/sh
if [ "$1" = -T ]; then test ! -f "$fixture/incompatible"; exit $?; fi
echo "$*" >> "$fixture/flash-args"
exit 1  # Simulate failure to start an upgrade, not a reboot.
STUB
chmod +x "$fixture/curl" "$fixture/upgrade-stub"
echo "DISTRIB_TARGET='x86/64'" > "$fixture/release"
echo '/dev/root /rom squashfs ro 0 0' > "$fixture/mounts"
echo 'MemAvailable: 1000000 kB' > "$fixture/meminfo"
printf 'test' > "$fixture/payload"
sum=$(sha256sum "$fixture/payload" | awk '{print $1}')
base=minimalist-20261207-openwrt-x86-64-generic-squashfs-combined
tag=2026.12.07-0849
cat > "$fixture/github" <<JSON
{"tag_name":"minimalist-$tag","draft":false,"prerelease":true,"assets":[
 {"name":"$base.vmdk","state":"uploaded","size":4,"digest":"sha256:$sum"},
 {"name":"$base.img.gz","state":"uploaded","size":4,"digest":"sha256:$sum"},
 {"name":"$base-efi.img.gz","state":"uploaded","size":4,"digest":"sha256:$sum"}]}
JSON

call() { printf '%s' "${2:-}" | bash "$fixture/ota" call "$1"; }
wait_for() {
    local result
    for _ in {1..50}; do
        result=$(call status)
        if jq -e ".phase == \"$1\"" <<< "$result" >/dev/null; then return; fi
        sleep 0.1
    done
    echo "Expected $1, got: $result" >&2
    exit 1
}
check() { call check >/dev/null; wait_for "$1"; }
request="{\"tag\":\"$tag\",\"sha256\":\"$sum\"}"
echo 2026.12.06-2359 > "$fixture/version"
echo '[{"tag_name":"2027.01.01-0000"}]' > "$fixture/list"
check error
echo '[{"tag_name":"2027.01.01-0000"},{"tag_name":"minimalist-2026.11.30-0822"},{"tag_name":"minimalist-2026.12.07-0849"}]' > "$fixture/list"
for version in "$tag" 2026.12.08-0000; do
    echo "$version" > "$fixture/version"
    check latest
done
echo 2026.12.06-2359 > "$fixture/version"
check available
call status | jq -e --arg name "$base.img.gz" '.name == $name' >/dev/null
mkdir "$fixture/efi"
check available
call status | jq -e --arg name "$base-efi.img.gz" '.name == $name' >/dev/null
call install "$request" | jq -e '.error' >/dev/null
call download '{}' | jq -e '.error' >/dev/null
echo 'MemAvailable: 32 kB' > "$fixture/meminfo"
call download "$request" >/dev/null; wait_for error
test ! -f "$fixture/work/firmware.img.gz"
echo 'MemAvailable: 1000000 kB' > "$fixture/meminfo"
check available
call download "$request" >/dev/null; wait_for ready
call install "$request" | jq -e '.error' >/dev/null
printf 'oops' > "$fixture/work/firmware.img.gz"
call install "$(jq -c '.keep=true' <<< "$request")" >/dev/null; wait_for error
test ! -f "$fixture/flash-args"
test ! -f "$fixture/work/firmware.img.gz"
touch "$fixture/incompatible"
check available
call download "$request" >/dev/null; wait_for error
test ! -f "$fixture/work/firmware.img.gz"
rm "$fixture/incompatible"
for keep in true false; do
    check available
    call download "$request" >/dev/null; wait_for ready
    call install "$(jq -c ".keep=$keep" <<< "$request")" >/dev/null; wait_for error
done
printf '%s\n' "$fixture/work/firmware.img.gz" "-n $fixture/work/firmware.img.gz" | diff -u - "$fixture/flash-args"
cp "$fixture/github" "$fixture/original"
for filter in '.prerelease=false' '.draft=true' '.tag_name="2026.12.07-0849"' '.assets[2].name |= sub("^minimalist-";"full-")'; do
    jq "$filter" "$fixture/original" > "$fixture/github"
    check error
done
cp "$fixture/original" "$fixture/github"
jq 'del(.assets[2].digest)' "$fixture/github" > "$fixture/no-digest"
mv "$fixture/no-digest" "$fixture/github"
check error
echo 'OTA smoke tests passed.'
