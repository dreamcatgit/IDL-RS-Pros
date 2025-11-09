# NetCDF（网络通用数据格式）使用指南

本文基于临时资料整理成中文说明，概述 IDL/ENVI 中的 NetCDF 接口与常用流程，包含创建/读取、简化接口、完整示例（含无限维度）、类型转换、字符串变量、数据模式以及术语解释。

## 概述

- NetCDF（Network Common Data Format）是一种自描述的科学数据接口与库，由 Unidata Program Center（美国科罗拉多州博尔德）开发。
- IDL 的 NetCDF 相关例程均以前缀 `NCDF_` 开头。
- NetCDF 使用 XDR（外部数据表示）实现与平台无关的数据格式。

## 检查当前 NetCDF 版本

```idl
HELP, 'ncdf', /DLM
```

## 编程模型与简化接口

- 简化接口提供更便捷的读写与列出功能：
  - `NCDF_GET`：从 NetCDF 文件获取变量或属性。
  - `NCDF_LIST`：打印文件中的变量与属性列表。
  - `NCDF_PUT`：创建或修改 NetCDF 文件。

示例（概念性）：

```idl
; 获取变量
NCDF_GET, filename, VAR='Temperature', DATA=temp

; 列出信息
NCDF_LIST, filename

; 写入变量/属性
NCDF_PUT, filename, VAR='Temperature', DATA=temp, ATT='units', ATT_VALUE='Kelvin'
```

## 创建 NetCDF 文件的标准流程

- `NCDF_CREATE`：开始创建新文件，文件进入定义模式（define mode）。
- `NCDF_DIMDEF`：定义维度（可含一个无限维度）。
- `NCDF_VARDEF`：定义变量（指定维度与数据类型）。
- `NCDF_ATTPUT`：可选，写入属性（单位、描述等）。
- `NCDF_CONTROL, /ENDEF`：退出定义模式，进入数据模式（data mode）。
- `NCDF_VARPUT`：写入数据到变量。
- `NCDF_CLOSE`：关闭文件。

示例（骨架）：

```idl
id = NCDF_CREATE('example.nc', /CLOBBER)

xid = NCDF_DIMDEF(id, 'x', 10)
yid = NCDF_DIMDEF(id, 'y', 20)
vid = NCDF_VARDEF(id, 'Value', [xid, yid], /FLOAT)

NCDF_ATTPUT, id, vid, 'units', 'arbitrary'
NCDF_CONTROL, id, /ENDEF

vals = FLTARR(10, 20)
NCDF_VARPUT, id, vid, vals

NCDF_CLOSE, id
```

## 读取 NetCDF 文件的标准流程

- `NCDF_OPEN`：打开文件。
- `NCDF_INQUIRE`：查询文件格式。
- `NCDF_DIMINQ`：获取维度名称与大小。
- `NCDF_VARINQ`：获取变量名称、类型与大小。
- `NCDF_ATTNAME`/`NCDF_ATTINQ`/`NCDF_ATTGET`：查询/读取属性。
- `NCDF_VARGET`：读取变量数据。
- `NCDF_CLOSE`：关闭文件。

说明：若已知文件结构，通常仅需 `NCDF_OPEN`、`NCDF_ATTGET`、`NCDF_VARGET` 与 `NCDF_CLOSE`。

示例（骨架）：

```idl
id = NCDF_OPEN('example.nc')
varid = NCDF_VARID(id, 'Value')
NCDF_VARGET, id, varid, data
NCDF_CLOSE, id
```

## NCDF_VARINQ 用法

`NCDF_VARINQ` 用于查询指定变量的元信息，返回一个结构体，便于进一步枚举属性与维度。

语法：

```idl
info = NCDF_VARINQ(cdfid, varid)  ; varid 可为变量 ID 或变量名
```

返回值结构（标签与含义）：

```idl
{ NAME:"", DATATYPE:"", NDIMS:0L, NATTS:0L, DIM:LONARR(NDIMS) }
```

- `NAME`：变量名称。
- `DATATYPE`：变量数据类型字符串（'BYTE'、'CHAR'、'INT'、'LONG'、'FLOAT'、'DOUBLE'）。
- `NDIMS`：维度数量。
- `NATTS`：该变量的属性数量。
- `DIM`：该变量的维度 ID 向量（长度为 `NDIMS`）。

参数说明：
- `cdfid`：NetCDF 文件 ID（来自 `NCDF_OPEN`、`NCDF_CREATE` 或 `NCDF_GROUPDEF`）。
- `varid`：变量 ID（来自 `NCDF_VARDEF` 或 `NCDF_VARID`），或变量名字符串。

