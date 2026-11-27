/*------------------------------------------------ Correcting outliers

Stuart Craig
20261028
*/

qui do ~/Dropbox/premium_growth/datawork/code/PG_main.do nodata

/*
--------------------------------------------------------

Identifying seesaw outliers and imputing over them
PG_cciio_submissions_clean.do (and edits)

--------------------------------------------------------
*/



*cap confirm file ${ddPG}/PG_cciio_submissions_clean.dta
*if _rc!=0 {
	use ${ddPG}/PG_cciio_submissions.dta, clear	

// Clean issuer ID
	gen id = issuer_code
	replace id = hios if missing(id)
	// UHG re-class
	qui replace id = 54297 if id==25720
	qui replace id = 18558 if id==83196
	qui replace id = 11512 if id==20235
	gisid id mkt year	

// Systematize these!	
	qui gen lives_p12_orig = livesp12
	qui gen lives_p3_orig = livesp3
	
// TN-specific issue where 50k lives got re-categorized between
// small/large (but not prem/claims)	
// NOTE: to move upstream with other covered lives issues
	cap drop temp_focal
	qui gen temp_focal = state=="TN" & id==14002
	cap drop temp_grouplives 
	cap drop temp_tot
	cap drop temp_share
	qui gen temp_grouplives = livesp12 if inlist(mkt,"small","large")
	qui gegen temp_tot = total(temp_grouplives), by(id year)
	qui gen temp_share = temp_grouplives/temp_tot
	cap drop temp_window
	qui gen temp_window = state=="TN" & inlist(mkt,"small","large") ///
							& id==14002 & inlist(year,2021,2023)
	qui replace temp_share = . if temp_window==0
	cap drop temp_avg 
	qui gegen temp_avg = mean(temp_share), by(state mkt id)
	qui replace livesp12 = temp_avg*temp_tot if ///
					state=="TN" & inlist(mkt,"small","large") ///
					& id==14002 & year==2022
	drop temp*
	
// 2015-2019 lives appear under-reported for 18558 in KS
	cap drop temp_focal
	qui gen temp_focal = id==18558 & mkt=="small" & state=="KS"
	foreach m in p12 p3 {
		cap drop temp_iseries
		qui gen temp_iseries = lives`m'
		qui replace temp_iseries = . if ///
			temp_focal & inrange(year,2015,2019)
		hashsort id state mkt year
		cap drop temp_ival
		qbys id state mkt: ipolate temp_iseries year, gen(temp_ival)				
		qui replace lives`m' = temp_ival if temp_focal & inrange(year,2015,2019)
	}
*/
// BCBS SC has covered lives issue in 2015
	cap drop temp_focal
	qui gen temp_focal = id==26065 & mkt=="small" & state=="SC"
	foreach m in p12 p3 {
		cap drop temp_iseries
		qui gen temp_iseries = lives`m'
		qui replace temp_iseries = . if ///
			temp_focal & inrange(year,2015,2019)
		hashsort id state mkt year
		cap drop temp_ival
		qbys id state mkt: ipolate temp_iseries year, gen(temp_ival)				
		qui replace lives`m' = temp_ival if temp_focal & inrange(year,2015,2019)
	}
// BCBS AL covered lives issue in 2017
	cap drop temp_focal
	qui gen temp_focal = id==46944 & mkt=="ind" & state=="AL"
	foreach m in p12 p3 {
		cap drop temp_iseries
		qui gen temp_iseries = lives`m'
		qui replace temp_iseries = . if ///
			temp_focal & year==2017
		hashsort id state mkt year
		cap drop temp_ival
		qbys id state mkt: ipolate temp_iseries year, gen(temp_ival)				
		qui replace lives`m' = temp_ival if temp_focal & year==2017
	}
	
	
	
// END NEW CODE							
	
	
// Outcome variables: average premiums and claims
	foreach t in p3 p12 {
		gen avgp_`t' = prem`t'/lives`t'
		gen avgc_`t' = claims`t'/lives`t'
	}
		
	gegen i = group(id mkt)
	tsset i year
	
	
// Model the state-market trend and calculate deviations from the MAD	
	cap drop ms
	cap drop wgt
	gegen ms = group(mkt state)
	
	// Do this separately for premiums and claims
	// do it for both forms
	// and do it fwd/lag
	foreach vt in c p {
	foreach m in p12 p3 {
	foreach direction in fwd lag {

		if "`direction'"=="fwd" loc stub f
		if "`direction'"=="lag" loc stub l
		
		
		// What if we log it?
		loc outcome "avg`vt'_`m'"
		/* Doesn't seem to move much
		cap drop logout
		gen logout = log(avg`vt'_`m')
		loc outcome "logout"
		*/
		
		
		/*
		Model: 
		y_{i,t} = beta_(s,m) y_{i,t-1} + mu_{i} + epsilon
		*/
		
		// Do it forward and backward
		loc d "l"
		if "`direction'"=="fwd" loc d "f"
		
		// Generate mkt-by-state specific lagged outcomes
		// - Could do insurer-by-state but it's computationally expensive
		//		and more noise
			qui summ ms
			forval i=1/`r(max)' {
				cap drop x_trend`i'
				qui gen x_ltrend`i' = 0
				qui replace x_ltrend`i' = `d'1.`outcome' if ms==`i'
			}		
		// Estimate the regression and get residuals
			qui reghdfe `outcome' x_ltrend*, absorb(i) res(r)
			cap drop pred
			qui predict pred, xbd
			drop r
			cap drop temp_r
			qui gen temp_r = avg`vt'_`m' - pred 
		// Calculate medians by market
			cap drop p50
			qui gegen p50 = median(temp_r), by(mkt state)
		// Compute the MAD
			// Distance to the median
			cap drop temp_dist
			qui gen temp_dist = abs(temp_r - p50)
			// Median distance from the median
			cap drop MAD
			qui gegen MAD = median(temp_dist), by(mkt state) 
		// Standardized residual distance from trend
			qui gen stdr = (temp_r - p50) / (1.4826*MAD)
			rename stdr z_avg`vt'_`m'_`direction'
			drop p50 MAD x_ltrend* temp* pred
	}
	}
	}

