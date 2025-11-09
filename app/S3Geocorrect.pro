FUNCTION read_netcdf_var, filename, varname
  COMPILE_OPT IDL2
  nc_id = ncdf_open(filename)
  IF nc_id LT 0 THEN BEGIN
    print, 'Error opening: ', filename
    RETURN, !NULL
  ENDIF

  var_id = ncdf_varid(nc_id, varname)
  IF var_id LT 0 THEN BEGIN
    print, 'Variable not found: ', varname
    ncdf_close, nc_id
    RETURN, !NULL
  ENDIF

  ncdf_varget, nc_id, var_id, data
  print, filename, varname
  ; 处理属性
  ; 初始化输出参数（默认值）
  fill_val = !VALUES.f_nan
  scale = 1.0
  offset = 0.0

  ; 查询变量信息（获取属性数量）
  var_info = ncdf_varinq(nc_id, var_id)
  natts = var_info.natts

  ; 获取该变量的所有属性名
  ; 存储所有属性名
  attr_names = strarr(natts > 1) ; 至少1个元素避免空数组问题
  ; 循环获取每个属性名
  FOR i = 0, natts - 1 DO BEGIN
    attr_name = ncdf_attname(nc_id, var_id, i)
    attr_names[i] = attr_name
    ; 使用 CASE 判断属性名（转为小写统一处理）
    CASE strlowcase(attr_name) OF
      '_fillvalue': BEGIN
        ncdf_attget, nc_id, var_id, attr_name, fill_val
        print, 'Found _FillValue = ', fill_val
      END
      'scale_factor': BEGIN
        ncdf_attget, nc_id, var_id, attr_name, scale
        print, 'Found scale_factor = ', scale
      END
      'add_offset': BEGIN
        ncdf_attget, nc_id, var_id, attr_name, offset
        print, 'Found add_offset = ', offset
      END
      ELSE: PRINT, 'Not one through four'
    ENDCASE
  ENDFOR

  data = float(data)
  bad_index = where(data EQ fill_val)

  data = float(data)
  IF NOT fill_val EQ !NULL THEN data[bad_index] = !VALUES.f_nan
  data[bad_index] = !VALUES.f_nan
  data = data * scale + offset

  ncdf_close, nc_id

  ; 如果有多维，尝试去掉时间或波段维度
  dims = size(data, /DIMENSIONS)
  IF n_elements(dims) EQ 3 THEN data = data[0, *, *] ; 取第一个时间/波段

  RETURN, data
END

FUNCTION read_netcdf_lonlat, filename, varname
  COMPILE_OPT IDL2
  nc_id = ncdf_open(filename)
  IF nc_id LT 0 THEN BEGIN
    print, 'Error opening: ', filename
    RETURN, !NULL
  ENDIF

  var_id = ncdf_varid(nc_id, varname)
  IF var_id LT 0 THEN BEGIN
    print, 'Variable not found: ', varname
    ncdf_close, nc_id
    RETURN, !NULL
  ENDIF

  ncdf_varget, nc_id, var_id, data
  ; 处理属性
  ncdf_attget, nc_id, var_id, '_FillValue', fill_val
  ncdf_attget, nc_id, var_id, 'scale_factor', scale
  ncdf_attget, nc_id, var_id, 'valid_max', valid_max
  ncdf_attget, nc_id, var_id, 'valid_min', valid_min
  data = float(data)
  limits = [-180, 180]
  IF strpos(strlowcase(varname), 'lat') NE -1 THEN limits = [-90, 90]
  bad_index = where(data LE valid_min OR data GE valid_max OR data EQ fill_val)
  ; data[data Le valid_min] = limits[0]
  ; data[data ge valid_max] = limits[1]
  IF NOT fill_val EQ !NULL THEN data[bad_index] = !VALUES.f_nan
  data = data * scale

  ncdf_close, nc_id
  ; 如果有多维，尝试去掉时间或波段维度
  dims = size(data, /DIMENSIONS)
  IF n_elements(dims) EQ 3 THEN data = data[0, *, *] ; 取第一个时间/波段
  RETURN, data
END

