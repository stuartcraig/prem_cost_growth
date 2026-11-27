

qui do ~/Dropbox/premium_growth/datawork/code/PG_main.do nodata



// National average growth rates
	use ${ddPG}/PG_premseries.dta, clear
	keep if mkt=="comp"
	keep state year *_R2
	rename *_R2 *
	gen mkup_nom = avgp - avgc
	qui replace mkup = mkup_nom/avgp
	
// Bring in CPI for next section
	merge m:1 year using ${ddPG}/PG_ext_cpi.dta, assert(3) nogen
	hashsort year
	replace cpi = cpi * avgp[1]	// counterfactual CPI series
	tempfile base
	save `base'
	
	use `base'
	keep if state=="US"
	tempfile nat
	save `nat'
	
	use `base'
	keep if state!="US"
	tempfile state
	save `state'
	
// Quick decomp
	use `state', clear
	qbys state (year): gen Dp = avgp[_N] - avgp[1]
	qbys state (year): gen Dc = avgc[_N] - avgc[1]
	keep state Dp Dc
	gduplicates drop
	gisid state
	reg Dp Dc
	loc r2 %3.2f e(r2)
	di `r2'
//	loc r2_pct = `r2'*100
	loc r2_pct `r2'*100
	di `r2_pct'

	
	
