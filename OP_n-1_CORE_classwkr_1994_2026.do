*==============================================================================
* OP_n-1_CORE_classwkr_1994_2026.do
* Level N-1 (high- vs low-skilled), CORE version, 1994-2026: sigma_skill, theta_skill,
* the inputs for level N-2, and the N=33 contrasts table (T7_N33).
* Input : data_clean/cells_levelN_classwkr_1994_2026.dta           (from OP_levelN_...do)
* Output: data_clean/cells_levelN1_CORE_..._D_thimp.dta, cells_levelN2_CORE_..._D_thimp.dta
*         tables/levelN1_CORE_T1_main_*, _T7_N33_*, _T2_freeslope_* (.tex)
* Requires: ssc install estout
*==============================================================================
clear all
set more off
if "$ROOT" == "" global ROOT "D:/Internship 3"      // fallback when run alone (a master do-file may set ROOT first)
capture mkdir "$ROOT/data_clean"
capture mkdir "$ROOT/tables"
capture mkdir "$ROOT/logs"
capture log close
log using "$ROOT/logs/OP_n-1_CORE_classwkr_1994_2026.log", replace text

*--- settings (hard-coded) ---
global OUT    "$ROOT/data_clean"
global TABS   "$ROOT/tables"
global LVN    "cells_levelN_classwkr_1994_2026"
global RUN    "CORE"
global TAG    "classwkr"
global Y0     1994
global Y1     2026
global N1SPEC "D"
global S_IMP  "COL3"
global Q      "quietly"
global STAMP  "20261118"
global RUNDATE "18 Nov 2026"

di as text "Run started: `c(current_date)' `c(current_time)'   VERSION: $RUN   (tables dated $RUNDATE)"
di as text "Input: $LVN.dta   Years: $Y0-$Y1   sigma: col. 3 ($N1SPEC)   theta: col. 4 FE, slope imposed ($S_IMP)"

* Fixed-effect sets (O&P Table 4, Model D columns)
local FE_D     "i.age_cat#i.year"                                            // col. 3
local FE_FULL  "i.age_cat#i.year i.age_cat#i.skill_lev i.skill_lev#i.year"   // col. 4
local FE_TI    "i.age_cat#i.year i.age_cat#i.skill_lev"                      // time-invariant theta (robustness version, printed only)   <-- changed

