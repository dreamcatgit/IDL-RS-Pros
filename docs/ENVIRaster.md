# ENVIRaster（栅格对象）

本文基于临时资料整理为中文说明，介绍如何在 ENVI/IDL 中使用 `ENVIRaster` 创建、保存和显示栅格对象，并总结关键字、属性、方法与示例。

## 概述
- `ENVIRaster` 表示一个栅格影像对象，可读取现有数据或从内存数组创建新栅格。
- 可设置输出文件 `URI` 以持久化保存，也可在 ENVI 会话中以临时文件形式使用。
- 支持设置元数据、金字塔（金字塔文件）、数据忽略值等显示/处理相关属性。

## 语法
```idl
Result = ENVIRaster([, Data] [, Keywords=value] [, Properties=value])
```

## 返回值
- 返回一个 `ENVIRaster` 对象引用。

## 参数
- `Data`：二维或三维数组。
  - 若为三维数组，需使用 `INTERLEAVE` 指定数据交错方式。
  - 若提供 `Data` 参数，则 `NBANDS/NCOLUMNS/NROWS/DATA_TYPE` 将从数据或继承对象中推断。
  - 不支持复数（complex）数据类型。
  - 若不提供 `Data`：将创建空对象，必须指定 `INHERITS_FROM`，或显式设置 `NBANDS/NCOLUMNS/NROWS/DATA_TYPE`，随后用 `SetData/SetTile` 写入数据。

## 关键字（部分）
- `URI`：输出文件的完整路径。若未设置将创建临时文件。
- `INHERITS_FROM`：从指定的 `ENVIRaster` 继承数据类型、交错、波段数、列数、行数与元数据等（显式设置的属性优先生效）。
- `INTERLEAVE`：交错方式，字符串（不区分大小写）：
  - `bil`：按行交错，数组维度 `[ncolumns, nbands, nrows]`
  - `bip`：按像元交错，数组维度 `[nbands, ncolumns, nrows]`
  - `bsq`：按波段顺序存储，数组维度 `[ncolumns, nrows, nbands]`
- `DATA_IGNORE_VALUE`：设置一个像元值，在显示时忽略该值。
- `ERROR`：返回错误信息的命名变量。若未设置则抛错并可使用 `CATCH` 捕获。

## 方法（节选）
- `GetData`、`SetData`、`SetTile`
- `Save`、`Export`
- `CreatePyramid`、`CreateTileIterator`
- `Close`、`Hydrate`、`Dehydrate`、`WriteMetadata`

## 属性（节选）
- `DATA_TYPE (Init, Get)`：数据类型（字符串或整数）。
  - `byte=1`、`float=4`、`double=5`、`int=2`、`long=3`、`uint=12`、`ulong=13`。
- `INTERLEAVE (Init, Get)`：交错方式，见上文。
- `NBANDS/NCOLUMNS/NROWS (Init, Get)`：波段数/列数/行数。
- `METADATA (Init, Get)`：`ENVIRasterMetadata` 引用，支持分类元数据等。
- `SPATIALREF (Init, Get)`：空间参考对象；
  - 若同时设置 `SPATIALREF` 与 `INHERITS_FROM`，以 `SPATIALREF` 为准。
- `AUXILIARY_SPATIALREF (Get)`：辅助空间参考（GLT/RPC/伪参考等），若无则为 `!NULL`。
- `COORD_SYS (Get)`：关联的 `ENVICoordSys`。
- `TIME (Init, Get)`：`ENVITime` 引用。
- `URI (Init, Get)`：文件路径字符串。
- `PYRAMID_EXISTS (Get)`：是否存在金字塔文件。
- `READ_ONLY (Get)`：是否只读；若为 0，可用 `SetData/Save`。

## 示例一：从原栅格读取并处理一个波段
```idl
; 启动应用
e = ENVI()

; 选择输入数据
file = FILEPATH('qb_boulder_msi', ROOT_DIR=e.ROOT_DIR, SUBDIRECTORY=['data'])
raster = e.OpenRaster(file)

; 打印对象属性
PRINT, raster

; 创建输出文件名（临时）
newFile = e.GetTemporaryFilename()

; 取第 0 波段并进行边缘检测（示例处理）
origData = EDGE_DOG(raster.GetData(BANDS=0))

; 创建新栅格并保存到 newFile
newRaster = ENVIRaster(origData, URI=newFile, NBANDS=1)
newRaster.Save

; 显示新栅格
view  = e.GetView()
layer = view.CreateLayer(newRaster)
```

## 示例二：创建分类栅格并添加分类元数据
```idl
; 启动应用
e = ENVI()

; 输出文件名（临时）
File = e.GetTemporaryFilename()

; 创建分类数据（500x500 的字节数组）
data = Make_Array(500, 500, VALUE=0, /BYTE)
data[0:250,   0:250]   = 1
data[0:250,   251:499] = 2
data[251:499, 251:499] = 3

; 分类元数据（类别数、名称、查找表）
Metadata = ENVIRasterMetadata()
Metadata.AddItem, 'classes', 4
Metadata.AddItem, 'class names', ['Unclassified', 'Water', 'Vegetation', 'Soil']
Metadata.AddItem, 'class lookup', [[!Color.Black], [!Color.Blue], [!Color.Green], [!Color.Brown]]

; 创建并保存栅格
Raster = ENVIRaster(data, URI=File, METADATA=Metadata)
Raster.Save

; 显示栅格
View  = e.GetView()
Layer = View.CreateLayer(Raster)
```

## 注意事项与最佳实践
- 维度与交错：三维数组需与指定 `INTERLEAVE` 匹配；二维数组默认为单波段。
- 继承优先级：显式设置的 `NBANDS/NCOLUMNS/NROWS/DATA_TYPE` 等属性优先于 `INHERITS_FROM`。
- 空对象使用：未提供 `Data` 时，需指定 `INHERITS_FROM` 或显式维度与类型；随后用 `SetData/SetTile` 写入。
- 错误处理：可使用 `ERROR` 关键字或 `CATCH` 捕获；若未设置 `ERROR`，出错时函数返回未定义结果并停止执行。
- 复数数据：不支持复数类型栅格。
- 临时文件：未设置 `URI` 时会生成临时文件；持久化输出请设置绝对路径。

## 关联主题
- `ENVIReprojectGLTTask`：基于 GLT 的重投影（需使用 `ENVIRaster` 作为输入/质量/经纬度栅格对象）。
- `RasterToGeotiff`：导出为 GeoTIFF。
- `ENVIRasterMetadata`：栅格元数据的创建与维护。