示例：枚举变量的所有属性名，并按存在性安全读取 `_FillValue`、`scale_factor`、`add_offset`。

```idl
id     = NCDF_OPEN('example.nc')
varid  = NCDF_VARID(id, 'Value')
info   = NCDF_VARINQ(id, varid)

PRINT, 'Name=', info.NAME, ' Type=', info.DATATYPE
PRINT, 'Dims=', info.NDIMS, ' Natts=', info.NATTS

; 列出属性名
IF info.NATTS GT 0 THEN BEGIN
  FOR i = 0, info.NATTS - 1 DO BEGIN
    NCDF_ATTNAME, id, varid, i, attname
    PRINT, 'Attr[', i, ']=', attname
  ENDFOR
ENDIF

; 安全读取常见属性（若不存在则跳过）
atts = STRARR(info.NATTS)
FOR i = 0, info.NATTS - 1 DO NCDF_ATTNAME, id, varid, i, atts[i]
lower = STRLOWCASE(atts)

has_fill  = (TOTAL(lower EQ '_fillvalue')   GT 0)
has_scale = (TOTAL(lower EQ 'scale_factor') GT 0)
has_off   = (TOTAL(lower EQ 'add_offset')   GT 0)

scale = 1.0 & offset = 0.0
IF has_scale THEN NCDF_ATTGET, id, varid, 'scale_factor', scale
IF has_off   THEN NCDF_ATTGET, id, varid, 'add_offset',   offset
IF has_fill  THEN NCDF_ATTGET, id, varid, '_FillValue',   fill

NCDF_VARGET, id, varid, data
data = FLOAT(data)
IF has_fill THEN data[data EQ fill] = !VALUES.F_NAN
data = data * scale + offset

NCDF_CLOSE, id
```

## 完整示例（含无限维度）

该示例展示如何创建带无限维度的 NetCDF 文件、写入与读取数据，并做简单绘制。

```idl
; 创建文件并进入填充模式
id = NCDF_CREATE('inquire.nc', /CLOBBER)
NCDF_CONTROL, id, /FILL

; 时间数组（0..5 小时）
hours = INDGEN(5)

; 5x10 浮点数组，生成数据
data = FLTARR(5, 10)
FOR i = 0, 9 DO data(*, i) = (i + 0.5) * EXP(-hours/2.) / SIN((i + 1)/30. * !PI)

; 定义维度（x 为 10，z 为无限维度）
xid = NCDF_DIMDEF(id, 'x', 10)
zid = NCDF_DIMDEF(id, 'z', /UNLIMITED)

; 定义变量（短整型的 Hour，浮点型的 Temperature）
hid = NCDF_VARDEF(id, 'Hour', [zid], /SHORT)
vid = NCDF_VARDEF(id, 'Temperature', [xid, zid], /FLOAT)

; 写入属性
NCDF_ATTPUT, id, vid, 'units', 'Degrees x 100 F'
NCDF_ATTPUT, id, vid, 'long_name', 'Warp Core Temperature'
NCDF_ATTPUT, id, hid, 'long_name', 'Hours Since Shutdown'
NCDF_ATTPUT, id, /GLOBAL, 'Title', 'Really important data'

; 进入数据模式
NCDF_CONTROL, id, /ENDEF

; 写入小时与温度数据
NCDF_VARPUT, id, hid, hours
FOR i = 0, 4 DO NCDF_VARPUT, id, vid, REFORM(data(i, *)), OFFSET = [0, i]

; 动态扩展无限维度：添加第 6 个小时与对应温度
NCDF_VARPUT, id, hid, 6, OFFSET = [5]
NCDF_VARPUT, id, vid, FINDGEN(10) * EXP(-6./2), OFFSET = [0, 5]

; 读取数据与属性
NCDF_VARGET, id, vid, output_data
NCDF_ATTGET, id, vid, 'long_name', ztitle
NCDF_ATTGET, id, hid, 'long_name', ytitle
NCDF_ATTGET, id, vid, 'units', subtitle

!P.CHARSIZE = 2.5
!X.TITLE    = 'Location'
!Y.TITLE    = STRING(ytitle)
!Z.TITLE    = STRING(ztitle) + '!C' + STRING(subtitle)

NCDF_CLOSE, id

; 显示数据
SHOW3, output_data
```

## 类型转换

- IDL 在写入变量时会自动进行类型转换。例如：

```idl
varid = NCDF_VARDEF(fileid, 'VarName', [d0, d1, d2 + d3], /FLOAT)
NCDF_VARPUT, fileid, 'VarName', '12'  ; 字符串 "12" 被转换为 12.0 浮点
```

