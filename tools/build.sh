#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$HOME/car-turnip-work
BASE=5ac41be6777ce7106645d83c08a3f65b54e43d16
R8=e9a83d530cce5505c605d906477753021ef4a368
API=34
mkdir -p "$W/out" "$W/mesa" "$W/empty-pkgconfig"
OUT="$W/out"
exec 9>"$W/build.lock"; flock -n 9
export CCACHE_DIR="$W/ccache" CMAKE_BUILD_PARALLEL_LEVEL=3 MAKEFLAGS=-j3
packages=(git curl ca-certificates unzip build-essential clang ninja-build ccache pkg-config flex bison python3 python3-venv python3-pip python3-mako python3-yaml python3-packaging binutils glslang-tools spirv-tools)
missing=()
for p in "${packages[@]}"; do
  if ! dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -qx 'install ok installed'; then missing+=("$p"); fi
done
if (("${#missing[@]}")); then sudo apt-get update; sudo apt-get install -y --no-install-recommends "${missing[@]}"; fi
[[ -x "$W/venv/bin/python3" ]] || python3 -m venv --system-site-packages "$W/venv"
source "$W/venv/bin/activate"
python3 -m pip install 'meson==1.10.0'
for pair in mako:Mako yaml:PyYAML packaging:packaging; do
  python3 -c "import ${pair%:*}" || python3 -m pip install "${pair#*:}"
done
NDK="$W/android-ndk-r29"
if [[ ! -f "$NDK/source.properties" ]]; then
  A="$W/android-ndk-r29-linux.zip"
  curl --fail --location --retry 3 -o "$A" https://dl.google.com/android/repository/android-ndk-r29-linux.zip
  echo "87e2bb7e9be5d6a1c6cdf5ec40dd4e0c6d07c30b  $A" | sha1sum -c
  unzip -q "$A" -d "$W"
  rm "$A"
fi
grep -Eq '^Pkg.Revision[[:space:]]*=[[:space:]]*29\.0\.14206865[[:space:]]*$' "$NDK/source.properties"
BIN="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
ccache --max-size=5G
M="$W/mesa"
[[ -d "$M/.git" ]] || git -C "$M" init
for sha in "$BASE" "$R8"; do
  if ! git -C "$M" cat-file -e "$sha^{commit}" 2>/dev/null; then
    git -C "$M" fetch --depth=1 https://github.com/chaotic-cx/mesa-mirror.git "$sha" || git -C "$M" fetch --depth=1 https://gitlab.freedesktop.org/mesa/mesa.git "$sha"
  fi
  git -C "$M" cat-file -e "$sha^{commit}"
