%% Consumption equivalent (standard approach) for each agent, with and without UB
%% Welfare effect of the UB policy relative to the baseline (consumption equivalent, %)
clear; clc;
folder = 'C:/Users/u2471476/Dropbox/Unemployment_Micro_Macro_Project/raw_data/US/Code_Summary_Statistics_Plots_USQCEW/Static_version_ModelCounterfactual/Results_modelwithgovernmnetandwelfareanalysis/wealfareanalysis/';
W  = load([folder 'StaticLaborIneq_modelWithCapGOVUB.mat']);        % policy: with UB
WO = load([folder 'StaticLaborIneq_modelWithCapWOTransfer.mat']);   % baseline: without UB
bbeta = 0.9879;
iU    = 17:24;     % Uy_hf Uy_hn Uy_lf Uy_ln Um_hf Um_hn Um_lf Um_ln (positions in y; IRF = [y x])

% Steady-state period utility in LEVELS (U = beta*u, so negative)
Uss_W  = [-0.9053 -0.8079 -0.9051 -0.8768 -0.8288 -0.3776 -0.7622 -0.0911];   % with UB
Uss_WO = [-0.9590 -0.8999 -0.9540 -0.9631 -0.9243 -0.5387 -0.8786 -0.3435];   % without UB

% ---------------------------------------------------------------------
% The model is solved in logs (f = subs(f,[x,y,xp,yp],exp(...))), so the
% IRFs are LOG deviations: xhat_t = ln(U_t/U_ss).
% Convert to LEVEL deviations: U_t - U_ss = U_ss*(exp(xhat_t) - 1).
% Since U_ss < 0, a positive log deviation is a fall in utility.
% ---------------------------------------------------------------------
T       = size(W.IRF,1);
shock_size = -0.01;              % 1% fall in TFP (use your ssigmaTFP if calibrated)
scale      = shock_size / (-1);  % IRFs were computed with x0 = -1
xhat_W  = scale * W.IRF(1:T,iU);
xhat_WO = scale * WO.IRF(1:T,iU);

dU_W  = Uss_W  .* (exp(xhat_W)  - 1);     % level deviations, with UB
dU_WO = Uss_WO .* (exp(xhat_WO) - 1);     % level deviations, without UB

% Sanity check: size of the level deviation relative to the steady-state level
fprintf('max |dU|/|Uss|, with UB   : %s\n', mat2str(max(abs(dU_W))  ./ abs(Uss_W),  3));
fprintf('max |dU|/|Uss|, without UB: %s\n', mat2str(max(abs(dU_WO)) ./ abs(Uss_WO), 3));

% Lifetime welfare in each scenario: steady-state level + discounted response to the shock
disc  = bbeta.^(0:T-1)';
V_W   = Uss_W  / (1-bbeta) + disc' * dU_W;      % with UB
V_WO  = Uss_WO / (1-bbeta) + disc' * dU_WO;     % baseline, without UB

% Consumption equivalent of the policy relative to the baseline (in %)
% U = beta*u with log consumption -> lambda = exp[(1-beta)/beta * (V_W - V_WO)] - 1
CE = 100*(exp((1-bbeta)/bbeta * (V_W - V_WO)) - 1);

% Decomposition: steady-state part vs. shock (transition) part
ss_part  = (Uss_W - Uss_WO) / bbeta;
irf_part = (1-bbeta)/bbeta * (disc' * (dU_W - dU_WO));
CE_ss    = 100*(exp(ss_part) - 1);

names = {'Youth, HS, foreign','Youth, HS, native','Youth, LS, foreign','Youth, LS, native', ...
         'Middle, HS, foreign','Middle, HS, native','Middle, LS, foreign','Middle, LS, native'};
disp(table(names', CE_ss', irf_part', CE', ...
     'VariableNames', {'Group','CE_SS_only_pct','Shock_term_log','CE_total_pct'}))

%% LaTeX table (your format, one column)
lab = {'$ U (c_{h,f}^{y},l_{h,f}^{y}) $ High-skilled foreign', ...
       '$ U (c_{h,n}^{y},l_{h,n}^{y}) $ High-skilled native', ...
       '$ U (c_{l,f}^{y},l_{l,f}^{y}) $ Low-skilled foreign', ...
       '$ U (c_{l,n}^{y},l_{l,n}^{y}) $ Low-skilled native', ...
       '$ U (c_{h,f}^{m},l_{h,f}^{m}) $ High-skilled foreign', ...
       '$ U (c_{h,n}^{m},l_{h,n}^{m}) $ High-skilled native', ...
       '$ U (c_{l,f}^{m},l_{l,f}^{m}) $ Low-skilled foreign', ...
       '$ U (c_{l,n}^{m},l_{l,n}^{m}) $ Low-skilled native'};
fid = fopen('welfare_comparison.tex','w');
fprintf(fid,'\\begin{table}[!htbp]\n');
fprintf(fid,'  \\caption{Welfare Effect of Unemployment Benefits relative to the Baseline}\n');
fprintf(fid,'  \\label{tab:welfare_comparison}\n');
fprintf(fid,'  \\scalebox{0.8}{%%\n');
fprintf(fid,'  \\begin{tabular}{p{7cm} >{\\centering\\arraybackslash} p{5cm}}\n');
fprintf(fid,'    \\toprule\n');
fprintf(fid,'    & Welfare gain or loss \\\\\n');
fprintf(fid,'    & (consumption equivalent, \\%%) \\\\\n');
fprintf(fid,'    \\midrule\n');
fprintf(fid,'    \\multicolumn{1}{l}{\\textit{Panel A. Young workers}} & \\\\\n');
for i = 1:4
    fprintf(fid,'    %s & %.2f \\\\\n', lab{i}, CE(i));
end
fprintf(fid,'    [2ex]\n');
fprintf(fid,'    \\multicolumn{1}{l}{\\textit{Panel B. Middle-aged workers}} & \\\\\n');
for i = 5:8
    fprintf(fid,'    %s & %.2f \\\\\n', lab{i}, CE(i));
end
fprintf(fid,'    \\bottomrule\n');
fprintf(fid,'  \\end{tabular}\n');
fprintf(fid,'  }\n');
fprintf(fid,'  \\caption*{\\footnotesize\n');
fprintf(fid,'    \\underline{Notes}: Entries are the consumption equivalent of introducing unemployment benefits: the permanent percentage change in consumption that a worker in the baseline economy (without unemployment benefits) would require to be as well off as in the economy with unemployment benefits, ');
fprintf(fid,'$\\lambda=\\exp\\left[\\frac{1-\\beta}{\\beta}\\left(V^{UB}-V^{noUB}\\right)\\right]-1$, ');
fprintf(fid,'where $V^{i}=\\frac{U^{i}_{ss}}{1-\\beta}+\\sum_{t=0}^{T-1}\\beta^{t}\\left(U^{i}_{t}-U^{i}_{ss}\\right)$ is lifetime welfare following a negative productivity shock, ');
fprintf(fid,'and $U^{i}_{t}-U^{i}_{ss}=U^{i}_{ss}\\left(e^{\\hat{U}^{i}_{t}}-1\\right)$, with $\\hat{U}^{i}_{t}$ the log-deviation impulse response of period utility. ');
fprintf(fid,'Positive values indicate a welfare gain from the policy; negative values a welfare loss.}\n');
fprintf(fid,'\\end{table}\n');
fclose(fid);
disp(fileread('welfare_comparison.tex'));