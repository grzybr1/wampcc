# Distributed under the OSI-approved BSD 3-Clause License.  See accompanying
# file Copyright.txt or https://cmake.org/licensing for details.

#[=======================================================================[.rst:
Findlibuv
---------

Find libuv includes and library.

If libuv's own CMake package (``libuvConfig.cmake``, installed by CMake
builds of libuv) is available it is used directly.  Otherwise the libuv
headers and libraries are searched for, and imported targets with the same
names as those of libuv's own package are created.

Imported Targets
^^^^^^^^^^^^^^^^
This module provides the following :ref:`imported targets <Imported targets>`:

``libuv::uv``
  The shared libuv library, if found.
``libuv::uv_a``
  The static libuv library, if found.  On Linux this also links the
  threads, ``dl`` and ``rt`` libraries that static libuv depends on.

At least one of these targets is defined if libuv has been found.

``libuv::libuv``
  Whichever of the two targets above is wanted: the static library if
  ``USE_STATIC_LIBS`` is set, otherwise the shared one, falling back to the
  other if only one of them is installed.

Code using these targets is compiled with ``-fno-strict-aliasing`` (except
with MSVC), as libuv itself is.  This also applies to the targets provided
by libuv's own CMake package.

Result Variables
^^^^^^^^^^^^^^^^

This module defines the following variables.  When libuv's own CMake package
is used, ``libuv_LIBRARIES`` holds the imported targets instead of file
paths; prefer the imported targets.

``libuv_FOUND``
  True if libuv was found, false otherwise.
``libuv_INCLUDE_DIRS``
  Include directories needed to include libuv headers.
``libuv_LIBRARIES``
  The libuv libraries found (shared and/or static).
``libuv_VERSION``
  The version of libuv found.
``libuv_VERSION_MAJOR``
  The major version of libuv.
``libuv_VERSION_MINOR``
  The minor version of libuv.
``libuv_VERSION_PATCH``
  The patch version of libuv.

Hints
^^^^^

``libuv_ROOT``
  The libuv installation prefix to search first.
``LIBUV_DIR``
  Same as ``libuv_ROOT``, kept for backwards compatibility.

Note that ``libuv_DIR`` is not an installation prefix: :command:`find_package`
uses it for the directory containing ``libuvConfig.cmake``.

Cache Variables
^^^^^^^^^^^^^^^

This module uses the following cache variables:

``libuv_shared_LIBRARY``
  The location of the shared libuv library (on Windows, its import library).
``libuv_static_LIBRARY``
  The location of the static libuv library.
``libuv_INCLUDE_DIR``
  The location of the libuv include directory containing ``uv.h``.

The cache variables should not be used by project code.
They may be set by end users to point at libuv components.
#]=======================================================================]

#-----------------------------------------------------------------------------
# Prefer libuv's own CMake package when it is installed.

find_package(libuv CONFIG QUIET HINTS ${libuv_ROOT} ${LIBUV_DIR})

# libuv's own package only defines imported targets, so derive the result
# variables from them.  libuv_LIBRARIES holds the imported targets rather than
# file paths, as their locations depend on the build configuration.
if(libuv_FOUND)
  set(libuv_INCLUDE_DIRS "")
  set(libuv_LIBRARIES "")
  foreach(_target libuv::uv libuv::uv_a)
    if(TARGET ${_target})
      get_target_property(_libuv_target_INCLUDES ${_target} INTERFACE_INCLUDE_DIRECTORIES)
      if(_libuv_target_INCLUDES)
        list(APPEND libuv_INCLUDE_DIRS ${_libuv_target_INCLUDES})
      endif()
      list(APPEND libuv_LIBRARIES ${_target})
    endif()
  endforeach()
  list(REMOVE_DUPLICATES libuv_INCLUDE_DIRS)
  unset(_libuv_target_INCLUDES)
endif()

#-----------------------------------------------------------------------------
# Otherwise find the libraries and headers directly.