// Agreement? 
	loc k=3 // SDs away from the trend that indicates an outlier
	// TN large group fixed with k=3
	// RI large group fixed with k=3
	
	// Shut down the lag fwd stuff
	/*
	foreach v of varlist z_*fwd {
		qui replace `v'=0
	}
	*/
	
	// Premium problems in Part 1 & 2 but NOT Part 3
	cap drop temp_premprob_p12
	qui gen temp_premprob_p12 = (abs(z_avgp_p12_lag)>`k' & !missing(z_avgp_p12_lag)) ///
					   |(abs(z_avgp_p12_fwd)>`k' & !missing(z_avgp_p12_fwd))
	cap drop temp_premprob_p3 
	qui gen temp_premprob_p3 = (abs(z_avgp_p3_lag)>`k' & !missing(z_avgp_p3_lag)) ///
					   |(abs(z_avgp_p3_fwd)>`k' & !missing(z_avgp_p3_fwd))				   
	cap drop temp_imputep
	qui gen temp_imputep = temp_premprob_p12==1 & temp_premprob_p3==0
	
	
	// Claim problems in Part 1 & 2 but NOT Part 3
	cap drop temp_clmprob_p12
	qui gen temp_clmprob_p12 = (abs(z_avgc_p12_lag)>`k' & !missing(z_avgc_p12_lag)) ///
					   | (abs(z_avgc_p12_fwd)>`k' & !missing(z_avgc_p12_fwd))
	cap drop temp_clmprob_p3
	qui gen temp_clmprob_p3 = (abs(z_avgc_p3_lag)>`k' & !missing(z_avgc_p3_lag)) ///
					   |(abs(z_avgc_p3_fwd)>`k' & !missing(z_avgc_p3_fwd))
	cap drop temp_imputec
	qui gen temp_imputec = temp_clmprob_p12 ==1 & temp_clmprob_p3==0

	
	
// One off
	if ${lyr}==2024 {
		qui replace temp_imputep = 1 if state=="NJ" & mkt=="large" & id==91661 & year>2022
		* qui replace temp_imputep = 1 if state=="MO" & mkt=="large" & naic_group==537 & year>2015
		qui replace temp_imputep = 1 if inlist(state,"MO","KS") ///
			& inlist(naic_group,537,430) & year>2015
			
		/*	
		// NY OK	
		qui replace temp_imputep = 0 if state=="NY" & mkt=="large" & year>2022	
		qui replace temp_imputec = 0 if state=="NY" & mkt=="large" & year>2022
		*/
		
		// Bright HC premiums issue (exits year after)
		qui replace temp_imputep = 1 if state=="NC" & mkt=="ind" & year==2022 ///
												& id==37900
		// AL seems to be an issue in all years
		qui replace temp_imputep = 1 if state=="AL" & mkt=="ind" & id==73301										
		
		// BlueChoice Plans in DC should only be flagged in later years
		qui replace temp_imputep = 1 if state=="DC" & mkt=="ind" ///
			& inlist(id,78079,86052) & year>2019
	}
	
	// Pull all the p3 data if *either* claims or premiums have apparent errors
	foreach vt in prem claims lives {
		qui gen corr_`vt' = `vt'p12
		qui replace corr_`vt' = `vt'p3 if temp_imputec==1 | temp_imputep==1
	}
	
	
	
/*
------------------------------------------------

Analyze irregularities starting here

------------------------------------------------
*/

/*
	keep if state=="DC" & mkt=="ind"
	drop if missing(avgp_p12) & missing(avgp_p3)
	hashsort id year
	qby id: gen temp_diff = avgp_p12 - avgp_p12[_n-1]
	qui gegen temp_max = max(livesp12), by(id)
	* drop if temp_max<10
	
	qui gegen temp_totlives = total(livesp12), by(naic_group mkt year)
	qui gegen temp_totprem = total(premp12), by(naic_group mkt year)
	qui gen temp_avg = temp_totprem/temp_totlives
	hashsort year id
	list id naic_group year livesp12 livesp3 premp12 avgp* ///
		temp_imputep temp_diff company_name, sepby(year) noobs
	
	preserve
		gcollapse (sum) corr* , by(year) fast
		gen corr_avg = corr_prem/corr_lives
		tw line corr_avg year, ylab(0(2000)10000)
	restore
	
	STOP
	
	list id naic_group year livesp12 livesp3 premp12 avgp* ///
		temp_imputep temp_diff company_name corr_avg if naic_group==380, sepby(year) noobs
	*/
	
	

/*
	keep if state=="AL" & mkt=="ind"
	drop if missing(avgp_p12) & missing(avgp_p3)
	hashsort id year
	qby id: gen temp_diff = avgp_p12 - avgp_p12[_n-1]
	qui gegen temp_max = max(livesp12), by(id)
	* drop if temp_max<10
	
	qui gegen temp_totlives = total(livesp12), by(naic_group mkt year)
	qui gegen temp_totprem = total(premp12), by(naic_group mkt year)
	qui gen temp_avg = temp_totprem/temp_totlives
	hashsort year id
	list id naic_group year livesp12 livesp3 premp12 avgp* ///
		temp_imputep temp_diff company_name, sepby(year) noobs
	
	gen corr_avg = corr_prem/corr_lives
	list id naic_group year livesp12 livesp3 premp12 avgp* ///
		temp_imputep temp_diff company_name corr_avg if id==46944, sepby(year) noobs
	*/
	

*/	

/*
// BCBS NC ISSUE
// This really looks like over-reporting covered lives in 2023-2024
	keep if state=="NC" & mkt=="large"
	drop if missing(avgp_p12) & missing(avgp_p3)
	hashsort id year
	qby id: gen temp_diff = avgp_p12 - avgp_p12[_n-1]
	qui gegen temp_max = max(livesp12), by(id)
	//drop if temp_max<5000
	
	qui gegen temp_totlives = total(livesp12), by(naic_group mkt year)
	qui gegen temp_totprem = total(premp12), by(naic_group mkt year)
	qui gen temp_avg = temp_totprem/temp_totlives
	hashsort year naic_group id
	list id naic_group year livesp12 livesp3 premp12 avgp* ///
		temp_imputep temp_diff temp_avg company_name, sepby(year) noobs
	
	tw line avgp_* year if id==11512
	tw line lives* year if id==11512
	
	preserve
		foreach v of varlist lives* {
			gen bcbs_`v' = `v' if id==11512
			gen nonbcbs_`v' =`v' if id!=11512
		}
		gcollapse (sum) lives* bcbs* nonbcbs*, by(year) fast
		foreach v of varlist lives* bcbs* non* {
			qui replace `v' = `v'/1000
		}
		tw line lives* bcbs* non* year, ylab(0(200)800)
	restore
	
	// Don't see the trend in premiums
	preserve
		foreach v of varlist prem* {
			gen bcbs_`v' = `v' if id==11512
			gen nonbcbs_`v' =`v' if id!=11512
		}
		gcollapse (sum) prem* bcbs* nonbcbs*, by(year) fast
		foreach v of varlist prem* bcbs* non* {
			qui replace `v' = `v'/1000
		}
		tw line prem* bcbs* non* year, ylab(0(200)800)
	restore
*/


// MO/KS issues
// Solution: using P3 after 2015
/*

	//keep if state=="MO" & mkt=="large"
	keep if inlist(state,"MO","KS") & inlist(mkt,"large")
	drop if missing(avgp_p12) & missing(avgp_p3)
	hashsort mkt id year
	qby mkt id: gen temp_diff = avgp_p12 - avgp_p12[_n-1]
	qui gegen temp_max = max(livesp12), by(id)
	//drop if temp_max<5000
	
	preserve
		keep if inlist(naic_group,430,537)
		*gen group = mkt + "_" + state + "_" + string(id)
		gen group = state + "_" + string(id)
		keep mkt id year avgp_p12 group livesp12 premp12
		rename avgp_ avgp_
		rename livesp12 lives_
		rename premp12 prem_
		qui replace lives = lives/1000
		gegen ind = group(mkt id year)
		greshape wide avgp_ lives_ prem_, i(ind) j(group) s
		tw line avgp* year, xlab(2011/2024, angle(90) grid)
		tw line lives* year, xlab(2011/2024, angle(90) grid)
	restore
	
	hashsort year naic_group id
	list id naic_group year livesp12 premp12 avgp* ///
		temp_imputep temp_diff  company_name, sepby(year) noobs
	// 537 and 430
	preserve
		keep if inlist(naic_group,430,537)
		gcollapse (sum) premp12 livesp12, by(naic_group state year) 
		gen avgp = premp12/livesp12		
		tw 	line avgp year if state=="MO" & naic_group==537 || ///
			line avgp year if state=="KS" & naic_group==537 || ///
			line avgp year if state=="KS" & naic_group==430 	
	restore
	preserve
		gcollapse (sum) prem* lives* claims*, by(naic_group mkt year) fast
		tw line lives*  year if naic==537 || ///
			line prem* year if naic==537, yaxis(2)
			
		gen avgp_p12 = premp12/livesp12
		gen avgp_p3 = premp3/livesp3
		tw line avgp*  year if naic==537 
	restore

STOP
*/	
	



/*
// New Jersey: Horizon (covered lives)

	keep if state=="NJ" & mkt=="large"
	drop if missing(avgp_p12) & missing(avgp_p3)
	hashsort id year
	qby id: gen temp_diff = avgp_p12 - avgp_p12[_n-1]
	qui gegen temp_max = max(livesp12), by(id)
	drop if temp_max<3000
	hashsort year naic_group id
	list id naic_group year premp12 avgp* ///
		temp_imputep z_* if naic_group==1202 , sepby(year) noobs

	tw line premp12 premp3  year if id==91661 // Horizon BC
	tw line livesp12 livesp3 year if id==91661

	
	preserve
		foreach v of varlist lives* {
			gen bcbs_`v' = `v' if inlist(id,91661,13953)
			gen nonbcbs_`v' =`v' if !inlist(id,91661,13953)
		}
		gcollapse (sum) lives* bcbs* nonbcbs*, by(year) fast
		foreach v of varlist lives* bcbs* nonbcbs* {
			qui replace `v' = `v'/1000
		}
		tw line lives* bcbs* non* year, ///
			xlab(2011/2024, angle(90) grid)	ylab(0(200)1000) ///
		legend(order(1 "Overall Part 3" ///
						 2 "Overall Parts 1 & 2" ///
						 3 "BCBS Part 3" ///
						 4 "BCBS Parts 1 & 2" ///
						 5 "Non-BCBS Part 3" ///
						 6 "Non-BCBS Parts 1 & 2"))	ytitle("Lives (1k)")
	restore
	
	// Don't see the trend in premiums
	preserve
		foreach v of varlist prem* {
			gen bcbs_`v' = `v' if inlist(id,91661,13953)
			gen nonbcbs_`v' =`v' if !inlist(id,91661,13953)
		}
		gcollapse (sum) prem* bcbs* nonbcbs*, by(year) fast
		foreach v of varlist prem* bcbs* non* {
			qui replace `v' = `v'/1000000
		}
		tw line prem* bcbs* non* year, xlab(2011/2024, angle(90) grid) ///
			legend(order(1 "Overall Part 3" ///
						 2 "Overall Parts 1 & 2" ///
						 3 "BCBS Part 3" ///
						 4 "BCBS Parts 1 & 2" ///
						 5 "Non-BCBS Part 3" ///
						 6 "Non-BCBS Parts 1 & 2"))	ytitle("Premiums $1m")		 
	restore
	

*/

/*
	keep if state=="SC" & mkt=="small"
	drop if missing(avgp_p12) & missing(avgp_p3)
	hashsort id year
	qby id: gen temp_diff = avgp_p12 - avgp_p12[_n-1]
	qui gegen temp_max = max(livesp12), by(id)
	drop if temp_max<3000
	hashsort year naic_group id
	list id naic_group year premp12 lives* avgp* ///
		temp_imputep temp_diff z_avgp* if id==26065, sepby(year)
*/


// NY: issue isn't obvious here
/*
	keep if state=="NY" & mkt=="large"
	drop if missing(avgp_p12) & missing(avgp_p3)
	hashsort id year
	qby id: gen temp_diff = avgp_p12 - avgp_p12[_n-1]
	qui gegen temp_max = max(livesp12), by(id)
	drop if temp_max<10000
	hashsort year naic_group id
	list id naic_group year premp12 lives* avgp* ///
		temp_imputep temp_diff company_name if naic_group==707, sepby(year)
		STOP
		
	list id naic_group year premp12 avgp* z_*fwd ///
		temp_imputep temp_diff if id==54297, sepby(year) noobs
	
	
		
*/
	
//	STOP
	// TEMP
	/*
	keep if state=="KS" & mkt=="small"
	drop if missing(avgp_p12) & missing(avgp_p3)
	hashsort id year
	qby id: gen temp_diff = avgp_p12 - avgp_p12[_n-1]
	qui gegen temp_max = max(livesp12), by(id)
	drop if temp_max<3000
	list id year naic_group premp12 lives* avgp* temp_diff if id==18558, sepby(id)
	*/

/*	
------------------------------------------------	

New interpolation procedure

------------------------------------------------
*/	

// If there is extreme volatility in both measures, interpolate
	cap drop temp_to_int
	qui gen temp_to_int = (temp_premprob_p12==1 | temp_clmprob_p12) ///
					& temp_imputec==0 & temp_imputep==0
	foreach vt in prem claims lives {
		cap drop temp_iseries
		qui gen temp_iseries = corr_`vt' if temp_to_int!=1
		hashsort id mkt year
		cap drop temp_ivalue
		qby id mkt: ipolate temp_iseries year, generate(temp_ivalue)
		qui replace corr_`vt' = temp_ivalue if temp_to_int==1
	}

	
// BELOW HERE IS ALL OLD PROCESS DO NOT NEED TO EDIT	
	
	
// Additional cleaning 
	// (setting the corr series to missing for additional problems)
	cap drop temp_todrop
	qui gen temp_todrop = 0
	qui replace temp_todrop = 1 if corr_lives<=0 | corr_prem<=0 | corr_claim<=0
	qui replace temp_todrop = 1 if missing(corr_lives) | missing(corr_prem) | missing(corr_claim)
	foreach v of varlist corr_* {
		qui replace `v' = . if temp_todrop==1
	}
	
	
	drop temp* z_* i ms hios issuer_code 
	drop avg* // to recompute post-cleaning
	rename corr_* *_corr
	rename *p3 *_p3
	rename *p12 *_p12
	
*	save ${ddPG}/PG_cciio_submissions_clean.dta, replace
*}

/*
--------------------------------------------------------

Process into prem series and evaluate
- Straight from PG_premseries.do

--------------------------------------------------------
*/
	
	gcollapse (sum) *prem* *claim* *lives*, by(state mkt year) fast

	// Original measure
	qui gen prem_orig   	= prem_p3
	qui gen claims_orig 	= claims_p3
	qui gen lives_orig 		= lives_p3_orig 
	qui replace lives_orig 	= ind_livesp3orig if mkt=="ind"
	qui replace lives_orig 	= small_livesp3orig if mkt=="small"
	drop ind_lives*orig small_lives*orig
	
	// Merged market fix (M1)
	qui gen prem_M1 	= prem_p3
	qui gen claims_M1 	= claims_p3
	qui gen lives_M1 	= lives_p3_orig
	
	// Replication (R1)
	qui gen prem_R1 	= prem_p12
	qui gen claims_R1 	= claims_p12
	qui gen lives_R1 	= lives_p12_orig
	
	// Replication (Parts 1 & 2)
	qui gen prem_R2		= prem_corr
	qui gen claims_R2	= claims_corr
	qui gen lives_R2	= lives_corr
	
	keep state mkt year *_orig *_M1 *_R1 *_R2
	
	// National average
	preserve
		gcollapse (sum) prem* claims* lives* , by(mkt year) fast
		gen state = "US"
		tempfile nat
		save `nat'
	restore
	append using `nat'
	
	preserve
		gcollapse (sum) prem* claims* lives*, by(state year) fast
		gen mkt = "comp"
		tempfile comp
		save `comp'
	restore
	append using `comp'
	
	foreach m in orig M1 R1 R2 {
		qui gen avgp_`m' = prem_`m'/lives_`m'
		qui gen avgc_`m' = claims_`m'/lives_`m'
		qui gen mkup_`m' = prem_`m'/claims_`m'
	}
	
	save ${ddPG}/PG_premseries_adj.dta, replace
	
/*
--------------------------------------------------------

Remaining problems

--------------------------------------------------------
*/
use ${ddPG}/PG_premseries_adj.dta, clear
cap mkdir ${oPG}/supp2


// DC ind
	preserve
		keep if state=="DC" & mkt=="ind" // small pop in 2015?
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid) ///
			ylab(0(2000)10000) 
	restore
	
	STOP

// Relatively small -- move on
	preserve
		keep if state=="UT" & mkt=="small" // small pop in 2015?
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid) ///
			ylab(0(2000)8000) 
	restore
	

// SC -- small pop in 2015	--> solved by tightening k=3
// Safe
	preserve
		keep if state=="SC" & mkt=="small" // small pop in 2015?
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
	restore
*/


// RI --> solved by tightening k=3
// Very safe
	preserve
		keep if state=="RI" & mkt=="large" // small pop in 2015?
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
	restore

// NM small	--> interpolation
// Very safe
	preserve
		keep if state=="NM" & mkt=="small" 
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
	restore
	

// MO/KS issues
// Somewhat safe
	// MO large group --> using p3 after 2015
	preserve
		keep if state=="MO" & mkt=="large" // small pop in 2015?
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
		
		tw line avgp_R1 avgp_M1 avgp_R2 year, ///
			xlab(2011/2024, angle(90) grid) ///
			legend(order(1 "Parts 1 & 2" 2 "Part 3" 3 "Our measure") ///
				ring(0) pos(11) col(1)) ylab(0(2000)8000) ///
				ytitle("Average Premiums") xtitle("")
	restore
	
	// MO small group 
	preserve 
		keep if state=="MO" & mkt=="small"
		hashsort year
		tw line avgp_* avgc_R2 year, xlab(2011/2024, angle(90) grid)
	restore
	preserve 
		keep if state=="MO" & mkt=="large"
		hashsort year
		tw line avgp_* avgc_R2 year, xlab(2011/2024, angle(90) grid)
	restore
	
	// KS large group --> using p3 after 2015
	preserve // using P3 after 2015
		keep if state=="KS" & mkt=="large"
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
	restore
	
	// Interpolation of lives over 2016-2019
	preserve // interpolation of lives
		keep if state=="KS" & mkt=="small" 
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
	restore
	
// TN --> fixed by re-apportioning covered lives (very safe)
	preserve
		keep if state=="TN" & mkt=="large" // 50k lives got split re-categorized across small and large
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
	restore
	preserve
		keep if state=="TN" & mkt=="small" // 50k lives got split re-categorized across small and large
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
	restore

//---------------------Unresolved	
	
// NJ large group (2023/2024 have major issues) --> demanding P3 after 2022
// UNRESOLVED
	preserve
		keep if state=="NJ" & mkt=="large" // small pop in 2015?
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
	restore
	
// NC large group (2023-2024) problem?  
// UNRESOLVED
	preserve
		keep if state=="NC" & mkt=="large" 
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
	restore
	/* Small group seems to be OK
	preserve
		keep if state=="NC" & mkt=="small" 
		hashsort year
		tw line avgp_* avgc_R1 year, xlab(2011/2024, angle(90) grid)
	restore
	*/
	preserve
		keep if state=="NC" & mkt=="ind" 
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
	restore

// NY 2011-2013 are low --> can solve by capping large changes
// seems to be about covered lives
// UNRESOLVED
	preserve // I can't determine this isn't real
		keep if state=="NY" & mkt=="large" 
		hashsort year
		tw line avgp_* year, xlab(2011/2024, angle(90) grid)
	restore

	
	
// IND: NC, UT, 
// Large: AK


/* Questions:

# Composite
NC: comp
	- Where?
NJ 2024 is suspicious, but idk what to do unless we through out BCBS
NY 2011-2013 is suspicious

# Ind
- AL -- another Bright case
- DC is messed up again...

- KY 2013-2014
- LA 2021-onward?

# Large (all known)
- NC 2023-2024
- NJ 2023-2024

# Small ALL GOOD
*/
exit
