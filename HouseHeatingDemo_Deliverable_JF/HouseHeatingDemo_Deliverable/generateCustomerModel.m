%% generateCustomerModel.m  v7
% 一键生成客户要求的多控制器模型。
% 使用方法：把本脚本放到原始工程目录，目录中应包含 rlHouseHeatingSystem.slx，
% 然后在 MATLAB 命令行运行：generateCustomerModel
%
% 输出：
% 1) rlHouseHeatingSystem_Original.slx          原始模型备份，不改动
% 2) rlHouseHeatingSystem_MultiController.slx   客户需要的多控制器模型
% 3) README_CustomerModel.txt                   文件说明和运行说明

clear; clc;

srcModel = "rlHouseHeatingSystem";
origModel = "rlHouseHeatingSystem_Original";
newModel = "rlHouseHeatingSystem_MultiController";

requiredFiles = [
    "rlHouseHeatingSystem.slx"
    "HeatControlDQNAgent.mat"
    "temperatureMar21toApr15_2022.mat"
    "hRLHeatingSystemResetFcn.m"
    "hRLHeatingSystemValidateResetFcn.m"
];

for k = 1:numel(requiredFiles)
    if ~isfile(requiredFiles(k))
        error("缺少必要文件：%s。请先把当前文件夹切换到原始示例工程目录。", requiredFiles(k));
    end
end

% 关闭已打开模型，避免保存冲突。
modelsToClose = [srcModel, origModel, newModel];
for k = 1:numel(modelsToClose)
    if bdIsLoaded(modelsToClose(k))
        close_system(modelsToClose(k), 0);
    end
end

% 生成原始模型备份和待改造模型。
copyfile(srcModel + ".slx", origModel + ".slx", "f");
copyfile(srcModel + ".slx", newModel + ".slx", "f");

% 准备基础工作区变量，防止模型更新/保存时找不到模型依赖变量。
% 原模型顶层 Constant/From Workspace 会引用 comfortMax、comfortMin、outsideTemperature，
% RL Agent 模块会引用 agent，所以这里必须先写入 base workspace。
sampleTime = 120;
maxStepsPerEpisode = 1000;
comfortMax = 23;
comfortMin = 18;

S = load("HeatControlDQNAgent.mat", "agent");
agent = S.agent;
try
    agent.SampleTime = sampleTime;
catch
end

D = load("temperatureMar21toApr15_2022.mat", "temperatureData");
temperatureDataAll = D.temperatureData;
temperatureMarch21 = temperatureDataAll(1:60*24,:);
temperatureApril15 = temperatureDataAll(end-60*24+1:end,:);
temperatureData = temperatureDataAll(60*24+1:end-60*24,:);
outsideTemperature = temperatureData;
validationTemperature = temperatureApril15;

assignin("base", "agent", agent);
assignin("base", "sampleTime", sampleTime);
assignin("base", "maxStepsPerEpisode", maxStepsPerEpisode);
assignin("base", "comfortMax", comfortMax);
assignin("base", "comfortMin", comfortMin);
assignin("base", "temperatureData", temperatureData);
assignin("base", "outsideTemperature", outsideTemperature);
assignin("base", "temperatureMarch21", temperatureMarch21);
assignin("base", "temperatureApril15", temperatureApril15);
assignin("base", "validationTemperature", validationTemperature);

load_system(newModel);
ss = newModel + "/Smart Thermostat";

% 需要保留的原有模块：RL Agent、Mux、Unit Delay1、Command on/off。
% 注意：Command on/off 名称里带有 "/"。不能用
% ss + "/Command on/off" 这种字符串路径访问，否则 Simulink 会把 "/" 当成层级分隔符。
% 所以下面统一通过父子系统句柄 + 模块 Name 查找句柄。
ssH = get_param(ss, "Handle");
rlBlkH = findChildBlockHandleByName(ssH, "RL Agent");
muxBlkH = findChildBlockHandleByName(ssH, "Mux");
outBlkH = findChildBlockHandleByName(ssH, "Command on/off");
unitDelayActionBlkH = findChildBlockHandleByName(ssH, "Unit Delay1");

