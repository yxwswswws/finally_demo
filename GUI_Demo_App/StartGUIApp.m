%% DQN+LSTM 房屋加热系统智能控制演示 - 启动脚本
% 
% 功能：初始化应用环境并启动 GUI
% 用法：直接运行此脚本或在命令行调用 StartGUIApp
%

clear; clc; close all;

fprintf('\n');
fprintf('═══════════════════════════════════════════════════════════\n');
fprintf('   DQN+LSTM 房屋加热系统智能控制演示应用\n');
fprintf('═══════════════════════════════════════════════════════════\n');
fprintf('\n');

% 检查必要文件
fprintf('正在检查必要文件...\n');
fprintf('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n');

requiredFiles = {
    'DQNHeatingVisualizerApp.m'
    'SimulationDataEngine.m'
    'VisualizationManager.m'
};

missingFiles = {};
for k = 1:numel(requiredFiles)
    if ~isfile(requiredFiles{k})
        missingFiles{end+1} = requiredFiles{k};
        fprintf('✗ %s - 未找到\n', requiredFiles{k});
    else
        fprintf('✓ %s - 已找到\n', requiredFiles{k});
    end
end

if ~isempty(missingFiles)
    fprintf('\n⚠️  错误：缺少必要文件！\n');
    fprintf('请确保以下文件在当前目录:\n');
    for k = 1:numel(missingFiles)
        fprintf('  - %s\n', missingFiles{k});
    end
    return;
end

fprintf('\n✓ 所有必要文件已就位\n');

% 检查可选文件
fprintf('\n正在检查可选数据文件...\n');
fprintf('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n');

optionalFiles = {
    'HeatControlDQNAgent.mat'
    'temperatureMar21toApr15_2022.mat'
};

for k = 1:numel(optionalFiles)
    if ~isfile(optionalFiles{k})
        fprintf('⚠️  %s - 未找到 (将使用模拟数据)\n', optionalFiles{k});
    else
        fprintf('✓ %s - 已加载\n', optionalFiles{k});
    end
end

% 创建应用
fprintf('\n正在启动应用...\n');
fprintf('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n');

try
    app = DQNHeatingVisualizerApp();
    fprintf('\n✅ 应用已成功启动！\n');
fprintf('\n');
fprintf('═══════════════════════════════════════════════════════════\n');
fprintf('使用说明\n');
fprintf('═══════════════════════════════════════════════════════════\n');
fprintf('\n');
fprintf('【主要功能】\n');
fprintf('  ▶ 启动模拟  - 开始演示 DQN 决策过程\n');
fprintf('  ⏸ 暂停     - 暂停当前演示\n');
fprintf('  🔄 重置    - 回到第 1 步\n');
fprintf('\n');
fprintf('【播放控制】\n');
fprintf('  - 播放速度滑块：从 0.5x（慢）到 4.0x（快）\n');
fprintf('  - 进度条：拖拽快速跳转到任意时刻\n');
fprintf('\n');
fprintf('【左侧显示内容】\n');
fprintf('  - 时间步和模拟时刻\n');
fprintf('  - 室内/室外/目标温度\n');
fprintf('  - 智能体的动作、奖励、Q值、置信度\n');
fprintf('\n');
fprintf('【中央显示内容】\n');
fprintf('  - 温度变化曲线（带舒适区间阴影）\n');
fprintf('  - 累计能耗成本曲线\n');
fprintf('  - 舒适度指示（绿/红条）\n');
fprintf('\n');
fprintf('【建议用法】\n');
fprintf('  1. 学习模式：速度 0.5x，观察左侧数据变化\n');
fprintf('  2. 演示模式：速度 4.0x，关注中央图表\n');
fprintf('  3. 诊断模式：使用进度条跳转到关键时刻\n');
fprintf('\n');
fprintf('═══════════════════════════════════════════════════════════\n');
fprintf('\n');
    
catch ME
    fprintf('\n❌ 应用启动失败！\n');
    fprintf('\n错误信息：\n');
    fprintf('%s\n', ME.message);
    fprintf('\n请检查：\n');
    fprintf('  1. 所有 .m 文件是否在当前目录\n');
    fprintf('  2. 文件是否被正确保存\n');
    fprintf('  3. MATLAB 工作区是否被正确清空\n');
end