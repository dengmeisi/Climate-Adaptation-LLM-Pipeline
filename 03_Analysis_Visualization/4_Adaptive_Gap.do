* 控制路径
cd "E:\Lemon\Documents\A 气候风险暴露-公司适应性行为_数据实证\stata处理的变量\正式stata\Legion"
* 导入合并后的数据
use Data.dta, clear

* ———————————————————————————————————合并——————————————————————————————————— *
merge m:1 stkcd year using "02 公司静态数据.dta"
drop if _merge==2
drop _merge

rename id stkcd

tostring Stkcd, replace format(%06.0f)
merge m:1 stkcd using "31基准期Share固定资产比率.dta"
drop if _merge==2
rename _merge merge31

merge 1:1 stkcd year using "32Final_Climate_Capital_Panel.dta"
merge 1:1 stkcd year using "05 应付债券.dta"
merge 1:1 stkcd year using "27上市公司债券.dta"
drop if _merge==2
rename _merge merge32

local investment_vars n_mitigation n_adaptation i_input_mit i_input_adp i_asset_mit i_asset_adp interest_cap_adp expense_fail_mit

foreach var of local investment_vars {
    * 逻辑：如果主表有，辅表没匹配上，说明该值为0
    replace `var' = 0 if merge32 == 1
}

merge 1:1 stkcd year using "03 绿色债券.dta"
drop if _merge==2
replace i_fin_scale = 0 if _merge == 1
replace n_bond = 0 if _merge == 1

merge m:1 province industry year using 06年省行政策强度.dta
gen match_06 = _merge
drop _merge

merge m:1 province year using 07地区碳强度.dta
gen match_07 = _merge
drop _merge

merge m:1 province year using 11极端天气.dta
gen match_11 = _merge
drop _merge

merge 1:1 stkcd year using "03 绿色债券.dta"
drop if _merge==2

* ——————————————————————————————————数据预处理———————————————————————————————————— *
drop merge*
* 1. 处理行业 (Industry)
* 将文本变量转换为数值变量 ind_id，并保留文字标签
encode industry, generate(ind_id)

* 2. 处理省份 (Province)
* 将文本变量转换为数值变量 prov_id
encode province, generate(prov_id)

* 3. 处理证券代码 (Stkcd)
* 如果 stkcd 还是字符串 "000001"，xtset 可能会报错
* 建议生成一个数值型 id 用于面板设定
destring stkcd, generate(id) force
xtset id year


gen ln_I_Fin_Scale = ln(i_fin_scale + 1)
label var ln_I_Fin_Scale "Ln(Green Bond Issuance Amount)"



* 3. (可选) 重算绿债渗透率
* 如果你之前跑过 Bond_Share
* 确保 BondPay (应付债券) 的单位也是 "元"！
* replace BondPay = BondPay * 100000000 // 如果财报单位是亿的话
capture drop Green_Bond_Penetration
gen Green_Bond_Penetration = i_fin_scale / BondPay
replace Green_Bond_Penetration = 0 if missing(Green_Bond_Penetration)

* 融资规模
replace i_fin_scale = i_fin_scale * 100000000
gen ln_I_Fin_Scale = ln(i_fin_scale + 1)
* 投资投入
replace i_fin_scale = i_input_mit * 100000000
replace i_fin_scale = i_input_adp * 100000000
gen ln_I_Input_Mit = ln(i_input_mit + 1)
gen ln_I_Input_Adp = ln(i_input_adp + 1)
* 资产形成
replace i_fin_scale = i_input_mit * 100000000
replace i_fin_scale = i_input_adp * 100000000
gen ln_I_Asset_Mit = ln(i_asset_mit + 1)
gen ln_I_Asset_Adp = ln(i_asset_adp + 1)

replace interest_cap_adp  = interest_cap_adp * 100000000
replace expense_fail_mit = expense_fail_mit * 100000000


* 定义连续变量列表 (排除 size, soe, esg_pub 等分类变量)
local continuous_vars roe earnqual cashoperidx lev cashratio ato ///
                      netprofit_gro z_score ///
                      rate_conv_mit rate_conv_adp ///
                      top5_cust top5_supp top1_soe_hold Wind_ESG size

* 仅对连续变量进行 1% 缩尾
winsor2 `continuous_vars', cut(1 99) replace

* 仅对新生成的涉及 i_fin_scale 的变量做缩尾
winsor2 Gap_Fin Green_Bond_Penetration, cut(1 99) replace

local vars_to_winsor ///
    roe earnqual cashoperidx lev cashratio ato netprofit_gro z_score /// 财务指标
    top5_cust top5_supp top1_soe_hold /// 治理指标
    i_input_mit i_input_adp i_asset_mit i_asset_adp /// 投资金额 (Level)
    interest_cap_adp expense_fail_mit /// 机制金额
    duration_mit duration_adp /// 期限
    rate_conv_mit rate_conv_adp /// 比率
    cost_bond maturity_bond i_fin_scale /// 融资指标
    Wind_ESG E_score S_score G_score // ESG分数

* 执行缩尾 (直接替换原变量，replace)
winsor2 `vars_to_winsor', cut(1 99) replace

foreach v of varlist i_input_mit i_input_adp i_asset_mit i_asset_adp interest_cap_adp expense_fail_mit {
    replace `v' = `v' * 100
}

