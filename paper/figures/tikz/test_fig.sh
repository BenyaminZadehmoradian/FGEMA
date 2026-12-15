#!/usr/bin/env bash
# test_fig.sh NAME -- compile figures/tikz/NAME.tex alone in the paper's template
# (acmsmall) and write NAME_test.png (the page, 200 dpi) and NAME_crop.png (the
# figure only) to $OUT (default: $TMPDIR/figtest). Shows the figure at its real size.
set -euo pipefail
N=$1; HERE=$(cd "$(dirname "$0")" && pwd); OUT=${OUT:-${TMPDIR:-/tmp}/figtest}
mkdir -p "$OUT"; cd "$OUT"
cat > t_$N.tex <<T
\documentclass[acmsmall,screen,review]{acmart}
\usepackage{tikz}\usepackage{pgfplots}\pgfplotsset{compat=1.18}
\input{$HERE/style.tex}
\begin{document}\pagestyle{empty}
\noindent Body text at 10 pt for comparison: the quick brown fox, Layer 0, DRAM channel 1.
\begin{figure}[h]\centering\input{$HERE/$N.tex}\caption{Test of \detokenize{$N}.}\end{figure}
\end{document}
T
pdflatex -interaction=nonstopmode -halt-on-error t_$N.tex > t_$N.log2 2>&1 || { grep -A5 "^!" t_$N.log2 | head -30; exit 1; }
grep -E "Overfull|Underfull \\\\hbox" t_$N.log2 | head -5 || true
pdftoppm -r 200 -png -singlefile t_$N.pdf ${N}_test
python3 - "$N" <<'P' 2>/dev/null || cp ${1}_test.png ${1}_crop.png
import sys; from PIL import Image, ImageOps
n=sys.argv[1]; im=Image.open(f"{n}_test.png").convert("L")
bb=ImageOps.invert(im).getbbox(); Image.open(f"{n}_test.png").crop(bb).save(f"{n}_crop.png")
P
echo "$OUT/${N}_test.png"
