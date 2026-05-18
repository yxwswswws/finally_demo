classdef VisualizationManager < handle
    % 可视化管理器：负责更新所有 UI 显示
    
    properties
        App
        HistoryLength = 100  % 图表显示最近 100 步
        TempHistory = []
        OutTempHistory = []
        CostHistory = []
        ComfortHistory = []
        TimeHistory = []
    end
    
    methods
        function vis = VisualizationManager(app)
            vis.App = app;
        end
        
        function updateAllVisuals(vis, stepData, currentStep)
            % 更新所有可视化元素
            
            % 1. 更新状态面板
            vis.updateStatusPanel(stepData, currentStep);
            
            % 2. 更新图表
            vis.updateCharts(stepData, currentStep);
        end
        
        function updateStatusPanel(vis, stepData, currentStep)
            % 更新左侧状态面板
            
            % 时间步
            set(vis.App.StepLabel, 'String', sprintf('%d / 720', currentStep));
            
            % 模拟时间
            hours = floor(stepData.time / 60);
            minutes = floor(mod(stepData.time, 60));
            set(vis.App.TimeLabel, 'String', sprintf('%02d:%02d', hours, minutes));
            
            % 室内温度
            set(vis.App.RoomTempLabel, 'String', sprintf('%.1f°C', stepData.roomTemp));
            
            % 室外温度
            set(vis.App.OutTempLabel, 'String', sprintf('%.1f°C', stepData.outsideTemp));
            
            % 目标温度
            set(vis.App.TargetTempLabel, 'String', sprintf('%.1f°C', stepData.targetTemp));
            
            % 动作
            if stepData.action == 1
                set(vis.App.ActionLabel, 'String', '🔥 加热', ...
                    'ForegroundColor', [0.8, 0.2, 0]);
            else
                set(vis.App.ActionLabel, 'String', '❄️ 待机', ...
                    'ForegroundColor', [0.2, 0.4, 0.8]);
            end
            
            % 动作值
            set(vis.App.ActionValueLabel, 'String', sprintf('%.1f', stepData.action));
            
            % 奖励
            rewardStr = sprintf('+%.2f', stepData.reward);
            if stepData.reward < 0
                rewardStr = sprintf('%.2f', stepData.reward);
                rewardColor = [0.8, 0, 0];
            else
                rewardColor = [0, 0.6, 0];
            end
            set(vis.App.RewardLabel, 'String', rewardStr, ...
                'ForegroundColor', rewardColor);
            
            % Q值
            set(vis.App.QValueLabel, 'String', sprintf('%.3f', stepData.qValue));
            
            % 置信度
            confidence = round(stepData.actionProb * 100);
            set(vis.App.ConfidenceLabel, 'String', sprintf('%d%%', confidence));
        end
        
        function updateCharts(vis, stepData, currentStep)
            % 更新图表
            
            % 累积历史数据
            vis.TimeHistory = [vis.TimeHistory; stepData.time];
            vis.TempHistory = [vis.TempHistory; stepData.roomTemp];
            vis.OutTempHistory = [vis.OutTempHistory; stepData.outsideTemp];
            vis.CostHistory = [vis.CostHistory; stepData.cumulativeCost];
            vis.ComfortHistory = [vis.ComfortHistory; stepData.isComfortable];
            
            % 只保留最近的历史数据
            if length(vis.TimeHistory) > vis.HistoryLength
                vis.TimeHistory(1) = [];
                vis.TempHistory(1) = [];
                vis.OutTempHistory(1) = [];
                vis.CostHistory(1) = [];
                vis.ComfortHistory(1) = [];
            end
            
            % 清空并重新绘制温度图
            cla(vis.App.TempAxes);
            hold(vis.App.TempAxes, 'on');
            plot(vis.App.TempAxes, vis.TimeHistory, vis.TempHistory, 'b-', 'LineWidth', 2);
            plot(vis.App.TempAxes, vis.TimeHistory, vis.OutTempHistory, 'r--', 'LineWidth', 1.5);
            yline(vis.App.TempAxes, 18, 'g--', 'LineWidth', 1);
            yline(vis.App.TempAxes, 23, 'g--', 'LineWidth', 1);
            patch(vis.App.TempAxes, [vis.TimeHistory(1), vis.TimeHistory(end), ...
                vis.TimeHistory(end), vis.TimeHistory(1)], [18, 18, 23, 23], ...
                'green', 'FaceAlpha', 0.1, 'EdgeColor', 'none');
            hold(vis.App.TempAxes, 'off');
            title(vis.App.TempAxes, '室内外温度变化');
            xlabel(vis.App.TempAxes, '时间 (分钟)');
            ylabel(vis.App.TempAxes, '温度 (°C)');
            grid(vis.App.TempAxes, 'on');
            legend(vis.App.TempAxes, {'室内温度', '室外温度', '舒适下限', '舒适上限'}, 'Location', 'best');
            
            % 清空并重新绘制能耗图
            cla(vis.App.CostAxes);
            plot(vis.App.CostAxes, vis.TimeHistory, vis.CostHistory, 'Color', [1, 0.5, 0], 'LineWidth', 2);
            title(vis.App.CostAxes, '累计能耗成本');
            xlabel(vis.App.CostAxes, '时间 (分钟)');
            ylabel(vis.App.CostAxes, '成本 (元)');
            grid(vis.App.CostAxes, 'on');
            
            % 清空并重新绘制舒适度图
            cla(vis.App.ComfortAxes);
            comfortColors = repmat([0, 1, 0], length(vis.ComfortHistory), 1);
            comfortColors(~vis.ComfortHistory, :) = repmat([1, 0, 0], sum(~vis.ComfortHistory), 1);
            bar(vis.App.ComfortAxes, vis.TimeHistory, vis.ComfortHistory, 'BarWidth', 0.8);
            title(vis.App.ComfortAxes, '舒适度指示');
            xlabel(vis.App.ComfortAxes, '时间 (分钟)');
            ylabel(vis.App.ComfortAxes, '舒适度');
            set(vis.App.ComfortAxes, 'YLim', [-0.1, 1.1]);
            grid(vis.App.ComfortAxes, 'on');
        end
    end
end