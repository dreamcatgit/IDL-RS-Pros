# ENVIReprojectGLTTask（GLT 重投影任务）

本页基于临时资料整理为中文说明，介绍 ENVI 的 `ReprojectGLT` 任务：用于将通过 GLT（Geographic Lookup Table，地理查找表）进行地理参照的影像重投影到标准地图坐标。

## 概述
- 该任务以源影像像元的 GLT 信息（纬度、经度、质量标志等）为依据，在目标坐标系上建立规则的输出网格，并将源像元定位到输出网格。
- 对于未能找到有效源像元的位置，可使用最近邻或距离加权的插值填充。

## 语法
```idl
Result = ENVITask('ReprojectGLT')
```

## 输入属性（Get/Set）
- `INPUT_RASTER`（必需）：待重投影的源栅格（例如科学变量栅格）。
- `LATITUDE_RASTER`（必需）：GLT 的纬度栅格对象（每像元对应纬度）。
- `LONGITUDE_RASTER`（必需）：GLT 的经度栅格对象（每像元对应经度）。
- `QUALITY_RASTER`（必需）：GLT 的质量标志栅格对象（标记有效与无效像元）。
- `INTERPOLATION_METHOD`（可选）：插值方式，默认距离加权平均以减少可见伪影。
  - 在部分版本中使用数值：设置为 `1` 表示最近邻；默认为距离加权。
  - 在部分版本中使用字符串：`'Nearest Neighbor'`（最近邻）、`'Distance Weighted'`（距离加权）。
- `POLAR`（可选）：若数据覆盖极区，设为 `TRUE` 以使用 WGS‑84 极射投影；默认输出为 WGS‑84 地理坐标。
- `QUALITY_FLAG`（可选）：要设置在质量标志栅格上的值。默认值为 `2`（用于某些 NPP VIIRS 产品）。VIIRS EDR 派生产品与 MODIS 产品通常使用 `255`。
- `OUTPUT_RASTER_URI`（可选）：输出栅格的完整路径（文件名+路径）。若不设置或设为 `!`，则生成会话临时文件。

## 输出属性（Get only）
- `OUTPUT_RASTER`：重投影后的 ENVI 栅格对象引用。

## 方法（继承自 ENVITask）
- `AddParameter`
- `Execute`
- `Parameter`
- `ParameterNames`
- `RemoveParameter`

## 其它属性（继承自 ENVITask）
- `COMMUTE_ON_DOWNSAMPLE`、`COMMUTE_ON_SUBSET`、`DESCRIPTION`、`DISPLAY_NAME`、`NAME`、`REVISION`、`TAGS`

## 示例（来自临时资料，VIIRS LST EDR）
```idl
; 启动应用
e = ENVI()

; 打开一个 NPP VIIRS 的未投影影像（示例文件名）
VIIRSFile = 'GMTCO-VLSTO_npp_d20150226_t0452277_e0458081_b17263_c20150327102544074141_noaa_ops.h5'
Raster = e.OpenRaster(VIIRSFile)

; 假设各波段按如下顺序：
; Raster[0] = LST（地表温度）
; Raster[1] = Latitude（纬度栅格）
; Raster[2] = Longitude（经度栅格）
; Raster[3] = Height（高程）
; Raster[4] = Quality（质量标志）

; 获取任务
task = ENVITask('ReprojectGLT')

; 定义输入
task.INPUT_RASTER     = Raster[0]
task.LATITUDE_RASTER  = Raster[1]
task.LONGITUDE_RASTER = Raster[2]
task.QUALITY_RASTER   = Raster[4]

; 设置质量标志（VIIRS/部分 MODIS 常用 255）
task.QUALITY_FLAG = 255

; 可选：设置插值方式（按版本兼容选择其一）
; 数值方式：
; task.INTERPOLATION_METHOD = 1  ; 最近邻插值
; 字符串方式：
; task.INTERPOLATION_METHOD = 'Nearest Neighbor'

; 运行任务
task.Execute

; 将输出加入数据管理器以便在会话中复用
e.Data.Add, task.OUTPUT_RASTER

; 显示结果
view  = e.GetView()
layer = view.CreateLayer(task.OUTPUT_RASTER)
```

## 使用提示与最佳实践
- 尺寸一致性：`LATITUDE_RASTER`、`LONGITUDE_RASTER`、`QUALITY_RASTER` 的维度应与 `INPUT_RASTER` 的源维度一致（同一像元网格）。
- 插值选择：分类或整数值数据建议使用最近邻；连续型实数数据（如反射率、温度）默认的距离加权通常伪影更少。
- 版本兼容：部分 ENVI 版本对 `INTERPOLATION_METHOD` 使用数值枚举（`1`=最近邻）；另一些版本接受字符串（如 `'Nearest Neighbor'`）。选择与你当前版本匹配的形式。
- 输出文件：若需持久化输出，建议设置 `OUTPUT_RASTER_URI` 为完整绝对路径。若留空或为 `!`，任务会创建临时文件。
- 质量标志：将 `QUALITY_FLAG` 设置为与你的数据产品规范匹配的值（例如 VIIRS EDR 常用 `255`），以屏蔽无效像元。
- 会话复用：通过 `e.Data.Add, task.OUTPUT_RASTER` 将输出对象加入数据管理器，使其在当前 ENVI 会话内可复用。

## 常见问题
- 报错提示与停止：若插值方法类型不符合、路径不规范、或尺寸不一致，可能出现执行中断。请检查：
  - `INTERPOLATION_METHOD` 的取值类型是否与当前 ENVI 版本一致。
  - 输出路径是否为合法绝对路径，且目录已存在。
  - GLT 的纬度、经度、质量栅格与输入栅格的维度是否一致。
- 临时文件：不设置 `OUTPUT_RASTER_URI` 时会生成临时文件，脚本结束或会话关闭后会被清理。

## 参考
- ENVI Task Catalog：`ReprojectGLT`
- 相关任务：`RasterToGeotiff`（导出地理 TIFF）、`ReprojectRaster`（常规栅格重投影）