* ———————————————————————————————————构造衍生变量———————————————————————————————————————————*
* ==============================================================================
* Step 3: 构造核心衍生变量
* ==============================================================================

* 1. 资金漂绿缺口 (Financial Greenwashing Gap)
* 逻辑：融资规模(Log) - 实际投入规模(Log)
* 注意：先加1避免log(0)，且需确保单位量级一致(假设都是元或万元)
gen Gap_Fin = ln(i_fin_scale + 1) - ln(i_input_mit + i_input_adp + 1)
label var Gap_Fin "Financial Greenwashing Gap"

* 2. 期限错配 (Maturity Mismatch)
* 逻辑：债券期限 - 项目久期 (短债长用 < 0)
* 仅在两者都有值时计算
gen Mismatch_Adp = maturity_bond - duration_adp
gen Mismatch_Mit = maturity_bond - duration_mit
label var Mismatch_Adp "Maturity Mismatch (Adaptation)"
label var Mismatch_Mit "Maturity Mismatch (Mitigation)"

* 3. 未来一期绩效 (用于后果分析)
* 生成 F.roe (下一年ROE) 和 F.z_score (下一年风险)
xtset id year
gen F_roe = F.roe
gen F_z_score = F.z_score
label var F_roe "Future ROE (t+1)"
label var F_z_score "Future Z-score (t+1)"

* ==============================================================================
* Step 2: 构造Bartik IV 
* ==============================================================================
* 构造 Bartik IV (Shift-Share IV)
* 公式：Bartik_IV = Share(基准期) × Shock(当期)
* 1. 构造物理风险 Bartik IV (Bartik_Phy)
* 逻辑：企业基期的固定资产依赖度越高，面临当期地区物理风险（如高温/洪涝）的暴露就越大。
* 假设 Share 使用 share_fixedassetratio (固定资产占比)，Shock 使用 PhyRisk
gen Bartik_Phy = share_fixedassetratio * PhyRisk
label var Bartik_Phy "Bartik IV: Physical Risk Exposure"

* 2. 构造转型风险 Bartik IV (Bartik_Trans)
* 逻辑：企业基期的资产越重（或碳强度越高），面临当期行业/地区政策收紧的冲击就越大。
* 方案 A：使用政策强度 (Policy_Int) 作为 Shock
gen Bartik_Trans_Policy = share_fixedassetratio * Policy_Int
label var Bartik_Trans_Policy "Bartik IV: Transition Risk (Policy)"

