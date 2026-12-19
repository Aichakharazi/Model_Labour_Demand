# -*- coding: utf-8 -*-
"""
Created on Fri Dec  4 16:25:52 2026

@author: u2471476
"""

# 1994-2026



import numpy 
import numpy as np
import pandas
import pandas as pd
import addfips
import seaborn 
import matplotlib
import matplotlib.pyplot as plt
from pandas import DataFrame
import seaborn 
import seaborn as sns
import matplotlib
import matplotlib.pyplot as plt
from pandas import DataFrame
import regex as re
import spacy
import csv
import statistics
import numpy as np
import pandas as pd
from linearmodels import PanelOLS
from linearmodels import RandomEffects
from linearmodels.panel import PooledOLS
import statsmodels
from statsmodels.sandbox.regression import gmm
import statsmodels.api as sm




#%%

import pandas as pd

df = pd.read_stata('cells_levelN_classwkr_1994_2026.dta')
df.to_csv('CPS19942026.csv', index=False)



#%%

"""
Descriptive analysis of immigrant vs native wages and hours, CPS ASEC 1994-2026.

Part 1 uses the cell-level file CPS19942026.csv (age x skill x year cells).
    Suffix 0 = natives, 1 = immigrants.
    lnrelw = ln(wage1 / wage0), lnrelh = ln(hours1 / hours0).
Part 2 uses the microdata cps_00031.dta for wage densities and quantile gaps.
    It runs only if that file is present.

Outputs go to the folder figures/: PDF figures, plus the gap table as .tex and .csv.
"""

import os
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import statsmodels.api as sm

# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------
CELLS_FILE = 'CPS19942026.csv'
MICRO_FILE = 'cps_00031.dta'
OUT_DIR = 'figures'
DENSITY_YEARS = [1995, 2010, 2025]     # survey years for the microdata plots
CRISES = [2009, 2021]                  # survey years reporting 2008 and 2020
NAT, IMM = '#0F5C8C', '#0F95D7'

os.makedirs(OUT_DIR, exist_ok=True)
plt.rcParams.update({'font.size': 11, 'axes.spines.top': False,
                     'axes.spines.right': False})

GROUPS = ['Young (15-30) Low skill', 'Young (15-30) High skill',
          'Middle-aged (31-64) Low skill', 'Middle-aged (31-64) High skill']


def shade(ax):
    """Shade the crisis survey years."""
    for y in CRISES:
        ax.axvspan(y - 0.5, y + 0.5, color='grey', alpha=0.15, lw=0)


def save(fig, name):
    fig.tight_layout()
    fig.savefig(os.path.join(OUT_DIR, name), bbox_inches='tight')
    plt.close(fig)
    print(f'Saved {name}')


# ===========================================================================
# PART 1: CELL-LEVEL DATA
# ===========================================================================
df = pd.read_csv(CELLS_FILE).sort_values(['group', 'year']).reset_index(drop=True)

# Derived variables
df['hpw0'] = df.hours0 / df.emp0                         # annual hours per native worker
df['hpw1'] = df.hours1 / df.emp1                         # annual hours per immigrant worker
df['imm_share_hours'] = df.hours1 / (df.hours0 + df.hours1)
df['imm_share_emp'] = df.emp1 / (df.emp0 + df.emp1)
df['gap_pct'] = 100 * (np.exp(df.lnrelw) - 1)            # immigrant wage gap in %

# Sanity check: lnrelw should equal ln(wage1 / wage0)
check = np.abs(np.log(df.wage1 / df.wage0) - df.lnrelw).max()
print(f'Max |ln(wage1/wage0) - lnrelw| = {check:.2e}')



# ---------------------------------------------------------------------------
# Figure 1: average hourly wage, natives vs immigrants
# ---------------------------------------------------------------------------
fig, axes = plt.subplots(2, 2, figsize=(10, 7), sharex=True)
for ax, g in zip(axes.flat, GROUPS):
    d = df[df.group == g]
    ax.plot(d.year, d.wage0, color=NAT, lw=2, label='Native')
    ax.plot(d.year, d.wage1, color=IMM, lw=2, ls='--', label='Immigrant')
    shade(ax)
    ax.set_title(g, fontsize=11)
    ax.set_ylabel('Hourly wage (nominal $)')
for ax in axes[1]:
    ax.set_xlabel('Survey year')
axes[0, 0].legend(frameon=False)
save(fig, 'fig1_wage_levels.pdf')



# ---------------------------------------------------------------------------
# Figure 2: immigrant-native wage gap
# ---------------------------------------------------------------------------
fig, ax = plt.subplots(figsize=(8, 4.5))
for g, ls in zip(GROUPS, ['-', '--', '-', '--']):
    d = df[df.group == g]
    ax.plot(d.year, d.gap_pct, ls=ls, lw=2, marker='o', ms=3, label=g)
ax.axhline(0, color='black', lw=0.8)
shade(ax)
ax.set_xlabel('Survey year')
ax.set_ylabel('Immigrant wage relative to natives (%)')
ax.legend(fontsize=9, frameon=False)
save(fig, 'fig2_wage_gap.pdf')

# ---------------------------------------------------------------------------
# Figure 3: immigrant share of hours worked
# ---------------------------------------------------------------------------
fig, ax = plt.subplots(figsize=(8, 4.5))
for g in GROUPS:
    d = df[df.group == g]
    ax.plot(d.year, 100 * d.imm_share_hours, lw=2, label=g)