## 变量与属性的引用方式

- 多数例程支持用“名称”或“ID”引用变量与属性。如下等价：

```idl
varid = NCDF_VARDEF(fileid, 'VarName', [d0, d1, d2 + d3], /FLOAT)
; 按名称引用
NCDF_VARPUT, fileid, 'VarName', '12'
; 按 ID 引用
NCDF_VARPUT, fileid, varid, '12'
```

## 字符串数据的读写

- NetCDF 将字符串存储为 ASCII 字节数组。读出后需用 `STRING` 转回字符。
- 写入字符串数组时，需为“最大字符串长度”添加额外维度。

示例：

```idl
; 构造示例字符串数组
string_in = REPLICATE('Test String', 10, 10)
string_in(0, 0) = 'Long Test String'

; 创建文件与维度
ncdfid = NCDF_CREATE('string.nc', /CLOBBER)
xid    = NCDF_DIMDEF(ncdfid, 'height', 10)
yid    = NCDF_DIMDEF(ncdfid, 'width', 10)
zid    = NCDF_DIMDEF(ncdfid, 'length', MAX(STRLEN(string_in)))

; 定义字符变量并进入数据模式
id = NCDF_VARDEF(ncdfid, 'strings', [zid, yid, xid], /CHAR)
NCDF_CONTROL, ncdfid, /ENDEF

; 写入字节数组（由字符串转换）
NCDF_VARPUT, ncdfid, id, string_in

; 读取回字节数组并转换为字符串
NCDF_VARGET, ncdfid, id, byte_out
NCDF_CLOSE, ncdfid

PRINT, STRING(byte_out(*, 0, 0))  ; 输出第一元素 "Long Test String"
string_new = STRING(byte_out)
IF TOTAL(string_in NE string_new) EQ 0 THEN PRINT, 'Success!'
```

## 数据模式（Define vs Data Mode）

- 定义模式（define mode）：允许创建维度、变量与新属性；不能读写变量数据。
- 数据模式（data mode）：允许读写数据与修改属性；不能创建新维度、变量与属性。
- `NCDF_CONTROL` 用于切换模式：
  - 创建文件后默认处于定义模式（`NCDF_CREATE` 自动设置）。
  - `NCDF_CONTROL, id, /ENDEF` 将文件切换到数据模式。

## 术语与结构

- Attributes（属性）：文件或变量的辅助信息（名称、类型、长度）。变量的属性名不可重复。
- Dimensions（维度）：命名的整数，用于定义变量的尺寸。每文件允许有一个无限维度（通常用于时间）。
- Variables（变量）：同类型的多维数组，具有大小、类型与名称，并可拥有属性。

## 常用函数速查

- 文件：`NCDF_CREATE`、`NCDF_OPEN`、`NCDF_CLOSE`、`NCDF_IS_NCDF`、`NCDF_INQUIRE`。
- 维度：`NCDF_DIMDEF`、`NCDF_DIMINQ`。
- 变量：`NCDF_VARDEF`、`NCDF_VARID`、`NCDF_VARPUT`、`NCDF_VARGET`、`NCDF_VARINQ`。
- 属性：`NCDF_ATTPUT`、`NCDF_ATTGET`、`NCDF_ATTNAME`、`NCDF_ATTINQ`。
- 模式控制：`NCDF_CONTROL`（`/ENDEF`、`/FILL` 等）。
- 简化接口：`NCDF_GET`、`NCDF_LIST`、`NCDF_PUT`。

## 注意事项与最佳实践

- 始终在写入/读取完成后调用 `NCDF_CLOSE` 关闭文件。
- 若已知文件结构，可直接使用最少的例程组合（`OPEN`→`ATTGET`→`VARGET`→`CLOSE`）。
- 写字符串变量需加“最大字符串长度”维度，并在读出时用 `STRING()` 转换。
- 使用无限维度可实现时间序列的动态扩展（通过 `OFFSET` 写入）。
- 合理使用属性记录单位、描述等信息；全局属性通过 `NCDF_ATTPUT, /GLOBAL` 设置。
- 错误处理：若未设置 `ERROR` 关键字，出错时返回未定义并停止；可使用 `CATCH` 捕获。

## 参考与示例位置

- IDL 安装目录 `examples/doc/sdf`：示例文件 `ncdf_cat.pro` 与 `ncdf_rdwr.pro`。
- 在 IDL 提示符运行：`ncdf_cat` 或 `ncdf_rdwr`；或用编辑器打开：`.EDIT ncdf_cat.pro`。
