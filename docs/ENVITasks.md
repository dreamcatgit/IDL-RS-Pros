# ENVI 任务处理（ENVITasks）

本文将原先分散的 ENVITasks 主题合并为单一文档，覆盖：任务发现、输入定义、属性校验、运行方式、输出与导出、显示与数据管理，并提供快速开始示例。

## 概述
- ENVI 提供大量可即用的数据处理任务（分类、辐射定标、RPC 纠正、影像变换等）。
- 可在脚本中调用，也可通过交互式的 Run Task / Run GSF Task 工具运行。
- 典型步骤：发现任务 → 定义输入属性 → 校验 → 执行 → 产出与显示。

## 快速开始
```idl
; 启动 ENVI
e = ENVI()

; 打印可用任务名
PRINT, e.Task_Names

; 创建任务实例
Task = ENVITask('ISODATAClassification')

; 打印任务以查看属性说明
PRINT, Task
```

## 发现可用的任务
```idl
; 启动 ENVI
IDL> e = ENVI()

; 打印可用任务名称
ENVI> e.Task_Names
```

使用返回的任务名字符串创建任务实例：
```idl
ENVI> Task = ENVITask('ISODATAClassification')
```

打印任务对象可查看任务说明与属性定义：
```idl
ENVI> Task
```
示例输出（节选）：
```
ENVIISODATACLASSIFICATIONTASK <600185>

NAME = 'ISODATAClassification'
DISPLAY_NAME = 'ISODATA Classification'
DESCRIPTION = '该任务在不需要训练样本的情况下，基于统计对像元进行聚类。'
...
```

查询属性名列表与单个属性对象：
```idl
ENVI> Task.ParameterNames()
ENVI> Parameter = Task.Parameter('Iterations')
```

## 定义输入属性与数据
- 属性（参数）用于告知任务如何处理输入数据。
- 获取属性列表：`Task.ParameterNames()`。
- 获取单个属性：`Task.Parameter('Iterations')`。
- 仅 `VALUE` 字段可设置，其余字段为说明与约束。

大多数任务需要以下之一：
- `INPUT_RASTER`：影像栅格对象（`ENVIRaster`）。
- `INPUT_VECTOR`：矢量对象（`ENVIVector`）。

示例：
```idl
; 启动应用
e = ENVI()

; 打开输入文件
File = Filepath('qb_boulder_msi', Subdir=['data'], Root_Dir=e.Root_Dir)
Raster = e.OpenRaster(File)

; 获取任务
Task = ENVITask('ISODATAClassification')

; 定义输入
Task.INPUT_RASTER = Raster
```

### 影像空间子集
如需处理影像的空间子集，请在运行任务前创建子集：
```idl
Subset = ENVISubsetRaster(Raster, Sub_Rect=[600,200,799,399])
Task = ENVITask('ISODATAClassification')
Task.INPUT_RASTER = Subset
```

说明：监督分类任务通常需要遍布整个影像的训练区域，不建议先裁剪：
- `ENVIMahalanobisClassificationTask`
- `ENVIMaximumLikelihoodClassificationTask`
- `ENVIMinimumDistanceClassificationTask`
- `ENVISpectralAngleMapperClassificationTask`

## 校验任务属性
- 当你为任务设置属性时，ENVI 会立即校验该属性是否有效。
- 若属性设置在脚本中，错误会在执行脚本时抛出，任务不会运行。

示例：错误的输入栅格
```idl
ENVI> Task.INPUT_RASTER = WrongRaster

% Variable is undefined: <No name>.
% Execution halted at: $MAIN$
```

建议：
- 逐步设置属性并在关键步骤打印对象（`PRINT, Task`）查看当前值与约束。
- 对必需属性（`REQUIRED=1`）优先设置；对可选属性（`REQUIRED=0`）依需求调整或使用默认值。
- 使用 `Task.ParameterNames()` 快速确认需要设置的属性名。

## 运行任务
本节介绍在 ENVI/IDL 脚本中运行任务的两种常见方式：分步设置与一行执行。

### 分步设置再执行
```idl
; 启动应用
e = ENVI()

; 打开输入
eFile  = Filepath('qb_boulder_msi', Subdir=['data'], Root_Dir=e.Root_Dir)
Raster = e.OpenRaster(eFile)

; 获取任务
Task = ENVITask('ISODATAClassification')

; 定义输入与参数
Task.INPUT_RASTER = Raster
Task.ITERATIONS   = 6

; 运行任务
Task.Execute
```

### 一行执行（过程式风格）
```idl
Task.Execute, INPUT_RASTER=Raster, ITERATIONS=6
```

说明：
- 若使用默认值，可不设置对应属性（如 `ITERATIONS` 默认 10）。
- `Execute` 前确保所有必需属性已赋值；否则任务不会运行。

## 创建输出（输出与导出）
本节介绍两种常见的输出方式：直接通过任务的输出属性保存，或使用导出任务保存为 ENVI 格式。

### 方式一：设置 OUTPUT_RASTER_URI
- 将任务输出写入磁盘：设置 `OUTPUT_RASTER_URI` 为完整路径与文件名。
- 若不设置或设为 `!`，任务会生成临时文件（会话结束后删除）。

示例：
```idl
; 启动 ENVI
e = ENVI()

; 打开输入
File   = Filepath('qb_boulder_msi', Subdir=['data'], Root_Dir=e.Root_Dir)
Raster = e.OpenRaster(File)

; 获取并设置任务
Task = ENVITask('DirectionalFilter')
Task.INPUT_RASTER      = Raster
Task.KERNEL_SIZE       = [3,5]
Task.ANGLE             = 25.0
Task.OUTPUT_RASTER_URI = e.GetTemporaryFilename()

; 执行
Task.Execute

; 会话中获取输出栅格对象
Task.OUTPUT_RASTER
```

### 方式二：使用导出任务保存为 ENVI 格式
```idl
; 启动 ENVI
e = ENVI()

; 打开输入
File   = Filepath('qb_boulder_msi', Subdir=['data'], Root_Dir=e.Root_Dir)
Raster = e.OpenRaster(File)

; 处理
Task = ENVITask('DirectionalFilter')
Task.INPUT_RASTER      = Raster
Task.KERNEL_SIZE       = [3,5]
Task.ANGLE             = 25.0
Task.OUTPUT_RASTER_URI = e.GetTemporaryFilename()
Task.Execute

; 导出到 ENVI 格式
exportTask = ENVITask('ExportRasterToENVI')
exportTask.INPUT_RASTER = Task.OUTPUT_RASTER
exportTask.OUTPUT_URI   = e.GetTemporaryFilename()
exportTask.Execute
```

提示：
- 若希望输出在会话内可复用，将输出栅格通过 `e.Data.Add, Task.OUTPUT_RASTER` 加入数据管理器。
- 输出路径尽量使用完整绝对路径，避免相对路径或环境依赖。

## 显示结果与数据管理
在 ENVI 中显示任务输出，并将数据对象加入数据管理器以在会话内持久化。

### 显示任务输出
```idl
; 获取视图与创建图层
View  = e.GetView()
Layer = View.CreateLayer(Task.OUTPUT_RASTER)
```
你可以使用 `ENVIView` 的方法进行缩放、旋转、平移等操作。

### 添加到数据管理器
将输出对象添加到 `Data Manager`，使其在当前 ENVI 会话中持久化：
```idl
e.Data.Add, Task.OUTPUT_RASTER
```

说明：如果脚本运行 ENVI 的交互会话（但不关闭它），即使脚本结束，该对象仍可用。关闭 ENVI 时，数据管理器会关闭相关文件并清理对象引用。