shade(ax)
ax.set_xlabel('Survey year')
ax.set_ylabel('Immigrant share of hours (%)')
ax.legend(fontsize=9, frameon=False)
save(fig, 'fig3_immigrant_share.pdf')

# ---------------------------------------------------------------------------
# Figure 4: annual hours per worker
# ---------------------------------------------------------------------------
fig, axes = plt.subplots(2, 2, figsize=(10, 7), sharex=True)
for ax, g in zip(axes.flat, GROUPS):
    d = df[df.group == g]
    ax.plot(d.year, d.hpw0, color=NAT, lw=2, label='Native')
    ax.plot(d.year, d.hpw1, color=IMM, lw=2, ls='--', label='Immigrant')
    shade(ax)
    ax.set_title(g, fontsize=11)
    ax.set_ylabel('Annual hours per worker')
for ax in axes[1]:
    ax.set_xlabel('Survey year')
axes[0, 0].legend(frameon=False)
save(fig, 'fig4_hours_per_worker.pdf')

# ---------------------------------------------------------------------------
# Figure 5: relative wage vs relative hours (descriptive, raw within-group fit)
# ---------------------------------------------------------------------------
fig, ax = plt.subplots(figsize=(7, 5))
for g in GROUPS:
    d = df[df.group == g]
    pts = ax.scatter(d.lnrelh, d.lnrelw, s=18, label=g)
    b = np.polyfit(d.lnrelh, d.lnrelw, 1)
    xs = np.linspace(d.lnrelh.min(), d.lnrelh.max(), 50)
    ax.plot(xs, np.polyval(b, xs), lw=1.5, color=pts.get_facecolor()[0])
ax.set_xlabel('ln(immigrant hours / native hours)')
ax.set_ylabel('ln(immigrant wage / native wage)')
ax.legend(fontsize=9, frameon=False)
save(fig, 'fig5_relw_relh.pdf')

# ---------------------------------------------------------------------------
# Table: mean gap by period and trend, with Newey-West standard errors
# ---------------------------------------------------------------------------
def hac_mean(x, lags=2):
    r = sm.OLS(x.values, np.ones(len(x))).fit(cov_type='HAC',
                                              cov_kwds={'maxlags': lags})
    return r.params[0], r.bse[0], r.pvalues[0]


def hac_trend(d, lags=2):
    X = sm.add_constant((d.year - d.year.min()).values)
    r = sm.OLS(d.lnrelw.values, X).fit(cov_type='HAC',
                                       cov_kwds={'maxlags': lags})
    return 10 * r.params[1], 10 * r.bse[1], r.pvalues[1]   # per decade


def stars(p):
    return '***' if p < 0.01 else '**' if p < 0.05 else '*' if p < 0.1 else ''


df['period'] = pd.cut(df.year, [1993, 2007, 2019, 2026],
                      labels=['1994-2007', '2008-2019', '2020-2026'])

rows = []
for g in GROUPS:
    d = df[df.group == g]
    row = {'Group': g}
    m, se, p = hac_mean(d.lnrelw)
    row['All years'] = f'{m:.3f}{stars(p)} ({se:.3f})'
    for per, dp in d.groupby('period', observed=True):
        m, se, p = hac_mean(dp.lnrelw)
        row[per] = f'{m:.3f}{stars(p)} ({se:.3f})'
    t, tse, tp = hac_trend(d)
    row['Trend per decade'] = f'{t:.3f}{stars(tp)} ({tse:.3f})'
    rows.append(row)

table = pd.DataFrame(rows)
print('\nMean log immigrant-native wage gap (Newey-West SE in parentheses)')
print(table.to_string(index=False))
table.to_csv(os.path.join(OUT_DIR, 'table_wage_gap.csv'), index=False)
with open(os.path.join(OUT_DIR, 'table_wage_gap.tex'), 'w') as f:
    f.write(table.to_latex(index=False))

# Short summary of key numbers
summary = (df.groupby('group')
             .agg(mean_gap_pct=('gap_pct', 'mean'),
                  imm_share_first=('imm_share_hours', 'first'),
                  imm_share_last=('imm_share_hours', 'last'))
             .reindex(GROUPS))
summary[['imm_share_first', 'imm_share_last']] *= 100
print('\nSummary (mean gap in %, immigrant share of hours in first and last year, %)')
print(summary.round(1).to_string())

#%% 



#%%

df_micro = pd.read_stata('cps_00031.dta')
df_micro.to_csv('MicroCPS19942026.csv', index=False)

#%%"""
#Immigrant vs native wages and hours, CPS ASEC 1994-2026.
#

#Part 1 uses the cell-level file CPS19942026.csv (age x skill x year cells).
#      Suffix 0 = natives, 1 = immigrants.
#      lnrelw = ln(wage1 / wage0), lnrelh = ln(hours1 / hours0).
#Part 2 uses the microdata cps_00031.dta (converted to CSV in chunks) for
#       wage densities and quantile gaps. It runs only if the .dta file exists.
#Part 3 writes figures/figures_all.tex, which includes every figure.

#Outputs go to the folder figures/.



import os
import shutil
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import statsmodels.api as sm

# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------
CELLS_FILE = 'CPS19942026.csv'
STATA_FILE = 'cps_00031.dta'
MICRO_FILE = 'MicroCPS19942026.csv'
OUT_DIR = 'figures'
DENSITY_YEARS = [1995, 2010, 2025]     # survey years for the microdata figures
CRISES = [2009, 2021]                  # survey years reporting 2008 and 2020
CHUNK = 200_000                        # rows per chunk when converting the .dta
SHOW_TITLES = False                    # LaTeX style: the caption carries the title
SHOW_MEDIANS = True                    # dashed median lines in the density plots

