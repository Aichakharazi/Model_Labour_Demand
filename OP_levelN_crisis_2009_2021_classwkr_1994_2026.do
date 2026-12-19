*==============================================================================
* OP_levelN_crisis_2009_2021_classwkr_1994_2026.do
* Level N, separate regressions by group, with dummies for ASEC survey years
* 2009 and 2021 (income years 2008 and 2020)  ->  Table 4a
* Input : data_clean/cells_levelN_classwkr_1994_2026.dta (4 groups x 33 years)
* Output: tables/levelN_separate_CRISIS_2009_2021_classwkr_1994_2026_${STAMP}.tex
*==============================================================================
clear all
set more off
if "$ROOT" == "" global ROOT "D:/Internship 3"      // set by 00_RUN_ALL.do; fallback when run alone
capture mkdir "$ROOT/data_clean"
capture mkdir "$ROOT/tables"
capture mkdir "$ROOT/logs"
capture log close
log using "$ROOT/logs/OP_levelN_crisis_2009_2021_classwkr_1994_2026.log", replace text

global DATA    "$ROOT/data_clean/cells_levelN_classwkr_1994_2026.dta"
global TABS    "$ROOT/tables"
global STAMP   "20261118"
global RUNDATE "18 Nov 2026"

di as text "Run started: `c(current_date)' `c(current_time)'   (tables dated $RUNDATE)"
di as text "Input: $DATA"

*------------------------------------------------------------------------------
* 1. LOAD AND CHECK 
*------------------------------------------------------------------------------
use "$DATA", clear
assert inrange(group, 1, 4)
assert !missing(lnrelw, lnrelh, empcell)
tab group
quietly levelsof year
local ny : word count `r(levels)'
assert `ny' == 33
assert _N == 4 * `ny'
di as result "Years: `ny'   cells: " _N

* drop each variable separately: "capture drop cr1 cr2" drops nothing if one is missing
foreach v in cr1 cr2 {
    capture drop `v'
}
local gn1 "Young, high-skilled"
local gn2 "Young, low-skilled"
local gn3 "Middle-aged, high-skilled"
local gn4 "Middle-aged, low-skilled"

* reference slopes from the baseline run, used for the check in Part A
local ref1  0.1478602
local ref2 -0.0720805
local ref3  0.1532730
local ref4 -0.0064937

*==============================================================================
* PART A. BASELINE (Table 4): constant only, no dummies. Used only to check the
*         data against the reference slopes; not exported here.
*==============================================================================
forvalues g = 1/4 {
    di as text _n "---- A. Group `g': `gn`g'' ----"
    reg lnrelw lnrelh [aw=empcell] if group == `g', vce(robust)
    estadd scalar sigma_raw = -1/_b[lnrelh]
    estimates store sep`g'
    di as text "  check vs 11 Nov log: " %9.7f _b[lnrelh] " vs `ref`g''   " ///
        cond(abs(_b[lnrelh] - `ref`g'') < 1e-6, "OK", "MISMATCH")
}
estimates table sep1 sep2 sep3 sep4, keep(lnrelh) b(%9.4f) se(%9.4f) stats(N r2 sigma_raw)

*==============================================================================
* PART B. CRISIS DUMMIES, SURVEY YEARS 2009 AND 2021 (income years 2008 and 2020)
*==============================================================================
gen byte cr1 = (year == 2009)
gen byte cr2 = (year == 2021)
forvalues g = 1/4 {
    di as text _n "---- B. Group `g': `gn`g''   + dummies 2009, 2021 ----"
    reg lnrelw lnrelh cr1 cr2 [aw=empcell] if group == `g', vce(robust)
    estadd scalar sigma_raw = -1/_b[lnrelh]
    quietly test cr1 cr2
    estadd scalar p_dum = r(p)
    estimates store cB`g'
}
estimates table cB1 cB2 cB3 cB4, keep(lnrelh cr1 cr2) b(%9.4f) se(%9.4f) stats(N r2 sigma_raw p_dum)

*==============================================================================
* TABLE 4a (.tex, dated)
*==============================================================================
esttab cB1 cB2 cB3 cB4 using "$TABS/levelN_separate_CRISIS_2009_2021_classwkr_1994_2026_${STAMP}.tex", ///
    replace booktabs nonotes substitute(\_ _) keep(lnrelh cr1 cr2) order(lnrelh cr1 cr2) nonumbers b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    coeflabels(lnrelh "ln(\$H_{imm}/H_{nat}\$)" cr1 "Dummy, survey year 2009" cr2 "Dummy, survey year 2021") ///
    mgroups("Young (15--30)" "Middle-aged (31--64)", pattern(1 0 1 0) prefix(\multicolumn{@span}{c}{) suffix(}) span erepeat(\cmidrule(lr){@span})) ///
    mtitles("(1) High skill" "(2) Low skill" "(3) High skill" "(4) Low skill") ///
    stats(sigma_raw r2 N, labels("Implied \$\sigma_N\$" "\$R^2\$" "Observations") fmt(1 3 0)) ///
    title("Table 4a: Separate regressions by group with crisis dummies for survey years 2009 and 2021 (income years 2008 and 2020) (CLASSWKR)\label{tab:levelN-separate-crisis-a}") ///
    addnotes("OLS, as in Table 4, plus dummies for survey years 2009 and 2021. ASEC survey year \$t\$ reports wages and hours of year \$t-1\$, so the 2008 and 2020 crises appear in survey years 2009 and 2021." ///
             "Each dummy absorbs one observation; the slope is estimated from the remaining 31 years. The SE of a dummy is not informative (its observation is fitted exactly)." ///
             "A positive coefficient implies a negative \$\sigma_N\$ (not identified); an implied \$\sigma_N\$ from a slope close to zero is unbounded and not informative." ///
             "Weights: cell employment. Robust SE in parentheses." ///
             "* \$p<0.10\$, ** \$p<0.05\$, *** \$p<0.01\$.")


di as text _n "Run finished: `c(current_date)' `c(current_time)'"
log close