if(NOT libuv_FOUND)
  set(_libuv_HINTS ${libuv_ROOT} ${LIBUV_DIR})

  # We do this becuase unless we use exact file names, we can't force
  # cmake to choose between static or shared version of a library in
  # `find_library(..)`

  if(MSVC)
    set(_libuv_shared_NAMES uv.lib)              # import library for uv.dll
    set(_libuv_static_NAMES libuv.lib uv_a.lib)  # newer / older libuv builds
  elseif(WIN32)
    set(_libuv_shared_NAMES libuv.dll.a)         # MinGW import library
    set(_libuv_static_NAMES libuv.a libuv_a.a)
  else()
    set(_libuv_shared_NAMES libuv${CMAKE_SHARED_LIBRARY_SUFFIX})
    set(_libuv_static_NAMES libuv.a libuv_a.a)   # newer / older libuv builds
  endif()

  # Find the first directory containing either library, then take both the
  # shared and static libraries from that directory only, so that they cannot
  # come from different libuv installations.
  find_library(_libuv_ANY_LIBRARY
      NAMES ${_libuv_shared_NAMES} ${_libuv_static_NAMES}
      NAMES_PER_DIR
      HINTS ${_libuv_HINTS}
      PATH_SUFFIXES lib)
  if(_libuv_ANY_LIBRARY)
    get_filename_component(_libuv_LIBDIR "${_libuv_ANY_LIBRARY}" DIRECTORY)
  endif()
  unset(_libuv_ANY_LIBRARY CACHE)

  find_library(libuv_shared_LIBRARY
      NAMES ${_libuv_shared_NAMES}
      PATHS ${_libuv_LIBDIR}
      NO_DEFAULT_PATH)
  mark_as_advanced(libuv_shared_LIBRARY)

  find_library(libuv_static_LIBRARY
      NAMES ${_libuv_static_NAMES}
      PATHS ${_libuv_LIBDIR}
      NO_DEFAULT_PATH)
  mark_as_advanced(libuv_static_LIBRARY)

  set(libuv_LIBRARIES "")
  if(libuv_shared_LIBRARY)
    list(APPEND libuv_LIBRARIES ${libuv_shared_LIBRARY})
  endif()
  if(libuv_static_LIBRARY)
    list(APPEND libuv_LIBRARIES ${libuv_static_LIBRARY})
  endif()

  # Prefer the headers installed alongside the libraries.
  if(_libuv_LIBDIR)
    get_filename_component(_libuv_PREFIX "${_libuv_LIBDIR}" DIRECTORY)
  endif()
  find_path(libuv_INCLUDE_DIR
      NAMES uv.h
      HINTS ${_libuv_PREFIX} ${_libuv_HINTS}
      PATH_SUFFIXES include)
  mark_as_advanced(libuv_INCLUDE_DIR)

  unset(_libuv_HINTS)
  unset(_libuv_shared_NAMES)
  unset(_libuv_static_NAMES)
  unset(_libuv_LIBDIR)
  unset(_libuv_PREFIX)

  if(WIN32)
    set(libuv_LIBRARIES_WIN
        psapi
        user32
        advapi32
        iphlpapi
        userenv
        ws2_32
        dbghelp
        ole32
        uuid
        shell32
        synchronization)
  endif()

  # Unlike the shared library, the static library does not carry its own
  # dependencies, so add the ones libuv links against on Linux.
  set(_libuv_static_DEPS ${libuv_LIBRARIES_WIN})
  if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    find_package(Threads QUIET)
    if(TARGET Threads::Threads)
      list(APPEND _libuv_static_DEPS Threads::Threads)
    endif()
    list(APPEND _libuv_static_DEPS ${CMAKE_DL_LIBS} rt)
  endif()

  #-----------------------------------------------------------------------------
  # Extract version number if possible.
  set(_libuv_H_REGEX "#[ \t]*define[ \t]+UV_VERSION_(MAJOR|MINOR|PATCH)[ \t]+[0-9]+")
  if(libuv_INCLUDE_DIR AND EXISTS "${libuv_INCLUDE_DIR}/uv-version.h")
    file(STRINGS "${libuv_INCLUDE_DIR}/uv-version.h" _libuv_H REGEX "${_libuv_H_REGEX}")
  elseif(libuv_INCLUDE_DIR AND EXISTS "${libuv_INCLUDE_DIR}/uv/version.h")
    file(STRINGS "${libuv_INCLUDE_DIR}/uv/version.h" _libuv_H REGEX "${_libuv_H_REGEX}")
  elseif(libuv_INCLUDE_DIR AND EXISTS "${libuv_INCLUDE_DIR}/uv.h")
    file(STRINGS "${libuv_INCLUDE_DIR}/uv.h" _libuv_H REGEX "${_libuv_H_REGEX}")
  else()
    set(_libuv_H "")
  endif()
  foreach(c MAJOR MINOR PATCH)
    if(_libuv_H MATCHES "#[ \t]*define[ \t]+UV_VERSION_${c}[ \t]+([0-9]+)")
      set(_libuv_VERSION_${c} "${CMAKE_MATCH_1}")
    else()
      unset(_libuv_VERSION_${c})
    endif()
  endforeach()
  if(DEFINED _libuv_VERSION_MAJOR AND DEFINED _libuv_VERSION_MINOR)
    set(libuv_VERSION_MAJOR "${_libuv_VERSION_MAJOR}")
    set(libuv_VERSION_MINOR "${_libuv_VERSION_MINOR}")
    set(libuv_VERSION "${libuv_VERSION_MAJOR}.${libuv_VERSION_MINOR}")
    if(DEFINED _libuv_VERSION_PATCH)
      set(libuv_VERSION_PATCH "${_libuv_VERSION_PATCH}")
      set(libuv_VERSION "${libuv_VERSION}.${libuv_VERSION_PATCH}")
    else()
      unset(libuv_VERSION_PATCH)
    endif()
  else()
    set(libuv_VERSION_MAJOR "")
    set(libuv_VERSION_MINOR "")
    set(libuv_VERSION_PATCH "")
    set(libuv_VERSION "")
  endif()
  unset(_libuv_VERSION_MAJOR)
  unset(_libuv_VERSION_MINOR)
  unset(_libuv_VERSION_PATCH)
  unset(_libuv_H_REGEX)
  unset(_libuv_H)

  #-----------------------------------------------------------------------------
  include(FindPackageHandleStandardArgs)
  FIND_PACKAGE_HANDLE_STANDARD_ARGS(libuv
      REQUIRED_VARS libuv_LIBRARIES libuv_INCLUDE_DIR
      VERSION_VAR libuv_VERSION)

  #-----------------------------------------------------------------------------
  # Provide documented result variables and targets.
  if(libuv_FOUND)
    set(libuv_INCLUDE_DIRS ${libuv_INCLUDE_DIR})

    if (libuv_shared_LIBRARY)
      if(NOT TARGET libuv::uv)
        add_library(libuv::uv UNKNOWN IMPORTED)
        set_target_properties(libuv::uv PROPERTIES
            IMPORTED_LINK_INTERFACE_LANGUAGES "C"
            IMPORTED_LOCATION "${libuv_shared_LIBRARY}"
            INTERFACE_INCLUDE_DIRECTORIES "${libuv_INCLUDE_DIRS}"
            INTERFACE_LINK_LIBRARIES "${libuv_LIBRARIES_WIN}")
      endif()
    endif()

    if (libuv_static_LIBRARY)
      if(NOT TARGET libuv::uv_a)
        add_library(libuv::uv_a UNKNOWN IMPORTED)
        set_target_properties(libuv::uv_a PROPERTIES
            IMPORTED_LINK_INTERFACE_LANGUAGES "C"
            IMPORTED_LOCATION "${libuv_static_LIBRARY}"
            INTERFACE_INCLUDE_DIRECTORIES "${libuv_INCLUDE_DIRS}"
            INTERFACE_LINK_LIBRARIES "${_libuv_static_DEPS}")
      endif()
    endif()

  endif()
  unset(_libuv_static_DEPS)
endif()

#-----------------------------------------------------------------------------
# libuv recommends to turn on the -fno-strict-aliasing compiler flag in
# projects that use libuv. The use of ad hoc "inheritance" in the libuv
# API may not be safe in the presence of compiler optimizations that
# depend on strict aliasing.

foreach(_target libuv::uv libuv::uv_a)
  if(TARGET ${_target} AND NOT MSVC)
    target_compile_options(${_target} INTERFACE -fno-strict-aliasing)
  endif()
endforeach()

#-----------------------------------------------------------------------------
# Link the static libraries against static libuv and the shared libraries
# against shared libuv.

if (libuv_FOUND AND NOT TARGET libuv::libuv)
  if (USE_STATIC_LIBS)
    if (TARGET libuv::uv_a)
      add_library(libuv::libuv ALIAS libuv::uv_a)
    else()
      add_library(libuv::libuv ALIAS libuv::uv)
    endif()
  else()
    if (TARGET libuv::uv)
      add_library(libuv::libuv ALIAS libuv::uv)
    else()
      add_library(libuv::libuv ALIAS libuv::uv_a)
    endif()
  endif()
endif()
