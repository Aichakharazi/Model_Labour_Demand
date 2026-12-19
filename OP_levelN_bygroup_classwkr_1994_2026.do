*==============================================================================
* OP_levelN_bygroup_classwkr_1994_2026.do
* Level N (immigrants vs natives), SEPARATE regressions by group -> Table 4
* (plus pooled robustness check with group-specific slopes and year effects).

* Input : cells_levelN_${TAG}.dta (132 cells = 4 groups x 33 survey years)
* Output: levelN_separate_${TAG}.tex        (Table 4)
*         levelN_bygroup_sigma_${TAG}.tex   (pooled robustness table)
* Globals below are inferred from the log (the log shows only $TAG and the paths).
*==============================================================================
clear all
set more off
if "$ROOT" == "" global ROOT "D:/Internship 3"      // set by 00_RUN_ALL.do; fallback when run alone
capture mkdir "$ROOT/data_clean"
capture mkdir "$ROOT/tables"
capture mkdir "$ROOT/logs"
global TAG  "classwkr_1994_2026"
global OUT  "$ROOT/data_clean"
global TABS "$ROOT/tables"
capture log close
log using "$ROOT/logs/OP_levelN_bygroup_${TAG}.log", replace text

di as text "Run started: `c(current_date)' `c(current_time)'"
di as text "Input: cells_levelN_${TAG}.dta"


*-----------------------------------------------------------------------------
* 1. LOAD THE LEVEL N CELLS AND CHECK THEM
*-----------------------------------------------------------------------------
use "$OUT/cells_levelN_${TAG}.dta", clear
describe lnrelw lnrelh group empcell year

assert inrange(group, 1, 4)
assert !missing(lnrelw, lnrelh, empcell)
tab group
quietly levelsof year
local ny : word count `r(levels)'
assert _N == 4 * `ny'
di as result "Years: `ny'   cells: " _N

local gn1 "Young, high-skilled"
local gn2 "Young, low-skilled"
local gn3 "Middle-aged, high-skilled"
local gn4 "Middle-aged, low-skilled"

* group-specific slope variables (used in section 3)
forvalues g = 1/4 {
    gen double x`g' = lnrelh * (group == `g')
}


/*=============================================================================
  2. MAIN RESULT: ONE REGRESSION PER GROUP  ((should be Table 4))
     reg lnrelw lnrelh [aw=empcell] if group == g
     Same form as O&P's constant-only regressions (O&P do-file lines 98,
     110-112 and 131-134).
=============================================================================*/
forvalues g = 1/4 {
    di as text _n "---- Group `g': `gn`g'' ----"
    reg lnrelw lnrelh [aw=empcell] if group == `g', vce(robust)
    estadd scalar sigma_raw = -1/_b[lnrelh]     // -1/slope, shown even if negative
    estimates store sep`g'
}

estimates table sep1 sep2 sep3 sep4, keep(lnrelh) b(%9.4f) se(%9.4f) ///
    stats(N r2 sigma_raw)

quietly summ year
local y0 = r(min)
local y1 = r(max)
esttab sep1 sep2 sep3 sep4                                                     ///
    using "$TABS/levelN_separate_${TAG}.tex", replace booktabs nonotes         ///
    substitute(\_ _) keep(lnrelh) nonumbers                                    ///
    b(3) se(3) star(* 0.10 ** 0.05 *** 0.01)                                   ///
    coeflabels(lnrelh "ln(\$H_{imm}/H_{nat}\$)")                               ///
    mgroups("Young (15--30)" "Middle-aged (31--64)", pattern(1 0 1 0)          ///
        prefix(\multicolumn{@span}{c}{) suffix(}) span                         ///
        erepeat(\cmidrule(lr){@span}))                                         ///
    mtitles("(1) High skill" "(2) Low skill" "(3) High skill" "(4) Low skill") ///
    stats(sigma_raw r2 N, labels("Implied \$\sigma_N\$" "\$R^2\$" "Observations") ///
          fmt(1 3 0))                                                          ///
    title("Elasticity of substitution between immigrants and natives: separate regressions by group (CLASSWKR)\label{tab:levelN-separate}") ///
    addnotes("OLS. Dependent variable: ln(\$w_{imm}/w_{nat}\$), hourly wages; one regression per group, `y0'--`y1'." ///
             "Coefficients are \$-1/\sigma_N\$. Each regression includes a constant only: year effects" ///
             "cannot be included (one observation per year); see the pooled robustness check." ///
             "A positive coefficient implies a negative \$\sigma_N\$ (not identified)." ///
             "Weights: cell employment. Robust SE in parentheses."             ///
             "* \$p<0.10\$, ** \$p<0.05\$, *** \$p<0.01\$.")


