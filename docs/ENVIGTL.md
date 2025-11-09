# ENVI 重投影 GLT 任务详解 (Reproject GLT)

本文档详细说明 ENVI 的 "Reproject GLT" 任务, 用于将由 GLT(Geographic Lookup Table, 地理查找表)进行地理参考的影像重投影到标准地图坐标系, 并在重采样过程中尽量抑制弓形(bowtie)伪影。

## 概述
- 目的: 将未投影或通过 GLT 提供经纬度映射的影像, 重投影为标准地图信息, 以便进行显示、分析与发布。
- 典型数据: NPP VIIRS、MODIS、部分 Sentinel 数据等, 这些数据通常包含影像、经纬度和质量标志等多个波段或文件。
- 效果: 在重投影过程中, 可选择距离加权平均或最近邻等方法, 以兼顾影像质量与分类数据的一致性。

## 适用场景
- 原始数据为未投影栅格, 且附带经纬度栅格(Lat/Lon)。
- 需要将数据从轨道坐标或扫描坐标转换至地理坐标或极区投影坐标。
- 需要在重投影时利用质量标志过滤无效像元, 去除扫描带边缘的弓形伪影。

## 快速示例(IDL)
以下示例展示如何对一幅 NPP VIIRS LST EDR 影像进行地理参考并去除弓形伪影。

```idl
; 启动应用
e = ENVI()

; 打开 NPP VIIRS 原始未投影数据
VIIRSFile = 'GMTCO-VLSTO_npp_d20150226_t0452277_e0458081_b17263_c20150327102544074141_noaa_ops.h5'
Raster = e.OpenRaster(VIIRSFile)

; 波段说明
; Raster[0] = LST 波段
; Raster[1] = 纬度 Lat 波段
; Raster[2] = 经度 Lon 波段
; Raster[3] = 高程 Height 波段
; Raster[4] = 质量 Quality 波段

; 从 ENVITasks 目录获取重投影任务
Task = ENVITask('Reproject GLT')

; 设置输入属性
Task.INPUT_RASTER      = Raster[0]
Task.LATITUDE_RASTER   = Raster[1]
Task.LONGITUDE_RASTER  = Raster[2]
Task.QUALITY_RASTER    = Raster[4]
Task.QUALITY_FLAG      = 255  ; EDR 派生产品常用 255, 默认 2

; 执行任务
Task.Execute

; 将输出加入数据管理器
DataColl = e.Data
DataColl.Add, Task.OUTPUT_RASTER

; 显示结果
View  = e.GetView()
Layer = View.CreateLayer(Task.OUTPUT_RASTER)
```

提示: 某些版本文档可能显示任务名尾随空格, 实际以 `e.TaskCatalog` 中的名称为准。若报错找不到任务, 请打印 `e.TaskCatalog.Names` 确认任务名。

## 语法
```idl
Result = ENVITask('Reproject GLT')
```

## 输入属性(Get, Set)
- `INPUT_RASTER`(必需): 指定待重投影的源影像栅格。
- `LATITUDE_RASTER`(必需): 指定 GLT 影像的纬度栅格。
- `LONGITUDE_RASTER`(必需): 指定 GLT 影像的经度栅格。
- `QUALITY_RASTER`(必需): 指定 GLT 影像的质量标志栅格。
- `INTERPOLATION_METHOD`(可选): 插值方法。默认为距离加权平均, 可获得较少插值伪影的影像质量。若需保持类别型整数值不被改变(如分类值), 设置为 1 以使用最近邻插值。
- `POLAR`(可选): 布尔值。默认输出为 Geographic WGS-84。若影像覆盖极区, 将该属性设为 `true` 以使用 Polar Stereographic WGS-84 投影。
- `QUALITY_FLAG`(可选): 设置质量标志的阈值。默认为 2(用于重投影部分 NPP VIIRS 产品); 对于 EDR 派生的 NPP VIIRS 产品与 MODIS 产品, 常设为 255。
- `OUTPUT_RASTER_URI`(可选): 指定输出 ENVI 栅格的完整路径与文件名。如果不指定或设为 `!`, 将创建临时文件。

## 输出属性(Get only)
- `OUTPUT_RASTER`: ENVI 类型的输出栅格引用。可用于显示、导出或进一步分析。

## 继承方法(来自 ENVITask)
- `AddParameter`
- `Execute`
- `Parameter`
- `ParameterNames`
- `RemoveParameter`

## 继承属性(来自 ENVITask)
- `COMMUTE_ON_DOWNSAMPLE`
- `COMMUTE_ON_SUBSET`
- `DESCRIPTION`
- `DISPLAY_NAME`
- `NAME`
- `REVISION`
- `TAGS`

## 使用建议与最佳实践
- 波段配对: 确保 `INPUT_RASTER`、`LATITUDE_RASTER`、`LONGITUDE_RASTER` 与 `QUALITY_RASTER` 在空间维度上匹配, 否则可能导致重投影失败或结果异常。
- 插值选择: 连续型物理量(如 LST、反射率)优先使用距离加权平均; 离散型或分类数据请使用最近邻以保持原值不变。
- 质量标志: 合理设置 `QUALITY_FLAG` 并提供正确的 `QUALITY_RASTER` 能有效去除无效像元与弓形伪影。
- 极区数据: 对覆盖高纬度区域的影像, 将 `POLAR` 设为 `true` 可获得更合理的空间定位。
- 输出管理: 若需持久化输出, 请设置 `OUTPUT_RASTER_URI` 以避免临时文件在会话结束后被清理。

## 与 GLTGeoCorrection 的关系(版本说明)
- 在 ENVI 5.6+ 中, 还存在 `GLTGeoCorrection` 任务, 其典型用法为:
  - 输入: `input_raster`, `input_glt`(由经纬度数组构造的 `ENVIGLTRaster`), `output_coord_sys`, `resampling`。
  - 适用: 当经纬度数据以数组形式提供, 可先构造 GLT 栅格再进行校正与重投影。
- `Reproject GLT` 与 `GLTGeoCorrection` 的目的一致, 差异在于输入形式与属性命名。根据数据组织方式选择更便捷的任务名称。

## 常见问题与排错
- 任务名不匹配: 打印 `e.TaskCatalog.Names` 确认实际任务名是否为 `Reproject GLT` 或 `GLTGeoCorrection`。
- 维度不一致: 确保经纬度、质量与输入影像的维度一致, 否则会在执行时抛出错误或产生错位影像。
- 质量标志无效: 若设置 `QUALITY_FLAG` 不合理, 重投影后仍可能保留无效像元或伪影。根据产品说明选择 2 或 255。
- 极区影像失真: 覆盖极区但未设置 `POLAR=true` 时, 输出在高纬可能出现显著形变。
- 显示为空或黑屏: 检查 `OUTPUT_RASTER_URI` 是否为有效路径, 或确认输出栅格已被添加到 `e.Data` 并创建图层显示。

## 版本与参考
- 本说明参考官方示例与通用属性解释, 并结合 ENVI 5.6 与 IDL 8.8 的常见使用场景。
- 不同版本中任务名与属性可能存在细微差异, 请以 `e.TaskCatalog` 与实际产品文档为准。