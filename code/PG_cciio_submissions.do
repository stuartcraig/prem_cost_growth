/*------------------------------------------------------ PG_cciio_submissions.do
Ingest/prepare the raw CCIIO reporting data
- Raw public use data files can be obtained directly from 
	https://www.cms.gov/marketplace/resources/data/medical-loss-ratio-data-systems-resources

Stuart Craig
20261028
*/

//qui do ~/Dropbox/_data/cciio/code/MLR_main.do nodata
qui do ~/Dropbox/premium_growth/datawork/code/PG_main.do nodata


// Stick anything here for break the confirm file statements
loc rebuild ""
// Most recent year
loc lyr ${lyr}


/*
--------------------------------------------

First, pull the raw data and stack it

--------------------------------------------
*/

	cap confirm file ${tPG}/temp_cciiopull_all.dta `rebuild' 
	if _rc!=0 {

		// Loop over each year pulling the header and submission files
		forval y=2011/`lyr' {
		
			cap confirm file ${tPG}/temp_cciiopull_`y'.dta `rebuild'
			if _rc!=0 {
			// Header
				loc fn0 "MR_Submission_Template_Header.csv"
				if `y'==2012 loc fn0 = lower(subinstr("`fn0'","_","-",.))
				qui import delimited ${rdM}/cms/`y'/`fn0', clear asdouble
				cap rename *mr_submission_template_id mr_submission_template_id // weird leading char there
				qbys mr_submission_template_id: assert _N==1
				tempfile header
				save `header'
				

			// Bulding up the other pieces	
				// Part 1/2
				loc fn1 "MR_Submission_Template_Part1_2.csv"
				if `y'>2013 loc fn1 "Part1_2_Summary_Data_Premium_Claims.csv"
				if `y'==2012 loc fn1 = lower(subinstr("`fn1'","_","-",.))
				import delimited ${rdM}/cms/`y'/`fn1', clear asdouble
				cap rename *mr_submission_template_id mr_submission_template_id // weird leading char there
				tempfile p12
				save `p12'
				
				// Part 5 (3 in later years)
				loc fn2 "MR_Submission_Template_Part5.csv"
				if `y'>2013 loc fn2 "Part3_MLR_Rebate_Calculation.csv"
				if `y'==2012 loc fn2 = lower(subinstr("`fn2'","_","-",.))
				import delimited ${rdM}/cms/`y'/`fn2', clear asdouble
				cap rename *mr_submission_template_id mr_submission_template_id // weird leading char there
				qui gen part = "MLR"
				append using `p12'
				qui replace part = "Prem_Claims" if missing(part)

				merge m:1 mr_submission_template_id using `header', assert(3) nogen
				
				gen year = `y'
				save ${tPG}/temp_cciiopull_`y'.dta, replace
			}
		
		di `y', _c
		}


		// Put it all together
			tempfile build
			loc c=0		
			forval y=2011/`lyr' {
				loc ++c
				use ${tPG}/temp_cciiopull_`y'.dta, clear
				drop if business_state=="Grand Total"
				
				if `c'>1 append using `build'
				save `build', replace
			}
			
			foreach v of varlist business_state domic*state {
				cap drop st_name
				gen st_name = upper(`v')
				merge m:1 st_name using ${rdM}/ES_statekey.dta, assert( 1 3) nogen keepusing(st_abbrev)
				qui replace `v' = st_abbrev if length(`v')>2
				drop st_name st_abbrev
			}
			
			save ${tPG}/temp_cciiopull_all.dta, replace
			
			
			/*
			forval y=2011/`lyr' {
				erase ${tM}/temp_cciiopull_`y'.dta
			}
			*/
	}	


/*
--------------------------------------------

Pulling relevant items from the submissions

--------------------------------------------
*/	
	

