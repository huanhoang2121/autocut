# Compiler options shared by every Autocut engine target.

if(MSVC)
  # The dev machines may run a non-UTF-8 code page (e.g. 932): always force
  # UTF-8 for source and execution character sets.
  add_compile_options(/utf-8 /permissive- /Zc:__cplusplus /Zc:preprocessor /EHsc)
  add_compile_definitions(NOMINMAX WIN32_LEAN_AND_MEAN _CRT_SECURE_NO_WARNINGS UNICODE _UNICODE)
endif()

function(ac_set_warnings target)
  if(MSVC)
    target_compile_options(${target} PRIVATE /W4)
    if(AC_WARNINGS_AS_ERRORS)
      target_compile_options(${target} PRIVATE /WX)
    endif()
  else()
    target_compile_options(${target} PRIVATE -Wall -Wextra -Wpedantic -Wshadow -Wconversion -Wno-sign-conversion)
    if(AC_WARNINGS_AS_ERRORS)
      target_compile_options(${target} PRIVATE -Werror)
    endif()
  endif()
endfunction()
