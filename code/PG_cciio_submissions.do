/*------------------------------------------------------ PG_cciio_submissions.do
Ingest/prepare the raw CCIIO reporting data
- Raw public use data files can be obtained directly from 
	https://www.cms.gov/marketplace/resources/data/medical-loss-ratio-data-systems-resources

Stuart Craig
20261127
*/

//qui do ~/Dropbox/_data/cciio/code/MLR_main.do nodata
qui do ~/Dropbox/prem_cost_growth/code/PG_main.do nodata


// Stick anything here for break the confirm file statements
loc rebuild ""
// Most recent year
loc lyr ${lyr}


/*
--------------------------------------------

Lookup programs (see usage below)
- Do not need these unless diagnosing 
	data errors

--------------------------------------------
*/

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
	
// Other views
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
*/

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
	

// Diagnosing data errors
{
/*
hashsort mr_sub row_select
plu 4742 MA "row_select part"

foreach t in small ind large {
	qui gen `t'_prem 	= `t'_yearly if strpos(row,"TOTAL_DIRECT_PREMIUM_EARNED")>0
	qui gen `t'_claims	= `t'_yearly if strpos(row,"TOTAL_INCURRED_CLAIMS_PT1")>0
	qui gen `t'_lives	= `t'_yearly if row=="NUMBER_OF_LIFE_YEARS"
}
plu 4742 MA "row_select ind_claims"

// Outlier issue in MS (as it appears in the data)
plu 1295 MS

hashsort mr_sub part row_select
plu_lags 4742 MA
*/
}

// Selecting Part 3 measures
foreach t in small ind large {
	qui gen `t'_prem_p3 	= `t'_cy if strpos(row,"PREMIUM_EARNED_INCLUDING_FSHRP")>0
	qui gen `t'_claims_p3	= `t'_cy if strpos(row,"ADJ_INCURRED_CLAIMS_RESTATED")>0
	qui gen `t'_lives_p3	= `t'_cy if row=="LIFE_YEARS_TO_DETERMINE_CRED"
	*qui gen `t'_lives_split = `t'_yearly if row=="NUMBER_OF_LIFE_YEARS"
}

// Selecting Parts 1 & 2 measures
foreach t in small ind large {
	qui gen `t'_prem_p12   = `t'_yearly if strpos(row,"TOTAL_DIRECT_PREMIUM_EARNED")>0
	qui gen `t'_claims_p12 = `t'_yearly if strpos(row,"TOTAL_INCURRED_CLAIMS")>0 ///
											| strpos(row,"TOTAL_ADJ_INCURRED_CLAIMS")>0 /// 2011 has different row names
											| strpos(row,"TOTAL_ADJ_INCURRED_CLAIMS_YR")>0
	qui gen `t'_lives_p12  = `t'_yearly if strpos(row,"NUMBER_OF_LIFE_YEARS")>0
}

/*
------------------------------------------------------------------
Here is a good place to update lagged reporting (if desired)
------------------------------------------------------------------
*/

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




