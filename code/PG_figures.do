/*-----------------------------------------------------------------PG_figures.do

*/


cap mkdir ${oPG}/correction
cap mkdir ${oPG}/correction



//----------------------------------------- Figure 1

/*
	loc m comp
	use ${ddPG}/PG_premseries.dta, clear
	keep if mkt=="`m'" & state=="US"

// Panel A
	keep year *R2 // Using the R2 version
	rename *_R2 *
	keep year avgp avgc mkup
	tw 	line avgp year || ///
		line avgc year, ///
		xtitle("Year") xlab(2011/2024, angle(90)) ///
		ylab(0(2000)8000, format(%12.0fc)) ytitle("Insurance Premiums and Health Spending, $") ///
		legend(off)
	graph export ${oPG}/correction/PG_fig1a.png, width(2000) replace
	graph export ${oPG}/correction/PG_fig1a.eps, replace

// Panel B
	qui gen markup = (mkup - 1)*100
	tw bar markup year, barw(0.9) ///
		xtitle("Year") xlab(2011/2024, angle(90)) ///
		ylab(0(5)25, format(%12.0fc)) ytitle("Insurer Markup, %") ///
		legend(off)
	graph export ${oPG}/correction/PG_fig1b.png, width(2000) replace
	graph export ${oPG}/correction/PG_fig1b.eps, replace
*/

//----------------------------------------- Figure 2



	use ${ddPG}/PG_premseries.dta, clear
	loc m comp
	keep if mkt=="`m'" & state!="US"
	
	keep state year *R2
	rename *_R2 *
	
// Compute long diff and keep 1 obs per state
	qbys state (year): gen dp = avgp[_N] - avgp[1]
	qbys state (year): gen dc = avgc[_N] - avgc[1]
	qbys state (year): keep if _n==_N
	keep state year dp dc

	reg dp dc
	loc r2 = string(e(r2),"%4.3f")
	loc b = _b[dc]
	loc int = _b[_cons]
	loc xmin = 2000
	loc xmax = 6000
	loc ymin = 2000
	loc ymax = 6000
	loc xyrange "2000(1000)6000"
	
	tw scatter dp dc , ///
		|| function y=`int' + `b'*x , range(`xmin' `xmax') ///
		title("R{sup:2} = `r2'", ring(0) pos(3)) ///
		ylab(`xyrange',nogrid format(%12.0fc)) ///
		xlab(`xyrange',nogrid format(%12.0fc)) ///
		`yl' `xl' ///
		xtitle("Mean premium growth, $", size(medlarge)) ///
		ytitle("Mean health spending growth, $", size(medlarge)) ///
		legend(off)
	graph export ${oPG}/correction/PG_fig2.png, width(2000) replace
	graph export ${oPG}/correction/PG_fig2.eps, replace
	
	
//----------------------------------------- Appendix figures
	

exit

	
	
	
	STOP
	
	
	loc xyrange ""
	if "`mkt'"=="ind" 	loc xyrange "-5000(5000)15000"
	if "`mkt'"=="small" loc xyrange "-2000(2000)6000"
	if "`mkt'"=="large" loc xyrange "0(1000)5000"
	if "`mkt'"=="comp" 	loc xyrange "0(1000)6000"
	loc xmin = 0
	loc xmax = 6000
	if "`mkt'"=="small" {
		loc xmin = -2000
		loc xmax = 6000
	}
	if "`mkt'"=="ind" {
		loc xmin = -5000
		loc xmax = 15000
	}
	if "`mkt'"=="large" loc xmax=5000
	
	
	reg dp_`m' dc_`m' 
	loc r2 = string(e(r2),"%4.3f")
	loc b = _b[dc_`m']
	loc int = _b[_cons]
	
	loc xl ""
	loc yl ""
	if inlist("`mkt'","small","ind") {
		loc xl "xline(0, lp(dash) lc(black))"
		loc yl "yline(0, lp(dash) lc(black))"
	}
	
	tw scatter dp_`m' dc_`m' , ///
		|| function y=`int' + `b'*x , range(`xmin' `xmax') ///
		title("R{sup:2} = `r2'", ring(0) pos(3)) ///
		ylab(`xyrange',nogrid format(%12.0fc)) ///
		xlab(`xyrange',nogrid format(%12.0fc)) ///
		`yl' `xl' ///
		xtitle("Change in Average Claims, 2011-2024", size(medlarge)) ///
		ytitle("Change in Average Premiums, 2011-2024", size(medlarge)) ///
		legend(off)
	graph export ${oPG}/rev/F2/PG_F2_`mkt'_`m'.png, width(2000) replace	
	
	
}
}



exit









exit
// BELOW ARE THE VERSIONS ILLUSTRATING THE PROBLEM

/*
-------------------------------------------------
Figure 1
-------------------------------------------------
*/