* Helper: first stage and second stage for ONE IV specification.
*   fsss y x z [if] [aw=w], tag(name) [ctrl(controls)] [nocons]
*   First stage : reg x on z + controls (same sample, weights, robust SE as 2SLS)
*   Second stage: ivregress 2sls y (x = z) + controls
*   nocons      : regression through the origin (needed for the N=33 contrasts)
capture program drop fsss
program define fsss
    syntax varlist(min=3 max=3) [if] [aweight/], TAG(string) [CTRL(string) NOCONS]
    tokenize `varlist'
    local y `1'
    local x `2'
    local z `3'
    local wt ""
    if "`exp'" != "" local wt "[aw=`exp']"
    local nc ""
    if "`nocons'" != "" local nc "noconstant"

    quietly reg `x' `z' `ctrl' `wt' `if', vce(robust) `nc'
    quietly test `z'
    scalar f_reg = r(F)
    estadd scalar F1 = r(F)
    estimates store `tag'_fs

    capture quietly ivregress 2sls `y' (`x' = `z') `ctrl' `wt' `if', vce(robust) `nc'
    if _rc == 3200 {
        * Stata's collinearity routine can fail (r(3200)) with heavily overlapping fixed
        * effects (O&P col. 4). Remove the redundant dummies explicitly and rerun.
        quietly _rmcoll `ctrl' `if', expand
        local ctrl2 ""
        foreach v in `r(varlist)' {
            * skip ONLY terms Stata marks as omitted (e.g. 2o.age_cat#3o.year).
            * Do NOT skip "b" terms: 1b.age_cat#2.year is a real dummy, b only marks the base level of one factor.
            if !regexm("`v'", "[0-9]+o\.") local ctrl2 "`ctrl2' `v'"
        }
        di as text "  (fsss `tag': ivregress hit r(3200); redundant dummies dropped via _rmcoll)"
        quietly ivregress 2sls `y' (`x' = `z') `ctrl2' `wt' `if', vce(robust) `nc'
    }
    else if _rc {
        quietly ivregress 2sls `y' (`x' = `z') `ctrl' `wt' `if', vce(robust) `nc'   // shows the real error
    }
    quietly estat firststage
    matrix FS = r(singleresults)
    * robust first-stage F. After the r(3200) fallback estat firststage returns a wrong F
    * (2959.6 instead of 2.25 for col. 4), so then use the reg-based F, which is the same
    * quantity in every other specification (see the check loop in C6).
    if reldif(FS[1,4], scalar(f_reg)) < 1e-3 estadd scalar F1 = FS[1,4]
    else                                      estadd scalar F1 = scalar(f_reg)
    estadd scalar pR2   = FS[1,3]       // partial R2 of the instrument
    estadd scalar sigma = -1/_b[`x']
    estimates store `tag'_ss
end


*-----------------------------------------------------------------------------
* C1. Load level-N cells (4 groups x years) and check them
*-----------------------------------------------------------------------------
use "$OUT/${LVN}.dta", clear

quietly levelsof year
local ny : word count `r(levels)'
assert `ny' == $Y1 - $Y0 + 1
assert _N == 4 * `ny'                       // 2 age x 2 skill rows per year

scalar sigma_N = sigma_N_hat[1]
di as result "sigma_N from level N = " sigma_N
assert sigma_N > 1                          // sanity check (rho = (sigma_N-1)/sigma_N > 0)

bysort group: egen double sd_chk = sd(theta_imm)
quietly summ sd_chk
assert r(max) < 1e-10                       // theta_imm constant over time in a group
drop sd_chk
tabstat theta_imm, by(group) stat(mean)


*-----------------------------------------------------------------------------
* C2. Level N-1 variables
*     DIFF (vs O&P): composite of natives and immigrants uses OUR sigma_N and
*     theta_imm from the 1994-2026 level N run, not O&P's census values.
*-----------------------------------------------------------------------------
scalar rho = (scalar(sigma_N) - 1) / scalar(sigma_N)
di as result "rho = (sigma_N-1)/sigma_N = " rho

gen double L_cell = (theta_nat * hours0^scalar(rho) + ///
                     theta_imm * hours1^scalar(rho))^(1/scalar(rho))
gen double w_cell = (wagebill0 + wagebill1) / (hours_w0 + hours_w1)

gen double lnw    = ln(w_cell)        // dependent variable
gen double lnL    = ln(L_cell)        // endogenous regressor
gen double lnHimm = ln(hours1)        // instrument: immigrant hours
assert !missing(lnw, lnL, lnHimm)

label var L_cell "CES composite of natives and immigrants"
label var w_cell "Average hourly wage, natives + immigrants"
label var lnw    "ln average wage of the cell"
label var lnL    "ln CES labour composite"
label var lnHimm "ln immigrant hours (instrument)"
summ lnw lnL lnHimm


*-----------------------------------------------------------------------------
* C3. sigma_skill, POOLED: O&P Table 4 col. 3 (age x year FE), 2SLS
*     DIFF: O&P have 4 education x 8 experience groups; we have 2 x 2.
*-----------------------------------------------------------------------------
if "$N1SPEC" == "D" local FE_MAIN "`FE_D'"
else if "$N1SPEC" == "FULL" local FE_MAIN "`FE_FULL'"
else {
    di as error "N1SPEC must be D or FULL"
    exit 198
}

$Q ivregress 2sls lnw (lnL = lnHimm) `FE_MAIN' [aw=empcell], vce(robust)
estat firststage
scalar b_S = _b[lnL]
nlcom sigma_skill: -1/_b[lnL]               // delta-method SE
scalar sigma_skill = -1/scalar(b_S)
di as result "Spec $N1SPEC:  -1/sigma_skill = " b_S "   sigma_skill = " sigma_skill

* admissibility checks (displayed, not asserted, so the run always completes)
if scalar(b_S) >= 0 di as error "POOLED slope is >= 0: sigma_skill not admissible"
else if scalar(sigma_skill) <= 1 di as text "sigma_skill <= 1: skill groups are gross complements; the CES composite is still defined"


*-----------------------------------------------------------------------------
* C3b. sigma_skill BY AGE GROUP (young, middle-aged), 2SLS
*      Within one age group age x year FE = year FE (2 skill cells x years),
*      so identification is the within-year high-vs-low contrast only.
*-----------------------------------------------------------------------------
forvalues a = 1/2 {
    $Q ivregress 2sls lnw (lnL = lnHimm) i.year [aw=empcell] if age_cat == `a', vce(robust)
    scalar b_age`a'   = _b[lnL]
    scalar sig_age`a' = -1/_b[lnL]
    if `a' == 1 di as text _n "==== sigma_skill, young ===="
    else        di as text _n "==== sigma_skill, middle-aged ===="
    nlcom (sigma_age`a': -1/_b[lnL])
    estat firststage
    di as result "sigma_skill (age group `a') = " sig_age`a'
    if b_age`a' >= 0 di as error "  slope >= 0: not admissible"
    else if sig_age`a' < 1 di as error "  sigma < 1: skills are gross COMPLEMENTS in this age group"
}


*-----------------------------------------------------------------------------
* C4. theta_skill: O&P Table 4 col. 4 fixed effects, SLOPE IMPOSED
*     Step 1 choose slope s (default: col. 3 estimate b_S = -1/sigma_skill)
*     Step 2 y_adj = lnw - s*lnL
*     Step 3 OLS of y_adj on FE_FULL (no endogenous regressor -> no IV needed)
*     Step 4 base = fitted values (= all fixed effects)
*     Step 5 theta = exp(base)/sum_k exp(base) within age x year
*     DIFF: O&P estimate the col. 4 slope freely. Here it is not identified
*     (first-stage F = 2.25 in the 1994-2026 run; see the free-slope table, levelN1_CORE_T2_freeslope), changed
*     so the slope is imposed at the col. 3 value.
*-----------------------------------------------------------------------------
if "$S_IMP" == "COL3" scalar s_imp = scalar(b_S)
else scalar s_imp = real("$S_IMP")
assert !missing(s_imp)
assert s_imp < 0
di as result "Slope imposed when recovering theta: s = " s_imp "   (implied sigma = " -1/scalar(s_imp) ")"

gen double y_adj = lnw - scalar(s_imp)*lnL

$Q reg y_adj `FE_FULL' [aw=empcell]
di as result "Col. 4 FE regression: N = " e(N) "  residual df = " e(df_r) "  R2 = " e(r2)
predict double baseF, xb
predict double uF, resid

bysort age_cat year: egen double mxF = max(baseF)
gen double eF = exp(baseF - mxF)
bysort age_cat year: egen double sum_eF = total(eF)
gen double theta_skill = eF / sum_eF
assert inrange(theta_skill, 0, 1)

* Check 1: lnw = base + s*lnL + residual (exact identity)
assert abs(lnw - (baseF + scalar(s_imp)*lnL + uF)) < 1e-8
* Check 2: theta_high + theta_low = 1 within each age group and year
bysort age_cat year: egen double sum_th = total(theta_skill)
assert abs(sum_th - 1) < 1e-10
drop sum_th

tabstat theta_skill, by(group) stat(mean sd min max)
list year age_cat skill_lev theta_skill if inlist(year, $Y0, 2007, 2016, $Y1), sepby(year) noobs


*-----------------------------------------------------------------------------
* C4b. Sensitivity of theta_skill and L_age to the imposed slope s
*      (printed only; compared with the main version)
*-----------------------------------------------------------------------------
scalar eta_main = (scalar(sigma_skill) - 1) / scalar(sigma_skill)
gen double z_ct0 = theta_skill * L_cell^scalar(eta_main)
bysort age_cat year: egen double z_cs0 = total(z_ct0)
gen double lnLage_main = ln(z_cs0) / scalar(eta_main)
drop z_ct0 z_cs0

di as text _n "---- Sensitivity to the imposed slope s (main: s = " scalar(s_imp) ") ----"
di as text "  s        mean theta_H young   mean theta_H middle   corr lnL_age   mean |diff| lnL_age"
foreach s in -0.05 -0.5 `=scalar(b_S)' {
    quietly {
        gen double z_y = lnw - (`s')*lnL
        reg z_y `FE_FULL' [aw=empcell]
        predict double z_bb, xb
        bysort age_cat year: egen double z_mx = max(z_bb)
        gen double z_ee = exp(z_bb - z_mx)
        bysort age_cat year: egen double z_sm = total(z_ee)
        gen double z_th = z_ee / z_sm
        gen double z_ct = z_th * L_cell^scalar(eta_main)
        bysort age_cat year: egen double z_cs = total(z_ct)
        gen double z_la = ln(z_cs) / scalar(eta_main)
        gen double z_d  = abs(z_la - lnLage_main)
        summ z_d, meanonly
        local mad = r(mean)
        corr z_la lnLage_main
        local crr = r(rho)
        summ z_th if age_cat == 1 & skill_lev == 1, meanonly
        local thy = r(mean)
        summ z_th if age_cat == 2 & skill_lev == 1, meanonly
        local thm = r(mean)
    }
    di as text %8.3f `s' "      " %8.4f `thy' "             " %8.4f `thm' "          " %8.4f `crr' "        " %8.4f `mad'
    drop z_y z_bb z_mx z_ee z_sm z_th z_ct z_cs z_la z_d
}


