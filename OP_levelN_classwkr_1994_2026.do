/*=============================================================================
  OP_levelN_classwkr_1994_2026.do
  Ottaviano & Peri (2012) replication, national level, CPS ASEC 1994-2026
  Level N: immigrants vs natives (OLS), CLASSWKR wage sample

  Outputs (names confirmed by the "(output written to ...)" lines in the log):
    tables/summary_stats_classwkr_1994_2026.tex   (summary statistics)
    tables/levelN_classwkr_1994_2026.tex          (level N regression table)
    tables/theta_classwkr_1994_2026.tex           (theta_imm by group)
    data_clean/cells_national_classwkr_1994_2026.dta
    data_clean/cells_levelN_classwkr_1994_2026.dta
    logs/OP_levelN_classwkr_1994_2026.log
=============================================================================*/

version 15                      
clear all
set more off
capture log close

* ---- 0. SETTINGS ------------------------------------------------------------
* Paths. Evidence: log lines 3, 11, 434, 787.
if "$ROOT" == "" global ROOT "D:/Internship 3"   // set by 00_RUN_ALL.do; fallback when run alone
global RAWFILE "$ROOT/cps_00031.dta"
global OUT     "$ROOT/data_clean"
global TABS    "$ROOT/tables"
global LOGS    "$ROOT/logs"

global TAG "classwkr"            // evidence: file names in the log (e.g. line 434)
global Y0  1994                  // evidence: log line 11
global Y1  2026                  // evidence: log line 11

* Weighted summary statistics. Evidence: log lines 347-349 (the weighted
* branch ran: estpost output shows e(sum_w) = 5.20e+09).
global SUMW "w"


global BA      15                // EDUC99 >= 15 = bachelor's or more (log lines 449-467)
global HRS_NIU 999               // UHRSWORKLY NIU code (log line 525: 999 = NIU)
global CIT_NAT 4                 // naturalised citizen (log lines 469-476)
global CIT_NON 5                 // not a citizen       (log lines 469-476)

* esttab/estpost are from -estout- [added: installs it only if missing]
capture which esttab
if _rc ssc install estout, replace

capture mkdir "$OUT"
capture mkdir "$TABS"
capture mkdir "$LOGS"

log using "$LOGS/OP_levelN_classwkr_1994_2026.log", text replace

* ---- everything below is the echoed log, from line 7 to "log close" ----------
di as text "Run started: `c(current_date)' `c(current_time)'"
di as text "Raw file: $RAWFILE     Years: $Y0-$Y1"


*-----------------------------------------------------------------------------
* 1. LOAD THE DATA, KEEP ASEC RECORDS, FIX THE 2014 WEIGHTS
*-----------------------------------------------------------------------------
* 1a. Check that the extract contains every variable used below
local needed year asecwt age educ99 citizen uhrsworkly wkswork1 incwage classwkr
foreach v of local needed {
    capture quietly describe `v' using "$RAWFILE"
    if _rc {
        di as error "Variable `v' not found in $RAWFILE"
        exit 111
    }
}

