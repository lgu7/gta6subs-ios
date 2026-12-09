# 针对 vcpkg iOS 构建的 Opus 查找模块
# vcpkg 把头文件放在 <prefix>/include/opus，库在 <prefix>/lib/libopus.a

find_path(Opus_INCLUDE_DIRS
    NAMES opus.h
    PATHS "${OPUS_ROOT}/include/opus" "${OPUS_ROOT}/include"
    NO_DEFAULT_PATH)

find_library(Opus_LIBRARIES
    NAMES opus libopus
    PATHS "${OPUS_ROOT}/lib"
    NO_DEFAULT_PATH)

include(FindPackageHandleStandardArgs)
find_package_handle_standard_args(Opus
    REQUIRED_VARS Opus_LIBRARIES Opus_INCLUDE_DIRS)

mark_as_advanced(Opus_INCLUDE_DIRS Opus_LIBRARIES)
