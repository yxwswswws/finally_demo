CustomerModel_OneClickScripts_v7 使用说明

1. 将 generateCustomerModel.m 和 runCustomerComparison.m 放到工程目录中。
   该目录应包含：
   - rlHouseHeatingSystem.slx
   - HeatControlDQNAgent.mat
   - temperatureMar21toApr15_2022.mat
   - hRLHeatingSystemResetFcn.m
   - hRLHeatingSystemValidateResetFcn.m

2. 在 MATLAB R2026a 中将 Current Folder 切换到该工程目录。

3. 先运行：
   generateCustomerModel

   生成：
   - rlHouseHeatingSystem_Original.slx
   - rlHouseHeatingSystem_MultiController.slx

4. 再运行：
   runCustomerComparison

   脚本会自动将 Controller Mode 设置为 1~5，并分别运行五种控制器：
   1 = DQN
   2 = PID
   3 = Rule
   4 = MPC
   5 = Basic Q-Learning

5. 结果保存到 Results_MultiController 文件夹。
   重点文件：
   - comparison_table.xlsx：指标对比表
   - summary_comparison.png：总能耗和舒适超限时间汇总对比图
   - room_temperature_overlay.png：5 种控制器室内温度曲线叠加图
   - total_cost_overlay.png：5 种控制器累计成本曲线叠加图

说明：
TotalCost 越小表示越省电。
ComfortViolationMinutes 越小表示室内温度越稳定地保持在舒适区间。


V7 更新：在新增 MATLAB Function 控制器前加入 Controller Obs ZOH 零阶保持模块，将 6 维观测输入离散化，修复 PID_Controller 继承连续采样时间导致的 persistent 变量报错。