* 1b. Load only these variables and only the chosen years
use `needed' if inrange(year, $Y0, $Y1) using "$RAWFILE", clear
tab year

* 1c. ASEC records only (one record per person per year).
*     From 2022 the extract also contains monthly CPS records; only ASEC
*     records have the ASEC weight, wages and weeks worked.
keep if !missing(asecwt) & asecwt > 0
tab year

* Check: weighted population per year should be roughly 260-340 million
tabstat asecwt, by(year) stat(sum) format(%15.0fc)     // 2014 ~627m before fix

* 1d. 2014 ASEC: two samples (5/8 old income questions, 3/8 new), each weighted
*     to the full population. Halve the weights so 2014 counts once.
replace asecwt = asecwt/2 if year == 2014
tabstat asecwt, by(year) stat(sum) format(%15.0fc)     // 2014 now ~313m


*-----------------------------------------------------------------------------
* 2. SUMMARY STATISTICS (person level, workers aged 15+)
*    Self-contained (preserve/restore): does not change the data used below.
*    Includes people aged 65+ so that the "Old (>64)" row can be shown.
*-----------------------------------------------------------------------------
preserve

* same worker definitions as the main sample, except the age limit
drop if missing(wkswork1)   | wkswork1 == 0
drop if missing(uhrsworkly) | uhrsworkly == 0 | uhrsworkly >= $HRS_NIU
keep if age >= 15

gen byte s_imm = inlist(citizen, $CIT_NAT, $CIT_NON) ///
    if !missing(citizen) & citizen != 9
gen byte s_high = (educ99 >= $BA) if !missing(educ99) & educ99 > 0
drop if missing(s_imm, s_high)

* age groups (Old = 65 and over)
gen byte s_young = inrange(age, 15, 30)
gen byte s_mid   = inrange(age, 31, 64)
gen byte s_old   = (age > 64)
gen byte s_low   = 1 - s_high

* hours and wage income (wage income: wage and salary workers with positive wages)
gen double s_hours = uhrsworkly
gen byte valid_wage = !missing(incwage) & incwage > 0 & incwage < 99999998
gen double s_wage = incwage if valid_wage & inrange(classwkr, 20, 28)

* eight skill x nativity groups, defined WITHIN each age group
* (young groups are missing for other ages, so the mean is the share among the young)
gen byte g_ln_y = (s_low  == 1 & s_imm == 0) if s_young == 1
gen byte g_ln_m = (s_low  == 1 & s_imm == 0) if s_mid   == 1
gen byte g_hn_y = (s_high == 1 & s_imm == 0) if s_young == 1
gen byte g_hn_m = (s_high == 1 & s_imm == 0) if s_mid   == 1
gen byte g_li_y = (s_low  == 1 & s_imm == 1) if s_young == 1
gen byte g_li_m = (s_low  == 1 & s_imm == 1) if s_mid   == 1
gen byte g_hi_y = (s_high == 1 & s_imm == 1) if s_young == 1
gen byte g_hi_m = (s_high == 1 & s_imm == 1) if s_mid   == 1

label var s_imm   "Immigrant"
label var s_young "Young (15-30)"
label var s_mid   "Middle-aged (31-64)"
label var s_old   "Old (65 and over)"
label var s_high  "High skilled (degree or higher)"
label var s_low   "Low skilled (less than degree)"
label var s_hours "Usual weekly hours worked (last year)"
label var s_wage  "Wage and salary income (yearly)"
label var g_ln_y  "Low-skilled native (young)"
label var g_ln_m  "Low-skilled native (middle-aged)"
label var g_hn_y  "High-skilled native (young)"
label var g_hn_m  "High-skilled native (middle-aged)"
label var g_li_y  "Low-skilled immigrant (young)"
label var g_li_m  "Low-skilled immigrant (middle-aged)"
label var g_hi_y  "High-skilled immigrant (young)"
label var g_hi_m  "High-skilled immigrant (middle-aged)"

local sumvars s_imm s_young s_mid s_old s_high s_low s_hours s_wage ///
              g_ln_y g_ln_m g_hn_y g_hn_m g_li_y g_li_m g_hi_y g_hi_m

* checks: age groups and skill groups each sum to 1
assert s_young + s_mid + s_old == 1
assert s_high + s_low == 1
count
local Nobs = r(N)
local Nfmt : display %12.0fc `Nobs'
local Nfmt = trim("`Nfmt'")
di as result "Summary statistics sample: `Nfmt' observations"

if "$SUMW" == "w" {
    local wtnote "Means and standard deviations are weighted by the ASEC person weight."
    estpost summarize `sumvars' [aw=asecwt]
}
else {
    local wtnote "Means and standard deviations are unweighted."
    estpost summarize `sumvars'
}
eststo sumstats

* row names for the LaTeX table (set here, so the table does not depend on labels)
local vl s_imm "Immigrant" s_young "Young (15--30)" ///
         s_mid "Middle-aged (31--64)" s_old "Old (65 and over)" ///
         s_high "High skilled (degree or higher)" ///
         s_low "Low skilled (less than degree)" ///
         s_hours "Usual weekly hours worked (last year)" ///
         s_wage "Wage and salary income (yearly)" ///
         g_ln_y "Low-skilled native (young)" ///
         g_ln_m "Low-skilled native (middle-aged)" ///
         g_hn_y "High-skilled native (young)" ///
         g_hn_m "High-skilled native (middle-aged)" ///
         g_li_y "Low-skilled immigrant (young)" ///
         g_li_m "Low-skilled immigrant (middle-aged)" ///
         g_hi_y "High-skilled immigrant (young)" ///
         g_hi_m "High-skilled immigrant (middle-aged)"

* (i) printed in the log
esttab sumstats, cells("mean(fmt(%12.3fc)) sd(fmt(%12.3fc))") ///
    nonumber nomtitle noobs collabels("Mean" "Std. Dev.") label varwidth(42)

