classdef DQNHeatingVisualizerApp < handle
    % DQN+LSTM 房屋加热系统智能控制演示应用
    % 功能：实时展示 DQN Agent 的决策过程
    % 使用方法：app = DQNHeatingVisualizerApp();
    
    properties
        % GUI 窗口
        MainFigure
        
        % UI 控件 - 工具栏
        PlayButton
        PauseButton
        ResetButton
        SpeedSlider
        ProgressBar
        
        % UI 控件 - 状态显示
        StepLabel
        TimeLabel
        RoomTempLabel
        OutTempLabel
        TargetTempLabel
        ActionLabel
        ActionValueLabel
        RewardLabel
        QValueLabel
        ConfidenceLabel
        
        % 显示面板
        StatusPanel
        ChartsPanel
        MetricsPanel
        
        % 数据存储
        SimulationData        % 仿真数据
        CurrentStep = 1
        IsPlaying = false
        PlaySpeed = 1         % 1x, 2x, 4x
        
        % 管理器
        DataEngine
        VisManager
        UpdateTimer
        
        % 图表句柄
        TempAxes
        CostAxes
        ComfortAxes
    end
    
    methods
        function app = DQNHeatingVisualizerApp()
            % 初始化应用
            app.initializeGUI();
            app.initializeEngines();
            app.setupCallbacks();
        end
        
        function initializeGUI(app)
            % 创建主窗口
            app.MainFigure = figure('Name', 'DQN+LSTM 房屋加热系统智能控制演示', ...
                'NumberTitle', 'off', ...
                'Position', [100, 100, 1400, 800], ...
                'MenuBar', 'none', ...
                'ToolBar', 'none');
            
            % 创建工具栏
            app.createToolbar();
            
            % 创建左侧状态面板
            app.createStatusPanel();
            
            % 创建中间图表面板
            app.createChartsPanel();
            
            % 创建右侧指标面板
            app.createMetricsPanel();
        end
        
        function createToolbar(app)
            % 工具栏：控制按钮
            toolbar_panel = uipanel(app.MainFigure, ...
                'Position', [0, 0.95, 1, 0.05], ...
                'BorderType', 'none');
            
            % 启动按钮
            app.PlayButton = uicontrol(toolbar_panel, ...
                'Style', 'pushbutton', ...
                'String', '▶ 启动模拟', ...
                'Position', [10, 5, 100, 30], ...
                'Callback', @(src,evt) app.playSimulation());
            
            % 暂停按钮
            app.PauseButton = uicontrol(toolbar_panel, ...
                'Style', 'pushbutton', ...
                'String', '⏸ 暂停', ...
                'Position', [120, 5, 100, 30], ...
                'Callback', @(src,evt) app.pauseSimulation());
            
            % 重置按钮
            app.ResetButton = uicontrol(toolbar_panel, ...
                'Style', 'pushbutton', ...
                'String', '🔄 重置', ...
                'Position', [230, 5, 100, 30], ...
                'Callback', @(src,evt) app.resetSimulation());
            
            % 速度滑块
            uicontrol(toolbar_panel, 'Style', 'text', 'String', '播放速度:', ...
                'Position', [350, 10, 60, 20]);
            app.SpeedSlider = uicontrol(toolbar_panel, ...
                'Style', 'slider', ...
                'Min', 0.5, 'Max', 4, 'Value', 1, ...
                'Position', [410, 10, 100, 20], ...
                'Callback', @(src,evt) app.setPlaySpeed());
            
            % 进度条
            uicontrol(toolbar_panel, 'Style', 'text', 'String', '进度:', ...
                'Position', [520, 10, 40, 20]);
            app.ProgressBar = uicontrol(toolbar_panel, ...
                'Style', 'slider', ...
                'Min', 1, 'Max', 720, 'Value', 1, ...
                'Position', [560, 10, 200, 20], ...
                'Callback', @(src,evt) app.seekToStep());
        end
        
        function createStatusPanel(app)
            % 左侧：实时状态面板
            app.StatusPanel = uipanel(app.MainFigure, ...
                'Title', '📊 实时状态', ...
                'Position', [0.02, 0.15, 0.22, 0.78], ...
                'FontSize', 12, 'FontWeight', 'bold');
            
            % 显示元素
            y_pos = 0.9;
            gap = 0.08;
            
            % 当前步数
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', '时间步:', ...
                'HorizontalAlignment', 'left', 'Position', [10, y_pos*400, 80, 20]);
            app.StepLabel = uicontrol(app.StatusPanel, 'Style', 'text', ...
                'String', '1 / 720', 'FontSize', 11, 'FontWeight', 'bold', ...
                'Position', [100, y_pos*400, 80, 20]);
            
            % 当前时间
            y_pos = y_pos - gap;
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', '模拟时间:', ...
                'HorizontalAlignment', 'left', 'Position', [10, y_pos*400, 80, 20]);
            app.TimeLabel = uicontrol(app.StatusPanel, 'Style', 'text', ...
                'String', '00:00', 'FontSize', 11, 'FontWeight', 'bold', ...
                'Position', [100, y_pos*400, 80, 20]);
            
            % 室内温度
            y_pos = y_pos - gap;
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', '室内温度:', ...
                'HorizontalAlignment', 'left', 'Position', [10, y_pos*400, 80, 20]);
            app.RoomTempLabel = uicontrol(app.StatusPanel, 'Style', 'text', ...
                'String', '20.0°C', 'FontSize', 11, 'FontWeight', 'bold', ...
                'ForegroundColor', [0, 0, 0.8], ...
                'Position', [100, y_pos*400, 80, 20]);
            
            % 室外温度
            y_pos = y_pos - gap;
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', '室外温度:', ...
                'HorizontalAlignment', 'left', 'Position', [10, y_pos*400, 80, 20]);
            app.OutTempLabel = uicontrol(app.StatusPanel, 'Style', 'text', ...
                'String', '5.0°C', 'FontSize', 11, 'FontWeight', 'bold', ...
                'ForegroundColor', [0.8, 0, 0], ...
                'Position', [100, y_pos*400, 80, 20]);
            
            % 目标温度
            y_pos = y_pos - gap;
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', '目标温度:', ...
                'HorizontalAlignment', 'left', 'Position', [10, y_pos*400, 80, 20]);
            app.TargetTempLabel = uicontrol(app.StatusPanel, 'Style', 'text', ...
                'String', '20.5°C', 'FontSize', 11, 'FontWeight', 'bold', ...
                'ForegroundColor', [0, 0.6, 0], ...
                'Position', [100, y_pos*400, 80, 20]);
            
            % 分隔线
            y_pos = y_pos - gap - 0.02;
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', ...
                '━━━━━━━━━━━━━━━━', 'Position', [10, y_pos*400-10, 180, 15]);
            
            % 智能体动作
            y_pos = y_pos - gap - 0.02;
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', '🤖 智能体决策:', ...
                'FontWeight', 'bold', 'Position', [10, y_pos*400, 180, 20]);
            
            % 动作
            y_pos = y_pos - gap;
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', '动作:', ...
                'HorizontalAlignment', 'left', 'Position', [10, y_pos*400, 50, 20]);
            app.ActionLabel = uicontrol(app.StatusPanel, 'Style', 'text', ...
                'String', '🔥 加热', 'FontSize', 10, 'FontWeight', 'bold', ...
                'ForegroundColor', [0.8, 0.2, 0], ...
                'Position', [70, y_pos*400, 100, 20]);
            
            % 动作值 (0/1)
            y_pos = y_pos - gap;
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', '动作值:', ...
                'HorizontalAlignment', 'left', 'Position', [10, y_pos*400, 50, 20]);
            app.ActionValueLabel = uicontrol(app.StatusPanel, 'Style', 'text', ...
                'String', '1.0', 'FontSize', 10, 'FontWeight', 'bold', ...
                'Position', [70, y_pos*400, 100, 20]);
            
            % 奖励
            y_pos = y_pos - gap;
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', '奖励:', ...
                'HorizontalAlignment', 'left', 'Position', [10, y_pos*400, 50, 20]);
            app.RewardLabel = uicontrol(app.StatusPanel, 'Style', 'text', ...
                'String', '+0.85', 'FontSize', 10, 'FontWeight', 'bold', ...
                'ForegroundColor', [0, 0.6, 0], ...
                'Position', [70, y_pos*400, 100, 20]);
            
            % Q值
            y_pos = y_pos - gap;
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', 'Q值:', ...
                'HorizontalAlignment', 'left', 'Position', [10, y_pos*400, 50, 20]);
            app.QValueLabel = uicontrol(app.StatusPanel, 'Style', 'text', ...
                'String', '1.23', 'FontSize', 10, 'FontWeight', 'bold', ...
                'Position', [70, y_pos*400, 100, 20]);
            
            % 置信度
            y_pos = y_pos - gap;
            uicontrol(app.StatusPanel, 'Style', 'text', 'String', '置信度:', ...
                'HorizontalAlignment', 'left', 'Position', [10, y_pos*400, 50, 20]);
            app.ConfidenceLabel = uicontrol(app.StatusPanel, 'Style', 'text', ...
                'String', '92%', 'FontSize', 10, 'FontWeight', 'bold', ...
                'ForegroundColor', [0, 0.5, 0.8], ...
                'Position', [70, y_pos*400, 100, 20]);
        end
        
        function createChartsPanel(app)
            % 中间：实时图表面板
            app.ChartsPanel = uipanel(app.MainFigure, ...
                'Title', '📈 实时图表', ...
                'Position', [0.25, 0.15, 0.7, 0.78], ...
                'FontSize', 12, 'FontWeight', 'bold');
            
            % 创建 3 个子图
            % 1. 温度曲线
            app.TempAxes = axes(app.ChartsPanel, ...
                'Position', [0.05, 0.55, 0.9, 0.4]);
            title(app.TempAxes, '室内外温度变化');
            xlabel(app.TempAxes, '时间 (分钟)');
            ylabel(app.TempAxes, '温度 (°C)');
            grid(app.TempAxes, 'on');
            legend(app.TempAxes, {'室内温度', '室外温度', '舒适区间'}, 'Location', 'best');
            
            % 2. 累计能耗
            app.CostAxes = axes(app.ChartsPanel, ...
                'Position', [0.05, 0.28, 0.43, 0.22]);
            title(app.CostAxes, '累计能耗成本');
            xlabel(app.CostAxes, '时间 (分钟)');
            ylabel(app.CostAxes, '能耗 (元)');
            grid(app.CostAxes, 'on');
            
            % 3. 舒适度指示
            app.ComfortAxes = axes(app.ChartsPanel, ...
                'Position', [0.52, 0.28, 0.43, 0.22]);
            title(app.ComfortAxes, '舒适度指示');
            xlabel(app.ComfortAxes, '时间 (分钟)');
            ylabel(app.ComfortAxes, '是否舒适');
            grid(app.ComfortAxes, 'on');
        end
        
        function createMetricsPanel(app)
            % 右侧：统计指标面板
            app.MetricsPanel = uipanel(app.MainFigure, ...
                'Title', '📋 统计指标', ...
                'Position', [0.97, 0.15, 0.02, 0.78], ...
                'FontSize', 12, 'FontWeight', 'bold');
        end
        
        function initializeEngines(app)
            % 初始化数据引擎
            app.DataEngine = SimulationDataEngine();
            
            % 加载预训练 DQN Agent
            try
                load('HeatControlDQNAgent.mat', 'agent');
                app.DataEngine.setAgent(agent);
                fprintf('✓ DQN Agent 已加载\n');
            catch
                fprintf('⚠ 未找到 DQN Agent，将使用演示数据\n');
            end
            
            % 加载温度数据
            try
                load('temperatureMar21toApr15_2022.mat', 'temperatureData');
                app.DataEngine.setTemperatureData(temperatureData);
                fprintf('✓ 温度数据已加载\n');
            catch
                fprintf('⚠ 未找到温度数据，将使用模拟数据\n');
            end
            
            % 初始化可视化管理器
            app.VisManager = VisualizationManager(app);
        end
        
        function setupCallbacks(app)
            % 设置定时器用于实时更新
            app.UpdateTimer = timer('ExecutionMode', 'fixedRate', ...
                'Period', 0.1, ...
                'TimerFcn', @(src,evt) app.updateDisplay());
            
            set(app.MainFigure, 'CloseRequestFcn', @(src,evt) app.closeApp());
        end
        
        function playSimulation(app)
            % 启动模拟
            app.IsPlaying = true;
            start(app.UpdateTimer);
        end
        
        function pauseSimulation(app)
            % 暂停模拟
            app.IsPlaying = false;
            stop(app.UpdateTimer);
        end
        
        function resetSimulation(app)
            % 重置模拟
            app.CurrentStep = 1;
            app.updateDisplay();
        end
        
        function setPlaySpeed(app)
            % 设置播放速度
            app.PlaySpeed = get(app.SpeedSlider, 'Value');
        end
        
        function seekToStep(app)
            % 跳转到指定步数
            app.CurrentStep = round(get(app.ProgressBar, 'Value'));
            app.updateDisplay();
        end
        
        function updateDisplay(app)
            % 更新显示
            if app.IsPlaying
                app.CurrentStep = app.CurrentStep + app.PlaySpeed;
                if app.CurrentStep > 720
                    app.CurrentStep = 720;
                    app.pauseSimulation();
                end
            end
            
            % 从数据引擎获取当前步的数据
            stepData = app.DataEngine.getStepData(app.CurrentStep);
            
            % 更新所有 UI 控件
            app.VisManager.updateAllVisuals(stepData, app.CurrentStep);
            
            % 更新进度条
            set(app.ProgressBar, 'Value', app.CurrentStep);
        end
        
        function closeApp(app)
            % 关闭应用
            try
                stop(app.UpdateTimer);
                delete(app.UpdateTimer);
            catch
            end
            delete(app.MainFigure);
        end
    end
end