* 方案 B：使用碳强度 (co2_intensity) 作为 Shock (如果它是随时间变化的行业/地区指标)
gen Bartik_Trans_CO2 = share_fixedassetratio * co2_intensity
label var Bartik_Trans_CO2 "Bartik IV: Transition Risk (CO2 Intensity)"

* 3. (可选) 标准化处理
* 为了方便回归系数的解释（例如：X变动一个标准差，Y变动多少），建议对生成的 IV 进行标准化。
foreach var of varlist Bartik_Phy Bartik_Trans_Policy Bartik_Trans_CO2 {
    egen z_`var' = std(`var')
    label var z_`var' "Standardized `var'"
}

* 4. 检查生成情况
sum z_Bartik_Phy z_Bartik_Trans_Policy z_Bartik_Trans_CO2
**正确解释（标准化后）：**
"物理风险暴露每增加 **1 个标准差**，企业的适应性项目数量显著增加 **0.15 个**。这表明物理风险对企业微观行为具有显著的经济影响。"


* ==============================================================================
* Step 1: 定义全局宏 (Global Macros)
* ==============================================================================

* A. 核心解释变量 (Bartik IVs - 已标准化)
* 物理风险 (用于适应型回归)
global IV_Phy "z_Bartik_Phy" 
* 转型风险 (用于减缓型回归 - 政策渠道)
global IV_Trans "z_Bartik_Trans_Policy" 

* B. 控制变量 (Controls)
* 包含：规模(Size), 杠杆(lev), 盈利(roe), 现金流(cashoperidx), 上市年限(age)
* 治理：国企(i.soe), ESG披露(i.esg_pub), 独董/大股东(top1_soe_hold - 假设代表治理)
* 注意：Size 已经是 ln(total_assets)，直接放入
global controls "size roe cashoperidx lev cashratio ato netprofit_gro z_score top5_cust top5_supp top1_soe_hold Wind_ESG"

* C. 零膨胀模型门槛变量 (Inflate Vars)
* 放入资质/身份类变量
global inf_controls "i.soe i.srdi i.hightech i.esg_pub"
   
* D. 固定效应与聚类 (Fixed Effects & Cluster)
* 物理风险是省级冲击，建议聚类到省份 (prov_id)
global fe "i.year i.ind_id i.prov_id"
global cluster_se "vce(cluster prov_id)"

* ==========================================================
* 数据清洗与量纲调整 (针对 i_input_adp 和 i_input_mit)
* ==========================================================

* Step 1: 清洗"微尘数据" (Noise Filtering)
* 逻辑：将投入金额小于 1 万元 (0.01 百万) 的样本视为 0。
* 30块钱的投入对上市公司毫无意义，大概率是噪音。
replace i_input_adp = 0 if i_input_adp < 10000
replace i_input_mit = 0 if i_input_mit < 10000

* Step 2: 激进放大单位 (Rescaling)
* 逻辑：把单位从"百万元"转为"元" (乘以 1,000,000)
* 这样 0.01 百万就会变成 10,000，变成一个正常的整数，PPML 就不会报错了。
replace i_input_adp = i_input_adp * 1000000
replace i_input_mit = i_input_mit * 1000000

* Step 3: 重新检查
sum i_input_adp if i_input_adp > 0, detail
* 现在的最小值应该是 10000 (1万元)，不再是 0.00003 了。

* ==========================================================
* Step 4: 重跑 PPML 回归
* ==========================================================
ppmlhdfe i_input_adp $IV_Phy $controls, absorb(stkcd year) vce(cluster prov_id)

* ———————————————————————————————————主回归————————————————————————————————————— *
* 共线性检查
quietly reg n_mitigation z_Bartik_Trans_Policy $controls i.year i.ind_id i.prov_id
vif

* //Table 1: 描述性统计//
eststo clear
estpost summarize Y X_Total $controls $inf_controls

esttab using "Table1_描述性统计.rtf", replace ///
    cells("count mean sd min max") ///
    noobs compress title("表1：主要变量描述性统计")
	