; 检测目录和文件是否存在的函数，如果目录不存在则创建
PRO ensure_directory_exists, path
  COMPILE_OPT IDL2

  ; 检查路径是文件还是目录
  is_file = (strmid(path, strlen(path) - 1, 1) NE '\' AND strmid(path, strlen(path) - 1, 1) NE '/')

  IF is_file THEN BEGIN
    ; 如果是文件路径，获取目录部分
    dir_path = filepath('', ROOT_DIR = path)
    print, '文件路径：', dir_path
  ENDIF ELSE BEGIN
    ; 如果是目录路径
    dir_path = path
  ENDELSE

  ; 检查目录是否存在，如果不存在则创建
  IF ~file_test(dir_path) THEN BEGIN
    file_mkdir, dir_path
    print, 'Created directory: ', dir_path
  ENDIF
END

PRO delete_all_raster_files, basepath
  COMPILE_OPT IDL2
  files = [basepath, $
    strmid(basepath, 0, strlen(basepath) - 4) + '.hdr', $
    strmid(basepath, 0, strlen(basepath) - 4) + '.aux.xml', $
    strmid(basepath, 0, strlen(basepath) - 4) + '.tfw']
  FOR i = 0, n_elements(files) - 1 DO BEGIN
    IF file_test(files[i]) THEN file_delete, files[i]
  ENDFOR
END

; 删除已存在文件的工具函数，避免创建临时文件时的命名冲突
PRO delete_if_exists, path
  COMPILE_OPT IDL2

  ; 早返回：空路径
  IF n_elements(path) EQ 0 THEN RETURN
  IF string(path) EQ '' THEN RETURN

  ; 删除目标文件（若存在），不使用 /FILE 关键字以兼容版本
  IF file_test(path) THEN BEGIN
    catch, err
    IF err EQ 0 THEN BEGIN
      file_delete, path

      ; 附属文件清理：ENVI .dat 的 .hdr
      plen = strlen(path)
      IF plen GE 4 THEN BEGIN
        ext = strlowcase(strmid(path, plen - 4, 4))
        IF ext EQ '.dat' THEN BEGIN
          hdr = strmid(path, 0, plen - 4) + '.hdr'
          IF file_test(hdr) THEN file_delete, hdr
        ENDIF
        ; GeoTIFF 的 .aux.xml 与 .ovr
        IF ext EQ '.tif' THEN BEGIN
          auxxml = path + '.aux.xml'
          ovr = path + '.ovr'
          IF file_test(auxxml) THEN file_delete, auxxml
          IF file_test(ovr) THEN file_delete, ovr
        ENDIF
      ENDIF
    ENDIF
    catch, /CANCEL
  ENDIF
END

FUNCTION get_sen3_folders, root_dir, pattern
  COMPILE_OPT IDL2

  ; 构建搜索路径（注意 Windows/Linux 路径分隔符）
  search_path = filepath(pattern, ROOT_DIR = root_dir)
  files = file_search(search_path, /FULLY_QUALIFY_PATH)

  IF n_elements(files) EQ 0 THEN BEGIN
    print, 'No folders found matching: ', pattern
    RETURN, []
  ENDIF

  RETURN, files
END

FUNCTION parse_sen3_datetime, folder_name
  COMPILE_OPT IDL2

  ; 提取文件夹名（不含路径）
  base_name = file_basename(folder_name, '.SEN3')

  ; 使用 '_' 分割，并扫描包含日期的片段
  parts = strsplit(base_name, '_', /EXTRACT)

  dates = strarr(3)
  found = 0
  FOR j = 0, n_elements(parts) - 1 DO BEGIN
    token = parts[j]
    IF strlen(token) GE 8 THEN BEGIN
      y8 = strmid(token, 0, 8)
      codes = byte(y8)
      ; 检查前8位是否全为数字（'0'~'9'）
      IF (min(codes) GE 48) AND (max(codes) LE 57) THEN BEGIN
        ; 返回完整的 YYYYMMDD，不再截断为 YYMMDD
        dates[found] = y8
        found = found + 1
        IF found GE 3 THEN BREAK
      ENDIF
    ENDIF
  ENDFOR

  ; 结果回传，最少返回一个日期，其余为空字符串
  IF found EQ 0 THEN BEGIN
    print, 'Invalid Sentinel-3 name format: ', base_name
    RETURN, ['', '', '']
  ENDIF ELSE IF found EQ 1 THEN BEGIN
    RETURN, [dates[0], '', '']
  ENDIF ELSE IF found EQ 2 THEN BEGIN
    RETURN, [dates[0], dates[1], '']
  ENDIF

  RETURN, dates
END

FUNCTION process_olci_wfr_multi, sen3_folder, data_specs, output_dir, date_str, EPSG_CODE = epsg_code
  COMPILE_OPT IDL2
  IF n_elements(epsg_code) EQ 0 THEN epsg_code = 4326
  nodata_val = -999.0
  success_count = 0
  e = envi(/HEADLESS)
  temp_data_root = filepath('cache', ROOT_DIR = output_dir)
  ensure_directory_exists, temp_data_root

  lat_raster_name = filepath('gtl_lat.tiff', ROOT_DIR = temp_data_root)
  lon_raster_name = filepath('gtl_lon.tiff', ROOT_DIR = temp_data_root)
  delete_all_raster_files, lat_raster_name
  delete_all_raster_files, lon_raster_name
  FOR i = 0, n_elements(data_specs) - 1 DO BEGIN
    data_spec = data_specs[i]

    ; 解析 'filename.varname' 格式
    parts = strsplit(data_spec, '.', /EXTRACT)
    IF n_elements(parts) LT 2 THEN CONTINUE

    filename = parts[0]
    varname = parts[1]

    science_file = filepath(filename + '.nc', ROOT_DIR = sen3_folder)
    geo_file = filepath('geo_coordinates.nc', ROOT_DIR = sen3_folder)

    IF ~file_test(science_file) OR ~file_test(geo_file) THEN CONTINUE

    science_data = read_netcdf_var(science_file, varname)
    latitude = read_netcdf_lonlat(geo_file, 'latitude')
    longitude = read_netcdf_lonlat(geo_file, 'longitude')
    ; 仅当返回的是对象引用（!NULL）时才用 OBJ_VALID 判断
    ; IF (SIZE(science_data, /TYPE) EQ 11) AND (OBJ_VALID(science_data) EQ 0) THEN CONTINUE
    bad = where(~finite(latitude) OR ~finite(longitude), count)

    IF count GT 0 THEN BEGIN
      print, 'Warning: removing invalid lat/lon values: ', count
      latitude[bad] = !VALUES.f_nan
      longitude[bad] = !VALUES.f_nan
    ENDIF

    bad_data = where(~finite(science_data), count_science_data_bad)
    IF count_science_data_bad GT 0 THEN BEGIN
      print, 'Warning: removing invalid science_data values: ', count_science_data_bad
      science_data[bad_data] = !VALUES.f_nan
    ENDIF

    ; 处理填充值
    science_data = float(science_data)
    output_dir_var = filepath(filename, ROOT_DIR = output_dir)
    ensure_directory_exists, output_dir_var

    ; 构建输出路径
    out_tif = filepath(date_str + '.tiff', ROOT_DIR = output_dir_var)

    ; 创建临时栅格
    ; 先删除可能存在的临时文件，避免命名冲突
    IF epsg_code NE 4326 THEN delete_if_exists, out_tif + '_proj.dat'
    science_data_name_0 = e.getTemporaryFilename() ; filepath(filename + '.dat', ROOT_DIR = temp_data_root)
    science_data_name = e.getTemporaryFilename('tif') ; filepath(filename + '_data.tiff', ROOT_DIR = temp_data_root)
    quality_raster_name = e.getTemporaryFilename() ; filepath(filename + '_quality', ROOT_DIR = temp_data_root)
    wgs84_raster_name = e.getTemporaryFilename() ; filepath(filename + '_wgs84.tiff', ROOT_DIR = temp_data_root)
    proj_raster_name = e.getTemporaryFilename() ; filepath(filename + '_proj.dat', ROOT_DIR = temp_data_root)

    ; 设置填充值
    bad_data_index = where(~finite(science_data), bad_data_count)
    total_size = size(science_data, /N_ELEMENTS)
    science_data[bad_data_index] = nodata_val
    write_tiff, science_data_name, science_data, /FLOAT
    IF ~file_test(lat_raster_name) THEN BEGIN
      write_tiff, lat_raster_name, latitude, /FLOAT
    ENDIF
    IF ~file_test(lon_raster_name) THEN BEGIN
      write_tiff, lon_raster_name, longitude, /FLOAT
    ENDIF
    ; DATA_TYPE 4=Float32, 2=Int16 等
    science_raster = e.openRaster(science_data_name, DATA_IGNORE_VALUE = nodata_val) ;
    ; 使用 ENVITask 替代 ENVIGLTRaster，基于 GLT 的重投影
    dims = size(longitude, /DIMENSIONS)
    lat_raster = e.openRaster(lat_raster_name) ; ENVIRaster(float(latitude), URI = lat_raster_name,NBANDS=1)
    lon_raster = e.openRaster(lon_raster_name) ; ENVIRaster(float(longitude), URI = lon_raster_name,NBANDS=1)
    ; 第一步：Reproject GLT 到 WGS84（默认）
    glt_task = ENVITask('ReprojectGLT')
    glt_task.input_raster = science_raster
    glt_task.latitude_raster = lat_raster
    glt_task.longitude_raster = lon_raster
    ; glt_task.INTERPOLATION_METHOD = 1  ; 最近邻插值，保持原始像元值
    glt_task.output_raster_uri = science_data_name_0
    glt_task.execute
    corrected_wgs84 = glt_task.output_raster

    ; 第二步：如需指定 EPSG，继续重投影
    final_raster = corrected_wgs84
    IF epsg_code NE 4326 THEN BEGIN
      oProj = ENVICoordSys(COORD_SYS_CODE = epsg_code)
      reproject_task = ENVITask('ReprojectRaster')
      reproject_task.input_raster = corrected_wgs84
      reproject_task.coord_sys = oProj
      reproject_task.resampling = 'Nearest Neighbor'
      reproject_task.output_raster_uri = proj_raster_name
      reproject_task.execute
      final_raster = reproject_task.output_raster
    ENDIF
    ; 修复填充值中的小数位数值
    final_raster_data = final_raster.getData()
    final_raster_data[final_raster_data LE nodata_val] = nodata_val
    final_raster = ENVIRaster(final_raster_data, URI = e.getTemporaryFilename(), INHERITS_FROM = final_raster)
    final_raster.save

    ; 导出为 GeoTIFF
    delete_all_raster_files, out_tif
    Task = ENVITask('ExportRasterToTIFF')
    Task.input_raster = final_raster
    Task.data_ignore_value = nodata_val
    ; Task.INTERLEAVE,
    Task.output_raster_uri = out_tif
    Task.execute

    ; 清理临时文件
    Task = !NULL
    glt_task = !NULL
    ; out_data = final_raster.GetData()
    final_raster.close
    final_raster = !NULL
    corrected_wgs84 = !NULL
    science_raster = !NULL
    reproject_task = !NULL
    raster_out = !NULL
    science_raster = !NULL
    lat_raster.close
    lon_raster.close
    lat_raster = !NULL
    lat_raster = !NULL
    ; file_delete, corrected_wgs84.uri
    ; delete_all_raster_files, science_data_name_0
    ; delete_all_raster_files, science_data_name
    ;
    ; delete_all_raster_files, quality_raster_name
    ; delete_all_raster_files, wgs84_raster_name
    ; delete_all_raster_files, proj_raster_name

    IF epsg_code NE 4326 THEN delete_if_exists, proj_raster_name
    print, '[处理完成]:', success_count, ': ', out_tif
    success_count++
  ENDFOR
  e.close
  delete_all_raster_files, lat_raster_name
  delete_all_raster_files, lon_raster_name
  print, '[全部处理完成]:', success_count, '！'
  RETURN, success_count
END

FUNCTION process_slstr_lst_multi, sen3_folder, data_specs, output_dir, date_str, EPSG_CODE = epsg_code
  COMPILE_OPT IDL2
  IF n_elements(epsg_code) EQ 0 THEN epsg_code = 4326
  nodata_val = -999.0
  success_count = 0
  e = envi(/HEADLESS)
  ; 创建临时数据目录
  temp_data_root = filepath('cache', ROOT_DIR = output_dir)
  ensure_directory_exists, temp_data_root

  lat_raster_name = filepath('gtl_lat.tiff', ROOT_DIR = temp_data_root)
  lon_raster_name = filepath('gtl_lon.tiff', ROOT_DIR = temp_data_root)
  delete_all_raster_files, lat_raster_name
  delete_all_raster_files, lon_raster_name
  ; 处理每个数据规范
  FOR i = 0, n_elements(data_specs) - 1 DO BEGIN
    data_spec = data_specs[i]

    ; 解析 'filename.varname' 格式
    parts = strsplit(data_spec, '.', /EXTRACT)
    IF n_elements(parts) LT 2 THEN CONTINUE

    filename = parts[0]
    varname = parts[1]

    science_file = filepath(filename + '.nc', ROOT_DIR = sen3_folder)
    geo_file = filepath('geodetic_in.nc', ROOT_DIR = sen3_folder)

    IF ~file_test(science_file) OR ~file_test(geo_file) THEN CONTINUE
    science_data = read_netcdf_var(science_file, varname)
    latitude = read_netcdf_lonlat(geo_file, 'latitude_in')
    longitude = read_netcdf_lonlat(geo_file, 'longitude_in')
    ; 仅当返回的是对象引用（!NULL）时才用 OBJ_VALID 判断
    ; 读取变量并解码
    bad = where(~finite(latitude) OR ~finite(longitude), count)

    IF count GT 0 THEN BEGIN
      print, 'Warning: removing invalid lat/lon values: ', count
      latitude[bad] = !VALUES.f_nan
      longitude[bad] = !VALUES.f_nan
    ENDIF

    bad_data = where(~finite(science_data), count_science_data_bad)
    IF count_science_data_bad GT 0 THEN BEGIN
      print, 'Warning: removing invalid science_data values: ', count_science_data_bad
      science_data[bad_data] = !VALUES.f_nan
    ENDIF

    ; 处理填充值
    science_data = float(science_data)
    output_dir_var = filepath(filename, ROOT_DIR = output_dir)
    ensure_directory_exists, output_dir_var

    ; 构建输出路径
    out_tif = filepath(date_str + '.tiff', ROOT_DIR = output_dir_var)

    ; 创建临时栅格
    ; 先删除可能存在的临时文件，避免命名冲突
    IF epsg_code NE 4326 THEN delete_if_exists, out_tif + '_proj.dat'
    science_data_name_0 = e.getTemporaryFilename() ;
    science_data_name = e.getTemporaryFilename('tif') ;
    quality_raster_name = e.getTemporaryFilename() ;
    wgs84_raster_name = e.getTemporaryFilename() ;
    proj_raster_name = e.getTemporaryFilename() ;

    ; 设置填充值
    bad_data_index = where(~finite(science_data), bad_data_count)
    total_size = size(science_data, /N_ELEMENTS)
    science_data[bad_data_index] = nodata_val
    write_tiff, science_data_name, science_data, /FLOAT
    IF ~file_test(lat_raster_name) THEN BEGIN
      write_tiff, lat_raster_name, latitude, /FLOAT
    ENDIF
    IF ~file_test(lon_raster_name) THEN BEGIN
      write_tiff, lon_raster_name, longitude, /FLOAT
    ENDIF
    ; DATA_TYPE 4=Float32, 2=Int16 等
    science_raster = e.openRaster(science_data_name, DATA_IGNORE_VALUE = nodata_val) ;
    ; 使用 ENVITask 替代 ENVIGLTRaster，基于 GLT 的重投影
    dims = size(longitude, /DIMENSIONS)
    lat_raster = e.openRaster(lat_raster_name) ; ENVIRaster(float(latitude), URI = lat_raster_name,NBANDS=1)
    lon_raster = e.openRaster(lon_raster_name) ; ENVIRaster(float(longitude), URI = lon_raster_name,NBANDS=1)
    ; 第一步：Reproject GLT 到 WGS84（默认）
    glt_task = ENVITask('ReprojectGLT')
    glt_task.input_raster = science_raster
    glt_task.latitude_raster = lat_raster
    glt_task.longitude_raster = lon_raster
    ; glt_task.INTERPOLATION_METHOD = 1  ; 最近邻插值，保持原始像元值
    glt_task.output_raster_uri = science_data_name_0
    glt_task.execute
    corrected_wgs84 = glt_task.output_raster

    ; 第二步：如需指定 EPSG，继续重投影
    final_raster = corrected_wgs84
    IF epsg_code NE 4326 THEN BEGIN
      oProj = ENVICoordSys(COORD_SYS_CODE = epsg_code)
      reproject_task = ENVITask('ReprojectRaster')
      reproject_task.input_raster = corrected_wgs84
      reproject_task.coord_sys = oProj
      reproject_task.resampling = 'Nearest Neighbor'
      reproject_task.output_raster_uri = proj_raster_name
      reproject_task.execute
      final_raster = reproject_task.output_raster
    ENDIF
    ; 修复填充值中的小数位数值
    final_raster_data = final_raster.getData()
    final_raster_data[final_raster_data LE nodata_val] = nodata_val
    final_raster = ENVIRaster(final_raster_data, URI = e.getTemporaryFilename(), INHERITS_FROM = final_raster)
    final_raster.save

    ; 导出为 GeoTIFF
    delete_all_raster_files, out_tif
    Task = ENVITask('ExportRasterToTIFF')
    Task.input_raster = final_raster
    Task.data_ignore_value = nodata_val
    ; Task.INTERLEAVE,
    Task.output_raster_uri = out_tif
    Task.execute

    ; 清理临时文件
    Task = !NULL
    glt_task = !NULL
    ; out_data = final_raster.GetData()
    final_raster.close
    final_raster = !NULL
    corrected_wgs84 = !NULL
    science_raster = !NULL
    reproject_task = !NULL
    raster_out = !NULL
    science_raster = !NULL

    lat_raster.close
    lon_raster.close
    lat_raster = !NULL
    lat_raster = !NULL
    IF epsg_code NE 4326 THEN delete_if_exists, proj_raster_name
    print, '[处理完成]:', success_count, ': ', out_tif
    success_count++
  ENDFOR
  e.close
  delete_all_raster_files, lat_raster_name
  delete_all_raster_files, lon_raster_name
  print, '[全部处理完成]:', success_count, '！'
  RETURN, success_count
END

;执行函数，直接在命令窗口中执行main_pro，就行了
PRO main_pro
  COMPILE_OPT IDL2

  ; === 配置区 ===
  root_data_dir = 'E:\GISWorkSpace\temp\s3-data' ; ← 修改为你的根目录
  data_root = filepath('data', ROOT_DIR = root_data_dir) ; ← 修改为你全部数据存在的目录名称
  save_root = filepath('save', ROOT_DIR = root_data_dir)
  target_epsg = 32647 ; ← 目标投影（如 UTM 32N） # 目标投影 EPSG 代码
  ensure_directory_exists, save_root

  olci_pattern = 'S3A_OL_2_WFR*.SEN3'
  slstr_pattern = 'S3B_SL_2_LST*.SEN3'
  ; OLCI 要处理的变量列表，使用 'filename.varname' 格式
  olci_data_specs = ['chl_oc4me.CHL_OC4ME', 'chl_nn.CHL_NN', 'tsm_nn.TSM_NN']

  ; === 获取文件夹列表 ===
  olci_folders = get_sen3_folders(data_root, olci_pattern)

  print, '准备处理:', olci_folders
  ; === 处理 OLCI WFR ===
  IF n_elements(olci_folders) GT 0 AND olci_folders[0] NE '' THEN BEGIN
    FOR i = 0, n_elements(olci_folders) - 1 DO BEGIN
      folder = olci_folders[i]
      dates = parse_sen3_datetime(folder)
      date_str = dates[0] ; 使用第一个时间（sensing start）
      ; print,save_root,",",date_str
      print, '[准备处理]OLCI: ', file_basename(folder)
      result = process_olci_wfr_multi(folder, olci_data_specs, save_root, date_str, EPSG_CODE = target_epsg)
      print, '[处理完成]OLCI  ', result, ' variables'
    ENDFOR
  ENDIF

  ; === 获取 SLSTR 文件夹列表 ===
  slstr_folders = get_sen3_folders(data_root, slstr_pattern)
  ; === 处理 SLSTR LST ===
  IF n_elements(slstr_folders) GT 0 AND slstr_folders[0] NE '' THEN BEGIN
    ; 定义要处理的数据集，使用 'filename.varname' 格式
    ; 例如: 'LST_in.LST' 表示处理 LST_in.nc 文件中的 LST 变量，输出为 LST.tif
    slstr_data_specs = ['LST_in.LST', 'LST_ancillary_ds.biome']
    ;
    FOR i = 0, n_elements(slstr_folders) - 1 DO BEGIN
      folder = slstr_folders[i]
      dates = parse_sen3_datetime(folder)
      date_str = dates[0]
      print, '[准备处理]SLSTR: ', file_basename(folder)
      result = process_slstr_lst_multi(folder, slstr_data_specs, save_root, date_str, EPSG_CODE = target_epsg)
      print, '[处理完成]SLSTR:', result, ' SLSTR variables'
    ENDFOR
  ENDIF

  print, 'Batch processing completed.'
END
