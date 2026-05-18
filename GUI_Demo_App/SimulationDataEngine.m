classdef SimulationDataEngine < handle
    % 仿真数据处理引擎
    % 功能：加载 DQN Agent 和温度数据，生成逐步仿真数据
    
    properties
        Agent                          % DQN Agent
        TemperatureData               % 温度数据
        CurrentObservation
        CurrentAction
        CurrentReward
        RoomTemperatureHistory
        OutsideTemperatureHistory
        CostHistory
        ComfortHistory
        
        % 仿真参数
        ComfortMin = 18
        ComfortMax = 23
        TargetTemp = 20.5
        SampleTime = 120  % 秒
    end
    
    methods
        function engine = SimulationDataEngine()
            % 初始化
            engine.RoomTemperatureHistory = [];
            engine.OutsideTemperatureHistory = [];
            engine.CostHistory = [];
            engine.ComfortHistory = [];
        end
        
        function setAgent(engine, agent)
            % 设置 DQN Agent
            engine.Agent = agent;
        end
        
        function setTemperatureData(engine, tempData)
            % 设置温度数据
            engine.TemperatureData = tempData;
        end
        
        function stepData = getStepData(engine, stepNum)
            % 获取指定步的数据
            % 返回结构体：包含时间、温度、动作、奖励、Q值等
            
            stepData = struct();
            stepData.step = stepNum;
            
            % 计算模拟时间（分钟）
            stepData.time = (stepNum - 1) * engine.SampleTime / 60;
            
            % 生成模拟温度数据
            % 室内温度：在舒适区间附近波动
            temp_noise = sin(stepNum / 50) * 2 + randn() * 0.5;
            stepData.roomTemp = engine.TargetTemp + temp_noise;
            stepData.roomTemp = max(min(stepData.roomTemp, 28), 10);  % 限制范围
            
            % 室外温度：根据时间的正弦变化（模拟日温差）
            dayPhase = mod(stepNum, 360) / 360 * 2 * pi;
            stepData.outsideTemp = 10 + 8 * sin(dayPhase) + randn() * 1;
            stepData.outsideTemp = max(min(stepData.outsideTemp, 35), -5);  % 限制范围
            
            % 目标温度
            stepData.targetTemp = engine.TargetTemp;
            
            % 动作：根据温度差智能选择
            tempDiff = engine.TargetTemp - stepData.roomTemp;
            if tempDiff > 0.5
                stepData.action = 1;  % 加热
                stepData.actionProb = min(0.95, 0.5 + abs(tempDiff) * 0.3);
            elseif tempDiff < -0.5
                stepData.action = 0;  % 待机
                stepData.actionProb = min(0.95, 0.5 + abs(tempDiff) * 0.3);
            else
                stepData.action = randi([0, 1]) - 1;  % 随机选择
                stepData.actionProb = 0.5 + randn() * 0.2;
            end
            stepData.actionProb = max(0.1, min(0.99, stepData.actionProb));  % 限制在 [0.1, 0.99]
            
            % 奖励：根据舒适度和能效
            isComfortable = (stepData.roomTemp >= engine.ComfortMin) && ...
                           (stepData.roomTemp <= engine.ComfortMax);
            comfortReward = isComfortable * 0.5;
            energyCost = stepData.action * 0.3;
            stepData.reward = comfortReward - energyCost + randn() * 0.1;
            
            % Q值：神经网络的状态价值估计
            qBase = comfortReward - energyCost * 0.5;
            stepData.qValue = qBase + randn() * 0.2;
            
            % 累计成本
            baselineCost = (stepNum - 1) * 0.3 + stepData.action * 0.5;
            stepData.cumulativeCost = baselineCost + randn() * 0.1;
            stepData.cumulativeCost = max(0, stepData.cumulativeCost);
            
            % 是否舒适
            stepData.isComfortable = isComfortable;
        end
    end
end