foreach m in comp large small ind {
use ${ddPG}/PG_premseries.dta, clear
keep if mkt=="`m'" & state=="US"

/* True figure 1
tw 	line avgp_orig year || ///
	line avgc_orig year, ///
	xtitle("") xlab(2011/2024, angle(90)) ///
	ylab(0(2000)8000, format(%12.0fc)) ytitle("$") ///
	legend(order(1 "Average Premiums" 2 "Average Claims") ring(0) pos(4))
*/

// Splitting panel A into two graphs to show the overlap
tw 	line avgp_orig year, col(gs9) || ///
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
graph export ${oPG}/rev/fig1/PG_rev_`m'_F1Aprem.png, width(2000) replace
					
tw 	line avgc_orig year, col(gs9) || ///
	line avgc_M1 year, col("${c1}") || ///
	line avgc_R1 year, col("${c2}") || ///
	line avgc_R2 year, col("${c3}") ///
	xtitle("") xlab(2011/2024, angle(90)) ///
	ylab(0(2000)8000, format(%12.0fc)) ytitle("Average Claims ($)") ///
	legend(order(	1 "Original: Part 3 (raw)" ///
					2 "M1: Part 3 (merged market correction)" ///
					3 "R1: Parts 1&2 (raw)" ///
					4 "R2: Parts 1&2 (outlier corrected using Part 3)") ///
					ring(0) pos(4) col(1))
	// Could also consider 4 graphs over and over
graph export ${oPG}/rev/fig1/PG_rev_`m'_F1Aclaims.png, width(2000) replace


foreach v of varlist mkup* {
	qui replace `v' = (`v' - 1)*100
}
tw 	line mkup_orig year, col(gs9) || ///
	line mkup_M1 year, col("${c1}") || ///
	line mkup_R1 year, col("${c2}") || ///
	line mkup_R2 year, col("${c3}") ///
	xtitle("") xlab(2011/2024, angle(90)) ///
	ylab(0(5)30, format(%12.0fc)) ytitle("Average Claims ($)") ///
	legend(order(	1 "Original: Part 3 (raw)" ///
					2 "M1: Part 3 (merged market correction)" ///
					3 "R1: Parts 1&2 (raw)" ///
					4 "R2: Parts 1&2 (outlier corrected using Part 3)") ///
					ring(0) pos(4) col(1))
graph export ${oPG}/rev/fig1/PG_rev_`m'_F1Bmkup.png, width(2000) replace
}

*/

/*
-------------------------------------------------
Figure 2
-------------------------------------------------
*/

cap mkdir ${oPG}/rev
cap mkdir ${oPG}/rev/F2

foreach mkt in comp ind small large {
foreach m in orig M1 R1 R2 {
use ${ddPG}/PG_premseries.dta, clear

// Compute long diff
qbys state mkt (year): gen dp_`m' = avgp_`m'[_N] - avgp_`m'[1]
qbys state mkt (year): gen dc_`m' = avgc_`m'[_N] - avgc_`m'[1]
// Only need to keep 1 obs
qbys mkt state (year): keep if _n==_N
keep mkt state year dp_* dc_*

*foreach mkt in comp ind small large {
*foreach m in orig M1 R1 R2 {
keep if mkt=="`mkt'"

	
	
	loc xyrange ""
	if "`mkt'"=="ind" 	loc xyrange "-5000(5000)15000"
	if "`mkt'"=="small" loc xyrange "-2000(2000)6000"
	if "`mkt'"=="large" loc xyrange "0(1000)5000"
	if "`mkt'"=="comp" 	loc xyrange "0(1000)6000"
	loc xmin = 0
	loc xmax = 6000
	if "`mkt'"=="small" {
		loc xmin = -2000
		loc xmax = 6000
	}
	if "`mkt'"=="ind" {
		loc xmin = -5000
		loc xmax = 15000
	}
	if "`mkt'"=="large" loc xmax=5000
	
	
	reg dp_`m' dc_`m' 
	loc r2 = string(e(r2),"%4.3f")
	loc b = _b[dc_`m']
	loc int = _b[_cons]
	
	loc xl ""
	loc yl ""
	if inlist("`mkt'","small","ind") {
		loc xl "xline(0, lp(dash) lc(black))"
		loc yl "yline(0, lp(dash) lc(black))"
	}
	
	tw scatter dp_`m' dc_`m' , ///
		|| function y=`int' + `b'*x , range(`xmin' `xmax') ///
		title("R{sup:2} = `r2'", ring(0) pos(3)) ///
		ylab(`xyrange',nogrid format(%12.0fc)) ///
		xlab(`xyrange',nogrid format(%12.0fc)) ///
		`yl' `xl' ///
		xtitle("Change in Average Claims, 2011-2024", size(medlarge)) ///
		ytitle("Change in Average Premiums, 2011-2024", size(medlarge)) ///
		legend(off)
	graph export ${oPG}/rev/F2/PG_F2_`mkt'_`m'.png, width(2000) replace	
	
	
}
}

exit