*-----------------------------------------------------------------------------
* C4c. Alternative theta_skill versions (saved as variables in the N-1 data file;   changed
*      printed for comparison, not used by level N-2)                               changed
*      (a) time-invariant: age x year + age x skill FE only
*      (b) exact calibration: no FE smoothing, theta from y_adj directly
*-----------------------------------------------------------------------------
$Q reg y_adj `FE_TI' [aw=empcell]
di as result "Time-invariant FE regression: residual df = " e(df_r) "  R2 = " e(r2)
predict double baseTI, xb
bysort age_cat year: egen double mxTI = max(baseTI)
gen double eTI = exp(baseTI - mxTI)
bysort age_cat year: egen double sumTI = total(eTI)
gen double theta_skill_ti = eTI / sumTI
assert inrange(theta_skill_ti, 0, 1)
bysort group: egen double sd_ti = sd(theta_skill_ti)
quietly summ sd_ti
assert r(max) < 1e-8                         // constant over time within group
drop sd_ti

bysort age_cat year: egen double mxC = max(y_adj)
gen double eC = exp(y_adj - mxC)
bysort age_cat year: egen double sumC = total(eC)
gen double theta_skill_cal = eC / sumC
assert inrange(theta_skill_cal, 0, 1)

tabstat theta_skill theta_skill_ti theta_skill_cal, by(group) stat(mean min max)

gen double sigma_skill_hat = scalar(sigma_skill)
gen double slope_imposed   = scalar(s_imp)
gen str4   n1spec          = "$N1SPEC"
gen str5   thetaspec       = "IMP"
gen str6   runtag          = "$RUN"
drop lnLage_main
save "$OUT/cells_levelN1_${RUN}_${TAG}_${Y0}_${Y1}_${N1SPEC}_thimp.dta", replace


*-----------------------------------------------------------------------------
* C5. Inputs for level N-2 (one row per age x year)
*     L_at = [ sum_k theta_akt * L_akt^eta ]^(1/eta),  eta = (sigma_skill-1)/sigma_skill
*-----------------------------------------------------------------------------
if scalar(sigma_skill) > 0 {
    scalar eta = (scalar(sigma_skill) - 1) / scalar(sigma_skill)

    preserve
    gen double comp_term = theta_skill * L_cell^scalar(eta)
    collapse (sum) comp_term hours_imm=hours1 wagebill0 wagebill1 ///
                   hours_w0 hours_w1 empcell, by(age_cat year)

    gen double L_age      = comp_term^(1/scalar(eta))
    gen double w_age      = (wagebill0 + wagebill1) / (hours_w0 + hours_w1)
    gen double lnL_age    = ln(L_age)
    gen double lnw_age    = ln(w_age)
    gen double lnHimm_age = ln(hours_imm)
    gen double sigma_N_hat     = scalar(sigma_N)
    gen double sigma_skill_hat = scalar(sigma_skill)
    gen double slope_imposed   = scalar(s_imp)
    gen str4   n1spec          = "$N1SPEC"
    gen str5   thetaspec       = "IMP"
    gen str6   runtag          = "$RUN"

    label var L_age      "CES composite of skill groups within age"
    label var w_age      "Average hourly wage of the age group"
    label var lnHimm_age "ln immigrant hours in the age group (instrument)"

    quietly levelsof year
    local ny : word count `r(levels)'
    assert _N == 2 * `ny'
    save "$OUT/cells_levelN2_${RUN}_${TAG}_${Y0}_${Y1}_${N1SPEC}_thimp.dta", replace
    restore
}
else {
    di as error "sigma_skill <= 0 (positive slope): composite for level N-2 cannot be built."
}


*-----------------------------------------------------------------------------
* C6. REPORTED ESTIMATES, each IV estimate as FIRST STAGE | SECOND STAGE
*     (unchanged: N = 132 pooled, 66 per age group)
*-----------------------------------------------------------------------------
fsss lnw lnL lnHimm [aw=empcell],                 tag(C_D)    ctrl(`FE_D')      // pooled
fsss lnw lnL lnHimm [aw=empcell] if age_cat==1,   tag(C_Y)    ctrl(i.year)      // young
fsss lnw lnL lnHimm [aw=empcell] if age_cat==2,   tag(C_M)    ctrl(i.year)      // middle-aged
fsss lnw lnL lnHimm [aw=empcell],                 tag(C_FULL) ctrl(`FE_FULL')   // O&P col. 4, slope free

* Proof check: first-stage F in the first-stage column = F reported for 2SLS
di as text _n "---- check: first-stage F, reg-based vs estat firststage ----"
foreach m in C_D C_Y C_M C_FULL {
    quietly estimates restore `m'_fs
    scalar f_a = e(F1)
    quietly estimates restore `m'_ss
    scalar f_b = e(F1)
    di as text "  `m': " %10.4f f_a "  vs " %10.4f f_b "   " cond(reldif(f_a,f_b) < 1e-3, "OK", "MISMATCH")
}

