#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>

static void emit(void *p, unsigned value)
{
    if (mprotect(p, 16384, PROT_READ | PROT_WRITE))
        exit(2);

    uint32_t code[] = {
        0x52800000 | (value << 5),  // mov w0, #value
        0xd65f03c0                 // ret
    };

    memcpy(p, code, sizeof(code));

    __builtin___clear_cache(
        (char *)p, (char *)p + sizeof(code));

    if (mprotect(p, 16384, PROT_READ | PROT_EXEC))
        exit(3);
}

int main(void)
{
    setbuf(stdout, NULL);

    void *p = mmap(NULL, 16384,
                   PROT_READ | PROT_WRITE,
                   MAP_PRIVATE | MAP_ANON, -1, 0);

    if (p == MAP_FAILED)
        return 1;

    int (*fn)(void) = (int (*)(void))p;

    emit(p, 42);
    int a = fn();
    printf("Generated function returned: %d\n", a);

    emit(p, 43);
    int b = fn();
    printf("Modified function returned: %d\n", b);

    munmap(p, 16384);

    if (a == 42 && b == 43) {
        puts("PASS");
        return 0;
    }

    puts("FAIL");
    return 4;
}
