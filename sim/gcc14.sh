# gcc14.sh -- sourced by the simulation scripts (needs ROOT = package root).
# ISim 14.7 compiles generated C with /usr/bin/gcc, and that C uses implicit
# function declarations, an error from GCC 14 on. With GCC >= 14 a small wrapper
# adds -fpermissive to the compiler proper (through GCC_EXEC_PREFIX, nothing else
# changes). The simulated design and its results are not affected.
GMAJ=$(/usr/bin/gcc -dumpversion 2>/dev/null | cut -d. -f1)
if [ "${GMAJ:-0}" -ge 14 ] 2>/dev/null; then
    SH=$ROOT/run_gccshim; GV=$(/usr/bin/gcc -dumpversion | cut -d. -f1); GM=$(/usr/bin/gcc -dumpmachine)
    LX=$(dirname "$(/usr/bin/gcc -print-prog-name=cc1)")
    if [ ! -x "$SH/libexec/gcc/$GM/$GV/cc1" ]; then
        mkdir -p "$SH/lib/gcc/$GM" "$SH/libexec/gcc/$GM/$GV"
        ln -sfn "$(dirname "$(/usr/bin/gcc -print-libgcc-file-name)")" "$SH/lib/gcc/$GM/$GV"
        for f in "$LX"/*; do [ "$(basename "$f")" = cc1 ] || ln -sf "$f" "$SH/libexec/gcc/$GM/$GV/"; done
        printf '#!/bin/sh\nexec %s/cc1 "$@" -fpermissive -w\n' "$LX" > "$SH/libexec/gcc/$GM/$GV/cc1"
        chmod +x "$SH/libexec/gcc/$GM/$GV/cc1"
    fi
    export GCC_EXEC_PREFIX=$SH/lib/gcc/
fi
