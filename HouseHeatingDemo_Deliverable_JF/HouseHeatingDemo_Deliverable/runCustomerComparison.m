%% runCustomerComparison.m  v6
% 批量运行多控制器模型，并输出客户重点关心的对比结果：
% 1) 总能耗成本 TotalCost
% 2) 舒适温度超限时间 ComfortViolationMinutes
% 3) 5 种控制器温度曲线叠加图
% 4) 5 种控制器累计成本曲线叠加图
%
% 使用前请先运行 generateCustomerModel.m 生成 rlHouseHeatingSystem_MultiController.slx。

clear; clc; close all;

mdl = "rlHouseHeatingSystem_MultiController";
agentBlk = mdl + "/Smart Thermostat/RL Agent";
modeBlk = mdl + "/Smart Thermostat/Controller Mode";

if ~isfile(mdl + ".slx")
    error("未找到 %s.slx。请先运行 generateCustomerModel.m。", mdl);
end

%% 基础变量
sampleTime = 120;          % 秒；每一步 = 2 分钟
maxSteps = 720;            % 720 步 = 1440 分钟 = 24 小时
comfortMax = 23;
comfortMin = 18;
assignin("base", "sampleTime", sampleTime);
assignin("base", "maxStepsPerEpisode", 1000);
assignin("base", "comfortMax", comfortMax);
assignin("base", "comfortMin", comfortMin);

%% 加载数据和预训练 Agent
S = load("HeatControlDQNAgent.mat", "agent");
agent = S.agent;
agent.SampleTime = sampleTime;
assignin("base", "agent", agent);

D = load("temperatureMar21toApr15_2022.mat", "temperatureData");
temperatureDataAll = D.temperatureData;
temperatureMarch21 = temperatureDataAll(1:60*24,:);
temperatureApril15 = temperatureDataAll(end-60*24+1:end,:);
temperatureData = temperatureDataAll(60*24+1:end-60*24,:);
outsideTemperature = temperatureData;
assignin("base", "temperatureData", temperatureData);
assignin("base", "outsideTemperature", outsideTemperature);
assignin("base", "temperatureMarch21", temperatureMarch21);
assignin("base", "temperatureApril15", temperatureApril15);

% 使用同一天验证数据，保证 5 种控制器公平对比。
validationTemperature = temperatureApril15;
assignin("base", "validationTemperature", validationTemperature);

%% 打开模型和 RL 环境
if bdIsLoaded(mdl)
    close_system(mdl,0);
end
load_system(mdl);

% 为避免直接点 Simulink 运行导致长时间运行，这里用 RL simOptions 控制 24 小时步数。
obsInfo = rlNumericSpec([6 1]);
actInfo = rlFiniteSetSpec([0 1]);
env = rlSimulinkEnv(mdl, agentBlk, obsInfo, actInfo);
env.ResetFcn = @(in) hRLHeatingSystemValidateResetFcn(in);
simOptions = rlSimulationOptions(MaxSteps=maxSteps);

%% 逐个控制器运行并提取指标
modes = 1:5;
names = ["DQN"; "PID"; "Rule"; "MPC"; "Basic_Q"];
TotalCost = zeros(numel(modes),1);
ComfortViolationMinutes = zeros(numel(modes),1);
ComfortViolationSteps = zeros(numel(modes),1);
HeaterSwitchCount = zeros(numel(modes),1);

% 用于叠加对比图
minutes = (0:maxSteps-1)' * sampleTime / 60;
RoomTempAll = nan(maxSteps, numel(modes));
OutsideTempAll = nan(maxSteps, numel(modes));
TotalCostCurveAll = nan(maxSteps, numel(modes));

outDir = fullfile(pwd, "Results_MultiController");
if ~exist(outDir,"dir")
    mkdir(outDir);
end