/*
------------------------------------------

Findings section/results intro

------------------------------------------
*/
	use `nat', clear
	hashsort year
	di "... found that mean insurance premiums grew by"
	di ="\$" + string(`=avgp[_N] - avgp[1]',"%5.0fc")
	di = string(`=100*(avgp[_N] - avgp[1])/avgp[1]',"%4.1f") + "%"
	
	di "Insurer markups decreased in proportional terms from"
	di string(`=100*(mkup[1])',"%4.1f") + "%"
	di "to"
	di string(`=100*(mkup[_N])',"%4.1f") + "%"

	// Share of growth that is claims (R2 decomp below)
	hashsort year
	di "Share of growth that is claims:"
	di `r2_pct'
	di "or"
	di string(100*`=(avgc[_N] - avgc[1])/(avgp[_N] - avgp[1])',"%3.1f")
	
	
/*
------------------------------------------

Results section

------------------------------------------
*/	

	hashsort year
	di "Mean premiums were (in 2024)"
	di string(`=avgp[_N]',"%5.0fc")
	
	
	use `state', clear
	keep if year==2024
	hashsort avgp
	di "Mean premiums per person varied across states from" // (2024)
	di ="\$" + string(`=avgp[1]',"%5.0fc") + " in " + state[1]
	di "to"
	di ="\$" + string(`=avgp[_N]',"%5.0fc") + " in " + state[_N]
	
	
	use `nat', clear
	hashsort year
	di "as we illustrate in figure 1... mean insurance premiums grew by"
	di ="\$" + string(`=avgp[_N] - avgp[1]',"%5.0fc")
	di string(`=100*(avgp[_N] - avgp[1])/avgp[1]',"%2.1fc") + "%"
	
	
	use `state', clear
	gisid state year
	qbys state (year): gen deltap_pct = (avgp[_N]/avgp[1] - 1)*100
	qbys state: keep if _n==1
	hashsort deltap_pct
	di "premium growth ranged from"
	di string(`=deltap_pct[1]',"%2.1fc") + "% in " + state[1]
	di "to" 
	di string(`=deltap_pct[_N]',"%2.1fc") + "% in " + state[_N]
	
	
	use `nat', clear	
	hashsort year
	di "whereas premiums grew by"
	di string(`=100*(avgp[_N] - avgp[1])/avgp[1]',"%2.1fc") + "%"
	di "health spending grew by"
	di ="\$" + string(`=avgc[_N] - avgc[1]',"%5.0fc")
	di string(`=100*(avgc[_N] - avgc[1])/avgc[1]',"%2.1fc") + "%"
	
	di "For context, if premiums had grown at the pace of general inflation"
	di ="\$" + string(`=cpi[_N] - cpi[1]',"%5.0fc")
	di string(`=100*(cpi[_N] - cpi[1])/cpi[1]',"%2.1fc") + "%"
	
	
	di "While insurer markups increased in dollar terms by "
	di ="\$" + string(`=mkup_nom[_N] - mkup_nom[1]',"%5.0fc")
	di string(`=100*(mkup_nom[_N] - mkup_nom[1])/mkup_nom[1]',"%2.1fc") + "%"
	di "they fell in percentage terms from"
	di string(`=100*(mkup[1])',"%4.1f") + "%"
	di "to"
	di string(`=100*(mkup[_N])',"%4.1f") + "%"

	di "R2 value of", `r2', "indicating", `r2_pct', "%"
	di "long difference"
	di string(100*`=(avgc[_N] - avgc[1])/(avgp[_N] - avgp[1])',"%3.1f")


	di "mean insurer markups were"
	use `nat', clear
	keep if year==2024
	di ="\$" + string(mkup_nom[1],"%3.0fc")
	di "approximately"
	di string(`=100*(mkup_nom[1]/avgp[1])',"%3.1f") + "%" 
	
	use `state', clear
	keep if year==2024
	hashsort mkup_nom
	di "markups varied from a median of"
	di ="\$" + string(mkup_nom[26],"%3.0fc") + " in " + state[26]
	di "to"
	di ="\$" + string(mkup_nom[_N],"%3.0fc") + " in " + state[_N]
	
exit



/*
	STOP
	
	STOP
	
	
	

// Compute growth (nominal and percent)
	hashsort year
	foreach v of varlist avgp avgc cpi mkup_nom mkup {
		di "`v' growth:"
		di "nominal:", _c
		di %10.2fc `v'[_N] - `v'[1]
		di "percent:", _c
		di %4.3f (`v'[_N] - `v'[1])/`v'
	}

// Share of growth that is claims	
	hashsort year
	di (avgc[_N] - avgc[1])/(avgp[_N] - avgp[1])
	di mkup[_N], mkup[1]
		

// Range of state level p (page 5)
	use ${ddPG}/PG_premseries.dta, clear
	keep if mkt=="comp" & state!="US"
	keep state year *_R2
	rename *_R2 *
	
	preserve
		keep if year==2024	
		hashsort avgp
		list if inlist(_n,1,_N), noobs
	restore
// Ranks in terms of growth rates (page 5)
	qbys state (year): gen dp = 100*(avgp[_N] - avgp[1])/avgp[1]
	keep if year==2024
	hashsort dp
	list state dp if inlist(_n,1,_N), noobs
	
// Ranks in terms of nominal markups	
	gen mkup_nom = avgp - avgc
	hashsort mkup_nom
	list if inlist(_n,26,_N)
	
STOP
	
	
	
	STOP
	
	STOP
	
	
	STOP
	use ${ddPG}/PG_premseries_nat_comp.dta, clear

	gen mkup = prem_avg - claims_avg
	foreach v of varlist prem_avg claims_avg cpi mkup {
		di "`v' growth:"
		di `v'[_N] - `v'[1]
		di (`v'[_N] - `v'[1])/`v'
	}
	
	// Share of growth that's claims
	di (claims_avg[_N] - claims_avg[1])/(prem_avg[_N] - prem_avg[1])


// Range of state level growth
	use ${ddPG}/PG_premseries_state_comp.dta, clear
	keep if year==2024
	hashsort prem_avg
	list state prem_avg if inlist(_n,1,_N)

	
	// Average markups (and range)
	cap drop mkup
	gen mkup = prem_avg - claims_avg
	gen mkup_pct = mkup/prem_avg
	summ mkup*, d
	
	hashsort mkup
	list state mkup if inlist(_n,1,_N)

	
// State growth rates
	use ${ddPG}/PG_deltas_stateprem_comp.dta, clear
	
	
e
di 


use 
