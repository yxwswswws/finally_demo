House Heating 多控制器模型交付说明

一、生成结果
运行 generateCustomerModel.m 后会自动加载必要工作区变量，并生成两个模型：
1. rlHouseHeatingSystem_Original.slx：原始 DQN 模型备份，不做任何改动。
2. rlHouseHeatingSystem_MultiController.slx：客户要求的多控制器切换模型。

二、改造范围
只修改 Smart Thermostat 子系统。
不改动原模型热力结构、温度数据、reset 函数和原有 DQN Agent 模块。

三、新增控制器
在 Smart Thermostat 内新增 4 个 MATLAB Function 模块：
1. PID_Controller
2. Rule_Controller
3. MPC_Controller
4. Basic_Q_Learning_Controller
5. Controller Obs ZOH：将 6 维观测信号离散化后供新增控制器使用，避免 MATLAB Function 继承连续采样时间。

四、切换方式
Smart Thermostat 内新增 Controller Mode 常量和 Controller Switch 多端口开关。
Controller Mode 档位说明：
1 = 原有 DQN
2 = PID
3 = 规则控制
4 = 简化 MPC
5 = 基础 Q-Learning

五、运行方式
打开 rlHouseHeatingSystem_MultiController.slx，进入 Smart Thermostat，
双击 Controller Mode，将值改为 1~5，然后运行仿真。
也可以配合 runCustomerComparison.m 批量比较 5 种控制器。

六、验证建议
先比较 rlHouseHeatingSystem_Original.slx 与 rlHouseHeatingSystem_MultiController.slx 在 Controller Mode=1 时的结果。
若两者结果接近，说明改造没有破坏原 DQN 控制逻辑。