for i = 1:numel(modes)
    mode = modes(i);
    set_param(modeBlk, "Value", num2str(mode));
    fprintf("\n正在运行控制器 %d = %s ...\n", mode, names(i));

    experience = sim(env, agent, simOptions);

    [TotalCost(i), ComfortViolationMinutes(i), ComfortViolationSteps(i), HeaterSwitchCount(i)] = ...
        localExtractMetrics(experience, maxSteps, sampleTime, comfortMin, comfortMax);

    [roomTemp, outsideTemp, totalCostCurve] = localExtractCurves(experience, maxSteps);
    nRoom = min(numel(roomTemp), maxSteps);
    nOut = min(numel(outsideTemp), maxSteps);
    nCost = min(numel(totalCostCurve), maxSteps);
    RoomTempAll(1:nRoom,i) = roomTemp(1:nRoom);
    OutsideTempAll(1:nOut,i) = outsideTemp(1:nOut);
    TotalCostCurveAll(1:nCost,i) = totalCostCurve(1:nCost);

    localPlotOne(experience, maxSteps, comfortMin, comfortMax, sampleTime, names(i), ...
        TotalCost(i), ComfortViolationMinutes(i));
    exportgraphics(gcf, fullfile(outDir, sprintf("%d_%s_result.png", mode, names(i))), "Resolution", 300);
    savefig(gcf, fullfile(outDir, sprintf("%d_%s_result.fig", mode, names(i))));

    save(fullfile(outDir, sprintf("%d_%s_experience.mat", mode, names(i))), "experience");
end

%% 输出对比表
T = table(modes(:), names, TotalCost, ComfortViolationMinutes, ComfortViolationSteps, HeaterSwitchCount, ...
    'VariableNames', {'Mode','Controller','TotalCost','ComfortViolationMinutes','ComfortViolationSteps','HeaterSwitchCount'});

disp(T);
writetable(T, fullfile(outDir, "comparison_table.csv"));
try
    writetable(T, fullfile(outDir, "comparison_table.xlsx"));
catch
end
save(fullfile(outDir, "comparison_results.mat"), "T", "minutes", "RoomTempAll", "OutsideTempAll", "TotalCostCurveAll");

%% 图 1：客户最关心的两个核心指标放在同一张图
fig = figure('Name', 'Controller Comparison Summary', 'Position', [100 100 1100 420]);
tiledlayout(1,2);

nexttile;
bar(T.Mode, T.TotalCost);
xticks(T.Mode);
xticklabels(T.Controller);
xtickangle(20);
ylabel('Total energy cost');
title('Total Cost Comparison');
grid on;

nexttile;
bar(T.Mode, T.ComfortViolationMinutes);
xticks(T.Mode);
xticklabels(T.Controller);
xtickangle(20);
ylabel('Violation time (minutes)');
title('Comfort Violation Time Comparison');
grid on;

exportgraphics(fig, fullfile(outDir, "summary_comparison.png"), "Resolution", 300);
savefig(fig, fullfile(outDir, "summary_comparison.fig"));

%% 图 2：5 种控制器室内温度曲线叠加对比
fig = figure('Name', 'Room Temperature Overlay', 'Position', [100 100 1100 480]);
plot(minutes, RoomTempAll, 'LineWidth', 1.2);
hold on;
yline(comfortMin, '--', 'Comfort Min');
yline(comfortMax, '--', 'Comfort Max');
hold off;
grid on;
xlabel('Time (minutes)');
ylabel('Room temperature (C)');
title('Room Temperature Comparison of Five Controllers');
legend([names; "Comfort Min"; "Comfort Max"], 'Location', 'bestoutside');
exportgraphics(fig, fullfile(outDir, "room_temperature_overlay.png"), "Resolution", 300);
savefig(fig, fullfile(outDir, "room_temperature_overlay.fig"));

%% 图 3：5 种控制器累计成本曲线叠加对比
fig = figure('Name', 'Total Cost Overlay', 'Position', [100 100 1100 480]);
plot(minutes, TotalCostCurveAll, 'LineWidth', 1.2);
grid on;
xlabel('Time (minutes)');
ylabel('Total energy cost');
title('Total Cost Curve Comparison of Five Controllers');
legend(names, 'Location', 'bestoutside');
exportgraphics(fig, fullfile(outDir, "total_cost_overlay.png"), "Resolution", 300);
savefig(fig, fullfile(outDir, "total_cost_overlay.fig"));

%% 兼容保留：分别输出单项柱状图
fig = figure('Name', 'Summary_TotalCost');
bar(T.Mode, T.TotalCost);
xticks(T.Mode);
xticklabels(T.Controller);
ylabel('Total energy cost');
title('TotalCost comparison');
grid on;
exportgraphics(fig, fullfile(outDir, "summary_total_cost.png"), "Resolution", 300);
savefig(fig, fullfile(outDir, "summary_total_cost.fig"));

fig = figure('Name', 'Summary_ComfortViolation');
bar(T.Mode, T.ComfortViolationMinutes);
xticks(T.Mode);
xticklabels(T.Controller);
ylabel('Comfort violation time (minutes)');
title('Comfort temperature violation time comparison');
grid on;
exportgraphics(fig, fullfile(outDir, "summary_comfort_violation_minutes.png"), "Resolution", 300);
savefig(fig, fullfile(outDir, "summary_comfort_violation_minutes.fig"));

