# FILE_TEST 函数详解

本文档介绍 IDL 的 `FILE_TEST` 函数，用于在无需打开文件的情况下检测文件或目录是否存在，以及其可读、可写、是否为常规文件等属性。

## 概述
- 作用: 检查文件/目录存在性及属性，常用于安全地进行文件读写前置判断。
- 优点: 无需打开文件即可获知关键属性，跨平台支持良好。

## 语法
```
Result = FILE_TEST(File 
  [, /DIRECTORY | , /EXECUTABLE | , /READ | , /REGULAR | , /WRITE | , /ZERO_LENGTH]
  [, GET_MODE=variable]
  [, /NOEXPAND_PATH])

; 仅限 UNIX 的关键字:
; [, /BLOCK_SPECIAL | , /CHARACTER_SPECIAL | , /DANGLING_SYMLINK | , /GROUP |
;  , /NAMED_PIPE | , /SETGID | , /SETUID | , /SOCKET | , /STICKY_BIT | , /SYMLINK | , /USER]
```

## 返回值
- 返回 `1`(true): 当指定文件/目录存在且满足所给关键字条件时。
- 返回 `0`(false): 当不存在或任一关键字条件不满足时。
- 若未提供关键字，则执行“是否存在”的基本判断。

## 参数
- `File`: 要测试的文件名或目录名，可以是标量或数组。返回值类型为整数，元素数量与 `File` 一致。
- 路径长度限制:
  - Windows: 文件名最大长度约 `260` 字符，超限返回 `0`。
  - Unix: 文件名最大长度约 `1024` 字符，超限返回 `0`。

## 关键字(跨平台)
- `/DIRECTORY`: 当 `File` 存在且为目录时返回 `1`。
- `/EXECUTABLE`: 当 `File` 存在且可执行时返回 `1`。
  - Unix: 依据操作系统的执行位权限判断。
  - Windows: 依据文件扩展名(如 `.exe`)判断。
- `GET_MODE=variable`: 返回 Unix 风格的权限掩码(类似 `chmod(2)` 的位定义)。
  - Unix: 可返回 `setuid`、`setgid`、`sticky bit` 等位。
  - Windows: 无三类权限的区分，三类权限设置相同；无执行位，依据扩展名判断执行性。
- `/NOEXPAND_PATH`: 按照传入的 `File` 原样使用，不做路径展开。
- `/READ`: 当 `File` 存在且可读时返回 `1`。
- `/REGULAR`: 当 `File` 存在且为常规磁盘文件(非目录、管道、socket 等)时返回 `1`。
- `/WRITE`: 当 `File` 存在且对当前用户可写时返回 `1`。
- `/ZERO_LENGTH`: 当 `File` 存在且长度为零时返回 `1`。
  - 注意: 目录的长度高度依赖系统且不等于包含文件的数量；避免对目录使用 `/ZERO_LENGTH`。

## 关键字(仅限 UNIX)
- `/BLOCK_SPECIAL`: `File` 存在且为块设备。
- `/CHARACTER_SPECIAL`: `File` 存在且为字符设备。
- `/DANGLING_SYMLINK`: `File` 为指向不存在目标的符号链接。
- `/GROUP`: `File` 存在且与当前进程具有相同有效组 ID(GID)。
- `/NAMED_PIPE`: `File` 存在且为命名管道(fifo)。
- `/SETGID`: `File` 存在且设置了 Set-Group-ID 位。
- `/SETUID`: `File` 存在且设置了 Set-User-ID 位。
- `/SOCKET`: `File` 存在且为 Unix 域 socket。
- `/STICKY_BIT`: `File` 存在且设置了 sticky 位。
- `/SYMLINK`: `File` 存在且为指向现有文件的符号链接。
- `/USER`: `File` 存在且与当前进程具有相同有效用户 ID(UID)。

## 示例
```idl
; 检查是否安装了 Intel-Mac 相关目录(示例路径针对 Darwin 平台)
result = FILE_TEST(!DIR + '/bin/bin.darwin.i386', /DIRECTORY)
PRINT, 'Intel-Mac Installed: ', result ? 'yes' : 'no'

; Windows 示例: 检查文件是否存在与可读
PRINT, 'Readable: ', FILE_TEST('C:\\temp\\data.dat', /READ) ? 'yes' : 'no'

; 检查是否为常规文件且可写
PRINT, 'Regular & Writeable: ', FILE_TEST('C:\\temp\\out.dat', /REGULAR, /WRITE) ? 'yes' : 'no'

; 避免对目录使用 ZERO_LENGTH
PRINT, 'Zero length file: ', FILE_TEST('C:\\temp\\empty.txt', /ZERO_LENGTH) ? 'yes' : 'no'
```

## 注意事项与最佳实践
- 兼容性: 不同 IDL 版本对部分关键字支持可能不同；如仅需存在性判断，推荐简化为 `FILE_TEST(path)`。
- 目录长度: `/ZERO_LENGTH` 不适用于目录；空目录可能返回非零长度。
- 路径展开: 当需要按字面路径判断(不进行环境变量或相对路径展开)时，使用 `/NOEXPAND_PATH`。
- 可执行性判断差异: Windows 无执行位，基于扩展名判断；跨平台代码应避免对可执行性做强假设。

## 平台差异摘要
- Unix 支持更多设备与权限相关关键字(见“仅限 UNIX”的列表)。
- Windows 使用扩展名判断执行性，权限位返回在三类权限上相同。
- 文件名长度限制不同：Windows 约 260，Unix 约 1024。