* ————————————————Table 2: 非对称响应 (Baseline: Quantity)逻辑——————————————— *

* //Table 2: 非对称响应 (Baseline: Quantity)逻辑： 减缓项目（$N_{Mit}$）显著增加，适应项目（$N_{Adp}$）不显著。//

* =======================================================
* 方案 A: 使用 ZINB 处理投资数目
* =======================================================
eststo clear

* Column 1: 减缓项目计数 (ZINB) -> 预期: Bartik_Trans (+)
eststo m1: zinb n_mitigation $IV_Trans $controls $fe, ///
    inflate($IV_Trans $inf_controls $fe) $cluster_se  iterate(30) 

* Column 2: 适应项目计数 (ZINB) -> 预期: Bartik_Phy (不显著)
eststo m2: zinb n_adaptation $IV_Phy $controls $fe, ///
    inflate($IV_Phy $inf_controls $fe) $cluster_se  iterate(30) 

* 输出表格
esttab m1 m2 using "12.4 Table2_ZINB_Robustness.rtf", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    mtitles("Mitigation(Count)" "Adaptation(Count)") ///
    title("Table 2: Asymmetric Responses (Quantity)") ///
    indicate("Year FE" = *.year "Ind FE" = *.ind_id "Prov FE" = *.prov_id)

	 iterate(30) 
eststo clear
* 1. 减缓 vs 转型
zinb n_mitigation $IV_Trans $controls $fe, ///
    inflate($IV_Trans $inf_controls i.year) $cluster_se difficult
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"   // 修正：这里是行业FE
estadd local Prov_FE "Yes"  // 修正：这里是省份FE
estadd local Firm_FE "No"   // 修正：NB没法加Firm FE
eststo m1

* 2. 适应 vs 物理
zinb n_adaptation $IV_Phy $controls $fe, ///
    inflate($IV_Phy $inf_controls i.year) $cluster_se difficult
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"
estadd local Prov_FE "Yes"
estadd local Firm_FE "No"
eststo m2

* 3. 交叉检验 1
zinb n_mitigation $IV_Phy $controls $fe, ///
    inflate($IV_Phy $inf_controls i.year) $cluster_se difficult
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"
estadd local Prov_FE "Yes"
estadd local Firm_FE "No"
eststo m3

* 4. 交叉检验 2
zinb n_adaptation $IV_Trans $controls $fe, ///
    inflate($IV_Trans $inf_controls i.year) $cluster_se difficult
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"
estadd local Prov_FE "Yes"
estadd local Firm_FE "No"
eststo m4
* ==========================================================
* 导出表格 (使用 drop 隐藏固定效应系数)
* ==========================================================
esttab m1 m2 m3 m4 using "12.4 Table2_ZINB_Robustness.rtf", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    compress nogap ///
    /// [修改点1] 隐藏所有虚拟变量和常数项
    drop(*.year *.ind_id *.prov_id _cons) ///
    ///
    title("Table: Robustness Check using ZINB") ///
    mtitles("Mitigation" "Adaptation" "Mitigation" "Adaptation") ///
    /// [修改点2] 正确显示控制了哪些效应
    scalars("Year_FE Year FE" "Ind_FE Ind FE" "Prov_FE Prov FE" "Firm_FE Firm FE" "N Observations" "ll Log Likelihood") ///
    addnotes("Note: NB models control for Year, Industry, and Province Fixed Effects." "Standard errors clustered at the province level.")
* =======================================================
* 方案 B: 使用 PPML 处理投资数目 //最纯净
* =======================================================
* 01 高维固定效应泊松回归 (PPML)
* 安装命令 (如果没装)
ssc install ppmlhdfe
ssc install ftools

* 模型 1: 减缓 vs 转型 (预期显著)
ppmlhdfe n_mitigation $IV_Trans $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m1

* 模型 2: 适应 vs 物理 (预期不显著/弱)
ppmlhdfe n_adaptation $IV_Phy $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m2

