/*=============================================================================
  OP_reference_year_shares_REF2025_classwkr_1994_2026.do
  Reference-year labour distribution parameters (alpha, phi, vartheta),
  national level, CPS ASEC 1994-2026, CLASSWKR version, reference year 2025.

  Input (made by OP_levelN_classwkr_1994_2026.do):
    data_clean/cells_national_classwkr_1994_2026.dta
  Output:
    tables/reference_year_shares_REF2025_classwkr_1994_2026.tex
    logs/OP_reference_year_shares_REF2025_classwkr_1994_2026.log
=============================================================================*/

version 15
clear all
set more off
capture log close

* ---- 0. SETTINGS ------------------------------------------------------------
* Paths
if "$ROOT" == "" global ROOT "D:/Internship 3"   // fallback when run alone (a master do-file may set ROOT first)
global OUT  "$ROOT/data_clean"
global TABS "$ROOT/tables"
global LOGS "$ROOT/logs"

global TAG "classwkr"
global Y0  1994
global Y1  2026
global RUN "REF2025"
global REFYEAR 2025              // reference year; AUTO would pick the year with the most respondents
* 2025 is the ASEC survey year, so hours and weeks refer to calendar year 2024.

capture mkdir "$TABS"
capture mkdir "$LOGS"

log using "$LOGS/OP_reference_year_shares_${RUN}_${TAG}_${Y0}_${Y1}.log", text replace

di as text "Run started: `c(current_date)' `c(current_time)'   VERSION: $RUN"

use "$OUT/cells_national_${TAG}_${Y0}_${Y1}.dta", clear

*-----------------------------------------------------------------------------
* 0. Checks: coding, and that the file really covers the 1994-2026 window
*-----------------------------------------------------------------------------
quietly levelsof age_cat,   local(la)
quietly levelsof skill_lev, local(ls)
quietly levelsof immigrant, local(li)
di as text "age_cat: `la'   skill_lev: `ls'   immigrant: `li'"
assert "`la'" == "1 2" & "`ls'" == "1 2" & "`li'" == "0 1"   // 1=young 2=middle; 1=high 2=low; 1=foreign-born

quietly summ year
di as text "Years in file: " r(min) " to " r(max)
if r(min) > $Y0 | r(max) < $Y1 {
    di as error "cells_national_${TAG}_${Y0}_${Y1}.dta does not cover $Y0-$Y1. Rebuild it on the 1994-2026 data first."
    exit 459
}
quietly levelsof year
local ny : word count `r(levels)'
assert `ny' == $Y1 - $Y0 + 1                       // no missing years

*-----------------------------------------------------------------------------
* 1. Reference year. Largest-sample ranking is shown for information only.
*-----------------------------------------------------------------------------
preserve
collapse (sum) nobs hours emp, by(year)
gsort -nobs
di as text _n "Years ranked by number of survey respondents (nobs), top 5 and the reference year:"
list year nobs hours emp in 1/5, noobs
local best = year[1]
list year nobs hours emp if year == $REFYEAR, noobs
restore

if "$REFYEAR" == "AUTO" local ry = `best'
else local ry = $REFYEAR
assert inrange(`ry', $Y0, $Y1)
di as result _n "Reference year used: `ry'"

