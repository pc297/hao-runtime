#include <stdint.h>
#include <stdio.h>
#include <inttypes.h>

int main(void)
{
    uint64_t cage[2] = {0, 0x500000000ULL};
    uint64_t pair[2] = {0, 0};
    uint32_t slot = 0x08003f81;
    uint64_t result;

    __asm__ volatile(
        "ldr x8, [%[cage], #8]\n"
        "stp xzr, x8, [%[pair]]\n"
        "ldr x8, [%[pair], #8]\n"
        "ldar w9, [%[slot]]\n"
        "add x8, x8, x9\n"
        "cmp w8, #2\n"
        "b.eq 1f\n"
        "cbz w8, 1f\n"
        "mov %[result], x8\n"
        "b 2f\n"
        "1: mov %[result], xzr\n"
        "2:\n"
        : [result] "=&r"(result)
        : [cage] "r"(cage),
          [pair] "r"(pair),
          [slot] "r"(&slot)
        : "x8", "x9", "cc", "memory"
    );

    printf("Cage base:    0x%016" PRIx64 "\n", cage[1]);
    printf("Stored base:  0x%016" PRIx64 "\n", pair[1]);
    printf("Compressed:   0x%08" PRIx32 "\n", slot);
    printf("Decompressed: 0x%016" PRIx64 "\n", result);

    if (result != 0x508003f81ULL ||
        pair[1] != cage[1]) {
        puts("FAIL");
        return 1;
    }

    puts("PASS");
    return 0;
}
