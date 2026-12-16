# custom-triplets/x86-linux-custom.cmake
# 32-bit Linux target (DST's bin/ / bin/lib32 layout, ELF32 i386).

set(VCPKG_TARGET_ARCHITECTURE x86)
set(VCPKG_CRT_LINKAGE dynamic)
set(VCPKG_LIBRARY_LINKAGE dynamic)
set(VCPKG_CMAKE_SYSTEM_NAME Linux)

# Keep CI installs release-only to avoid building both variants there.
if ((DEFINED ENV{GITHUB_ACTIONS} AND NOT "$ENV{GITHUB_ACTIONS}" STREQUAL "")
	OR (DEFINED ENV{CI} AND NOT "$ENV{CI}" STREQUAL ""))
	set(VCPKG_BUILD_TYPE release)
endif ()