* 模型 3: 交叉检验 (减缓 vs 物理)
ppmlhdfe n_mitigation $IV_Phy $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m3

* 模型 4: 交叉检验 (适应 vs 转型)
ppmlhdfe n_adaptation $IV_Trans $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m4

esttab m1 m2 m3 m4 using "Table_PPML_Robustness.rtf", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    compress nogap ///
    /// 1. 标题与列名
    title("Table: The Impact of Climate Risks on Corporate Investment (PPML)") ///
    mtitles("Mitigation" "Adaptation" "Mitigation" "Adaptation") ///
    ///
    /// 2. 仅保留核心解释变量 (让表格更聚焦) keep(z_Bartik_Trans_Policy z_Bartik_Phy) ///
    ///
    /// 3. 统计量与固定效应 (核心修改)
    scalars("Firm_FE Firm FE" "Year_FE Year FE" "N Observations" "ll Log Likelihood") ///
    ///
    /// 4. 底部注释
    addnotes("Notes: The dependent variables are project counts." "All models use PPMLHDFE with Firm and Year fixed effects." "Standard errors clustered at the province level.")
	
	
* =======================================================
* 方案 C: 使用 NB处理投资数目 
* =======================================================	
* 02 负二项回归
eststo clear
* 1. 减缓 vs 转型
nbreg n_mitigation $IV_Trans $controls i.year i.ind_id i.prov_id, vce(cluster prov_id)
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"   // 修正：这里是行业FE
estadd local Prov_FE "Yes"  // 修正：这里是省份FE
estadd local Firm_FE "No"   // 修正：NB没法加Firm FE
eststo m1

* 2. 适应 vs 物理
nbreg n_adaptation $IV_Phy $controls i.year i.ind_id i.prov_id, vce(cluster prov_id)
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"
estadd local Prov_FE "Yes"
estadd local Firm_FE "No"
eststo m2

* 3. 交叉检验 1
nbreg n_mitigation $IV_Phy $controls i.year i.ind_id i.prov_id, vce(cluster prov_id)
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"
estadd local Prov_FE "Yes"
estadd local Firm_FE "No"
eststo m3

* 4. 交叉检验 2
nbreg n_adaptation $IV_Trans $controls i.year i.ind_id i.prov_id, vce(cluster prov_id)
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"
estadd local Prov_FE "Yes"
estadd local Firm_FE "No"
eststo m4
* ==========================================================
* 导出表格 (使用 drop 隐藏固定效应系数)
* ==========================================================
esttab m1 m2 m3 m4 using "Table_NB_Robustness.rtf", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    compress nogap ///
    /// [修改点1] 隐藏所有虚拟变量和常数项
    drop(*.year *.ind_id *.prov_id _cons) ///
    ///
    title("Table: Robustness Check using Negative Binomial Regression") ///
    mtitles("Mitigation" "Adaptation" "Mitigation" "Adaptation") ///
    /// [修改点2] 正确显示控制了哪些效应
    scalars("Year_FE Year FE" "Ind_FE Ind FE" "Prov_FE Prov FE" "Firm_FE Firm FE" "N Observations" "ll Log Likelihood") ///
    addnotes("Note: NB models control for Year, Industry, and Province Fixed Effects." "Standard errors clustered at the province level.")
	
* ————————————————Table 3: 投资强度与规模 (Intensity & Scale)逻辑——————————————— *
* 融资规模
gen ln_I_Fin_Scale = ln(i_fin_scale + 1)
* 投资投入
gen ln_I_Input_Mit = ln(i_input_mit + 1)
gen ln_I_Input_Adp = ln(i_input_adp + 1)
* 资产形成
gen ln_I_Asset_Mit = ln(i_asset_mit + 1)
gen ln_I_Asset_Adp = ln(i_asset_adp + 1)