/*=============================================================================
  3. ROBUSTNESS: POOLED REGRESSION WITH YEAR EFFECTS
     NOT an O&P specification. O&P's pooled regressions (do-file lines 54, 56,
     57) have one common sigma_N (= Section 4 of OP_levelN_classwkr_1994_2026.do).
     This block gives each group its own slope and adds COMMON year effects
     (all 132 cells), to show how the by-group estimates change when time
     shocks are removed. Closest O&P regression: line 107 (no year dummies,
     unweighted). One R-squared and one N for the whole regression (not per
     group).
=============================================================================*/
reg lnrelw x1 x2 x3 x4 i.group i.year [aw=empcell], vce(robust)

* Test: are the four slopes equal? (H0: one common sigma_N)
test x1 = x2 = x3 = x4
local Feq : display %5.2f r(F)
local Feq = trim("`Feq'")
local peq : display %5.3f r(p)
local peq = trim("`peq'")

matrix Ra = J(4, 6, .)
forvalues g = 1/4 {
    scalar b_  = _b[x`g']
    scalar se_ = _se[x`g']
    scalar df_ = e(df_r)
    scalar lb_ = b_ - invttail(df_, 0.025) * se_
    scalar ub_ = b_ + invttail(df_, 0.025) * se_
    matrix Ra[`g', 1] = b_
    matrix Ra[`g', 2] = se_
    matrix Ra[`g', 3] = 2 * ttail(df_, abs(b_ / se_))
    matrix Ra[`g', 4] = cond(b_  < 0, -1/b_,  .)      // sigma_N (missing if slope >= 0)
    matrix Ra[`g', 5] = cond(lb_ < 0, -1/lb_, .)      // sigma_N at lower slope limit
    matrix Ra[`g', 6] = cond(ub_ < 0, -1/ub_, .)      // sigma_N at upper slope limit (. = unbounded)
}
matrix colnames Ra = slope se p_value sigma_N sigma_low sigma_high
matrix rownames Ra = "Young, high-skilled" "Young, low-skilled" ///
                     "Middle-aged, high-skilled" "Middle-aged, low-skilled"
matlist Ra, format(%9.3f) title("Pooled regression, group-specific slopes")

esttab matrix(Ra, fmt(3)) using "$TABS/levelN_bygroup_sigma_${TAG}.tex",       ///
    replace booktabs substitute(\_ _)                                          ///
    collabels("Slope" "SE" "\$p\$-value" "\$\sigma_N\$" "Low" "High")          ///
    nomtitles                                                                  ///
    title("Robustness: sigma by group, pooled regression with year effects (CLASSWKR)\label{tab:levelN-sigma}") ///
    addnotes("Slope = \$-1/\sigma_N\$. Low and High: \$\sigma_N\$ at the 95\% confidence limits of the slope." ///
             "Missing = not identified (slope not negative). If the slope's interval includes zero," ///
             "the range for \$\sigma_N\$ is unbounded and Low is only a boundary."  ///
             "Group and common year effects included; weights: cell employment; robust SE." ///
             "F-test that the four slopes are equal: F = `Feq' (p = `peq').")

di as text "Run finished: `c(current_date)' `c(current_time)'"
log close
