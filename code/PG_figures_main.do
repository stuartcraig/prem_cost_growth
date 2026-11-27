/*-----------------------------------------------------------------PG_figures.do

*/


cap mkdir ${oPG}/correction
cap mkdir ${oPG}/correction



//----------------------------------------- Figure 1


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
	keep year avgp avgc markup
	export excel using ${oPG}/correction/PG_fig1.xlsx, first(var) replace


*/

//----------------------------------------- Figure 2



	use ${ddPG}/PG_premseries.dta, clear
	loc m comp
	keep if mkt=="`m'" & state!="US" //  be careful to drop national avg
	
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
	export excel ${oPG}/correction/PG_fig2.xlsx, first(var) replace
	

	
// Appendix decomp
foreach m in ind large small ind {
	use ${ddPG}/PG_premseries.dta, clear
	keep if mkt=="`m'" & state!="US" //  be careful to drop national avg
	keep state year *R2
	rename *_R2 *
	
// Compute long diff and keep 1 obs per state
	qbys state (year): gen dp = avgp[_N] - avgp[1]
	qbys state (year): gen dc = avgc[_N] - avgc[1]
	qbys state (year): keep if _n==_N
	keep state year dp dc

	reg dp dc
	loc r2 = string(e(r2),"%3.2f")
	loc b = _b[dc]
	loc int = _b[_cons]
	loc xmin = 0
	loc xmax = 6000
	loc ymin = 0
	loc ymax = 6000
	loc xyrange "0(1000)6000"
	
	if "`m'"=="ind" {
		loc xmax=9000
		loc ymax=9000
		loc xyrange "0(2000)9000"
	}
	
	tw scatter dp dc , ///
		|| function y=`int' + `b'*x , range(`xmin' `xmax') ///
		title("R{sup:2} = `r2'", ring(0) pos(3)) ///
		ylab(`xyrange',nogrid format(%12.0fc)) ///
		xlab(`xyrange',nogrid format(%12.0fc)) ///
		`yl' `xl' ///
		xtitle("Mean premium growth, $", size(medlarge)) ///
		ytitle("Mean health spending growth, $", size(medlarge)) ///
		legend(off)
	graph export ${oPG}/correction/PG_decomp_`m'.png, width(2000) replace
	
}	
	

exit





