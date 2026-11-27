/*------------------------------------------------------------------- PG_main.do
Main control file for premium growth work. 

Start: 	20241218
Latest:	20261027
Stuart V. Craig
*/
args nodata



// Directories
	global rootdir "~/Dropbox/prem_cost_growth/"
	global scPG "${rootdir}/code"
	global rdPG "${rootdir}/rawdata"
	global ddPG "${rootdir}/deriveddata"
	global  tPG "${rootdir}/temp"
	global  oPG "${rootdir}/output"
	// Storing large raw data files in another 
	// repository for cross-project work
	global  rdM "~/Dropbox/_data/cciio/rawdata"
	
// Some additional ado files	
	adopath + ~/Dropbox/ado_shared
	adopath + ${scPG}/ado 

// Colors
	global c1 "27 158 119"  
	global c2 "217 95 2"   
	global c3 "117 112 179"  

// Most recent year of CCIIO data
	global lyr 2024

// Exit if running single file
	if "`nodata'"=="nodata" exit


/*
------------------------------------------------

Data prep

------------------------------------------------
*/

// Download CPI from FRED
	qui do ${scPG}/PG_ext_cpi.do

// Read in the CCIIO data (multiple forms)
	do ${scPG}/PG_cciio_submissions.do
	
// Construct the premium series
	do ${scPG}/PG_premseries.do
	
	
exit
/*
------------------------------------------------

Analysis

------------------------------------------------
*/	






/*
// Special problems
cap mkdir ${oPG}/mkt_corrections
foreach m in small ind {
foreach s in MA ME VT DC NE  {
use ${ddPG}/PG_premseries.dta, clear	
keep if mkt=="`m'" & state=="`s'"
	tw line avgp_orig year, col(gs9) || ///
	line avgp_M1 year, col("${c1}") || ///
	line avgp_R1 year, col("${c2}") || ///
	line avgp_R2 year, col("${c3}") ///
	xtitle("") xlab(2011/2024, angle(90)) ///
	ylab(0(2000)8000, format(%12.0fc)) ytitle("Average Premiums ($)") ///
	legend(order(	1 "Original: Part 3 (raw)" ///
					2 "M1: Part 3 (merged market correction)" ///
					3 "R1: Parts 1&2 (raw)" ///
					4 "R2: Parts 1&2 (outlier corrected using Part 3)") ///
					ring(0) pos(4) col(1))
graph export ${oPG}/mkt_corrections/PG_mktcorrections_`m'_`s'.png, width(2000) replace

}
}
}
e
*/





	exit
	
	
STOP

gen avgp_orig = premp3/livesp3
gen avgp_rep  = premp12/livesp12
gen avgp_corr = corr_prem/corr_lives

gen avgc_orig = claimsp3/livesp3
gen avgc_rep  = claimsp12/livesp12
gen avgc_corr = corr_claim/corr_lives
	
//tw line avg_orig avg_rep avg_corr year if state=="MS" & mkt=="ind"

// Biggest differences between corrected and uncorrected
gen temp_diff = abs(avgp_corr - avgp_rep)
tab state if temp_diff>1000

/*
qui glevelsof state if temp_diff>1000 & mkt=="ind", local(states)
//loc s "NE"
foreach s of local states {
loc m "ind"
tw line avgp_orig year if state=="`s'" & mkt=="`m'" ///
	|| line avgp_rep year if state=="`s'" & mkt=="`m'" ///
	|| line avgp_corr year if state=="`s'" & mkt=="`m'", lp(dash) ///
	legend(order(1 "Part 3 (de-merged)" 2 "Part 1/2: Replication" 3 "Part 1/2: Clean") ring(0) pos(4) col(1)) ///
	ylab(0(2000)8000)
graph export ${oPG}/stateerrors/PG_stateerror_ocorr_`m'_`s'.png, width(2000) replace

}



foreach series in orig rep corr {
	preserve
		qbys state mkt (year): gen ld_prem  = avgp_`series'[_N] - avgp_`series'[1]
		qbys state mkt (year): gen ld_claim = avgc_`series'[_N] - avgc_`series'[1]
		qbys mkt state: keep if _n==1
		di "`series'"
		foreach m in large small ind {
			di "`m'", _c
			qui reg ld_prem ld_claim if mkt=="`m'"
			di `e(r2)'
		}
	restore
}
*/