FOREIGN_COLOR = '#0F95D7'
NATIVE_COLOR = '#0F5C8C'
LOW_COLOR, HIGH_COLOR = FOREIGN_COLOR, NATIVE_COLOR   # skill colours in 4-group figures

# Groups in the cell file: name -> (young, high_skill, short title, file tag)
GROUPS = {
    'Young (15-30) Low skill':        (1, 0, 'Young, low skill',        'younglow'),
    'Young (15-30) High skill':       (1, 1, 'Young, high skill',       'younghigh'),
    'Middle-aged (31-64) Low skill':  (0, 0, 'Middle-aged, low skill',  'middlelow'),
    'Middle-aged (31-64) High skill': (0, 1, 'Middle-aged, high skill', 'middlehigh'),
}
# x-axis limits for the density plots, by file tag
DENSITY_XLIM = {'younglow': (1, 30), 'younghigh': (1, 60),
                'middlelow': (1, 40), 'middlehigh': (2, 60)}

BASE_COLS = ['year', 'asecflag', 'asecwt', 'age',
             'incwage', 'wkswork1', 'uhrsworkly', 'classwkr']
NATIVITY_CANDIDATES = ['nativity', 'citizen']
EDUC_CANDIDATES = ['educ', 'educ99']

os.makedirs(OUT_DIR, exist_ok=True)


# ===========================================================================
# STYLE AND HELPERS
# ===========================================================================
def set_latex_style():
    use_tex = shutil.which('latex') is not None
    plt.rcParams.update({
        'text.usetex': use_tex,
        'font.family': 'serif',
        'font.serif': ['Computer Modern Roman', 'CMU Serif', 'Latin Modern Roman',
                       'Times New Roman', 'DejaVu Serif'],
        'mathtext.fontset': 'cm',
        'axes.labelsize': 14,
        'axes.titlesize': 14,
        'xtick.labelsize': 14,
        'ytick.labelsize': 14,
        'legend.fontsize': 12,
        'legend.frameon': False,
        'axes.spines.top': False,
        'axes.spines.right': False,
        'axes.linewidth': 0.8,
        'xtick.major.width': 0.8,
        'ytick.major.width': 0.8,
        'axes.grid': True,
        'axes.grid.axis': 'y',
        'grid.color': '0.88',
        'grid.linewidth': 0.6,
        'axes.axisbelow': True,
        'figure.figsize': (6.4, 4.4),
        'savefig.bbox': 'tight',
        'savefig.pad_inches': 0.02,
        'pdf.fonttype': 42,
    })
    print(f"Text rendering: {'LaTeX' if use_tex else 'matplotlib (Computer Modern maths)'}")
    return use_tex


USE_TEX = set_latex_style()
PCT = r'\%' if USE_TEX else '%'        # percent sign that works in both modes


def group_style(young, high):
    """Colour by skill, line style and marker by age."""
    color = HIGH_COLOR if high else LOW_COLOR
    return (color, '-', 'o') if young else (color, '--', 's')


def shade_crises(ax=None):
    ax = ax or plt.gca()
    for y in CRISES:
        ax.axvspan(y - 0.5, y + 0.5, color='0.9', lw=0, zorder=0)


def finish(fig, fname, title=None):
    if SHOW_TITLES and title:
        plt.title(title)
    plt.tight_layout()
    fig.savefig(os.path.join(OUT_DIR, fname))
    plt.close(fig)
    print(f'Saved {fname}')


def wquantile(x, w, qs):
    """Weighted quantiles."""
    i = np.argsort(x.values)
    xv, wv = x.values[i], w.values[i]
    c = np.cumsum(wv) / wv.sum()
    return np.interp(qs, c, xv)


def find_labels(var, all_labels):
    """Value-label dictionary for a variable (IPUMS names it var or var_lbl)."""
    for k, v in all_labels.items():
        if k.lower() == var or k.lower().startswith(var + '_'):
            return v
    return {}


def latex_grid(files_titles, caption, label):
    out = [r'\begin{figure}[htbp]', r'\centering']
    for i, (f, t) in enumerate(files_titles):
        out += [r'\begin{subfigure}[b]{0.48\textwidth}', r'\centering',
                rf'\includegraphics[width=\textwidth]{{{OUT_DIR}/{f}}}',
                rf'\caption{{{t}}}', r'\end{subfigure}']
        out.append(r'\hfill' if i % 2 == 0 else r'\par\medskip')
    out += [rf'\caption{{{caption}}}', rf'\label{{{label}}}', r'\end{figure}', '']
    return out


def latex_single(f, caption, label, width='0.75'):
    return [r'\begin{figure}[htbp]', r'\centering',
            rf'\includegraphics[width={width}\textwidth]{{{OUT_DIR}/{f}}}',
            rf'\caption{{{caption}}}', rf'\label{{{label}}}', r'\end{figure}', '']


TEX = ['% Requires \\usepackage{graphicx} and \\usepackage{subcaption}', '']


# ===========================================================================
# PART 1: CELL-LEVEL DATA
# ===========================================================================
df = pd.read_csv(CELLS_FILE).sort_values(['group', 'year']).reset_index(drop=True)

