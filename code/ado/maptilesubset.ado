/*
Creating map
*/

* cd C:\ado\personal\maptile_geographies
*qui do ~/Dropbox/employersearch/statacode/ES_main.do nodata
qui do ~/Dropbox/premium_growth/datawork/statacode/PG_main.do nodata
/*
Requirements
gtools
tmpdir
*/

/*
syntax varname(numeric) [if] [in], GEOgraphy(string) [ twopt(string asis) ///
                Nquantiles(integer 6) CUTPoints(varname numeric) CUTValues(numlist ascending) ///
                FColor(string asis) RANGEColor(string asis) REVcolor PROPcolor SHRINK Colorscale(real 1) NDFcolor(string) ///
                LEGDecimals(string) LEGFormat(string) ///
                SAVEgraph(string) replace RESolution(real 1) ///
                mapif(string) spopt(string asis) geofolder(string) hasdatabase ///
*/

	use ${tES}/temp_analysisready_MA.dta, clear
	keep if status>0
	* keep if year==2018
	keep if inrange(year,2011,2018)
	qui replace year = 2018
	qui gen zip3 = real(substr(emp_zip,1,3))
	keep if inrange(zip3,10,27)
	
	gcollapse (sum) N=N_avg, by(j year zip) fast
	qui gegen tot = total(N), by(year zip)
	gen share = N/tot
	qui gen sqsh = share^2
	gcollapse (sum) hhi=sqsh, by(zip) fast
	loc varname hhi
	
loc geography "zip3"

if "`geofolder'"=="" loc geolist_dir "`c(sysdir_personal)'/maptile_geographies"

// Build the coordinate/database files for the subset of geographies that matter		
marksample touse
preserve
	keep if `touse'==1
	keep `geography'
	gduplicates drop
	tempfile geolist
	save `geolist'

	use `geolist_dir'/`geography'_coords.dta, clear
	gen s = _n
	tempfile coords
	save `coords'

	use `geolist_dir'/`geography'_database.dta, clear
	*keep if inrange(zip3,10,27)
	merge m:1 `geography' using `geolist', keep(3) nogen
	sort id
	qui gen subset_temp_merge = `geography' // make this geography agnostic
	save `geolist_dir'/subset_temp_database.dta, replace

	qui gen _ID = id
	merge 1:m _ID using `coords', keep(3) nogen
	keep _ID _X _Y s
	sort _ID s
	drop s
	save `geolist_dir'/subset_temp_coords.dta, replace
restore

preserve
	keep if `touse'==1
	loc nl ""
	foreach opt in twopt nquantiles cutpoints cutvalues fcolor ///
		rangecolor revcolor colorscale ndfcolor ///
		legdecimals legformat savegraph resolution mapif spopt {

		if "``opt''"!="" loc nl "`nl' `opt'(``opt'')"
	}
	gen subset_temp_merge = `geography'
	keep subset_temp_merge `varname'
	di "maptile `varname', geography(subset_temp) `nl' `shrink' `revcolor' `propcolor' `replace'"
	maptile `varname', geography(subset_temp) `nl' `shrink' `revcolor' ///
		`propcolor' `replace' hasdatabase 
		/* twopt(legend(ring(1) pos(9) col(1))) */
restore