// Composite
foreach mkt in comp large small ind {
use ${ddPG}/PG_premseries.dta, clear
qui keep if mkt=="`mkt'" & state!="US"
foreach series in orig R1 M1 R2 {
	preserve
		gcollapse (sum) *prem* *claims* *lives*, by(state year) fast
		*rename corr_* *corr
		gen avgp_`series' = prem_`series'/lives_`series'
		gen avgc_`series' = claims_`series'/lives_`series'
		qbys state (year): gen ld_prem  = avgp_`series'[_N] - avgp_`series'[1]
		qbys state (year): gen ld_claim = avgc_`series'[_N] - avgc_`series'[1]
		qbys state: keep if _n==1
		
		* list
		
		di "`mkt'", "`series'", _c
		qui reg ld_prem ld_claim 
		di `e(r2)'
	restore
}
}



STOP
// Figure 1
preserve

	gcollapse (sum) *prem* *claims* *lives*, by(year) fast
	rename corr_* *corr
	foreach m in p3 p12 corr {
		gen avgp_`m' = prem`m'/lives`m'
		gen avgc_`m' = claims`m'/lives`m'
		gen mkup_`m' = prem`m'/claims`m'
	}

	tw line avgp_p3 avgp_p12 avgp_corr year, ///
		ylab(0(2000)8000, format(%12.0fc)) ytitle("Average Premiums") ///
		xlab(2011/2024, angle(90)) xtitle("") ///
		legend(order(1 "Part 3 (Original)" 2 "Part 1 & 2" 3 "Corrected") ///
			ring(0) pos(4) col(1))
	graph export ${oPG}/PG_corr_fig1a.png, width(2000) replace

	foreach v of varlist mkup* {
		qui replace `v' = (`v' - 1)*100
	}

	tw line mkup_p3 mkup_p12 mkup_corr year, ///
		ylab(0(5)25) xlab(2011/2024, angle(90)) xtitle("") ytitle("Insurer Markups (%)") ///
		legend(order(1 "Part 3 (Original)" 2 "Part 1 & 2" 3 "Corrected") ///
			ring(0) pos(4) col(1))
	graph export ${oPG}/PG_corr_fig1b.png, width(2000) replace

restore
	
/*	
Examples: 
	
	list year premp3 livesp3 avgp_p3 ///
					premp12 livesp12 avgp_p12 ///
					z_avg* temp_impute* if id==79222 & mkt=="ind", noobs	
	
	// South Carolina example
	list year premp3 livesp3 avgp_p3 ///
					premp12 livesp12 avgp_p12 ///
					z_avg* temp_impute* if id==79222 & mkt=="ind", noobs	
	

	cap drop temp_diff
	qui gen temp_diff = avgp_p12 - avgp_p3 if avgp_p12>=0 & avgp_p3>=0 ///
										& !missing(avgp_p12) & !missing(avgp_p3)
	cap drop temp_bigdiff
	qui gen temp_bigdiff = temp_diff>100  if temp_diff<.
	
	*/
	
	
	STOP
// 1. Corrected measure of covered lives
// 2. The Part12 method
// 3. Putting it together	


	
	// One of three has a wildly different percent change
	
	
	e	
		