if rlBlkH == -1
    error("模型结构与预期不一致，找不到模块：RL Agent");
end
if muxBlkH == -1
    error("模型结构与预期不一致，找不到模块：Mux");
end
if outBlkH == -1
    error("模型结构与预期不一致，找不到模块：Command on/off");
end
if unitDelayActionBlkH == -1
    error("模型结构与预期不一致，找不到模块：Unit Delay1");
end

rlBlk = getfullname(rlBlkH);
muxBlk = getfullname(muxBlkH);
unitDelayActionBlk = getfullname(unitDelayActionBlkH);
% outBlk 不生成字符串路径，后续只使用 outBlkH 端口句柄。

% 删除可能重复生成的模块，保证脚本可重复运行。
newBlocks = [
    ss + "/PID_Controller"
    ss + "/Rule_Controller"
    ss + "/MPC_Controller"
    ss + "/Basic_Q_Learning_Controller"
    ss + "/Controller Obs ZOH"
    ss + "/Controller Mode"
    ss + "/Controller Switch"
];
for k = 1:numel(newBlocks)
    safeDeleteBlock(newBlocks(k));
end

% 删除原来 RL Agent 输出到 Command on/off 和 Unit Delay1 的线。
% 后续改为 Multiport Switch 的输出同时接这两个地方。
ph = get_param(rlBlk, "PortHandles");
oldLine = get_param(ph.Outport(1), "Line");
if oldLine ~= -1
    delete_line(oldLine);
end

% 新增 4 个 MATLAB Function 控制器。
add_block("simulink/User-Defined Functions/MATLAB Function", ss + "/PID_Controller", ...
    "Position", [960 40 1140 105]);
add_block("simulink/User-Defined Functions/MATLAB Function", ss + "/Rule_Controller", ...
    "Position", [960 125 1140 190]);
add_block("simulink/User-Defined Functions/MATLAB Function", ss + "/MPC_Controller", ...
    "Position", [960 210 1140 275]);
add_block("simulink/User-Defined Functions/MATLAB Function", ss + "/Basic_Q_Learning_Controller", ...
    "Position", [960 295 1140 360]);

setMATLABFunctionCode(ss + "/PID_Controller", pidCode());
setMATLABFunctionCode(ss + "/Rule_Controller", ruleCode());
setMATLABFunctionCode(ss + "/MPC_Controller", mpcCode());
setMATLABFunctionCode(ss + "/Basic_Q_Learning_Controller", qLearningCode());

% 新增离散采样保持模块。
% 说明：Smart Thermostat 的观测信号来自连续/混合系统，如果 MATLAB Function 控制器直接继承连续采样时间，
% PID、Q-Learning 中的 persistent 状态会在模型编译时报错。
% 这里先用 Zero-Order Hold 将 6 维观测信号离散化，4 个新增控制器都从该离散观测信号取输入。
add_block("simulink/Discrete/Zero-Order Hold", ss + "/Controller Obs ZOH", ...
    "Position", [845 185 915 225], ...
    "SampleTime", "sampleTime");

% 新增手动档位块。双击该 Constant，把数值改为 1~5 即可切换控制器。
add_block("simulink/Sources/Constant", ss + "/Controller Mode", ...
    "Position", [1180 35 1240 65], ...
    "Value", "1");

% 新增 5 端口 Multiport Switch。
add_block("simulink/Signal Routing/Multiport Switch", ss + "/Controller Switch", ...
    "Position", [1280 125 1390 335]);
set_param(ss + "/Controller Switch", "Inputs", "5");
try
    set_param(ss + "/Controller Switch", "DataPortOrder", "One-based contiguous");
catch
    % 兼容不同 MATLAB 版本的参数名。
end
try
    set_param(ss + "/Controller Switch", "ZeroBasedIndex", "off");
catch
end

