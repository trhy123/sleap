# SLEAP-MOD 单卡训练

这个开发分支基于 SLEAP 1.6.6。已测试的组合是 Windows、Python 3.12、sleap-nn 0.3.4、sleap-io 0.9.3 和 PyTorch 2.11.0+cu128。训练加速依赖 sleap-nn 0.3.4 的数据集接口。升级后端前请重新验证。

## 启动与训练

1. 在仓库根目录的 `.venv` 中安装 CUDA 版依赖，并用该环境的 Python 以可编辑方式安装当前仓库。已经部署好环境的电脑可以直接双击 `SLEAP-MOD.bat`，保留启动终端。偏好设置在用户目录的 `.sleap-mod` 下。
2. 打开标注项目，在 Training Configuration 中选 **multi-animal top-down**。分别设置 Centroid 和 Centered Instance。若希望输出到另一块硬盘，在 **Runs Folder** 填入那个磁盘的绝对路径。
3. 在 **Performance** 中勾选 **GPU preprocessing + automatic VRAM cache**。这会选择进程可见的 CUDA 0，固定设备数量为 1、内存缓存、零个 DataLoader 子进程，同时勾选 Best Model 和 Latest Model。取消勾选后这些设置可再次编辑。
4. **CPU limit** 限制每个训练进程及其继承亲和性的子进程可以使用的逻辑处理器。Windows 启动器默认选 3，0 表示不额外限制。该设置不控制其他应用、图形界面或单独启动的推理任务。
5. 单击 **Run**。先训练 Centroid，再训练 Centered Instance。每个阶段有独立的输出目录。使用 MOD 训练选项时，打开各目录下的 `mod-training.log`，查看 `Training CPU affinity`、`Training on cuda:0` 和 `GPU preprocessing enabled`。

## 取消与续训

- **Cancel Training** 终止当前任务，后续阶段和自动推理不会启动。已写完的检查点保留。首个检查点生成前取消无法恢复，当轮尚未保存的进度也会丢失。
- 选择原模型目录的 `training_config.yaml`，点击 **Resume checkpoint**。优先使用同目录的 `last.ckpt`，没有时使用 `best.ckpt`。保留原来的 `labels_gt.train.*.slp`、`labels_gt.val.*.slp` 及源视频。仅使用来源可信的检查点。
- 此模式恢复保存的模型、优化器、调度器、训练步数及训练/验证划分。**Epochs** 是新的总轮数，必须大于保存的轮数。原始模型、增强和优化配置沿用旧任务，新项目改动的标注不会自动合入。新结果写入新目录，同名时追加数字后缀。
- **Resume training (fine-tune)** 用已有权重重新开始优化。需要使用新标注时可以选它。第一阶段已经完成时，可以为它选 **Reuse model (don't retrain)**，只训练或恢复第二阶段。

## 加速范围与回退

这些开关作用于 GUI 的 Run 流程。导出的标准 SLEAP 训练配置和发行版不包含 MOD 的运行时加速逻辑。

- 训练子进程在本进程内替换数据加载函数，沿用原版模型、损失、验证、评估与检查点格式。首次读视频、解码、固定缩放、扩边裁剪、采样几何参数和关键点坐标变换仍会使用 CPU。
- 支持普通 Centroid 和 Centered Instance 的固定尺寸输入，支持无增强或旋转、缩放。批量图像变换和置信热图生成在 GPU 上进行。Centered Instance 先保留放大的裁剪框，旋转后再裁回目标大小。GPU 和 Skia 的图像插值存在舍入和边缘差异。
- 预留模型和批次空间后，缓存放不下会改用系统内存，按批送到 GPU。预处理发生显存不足时会尝试释放显存缓存并重试一次。此机制无法保证模型本身或大批次一定放得下。必要时降低 Batch Size。
- 系统内存不足以额外缓存、尺寸不一致、负样本、分块、其他增强或其他模型采用原版预处理。以日志为准。不会静默关闭指定的增强。
- 保持 CUDA 可用后，可在根目录运行 `.venv\Scripts\python.exe -m pytest tests/gui/learning` 验证训练界面。新增的回归测试位于 `tests/gui/learning/test_mod_training.py`。