// Figure 1 -- composite premiums and claims
	use ${ddPG}/PG_cciio_submissions.dta, clear	

	gen livesp3_orig = livesp3
	qui replace livesp3_orig = small_livesp3orig if mkt=="small"
	qui replace livesp3_orig = ind_livesp3orig if mkt=="ind"

	gcollapse (sum) lives* claims* prem*, by( year) fast
	
	gen avgp_orig = premp3/livesp3_orig
	gen avgp_corr = premp12/livesp12
	
	gen avgclaim_orig = claimsp3/livesp3_orig
	gen avgclaim_corr = claimsp12/livesp12
	
	tw line avgp* year ///
	tw line avgclaim* year ///
	
	
	// Markups
	gen mkup_orig = (premp3/claimsp3 - 1)*100
	gen mkup_new = (premp12/claimsp12 - 1)*100
	
	tw line mkup_orig year || line mkup_corr year, ///
		ylab(0(5)25) ytitle("Markups (%)") ///
		xlab(2011/2024, angle(90)) xtitle("") ///
		legend(order(1 "Original" 2 "Replication") ring(0) pos(4))

	
	
// Figure 2	
	use ${ddPG}/PG_cciio_submissions.dta, clear	
	gen livesp3_orig = livesp3
	qui replace livesp3_orig = small_livesp3orig if mkt=="small"
	qui replace livesp3_orig = ind_livesp3orig if mkt=="ind"

	gcollapse (sum) lives* claims* prem*, by(state year) fast
	gen avgp_orig = premp3/livesp3_orig
	gen avgp_corr = premp12/livesp12
	
	gen avgclaim_orig = claimsp3/livesp3_orig
	gen avgclaim_corr = claimsp12/livesp12
	
	qbys state (year): keep if inlist(_n,1,_N)
	keep avgp* avgclaim* state year
	gegen i = group(state)
	greshape wide avgp* avgclaim*, i(i) j(year)
	
	gen dp_orig = avgp_orig2024 - avgp_orig2011 
	gen dc_orig = avgclaim_orig2024 - avgclaim_orig2011
	gen dp_corr = avgp_corr2024 - avgp_corr2011
	gen dc_corr = avgclaim_corr2024 - avgclaim_corr2011
	
	tw scatter dp_orig dc_orig || ///
		scatter dp_corr dc_corr
		
	reg dp_corr dc_corr
	
	
	
	use ${ddPG}/PG_cciio_submissions.dta, clear	
	gcollapse (sum) lives* claims* prem*, by(state mkt year) fast
	gen avgp = premp12/livesp12
	gen avgc = claimsp12/livesp12
	qbys state mkt (year): gen dp = avgp[_N] - avgp[1]
	qbys state mkt (year): gen dc = avgc[_N] - avgc[1]
	qbys state mkt year: keep if _n==1
	
	bys mkt: reg dp dc
	
	
exit	
	
	
// Construct state/national premium series
	qui do ${scPG}/PG_premseries.do
	
// Calculate state level changes and identify high/low growth states	
	qui do ${scPG}/PG_deltas.do
	
		
	
/*
------------------------------------------

Analysis
- Finalizing

------------------------------------------
*/	


// Time series with 

// Decomp (3 markets, what about a composite?)

	forval i=1/4 {
		do ${scPG}/PG_decomp.do `i'
	}	

// Maps

	forval i=1/4 {
		qui do ${scPG}/PG_dfig_maps.do `i'
	}

	
exit





// Time series (national average)
	qui do ${scPG}/PG_dfig_TSnatavg.do
	
// Growth rank bars
	

// Rank table? Where else is this? 	





exit	
/*
------------------------------------------

Analysis

------------------------------------------
*/	

// Maps
	*qui do ${scPG}/PG_dfig_maps.do

// Time series graphs
	*qui do ${scPG}/PG_dfig_pseries.do

// Decomposition
	foreach g in 1 2 3 4 {
		qui do ${scPG}/PG_decomp_rev.do `g'
	}
	
	e
	
// Massachusetts/5500	
	* qui do ${scPG}/PG_dfigs_5500.do

	
	
exit	