* (ii) saved as a LaTeX table (must run BEFORE restore)
esttab sumstats using "$TABS/summary_stats_${TAG}_${Y0}_${Y1}.tex", replace booktabs nonotes ///
    cells("mean(fmt(%12.3fc)) sd(fmt(%12.3fc))")                           ///
    nonumber nomtitle noobs collabels("Mean" "Std. Dev.")                  ///
    varlabels(`vl')                                                        ///
    substitute(\_ _)                                                       ///
    title("Summary statistics (CLASSWKR)\label{tab:summary-$TAG}")         ///
    addnotes("Notes: The number of observations is `Nfmt'."                ///
             "`wtnote'"                                                    ///
             "Sample: ASEC $Y0--$Y1, workers aged 15+ with positive weeks and usual hours." ///
             "Wage and salary income is for wage and salary workers (CLASSWKR 20--28) with positive wages." ///
             "The eight group rows are shares within the young and the middle-aged, respectively.")

restore


/*=============================================================================
  3. BUILD NATIONAL CELLS: year x age x skill x nativity
=============================================================================*/

*-----------------------------------------------------------------------------
* 3a. Show the category codes (globals in section 0 are set from these)
*-----------------------------------------------------------------------------
capture noisily label list EDUC99
capture noisily label list CITIZEN
capture noisily label list CLASSWKR
summ uhrsworkly, detail
tab uhrsworkly if uhrsworkly >= 95            // 99 = topcode, 999 = NIU

*-----------------------------------------------------------------------------
* 3b. Worker groups
*-----------------------------------------------------------------------------
* Immigrant = naturalised citizen or non-citizen (O&P: same definition).
* Diagnostic: years with no citizenship information (should be none from 1994)
capture noisily tab year if missing(citizen) | citizen == 9   // "no observations" = good
gen byte immigrant = inlist(citizen, $CIT_NAT, $CIT_NON) ///
    if !missing(citizen) & citizen != 9
drop if missing(immigrant)
label define IMM 0 "Native" 1 "Immigrant"
label values immigrant IMM

* Age groups (project definition)
gen byte age_cat = .
replace age_cat = 1 if inrange(age, 15, 30)
replace age_cat = 2 if inrange(age, 31, 64)
keep if inlist(age_cat, 1, 2)
label define AGECAT 1 "Young (15-30)" 2 "Middle-aged (31-64)"
label values age_cat AGECAT

* Skill: bachelor's degree or more = high skill (project definition)
gen byte skill_lev = .
replace skill_lev = 1 if educ99 >= $BA & !missing(educ99)
replace skill_lev = 2 if educ99 <  $BA & educ99 > 0
drop if missing(skill_lev)
label define SKILL 1 "High skill" 2 "Low skill"
label values skill_lev SKILL

tab age_cat skill_lev
tab immigrant

*-----------------------------------------------------------------------------
* 3c. Employment sample and wage sample
*     Hours: usual hours LAST YEAR x weeks LAST YEAR (same year as incwage),
*     as in O&P.
*-----------------------------------------------------------------------------
drop if missing(wkswork1)   | wkswork1 == 0
drop if missing(uhrsworkly) | uhrsworkly == 0 | uhrsworkly >= $HRS_NIU

* Wage sample (O&P): valid positive wage income AND wage/salary worker
* (O&P CPS: CLASSWKR 20-28). Hours and employment still count ALL workers.
gen byte valid_wage  = !missing(incwage) & incwage > 0 & incwage < 99999998
gen byte wage_earner = valid_wage & inrange(classwkr, 20, 28)

* Diagnostic: workers with wage income outside the wage/salary classes, by nativity
gen byte nonwage = valid_wage & !inrange(classwkr, 20, 28)
count if nonwage
tab immigrant nonwage [iw=asecwt] if valid_wage, row nofreq

* Why they are excluded (0 = NIU, 10-14 = self-employed, 29 = unpaid family,
* 99 = missing)
tab classwkr if nonwage, missing
drop nonwage valid_wage

*-----------------------------------------------------------------------------
* 3d. Person-level variables, multiplied by the person weight
*-----------------------------------------------------------------------------
gen double ann_hours  = uhrsworkly * wkswork1               // annual hours, last year

gen double hours_tot  = ann_hours * asecwt                  // all workers
gen double hoursw_tot = ann_hours * asecwt if wage_earner   // wage earners
gen double wbill_tot  = incwage   * asecwt if wage_earner   // earnings
gen double emp_tot    = asecwt                              // employment

quietly summ hours_tot
scalar H_micro = r(sum)

