// The reference count of objects that are never freed, which static objects in newer apps are compiled with (iOS 16.4). An
// absolute symbol: its address is the value. A linker flag defines it (build_missing.py).
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>

// libc++, iOS 16.3.
__attribute__((visibility("default"), noreturn)) void encore_libcpp_verbose_abort(const char *format, ...)
    __asm__("__ZNSt3__122__libcpp_verbose_abortEPKcz");
void encore_libcpp_verbose_abort(const char *format, ...) {
    va_list list;
    va_start(list, format);
    vfprintf(stderr, format, list);
    va_end(list);
    abort();
}

// std::to_chars(char *, char *, double, std::chars_format, int precision), iOS 16.3.
typedef struct { char *end; int error; } Result;
__attribute__((visibility("default"))) Result encore_to_chars(char *first, char *last, double value, unsigned format, int precision)
    __asm__("__ZNSt3__18to_charsEPcS0_dNS_12chars_formatEi");
Result encore_to_chars(char *first, char *last, double value, unsigned format, int precision) {
    char text[1200], pattern[8] = "%.*g";                     // chars_format: scientific 1, fixed 2, hex 4, general 3
    if (format == 1) pattern[3] = 'e'; else if (format == 2) pattern[3] = 'f'; else if (format == 4) pattern[3] = 'a';
    int length = snprintf(text, sizeof text, pattern, precision < 0 ? 6 : precision > 1000 ? 1000 : precision, value);
    char *from = text;
    if (format == 4) {                                        // without "0x"
        char *x = text + (*text == '-') + 2;
        if (*text == '-') *--x = '-';
        length -= 2;
        from = x;
    }
    if (length < 0 || length > last - first) return (Result){last, 84 /* EOVERFLOW: value_too_large */};
    for (int i = 0; i < length; i++) first[i] = from[i];
    return (Result){first + length, 0};
}