estimates table C_D_ss C_Y_ss C_M_ss C_FULL_ss, keep(lnL) b(%9.4f) se(%9.4f) stats(N sigma F1)


*-----------------------------------------------------------------------------
* C6b. The same regressions with N = 33
*
*   Why the slope cannot change.  In the young (middle-aged) regression the controls
*   are year FE only: 2 skill rows per year, 33 years, N = 66. Year FE remove each
*   year's weighted mean, so the regression uses only the within-year difference
*   between the high-skill and the low-skill row. Written explicitly:
*        d ln w = -(1/sigma_skill) d ln L + error,    d = (high) - (low), 1 per year
*   with NO constant (there is no skill FE in the original) and weights
*   1/(1/w_high + 1/w_low). Slope = N=66 slope, exactly. Only the SE changes: the two
*   skill rows of a year share one error draw, so 66 rows overstate the information;
*   there are 33 independent contrasts.
*
*   Pooled column.  Its controls are age x year FE, so the same argument gives one
*   contrast per age x year cell = 66 contrasts (2 ages x 33 years), not 33.
*   Pooled can be 66, not 33, unless the two ages are collapsed into one regression
*   with a common year effect, which is a different specification.
*-----------------------------------------------------------------------------
preserve
keep year age_cat skill_lev lnw lnL lnHimm empcell
reshape wide lnw lnL lnHimm empcell, i(age_cat year) j(skill_lev)     // 1 = high skill, 2 = low skill
assert _N == 2 * 33                                                    // 66 age x year contrasts

