*==============================================================================
* OP_n-2_TABLES_9_9d_9e_classwkr_1994_2026.do
* Level N-2 (young vs middle-aged), crisis dummies for ASEC SURVEY YEARS 2009 and 2021
* (income years 2008, 2020). Three tables:
*   T9  = Part 2: N=33 contrasts, without and with the crisis dummies
*   T9d = Part 3: N=66, year FE replaced by plain crisis dummies (with and without a trend)
*   T9e = Part 4: T9d plus a trend-only column
* The N=66 baseline (A0) is run only to check the N=33 slope against it.
* Input : cells_levelN2_CORE_classwkr_1994_2026_D_thimp.dta (level N-1 CORE run, step C5)
* Output: levelN2_T9_N33_2009_2021_${STAMP}.tex, levelN2_T9d_2009_2021_${STAMP}.tex,
*         levelN2_T9e_trend_${STAMP}.tex
* Requires: ssc install estout
*==============================================================================
clear all
set more off
if "$ROOT" == "" global ROOT "D:/Internship 3"      // fallback when run alone (a master do-file may set ROOT first)
capture mkdir "$ROOT/data_clean"
capture mkdir "$ROOT/tables"
capture mkdir "$ROOT/logs"
capture log close
log using "$ROOT/logs/OP_n-2_TABLES_9_9d_9e_classwkr_1994_2026.log", replace text

global DATA    "$ROOT/data_clean/cells_levelN2_CORE_classwkr_1994_2026_D_thimp.dta"
global TABS    "$ROOT/tables"
global STAMP   "20261120"
global RUNDATE "20 Nov 2026"

di as text "Run started: `c(current_date)' `c(current_time)'   (tables dated $RUNDATE)"
di as text "Input: $DATA"