done
[[ -z $(git -C "$M" status --porcelain) ]]
git -C "$M" checkout --detach "$BASE"
[[ $(git -C "$M" rev-parse HEAD) = "$BASE" ]]
git -C "$M" show -s --format=fuller "$BASE" "$R8" > "$OUT/revisions.txt"
git -C "$M" diff --stat "$BASE" "$R8" > "$OUT/revision-stat.txt"
git -C "$M" diff "$BASE" "$R8" -- src/freedreno src/vulkan src/util meson.build meson.options > "$OUT/revision-diff.patch"
PATCH="$ROOT/patches/0001-frameguard-pipeline-timing.patch"
git -C "$M" apply --check --index "$PATCH"
git -C "$M" apply --index "$PATCH"
PATCH2="$ROOT/patches/0002-adaptive-experiments.patch"
git -C "$M" apply --check --index "$PATCH2"
git -C "$M" apply --index "$PATCH2"
PATCH3="$ROOT/patches/0003-queue-kgsl-stability.patch"
git -C "$M" apply --check --index "$PATCH3"
git -C "$M" apply --index "$PATCH3"
git -C "$M" diff --cached --check
git -C "$M" diff --cached --binary > "$OUT/car-mesa.patch"
PATCHED_TREE=$(git -C "$M" write-tree)
printf 'Mesa base: %s\nPatched tree: %s\n' "$BASE" "$PATCHED_TREE" > "$OUT/car-source-revision.txt"
sha256sum "$PATCH" "$PATCH2" "$PATCH3" >> "$OUT/car-source-revision.txt"
CROSS="$W/android-api34.ini"
cat > "$CROSS" <<EOF
[binaries]
c = ['ccache', '$BIN/aarch64-linux-android34-clang']
cpp = ['ccache', '$BIN/aarch64-linux-android34-clang++', '-static-libstdc++']
ar = '$BIN/llvm-ar'
strip = '$BIN/llvm-strip'
pkg-config = '/usr/bin/pkg-config'
c_ld = 'lld'
cpp_ld = 'lld'
[properties]
needs_exe_wrapper = true
pkg_config_libdir = '$W/empty-pkgconfig'
[host_machine]
system = 'android'
cpu_family = 'aarch64'
cpu = 'armv8'
endian = 'little'
[built-in options]
c_link_args = ['-Wl,-z,max-page-size=16384']
cpp_link_args = ['-Wl,-z,max-page-size=16384']
EOF
B="$W/build-baseline-api34"
# NDK Clang rejects upstream C++ list-initialization narrowing by default.
# Retain the diagnostic as a warning; do not change the upstream source or field widths.
OPTS=(-Dcpp_args=-Wno-error=c++11-narrowing -Dbuildtype=release -Db_lto=false -Dplatforms=android "-Dplatform-sdk-version=$API" -Dandroid-stub=true -Dandroid-libbacktrace=disabled -Dandroid-libperfetto=disabled -Degl=disabled -Dgallium-drivers= -Dvulkan-drivers=freedreno -Dfreedreno-kmds=kgsl -Dllvm=disabled)
if [[ -f "$B/build.ninja" ]]; then
  meson setup --reconfigure "$B" "${OPTS[@]}" |& tee "$OUT/baseline-configure.log"
else
  meson setup "$B" "$M" --cross-file "$CROSS" "${OPTS[@]}" |& tee "$OUT/baseline-configure.log"
fi
meson configure "$B" > "$OUT/baseline-meson-options.txt"
meson compile -C "$B" -j 3 |& tee "$OUT/baseline-build.log"
# Package the installed library, not the build-tree ELF with Meson RUNPATH.
BUILD_SO="$B/src/freedreno/vulkan/libvulkan_freedreno.so"
test -s "$BUILD_SO"
STAGE=$(mktemp -d "$W/install-baseline.XXXXXX")
trap 'rm -rf "$STAGE"' EXIT
readelf -dW "$BUILD_SO" > "$OUT/build-tree-dynamic.log"
meson install -C "$B" --no-rebuild --destdir "$STAGE" |& tee "$OUT/baseline-install.log"
mapfile -t libs < <(find "$STAGE" -type f -name libvulkan_freedreno.so)
if [[ ${#libs[@]} != 1 ]]; then
  printf 'Expected exactly one installed Turnip library, found %s\n' "${#libs[@]}" >&2
  exit 1
fi
SO="${libs[0]}"
test -s "$SO"
readelf -dW "$SO" > "$OUT/installed-dynamic.log"
diff -u <(sed -n 's/.*(NEEDED).*\[\(.*\)\].*/\1/p' "$OUT/build-tree-dynamic.log" | sort) <(sed -n 's/.*(NEEDED).*\[\(.*\)\].*/\1/p' "$OUT/installed-dynamic.log" | sort)
# The package gate still rejects RPATH/RUNPATH and checks HAL, dependencies and 16 KiB alignment.
cp "$CROSS" "$OUT/baseline-cross.ini"
{ git -C "$M" show -s --format=fuller HEAD; "$BIN/clang" --version; meson --version; ninja --version; ccache --show-stats; } > "$OUT/baseline-provenance.txt"
git -C "$M" archive --format=tar.gz -o "$OUT/baseline-mesa-source.tar.gz" "$PATCHED_TREE"
# Keep license notices alongside the import ZIP; do not change its root layout.
git -C "$M" archive --format=zip -o "$OUT/CAR_Turnip_0.4_Licenses.zip" "$PATCHED_TREE" docs/license.rst licenses
if [[ -d "$M/subprojects" ]]; then tar -czf "$OUT/baseline-subprojects.tar.gz" -C "$M" subprojects; fi
python3 "$ROOT/tools/package.py" "$SO" "$OUT" "$BASE" "$PATCHED_TREE"