*-----------------------------------------------------------------------------
* 3e. Collapse to national cells: year x age x skill x nativity
*-----------------------------------------------------------------------------
collapse (sum) hours=hours_tot hours_w=hoursw_tot wagebill=wbill_tot ///
               emp=emp_tot (count) nobs=asecwt,                     ///
         by(year age_cat skill_lev immigrant)

* Cell wage = total earnings / total hours of wage earners
*           = hours-weighted average hourly wage (O&P's hourly variable)
gen double wage = wagebill / hours_w

label var hours    "Total annual hours, all workers (weighted)"
label var hours_w  "Total annual hours, wage earners (weighted)"
label var wagebill "Total wage and salary income (weighted)"
label var emp      "Employment (weighted number of workers)"
label var nobs     "Number of survey respondents in the cell"
label var wage     "Average hourly wage (wagebill / hours_w)"

*-----------------------------------------------------------------------------
* 3f. Checks
*-----------------------------------------------------------------------------
quietly summ hours
assert reldif(r(sum), H_micro) < 1e-6            // collapse kept all hours

quietly levelsof year
local ny : word count `r(levels)'
assert _N == 8 * `ny'                            // 2 age x 2 skill x 2 nat.
assert hours > 0 & hours_w > 0 & wagebill > 0 & !missing(wage)

summ nobs, detail
list year age_cat skill_lev immigrant nobs if nobs < 100, noobs
tabstat wage, by(year) stat(mean min max)

save "$OUT/cells_national_${TAG}_${Y0}_${Y1}.dta", replace


/*=============================================================================
  4. LEVEL N REGRESSION (immigrants vs natives, OLS)

     ln(w_I/w_N) = group FE + year FE - (1/sigma_N) ln(H_I/H_N) + u   (O&P eq. 8)
=============================================================================*/

*-----------------------------------------------------------------------------
* 4a. Natives and immigrants side by side (suffix 0 = natives, 1 = immigrants)
*-----------------------------------------------------------------------------
reshape wide hours hours_w wagebill emp nobs wage, ///
    i(year age_cat skill_lev) j(immigrant)
assert !missing(wage0, wage1, hours0, hours1)

quietly levelsof year
local ny : word count `r(levels)'
assert _N == 4 * `ny'

*-----------------------------------------------------------------------------
* 4b. Regression variables
*-----------------------------------------------------------------------------
gen double lnrelw  = ln(wage1/wage0)      // relative wage, immigrant/native
gen double lnrelh  = ln(hours1/hours0)    // relative hours, immigrant/native
gen double empcell = emp0 + emp1          // regression weight
egen group = group(age_cat skill_lev), label

label var lnrelw  "ln(w_imm / w_nat)"
label var lnrelh  "ln(H_imm / H_nat)"
label var empcell "Cell employment (weight)"

bysort group: summ lnrelh                 // identifying variation

*-----------------------------------------------------------------------------
* 4c. Main regression
*-----------------------------------------------------------------------------
reg lnrelw lnrelh i.group i.year [aw=empcell], vce(robust)
estimates store levelN_main

scalar b_N = _b[lnrelh]
scalar sigma_N = -1/b_N
di as result "-1/sigma_N = " b_N "   sigma_N = " sigma_N
* Report b and its SE (as O&P); delta-method CI for sigma unreliable near b = 0


/*=============================================================================
  5. RECOVER THETA_IMM (O&P p.176): theta_F,k = exp(phi_k)/(1+exp(phi_k))
     phi_k = group effects of the eq. 8 regression; year effects (phi_t,
     normalised to their mean) and residual left out -> time-invariant.
     Standardisation theta_F + theta_D = 1 (O&P p.160).
=============================================================================*/
estimates restore levelN_main
predict double xbN, xb

gen double phit = 0                                   // base year = 0
quietly levelsof year, local(ylist)
foreach y of local ylist {
    if `y' > $Y0 quietly replace phit = _b[`y'.year] if year == `y'
}
quietly summ phit if group == 1                       // one value per year
scalar phit_bar = r(mean)

gen double baseN     = xbN - b_N*lnrelh - phit + scalar(phit_bar)   // phi_k
gen double theta_imm = exp(baseN) / (1 + exp(baseN))
gen double theta_nat = 1 - theta_imm
assert inrange(theta_imm, 0, 1)

* Check 1: theta constant over time within each group
bysort group: egen double sd_th = sd(theta_imm)
quietly summ sd_th
assert r(max) < 1e-10
drop sd_th

* Check 2: y = phi_k + (phi_t - mean) + b*x + u
predict double uN, resid
assert abs(lnrelw - (baseN + phit - scalar(phit_bar) + b_N*lnrelh + uN)) < 1e-8

tabstat theta_imm, by(group) stat(mean)

* Robustness version (O&P EXP do-file): time-varying theta incl. year FE
gen double theta_imm_tv = exp(xbN - b_N*lnrelh) / (1 + exp(xbN - b_N*lnrelh))

gen double sigma_N_hat = scalar(sigma_N)
save "$OUT/cells_levelN_${TAG}_${Y0}_${Y1}.dta", replace


/*=============================================================================
  6. ROBUSTNESS (does not change the saved file)
=============================================================================*/
reg lnrelw lnrelh i.group i.year [aw=empcell] if year != 2020, vce(robust)
estimates store levelN_no2020

gen double lnrelemp = ln(emp1/emp0)       // employment instead of hours
reg lnrelw lnrelemp i.group i.year [aw=empcell], vce(robust)
estimates store levelN_emp

reg lnrelw lnrelh i.group i.year, vce(robust)
estimates store levelN_unweighted

estimates table levelN_main levelN_no2020 levelN_emp levelN_unweighted, ///
    keep(lnrelh lnrelemp) b(%9.4f) se(%9.4f) stats(N r2)


/*=============================================================================
  7. LATEX TABLES  (requires: ssc install estout)
     Note: a literal $ inside Stata strings must be written as \$
     substitute(\_ _) keeps subscripts as subscripts in LaTeX
=============================================================================*/

* Implied sigma_N for each column (shown as an extra row)
foreach m in levelN_main levelN_no2020 levelN_unweighted {
    estimates restore `m'
    estadd scalar sigma = -1/_b[lnrelh] : `m'
}
estimates restore levelN_emp
estadd scalar sigma = -1/_b[lnrelemp] : levelN_emp

* Table 3: Level N: elasticity of substitution between immigrants and natives
esttab levelN_main levelN_no2020 levelN_emp levelN_unweighted          ///
    using "$TABS/levelN_${TAG}_${Y0}_${Y1}.tex", replace booktabs nonotes ///
    substitute(\_ _)                                                   ///
    keep(lnrelh lnrelemp) order(lnrelh lnrelemp)                       ///
    b(3) se(3) star(* 0.10 ** 0.05 *** 0.01)                           ///
    coeflabels(lnrelh "ln(\$H_{imm}/H_{nat}\$) (hours)"                ///
               lnrelemp "ln(\$E_{imm}/E_{nat}\$) (employment)")        ///
    mtitles("Main" "Excl. 2020" "Employment" "Unweighted")             ///
    stats(sigma N r2,                                                  ///
          labels("Implied \$\sigma_N\$" "Observations" "\$R^2\$")      ///
          fmt(1 0 3))                                                  ///
    title("Level N: elasticity of substitution between immigrants and natives (CLASSWKR)\label{tab:levelN-$TAG}") ///
    addnotes("OLS. Dependent variable: ln(\$w_{imm}/w_{nat}\$), hourly wages."     ///
             "Wage sample: wage and salary workers, CLASSWKR 20--28 (as in O\&P)." ///
             "All columns include age \$\times\$ skill and year fixed effects."    ///
             "Weights: cell employment (col. 4 unweighted). Robust SE in parentheses." ///
             "CPS ASEC $Y0--$Y1; 4 groups \$\times\$ years cells."                ///
             "* \$p<0.10\$, ** \$p<0.05\$, *** \$p<0.01\$.")

* θ table (not in the write-up): Relative productivity of immigrants by group (O&P p.176)
tabstat theta_imm, by(group) stat(mean) save
matrix TH = r(Stat1) \ r(Stat2) \ r(Stat3) \ r(Stat4)
matrix rownames TH = "Young (15-30), high skill" "Young (15-30), low skill" ///
                     "Middle-aged (31-64), high skill" "Middle-aged (31-64), low skill"
matrix colnames TH = "theta_imm"
esttab matrix(TH, fmt(3)) using "$TABS/theta_${TAG}_${Y0}_${Y1}.tex", replace booktabs ///
    substitute(\_ _)                                                     ///
    nomtitles collabels("\$\theta_{imm}\$")                              ///
    title("Relative productivity of immigrants by group (CLASSWKR)\label{tab:theta-$TAG}") ///
    addnotes("\$\theta_{imm} = \exp(\phi_k)/(1+\exp(\phi_k))\$ from the group effects" ///
             "of the main regression (O\&P 2012, p. 176); \$\theta_{nat} = 1-\theta_{imm}\$.")

di as text "Run finished: `c(current_date)' `c(current_time)'"
log close