df['hpw0'] = df.hours0 / df.emp0                         # hours per native worker
df['hpw1'] = df.hours1 / df.emp1                         # hours per immigrant worker
df['imm_share_hours'] = df.hours1 / (df.hours0 + df.hours1)
df['gap_pct'] = 100 * (np.exp(df.lnrelw) - 1)            # immigrant wage gap in %

check = np.abs(np.log(df.wage1 / df.wage0) - df.lnrelw).max()
print(f'Max |ln(wage1/wage0) - lnrelw| = {check:.2e}')

YEARS = (df.year.min() - 0.5, df.year.max() + 0.5)


def plot_pair(d, col_nat, col_imm, ylabel, fname, title):
    """Foreign vs native over time for one group."""
    fig = plt.figure()
    shade_crises()
    plt.plot(d.year, d[col_imm], color=FOREIGN_COLOR, lw=2, marker='o', ms=4,
             label='Foreign')
    plt.plot(d.year, d[col_nat], color=NATIVE_COLOR, lw=2, ls='--', marker='s', ms=4,
             label='Native')
    plt.xlim(*YEARS)
    plt.xlabel('Survey year')
    plt.ylabel(ylabel)
    plt.legend(loc='upper left')
    finish(fig, fname, title)



# ===========================================================================
# DESCRIPTIVE TABLES IN LATEX
# ===========================================================================
ORDER = [(g, t[2]) for g, t in GROUPS.items()]   # (group name in data, short title)


def pct(x):
    return f'{x:.1f}'


# ---------------------------------------------------------------------------
# Table A: wages, gap, immigrant share and hours per worker, by period
# ---------------------------------------------------------------------------
PERIODS = [(1994, 2007, '1994--2007'), (2008, 2019, '2008--2019'), (2020, 2026, '2020--2026')]

lines = [r'\begin{table}[htbp]', r'\centering',
         r'\caption{Wages, relative supply and hours of immigrant and native workers}',
         r'\label{tab:descriptives}',
         r'\begin{tabular}{l*{6}{c}}', r'\toprule',
         r' & \multicolumn{3}{c}{Hourly wage} & Immigrant & '
         r'\multicolumn{2}{c}{Annual hours per worker} \\',
         r'\cmidrule(lr){2-4} \cmidrule(lr){6-7}',
         r' & Native (\$) & Immigrant (\$) & Gap (\%) & share of hours (\%) '
         r'& Native & Immigrant \\', r'\midrule']

for k, (y0, y1, lab) in enumerate(PERIODS):
    letter = 'ABC'[k]
    lines.append(rf'\multicolumn{{7}}{{l}}{{\textit{{Panel {letter}: survey years {lab}}}}} \\')
    for g, title in ORDER:
        d = df[(df.group == g) & df.year.between(y0, y1)]
        gap = 100 * (np.exp(d.lnrelw.mean()) - 1)
        lines.append(f'{title} & {d.wage0.mean():.2f} & {d.wage1.mean():.2f} & '
                     f'{pct(gap)} & {pct(100 * d.imm_share_hours.mean())} & '
                     f'{d.hpw0.mean():,.0f} & {d.hpw1.mean():,.0f} \\\\')
    if k < len(PERIODS) - 1:
        lines.append(r'\addlinespace')

lines += [r'\bottomrule', r'\end{tabular}',
          r'\par\vspace{4pt}',
          r'\begin{minipage}{0.95\textwidth}\footnotesize',
          r'\textit{Notes:} Averages over survey years within each period, computed from '
          r'age $\times$ skill $\times$ nativity cells (CPS ASEC, weighted by ASEC weights). '
          r'Wages are nominal hourly wages (wage bill divided by hours). The gap is '
          r'$100\,[\exp(\overline{\ln(\omega_f/\omega_n)}) - 1]$. Hours per worker are total '
          r'annual hours divided by employment. Survey year $t$ reports wages and hours of '
          r'year $t-1$. Young: 15--30; middle-aged: 31--64; high skill: BA or more.',
          r'\end{minipage}', r'\end{table}']

with open(os.path.join(OUT_DIR, 'table_descriptives.tex'), 'w') as f:
    f.write('\n'.join(lines))
print('Saved table_descriptives.tex')

# ---------------------------------------------------------------------------
# Table B: the pandemic, change between survey years 2020 and 2021
# (income years 2019 and 2020)
# ---------------------------------------------------------------------------
Y0, Y1 = 2020, 2021


def chg(a, b):
    return f'{100 * (b / a - 1):.1f}'


lines = [r'\begin{table}[htbp]', r'\centering',
         r'\caption{Change in employment, hours and wages during the pandemic '
         r'(survey years 2020 to 2021)}',
         r'\label{tab:pandemic}',
         r'\begin{tabular}{l*{6}{c}}', r'\toprule',
         r' & \multicolumn{2}{c}{Employment (\%)} & '
         r'\multicolumn{2}{c}{Hours per worker (\%)} & '
         r'\multicolumn{2}{c}{Hourly wage (\%)} \\',
         r'\cmidrule(lr){2-3} \cmidrule(lr){4-5} \cmidrule(lr){6-7}',
         r' & Native & Immigrant & Native & Immigrant & Native & Immigrant \\',
         r'\midrule']