fprintf("\n对比完成。结果已保存到：\n%s\n", outDir);
fprintf("\n新增对比图：\n");
fprintf("1) summary_comparison.png：总能耗 + 舒适超限时间汇总柱状图。\n");
fprintf("2) room_temperature_overlay.png：5 种控制器室内温度曲线叠加图。\n");
fprintf("3) total_cost_overlay.png：5 种控制器累计成本曲线叠加图。\n");
fprintf("\n两个核心指标说明：\n");
fprintf("TotalCost = 仿真结束时累计能耗成本，越小越省电。\n");
fprintf("ComfortViolationMinutes = 室内温度低于 %.1f℃ 或高于 %.1f℃ 的累计时间，越小越舒适。\n", comfortMin, comfortMax);

%% ===== Local functions =====
function [finalCost, violationMinutes, violationSteps, switchCount] = localExtractMetrics(experience, maxSteps, sampleTime, comfortMin, comfortMax)
    obs = experience.Observation.obs1.Data;

    n = min(maxSteps, size(obs,3));
    roomTemp = squeeze(obs(1,1,1:n));
    actionSignal = squeeze(obs(5,1,1:n));

    % 舒适温度超限：低于 comfortMin 或高于 comfortMax 都计入。
    isViolation = (roomTemp < comfortMin) | (roomTemp > comfortMax);
    violationSteps = sum(isViolation);
    violationMinutes = violationSteps * sampleTime / 60;

    % 加热器开关切换次数，辅助参考。
    switchCount = sum(abs(diff(actionSignal)) > 0.5);

    % 总能耗成本：官方示例 househeat_output{1} 是累计成本，取最后一个值。
    try
        totalCosts = experience.SimulationInfo(1).househeat_output{1}.Values;
        finalCost = totalCosts.Data(end);
    catch
        warning("未能从 SimulationInfo.househeat_output{1} 读取 TotalCost，返回 NaN。请检查模型 Cost 输出是否保留。")
        finalCost = NaN;
    end
end

function [roomTemp, outsideTemp, totalCostCurve] = localExtractCurves(experience, maxSteps)
    obs = experience.Observation.obs1.Data;
    n = min(maxSteps, size(obs,3));
    roomTemp = squeeze(obs(1,1,1:n));
    outsideTemp = squeeze(obs(2,1,1:n));

    totalCostCurve = nan(n,1);
    try
        totalCosts = experience.SimulationInfo(1).househeat_output{1}.Values;
        rawCost = squeeze(totalCosts.Data);
        nCost = min(numel(rawCost), n);
        totalCostCurve(1:nCost) = rawCost(1:nCost);
    catch
    end
end

function localPlotOne(experience, maxSteps, comfortMin, comfortMax, sampleTime, controllerName, totalCost, violationMinutes)
    obs = experience.Observation.obs1.Data;
    n = min(maxSteps, size(obs,3));
    roomTemp = squeeze(obs(1,1,1:n));
    outsideTemp = squeeze(obs(2,1,1:n));
    minutes = (0:n-1)*sampleTime/60;

    figure('Name', "Controller_" + controllerName);
    tiledlayout(3,1);

    nexttile;
    plot(minutes, roomTemp, 'k'); hold on;
    plot(minutes, outsideTemp, 'g');
    yline(comfortMin, 'b');
    yline(comfortMax, 'r');
    title(sprintf('Temperatures - %s | Cost=%.4f | Violation=%.0f min', controllerName, totalCost, violationMinutes));
    ylabel('Temperature');
    xlabel('Time (minutes)');
    legend('T_room', 'T_outside', 'T_min', 'T_max', 'Location', 'northoutside');
    grid on;
    hold off;

    nexttile;
    try
        totalCosts = experience.SimulationInfo(1).househeat_output{1}.Values;
        totalCosts.Time = totalCosts.Time/60;
        plot(totalCosts);
    catch
        plot(minutes, nan(size(minutes)));
    end
    title('Total Cost');
    ylabel('Energy cost');
    grid on;

    nexttile;
    try
        costPerStep = experience.SimulationInfo(1).househeat_output{2}.Values;
        costPerStep.Time = costPerStep.Time/60;
        plot(costPerStep);
    catch
        plot(minutes, nan(size(minutes)));
    end
    title('Cost per step');
    ylabel('Energy cost');
    xlabel('Time (minutes)');
    grid on;
end
