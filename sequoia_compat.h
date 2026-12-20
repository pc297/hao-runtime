#ifndef __ASSEMBLER__
#include <mach/machine.h>
struct mach_header;

#ifndef O_CLOFORK
#define O_CLOFORK 0
#endif

#ifndef LC_FUNCTION_VARIANTS
#define LC_FUNCTION_VARIANTS 0x37
#endif

#ifndef LC_FUNCTION_VARIANT_FIXUPS
#define LC_FUNCTION_VARIANT_FIXUPS 0x38
#endif

#ifndef LC_LAZY_LOAD_DYLIB_INFO
#define LC_LAZY_LOAD_DYLIB_INFO 0x3a
#endif

#ifndef PROC_PIDARCHINFO
#define PROC_PIDARCHINFO 19
struct proc_archinfo {
    cpu_type_t p_cputype;
    cpu_subtype_t p_cpusubtype;
};
#endif

extern const struct mach_header *_dyld_get_dlopen_image_header(void *handle) __attribute__((weak_import));
#endif