for g, title in ORDER:
    a = df[(df.group == g) & (df.year == Y0)].iloc[0]
    b = df[(df.group == g) & (df.year == Y1)].iloc[0]
    lines.append(f'{title} & {chg(a.emp0, b.emp0)} & {chg(a.emp1, b.emp1)} & '
                 f'{chg(a.hpw0, b.hpw0)} & {chg(a.hpw1, b.hpw1)} & '
                 f'{chg(a.wage0, b.wage0)} & {chg(a.wage1, b.wage1)} \\\\')

lines += [r'\bottomrule', r'\end{tabular}',
          r'\par\vspace{4pt}',
          r'\begin{minipage}{0.95\textwidth}\footnotesize',
          r'\textit{Notes:} Percentage change between CPS ASEC survey years 2020 and 2021, '
          r'which report employment, hours and wages for 2019 and 2020. Employment counts '
          r'workers with earnings during the year (weighted). Hourly wages are nominal. '
          r'Rising average wages alongside falling hours reflect, in part, the exit of '
          r'lower-paid workers (a composition effect).',
          r'\end{minipage}', r'\end{table}']

with open(os.path.join(OUT_DIR, 'table_pandemic.tex'), 'w') as f:
    f.write('\n'.join(lines))
print('Saved table_pandemic.tex')

# ---------------------------------------------------------------------------
# Figures 1 and 4: wages and hours per worker, one figure per group
# ---------------------------------------------------------------------------
for g, (young, high, title, tag) in GROUPS.items():
    d = df[df.group == g]
    plot_pair(d, 'wage0', 'wage1', r'Hourly wage (nominal \$)',
              f'wagelevel{tag}.pdf', title)
    plot_pair(d, 'hpw0', 'hpw1', 'Annual hours per worker',
              f'hoursperworker{tag}.pdf', title)

TEX += latex_grid([(f'wagelevel{t[3]}.pdf', t[2]) for t in GROUPS.values()],
                  'Average hourly wages (nominal) of foreign and native workers by age '
                  'and skill, CPS ASEC survey years 1994--2026. Shaded years report '
                  'earnings for 2008 and 2020.', 'fig:wagelevels')
TEX += latex_grid([(f'hoursperworker{t[3]}.pdf', t[2]) for t in GROUPS.values()],
                  'Average annual hours per worker (total hours divided by employment), '
                  'foreign and native workers by age and skill.', 'fig:hoursperworker')

# ---------------------------------------------------------------------------
# Figure 2: immigrant-native wage gap
# ---------------------------------------------------------------------------
fig = plt.figure()
shade_crises()
for g, (young, high, title, tag) in GROUPS.items():
    d = df[df.group == g]
    color, ls, marker = group_style(young, high)
    plt.plot(d.year, d.gap_pct, color=color, ls=ls, marker=marker, ms=4, lw=1.8,
             label=title)
plt.axhline(0, color='0.3', lw=0.8)
plt.xlim(*YEARS)
plt.xlabel('Survey year')
plt.ylabel(f'Immigrant wage relative to natives ({PCT})')
plt.legend(loc='best', ncol=2)
finish(fig, 'wagegap.pdf', 'Immigrant-native wage gap')
TEX += latex_single('wagegap.pdf',
                    'Immigrant wage relative to native wage, by age and skill. '
                    'Shaded years report earnings for 2008 and 2020.', 'fig:wagegap')

# ---------------------------------------------------------------------------
# Figure 3: immigrant share of hours worked
# ---------------------------------------------------------------------------
fig = plt.figure()
shade_crises()
for g, (young, high, title, tag) in GROUPS.items():
    d = df[df.group == g]
    color, ls, marker = group_style(young, high)
    plt.plot(d.year, 100 * d.imm_share_hours, color=color, ls=ls, marker=marker,
             ms=4, lw=1.8, label=title)
plt.xlim(*YEARS)
plt.xlabel('Survey year')
plt.ylabel(f'Immigrant share of hours ({PCT})')
plt.legend(loc='upper left')
finish(fig, 'immigrantshare.pdf', 'Immigrant share of hours')
TEX += latex_single('immigrantshare.pdf',
                    'Immigrant share of total hours worked, by age and skill.',
                    'fig:immigrantshare')

# ---------------------------------------------------------------------------
# Figure 5: relative wage vs relative hours (descriptive, raw within-group fit)
# ---------------------------------------------------------------------------
fig = plt.figure()
for g, (young, high, title, tag) in GROUPS.items():
    d = df[df.group == g]
    color, ls, marker = group_style(young, high)
    plt.scatter(d.lnrelh, d.lnrelw, s=30, marker=marker, color=color, alpha=0.8,
                edgecolor='white', linewidth=0.5, label=title)
    b = np.polyfit(d.lnrelh, d.lnrelw, 1)
    xs = np.linspace(d.lnrelh.min(), d.lnrelh.max(), 50)
    plt.plot(xs, np.polyval(b, xs), color=color, ls=ls, lw=1.6)
plt.axhline(0, color='0.3', lw=0.8)
plt.xlabel(r'$\ln(l_{\mathrm{f}} / l_{\mathrm{n}})$')
plt.ylabel(r'$\ln(\omega_{\mathrm{f}} / \omega_{\mathrm{n}})$')
plt.legend(loc='best')
finish(fig, 'relw_relh.pdf', 'Relative wage and relative hours')
TEX += latex_single('relw_relh.pdf',
                    'Relative wage and relative hours of immigrants. Each point is one '
                    'survey year (1994--2026) for one age $\\times$ skill group. Lines are '
                    'raw within-group linear fits without year effects; they are '
                    'descriptive and do not estimate $\\sigma_N$.', 'fig:relwrelh')