% 连接同一个 6 维观测输入到新增控制器。
% Mux 原始 6 维观测先进入 Zero-Order Hold，再进入 4 个新增控制器。
% 原有 DQN 仍保持原连接，不改动 DQN 模块。
add_line(ss, "Mux/1", "Controller Obs ZOH/1", "autorouting", "on");
add_line(ss, "Controller Obs ZOH/1", "PID_Controller/1", "autorouting", "on");
add_line(ss, "Controller Obs ZOH/1", "Rule_Controller/1", "autorouting", "on");
add_line(ss, "Controller Obs ZOH/1", "MPC_Controller/1", "autorouting", "on");
add_line(ss, "Controller Obs ZOH/1", "Basic_Q_Learning_Controller/1", "autorouting", "on");

% Multiport Switch 端口说明：
% 输入 1 = 控制端 controllerMode
% 输入 2~6 = 五个控制器输出，对应档位 1~5。
add_line(ss, "Controller Mode/1", "Controller Switch/1", "autorouting", "on");
add_line(ss, "RL Agent/1", "Controller Switch/2", "autorouting", "on");
add_line(ss, "PID_Controller/1", "Controller Switch/3", "autorouting", "on");
add_line(ss, "Rule_Controller/1", "Controller Switch/4", "autorouting", "on");
add_line(ss, "MPC_Controller/1", "Controller Switch/5", "autorouting", "on");
add_line(ss, "Basic_Q_Learning_Controller/1", "Controller Switch/6", "autorouting", "on");

% Switch 输出替代原 RL Agent 输出，同时接加热器命令和上一时刻动作记忆。
% 注意：Command on/off 模块名称中包含 "/"，不能用 "Command on/off/1" 这种字符串端口写法，
% 否则 Simulink 会把它误判成路径分隔符。这里改用端口句柄连接，兼容该模块名。
switchPh = get_param(ss + "/Controller Switch", "PortHandles");
outPh = get_param(outBlkH, "PortHandles");
udPh = get_param(unitDelayActionBlkH, "PortHandles");

safeDeleteLineByPort(outPh.Inport(1));
safeDeleteLineByPort(udPh.Inport(1));

add_line(ss, switchPh.Outport(1), outPh.Inport(1), "autorouting", "on");
add_line(ss, switchPh.Outport(1), udPh.Inport(1), "autorouting", "on");

% 加注释，方便客户理解。
try
    Simulink.Annotation(ss, sprintf(["Controller Mode 档位说明:\n" ...
        "1 = 原有 DQN\n" ...
        "2 = PID\n" ...
        "3 = 规则控制\n" ...
        "4 = 简化 MPC\n" ...
        "5 = 基础 Q-Learning"]), ...
        "Position", [1180 380 1460 495]);
catch
end

% 更新并保存。
set_param(newModel, "SimulationCommand", "update");
save_system(newModel);
close_system(newModel, 0);

writeReadme();

fprintf("\n生成完成。\n");
fprintf("原始模型：%s.slx\n", origModel);
fprintf("改造模型：%s.slx\n", newModel);
fprintf("运行说明：README_CustomerModel.txt\n");
fprintf("\n客户切换控制器：打开 %s.slx，进入 Smart Thermostat，双击 Controller Mode，将值改为 1~5。\n", newModel);

%% ====== Local functions ======

function safeDeleteBlock(blockPath)
    h = getSimulinkBlockHandle(blockPath);
    if h ~= -1
        delete_block(blockPath);
    end
end

function h = findChildBlockHandleByName(parentHandle, childName)
    % 按模块 Name 查找子模块句柄，避免模块名中包含 / 时路径解析出错。
    h = -1;
    children = find_system(parentHandle, ...
        "SearchDepth", 1, ...
        "FindAll", "on", ...
        "Type", "Block");

    for i = 1:numel(children)
        try
            nm = string(get_param(children(i), "Name"));
            if nm == string(childName)
                h = children(i);
                return;
            end
        catch
        end
    end
end


function safeDeleteLineByPort(portHandle)
    lineHandle = get_param(portHandle, "Line");
    if lineHandle ~= -1
        delete_line(lineHandle);
    end
end