gen double dw = lnw1    - lnw2       // high minus low
gen double dL = lnL1    - lnL2
gen double dH = lnHimm1 - lnHimm2
gen double wt = 1 / (1/empcell1 + 1/empcell2)

fsss dw dL dH [aw=wt],                tag(N33_P) nocons     // pooled: 66 contrasts
fsss dw dL dH [aw=wt] if age_cat==1,  tag(N33_Y) nocons     // young: 33
fsss dw dL dH [aw=wt] if age_cat==2,  tag(N33_M) nocons     // middle-aged: 33

* checks: same slope as the N=66 / 132 regressions above
foreach p in P Y M {
    quietly estimates restore N33_`p'_ss
    scalar b_n33_`p' = _b[dL]
}
di as text _n "---- check: N=33 slope = original slope ----"
di as text "  pooled      : " %9.5f b_n33_P " vs " %9.5f b_S    "   " cond(abs(b_n33_P - b_S)    < 1e-5, "OK", "MISMATCH")
di as text "  young       : " %9.5f b_n33_Y " vs " %9.5f b_age1 "   " cond(abs(b_n33_Y - b_age1) < 1e-5, "OK", "MISMATCH")
di as text "  middle-aged : " %9.5f b_n33_M " vs " %9.5f b_age2 "   " cond(abs(b_n33_M - b_age2) < 1e-5, "OK", "MISMATCH")
quietly estimates restore N33_Y_ss
assert e(N) == 33
quietly estimates restore N33_M_ss
assert e(N) == 33