# ---------------------------------------------------------------------------
# Table: mean gap by period and trend, with Newey-West standard errors
# ---------------------------------------------------------------------------
def hac_mean(x, lags=2):
    r = sm.OLS(x.values, np.ones(len(x))).fit(cov_type='HAC', cov_kwds={'maxlags': lags})
    return r.params[0], r.bse[0], r.pvalues[0]


def hac_trend(d, lags=2):
    X = sm.add_constant((d.year - d.year.min()).values)
    r = sm.OLS(d.lnrelw.values, X).fit(cov_type='HAC', cov_kwds={'maxlags': lags})
    return 10 * r.params[1], 10 * r.bse[1], r.pvalues[1]   # per decade


def stars(p):
    return '***' if p < 0.01 else '**' if p < 0.05 else '*' if p < 0.1 else ''


df['period'] = pd.cut(df.year, [1993, 2007, 2019, 2026],
                      labels=['1994-2007', '2008-2019', '2020-2026'])
rows = []
for g, (young, high, title, tag) in GROUPS.items():
    d = df[df.group == g]
    row = {'Group': title}
    m, se, p = hac_mean(d.lnrelw)
    row['All years'] = f'{m:.3f}{stars(p)} ({se:.3f})'
    for per, dp in d.groupby('period', observed=True):
        m, se, p = hac_mean(dp.lnrelw)
        row[per] = f'{m:.3f}{stars(p)} ({se:.3f})'
    t, tse, tp = hac_trend(d)
    row['Trend per decade'] = f'{t:.3f}{stars(tp)} ({tse:.3f})'
    rows.append(row)

table = pd.DataFrame(rows)
print('\nMean log immigrant-native wage gap (Newey-West SE in parentheses)')
print(table.to_string(index=False))
table.to_csv(os.path.join(OUT_DIR, 'table_wage_gap.csv'), index=False)
with open(os.path.join(OUT_DIR, 'table_wage_gap.tex'), 'w') as f:
    f.write(table.to_latex(index=False))