function setMATLABFunctionCode(blockPath, codeText)
    rt = sfroot;
    chart = rt.find("-isa", "Stateflow.EMChart", "Path", char(blockPath));
    if isempty(chart)
        error("无法设置 MATLAB Function 代码，未找到 Stateflow chart：%s", blockPath);
    end
    chart.Script = codeText;

    % 关键：新增控制器内部有 persistent 状态变量，不能继承连续采样时间。
    % 这里尽量把 chart 本身也设置为离散；同时主模型里还会用 Zero-Order Hold
    % 将输入观测离散化，双重保证不会继承连续采样时间。
    ok = false;
    try
        chart.UpdateMethod = "Discrete";
        chart.SampleTime = "sampleTime";
        ok = true;
    catch
    end
    if ~ok
        try
            chart.UpdateMethod = "DISCRETE";
            chart.SampleTime = "sampleTime";
            ok = true;
        catch
        end
    end
    if ~ok
        try
            set_param(blockPath, "SampleTime", "sampleTime");
        catch
            % 输入端已经接 Zero-Order Hold；即使此处属性设置失败，通常也会继承离散采样。
        end
    end
end

function code = pidCode()
    code = strjoin([
        "function u = PID_Controller(obs)"
        "%#codegen"
        "% obs(1)=室内温度, obs(2)=室外温度, obs(3)=舒适上限, obs(4)=舒适下限"
        "Troom = obs(1);"
        "comfortMax = obs(3);"
        "comfortMin = obs(4);"
        "Tset = 0.5*(comfortMax + comfortMin);"
        ""
        "persistent integralError previousError"
        "if isempty(integralError)"
        "    integralError = 0;"
        "    previousError = 0;"
        "end"
        ""
        "Kp = 0.8;"
        "Ki = 0.02;"
        "Kd = 0.1;"
        ""
        "e = Tset - Troom;"
        "integralError = integralError + e;"
        "derivativeError = e - previousError;"
        "pidValue = Kp*e + Ki*integralError + Kd*derivativeError;"
        "previousError = e;"
        ""
        "% 输出统一为 0/1 加热开关。"
        "if pidValue > 0"
        "    u = 1;"
        "else"
        "    u = 0;"
        "end"
    ], newline);
end

function code = ruleCode()
    code = strjoin([
        "function u = Rule_Controller(obs)"
        "%#codegen"
        "% 带滞环的规则控制，避免加热器频繁开关。"
        "Troom = obs(1);"
        "comfortMax = obs(3);"
        "comfortMin = obs(4);"
        "previousAction = obs(5);"
        ""
        "lowBand = comfortMin + 0.3;"
        "highBand = comfortMax - 0.3;"
        ""
        "if Troom <= lowBand"
        "    u = 1;"
        "elseif Troom >= highBand"
        "    u = 0;"
        "else"
        "    u = double(previousAction > 0.5);"
        "end"
    ], newline);
end

function code = mpcCode()
    code = strjoin([
        "function u = MPC_Controller(obs)"
        "%#codegen"
        "% 简化预测控制：分别预测未来若干步加热/不加热的温度偏差和能耗成本。"
        "% 该实现不改变原模型结构，也不额外引入 MPC Toolbox 模块。"
        "Troom = obs(1);"
        "Tout = obs(2);"
        "comfortMax = obs(3);"
        "comfortMin = obs(4);"
        "price = obs(6);"
        "Tset = 0.5*(comfortMax + comfortMin);"
        ""
        "horizon = 12;"
        "heatGain = 0.10;"
        "lossRate = 0.025;"
        "energyWeight = 0.15 + 0.02*max(price,0);"
        ""
        "T_off = Troom;"
        "T_on = Troom;"
        "costOff = 0;"
        "costOn = 0;"
        ""
        "for k = 1:horizon"
        "    T_off = T_off + lossRate*(Tout - T_off);"
        "    T_on  = T_on  + lossRate*(Tout - T_on) + heatGain;"
        ""
        "    comfortPenaltyOff = max(comfortMin - T_off, 0)^2 + max(T_off - comfortMax, 0)^2;"
        "    comfortPenaltyOn  = max(comfortMin - T_on, 0)^2  + max(T_on - comfortMax, 0)^2;"
        ""
        "    trackPenaltyOff = 0.1*(Tset - T_off)^2;"
        "    trackPenaltyOn  = 0.1*(Tset - T_on)^2;"
        ""
        "    costOff = costOff + comfortPenaltyOff + trackPenaltyOff;"
        "    costOn  = costOn  + comfortPenaltyOn  + trackPenaltyOn + energyWeight;"
        "end"
        ""
        "if costOn < costOff"
        "    u = 1;"
        "else"
        "    u = 0;"
        "end"
    ], newline);