estimates table N33_P_ss N33_Y_ss N33_M_ss, keep(dL) b(%9.4f) se(%9.4f) stats(N sigma F1)
restore


*-----------------------------------------------------------------------------
* C7. Printed in the log and saved as LaTeX (requires: ssc install estout)
*-----------------------------------------------------------------------------
* Pooled / young / middle-aged table (not in the write-up): N = 132 / 66 / 66      changed
esttab C_D_fs C_D_ss C_Y_fs C_Y_ss C_M_fs C_M_ss, keep(lnHimm lnL) b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("1st: pooled" "2nd: pooled" "1st: young" "2nd: young" "1st: mid" "2nd: mid")                    ///
    coeflabels(lnHimm "ln immigrant hours (instrument)" lnL "ln L (CES composite)")                         ///
    stats(F1 pR2 sigma N, labels("First-stage robust F" "Partial R2" "Implied sigma_skill" "Observations") fmt(2 3 2 0))

esttab C_D_fs C_D_ss C_Y_fs C_Y_ss C_M_fs C_M_ss using "$TABS/levelN1_${RUN}_T1_main_${TAG}_${Y0}_${Y1}_${STAMP}.tex", ///
    replace booktabs nonotes substitute(\_ _) keep(lnHimm lnL) b(3) se(3) star(* 0.10 ** 0.05 *** 0.01)       ///
    mgroups("Pooled (age \$\times\$ year FE)" "Young (15--30)" "Middle-aged (31--64)", pattern(1 0 1 0 1 0)   ///
            prefix(\multicolumn{@span}{c}{) suffix(}) span erepeat(\cmidrule(lr){@span}))                     ///
    mtitles("First stage" "2SLS" "First stage" "2SLS" "First stage" "2SLS")                                   ///
    coeflabels(lnHimm "ln immigrant hours (instrument)" lnL "ln(\$L_{akt}\$) (CES composite)")               ///
    stats(F1 pR2 sigma N, labels("First-stage F" "Partial \$R^2\$" "Implied \$\sigma_{skill}\$" "Observations") fmt(1 3 2 0)) ///
    title("Level N-1 (CORE): elasticity between high- and low-skilled workers (CLASSWKR, $Y0--$Y1; run $RUNDATE)\label{tab:levelN1-CORE-main}") ///
    addnotes("Dep. var.: ln average hourly wage of the age \$\times\$ skill cell. First stage: ln L on ln immigrant hours and the same controls." ///
             "Second stage: 2SLS. Pooled: age \$\times\$ year FE (O\&P Table 4 col. 3 analogue); young/middle-aged: year FE within the age group." ///
             "Weights: cell employment. Robust SE in parentheses. * \$p<0.10\$, ** \$p<0.05\$, *** \$p<0.01\$.")

* N = 33 contrasts: screen version, then .tex below
esttab N33_P_fs N33_P_ss N33_Y_fs N33_Y_ss N33_M_fs N33_M_ss, keep(dH dL) b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("1st: pooled" "2nd: pooled" "1st: young" "2nd: young" "1st: mid" "2nd: mid")                    ///
    coeflabels(dH "diff. ln immigrant hours (instrument)" dL "diff. ln L (CES composite)")                   ///
    stats(F1 pR2 sigma N, labels("First-stage robust F" "Partial R2" "Implied sigma_skill" "Observations") fmt(2 3 2 0))

