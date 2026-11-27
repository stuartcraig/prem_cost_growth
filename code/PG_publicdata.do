/*--------------------------------------------------------------PG_publicdata.do	
Exporting a public-facing data series. 

"Full" version contains the raw and process measures of premiums and claims
"Clean" version contains only the final adjusted series as described in 
	Supplement 2. 

Stuart V Craig
20261127
*/

	qui do ~/Dropbox/prem_cost_growth/code/PG_main.do nodata

	use ${ddPG}/PG_premseries.dta, clear
	gisid state mkt year
	
	// Renaming for readability
	rename *_orig *_part3_raw
	rename *_R1   *_parts12_raw
	rename *_M1	  *_part3_mmfix
	rename *_R2	  *_clean
	
	// Drop the totals
	drop prem_* claims_* lives_* 
	
	foreach ver in part3_raw parts12_raw part3_mmfix clean {
	foreach m in avgc avgp mkup {
		loc labt ""
		if "`m'"=="avgc" loc labt "Average Health Spending"
		if "`m'"=="avgp" loc labt "Average Premiums"
		if "`m'"=="mkup" loc labt "Markup"
		
		if "`ver'"=="part3_raw" 	loc labt "`labt' (Part 3, Raw)"
		if "`ver'"=="parts12_raw" 	loc labt "`labt' (Parts 1 & 2, Raw)"
		if "`ver'"=="part3_mmfix" 	loc labt "`labt' (Part 3, Merged-Market Fix)"
		if "`ver'"=="clean" 		loc labt "`labt' (Final Adjusted Series)"
		label var `m'_`ver' "`labt'"
	}	
	}
	
	save ${rootdir}/PG_publicdata_full.dta, replace
	outsheet using ${rootdir}/PG_publicdata_full.csv, comma replace
	drop *part*
	save ${rootdir}/PG_publicdata_clean.dta, replace
	outsheet using ${rootdir}/PG_publicdata_clean.csv, comma replace	
	
exit
