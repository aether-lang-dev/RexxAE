#!/bin/bash
# Vaector for 64-bit ARM Linux, made on an x86-64 Debian or Ubuntu: a folder with
# the program, `rexx`, the sample scripts and every library they need, GTK 4
# included, to be copied whole to a device that has none of them.
#   tools/vaector_arm64.sh WORK AETHER_UI     leaves WORK/vaector
# WORK is made, and what it holds from before is used again. Needs apt-get,
# dpkg-deb, readelf, pkg-config, glib-compile-schemas and an extracted Aether
# release (AETHER_HOME); fetches some 400 packages from ports.ubuntu.com. To run
# the result here: qemu-user-static. docs/vaector-on-arm.md says more.
set -eu
[ $# = 2 ] || { sed -n '2,10p' "$0"; exit 2; }
HERE="$(cd "$(dirname "$0")/.." && pwd)"; UI="$(cd "$2" && pwd)"; mkdir -p "$1"; WORK="$(cd "$1" && pwd)"
: "${AETHER_HOME:?an extracted Aether release}"
SUITE="${SUITE:-noble}"; GLIBC="${GLIBC:-2.39}"      # Ubuntu's, and the C library it has
SYS="$WORK/sys"; LIBS="$SYS/usr/lib/aarch64-linux-gnu"; AE="$AETHER_HOME/bin/ae"
export AETHER_HOME

# GTK 4 and what it needs, as packages unpacked in a folder: nothing is installed.
if [ ! -e "$LIBS/libgtk-4.so" ]; then
    rm -rf "$WORK/apt" "$SYS"
    mkdir -p "$WORK/apt/lists/partial" "$WORK/apt/cache/archives/partial" "$SYS/usr/lib" "$SYS/usr/bin"
    : > "$WORK/apt/status"
    keys=/usr/share/keyrings/ubuntu-archive-keyring.gpg
    for s in "$SUITE" "$SUITE-updates"; do echo "deb [arch=arm64 signed-by=$keys] http://ports.ubuntu.com/ubuntu-ports $s main universe"; done > "$WORK/apt/sources.list"
    arm() {
        apt-get -qq -o APT::Architecture=arm64 -o APT::Architectures::=arm64 -o Dir::Etc::sourcelist="$WORK/apt/sources.list" -o Dir::Etc::sourceparts=/dev/null \
            -o Dir::State="$WORK/apt" -o Dir::State::status="$WORK/apt/status" -o Dir::Cache="$WORK/apt/cache" -o APT::Sandbox::User=root \
            -o APT::Install-Recommends=false -o Debug::NoLocking=1 "$@"
    }
    arm update
    arm install -y --download-only libgtk-4-dev libepoxy-dev libnotify-dev libssl-dev zlib1g-dev libnghttp2-dev fonts-dejavu-core libc6-dev >/dev/null
    ln -s usr/lib "$SYS/lib"; ln -s usr/bin "$SYS/bin"
    for d in "$WORK"/apt/cache/archives/*.deb; do dpkg-deb --fsys-tarfile "$d" | tar x -C "$SYS" --keep-directory-symlink; done
fi
# zlib, TLS and HTTP/2, where a cross-build looks for them: without them a PNG is
# not written and no icon is fetched.
mkdir -p "$WORK/more/lib" "$WORK/more/include/openssl" "$WORK/bin" "$WORK/here" "$WORK/there" "$WORK/build"
for l in ssl crypto nghttp2 z; do cp -L "$LIBS/lib$l.a" "$WORK/more/lib/"; done
cp "$SYS"/usr/include/z*.h "$WORK/more/include/"; cp -r "$SYS/usr/include/nghttp2" "$WORK/more/include/"
cp "$SYS"/usr/include/openssl/*.h "$SYS"/usr/include/aarch64-linux-gnu/openssl/*.h "$WORK/more/include/openssl/" 2>/dev/null || true
export CROSSBUILD_SYSROOT="$WORK/more"

cat > "$WORK/bin/pkg-config-arm" <<END
#!/bin/sh
export PKG_CONFIG_SYSROOT_DIR="$SYS" PKG_CONFIG_LIBDIR="$LIBS/pkgconfig:$SYS/usr/share/pkgconfig"
exec pkg-config "\$@"
END
# In zig's place: no debugging data, the C library GTK here was built on, a
# soname that is no path, and the engine on the link, which a cross-build leaves
# off (docs/aether-issues.md).
ZIG="$("$AE" toolchain zig | tail -n 1)"
cat > "$WORK/bin/zig" <<END
#!/bin/bash
a=(); for x in "\$@"; do [ "\$x" = aarch64-linux-gnu ] && x=aarch64-linux-gnu.$GLIBC; a+=("\$x"); done
case " \$* " in
    *" -c "*|*" version "*) exec "$ZIG" "\${a[@]}";;
    *" -shared "*) exec "$ZIG" "\${a[@]}" -s -Wl,-soname,librexxae.so;;
    *" cc "*) exec "$ZIG" "\${a[@]}" -s "-L$WORK/there" -lrexxae;;
esac
exec "$ZIG" "\${a[@]}"
END
chmod +x "$WORK/bin/zig" "$WORK/bin/pkg-config-arm"
export PATH="$WORK/bin:$PATH" PKG_CONFIG="$WORK/bin/pkg-config-arm"

# The engine: this machine's, whose interface is read, and the device's.
cd "$HERE"
"$AE" build --emit=lib src/engine.ae -o "$WORK/here/librexxae.so"
"$AE" build --target=aarch64-linux --emit=lib src/engine.ae -o "$WORK/there/librexxae.so"
"$AE" build --target=aarch64-linux examples/remote/rexx.ae --lib "$WORK/here" -o "$WORK/build/rexx"
"$AE" build --target=aarch64-linux ${DRIVER:+-DAETHER_UI_WITH_DRIVER} examples/vaector/vaector.ae \
    --lib "$HERE" --lib "$WORK/here" --lib "$UI" --lib "$UI/deps/ae2d" -o "$WORK/build/vaector"

# The folder. A program is started by its own loader, which is beside it, so that
# it uses these libraries and no others, and finds its scripts by where it is.
OUT="$WORK/vaector"; rm -rf "$OUT"; mkdir -p "$OUT/lib" "$OUT/share/glib-2.0"
todo="$WORK/build/vaector $WORK/build/rexx"
while [ -n "$todo" ]; do
    next=""
    for f in $todo; do
        for n in $(readelf -d "$f" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p'); do
            [ -e "$OUT/lib/$n" ] && continue
            from="$LIBS/$n"; [ -e "$from" ] || from="$WORK/there/$n"
            [ -e "$from" ] || from="$SYS/usr/lib/$n"
            cp -L "$from" "$OUT/lib/$n"; next="$next $from"
        done
    done
    todo="$next"
done
mv "$OUT/lib/ld-linux-aarch64.so.1" "$OUT/ld.so"; chmod +x "$OUT/ld.so"
cp -r examples/vaector/scripts "$OUT/scripts"
cp -r "$SYS/usr/share/glib-2.0/schemas" "$OUT/share/glib-2.0/"; glib-compile-schemas "$OUT/share/glib-2.0/schemas"
# Letters, for a device with none where GTK looks; its own are used too.
cp -rL "$SYS/usr/share/fonts/truetype/dejavu" "$OUT/share/fonts"
cat > "$OUT/share/fonts.conf" <<'END'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
  <dir prefix="relative">fonts</dir>
  <cachedir prefix="xdg">fontconfig</cachedir>
</fontconfig>
END
mkdir -p "$OUT/share/licences"
for p in "$OUT"/lib/*; do
    for d in "$SYS"/usr/share/doc/"$(basename "$p" | sed 's/\.so.*//')"*; do [ -e "$d/copyright" ] && cp -Ln "$d/copyright" "$OUT/share/licences/$(basename "$d")"; done; true
done
for f in vaector rexx; do
    cp "$WORK/build/$f" "$OUT/$f.bin"
    cat > "$OUT/$f" <<END
#!/bin/sh
here="\$(cd "\$(dirname "\$0")" && pwd)"
export XDG_DATA_DIRS="\$here/share:\${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" GSK_RENDERER="\${GSK_RENDERER:-cairo}" FONTCONFIG_FILE="\$here/share/fonts.conf"
exec "\$here/ld.so" --library-path "\$here/lib" "\$here/$f.bin" "\$@"
END
    chmod +x "$OUT/$f"
done
echo "made $OUT, $(du -sh "$OUT" | cut -f1), $(ls "$OUT/lib" | wc -l) libraries"
