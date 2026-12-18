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

## 持久化帧缓存

勾选 GPU 预处理后，在 **SSD cache folder** 填入本机 SSD 目录。留空可关闭。启动器读取本地 `.venv/cache-dir.txt` 第一行作为默认目录，也可以单独设置环境变量 `SLEAP_MOD_CACHE`。不要将缓存放进要发布的仓库或共享目录。

- 只处理普通媒体文件中用到的帧。原始图像按源文件路径、大小、修改时间、文件标识、解码设置和帧号复用。视频需保持可访问。替换视频时若保留了所有文件属性，请改用空缓存目录。
- 新增标注帧只补缺少的原图。同一帧的点位变化使对应 Centroid 样本或 Centered Instance 个体的固定预处理失效。缓存不存随机增强。涉及全部样本的缩放、裁剪、锚点或最大实例数等改变，可能需要重建整组预处理结果。
- **Resume checkpoint** 继续使用原来保存的训练和验证标注。要使用编辑后的项目，选 **Resume training (fine-tune)** 或重新训练，仍可复用同一缓存。
- 查看日志中的 `SSD frames complete` 和 `SSD prepared` 核对命中和新建数量。缓存使用未压缩的无损数组，启动时仍需装入内存。分块、负样本、非普通媒体等不支持的路径使用原有加载方式。
- 旧条目不自动删除。所有训练进程退出后，可手动清理缓存目录内的 `frames-v1`。下次按需重建。保留源视频、项目和模型目录。

## Batch Size 与混合精度测试

在 **Precision** 选择 FP32、BF16 mixed 或 FP16 mixed。默认使用 FP32。为避免低精度峰值检测漏检和 NumPy 类型转换失败，BF16 与 FP16 仅用于训练。两个阶段的验证都用 FP32。该选项作用于本次 GPU 训练，每次恢复时都要确认。严格续训沿用检查点的批大小。要修改批大小，请在新训练或微调任务的模型页调整 **Batch Size**。

在仓库根目录运行以下 PowerShell 命令，将示例路径改为实际位置。检查点所在目录还要保留原配置和两份数据划分。只使用可信来源的检查点。

```powershell
.\.venv\Scripts\python.exe -m sleap.training_benchmark `
  --checkpoint "模型目录\last.ckpt" --ssd-cache "缓存目录" `
  --cpu-limit 3 --batches 4 8 16 24 --samples 768 --repeats 3 `
  --output "新文件名.csv"
```

- 支持上述加速路径和 Adam。程序在 CUDA 0 上运行，读取检查点，在独立进程中更新临时模型，不写入训练目录。两种模型需分别测试。
- 每轮随机打乱组合顺序，各组合共用抽样顺序。每组先预热 5 步，再恢复起始权重和优化器。计时包括批预处理、模型训练步、反向传播和优化器更新。日志写入、验证、评估和保存时间均未计入。
- 在 `cache` 相同且 `status=ok` 的组内比较 `samples_per_s` 中位数与 `peak_allocated_mib` 峰值。`warmup_skips` 为预热跳步数，`skipped` 为计时期间跳步数。出现非有限损失、跳步或显存不足时不要采用该组结果。
- 吞吐量无法衡量精度。更大的批次会改变每轮的更新次数。确定正式参数前，请另用未参与训练的视频比较定位、关键点误差及头尾颠倒率。