end

function code = qLearningCode()
    code = strjoin([
        "function u = Basic_Q_Learning_Controller(obs)"
        "%#codegen"
        "% 基础 Q-Learning 查表控制器。"
        "% 由于客户要求所有控制器只共用同一 6 维观测输入，模块不额外引入 reward/next-state 输入。"
        "% 因此这里实现为基于 Q 表的离散策略控制，输出仍为 0/1。"
        "Troom = obs(1);"
        "Tout = obs(2);"
        "comfortMax = obs(3);"
        "comfortMin = obs(4);"
        "previousAction = obs(5);"
        "Tset = 0.5*(comfortMax + comfortMin);"
        ""
        "persistent Q"
        "if isempty(Q)"
        "    Q = zeros(12,2);"
        "    for s = 1:12"
        "        temp = 14 + s;"
        "        offPenalty = abs(Tset - temp);"
        "        onPenalty  = abs(Tset - (temp + 0.8)) + 0.15;"
        "        Q(s,1) = -offPenalty;"
        "        Q(s,2) = -onPenalty;"
        "    end"
        "end"
        ""
        "% 温度离散化：大致覆盖 15~26 摄氏度。"
        "state = floor(Troom) - 14;"
        "if state < 1"
        "    state = 1;"
        "elseif state > 12"
        "    state = 12;"
        "end"
        ""
        "% 对极端低温/高温增加安全规则，保证控制合理。"
        "if Troom <= comfortMin + 0.2"
        "    u = 1;"
        "elseif Troom >= comfortMax - 0.2"
        "    u = 0;"
        "else"
        "    if Q(state,2) > Q(state,1)"
        "        u = 1;"
        "    elseif Q(state,2) < Q(state,1)"
        "        u = 0;"
        "    else"
        "        u = double(previousAction > 0.5 || Tout < Tset);"
        "    end"
        "end"
    ], newline);
end

function writeReadme()
    txt = [
        "House Heating 多控制器模型交付说明"
        ""
        "一、生成结果"
        "运行 generateCustomerModel.m 后会自动加载必要工作区变量，并生成两个模型："
        "1. rlHouseHeatingSystem_Original.slx：原始 DQN 模型备份，不做任何改动。"
        "2. rlHouseHeatingSystem_MultiController.slx：客户要求的多控制器切换模型。"
        ""
        "二、改造范围"
        "只修改 Smart Thermostat 子系统。"
        "不改动原模型热力结构、温度数据、reset 函数和原有 DQN Agent 模块。"
        ""
        "三、新增控制器"
        "在 Smart Thermostat 内新增 4 个 MATLAB Function 模块："
        "1. PID_Controller"
        "2. Rule_Controller"
        "3. MPC_Controller"
        "4. Basic_Q_Learning_Controller"
        "5. Controller Obs ZOH：将 6 维观测信号离散化后供新增控制器使用，避免 MATLAB Function 继承连续采样时间。"
        ""
        "四、切换方式"
        "Smart Thermostat 内新增 Controller Mode 常量和 Controller Switch 多端口开关。"
        "Controller Mode 档位说明："
        "1 = 原有 DQN"
        "2 = PID"
        "3 = 规则控制"
        "4 = 简化 MPC"
        "5 = 基础 Q-Learning"
        ""
        "五、运行方式"
        "打开 rlHouseHeatingSystem_MultiController.slx，进入 Smart Thermostat，"
        "双击 Controller Mode，将值改为 1~5，然后运行仿真。"
        "也可以配合 runCustomerComparison.m 批量比较 5 种控制器。"
        ""
        "六、验证建议"
        "先比较 rlHouseHeatingSystem_Original.slx 与 rlHouseHeatingSystem_MultiController.slx 在 Controller Mode=1 时的结果。"
        "若两者结果接近，说明改造没有破坏原 DQN 控制逻辑。"
    ];
    writelines(txt, "README_CustomerModel.txt");
end