# ===========================================================================
# PART 2: MICRODATA (wage densities and quantile gaps)
# ===========================================================================
if os.path.exists(STATA_FILE):
    # Step 0: detect variables and codes from one row and the value labels
    with pd.read_stata(STATA_FILE, iterator=True, convert_categoricals=False) as rd:
        available = [c.lower() for c in rd.read(1).columns]
        all_labels = rd.value_labels()

    missing = [c for c in BASE_COLS if c not in available]
    nat_var = next((v for v in NATIVITY_CANDIDATES if v in available), None)
    edu_var = next((v for v in EDUC_CANDIDATES if v in available), None)
    if missing or nat_var is None or edu_var is None:
        print('Variables in your extract:\n', sorted(available))
        raise ValueError(
            f'Missing required columns: {missing}; nativity variable: {nat_var}; '
            f'education variable: {edu_var}. Check File 1 for the names it uses.')

    nat_labels = find_labels(nat_var, all_labels)
    if nat_var == 'nativity':
        imm_codes = [k for k, v in nat_labels.items() if 'foreign born' in str(v).lower()]
    else:  # citizen
        imm_codes = [k for k, v in nat_labels.items()
                     if 'naturalized' in str(v).lower() or 'not a citizen' in str(v).lower()]
    edu_labels = find_labels(edu_var, all_labels)
    ba_codes = [k for k, v in edu_labels.items() if 'bachelor' in str(v).lower()]
    if not imm_codes or not ba_codes:
        print(f'\nValue labels of {nat_var}:', nat_labels)
        print(f'Value labels of {edu_var}:', edu_labels)
        raise ValueError('Could not detect the immigrant or bachelor codes. '
                         'Set imm_codes and ba_threshold by hand, using File 1.')
    ba_threshold = min(ba_codes)

    print('\nDetected definitions (check these against File 1):')
    print(f'  Immigrant:  {nat_var} in {imm_codes} -> {[nat_labels[k] for k in imm_codes]}')
    print(f'  High skill: {edu_var} >= {ba_threshold} ({edu_labels[ba_threshold]})')
    MICRO_COLS = BASE_COLS + [nat_var, edu_var]

    # Step 1: convert to CSV in chunks (only once)
    if not os.path.exists(MICRO_FILE):
        print(f'\nConverting {STATA_FILE} to {MICRO_FILE} in chunks ...')
        first, n_kept = True, 0
        with pd.read_stata(STATA_FILE, convert_categoricals=False,
                           chunksize=CHUNK) as reader:
            for i, chunk in enumerate(reader):
                chunk.columns = chunk.columns.str.lower()
                chunk = chunk[MICRO_COLS]
                chunk = chunk[(chunk.asecflag == 1) & chunk.age.between(15, 64)]
                chunk.to_csv(MICRO_FILE, mode='w' if first else 'a',
                             header=first, index=False)
                first = False
                n_kept += len(chunk)
                if i % 10 == 0:
                    print(f'  chunk {i}: {n_kept:,} rows kept so far')
        print(f'Conversion done: {n_kept:,} rows written.')

    # Step 2: load only the years to plot and apply the sample restrictions
    parts = []
    for chunk in pd.read_csv(MICRO_FILE, usecols=MICRO_COLS, chunksize=1_000_000):
        parts.append(chunk[chunk.year.isin(DENSITY_YEARS)])
    cps = pd.concat(parts, ignore_index=True)
    del parts
    print(f'\nMicrodata loaded: {len(cps):,} rows for years {DENSITY_YEARS}')

    cps = cps[cps.asecflag == 1].copy()
    cps.loc[cps.year == 2014, 'asecwt'] /= 2
    # >>> Add File 1's classwkr filter here, for example:
    # cps = cps[cps.classwkr.isin([...])]

    cps = cps[cps.age.between(15, 64)]
    cps = cps[(cps.incwage > 0) & (cps.wkswork1 > 0) & (cps.uhrsworkly > 0)]
    cps['wage'] = cps.incwage / (cps.wkswork1 * cps.uhrsworkly)
    cps['lnw'] = np.log(cps.wage)
    cps['immigrant'] = cps[nat_var].isin(imm_codes)
    cps['high_skill'] = cps[edu_var] >= ba_threshold
    cps['young'] = cps.age <= 30

    lo = cps.groupby('year').lnw.transform(lambda s: s.quantile(0.01))
    hi = cps.groupby('year').lnw.transform(lambda s: s.quantile(0.99))
    cps = cps[(cps.lnw > lo) & (cps.lnw < hi)]

    print('\nWorkers by year and nativity after restrictions:')
    print(cps.groupby(['year', 'immigrant']).size().unstack())

    # Step 3: figures
    qs = np.arange(0.05, 0.96, 0.05)
    for year in DENSITY_YEARS:
        d = cps[cps.year == year]
        if d.empty:
            print(f'No microdata for survey year {year}, skipped')
            continue

        # Density figures: foreign vs native within each age x skill category
        for young, high, title, tag in GROUPS.values():
            xmin, xmax = DENSITY_XLIM[tag]
            cell = d[(d.young == young) & (d.high_skill == high)]
            bins = np.linspace(0, xmax, 41)
            if cell.wage.max() > xmax:
                bins = np.append(bins, cell.wage.max())

            fig = plt.figure()
            for s, color, lab in [(cell[cell.immigrant], FOREIGN_COLOR, 'Foreign'),
                                  (cell[~cell.immigrant], NATIVE_COLOR, 'Native')]:
                med = wquantile(s.wage, s.asecwt, [0.5])[0]
                label = rf'{lab} (median \${med:.2f})' if SHOW_MEDIANS else lab
                plt.hist(s.wage, bins=bins, weights=s.asecwt, alpha=0.7, color=color,
                         label=label, rwidth=0.85, density=True, edgecolor='none')
                if SHOW_MEDIANS:
                    plt.axvline(med, color=color, ls='--', lw=1.4)
            plt.xlim(xmin, xmax)
            plt.xlabel(r'Hourly wage (\$)')
            plt.ylabel('Probability Density')
            plt.legend(loc='upper right')
            finish(fig, f'wageagedensity{tag}_{year}.pdf', f'{title}, survey year {year}')

        TEX += latex_grid([(f'wageagedensity{t[3]}_{year}.pdf', t[2]) for t in GROUPS.values()],
                          f'Hourly wage densities of foreign and native workers by age and '
                          f'skill, CPS ASEC survey year {year}. Densities use ASEC weights; '
                          f'dashed lines mark weighted medians.', f'fig:density{year}')

        # Quantile-gap figure
        fig = plt.figure()
        for young, high, title, tag in GROUPS.values():
            cell = d[(d.young == young) & (d.high_skill == high)]
            im, na = cell[cell.immigrant], cell[~cell.immigrant]
            gap = wquantile(im.lnw, im.asecwt, qs) - wquantile(na.lnw, na.asecwt, qs)
            color, ls, marker = group_style(young, high)
            plt.plot(100 * qs, gap, color=color, ls=ls, marker=marker, ms=4.5, lw=1.8,
                     label=title)
        plt.axhline(0, color='0.3', lw=0.8)
        plt.xlim(0, 100)
        plt.xlabel('Percentile')
        plt.ylabel(r'$\ln \omega_{\mathrm{f}} - \ln \omega_{\mathrm{n}}$')
        plt.legend(loc='best')
        finish(fig, f'quantilegap_{year}.pdf', f'Survey year {year}')

        TEX += latex_single(f'quantilegap_{year}.pdf',
                            f'Immigrant--native log wage gap at each percentile of the wage '
                            f'distribution, by age and skill, CPS ASEC survey year {year}.',
                            f'fig:quantilegap{year}')
else:
    print(f'\n{STATA_FILE} not found: microdata figures skipped.')



import statsmodels.formula.api as smf

# ===========================================================================
# ELASTICITY OF SUBSTITUTION WITHIN EACH GROUP
# ===========================================================================
df['trend'] = df.year - df.year.min()
df['d2009'] = (df.year == 2009).astype(int)
df['d2021'] = (df.year == 2021).astype(int)


def sigma_from(b, se):
    """sigma_N = -1/beta, delta-method SE; not admissible if beta >= 0."""
    if b < 0:
        return -1 / b, se / b**2
    return np.nan, np.nan


def fmt_beta(b, se, p):
    return f'{b:.3f}{stars(p)} ({se:.3f})'


def fmt_sigma(s, sse):
    return 'n.a.' if np.isnan(s) else f'{s:.1f} ({sse:.1f})'


# ---------------------------------------------------------------------------
# (1) Separate regressions, one per group (33 years each, Newey-West SE)
# ---------------------------------------------------------------------------
SPECS = {
    'No controls':      'lnrelw ~ lnrelh',
    'Trend':            'lnrelw ~ lnrelh + trend',
    'Trend and crises': 'lnrelw ~ lnrelh + trend + d2009 + d2021',
}

