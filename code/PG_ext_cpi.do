/*--------------------------------------------------------------- MLR_ext_cpi.do
Import CPI data from FRED

Stuart Craig
20241218
*/

qui do ~/Dropbox/premium_growth/datawork/code/PG_main.do nodata

// Pull in CPI data from FRED database
	cap confirm file ${ddPG}/PG_ext_cpi.dta
	if _rc!=0 {
		freduse CPIAUCSL, clear
		gen year=year(daten)
		gcollapse (mean) cpi=CPI, by(year) fast
		// rebase
		qui summ cpi if year==2011, mean
		qui replace cpi = cpi/r(mean)
		gen ext_date="`c(current_date)'"
		keep if inrange(year,2011,${lyr})
		compress
		save ${ddPG}/PG_ext_cpi.dta, replace
	}

// Quick check to make sure we're up to date	
	use ${ddPG}/PG_ext_cpi.dta, clear
	cap assert year!=${lyr}
	if _rc==0 {
		di "=========================================================="
		di "Problem in CPI data! Most recent year not available"
		di "Please re-build CPI data in PG_ext_cpi.do"
		di "=========================================================="
		STOP
	}

exit
