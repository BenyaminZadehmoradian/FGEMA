# The MCGEMA paper (ACM TRETS)

*MCGEMA: A Multi-Core Genome Exact Mapping Accelerator Based on GEMA.* The paper
describes the four-core design in this repository; the PDF is `pdf/MCGEMA_TRETS.pdf`.

## Layout

Writing, tables, data, plots and figures are kept apart, so that new runs update the
tables and plots without touching the text.

```
main.tex          ACM acmart template, acmsmall + review, numbered citations (TRETS)
sections/         the text, one file per section
tables/           GENERATED table rows and numbers (scripts/make_data.py) -- do not edit
                  numbers.tex      every summary number used in the text (\SpdMin, ...)
                  tab_*_rows.tex   table bodies; tab_sota_ours.tex comparison rows
plots/            pgfplots charts (MATLAB-like style of the GEMA / GEMA+ papers), read data/
data/             GENERATED csv files: points.csv (all 33 read sets), speedup_e*.csv,
                  ncsweep.csv / nc_L*.csv (1-8 cores), pool.csv (channel pool on/off)
figures/tikz/     every figure, drawn in TikZ in the paper's own font at its final size
                  (style.tex = shared style; test_fig.sh NAME compiles one figure alone)
scripts/          run_pkg_point.sh   simulate the package for one read set (any length,
                                     NC=, MON=1 adds an observe-only channel monitor)
                  run_pkg_point_gen.sh  the same with extra generics (GEN="-generic_top POOL=0")
                  collect.py, make_data.py   per-read comparison with GEMA, data, tables
                  run_impl_nc_all.sh         pinned builds, 1-8 cores x 8 seeds (Table 5)
references.bib
```

## Where the numbers come from

* **MCGEMA**: this repository at commit `6e4cdfc`, simulated with ISim by
  `scripts/run_pkg_point.sh` (the package testbench; only the length constants change
  for each read set). The 1,024-nt, 2 % point reproduces the README's 49,614 cycles.
* **GEMA**: GEMA's original RTL and testbench, simulated on the same read sets
  (21 to 4,116 nt). Counted as in GEMA's paper (sum of the per-read cycle counts, i.e.
  the whole batch minus 509 reset/start-up cycles) the runs give GEMA's printed Table VI
  values for 32 of the 33 sets; the exception is 42 nt / 2 % (4.231 vs 4.239). For
  100 and 756 nt the `_V2` read sets are used (`RS=V2 scripts/run_pkg_point.sh`), the
  version with which GEMA's printed values are reproduced.
* **Correctness**: every read is compared with GEMA (found/not-found, Low/High of
  found reads): identical for all 22,500 reads except read 0 of the 42-nt 2 % set, an
  exact read that GEMA reports as not found there but finds in the 10 % set (same
  sequence); MCGEMA finds it in both.
* **Frequency**: post-PAR static timing (TRCE) of the pinned implementation; Table 5 reports
  the highest Fmax over the placement seeds per core count. The 1-8 core sweep (8 seeds) is
  `scripts/run_impl_nc_all.sh` (needs the ISE license server); until it has run, the table
  holds the earlier builds of 3, 4 and 6 cores (4 seeds).

## Build

```bash
python3 scripts/make_data.py        # data/ and tables/ from the runs (paths at the top)
latexmk -pdf -outdir=build main.tex  # build/main.pdf
```

Power and energy are not evaluated in this paper.