esttab N33_P_fs N33_P_ss N33_Y_fs N33_Y_ss N33_M_fs N33_M_ss using "$TABS/levelN1_${RUN}_T7_N33_${TAG}_${Y0}_${Y1}_${STAMP}.tex", ///
    replace booktabs nonotes substitute(\_ _) keep(dH dL) b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    mgroups("Pooled" "Young (15--30)" "Middle-aged (31--64)", pattern(1 0 1 0 1 0) ///
            prefix(\multicolumn{@span}{c}{) suffix(}) span erepeat(\cmidrule(lr){@span})) ///
    mtitles("1st stage" "2SLS" "1st stage" "2SLS" "1st stage" "2SLS") ///
    coeflabels(dH "Diff. ln imm. hours (instr.)" dL "Diff. ln(\$L_{akt}\$) (CES comp.)") ///
    stats(F1 pR2 sigma N, labels("First-stage F" "Partial \$R^2\$" "Implied \$\sigma_{skill}\$" "Observations") fmt(1 3 2 0)) ///
    title("Level N-1 (CORE), one high-minus-low contrast per year: elasticity between high- and low-skilled workers (CLASSWKR, 1994--2026; run $RUNDATE)\label{tab:levelN1-CORE-main33}") ///
    addnotes("Each variable is the high-skill minus the low-skill value of the same age group and year: 33 years = 33 observations per age group. Year effects cancel in the difference, so this is the original regression written with its independent contrasts: no constant, weights \$1/(1/w_{high} + 1/w_{low})\$ with \$w\$ = cell employment. The slope on diff. ln \$L\$ equals the 66-observation slope; the SE is larger (young 0.017 \$\to\$ 0.021, middle-aged 0.045 \$\to\$ 0.061, pooled 0.032 \$\to\$ 0.041). Pooled: age \$\times\$ year effects give one contrast per age \$\times\$ year cell, i.e. 66 (2 age groups \$\times\$ 33 years). Robust SE in parentheses. * \$p<0.10\$, ** \$p<0.05\$, *** \$p<0.01\$.")

* Free-slope table (not in the write-up): O&P col. 4 FE with the slope free (documents non-identification)     changed
esttab C_FULL_fs C_FULL_ss, keep(lnHimm lnL) b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("1st: col.4" "2nd: col.4")                                                ///
    coeflabels(lnHimm "ln immigrant hours (instrument)" lnL "ln L (CES composite)")  ///
    stats(F1 pR2 sigma N, labels("First-stage robust F" "Partial R2" "Implied sigma_skill" "Observations") fmt(2 3 2 0))

esttab C_FULL_fs C_FULL_ss using "$TABS/levelN1_${RUN}_T2_freeslope_${TAG}_${Y0}_${Y1}_${STAMP}.tex", ///
    replace booktabs nonotes substitute(\_ _) keep(lnHimm lnL) b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    mgroups("O\&P col. 4 FE, slope free", pattern(1 0)                                                  ///
            prefix(\multicolumn{@span}{c}{) suffix(}) span erepeat(\cmidrule(lr){@span}))               ///
    mtitles("First stage" "2SLS")                                                                       ///
    coeflabels(lnHimm "ln immigrant hours (instrument)" lnL "ln(\$L_{akt}\$) (CES composite)")         ///
    stats(F1 pR2 sigma N, labels("First-stage F" "Partial \$R^2\$" "Implied \$\sigma_{skill}\$" "Observations") fmt(2 3 2 0)) ///
    title("Level N-1 (CORE): O\&P col. 4 fixed effects, slope free (CLASSWKR, $Y0--$Y1; run $RUNDATE)\label{tab:levelN1-CORE-freeslope}") ///
    addnotes("Age \$\times\$ year, age \$\times\$ skill and skill \$\times\$ year FE. The slope is not identified (weak first stage) and is NOT used;" ///
             "theta is built from these fixed effects with the slope imposed at the col. 3 value." ///
             "Robust SE in parentheses. * \$p<0.10\$, ** \$p<0.05\$, *** \$p<0.01\$.")


di as text _n "Run finished: `c(current_date)' `c(current_time)'   VERSION: $RUN"
log close