keep if year == `ry'
assert _N == 8                                     // 2 age x 2 skill x 2 nativity
assert hours > 0 & emp > 0

*-----------------------------------------------------------------------------
* 2. Shares, step by step
*    (a) total labour input of each age group
*    (b) alpha = young total / (young + middle-aged total)
*    (c) each skill x nativity group divided by ITS OWN age-group total
*    (d) check: each age group's four shares sum to 1
*    Scalars: sh_<measure>_<age><skill><foreign>, e.g. sh_hours_110 =
*    young (1), high skilled (1), native (0) share of young hours.
*-----------------------------------------------------------------------------
foreach m in hours emp {

    quietly summ `m' if age_cat == 1
    scalar Hy = r(sum)
    quietly summ `m' if age_cat == 2
    scalar Hm = r(sum)
    scalar alpha_`m' = Hy / (Hy + Hm)

    foreach a in 1 2 {
        local tot = cond(`a' == 1, scalar(Hy), scalar(Hm))
        foreach s in 1 0 {
            foreach i in 0 1 {
                quietly summ `m' if age_cat==`a' & skill_lev==cond(`s'==1,1,2) & immigrant==`i'
                scalar sh_`m'_`a'`s'`i' = r(sum) / `tot'
            }
        }
        assert abs(sh_`m'_`a'10 + sh_`m'_`a'11 + sh_`m'_`a'00 + sh_`m'_`a'01 - 1) < 1e-10
    }

    di as text _n "=========== Reference year `ry', measure: `m' ==========="
    di as text "alpha  (young share of the two age groups)  = " %7.4f scalar(alpha_`m')
    di as text "1-alpha (middle-aged share)                 = " %7.4f 1 - scalar(alpha_`m')
    di as text _n "Within YOUNG (phi); the four sum to 1"
    di as text "  phi_h,n  high skilled, native   = " %7.4f scalar(sh_`m'_110)
    di as text "  phi_h,f  high skilled, foreign  = " %7.4f scalar(sh_`m'_111)
    di as text "  phi_l,n  low skilled,  native   = " %7.4f scalar(sh_`m'_100)
    di as text "  phi_l,f  low skilled,  foreign  = " %7.4f scalar(sh_`m'_101)
    di as text _n "Within MIDDLE-AGED (th); the four sum to 1"
    di as text "  th_h,n   high skilled, native   = " %7.4f scalar(sh_`m'_210)
    di as text "  th_h,f   high skilled, foreign  = " %7.4f scalar(sh_`m'_211)
    di as text "  th_l,n   low skilled,  native   = " %7.4f scalar(sh_`m'_200)
    di as text "  th_l,f   low skilled,  foreign  = " %7.4f scalar(sh_`m'_201)
}

*-----------------------------------------------------------------------------
* 3. LaTeX table: Hours and Employment side by side
*    Uses the scalars created in section 2.
*-----------------------------------------------------------------------------
capture file close fh
file open fh using "$TABS/reference_year_shares_${RUN}_${TAG}_${Y0}_${Y1}.tex", write replace

file write fh "\begin{table}[htbp]\centering" _n
file write fh "\caption{Labour distribution parameters, reference year `ry' (CLASSWKR, data $Y0--$Y1)\label{tab:refyear-${RUN}}}" _n
file write fh "\begin{tabular}{llcc}" _n "\toprule" _n
file write fh "Parameter & Group & Hours & Employment \\" _n "\midrule" _n

file write fh "\$\alpha\$ & Young / (young + middle-aged) & " %6.4f (scalar(alpha_hours)) " & " %6.4f (scalar(alpha_emp)) " \\" _n
file write fh "\midrule" _n

file write fh "\multicolumn{4}{l}{\textit{Within young (sums to 1)}} \\" _n
file write fh "\$\varphi_{h,n}\$ & High skilled, native & "       %6.4f (scalar(sh_hours_110)) " & " %6.4f (scalar(sh_emp_110)) " \\" _n
file write fh "\$\varphi_{h,f}\$ & High skilled, foreign-born & "  %6.4f (scalar(sh_hours_111)) " & " %6.4f (scalar(sh_emp_111)) " \\" _n
file write fh "\$\varphi_{l,n}\$ & Low skilled, native & "         %6.4f (scalar(sh_hours_100)) " & " %6.4f (scalar(sh_emp_100)) " \\" _n
file write fh "\$\varphi_{l,f}\$ & Low skilled, foreign-born & "    %6.4f (scalar(sh_hours_101)) " & " %6.4f (scalar(sh_emp_101)) " \\" _n
file write fh "\midrule" _n

file write fh "\multicolumn{4}{l}{\textit{Within middle-aged (sums to 1)}} \\" _n
file write fh "\$\vartheta_{h,n}\$ & High skilled, native & "      %6.4f (scalar(sh_hours_210)) " & " %6.4f (scalar(sh_emp_210)) " \\" _n
file write fh "\$\vartheta_{h,f}\$ & High skilled, foreign-born & " %6.4f (scalar(sh_hours_211)) " & " %6.4f (scalar(sh_emp_211)) " \\" _n
file write fh "\$\vartheta_{l,n}\$ & Low skilled, native & "        %6.4f (scalar(sh_hours_200)) " & " %6.4f (scalar(sh_emp_200)) " \\" _n
file write fh "\$\vartheta_{l,f}\$ & Low skilled, foreign-born & "  %6.4f (scalar(sh_hours_201)) " & " %6.4f (scalar(sh_emp_201)) " \\" _n
file write fh "\bottomrule" _n "\end{tabular}" _n

file write fh "\par\vspace{2pt}\begin{minipage}{0.9\linewidth}\footnotesize" _n
file write fh "\emph{Notes:} Shares of total annual hours (and, in the second column, employment) in survey year `ry' (calendar year `=`ry'-1'). " _n
file write fh "CPS ASEC, national; all workers aged 15--64 with positive weeks and usual hours, not restricted to wage and salary workers. " _n
file write fh "Young = 15--30, middle-aged = 31--64; high skilled = BA or more. " _n
file write fh "These are labour-input shares, not the CES productivity weights." _n
file write fh "\end{minipage}" _n "\end{table}" _n
file close fh

di as text _n "Run finished: `c(current_date)' `c(current_time)'   VERSION: $RUN"
log close
