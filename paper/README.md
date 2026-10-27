# The FGEMA paper (revision of MCGEMA, ACM TRETS)

Revision of *MCGEMA: A Multi-Core Genome Exact Mapping Accelerator Based on GEMA*
(TRETS-2025-0170). The paper describes the four-core design in this repository.

| File | Content |
|---|---|
| `pdf/MCGEMA_TRETS_revision_marked.pdf` | revision with change markup: removed text in **red, struck out**, new text in **blue**, and a summary of the changes per reviewer comment on page 2 |
| `pdf/MCGEMA_TRETS_revision_clean.pdf` | the same paper without markup |

## Layout

Writing, tables, data, plots and figures are kept apart, so that new runs update the
tables and plots without touching the text.

```
main.tex          ACM acmart template, acmsmall + review, numbered citations (TRETS)
sections/         the text, one file per section; revision_notes.tex = summary of changes
tables/           GENERATED table rows and numbers (scripts/make_data.py) -- do not edit
                  numbers.tex      every summary number used in the text (\SpdMin, ...)
                  tab_*_rows.tex   table bodies; tab_sota_ours.tex comparison rows
plots/            pgfplots charts (MATLAB-like style of the GEMA / GEMA+ papers), read data/
                  (chunk_hist / layer_time: GEMA profile, data from scripts/make_gema_profile.py)
data/             GENERATED csv files: points.csv (all 33 read sets), speedup_e*.csv,
                  ncsweep.csv / nc_L*.csv (1-8 cores), pool.csv (channel pool on/off)
figures/tikz/     every figure, drawn in TikZ in the paper's own font at its final size
                  (style.tex = shared style; test_fig.sh NAME compiles one figure alone)
scripts/          run_pkg_point.sh   simulate the package for one read set (any length,
                                     NC=, MON=1 adds an observe-only channel monitor)
                  run_pkg_point_gen.sh  the same with extra generics (GEN="-generic_top POOL=0")
                  collect.py, make_data.py   per-read comparison with GEMA, data, tables
                  make_gema_profile.py       GEMA chunk-cycle histogram (10K chunks) and layer times
references.bib
```

## Where the numbers come from

* **MCGEMA**: this repository at commit `6e4cdfc`, simulated with ISim by
  `scripts/run_pkg_point.sh` (the package testbench; only the length constants change
  for each read set). The 1,024-nt, 2 % point reproduces the README's 49,614 cycles.
* **GEMA**: GEMA's original RTL and testbench, simulated on the same read sets.
* **Correctness**: every read is compared with GEMA (found/not-found, Low/High of
  found reads): identical for all 16,500 reads except read 0 of the 42-nt 2 % set, an
  exact read that GEMA reports as not found there but finds in the 10 % set (same
  sequence); MCGEMA finds it in both.
* **Frequency**: post-PAR static timing (TRCE) of the pinned implementation
  (`impl/build.sh`), four placement seeds per core count.

## Build

```bash
python3 scripts/make_data.py        # data/ and tables/ from the runs (paths at the top)
python3 scripts/make_gema_profile.py
latexmk -pdf -outdir=build main.tex # marked version
latexmk -pdf -outdir=build_clean -jobname=main_clean \
        -pdflatex='pdflatex %O "\def\cleanversion{}\input{%S}"' main.tex   # clean version
```

Power and energy are not part of this revision.
