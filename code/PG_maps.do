/*-------------------------------------------------------------- PG_dfig_maps.do
Mapping premiums and deltas

Stuart Craig
20241218
*/
args gct

loc seg "large"
if "`gct'"=="2" loc seg "small"
if "`gct'"=="3" loc seg "ind"
if "`gct'"=="4" loc seg "comp"


// Setup/directories
	qui do ~/Dropbox/premium_growth/datawork/code/PG_main.do nodata
	
// Maptile settings	
	loc mapopt `"rangecolor(white `"${c2}"')  n(5) shrinkcolorscale(0.95)"'
	loc hexopt "spopt(poly(data(statehex_coords) osize(medthin)))"
	loc realopt "spopt(poly(data(state_coords_clean) osize(medthin)))"
	
// Need this directory to be available to pull the coordinate files
	cd ~/Documents/Stata/ado/personal/maptile_geographies
	
// Storage
	cap mkdir ${oPG}/correction/maps
	
/*	
--------------------------------------------	

Mapping yearly levels

--------------------------------------------
*/



// Levels of markups (just 2024)
	//use ${ddPG}/PG_premseries_state_`seg'.dta, clear
	// loc seg "comp"
	foreach seg in comp large small ind {
		use ${ddPG}/PG_premseries.dta, clear
		keep if mkt=="`seg'" & state!="US"
		keep if year==${lyr}
		
		// Levels
		rename avgp_R2 prem_avg
		maptile prem_avg, geo(statehex) `mapopt' `hexopt'
		graph export ${oPG}/correction/maps/PG_map_stateprem_`seg'`y'_map_hex.png, width(2000) replace
		graph export ${oPG}/correction/maps/PG_map_stateprem_`seg'`y'_map_hex.eps, replace
		
		
		// Markups
		qui gen mrkup = mkup_R2*100 - 100
		maptile mrkup, geo(statehex) `mapopt' `hexopt' legd(1) 
		graph export ${oPG}/correction/maps/PG_map_mrkup_`seg'_${lyr}.png, width(2000) replace
		graph export ${oPG}/correction/maps/PG_map_mrkup_`seg'_${lyr}.eps, replace
		
		// Premium growth (percentage points)
		use ${ddPG}/PG_premseries.dta, clear
		keep if mkt=="`seg'" & state!="US"
		rename avgp_R2 prem_avg
		qbys state (year): gen prem_growth = 100 * (prem_avg[_N]/prem_avg[1] - 1)
		keep state prem_growth
		gduplicates drop
		
		maptile prem_growth, geo(statehex) `mapopt' `hexopt' legd(1) 
		graph export ${oPG}/correction/maps/PG_map_pgpct_`seg'_${lyr}.png, width(2000) replace
		graph export ${oPG}/correction/maps/PG_map_pgpct_`seg'_${lyr}.eps, replace
		
		
	}

	
exit



// "255 208 171"

// colorlist
/*
white 
244 209 182
238 186 146
227 140 74
217 95 2
*/	