*cap confirm file ${tPG}/temp_submissions.dta
cap confirm file ${ddPG}/PG_cciio_submissions.dta
if _rc!=0 {

use ${tPG}/temp_cciiopull_all.dta, clear

// Basic cleaning
	drop mdcr*
	rename cmm_individual_* ind_*
	rename cmm_small_group_* small_*
	rename cmm_large_group_* large_*
	rename row row
	rename business_state state
	drop if inlist(state,"GU","VI","PR","AS","MP","")

// Issuer ID (smaller than an insurer)
	gen issue_id = issuer_code
	qui replace issue_id = hios if missing(issue_id)
	gisid issue_id row year 
		// this uniquely identifies a submission (prior to reshaping)

// Row categorization (not used directly, for coder convenience)
	format small* ind* %20.0fc
	cap drop row_select
	qui gen row_select = ""
	qui replace row_select = "Claims" if strpos(row,"INCURRED_CLAIM")>0
	qui replace row_select = "Prem"	  if strpos(row,"PREMIUM")>0 
	qui replace row_select = "Lives"  if strpos(row,"LIFE")>0 | strpos(row,"LIVES")>0
	

// Lookup programs	
{
/*
// Program for assessing the merged markets issue
cap prog drop plu_split
prog define plu_split
	args pid state vl
	
	//hashsort mr_sub
	list year   ind_yearly 	small_yearly ///
				ind_cy 		small_cy ///
				row `vl' ///
				if naic_group_code==`pid' & state=="`state'" ///
					& !missing(row_select) ///
			, noobs sepby(mr)
	
end

hashsort mr_sub row_select
plu 4742 MA "row_select part"

foreach t in small ind large {
	qui gen `t'_prem 	= `t'_yearly if strpos(row,"TOTAL_DIRECT_PREMIUM_EARNED")>0
	qui gen `t'_claims	= `t'_yearly if strpos(row,"TOTAL_INCURRED_CLAIMS_PT1")>0
	qui gen `t'_lives	= `t'_yearly if row=="NUMBER_OF_LIFE_YEARS"
}
plu 4742 MA "row_select ind_claims"

// Outlier issue -- as it appears in the data
plu 1295 MS



cap prog drop plu_lags
prog define plu_lags
	args pid state vl
	
	qui glevelsof issue_id if naic_group_code==`pid' &state=="`state'", local(is)
	//hashsort mr_sub
	
	foreach i of local is {
	list year   ind_yearly 	ind_cy ///
				ind_py1 ind_py2 ind_deferred* ///
				row part `vl' issue_id ///
				if naic_group_code==`pid' & state=="`state'" ///
					& inlist(row_select,"Prem","Claims") & issue_id==`i' ///
			, noobs sepby(mr)
	}
end



cap prog drop plu_large
prog define plu_large
	args pid state vl
	
	qui glevelsof issue_id if naic_group_code==`pid' &state=="`state'", local(is)
	//hashsort mr_sub
	
	foreach i of local is {
	list year   large_yearly 	large_cy ///
				large_py1 large_py2 large_deferred* ///
				row part `vl' issue_id ///
				if naic_group_code==`pid' & state=="`state'" ///
					& inlist(row_select,"Prem","Claims","Lives") & issue_id==`i' ///
			, noobs sepby(mr)
	}
end


hashsort mr_sub part row_select
plu_lags 4742 MA


*/
}

foreach t in small ind large {
	qui gen `t'_prem_p3 	= `t'_cy if strpos(row,"PREMIUM_EARNED_INCLUDING_FSHRP")>0
	qui gen `t'_claims_p3	= `t'_cy if strpos(row,"ADJ_INCURRED_CLAIMS_RESTATED")>0
	qui gen `t'_lives_p3	= `t'_cy if row=="LIFE_YEARS_TO_DETERMINE_CRED"
	*qui gen `t'_lives_split = `t'_yearly if row=="NUMBER_OF_LIFE_YEARS"
}

// Alternative measures
foreach t in small ind large {
	qui gen `t'_prem_p12   = `t'_yearly if strpos(row,"TOTAL_DIRECT_PREMIUM_EARNED")>0
	qui gen `t'_claims_p12 = `t'_yearly if strpos(row,"TOTAL_INCURRED_CLAIMS")>0 ///
											| strpos(row,"TOTAL_ADJ_INCURRED_CLAIMS")>0 /// 2011 has different row names
											| strpos(row,"TOTAL_ADJ_INCURRED_CLAIMS_YR")>0
	qui gen `t'_lives_p12  = `t'_yearly if strpos(row,"NUMBER_OF_LIFE_YEARS")>0
}


/*
hashsort year row_select
plu_large 1202 NJ
*/

*hashsort mr_sub row_select
*plu 4742 MA "row_select ind_claims" 
//---------------------------------------------------
*STOP // stopping here to clean the lagged reporting
//---------------------------------------------------

gcollapse (max) *_prem* *_claims* *_lives*, ///
	by(mr_submission year naic* company* state issuer hios) fast


// Identifying joint reporting of merged markets (part 3)
	gen temp1 = abs(ind_lives_p3 - small_lives_p3)<1
	tab state temp1 if !missing(ind_lives_p3)&ind_lives_p3>0 // MA, VT, DC
	// https://www.cbsnews.com/baltimore/news/d-c-merges-insurance-markets-under-health-care-law/
	gen temp2 = inrange((ind_lives_p12 + small_lives_p12)/ind_lives_p3,0.9,1.1)
	qui gen temp_adj = (temp1==1) ///
					 & (temp2==1) ///
					 & !missing(ind_lives_p3)&!missing(small_lives_p3) ///
					 & ind_lives_p3>=1 & small_lives_p3>=1
	* tab state temp2 if temp_adj==1 [aw=ind_lives], cell nof
	// Confirm this is only editing merged markets
	assert inlist(state,"MA","VT","ME","DC") if temp_adj==1

// Implementing the adjustment
	gen temp_ratio = ind_lives_p12/(ind_lives_p12 + small_lives_p12)
	gen ind_lives_p3_orig = ind_lives_p3
	gen small_lives_p3_orig = small_lives_p3
	qui replace ind_lives_p3   = ind_lives_p3*temp_ratio 			if temp_adj==1
	qui replace small_lives_p3 = small_lives_p3*(1 - temp_ratio) 	if temp_adj==1
	rename temp_adj adj
	drop temp*

	
/*
--------------------------------------------

Reshape to mkt observation and
collapse to state-year

--------------------------------------------
*/


rename *_p3* *p3*
rename *_p12* *p12*
rename *_orig *orig


foreach t in prem claims lives {
foreach f in 12 3 {
	rename *_`t'p`f' `t'p`f'_*
}
}
greshape long premp3_ premp12_ claimsp3_ claimsp12_ ///
	livesp3_ livesp12_, i(mr_sub) j(mkt) s
rename *_ *
compress
save ${ddPG}/PG_cciio_submissions.dta, replace
}


exit




/*

use ${tPG}/temp_submissions.dta, clear
rename *p3 *_p3
rename *p12 *_p12


// Composite
preserve
	gcollapse (sum) *prem* *claims* *lives*, by(year) fast
	gen state = "US"
	tempfile nat
	save `nat'
restore
gcollapse (sum) *prem* *claims* *lives*, by(state year) fast
append using `nat'









exit





/*
--------------------------------------------

Cleaning the data

--------------------------------------------
*/

// Drop filings with missing data an unreasonably small life years
foreach v of varlist lives prem claims {
	drop if missing(`v') | `v'<=0
}
drop if lives<50

// These look OK actually (Humana in OH and GA, lives produce reasonable premiums)
*list if altlives>10000 & lives<500 & !missing(altlives)
//list if avg>12000


gen avg=prem/lives

// Drop above and below 99th percentile
preserve
	gcollapse (p1) ll=avg (p99) ul=avg, by(mkt year) fast
	tempfile pcut
	save `pcut'
restore
merge m:1 mkt year using `pcut', assert(3) nogen


// Generate a top coded series
foreach v of varlist lives claims prem {
	gen `v'_tc = `v' if inrange(avg,ll,ul)
}

gcollapse (sum) lives* claims* prem* alt*, by(mkt state year) fast

gen avg_raw = prem/lives
gen avg_tc  = prem_tc/lives_tc
tw kdensity avg_raw if mkt=="ind" || kdensity avg_tc if mkt=="ind"

/*
preserve
	keep if state=="MA"
	gcollapse (sum) lives* claims* prem* alt*, by(mkt year) fast
	gen avg=prem_tc/lives_tc
	tw 	line avg year if mkt=="large" || ///
		line avg year if mkt=="small" || ///
		line avg year if mkt=="ind", ///
		ylab(0(2000)8000, format(%12.0fc)) xlab(2011/2024, angle(90)) ///
		ytitle("Average Premiums ($)") xtitle("") ///
		legend(order(1 "Large" 2 "Small" 3 "Individual") ring(0) pos(4) col(1))

	drop avg
	gen avg = altprem/altlives
	tw 	line avg year if mkt=="large" || ///
		line avg year if mkt=="small" || ///
		line avg year if mkt=="ind", ///
		ylab(0(2000)8000, format(%12.0fc)) xlab(2011/2024, angle(90)) ///
		ytitle("Average Premiums ($)") xtitle("") ///
		legend(order(1 "Large" 2 "Small" 3 "Individual") ring(0) pos(4) col(1))
restore
*/

preserve
	use ${ddPG}/PG_ahrq_prem.dta, clear
	gen mkt = ""
	qui replace mkt = "small" if group==2
	qui replace mkt = "large" if group==3
	keep if !missing(mkt)
	rename avg_prem prem_ahrq
	keep year prem mkt state
	keep if inrange(year,2011,2024)
	tempfile ahrq
	save `ahrq'
restore
merge 1:1 mkt state year using `ahrq', keep(1 3) nogen



// Examples
foreach s in SC MA MS {
preserve
	loc range "0(2000)8000"
	if "`s'"=="MS" loc range "0(5000)20000"
	gen avg_prem = prem/lives
	gen avg_claim = claims/lives
	gen altavg_prem = altprem/altlives
	gen altavg_claim = altclaim/altlives
	gen avg_premtc = prem_tc/lives_tc
	tw line avg_prem altavg_prem year if state=="`s'"&mkt=="ind", ///
		ylab(`range', format(%10.0fc)) xlab(2011/2024, angle(90)) ///
		legend(order(1 "Original" 2 "Replication") ring(0) pos(4)) ///
		xtitle("") ytitle("Average Premiums") title("`s'", pos(12))
	graph export ${oPG}/errors_`s'.png, width(2000) replace
restore
}

STOP
gcollapse (sum) prem* claims* lives* alt*, by(state year) fast
hashsort state  year

preserve
	gen avg_prem = prem/lives
	gen avg_claim = claims/lives
	qby state : gen ld_prem = avg_prem[_N] - avg_prem[1]
	qby state : gen ld_claim = avg_claim[_N] - avg_claim[1]
	
	gen altavg_prem = altprem/altlives
	gen altavg_claim = altclaim/altlives
	qby state : gen ld_altprem = altavg_prem[_N] - altavg_prem[1]
	qby state : gen ld_altclaim = altavg_claim[_N] - altavg_claim[1]
	
	list year *avg* *lives* if state=="SC", noobs ab(32)
	
	keep state ld_*
	gduplicates drop

	reg ld_prem ld_claim
	
	list if state=="SC"
restore


STOP

// Markups and average premkums/claims (National)
gcollapse (sum) prem* claims* lives* alt*, by(year) fast

gen mkup_og = prem/claims
gen mkup_tc = prem_tc/claims_tc
gen mkup_alt= altprem/altclaims
list year mkup*







exit

STOP
/*
Investigate:
- Large difference
- Big fraction of state
*/


qui gen temp_maxlives = max(lives,altlives)
qui gegen temp_tot = total(lives), by(mkt state year)
gen temp_ms = temp_maxlives/temp_tot

cap drop temp_prob
qui gen temp_prob = diff>0.1 & temp_ms>0.05 & mkt=="ind"
qui replace temp_prob = 0 if missing(altlives) | altlives==0
qui replace temp_prob = 0 if abs((prem/lives) - (altprem/altlives))<100


list if diff>.1 & temp_ms>0.01 & mkt=="small"



STOP
/*
Good place to clean up at the 
(issuer/plan X market) level
*/

foreach v of varlist lives prem claims {
	drop if missing(`v') | `v'<=0
}
qui gen avg_prem = prem/lives



// Test collapse while cleaning
preserve
	gcollapse (sum) prem claims lives alt*, by(mkt state year) fast
	gen avg_prem = prem/lives
	gen avg_claims = claims/lives
	tab state year if avg_prem>10000 
restore

list if state=="VT"&year==2024
binscatter avg_prem year if mkt=="small"&state=="MA" [aw=lives], discrete ylab(0(2000)8000) xlab(2011/2024, angle(90)) xtitle("")

// Red flags: big changes in totals
preserve
	gcollapse (sum) prem claims lives, by(mkt state year) fast
	qbys mkt state year: gen N=_N
	tab N
	
	gegen i = group(mkt state)
	tsset i year
	foreach m in prem claims lives {
		gen dp_`m' = d1.`m'/l1.`m'
	}
	summ dp_*, d
	
	qui replace dp_prem = max(min(dp_prem,1),-1) if !missing(dp_prem)
	gen wgt=round(lives)
	hist dp_prem [fw=wgt], frac xlab(-.5(.1)1)
	
	gen temp_prob = abs(dp_prem)>0.15 if !missing(dp_prem)
	tab mkt temp_prob, row
	gcollapse (max) prob=temp_prob prob_size=dp_prem, by(mkt state) fast
	hashsort mkt state
	list, noobs sepby(mkt)
restore




save ${tPG}/temp_submissions.dta, replace
}


use ${ddPG}/PG_ahrq_prem.dta, clear
gen mkt = ""
qui replace mkt = "small" if group==2
qui replace mkt = "large" if group==3
keep if !missing(mkt)
rename avg_prem prem_ahrq
keep year prem mkt state
keep if inrange(year,2011,2024)
tempfile ahrq
save `ahrq'


use ${tPG}/temp_submissions.dta, clear
gcollapse (sum) prem claims lives, by(mkt state year) fast
gen avg_prem = prem/lives
merge 1:1 mkt state year using `ahrq', keep(1 3) nogen




exit



STOP
// All missing/zero
egen temp_max = rowmax(prem claims lives)
drop if temp_max<=0 | missing(temp_max)
gen avg_prem = prem/lives
gen avg_claims = claims/lives

hashsort year mkt -lives
list year mkt issuer hios prem claims lives if naic_company==15777, noobs sepby(year)



// What do the outliers look like? 
drop if lives<=0
binscatter avg_prem avg_claims year ///
	if mkt=="large" & inrange(avg_prem,0,25000) [aw=lives], discrete ///
	ylab(2000(1000)8500) xlab(2011/2024, angle(90)) legend(off) ///
	xtitle("") ytitle("")

// WHY IS 2011 MISSING NOW		
binscatter avg_prem year ///
	if mkt=="ind" & state=="MA"  & inrange(avg_prem,1,25000)  [aw=lives], discrete ///
	ylab(2000(1000)8500) xlab(2011/2024, angle(90)) legend(off) ///
	xtitle("") ytitle("")
	
	
	
exit	
	
	
	
	

