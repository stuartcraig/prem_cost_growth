/*------------------------------------------------------------------- PG_main.do
Main control file for premium growth work. 

Start: 	20241218
Latest:	20261127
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
	set scheme RR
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
	do ${scPG}/PG_ext_cpi.do

// Read in the CCIIO data (multiple forms)
	do ${scPG}/PG_cciio_submissions.do
	
// Construct the premium series
	do ${scPG}/PG_premseries.do
	
	
/*
------------------------------------------------

Analysis for Cooper and Craig (2026)

------------------------------------------------
*/	

// Main figures
	do ${scPG}/PG_figures.do
	
// Maps	
	do ${scPG}/PG_maps.do
	
// Key stats for the manuscript	
	do ${scPG}/PG_stats.do

// Supplement 2: show examples of data errors and fixes
	
/*
------------------------------------------------

Export user-friendly copies of the premiums
and cost series

------------------------------------------------
*/	

	do ${scPG}/PG_publicdata.do

exit