* =======================================================
* 方案 A: 使用 TOBIT 处理投资金额 (推荐) //都显著，不纯净
* 不能够控制 Firm FE，解决内生性
* =======================================================
* //Table 3: 投资强度与规模 (Intensity & Scale)逻辑： Investment Scale (Tobit with Cross-Validation)
验证真金白银的投入（$I_{Input}$）也存在缺口。使用 Tobit 模型处理大量 0 值。//
eststo clear

* 1. 减缓投入 (主回归)
* 预期：显著为正，系数大 (2.019)
tobit ln_I_Input_Mit $IV_Trans $controls i.year i.ind_id i.prov_id, ///
    ll(0) vce(cluster prov_id)
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"
estadd local Prov_FE "Yes"
estadd local Firm_FE "No" // 诚实报告
eststo m1

* 2. 适应投入 (主回归)
* 预期：显著为正，但系数小 (0.193)
tobit ln_I_Input_Adp $IV_Phy $controls i.year i.ind_id i.prov_id, ///
    ll(0) vce(cluster prov_id)
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"
estadd local Prov_FE "Yes"
estadd local Firm_FE "No"
eststo m2

* 3. 交叉验证 (减缓 vs 物理风险)
* 预期：不显著 (证明物理风险不会逼着企业去投减缓)
tobit ln_I_Input_Mit $IV_Phy $controls i.year i.ind_id i.prov_id, ///
    ll(0) vce(cluster prov_id)
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"
estadd local Prov_FE "Yes"
estadd local Firm_FE "No"
eststo m3

* 4. 交叉验证 (适应 vs 转型风险)
* 预期：不显著 (证明政策压力不会逼着企业去修防洪墙)
tobit ln_I_Input_Adp $IV_Trans $controls i.year i.ind_id i.prov_id, ///
    ll(0) vce(cluster prov_id)
estadd local Year_FE "Yes"
estadd local Ind_FE "Yes"
estadd local Prov_FE "Yes"
estadd local Firm_FE "No"
eststo m4

* =======================================================
* 导出表格
* =======================================================
esttab m1 m2 m3 m4 using "12.5 Table3_Intensity_Scale_TOBIT_LN.rtf", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    compress nogap ///
    drop(*.year *.ind_id *.prov_id _cons) ///
    title("Table 3: Investment Scale and Intensity (Tobit Model)") ///
    mtitles("Mitigation" "Adaptation" "Placebo(Mit)" "Placebo(Adp)") ///
    scalars("Year_FE Year FE" "Ind_FE Ind FE" "Prov_FE Prov FE" "Firm_FE Firm FE" "N Observations" "N_unc Non-zero Obs" "pr2 Pseudo R-sq") ///
    addnotes("Notes: The dependent variables are investment amounts. Models use Tobit regression left-censored at zero.")

* =======================================================
* 方案 B: 使用 PPML 处理投资金额 (推荐) //作为OLS的稳健性检验
* 能够控制 Firm FE，解决内生性
* =======================================================

*//PPML TABLE3
eststo clear
* 1. 减缓投入 (主回归)
* 预期：显著 (+)
ppmlhdfe ln_I_Input_Mit $IV_Trans $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m1

* 2. 适应投入 (主回归)
* 预期：不显著 (缺口) 或 弱显著
ppmlhdfe ln_I_Input_Adp $IV_Phy $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m2

* 3. 交叉验证 (安慰剂检验 - 关键！)
* 预期：不显著 (如果加了Firm FE后变为不显著，说明之前的显著就是因为没控FE)
ppmlhdfe ln_I_Input_Mit $IV_Phy $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m3

* 4. 交叉验证 (安慰剂检验)
ppmlhdfe ln_I_Input_Adp $IV_Trans $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m4

* 导出表格
esttab m1 m2 m3 m4 using "12.5 Table3_Intensity_Scale_PPML_LN.rtf", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    compress nogap ///
    title("Table 3: Investment Intensity (PPML with Firm FE)") ///
    mtitles("Mitigation" "Adaptation" "Placebo(Mit)" "Placebo(Adp)") ///
    scalars("Firm_FE Firm FE" "Year_FE Year FE" "N Observations" "ll Log Likelihood") ///
    addnotes("Notes: The dependent variables are investment amounts. Models use PPML estimators with Firm Fixed Effects.")