*------------------------------------------------------------------------------
* Helper: first stage and second stage of ONE IV specification (CTRL optional)
*------------------------------------------------------------------------------
capture program drop fsss
program define fsss
    syntax varlist(min=3 max=3) [if] [aweight/], TAG(string) [CTRL(string)]
    tokenize `varlist'
    local y `1'
    local x `2'
    local z `3'
    local wt ""
    if "`exp'" != "" local wt "[aw=`exp']"

    // first stage: x on instrument + controls (same sample, weights, robust SE)
    quietly reg `x' `z' `ctrl' `wt' `if', vce(robust)
    quietly test `z'                      // test of the instrument
    estadd scalar F1 = r(F)
    estimates store `tag'_fs

    // second stage: 2SLS
    quietly ivregress 2sls `y' (`x' = `z') `ctrl' `wt' `if', vce(robust)   // second stage
    quietly estat firststage
    matrix FS = r(singleresults)
    estadd scalar F1    = FS[1,4]         // robust first-stage F
    estadd scalar pR2   = FS[1,3]         // partial R2 of the instrument
    estadd scalar sigma = -1/_b[`x']      // implied sigma
    estimates store `tag'_ss
end

*==============================================================================
* PART 1. N=66 BASELINE (year FE + age FE), used only to check the N=33 slope
*==============================================================================
use "$DATA", clear
quietly levelsof year
assert r(r) == 33
assert _N == 66                      // 2 age groups x 33 years

fsss lnw_age lnL_age lnHimm_age [aw=empcell], tag(A0) ctrl(i.year i.age_cat)
quietly estimates restore A0_ss
scalar b66 = _b[lnL_age]
di as text "N=66 baseline: slope " %9.4f _b[lnL_age] "   SE " %10.6f _se[lnL_age]
di as text "check, baseline slope (reference -0.0238): " %9.4f b66 "   " cond(abs(b66 + 0.0238) < 0.0005, "OK", "MISMATCH")

*==============================================================================
* PART 2. TABLE 9, N = 33: same regression, one contrast per year
*   d ln w = const - (1/sigma_age) d ln L + error. Year effects cancel; the age FE
*   become the constant. With weights 1/(1/w_Y + 1/w_M) the SLOPE equals Part 1;
*   the SE is larger (33 independent contrasts). A crisis dummy now enters directly,
*   as a plain dummy in the differenced regression.
*==============================================================================
use "$DATA", clear
keep year age_cat lnw_age lnL_age lnHimm_age empcell
reshape wide lnw_age lnL_age lnHimm_age empcell, i(year) j(age_cat)    // 1 = young, 2 = middle-aged
assert _N == 33

gen double dw = lnw_age1    - lnw_age2
gen double dL = lnL_age1    - lnL_age2
gen double dH = lnHimm_age1 - lnHimm_age2
gen double wt = 1 / (1/empcell1 + 1/empcell2)

fsss dw dL dH [aw=wt], tag(B0)
quietly estimates restore B0_ss
di as text "check, N=33 slope equals N=66 slope: " %9.4f _b[dL] " vs " %9.4f b66 "   " cond(abs(_b[dL] - b66) < 1e-5, "OK", "MISMATCH")

* crisis dummies, survey years 2009 and 2021 (income years 2008 and 2020)
gen byte cr1 = (year == 2009)
gen byte cr2 = (year == 2021)
fsss dw dL dH [aw=wt], tag(B2) ctrl(cr1 cr2)

di as text _n "=== TABLE 9 (N=33), survey years 2009 and 2021  [$RUNDATE] ==="
esttab B0_fs B0_ss B2_fs B2_ss, keep(dH dL cr1 cr2) order(dH dL cr1 cr2) ///
    b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("1st: no dummies" "2nd: no dummies" "1st: 2009,2021" "2nd: 2009,2021") ///
    stats(F1 pR2 sigma N, labels("First-stage F" "Partial R2" "Implied sigma_age" "Observations") fmt(2 3 2 0))

esttab B0_fs B0_ss B2_fs B2_ss using "$TABS/levelN2_T9_N33_2009_2021_${STAMP}.tex", ///
    replace booktabs nonotes substitute(\_ _) keep(dH dL cr1 cr2) order(dH dL cr1 cr2) b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("1st stage" "2SLS" "1st stage" "2SLS") ///
    mgroups("(1) No dummies" "(2) + crisis dummies (2009, 2021)", ///
        pattern(1 0 1 0) prefix(\multicolumn{@span}{c}{) suffix(}) span erepeat(\cmidrule(lr){@span})) ///
    coeflabels(dH "ln imm. hours (instrument)" dL "Diff. ln(\$L_{at}\$) (CES composite)" ///
        cr1 "Dummy, first crisis year (2009)" cr2 "Dummy, second crisis year (2021)") ///
    stats(F1 pR2 sigma N, labels("First-stage F" "Partial \$R^2\$" "Implied \$\sigma_{age}\$" "Observations") fmt(2 3 2 0)) ///
    title("Level N-2 (N=33): one young-minus-middle-aged contrast per year, with crisis dummies for survey years 2009 and 2021 (CLASSWKR, 1994--2026; run $RUNDATE)\label{tab:n2-9-n33}") ///
    addnotes("Every variable is the young (15--30) minus the middle-aged (31--64) value of the same year, so there are 33 observations (one per year). With year and age effects, the N=66 regression is exactly this differenced regression with a constant and weights \$1/(1/w_{young}+1/w_{mid})\$: the slope is unchanged (\$-0.024\$) and only the SE is larger (0.045 \$\to\$ 0.060). ASEC survey year \$t\$ reports wages and hours for year \$t-1\$, so the 2008 and 2020 crises appear in survey years 2009 and 2021. The SE of a single-year dummy is not informative (its observation is fitted exactly). Robust SE in parentheses. * \$p<0.10\$, ** \$p<0.05\$, *** \$p<0.01\$.")

*==============================================================================
* PART 3. TABLE 9d, N = 66: plain crisis dummies (survey years 2009, 2021), year FE DROPPED
*   No N=33 version exists: plain dummies and a trend are the same for both age
*   groups, so they cancel in the young-minus-middle-aged difference.
*==============================================================================
use "$DATA", clear
assert _N == 66

foreach v in cr1 cr2 t {
    capture drop `v'
}
gen byte cr1 = (year == 2009)
gen byte cr2 = (year == 2021)
gen double t = year - 1994            // linear time trend

* (a) age FE + crisis dummies only, no year FE
fsss lnw_age lnL_age lnHimm_age [aw=empcell], tag(E1) ctrl(i.age_cat cr1 cr2)
* (b) age FE + linear trend + crisis dummies, no year FE
fsss lnw_age lnL_age lnHimm_age [aw=empcell], tag(E2) ctrl(i.age_cat t cr1 cr2)

di as text _n "=== TABLE 9d, survey years 2009 and 2021 (N=66)  [$RUNDATE] ==="
esttab E1_fs E1_ss E2_fs E2_ss, keep(lnHimm_age lnL_age cr1 cr2 t) order(lnHimm_age lnL_age cr1 cr2 t) ///
    b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("1st: dummies" "2nd: dummies" "1st: trend+dummies" "2nd: trend+dummies") ///
    stats(F1 pR2 sigma N, labels("First-stage F" "Partial R2" "Implied sigma_age" "Observations") fmt(2 3 2 0))

esttab E1_fs E1_ss E2_fs E2_ss using "$TABS/levelN2_T9d_2009_2021_${STAMP}.tex", ///
    replace booktabs nonotes substitute(\_ _) ///
    keep(lnHimm_age lnL_age cr1 cr2 t) order(lnHimm_age lnL_age cr1 cr2 t) b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("1st stage" "2SLS" "1st stage" "2SLS") ///
    mgroups("(1) Age FE + dummies" "(2) Age FE + trend + dummies", pattern(1 0 1 0) ///
        prefix(\multicolumn{@span}{c}{) suffix(}) span erepeat(\cmidrule(lr){@span})) ///
    coeflabels(lnHimm_age "ln imm. hours (instrument)" lnL_age "ln(\$L_{at}\$) (CES composite)" ///
        cr1 "Dummy, survey year 2009" cr2 "Dummy, survey year 2021" t "Linear trend (years since 1994)") ///
    stats(F1 pR2 sigma N, labels("First-stage F" "Partial \$R^2\$" "Implied \$\sigma_{age}\$" "Observations") fmt(2 3 2 0)) ///
    title("Level N-2 with plain crisis dummies (survey years 2009, 2021), year effects dropped (CLASSWKR, 1994--2026; run $RUNDATE)\label{tab:n2-9d}") ///
    addnotes("ASEC survey year \$t\$ reports wages and hours of year \$t-1\$, so the 2008 and 2020 crises appear in survey years 2009 and 2021. Year fixed effects are replaced by plain dummies, with and without a linear trend; age fixed effects, employment weights and robust SE throughout. The slope on ln \$L_{at}\$ is positive, so the implied \$\sigma_{age}\$ is negative and not admissible. Wages are in current (nominal) dollars and are not deflated: this is harmless in the specifications with year effects, which absorb the common price level, but in this table, where year effects are dropped, nominal wage growth is not absorbed. These columns are therefore exploratory checks of specifications without year effects, not preferred estimates. N=66 only. * \$p<0.10\$, ** \$p<0.05\$, *** \$p<0.01\$.")

*==============================================================================
* PART 4. TABLE 9e: TREND ONLY (age FE + linear trend, NO crisis dummies, no year FE)
*   Trend-only has no dummies, so the crisis timing does not matter.
*==============================================================================
use "$DATA", clear
assert _N == 66

capture drop t
gen double t = year - 1994

di as text _n "==== TREND ONLY: age FE + linear trend, no crisis dummies ===="
ivregress 2sls lnw_age (lnL_age = lnHimm_age) i.age_cat c.t [aw=empcell], vce(robust)
estat firststage

* same regression stored as first stage | second stage for the table
fsss lnw_age lnL_age lnHimm_age [aw=empcell], tag(T1) ctrl(i.age_cat t)

di as text _n "=== TABLE 9e: trend only, alongside the 9d columns  [$RUNDATE] ==="
esttab E1_fs E1_ss E2_fs E2_ss T1_fs T1_ss, keep(lnHimm_age lnL_age cr1 cr2 t) order(lnHimm_age lnL_age cr1 cr2 t) ///
    b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("1st: dummies" "2nd: dummies" "1st: trend+dummies" "2nd: trend+dummies" "1st: trend only" "2nd: trend only") ///
    stats(F1 pR2 sigma N, labels("First-stage F" "Partial R2" "Implied sigma_age" "Observations") fmt(2 3 2 0))

esttab E1_fs E1_ss E2_fs E2_ss T1_fs T1_ss using "$TABS/levelN2_T9e_trend_${STAMP}.tex", ///
    replace booktabs nonotes substitute(\_ _) ///
    keep(lnHimm_age lnL_age cr1 cr2 t) order(lnHimm_age lnL_age cr1 cr2 t) b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("1st stage" "2SLS" "1st stage" "2SLS" "1st stage" "2SLS") ///
    mgroups("(1) Age FE + dummies" "(2) Age FE + trend + dummies" "(3) Age FE + trend only", pattern(1 0 1 0 1 0) ///
        prefix(\multicolumn{@span}{c}{) suffix(}) span erepeat(\cmidrule(lr){@span})) ///
    coeflabels(lnHimm_age "ln imm. hours (instr.)" lnL_age "ln(\$L_{at}\$) (CES comp.)" ///
        cr1 "Dummy, survey 2009" cr2 "Dummy, survey 2021" t "Linear trend (since 1994)") ///
    stats(F1 pR2 sigma N, labels("First-stage F" "Partial \$R^2\$" "Implied \$\sigma_{age}\$" "Observations") fmt(2 3 2 0)) ///
    title("Level N-2: linear trend with and without crisis dummies (survey years 2009, 2021), year effects dropped (CLASSWKR, 1994--2026; run $RUNDATE)\label{tab:n2-9e}") ///
    addnotes("Columns (1)--(2) replace the year effects by plain crisis dummies (survey years 2009, 2021), without and with a linear trend; column (3) keeps the age fixed effects and the linear trend and removes both crisis dummies. Year fixed effects are dropped in all columns; employment weights and robust SE throughout. Wages are in current (nominal) dollars and are not deflated: this is harmless in the specifications with year effects, which absorb the common price level, but in this table, where year effects are dropped, nominal wage growth is not absorbed. These columns are therefore exploratory checks of specifications without year effects, not preferred estimates. N=66 only. The trend-only column contains no crisis dummies, so it does not depend on which years are treated as crisis years. * \$p<0.10\$, ** \$p<0.05\$, *** \$p<0.01\$.")

di as text _n "Tables written to $TABS (stamp $STAMP): T9_N33_2009_2021, T9d_2009_2021, T9e_trend"
di as text _n "Run finished: `c(current_date)' `c(current_time)'"
log close