rows = []
for g, (young, high, title, tag) in GROUPS.items():
    d = df[df.group == g]
    for spec, formula in SPECS.items():
        r = smf.ols(formula, data=d).fit(cov_type='HAC', cov_kwds={'maxlags': 2})
        b, se, p = r.params['lnrelh'], r.bse['lnrelh'], r.pvalues['lnrelh']
        s, sse = sigma_from(b, se)
        rows.append({'Group': title, 'Specification': spec,
                     'beta': b, 'se': se, 'p': p, 'sigma': s, 'sigma_se': sse,
                     'N': int(r.nobs)})

# ---------------------------------------------------------------------------
# (2) One regression: group-specific slopes, group and common year effects
# ---------------------------------------------------------------------------
r_int = smf.ols('lnrelw ~ C(group) + C(year) + lnrelh:C(group)',
                data=df).fit(cov_type='HC1')
for g, (young, high, title, tag) in GROUPS.items():
    name = next(k for k in r_int.params.index if 'lnrelh' in k and g in k)
    b, se, p = r_int.params[name], r_int.bse[name], r_int.pvalues[name]
    s, sse = sigma_from(b, se)
    rows.append({'Group': title, 'Specification': 'Common year effects',
                 'beta': b, 'se': se, 'p': p, 'sigma': s, 'sigma_se': sse,
                 'N': int(r_int.nobs)})

est = pd.DataFrame(rows)
est.to_csv(os.path.join(OUT_DIR, 'sigma_by_group.csv'), index=False)

# Readable tables: slope and implied sigma, groups in rows, specifications in columns
order = list(SPECS) + ['Common year effects']
titles = [t[2] for t in GROUPS.values()]
beta_tab = (est.assign(cell=[fmt_beta(b, s, p) for b, s, p in zip(est.beta, est.se, est.p)])
               .pivot(index='Group', columns='Specification', values='cell')
               .reindex(index=titles, columns=order))
sigma_tab = (est.assign(cell=[fmt_sigma(s, e) for s, e in zip(est.sigma, est.sigma_se)])
                .pivot(index='Group', columns='Specification', values='cell')
                .reindex(index=titles, columns=order))

print('\nSlope beta = -1/sigma_N by group (SE in parentheses)')
print(beta_tab.to_string())
print('\nImplied sigma_N by group (delta-method SE; n.a. if beta >= 0)')
print(sigma_tab.to_string())

with open(os.path.join(OUT_DIR, 'sigma_by_group.tex'), 'w') as f:
    f.write('% Slope beta = -1/sigma_N\n')
    f.write(beta_tab.to_latex())
    f.write('\n% Implied sigma_N\n')
    f.write(sigma_tab.to_latex())

# ---------------------------------------------------------------------------
# Figure: identifying variation within each group (net of trend and crises)
# By Frisch-Waugh-Lovell, the slope of each scatter equals that group's beta
# in the 'Trend and crises' specification.
# ---------------------------------------------------------------------------
for g, (young, high, title, tag) in GROUPS.items():
    d = df[df.group == g].copy()
    d['res_w'] = smf.ols('lnrelw ~ trend + d2009 + d2021', data=d).fit().resid
    d['res_h'] = smf.ols('lnrelh ~ trend + d2009 + d2021', data=d).fit().resid
    b = est.query('Group == @title and Specification == "Trend and crises"').beta.iloc[0]
    s = -1 / b if b < 0 else np.nan
    d = d[~d.year.isin(CRISES)]          # crisis years sit at (0, 0) by construction

    color, ls, marker = group_style(young, high)
    fig = plt.figure()
    plt.scatter(d.res_h, d.res_w, s=34, marker=marker, color=color, alpha=0.85,
                edgecolor='white', linewidth=0.5)
    xs = np.linspace(d.res_h.min(), d.res_h.max(), 50)
    lab = (rf'$\hat\beta = {b:.3f}$, $\hat\sigma_N = {s:.1f}$' if b < 0
           else rf'$\hat\beta = {b:.3f}$ ($\sigma_N$ not admissible)')
    plt.plot(xs, b * xs, color='0.2', lw=1.6, label=lab)
    plt.axhline(0, color='0.3', lw=0.8)
    plt.axvline(0, color='0.3', lw=0.8)
    plt.xlabel(r'$\ln(l_{\mathrm{f}} / l_{\mathrm{n}})$, net of trend and crises')
    plt.ylabel(r'$\ln(\omega_{\mathrm{f}} / \omega_{\mathrm{n}})$, net')
    plt.legend(loc='best')
    finish(fig, f'sigmawithin{tag}.pdf', title)

TEX += latex_grid([(f'sigmawithin{t[3]}.pdf', t[2]) for t in GROUPS.values()],
                  'Relative wage and relative hours of immigrants within each age '
                  '$\\times$ skill group, after removing a group-specific linear trend '
                  'and dummies for survey years 2009 and 2021. The slope of each line '
                  'equals the group-specific estimate of $-1/\\sigma_N$.',
                  'fig:sigmawithin')
# ===========================================================================
# PART 3: LATEX FILE WITH ALL FIGURES
# ===========================================================================
with open(os.path.join(OUT_DIR, 'figures_all.tex'), 'w') as f:
    f.write('\n'.join(TEX))
print('\nSaved figures_all.tex')
print('Done.')