* =======================================================
* 方案 C: OLS 固定效应模型 (针对对数金额)  //在论文中展示这个
* 这是 Table 3 最标准的处理方式之一
* =======================================================
eststo clear
* 1. 减缓投入 (Mitigation)
* 预期：显著为正 (+) (复现 Result 02 的显著性)
reghdfe ln_I_Input_Mit $IV_Trans $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m1

* 2. 适应投入 (Adaptation)
* 预期：不显著 (ns) (复现 Result 02 的不显著)
reghdfe ln_I_Input_Adp $IV_Phy $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m2

* 3. 交叉验证 (安慰剂检验)
* 预期：不显著
reghdfe ln_I_Input_Mit $IV_Phy $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m3

reghdfe ln_I_Input_Adp $IV_Trans $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo m4

* 导出表格
esttab m1 m2 m3 m4 using "12.5 Table3_Intensity_Scale_OLS_LN.rtf", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    compress nogap ///
    title("Table 3: Investment Scale (OLS with Firm FE)") ///
    mtitles("Mitigation" "Adaptation" "Placebo(Mit)" "Placebo(Adp)") ///
    scalars("Firm_FE Firm FE" "Year_FE Year FE" "N Observations") ///
    addnotes("Notes: The dependent variables are ln(Investment + 1).")

* ========================================================
* 附录/前导回归：融资端响应 (Financing Response)
* ========================================================
* 单位是亿元也没关系，直接取对数
* 加一个小数值防止 log(0)
gen ln_i_fin_scale = ln(i_fin_scale + 0.01) 
label var ln_i_fin_scale "Ln(Green Bond Issuance Amount)"

ssc install ftools, replace
ssc install reghdfe, replace

eststo clear
* 模型 1: 融资规模 (OLS with Firm FE)
* 预期：Bartik 显著为正 (+) -> 证明"圈钱效应"
xtset id year
* 注意：xtreg 自动吸收 stkcd，你需要把 i.year 显式地写在回归里
xtreg ln_i_fin_scale Bartik_Trans_Policy $controls i.year, fe vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo f1

* 模型 2: 发行数量 (PPML 或 OLS)
* 如果 N_Bond 是计数变量，PPML 是最好的
ppmlhdfe n_bond $IV_Phy $controls, absorb(stkcd year) vce(cluster prov_id)
estadd local Firm_FE "Yes"
estadd local Year_FE "Yes"
eststo f2

* 导出表格
esttab f1 f2 using "Appendix_Financing.rtf", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    title("Appendix Table: Corporate Green Financing Responses") ///
    mtitles("Scale(Ln)" "Count(N)") ///
    scalars("Firm_FE Firm FE" "Year_FE Year FE" "N Observations")
	
	
* //Table 4: 结构性扭曲 (Structural Distortion)
逻辑： 验证"漂绿（Gap）"和"错配（Mismatch）"。//
eststo clear

* Panel A: 资金漂绿 (Gap_Fin) -> 预期: 风险越高，缺口越大 (+)
* 使用 OLS (reghdfe)，因为 Gap 是连续变量
eststo m1: reghdfe Gap_Fin $IV_Trans $controls, absorb(id year) $cluster_se
* (也可以用 Bartik_Phy 跑一遍看物理风险的影响)

* Panel B: 期限错配 (Mismatch_Adp) -> 预期: 风险越高，错配越严重 (负值更小/短债长用)
* 注意：Mismatch 可能是负数，关注系数方向
eststo m2: reghdfe Mismatch_Adp $IV_Phy $controls, absorb(id year) $cluster_se

esttab m1 m2 using "Table4_Distortion.rtf", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    mtitles("Greenwashing Gap" "Maturity Mismatch") ///
    title("Table 4: Structural Distortions")

* //Table 5: 机制验证 (Incentive & Risk)
逻辑： 为什么不投适应？（有钱不投）。为什么投减缓？（敢于试错）。//
eststo clear

* Panel A: 适应型融资支持 (Interest_Cap) -> 预期: (+)
* 银行给了信贷支持(利息资本化)，但Table2显示没投 -> 意愿问题
eststo m1: tobit interest_cap_adp $IV_Phy $controls $fe, ll(0) $cluster_se

* Panel B: 减缓型试错成本 (Expense_Fail) -> 预期: (+)
* 企业愿意承担研发失败成本 -> 增长期权属性
eststo m2: tobit expense_fail_mit $IV_Trans $controls $fe, ll(0) $cluster_se

esttab m1 m2 using "Table5_Mechanism.rtf", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    mtitles("Credit Support(Adp)" "Trial Cost(Mit)") ///
    title("Table 5: Mechanism Validation")



* //Table 6: 价值落脚 (Consequences / Value Source)逻辑： 证明减缓资产 ($I_{Asset}$) 带来了价值 ($ROE$ 提升)，而适应资产没有（或仅保值）。 //
eststo clear

* 回归：未来ROE 对 资产形成额
* 预期: ln_I_Asset_Mit 显著为正; ln_I_Asset_Adp 不显著
eststo m1: reghdfe F_roe ln_I_Asset_Mit ln_I_Asset_Adp $controls, ///
    absorb(id year) $cluster_se

* (可选) 回归：未来风险 (Z-score)
* 预期: 漂绿(Gap_Fin) 显著降低 Z-score (增加风险)
eststo m2: reghdfe F_z_score Gap_Fin $controls, ///
    absorb(id year) $cluster_se

esttab m1 m2 using "Table6_Value.rtf", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    mtitles("Future ROE" "Future Z-score") ///
    title("Table 6: Economic Consequences")


* 1. 设置变量 (替换为你实际变量)
local vars "金融支农效率 P总指数 P覆盖广度一级指标 P使用深度一级指标 P支付业务二级指标 P保险业务二级指标 P货币基金业务二级指标 P投资业务二级指标 P信贷业务二级指标 P信用业务二级指标 P数字化程度一级指标 地方财政一般预算支出亿元 税收收入亿元 地方财政一般预算收入亿元 社会消费品零售总额亿元 地区生产总值亿元 城镇常住人口数 乡村常住人口数 第一产业增加值 第一产业增加值占GDP比重 第三产业增加值 第三产业增加值占GDP比重 第二产业增加值 第二产业增加值占GDP比重 人均GDP 农村居民人均可支配收入元 城镇居民人均可支配收入元 土地面积万平方公里 金融机构本外币各项存款余额亿元 金融机构本外币各项贷款余额亿元 税负水平 财政支持力度 经济发展水平 社会消费水平 产业结构 城镇化率 产业结构高级化 产业结构高度化 城乡居民收入差距 人口密度人平方公里 金融机构贷款余额占GDP的比重 金融机构存贷款之和占GDP的比重"

* 2. 筛选相关性
estpost correlate `vars', matrix listwise
esttab using "相关性结果.rtf", replace ///
    b(3) star(* 0.1 ** 0.05 *** 0.01) ///
    unstack compress ///
    title("Correlation Table")



global controls z_综合得分 z_收益质量_w z_现金营运指数_w z_ROE_w ///
    z_资产负债率_w z_现金比率_w z_总资产周转率_w z_净利润同比增长率_w ///
    z_Z值_w z_前五大客户销售收入占比_w z_前五大供应商采购金额占比_w ///
    z_国有大股东持股总数第一名亿股_w

* --- 固定特征类变量 ---
global inf_controls 是否发布ESG报告 是否国企 是否专精特新企业 是否为高新技术企业

export excel using "开发支出行业背景.xlsx", firstrow(variables) replace




























